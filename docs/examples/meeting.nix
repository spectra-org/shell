# A "meeting" mode (127), off unless you import this module next to your
# programs.spectra.shell settings: on while a voice app records from the
# microphone or a meeting app has the focus (window classes only), it holds
# the idle actions off, turns do not disturb on and pauses the players.
# nix flake check evaluates it with docs/examples/home.nix.
#
# The same in config.toml:
#   [modes.meeting]
#   label = "Meeting"
#   icon = "groups"
#   priority = 50
#   active_while = { any = [{ "audio.capture" = { app = ["vesktop", "discord", "teams-for-linux"] } }, { "focus.class" = ["zoom", "teams-for-linux"] }] }
#   stop_after_ms = 30000
#   set = { "idle.hold" = true, "notifications.dnd" = true }
#
#   [[rules]]
#   name = "meeting-pauses-music"
#   on = { "mode.start" = "meeting" }
#   then = [{ "media.pause" = {} }]
{
    programs.spectra.shell.settings = {
        modes.meeting = {
            label = "Meeting";
            icon = "groups";
            priority = 50;
            active_while.any = [
                {"audio.capture".app = ["vesktop" "discord" "teams-for-linux"];}
                {"focus.class" = ["zoom" "teams-for-linux"];}
            ];
            # Alt-tabbing away or a short mute does not end it.
            stop_after_ms = 30000;
            # Do not disturb only while it holds; your own switch again after.
            set = {
                "idle.hold" = true;
                "notifications.dnd" = true;
            };
        };
        rules = [
            {
                name = "meeting-pauses-music";
                on."mode.start" = "meeting";
                "then" = [{"media.pause" = {};}];
            }
        ];
    };
}
