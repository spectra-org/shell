# spectra-audio

The daemon's audio facts for reactions (decision 127). The shell owns the mixer and the OSD; this crate only tells rules which apps record from a microphone.

## How it works now
- Runs `pw-dump --monitor` (read-only, event-driven) and keeps the running PipeWire nodes of class `Stream/Input/Audio` (a suspended or idle one only holds the device), named by their app: `application.name`, `application.process.binary`, `application.id` from the node, else from its client. Media names and titles are never read.
- Publishes `Event::AudioCapture { apps, started }` on every change (lowercase app names).
- Registers `audio.capture` as a condition (`active_while = { "audio.capture" = { app = "vesktop" } }`, `app` one name or a list, matched without case) and as a trigger (one of them starts recording; data `{ "app": … }`).
- Without `pw-dump`: logged once, the condition never holds. A config reload kills its own `pw-dump` and starts a new one.

## Files
- `src/capture.rs`: the stream bookkeeping (pure); `src/watch.rs`: the `pw-dump` process and the reader (`follow`, the port the tests feed); `src/lib.rs`: the feature and its kinds.
