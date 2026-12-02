//! The last stats samples per value, kept in the daemon so they
//! outlive the panel hiding, a shell reload and the game leaving the screen.

use spectra_core::model::StatsHistory;

/// Samples kept per value: two minutes at the 2 s tick (as the shell shows).
pub const SIZE: usize = 60;

pub fn push(h: &mut StatsHistory, cpu: Option<f32>, gpu: Option<f32>, ram: Option<f32>) {
    for (list, v) in [(&mut h.cpu, cpu), (&mut h.gpu, gpu), (&mut h.ram, ram)] {
        list.push(v);
        if list.len() > SIZE {
            list.drain(..list.len() - SIZE);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keeps_the_newest_size_samples() {
        let mut h = StatsHistory::default();
        for i in 0..(SIZE + 5) {
            push(&mut h, Some(i as f32), None, Some(1.0));
        }
        assert_eq!(h.cpu.len(), SIZE);
        assert_eq!(h.cpu[0], Some(5.0));
        assert_eq!(h.cpu[SIZE - 1], Some((SIZE + 4) as f32));
        assert_eq!(h.gpu.len(), SIZE);
    }
}
