# 028 Which GPU the stats show
Status: done · Source: inferred (you: "fix the gpu thing")

**Decision:** By default, the card with the **largest total VRAM** (`mem_info_vram_total`). Override: `[stats] gpu = "card1"`.
**Why:** Your machine has `card0` = Ryzen iGPU (no displays, idle) and `card1` = RX 9070 (all 3 monitors). The old code read `card0`, so it showed 0%. The discrete GPU has the most VRAM on nearly every machine, including laptops where the displays hang off the iGPU.

**Flaws:**
- `cardN` numbers can change between boots or kernels. A future override should match by PCI address or name, not `cardN`.
- AMD-only sysfs (`gpu_busy_percent`). NVIDIA/Intel show `--` (016: no crash).
- Multi-dGPU setups get one card only. Fine for now.
