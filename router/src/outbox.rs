//! A peer's queue of outgoing messages. The router never waits for a
//! consumer: a patch for a (node, contract) that already has a snapshot or
//! patch queued is merged into it, so a slow consumer gets fewer, larger
//! patches and the queue stays as long as the number of contracts.

use std::collections::VecDeque;
use std::sync::Mutex;

use spectra_core::rt::sync::Notify;

use crate::patch;
use crate::wire::Out;

#[derive(Default)]
pub struct Outbox {
    q: Mutex<Queue>,
    notify: Notify,
}

#[derive(Default)]
struct Queue {
    msgs: VecDeque<Out>,
    closed: bool,
}

impl Outbox {
    pub fn push(&self, out: Out) {
        let mut q = self.q.lock().expect("outbox lock");
        if q.closed {
            return;
        }
        if let Out::Patch {
            node,
            contract,
            patch: p,
        } = &out
        {
            // Only past the last absent: a patch must not jump over it.
            for m in q.msgs.iter_mut().rev() {
                match m {
                    Out::Patch {
                        node: n,
                        contract: c,
                        patch: earlier,
                    } if n == node && c == contract => {
                        patch::merge(earlier, p);
                        return;
                    }
                    Out::Snapshot {
                        node: n,
                        contract: c,
                        state,
                    } if n == node && c == contract => {
                        patch::merge(state, p);
                        return;
                    }
                    Out::Absent {
                        node: n,
                        contract: c,
                        ..
                    } if n == node && c == contract => break,
                    _ => {}
                }
            }
        }
        q.msgs.push_back(out);
        drop(q);
        self.notify.notify_one();
    }

    /// The next message; `None` once closed and empty.
    pub async fn next(&self) -> Option<Out> {
        loop {
            {
                let mut q = self.q.lock().expect("outbox lock");
                if let Some(m) = q.msgs.pop_front() {
                    return Some(m);
                }
                if q.closed {
                    return None;
                }
            }
            self.notify.notified().await;
        }
    }

    /// A message queued now, without waiting.
    pub fn try_next(&self) -> Option<Out> {
        self.q.lock().expect("outbox lock").msgs.pop_front()
    }

    pub fn close(&self) {
        self.q.lock().expect("outbox lock").closed = true;
        self.notify.notify_one();
    }

    pub fn len(&self) -> usize {
        self.q.lock().expect("outbox lock").msgs.len()
    }

    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::contract::ContractId;
    use serde_json::json;

    fn net() -> ContractId {
        ContractId::parse("network@1").unwrap()
    }

    fn patch(p: serde_json::Value) -> Out {
        Out::Patch {
            node: None,
            contract: net(),
            patch: p,
        }
    }

    #[test]
    fn patches_merge_into_what_is_queued() {
        let o = Outbox::default();
        o.push(Out::Snapshot {
            node: None,
            contract: net(),
            state: json!({"a": 1, "b": 1}),
        });
        o.push(patch(json!({"a": 2})));
        o.push(Out::Error {
            message: "x".into(),
        });
        o.push(patch(json!({"b": 3})));
        assert_eq!(o.len(), 2);
        assert_eq!(
            o.try_next(),
            Some(Out::Snapshot {
                node: None,
                contract: net(),
                state: json!({"a": 2, "b": 3})
            })
        );
    }

    #[test]
    fn a_patch_never_jumps_an_absent() {
        let o = Outbox::default();
        o.push(patch(json!({"a": 1})));
        o.push(Out::Absent {
            node: None,
            contract: net(),
            reason: "gone".into(),
        });
        o.push(patch(json!({"a": 2})));
        assert_eq!(o.len(), 3);
    }

    #[spectra_core::rt::test]
    async fn next_waits_and_ends_when_closed() {
        let o = std::sync::Arc::new(Outbox::default());
        let o2 = o.clone();
        let t = spectra_core::rt::spawn(async move { o2.next().await });
        spectra_core::rt::yield_now().await;
        o.push(Out::Stop { node: "n".into() });
        assert_eq!(t.await.unwrap(), Some(Out::Stop { node: "n".into() }));
        o.close();
        assert_eq!(o.next().await, None);
    }
}
