# The demo video's story (149, 151) played and captured in a NixOS VM without
# a GPU: vgem gives the stage a render node and Mesa renders on it with
# llvmpipe (kms_swrast); the recorder runs as on a host (tools/sandbox, the
# device jail). Its key frames (and with `keep` the raw capture and the logs)
# are this derivation's; encoding is a plain derivation after it
# (nix/flake/demo.nix), which uses every core of the builder. Needs KVM.
{
    pkgs,
    demo-video,
    name,
    # "main": the ~88 s story; "smoke": a few seconds of the stage.
    scenario ? "main",
    # How many times slower the story plays (tools/demo/record --slow): llvmpipe
    # on 4 cores renders ~5 frames a second of it; at 25 times slower nearly every
    # one of the 60 (a pointer glide: 53 of 60 changed, as with a GPU).
    slow ? 1,
    # The raw capture and the logs too (record --keep).
    keep ? false,
    cores ? 4,
    # A failed run's outputs are kept (the derivation then succeeds), with the
    # vault's accessibility probes: for looking into a failure by hand.
    debug ? false,
}: let
    inherit (pkgs) lib;
in
    pkgs.testers.runNixOSTest {
        name = "spectra-demo-${name}";
        globalTimeout = 3 * 3600;
        nodes.machine = {
            boot.kernelModules = ["vgem"];
            hardware.graphics.enable = true;
            # A monospace font for kitty (the host has its own).
            fonts.enableDefaultPackages = true;
            virtualisation = {
                inherit cores;
                memorySize = 8192;
                diskSize = 4096;
                graphics = false;
            };
            users.users.demo = {
                isNormalUser = true;
                uid = 1000;
                linger = true;
                # vgem's nodes (its card node: llvmpipe's dumb buffers).
                extraGroups = ["video" "render"];
            };
            environment.systemPackages = [demo-video];
        };
        testScript = ''
            import datetime

            machine.wait_for_unit("user@1000.service")
            machine.succeed("install -d -o demo /home/demo/out")
            rc, output = machine.execute(
                "runuser -u demo -- env XDG_RUNTIME_DIR=/run/user/1000 DEMO_VGEM=1 DEMO_NO_ENCODE=1 "
                "DEMO_SCENARIO=${scenario} DEMO_SLOW=${toString slow} ${lib.optionalString debug "DEMO_VAULT_PROBE=1 "}"
                "demo-video --frames ${lib.optionalString (keep || debug) "--keep "}--out /home/demo/out 2>&1",
                timeout=datetime.timedelta(hours=2, minutes=30),
            )
            print(output)
            if rc != 0:
                print(machine.execute("tail -n 40 /home/demo/out/logs/*.log")[1])
            if rc != 0 and not ${
                if debug
                then "True"
                else "False"
            }:
                raise Exception(f"the recorder failed ({rc})")
            machine.copy_from_machine("/home/demo/out", "")
        '';
    }
