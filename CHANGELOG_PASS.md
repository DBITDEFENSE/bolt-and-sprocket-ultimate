# Claude Zombies immersion pass

Branch `pass/immersion-overhaul` starts at `e9dc80cfd` in the standalone Gravelight worktree. The pass stays on this branch. Existing campaign changes in the starting revision remain in place.

## Phase 0 · Inventory and baseline

- [Model audit](docs/AUDIT_MODELS.md) separates live and gallery models and links the three detailed inventories. The existing art source is the project-owned fitted Winder and cast pipeline. It requires no hosted conversion, license purchase or external installer.
- [Benchmark](docs/PERF_BASELINE.md) uses the real campaign, local ENet and a fixed seed. Slot zero and the first client render offscreen. Remaining peers are headless to avoid measuring four competing renderers. The 5090 in this machine is outside the requested mid-range hardware class. A short debug horde sample cannot certify a continuous 30-round playthrough.
- The profile measures the existing Medium settings at 1080p. User profile and settings writes are redirected to benchmark-specific paths. Early calibration at desktop resolution was discarded.
- The Deep's 35 generated interaction checks passed. Preserve their positions. Other uncertain or unreachable probes are listed in the interaction audit.
- A preliminary loopback run exposed client flag conversion errors on Groom Lake and oversized unreliable world snapshots. Investigate during phase 5. Script and engine warnings are recorded separately from GUT assertion outcomes.

- The unmodified suite reports 3,860 passing tests in 368 scripts. The first three-seat cold start lost a peer. The benchmark now grants ENet a longer loading timeout, and can repeat the client's ready signal before play. This does not alter game settings. Renderer teardown warnings and the Groom Lake client errors were visible on the original revision.
