# 006 Context-aware shell
Status: accepted · Source: you

**Decision:** The shell reacts to what's happening: game launched, screen share started, notifications, and more.
**Why:** Your words: "react to all kinds of apps starting or notifications happening".

**Flaws:**
- "React" mixes two very different things:
  - *visual* changes (shell UI)
  - *automations* (DND, gamemode, CPU governor, etc.)
  They may belong in different places. See 007.
- Only 3 reactions were ever named. The rest is vague.

**Open:** reactions list → 020.
