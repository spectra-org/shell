//! Which apps record from a microphone, from `pw-dump --monitor`'s objects:
//! nodes of class `Stream/Input/Audio` that are running, named by their app
//! (the node's props, else its client's). A suspended or idle stream only
//! holds the device (an emulator opens one at start), so it does not count.
//! Only app names are read, never media names.

use std::collections::{BTreeSet, HashMap};

use serde_json::Value;

const KEYS: [&str; 3] = [
    "application.name",
    "application.process.binary",
    "application.id",
];

#[derive(Default)]
pub struct Streams {
    /// Capture nodes: their own app names and their client.
    nodes: HashMap<u64, (Vec<String>, Option<u64>)>,
    /// Capture nodes not recording now (suspended, idle, error).
    held: BTreeSet<u64>,
    /// Every client's app names.
    clients: HashMap<u64, Vec<String>>,
}

fn names(props: &Value) -> Vec<String> {
    KEYS.iter()
        .filter_map(|k| props.get(*k).and_then(Value::as_str))
        .filter(|s| !s.is_empty())
        .map(|s| s.to_lowercase())
        .collect()
}

impl Streams {
    /// Folds in one `pw-dump` array; a removed object comes as `info: null`.
    pub fn apply(&mut self, objects: &Value) {
        for o in objects.as_array().into_iter().flatten() {
            let Some(id) = o.get("id").and_then(Value::as_u64) else {
                continue;
            };
            let info = o.get("info").filter(|i| !i.is_null());
            let Some(info) = info else {
                self.nodes.remove(&id);
                self.held.remove(&id);
                self.clients.remove(&id);
                continue;
            };
            // Updates often carry only the state; no state keeps the last one.
            match info.get("state").and_then(Value::as_str) {
                Some("running") => {
                    self.held.remove(&id);
                }
                Some(_) => {
                    self.held.insert(id);
                }
                None => {}
            }
            // An update may carry no props: keep what is known.
            let Some(props) = info.get("props").filter(|p| p.is_object()) else {
                continue;
            };
            match o.get("type").and_then(Value::as_str) {
                Some("PipeWire:Interface:Client") => {
                    self.clients.insert(id, names(props));
                }
                Some("PipeWire:Interface:Node") => {
                    let class = props.get("media.class").and_then(Value::as_str);
                    if class == Some("Stream/Input/Audio") {
                        let client = props.get("client.id").and_then(Value::as_u64);
                        self.nodes.insert(id, (names(props), client));
                    } else {
                        self.nodes.remove(&id);
                    }
                }
                _ => {}
            }
        }
    }

    /// Every app recording now, lowercase, sorted.
    pub fn apps(&self) -> Vec<String> {
        let mut out = BTreeSet::new();
        let recording = self.nodes.iter().filter(|(id, _)| !self.held.contains(id));
        for (_, (own, client)) in recording {
            let from_client = client.and_then(|c| self.clients.get(&c));
            out.extend(own.iter().chain(from_client.into_iter().flatten()).cloned());
        }
        out.into_iter().collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn capture_streams_by_app_and_client() {
        let mut s = Streams::default();
        s.apply(&json!([
            {"id": 30, "type": "PipeWire:Interface:Client", "info": {"props": {"application.name": "WEBRTC VoiceEngine", "application.process.binary": "vesktop"}}},
            {"id": 31, "type": "PipeWire:Interface:Node", "info": {"props": {"media.class": "Stream/Input/Audio", "client.id": 30, "media.name": "secret call title"}}},
            {"id": 32, "type": "PipeWire:Interface:Node", "info": {"props": {"media.class": "Stream/Output/Audio", "application.name": "Firefox"}}},
            {"id": 33, "type": "PipeWire:Interface:Node", "info": {"props": {"media.class": "Audio/Source", "node.name": "mic"}}}
        ]));
        assert_eq!(s.apps(), ["vesktop", "webrtc voiceengine"]);
        s.apply(
            &json!([{"id": 31, "type": "PipeWire:Interface:Node", "info": {"state": "running"}}]),
        );
        assert_eq!(s.apps().len(), 2, "an update without props keeps the node");
        s.apply(&json!([{"id": 31, "info": null}]));
        assert!(s.apps().is_empty());
    }

    #[test]
    fn a_stream_that_only_holds_the_mic_does_not_count() {
        let mut s = Streams::default();
        s.apply(&json!([
            {"id": 87, "type": "PipeWire:Interface:Node", "info": {"state": "suspended", "props": {"media.class": "Stream/Input/Audio", "application.name": "qemu-system-x86_64"}}}
        ]));
        assert!(s.apps().is_empty(), "suspended: the emulator holds the mic");
        s.apply(
            &json!([{"id": 87, "type": "PipeWire:Interface:Node", "info": {"state": "running"}}]),
        );
        assert_eq!(s.apps(), ["qemu-system-x86_64"]);
        s.apply(&json!([{"id": 87, "type": "PipeWire:Interface:Node", "info": {"state": "idle"}}]));
        assert!(s.apps().is_empty(), "idle: paused, not recording");
    }
}
