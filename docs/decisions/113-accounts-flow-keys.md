# 113 Accounts steps: keys, focus and auto-advance
Status: done (merged 2026-11-24) · Source: you (2026-11-24: "When I select something, I want to go to the next step without having to hit the next button if it's clear, and Enter should do something too") + inferred (marked)

**Decision:** one kit helper, `AccountFlow` (shell/designs/minimal/accounts), used by every app's add / sign-in steps (music, calendar, home, vault):
- **Focus:** a step's first field takes focus when the step (or what it shows: the sign-in method, the vault's code/secret) changes; with no field the steps take focus so the keys still work.
- **Enter:** in a field it moves to the next field; in the last one, or on a step without fields, it runs the primary button when it is enabled. **Esc** runs the tonal button (Back, Cancel, the vault's Later).
- **Auto-advance:** picking a single choice that needs nothing else goes on at once (music and calendar kind; vault bitwarden.com / .eu). A choice that shows more on the same step (Self-hosted, Paste a token) only focuses its field.
- **Not for a browser sign-in (inferred):** picking "In the browser" (home, music's Audiobookshelf) does not start it; that would open a browser on a misclick. Enter or the button does.
- **Untested server step (inferred):** Enter there runs Test connection and goes on once it passes; the button stays as it was (disabled until tested or skipped).
- **Codes:** the vault's code field sends six digits (authenticator or email; spaces ignored) without Enter (`fullCode` in accounts.js).
- **Narrow page (inferred):** Esc on an account's detail goes back to the list.
- Probe: `nix develop -c tools/accounts-keys-test/run.sh` (real key presses on the music and vault steps, private Xvfb).

**Flaws:**
- Fields are found by walking the step's items (anything visible and enabled with an `input`); a field in a Loader or a popup would be missed.
- The six-digit rule guesses the length; a new-device code of another length still needs Enter.
- The test-step logic stays copied in music, calendar and home (it was before).

**Open:**
- Your live test in each app.
- Ideas, not built: arrow keys to move between choice tiles, Tab focus rings on the tiles, a shared test-step block, refocusing the field an error is about.
