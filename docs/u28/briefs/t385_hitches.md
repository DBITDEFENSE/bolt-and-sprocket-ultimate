# Brief T-385: hold 60 FPS and above, always (the owner's list, item 1)

"Remove the one-off hitches that are left (a squad bot's first shots, a spawn tick, a survivor getting back up) and
measure on a real graphics card instead of on the CPU alone."

Read `docs/PERFORMANCE.md`, DECISIONS on the omni shadows (T-258) and the earlier hitch work, `tools/tick_perf.sh`,
`gravelight/tools_src/perf_map00.gd`.

1. **Find each hitch by measurement, headless first.** A tool (`gravelight/tools_src/hitch_probe.gd`, its own `_qa_`
   profile) that plays a real Map 0 round with squad bots and logs every frame over 16.7 ms with what happened in it
   (a per-frame record of the events: a bot's first shot of each weapon, a spawn tick, a revive, a first sound, a
   first particle, a first decal, a script or scene loaded: hook `ResourceLoader` use and `load()` sites you find).
   The three the owner names first; then whatever else the list shows. First-use costs (a shader, a mesh, a sound,
   a script compiled on first use) are the usual cause: warm them at load behind the loading screen, spread a spawn
   tick over frames, do not hide them.
2. **Before and after**: the count and the worst of frames over 16.7 ms in the same seeded 5 minutes, and the cost
   of what you added to the loading time.
3. **The real graphics card.** Not allowed yet (no rendered windows on the owner's PC without their word). Build the
   bench so it is one command when allowed (`tools/gpu_bench.sh`: the same seeded round in a real window,
   off-screen and silent, frame times from the engine, a short report), check it under WSL + Xvfb with the lock
   (software, so only that it runs and reports), and do not claim a GPU number. Shader compilation hitches only
   show on a real card: list in your note what the headless probe cannot see.

Files: your tools, the load-time warm-up where the game already has one, the smallest change at each hitch's source.
Not the jet's start (T-380). Tests `test_u28_hitches.gd`; `smoke_bots_*`, `smoke_map00*` stay green.
