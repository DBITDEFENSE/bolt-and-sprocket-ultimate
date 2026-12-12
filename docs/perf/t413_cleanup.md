# T-413: the 2026-12-11 efficiency pass (static audit, no rendered run)

A read-only audit of the game's per-frame paths against the earlier passes (T-258 ShadowBudget, T-265, T-266,
T-281/T-283), plus the owner's own play logs (`%LOCALAPPDATA%\ClaudeZombies\game\logs\`, the game's user://logs). Only same-behaviour
changes were made; anything that trades looks for speed is listed for the owner.

## Changed (same behaviour, less work)

| What | Where | Why |
|---|---|---|
| Reload: the dropped mag and the fresh mag are copied without `Node.duplicate()` | `weapon_holder.gd` `_copy_part` | duplicate() reads each mesh's property list, which asks the render server for instance shader parameters: with the render thread separate (the launcher's default) the main thread waits for the render thread, twice a reload. The owner's last two sessions logged ~790 "RenderingServer synchronizations on every frame" warnings each, every backtrace in `_spawn_debris` / `_set_prop`. A part that is only Node3D / Marker3D / MeshInstance3D (no script, group or `instance uniform` shader) is copied by hand; others (the Ashlight's capsule) still use duplicate(). `test_cleanup_2026_12.gd` compares the copy with duplicate() for every gun. |
| Data table lookups build the assert message only on a miss | `autoload/data.gd` `table()` | A debug build formats an assert's message on every call; `GLData.table` runs ~100-300 times a frame. |
| Zone lookups walk one cached list | `world/zone_volume.gd` | Map 0 has ~100 ZoneVolumes; each lookup copied the group array and called `contains()` per volume (zombie roam checks, holdouts per player per frame, spawns, bot thinks). The cache keeps the group's tree order (first match still wins) and is rebuilt when a volume enters, joins or leaves. |
| "Any zones on this map?" checks | player, bounds_guard, zombie_director, zip_line, jet_flight, bot_rocket_jump, horse(s), motorcycle, sherman | `get_first_node_in_group(...) != null` instead of copying the whole group to test for empty. |
| The Use cone keeps its query and sphere | `player.gd` `_cone_interactable` | A new PhysicsShapeQueryParameters3D and SphereShape3D (a physics-server shape) every tick the look ray missed. |
| NPC breath reads each map's frost settings once | `people/npc_life.gd` `cold_at` | A file read and a JSON parse every time an NPC had moved 3 m. |
| Kaltenbrunn's depth grade writes the Environment only when a value differs | `map01_kaltenbrunn/depth_grade.gd` | Six render-server updates a frame even standing still. |
| Two script-error floods fixed | `bots/player_bot.gd` `status_text`, `flak_line/flak_emplacement.gd` `engaged_ship` | An `is` test / cast on a freed vehicle or ship: 1,973 and 93 errors (each with a backtrace) in one of the owner's sessions. |

## Not changed (small gain, or a risk not worth it in a cleanup)
- Moments: `_hide_layers` still searches the whole tree for CanvasLayers (~3.7 ms, up to 6 times a match) and the
  still is a blocking frame grab. A node_added registry would cost a call per node added all match long.
- The Bellringer start's two `find_children` (~7 ms once a special round).
- Zombies' `_nearest_player` / `_active_lure` group copies (one small array per chasing zombie per tick): a per-frame
  cache can go stale inside one physics frame (players freed or added), which unit tests do.
- The weapon bar's per-frame model build and two HUD `queue_redraw()` calls a frame.

## For the owner (trade-offs)
1. **Play a release build.** The launcher and Play.bat start `Godot_v4.7.2-stable_win64.exe`, the editor binary: every
   GDScript debug check, assert and error backtrace runs in play. A release export template removes all of that
   (needs a test pass; the exports in `build/` are from November).
2. LightRange and OcclusionWalls are only on for Low and Medium: on High and Ultra all ~178 unshadowed Map 0 omnis reach
   the renderer.
3. Ultra keeps cube omni shadows (4 cube-shadowed lamps at 24 views).
4. FlickerLight samples noise and writes energy every frame for 65 lamps (0.12 ms): a lower rate for far lamps would
   change the look slightly.
5. Already the owner's call from T-265/T-281/T-283: coarser animation in view, hitboxes at the physics rate, 2-ray
   feet, bot think cost.
