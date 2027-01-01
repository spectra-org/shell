# tools: notes for agents
Read the root AGENTS.md first (safety rules: live checks).

## Live tests
- A `tools/*-live-test` (and `tools/app-entries-test`) runs on `tools/lib/live.sh` (199): it holds the tool fetch, the sandbox and device jail, the private system bus, the nested Hyprland, the shell start, the pointer and keyboard, and the checks. **A new live test uses it** and keeps only its own setup (`run.sh`) and steps (`scenario.sh`); what a second test needs goes into `tools/lib/live/`, never a copy.
- Check the graph with `expect_graph <node|contract@n>…`, naming only what the test is about.
- The nested Hyprland's safety rules live in `tools/demo/stage.sh` (`hypr_up`); change them there.

## Router check
`tools/router-test/load.sh`: one file per contract group in `probes/` (`commands_<group>` for the probe, `check_<group>` for the verdict); a new contract: a group file and its name in `groups`.
