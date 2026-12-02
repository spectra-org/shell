# 071 Async runtime: smol instead of tokio
Status: done · Source: you (2026-11-20) + inferred

**Decision:** the daemon and every crate drop tokio for the smol family (async-executor, async-io, async-process, async-net, async-fs, blocking, futures-lite) (you: "if possible remove huge deps like tokio and replace with stuff like smol"). zbus and oo7 switch to their async-io backends, so one runtime family remains, not two.

**How (inferred):**
- One facade, `spectra_core::rt`, owns the runtime: `spawn` (a `JoinHandle` that detaches on drop and yields `Result<T, JoinError>`, as before), `spawn_blocking`, `block_on`, `time` (`sleep`, `sleep_until`, `timeout`, `interval`, `Instant`), `sync` (`broadcast`, `mpsc`, `oneshot`, `watch`, `Notify`), `JoinSet`, and a `select!` macro (branches `pat = future [, if cond] => body`, `else`; a branch whose pattern doesn't match is disabled, as before). Crates use only this facade, so the runtime is swappable in one place and crates keep depending on `spectra-core` alone.
- The API keeps tokio's names and meanings where the code relied on them (broadcast lag and `Lagged(n)`, sync `send`, `subscribe`; watch `changed`; mpsc `recv` → `Option`). Own small implementations where smol has no match (broadcast, watch, oneshot, Notify, JoinSet).
- Tests: `#[spectra_core::rt::test]` and `#[spectra_core::rt::test(paused)]` (a tiny proc-macro crate `spectra-macros`, no syn). `paused` is a virtual clock that jumps to the next timer when nothing can run, like tokio's `start_paused`, so the 170-odd timing tests stay instant and exact.
- The daemon runs the executor on the main thread plus a few workers (as tokio's multi-thread runtime did), so one blocking call doesn't stall everything.

**Flaws:** own code for the sync primitives and the test clock (tested, but ours to keep); `select!` polls in turn from a rotating start instead of tokio's random order; zbus's async-io backend runs its own executor thread. Gains are compile time and binary size more than runtime speed (numbers in Built).

**Open:** none.

**Built (2026-11-20, branch smol):**
- `spectra_core::rt` (`crates/core/src/rt/`) with its own tests (paused clock, timers in order, `advance`, interval Delay, `reset`, broadcast lag/close, watch, oneshot, Notify permit, abort/panic → `JoinError`, detached handles keep running, `spawn_blocking` holds the clock, `JoinSet`, `select!` turns, refuted patterns, `if`/`else`, `?` in bodies). `crates/macros`: `#[rt::test]` / `#[rt::test(paused)]`.
- Every crate moved over mechanically (same names), tokio and futures-util gone from every Cargo.toml; zbus `default-rt`, oo7 `async-std` (its async-io backend), `async-signal` for SIGTERM/SIGINT/SIGHUP in the binary. Process code: async-process has no `process_group`/`pre_exec`, so those commands are built as `std::process::Command` and converted; `Child::id()` is a plain pid (the recorder checks `try_status()` before signalling, so a reaped pid is never signalled); `wait()` is `status()`. `into_split()` became a clone of the stream (smol streams are shared handles). `BoxFuture` is `rt::BoxFuture`.
- Daemon: `rt::block_on` runs the main future plus 1–3 worker threads (cores, clamped 2–4 in all).
- Paused test clock: before a jump it waits 200 µs for wake-ups from other threads (zbus, processes, the blocking pool), then jumps to the earliest timer; it doesn't jump while `spawn_blocking` work is out.
- Notification tests: zbus's async-io backend runs the connection on its own thread, so a method call can reach the server before its object server runs, and such a call gets no reply at all (tokio ran both in one thread, so it never happened). The harness now tries each readiness call with a 100 ms timeout. Production is not affected: the interface is served before the name is requested, and the bus routes calls only after that.
- Numbers (release build of `spectra`, clean, this machine): binary 23.5 MB → 22.6 MB; build time about the same (29 s → 30 s, other crates dominate: ring/rustls for ureq, chrono-tz, regex (rrule, gaming), clap, icalendar); distinct crates 208 → 235 (smol is many small crates; tokio was one big one). futures-util and regex stay in the tree anyway (oo7/ashpd and rrule pull them).
- Checked: `cargo test --workspace` 3 times clean, clippy `-D warnings`, fmt; a live `spectra shell` with a temp socket/config/state (modules off): state served, config hot reload, SIGTERM stops daemon and qs.
- Untested live: notifications on the real session bus (off in live checks), calendar sync against radicale, recording.
