//! The `displays` state part from the service.

use spectra_core::displays::Export;
use spectra_core::model::{DisplaysInfo, OutputInfo, Trying, is_panel};

use super::profiles::{identity, summaries};
use super::service::Displays;

pub(super) fn build(d: &Displays) -> DisplaysInfo {
    // Numbers left to right (top to bottom on a tie); the ones off last.
    let mut order: Vec<usize> = (0..d.outputs.len()).collect();
    order.sort_by_key(|&i| {
        let s = &d.outputs[i].now;
        (!s.enabled, s.x, s.y, s.output.clone())
    });
    let mut outputs: Vec<OutputInfo> = order
        .iter()
        .enumerate()
        .map(|(n, &i)| {
            let o = &d.outputs[i];
            OutputInfo {
                output: o.clone(),
                key: identity(o, &d.outputs),
                number: u32::try_from(n + 1).unwrap_or(0),
                main: d.main.as_deref() == Some(o.name()),
                panel: is_panel(o.name()),
            }
        })
        .collect();
    outputs.sort_by(|a, b| a.output.name().cmp(b.output.name()));
    let now: Vec<_> = d.outputs.iter().map(|o| o.now.clone()).collect();
    let profile = d
        .set
        .as_deref()
        .and_then(|k| d.data.profiles.get(k))
        .map(|p| p.name.clone());
    DisplaysInfo {
        enable: d.cfg.enable,
        outputs,
        trying: d.trying.as_ref().map(|t| Trying {
            seq: t.seq,
            seconds: d.cfg.confirm().as_secs() as u32,
        }),
        profile,
        profiles: summaries(&d.data, d.set.as_deref()),
        new_set: d.new_set,
        loaded: d.loaded,
        include_line: d.backend.include_line(),
        main: d.main.clone(),
        main_from: d.main_from,
        identify_seq: d.identify_seq,
        export_lua: d.backend.export(&now, &d.outputs, Export::Native),
        export_nix: d.backend.export(&now, &d.outputs, Export::Nix),
        error: d.error.clone(),
        snapped: d.snapped.clone(),
    }
}
