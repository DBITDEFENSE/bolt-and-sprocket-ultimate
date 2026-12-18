# One Front - Section 3

The Inn stays at the origin. Kaltenbrunn sits 190 m east and 150 m south. See [the route guide](../WORLD_LINKS.md) for setup and tests.

The physical road check covered 207.3 m in both directions, the 59.4 m training ring and 14 spawn routes. A follower went to the mine in 50.0 s and returned in 41.9 s. Starting with both gates shut from the other side took 42.6 s outbound and 51.8 s back. One escort spent 2,250 once. No horde was active during those timing runs.

Train checks passed 21 assertions with the bot. Two actual loopback processes confirmed a shared ride and different landing positions. A separate loopback smoke on round 25 saw the same four walkers on each side. Another fixture with four stationary players apportioned a full 24 as 12 and 12. The final targeted guard, chart inputs, allocation, train and valley suite passed 10/10 tests and 442 assertions.

## Render check

RTX 5090, 1920 x 1080 Low, off-screen Vulkan. These samples were taken while other headless suites were using the machine. The split fixture froze the four player slots and used a free camera. Real-time wall intervals are reported despite the test's fixed simulation delta.

| Camera | Median ms | P95 ms | Mean draws |
|---|---:|---:|---:|
| Minehead | 12.94 | 14.57 | 835 |
| Inn | 16.91 | 19.44 | 1717 |
| Switch | 14.59 | 15.90 | 1296 |
| Split, round 25 | 23.15 | 37.82 | 942 |

This misses the 16.67 ms target. No claim of min-spec or browser performance. The [captures](../../morning/screenshots/u39/) include the in-game squad overlay. Vulkan reported light unpairing errors on scene teardown. The first long soak began before a bot planning guard was added for disconnected districts. A separate one-round rerun reached round 2 without navigation errors. Keep the before/after caveat in the final report.

Still to verify end to end are progression of both eggs, a reconnect from a separate device, the browser packs, sustained four-player performance and the full soak. The measure here is a development checkpoint. Do not use it to change the default map.
