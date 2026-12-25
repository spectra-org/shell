# A home-manager switch from build A to build B while music plays, in a NixOS VM.
# Checks: B plays on without a gap, systemd's main process is B and its own
# child, one hand-over only, and a stop lets B save and quit (no SIGKILL).
{
    pkgs,
    spectra-music,
}: let
    inherit (pkgs) lib;
    stubs = import ../stubs.nix {inherit lib;};

    # Another install of the same code: its own copy of the binary.
    musicB = pkgs.runCommand "spectra-music-b" {nativeBuildInputs = [pkgs.makeWrapper];} ''
        mkdir -p $out/bin
        cp ${spectra-music}/bin/.spectra-music-wrapped $out/bin/.spectra-music-wrapped
        makeWrapper $out/bin/.spectra-music-wrapped $out/bin/spectra-music \
          --set-default SPECTRA_MUSIC $out/bin/spectra-music \
          --prefix PATH : ${lib.makeBinPath [pkgs.mpv-unwrapped]}
    '';

    # The module's unit for `pkg`, as a unit file.
    unitFor = pkg: let
        c =
            (lib.evalModules {
                modules = [
                    stubs.hm
                    ../modules/home
                    {
                        _module.args.pkgs = pkgs;
                        programs.spectra.music = {
                            enable = true;
                            package = pkg;
                        };
                    }
                ];
            }).config;
    in
        pkgs.writeText "spectra-music.service"
        (lib.generators.toINI {listsAsDuplicateKeys = true;} c.systemd.user.services.spectra-music);

    # Three silent minutes of "music".
    tracks = pkgs.runCommand "vm-tracks" {nativeBuildInputs = [pkgs.ffmpeg-headless];} ''
        mkdir -p $out
        for i in 1 2 3; do
          ffmpeg -loglevel error -f lavfi -i "anullsrc=r=8000:cl=mono" -t 60 \
            -metadata title="Track $i" -metadata artist="Artist" -metadata album="Album" \
            -metadata track=$i $out/t$i.mp3
        done
    '';

    client = pkgs.writeScriptBin "music-client" ''
        #!${pkgs.python3}/bin/python3
        ${builtins.readFile ./music-client.py}
    '';
in
    pkgs.testers.runNixOSTest {
        name = "spectra-music-switch";
        nodes.machine = {
            virtualisation.memorySize = 2048;
            users.users.alice = {
                isNormalUser = true;
                uid = 1000;
                linger = true;
            };
            services.navidrome = {
                enable = true;
                settings = {
                    Address = "127.0.0.1";
                    Port = 4533;
                    MusicFolder = "/srv/music";
                };
            };
            systemd.tmpfiles.rules = ["C+ /srv/music - - - - ${tracks}"];
            environment.systemPackages = [client pkgs.curl];
            environment.etc = {
                "spectra-test/a.service".source = unitFor spectra-music;
                "spectra-test/b.service".source = unitFor musicB;
            };
        };

        testScript = ''
            import json, time

            def user(cmd):
                return machine.succeed(
                    "runuser -u alice -- env XDG_RUNTIME_DIR=/run/user/1000 "
                    "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus " + cmd)

            def sh(cmd):
                return user("sh -c " + json.dumps(cmd))

            def state():
                return json.loads(user("music-client state"))

            def main_pid():
                return int(sh("systemctl --user show -p MainPID --value spectra-music"))

            # Polls instead of fixed sleeps: a loaded host runs the VM slowly.
            def state_until(ok, timeout=60):
                end = time.time() + timeout
                while True:
                    s = state()
                    if ok(s) or time.time() > end:
                        return s
                    time.sleep(0.5)

            machine.wait_for_unit("navidrome.service")
            machine.wait_until_succeeds("curl -sf 127.0.0.1:4533/ping")
            machine.succeed("curl -sf -X POST -H 'content-type: application/json' "
                            "-d '{\"username\":\"admin\",\"password\":\"pw\"}' 127.0.0.1:4533/auth/createAdmin")
            machine.wait_for_unit("user@1000.service")

            sh("mkdir -p ~/.config/spectra ~/.config/systemd/user/spectra-music.service.d"
               " && printf 'pw\\n' > ~/.config/spectra/pw"
               " && printf 'enable = true\\n[[accounts]]\\nname = \"nd\"\\nurl = \"http://127.0.0.1:4533\"\\n"
               "username = \"admin\"\\npassword_file = \"/home/alice/.config/spectra/pw\"\\n' > ~/.config/spectra/music.toml"
               " && printf '[Service]\\nEnvironment=SPECTRA_MPV_ARGS=--ao=null\\n'"
               " > ~/.config/systemd/user/spectra-music.service.d/test.conf"
               " && ln -sfn /etc/spectra-test/a.service ~/.config/systemd/user/spectra-music.service"
               " && systemctl --user daemon-reload && systemctl --user start spectra-music")

            with subtest("A plays"):
                machine.wait_until_succeeds("runuser -u alice -- env XDG_RUNTIME_DIR=/run/user/1000 music-client state", timeout=60)
                user("music-client play")
                machine.wait_until_succeeds(
                    "runuser -u alice -- env XDG_RUNTIME_DIR=/run/user/1000 music-client state"
                    " | grep -q '\"playing\": true'", timeout=60)
                a = state_until(lambda s: s["position"] > 2)
                assert a["playing"] and a["position"] > 2, a
                assert main_pid() == a["pid"], (main_pid(), a)

            try:
                with subtest("the switch: sd-switch's reload, then the daemon's and the shell's"):
                    sh("ln -sfn /etc/spectra-test/b.service ~/.config/systemd/user/spectra-music.service"
                       " && systemctl --user daemon-reload && systemctl --user reload spectra-music")
                    sh("systemctl --user reload-or-restart spectra-music")
                    sh("systemctl --user reload-or-restart spectra-music")
                    machine.wait_until_succeeds(
                        "runuser -u alice -- env XDG_RUNTIME_DIR=/run/user/1000 music-client state"
                        " | grep -q spectra-music-b", timeout=30)
                    # Settle: a stray extra hand-over would show by now.
                    time.sleep(4)

                with subtest("B plays on as the unit's own main process"):
                    b = state_until(lambda s: s["playing"] and (s["index"], s["position"]) > (a["index"], a["position"] + 4))
                    print(a, b)
                    assert b["playing"], b
                    assert (b["index"], b["position"]) > (a["index"], a["position"] + 4), (a, b)
                    assert main_pid() == b["pid"], (main_pid(), b)
                    assert sh("systemctl --user is-active spectra-music").strip() == "active"
                    journal = sh("journalctl --user -u spectra-music --no-pager")
                    print(journal)
                    assert "not our child" not in journal, "systemd took B as an alien main process"
                    log = sh("cat ~/.local/state/spectra/music/service.log")
                    print(log)
                    handed = journal.count("handing over to a new service") + log.count("handing over to a new service")
                    assert handed == 1, f"{handed} hand-overs"

                with subtest("a stop lets B save and quit"):
                    sh("systemctl --user stop spectra-music")
                    journal = sh("journalctl --user -u spectra-music --no-pager")
                    assert "SIGKILL" not in journal, journal
                    log = sh("cat ~/.local/state/spectra/music/service.log")
                    assert "music: stopping" in log, log
            except Exception:
                # Services started by a hand-over log here, not to the journal.
                print(sh("cat ~/.local/state/spectra/music/service.log;"
                         " journalctl --user -u spectra-music --no-pager"))
                raise
        '';
    }
