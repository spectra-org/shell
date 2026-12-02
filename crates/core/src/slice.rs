//! A feature's part of `state`: published as `Event::Slice`, kept by the
//! server under the part's key and sent to clients as `state.<key>`. The
//! core knows no part; the type names its key.

use std::any::Any;
use std::fmt;
use std::sync::Arc;

use serde::Serialize;
use serde_json::Value;

/// A type that is one key of `state`.
pub trait Part: Serialize + Send + Sync + 'static {
    const KEY: &'static str;
}

/// `part!(BarInfo = "bar")`: `BarInfo` is `state.bar`.
#[macro_export]
macro_rules! part {
    ($t:ty = $k:literal) => {
        impl $crate::slice::Part for $t {
            const KEY: &'static str = $k;
        }
    };
}

/// Inside `impl Feature`: `parts!(LockInfo, LockRequest)`, the feature's
/// parts with their defaults (`Feature::defaults`).
#[macro_export]
macro_rules! parts {
    ($($t:ty),+) => {
        fn defaults(&self) -> Vec<$crate::slice::Slice> {
            vec![$($crate::slice::Slice::default_of::<$t>()),+]
        }
    };
}

/// One part, as JSON for the state and typed for a feature reading another's.
#[derive(Clone)]
pub struct Slice {
    key: &'static str,
    json: Arc<Value>,
    typed: Arc<dyn Any + Send + Sync>,
}

impl Slice {
    pub fn new<T: Part>(v: T) -> Slice {
        let json = serde_json::to_value(&v).expect("a part serializes");
        Slice {
            key: T::KEY,
            json: Arc::new(json),
            typed: Arc::new(v),
        }
    }

    pub fn default_of<T: Part + Default>() -> Slice {
        Slice::new(T::default())
    }

    pub fn key(&self) -> &'static str {
        self.key
    }

    pub fn json(&self) -> &Arc<Value> {
        &self.json
    }

    pub fn get<T: Part>(&self) -> Option<&T> {
        self.typed.downcast_ref()
    }
}

impl PartialEq for Slice {
    fn eq(&self, o: &Slice) -> bool {
        self.key == o.key && self.json == o.json
    }
}

impl fmt::Debug for Slice {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{}: {}", self.key, self.json)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[derive(Serialize, Default, PartialEq, Debug)]
    struct Probe {
        n: u8,
    }
    part!(Probe = "probe");

    #[test]
    fn typed_and_json() {
        let s = Slice::new(Probe { n: 3 });
        assert_eq!(s.key(), "probe");
        assert_eq!(**s.json(), serde_json::json!({"n": 3}));
        assert_eq!(s.get::<Probe>(), Some(&Probe { n: 3 }));
        assert_ne!(s, Slice::default_of::<Probe>());
    }
}
