# Open issues

- Photoreal faces, cloth, wounds and hand anatomy are limited by the existing meshes and texture atlases. See [the character audit](part3_playtest.md). No third-party downloads.
- **2.9** All four stations cleared 60 FPS on average at 720p. Late horde rate fell from 120.5 to 79 after 88 kills. Some individual frames missed 16.7 ms. Recheck 4.7. Godot still logs existing light-unpairing errors on scene teardown. A failed native pipeline cache was retained with .bak-20261217 in the user Vulkan cache. A clean cold render with Safe mode alone needs confirmation.
- **4.7** The 60 FPS floor remains unverified. In the three-bot run 906/3,900 frames exceeded 16.67 ms after the first warm pass. A 200 ms transient remains unexplained. Profile CPU/render synchronization on the target build and hardware. Keep the driver-safe two-worker retry optional.
