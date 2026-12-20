use super::*;

fn per_output() -> WorkspaceScheme {
    WorkspaceScheme::PerOutput([("eDP-1".to_string(), (1, 10))].into())
}

#[test]
fn the_scheme_picks_the_strategy_on_auto() {
    let mut r = Rescue::default();
    let picked = |r: &mut Rescue, mode, scheme: &WorkspaceScheme| {
        r.strategy(mode, scheme)
            .map(|s| s as *mut dyn Strategy as *mut () as usize)
    };
    let ws = std::ptr::addr_of!(r.workspaces) as usize;
    let win = std::ptr::addr_of!(r.windows) as usize;
    assert_eq!(
        picked(&mut r, Mode::Auto, &WorkspaceScheme::Global),
        Some(ws)
    );
    assert_eq!(picked(&mut r, Mode::Auto, &per_output()), Some(win));
    assert_eq!(picked(&mut r, Mode::Workspaces, &per_output()), Some(ws));
    assert_eq!(picked(&mut r, Mode::Windows, &per_output()), Some(win));
    // Windows without ranges to slot into: as workspaces.
    assert_eq!(
        picked(&mut r, Mode::Windows, &WorkspaceScheme::Global),
        Some(ws)
    );
    assert_eq!(picked(&mut r, Mode::Off, &per_output()), None);
}

#[test]
fn only_auto_and_windows_ask_for_the_scheme() {
    assert!(Mode::Auto.needs_scheme() && Mode::Windows.needs_scheme());
    assert!(!Mode::Workspaces.needs_scheme() && !Mode::Off.needs_scheme());
}
