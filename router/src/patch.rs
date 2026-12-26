//! State patches: an object merges key by key, anything else (arrays,
//! scalars, null) replaces. Unlike RFC 7386 null is a value, so keys are
//! never removed: a contract's state has fixed keys and `null` means "none".
//! `merge` also merges two patches, so a slow consumer gets one patch.

use serde_json::{Map, Value};

/// Applies `patch` to `target` (or merges `patch` into an earlier patch).
pub fn merge(target: &mut Value, patch: &Value) {
    match (target, patch) {
        (Value::Object(t), Value::Object(p)) => {
            for (k, v) in p {
                match t.get_mut(k) {
                    Some(old) => merge(old, v),
                    None => {
                        t.insert(k.clone(), v.clone());
                    }
                }
            }
        }
        (t, p) => *t = p.clone(),
    }
}

/// The smallest patch that turns `old` into `new`; `None` when equal.
/// Keys only in `old` stay (patches never remove keys).
pub fn diff(old: &Value, new: &Value) -> Option<Value> {
    match (old, new) {
        (Value::Object(o), Value::Object(n)) => {
            let mut out = Map::new();
            for (k, nv) in n {
                match o.get(k) {
                    Some(ov) => {
                        if let Some(d) = diff(ov, nv) {
                            out.insert(k.clone(), d);
                        }
                    }
                    None => {
                        out.insert(k.clone(), nv.clone());
                    }
                }
            }
            (!out.is_empty()).then_some(Value::Object(out))
        }
        (o, n) if o == n => None,
        (_, n) => Some(n.clone()),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn objects_merge_and_the_rest_replaces() {
        let mut s = json!({"a": {"x": 1, "y": 2}, "list": [1, 2], "cur": {"n": "home"}});
        merge(&mut s, &json!({"a": {"y": 3}, "list": [3], "cur": null}));
        assert_eq!(s, json!({"a": {"x": 1, "y": 3}, "list": [3], "cur": null}));
        merge(&mut s, &json!({"cur": {"n": "work"}}));
        assert_eq!(s["cur"], json!({"n": "work"}));
    }

    #[test]
    fn merged_patches_equal_both_applied() {
        let base = json!({"a": {"x": 1}, "b": 1, "c": null});
        let p1 = json!({"a": {"x": 2, "z": 1}, "b": {"deep": true}, "c": 5});
        let p2 = json!({"a": {"x": 3}, "b": {"more": 1}, "c": null});
        let mut one = base.clone();
        merge(&mut one, &p1);
        merge(&mut one, &p2);
        let mut both = p1.clone();
        merge(&mut both, &p2);
        let mut two = base;
        merge(&mut two, &both);
        assert_eq!(one, two);
    }

    #[test]
    fn diff_is_minimal_and_round_trips() {
        let old = json!({"on": true, "cur": {"n": "a", "s": 0.5}, "list": [1]});
        let new = json!({"on": true, "cur": {"n": "a", "s": 0.7}, "list": [1, 2]});
        let d = diff(&old, &new).unwrap();
        assert_eq!(d, json!({"cur": {"s": 0.7}, "list": [1, 2]}));
        let mut s = old.clone();
        merge(&mut s, &d);
        assert_eq!(s, new);
        assert_eq!(diff(&new, &new), None);
        assert_eq!(
            diff(&json!({"c": {"n": 1}}), &json!({"c": null})),
            Some(json!({"c": null}))
        );
    }
}
