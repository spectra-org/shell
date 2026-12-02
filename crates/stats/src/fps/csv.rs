//! MangoHud's CSV log: a few system-info lines, then the header
//! `fps,frametime,cpu_load,…`, then one row per sample. Only `fps` and
//! `frametime` (ms) are read, found by name so new columns don't matter.

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Columns {
    fps: usize,
    frametime: usize,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Row {
    pub fps: f32,
    pub frametime_ms: f32,
}

/// The column header, `None` for any other line.
pub fn header(line: &str) -> Option<Columns> {
    let names: Vec<&str> = line.trim().split(',').map(str::trim).collect();
    if names.first() != Some(&"fps") {
        return None;
    }
    let frametime = names.iter().position(|n| *n == "frametime")?;
    Some(Columns { fps: 0, frametime })
}

/// A sample row; `None` for anything else (a cut line, text, a negative or
/// absurd value).
pub fn row(cols: Columns, line: &str) -> Option<Row> {
    let fields: Vec<&str> = line.trim().split(',').collect();
    let num = |i: usize| -> Option<f32> {
        let v: f32 = fields.get(i)?.trim().parse().ok()?;
        (v.is_finite() && (0.0..100_000.0).contains(&v)).then_some(v)
    };
    Some(Row {
        fps: num(cols.fps)?,
        frametime_ms: num(cols.frametime)?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_header_and_rows() {
        assert_eq!(header("os,cpu,gpu,ram,kernel,driver,cpuscheduler"), None);
        let c = header("fps,frametime,cpu_load,gpu_load,cpu_temp\n").unwrap();
        assert_eq!(
            row(c, "143.9,6.95,40,97,61"),
            Some(Row {
                fps: 143.9,
                frametime_ms: 6.95
            })
        );
        assert_eq!(row(c, "143.9"), None);
        assert_eq!(row(c, "x,1"), None);
        assert_eq!(row(c, "-1,2"), None);
        // Columns by name.
        let c = header("fps,cpu_load,frametime").unwrap();
        assert_eq!(row(c, "60,10,16.6").unwrap().frametime_ms, 16.6);
        assert_eq!(header("fps,cpu_load"), None);
    }

    #[test]
    fn reads_a_real_mangohud_0_8_4_log() {
        // From vkcube under spectra-mangohud (lavapipe).
        let log = "os,cpu,gpu,ram,kernel,driver,cpuscheduler\n\
NixOS 26.11 (Zokor),AMD Ryzen 9 9950X3D 16-Core Processor,llvmpipe (LLVM 21.1.8, 256 bits),63397476,7.3.1,,powersave\n\
fps,frametime,cpu_load,cpu_power,gpu_load,cpu_temp,gpu_temp,gpu_core_clock,gpu_mem_clock,gpu_vram_used,gpu_power,ram_used,swap_used,process_rss,cpu_mhz,elapsed\n\
2621.64,0.38144,29.2986,0,0,52,50,600,3000,0.0155296,28,13.044,6.764,0,5433,100430996\n";
        let mut lines = log.lines();
        let cols = lines.find_map(header).unwrap();
        let r = row(cols, lines.next().unwrap()).unwrap();
        assert_eq!((r.fps, r.frametime_ms), (2621.64, 0.38144));
    }
}
