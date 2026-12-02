//! GPU details for the game overlay: the card's hwmon (temperature
//! "edge", clock "sclk", power) and amdgpu's VRAM counters. Each value is
//! `None` when its file is missing (NVIDIA has none of them in sysfs).

use std::path::{Path, PathBuf};

use spectra_core::model::GpuDetail;

const GIB: f32 = 1024.0 * 1024.0 * 1024.0;

fn num(p: &Path) -> Option<f64> {
    std::fs::read_to_string(p).ok()?.trim().parse().ok()
}

fn hwmon(card: &Path) -> Option<PathBuf> {
    std::fs::read_dir(card.join("device/hwmon"))
        .ok()?
        .flatten()
        .map(|e| e.path())
        .min()
}

/// `<kind><n>_input` whose `<kind><n>_label` is `label`, else `<kind>1_input`.
fn labelled(h: &Path, kind: &str, label: &str) -> Option<f64> {
    for n in 1..=8 {
        let l = std::fs::read_to_string(h.join(format!("{kind}{n}_label")));
        if l.is_ok_and(|l| l.trim() == label) {
            return num(&h.join(format!("{kind}{n}_input")));
        }
    }
    num(&h.join(format!("{kind}1_input")))
}

pub fn read_detail(card: &Path) -> Option<GpuDetail> {
    let h = hwmon(card);
    let dev = card.join("device");
    let d = GpuDetail {
        temp_c: h
            .as_deref()
            .and_then(|h| labelled(h, "temp", "edge"))
            .map(|m| (m / 1000.0) as f32),
        clock_mhz: h
            .as_deref()
            .and_then(|h| labelled(h, "freq", "sclk"))
            .map(|hz| (hz / 1e6) as f32),
        power_w: h
            .as_deref()
            .and_then(|h| num(&h.join("power1_average")).or_else(|| num(&h.join("power1_input"))))
            .map(|uw| (uw / 1e6) as f32),
        vram_used_gb: num(&dev.join("mem_info_vram_used")).map(|b| b as f32 / GIB),
        vram_total_gb: num(&dev.join("mem_info_vram_total")).map(|b| b as f32 / GIB),
    };
    (d != GpuDetail::default()).then_some(d)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_amdgpu_hwmon_and_vram() {
        let d = tempfile::tempdir().unwrap();
        let card = d.path().join("card1");
        let h = card.join("device/hwmon/hwmon3");
        std::fs::create_dir_all(&h).unwrap();
        let w = |n: &str, v: &str| std::fs::write(h.join(n), v).unwrap();
        w("temp1_label", "edge\n");
        w("temp1_input", "71000\n");
        w("temp2_label", "junction\n");
        w("temp2_input", "88000\n");
        w("freq1_label", "sclk\n");
        w("freq1_input", "2480000000\n");
        w("power1_average", "278000000\n");
        std::fs::write(card.join("device/mem_info_vram_used"), "12025908428").unwrap();
        std::fs::write(card.join("device/mem_info_vram_total"), "25769803776").unwrap();
        let g = read_detail(&card).unwrap();
        assert_eq!(g.temp_c, Some(71.0));
        assert_eq!(g.clock_mhz, Some(2480.0));
        assert_eq!(g.power_w, Some(278.0));
        assert!((g.vram_used_gb.unwrap() - 11.2).abs() < 0.01);
        assert_eq!(g.vram_total_gb, Some(24.0));
        assert_eq!(read_detail(&d.path().join("card9")), None);
    }
}
