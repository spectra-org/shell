//! Recorder adapters. A new recorder is one file here plus its name in
//! `config::RECORDERS`.

use std::sync::Arc;

use crate::recorder::Recorder;

pub(crate) mod gpu_screen_recorder;

pub const NAMES: &[&str] = crate::config::RECORDERS;

pub fn recorder(name: &str) -> Option<Arc<dyn Recorder>> {
    match name {
        gpu_screen_recorder::NAME => Some(Arc::new(gpu_screen_recorder::Gsr::new())),
        _ => None,
    }
}

#[cfg(test)]
mod tests {
    #[test]
    fn every_name_has_an_adapter() {
        for name in super::NAMES {
            assert_eq!(super::recorder(name).unwrap().name(), *name);
        }
        assert!(super::recorder("obs").is_none());
    }
}
