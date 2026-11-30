# T-295: the airfield west of Map 0, and the Ho 229 to repair

The owner (2026-11-29): "ON THE OPPOSITE SIDE OF THE MAP FROM THE V2 ROCKET CREATE AN AIR FIELD WITH TWO HANGARS WHERE
THE PLAYER CAN GO THERE AND GET PARTS NEEDED FOR HO229 AND EVENTUALLY THEY CAN USE ALL THE PARTS TO REPAIR THE JET AND
FLY IT".

Branch `claude/t295-airfield`. Map 0 is generated: everything about the airfield is
`gravelight/tools_src/gen_map00_airfield.gd` (`MapAirfieldGen`), called from `gen_map00.gd` beside `MapRocketGen` from
the same hooks; the runtime pieces are `gravelight/world/airfield/`. Regenerate with

    "$GODOT" --headless --audio-driver Dummy --path . --script res://gravelight/tools_src/gen_map00.gd

## Where and what

The V2 site is east (+X); the airfield is its mirror, west. Frame: +X east, +Z south.

| piece | where | notes |
|---|---|---|
| the gate `Door_Airfield` | west fence x -20, z 28..32 | two-leaf field gate (GateDoor), 1500, "The Airfield"; opens SCHNEISE, FLUGFELD and HALLE_EINS |
| zone SCHNEISE "The Firebreak" | x -44..-20, z 26.5..33.5 | trodden track with ruts, gateposts, a FELDFLUGPLATZ / KEIN ZUTRITT board, a lamp post, a felled spruce; on the old slab |
| zone FLUGFELD "The Airfield" | x -166..-44, z 5..77 | open ground (roam), tiled round the two hangars |
| runway | x -160..-50, z 61..71 | concrete, slab joints, swept snow, cream threshold bars (no numbers), edge lamps; 110 m |
| taxiway | x -76..-68, z 29..61 | packed snow from hangar one's mouth to the runway; an apron in front of both hangars |
| hangar one, zone HALLE_EINS | x -84..-60, z 11..29 | timber, 7 m walls, pitched roof on trusses, open front (20 m x 5.6 m, the sliding doors pushed aside); the Ho 229 stands in it on jacks; ammo box; indoor (no roam), a roof collider at 7 m |
| hangar two, zone HALLE_ZWEI | x -122..-98, z 11..29 | the same, shut; a small door `Door_Hangar2` (1000, `requires_flag airfield_power`); a barricaded window in its north wall with a window spawn; the port engine inside |
| field generator `AirfieldGenerator` | (-97, 0, 32) | hold Use 4 s once: flag `airfield_power`, hangar two's lamps on, its door buyable |
| control hut | x -58..-53, z 37..41 | solid; a glazed box on the roof, a lit window, a lantern, a bench; the canopy's crate in front |
| windsock, fuel bowser, pen, crater | (-52, 51), (-90, 39), (-140, 27), (-128, 55) | the pen is an empty dispersal bay under a net |
| the forest | round the field and the firebreak | 225 spruces, 46 birches, 61 bushes, 30 rocks (NatureRows, no shadows) |

**Spawns.** Nine edge pockets (one north of the firebreak, three north of the field, two west, three south; kind
"edge", `player_zone_only`), three snow risers on the field from round 4, the window in hangar two.

**The ground.** `LandscapeTerrain.DEFAULT_ANNEX` gains `Rect2(-175, -5, 130, 90)` (the 5 m lattice); a visible snow slab
covers it, colliders only under the field and its pockets. `MapRoot.drop_extra` keeps drops on the firebreak and the
field.

## The navmesh (why the field is its own region)

The map's bake lays its 0.25 m voxel grid from its source geometry's corner, (-60.4, -3.7, -70.4). Any collider of the
airfield in that bake moves the corner west, and since -60.4 is not exact in floats every cell edge of the map rounds a
little differently: the first tries lost the floor in front of three perk spots (the generator refused to save) and put
two of the V2 site's pieces on the navmesh. A `filter_baking_aabb` equal to the old bounds changes the bake too
(measured on master's generator alone). So the field, its walls, pockets and buildings are under their own
`NavigationAirfield` region (`MapAirfieldGen.bake_region`), which the map's bake never parses; the map's region gains
only the firebreak (on the old slab) and the gate. Three `NavigationLink3D`s (`AfMouthLink0..2`, z 28 / 30 / 32, 6 m
across x -44) join the regions at the firebreak's mouth.

Result against master's scene: the map's region has **7 polygons gone, all by the gate (x -18.4..-15.7), and 29 new on
the firebreak; nothing else changed**; its bounds are master's exactly. The airfield region has 257 polygons.

## The Ho 229

Model: `tools_src/blender/world/ho229.py` -> `assets/ours/world/ho229/model.glb` (ours, primitives and a lofted wing,
13.7 k triangles; no insignia, markings, numbers or text). A flying wing of 16.8 m span: a blunt nose, 34-degree sweep,
a shallow W trailing edge, two turbojets buried in the wing roots (intakes in the leading edge, nozzles over the
trailing edge with heat plates), a bubble canopy, tricycle gear; grey-green over light blue-grey, a lighter splinter
tone, red-brown primer patches, torn plywood near the port tip.

Parts (BuildablePart's `ho229` buildable, fixed spots in `MapAirfieldGen.PART_SPOTS`, each pickup shows the part's own
node out of the model on a stand, crate or pallet with a stencilled tag):

| part | where | tag |
|---|---|---|
| `ho_engine_l` the port turbojet | hangar two (behind the generator and its door) | TRIEBWERK L |
| `ho_engine_r` the starboard turbojet | the runway's far west end, on its stand | TRIEBWERK R |
| `ho_canopy` the canopy | the crate by the control hut | HAUBE - GLAS! |
| `ho_nose_gear` the nose gear leg | the grounds, by the hay wagon (open as soon as the grounds are) | BUGRAD |
| `ho_main_gear` the main gear legs | by the fuel bowser | FAHRWERK |

Taking a part sets the shared flag `part_<id>` (replicated); the banner counts n/5. At the jet (hold Use at the cockpit,
2.5 s each) the first part found and not fitted goes in: flag `ho229_fit_<id>`, the node shows, the jacks go once both
gear parts are in. With all five, `ho229_flyable` and "THE HO 229 IS REPAIRED". OBJECTIVES: a side quest "The Flying
Wing" (`objectives.json`, five steps on `zone_open FLUGFELD`, `airfield_power`, `ho229_found`, `ho229_fitted`,
`ho229_flown`).

## Contract for FLIGHT

`Ho229Airframe` (`gravelight/world/airfield/ho229.gd`, node `Gameplay/Ho229`, group `ho229`):

- `is_flyable() -> bool`, `parts_installed() -> Array[StringName]`, `install(part_id, force := false) -> bool`,
  signals `repaired`, `part_fitted(part_id)`; flags as above.
- When flyable the prompt is "Hold [F] to fly the Ho 229" (1 s hold) and `interact(player)` calls
  **`JetFlight.begin(player, airframe)`** (a static function on a global class named `JetFlight`, looked up through
  `ProjectSettings.get_global_class_list()`, so this branch compiles without it; until it exists the prompt reads "The Ho
  229 is repaired. Not ready to fly yet" and Use does nothing). Since the T-295 review the use runs on the host like any
  other (`net_local()` false); `JetFlight.begin` goes through the map's `JetHub`, which mirrors the start so the pilot's
  own machine flies and every other draws the jet. It sets flag `ho229_flown` first.
- `model_root() -> Node3D`: the GLB's root under the airframe (the visible jet; FLIGHT may reparent or move the
  airframe node itself).
- `anchor(name) -> Node3D`: empties in the model: `Seat` (the pilot's eye), `Gun_L` / `Gun_R` (cannon muzzles in the
  leading edge), `Exhaust_L` / `Exhaust_R` (nozzle exits, pointing +Z, i.e. aft), `Hardpoint_L` / `Hardpoint_R` (bomb
  racks under the wing), `NoseTip`, `TailCentre`.
- `set_solid(on)`: the airframe's own collider (three boxes, layer 1) and its use area on or off.
- `taxi_path() -> PackedVector3Array` (map frame): hangar one's spot (-72, 0, 19) -> out of the door (-72, 0, 35) -> the
  runway's centre line (-72, 0, 66) -> the take-off spot (-154, 0, 66). `takeoff_start()` = (-154, 0, 66),
  `takeoff_heading_deg()` = -90 (Node3D.rotation.y: the nose toward +X, east, down the 110 m runway, `runway_length_m`).
  The jet stands at yaw 180 (nose south toward the door). Model frame: nose toward -Z, +X the starboard wing, origin
  the floor under the wing's centre with the gear down.
- Node names in the model: `Airframe`, `Jacks`, `engine_l`, `engine_r`, `canopy`, `nose_gear`, `main_gear` (+ the
  anchors). Map facts FLIGHT may want: the field's rect `MapAirfieldGen.FIELD`, `RUNWAY`, the hangars' roofs at 7 m
  (ridges 9.2 m), the trees up to 16 m round the field; the V2 site east (x 84..126) and the inn (x 0..24) the obvious
  things to fly over.
- The navmesh keeps a hole where the jet stood (a bake-only footprint); when it leaves, the dead path round an empty
  patch of hangar floor.

## Costs (Map 0 scene, against master)

+27.1 k triangles (+12.0 k shadow-casting), +39 mesh instances, +11 lights (none shadowed; two of them hangar two's,
dark until the generator runs), +70 static bodies (57 under NavigationAirfield). At load: the airfield forest
(NatureRows, no shadows), the jet (13.7 k triangles), five part pickups (each a copy of one part node) with a small
glow light each, the generator's glow.

## Tests

`test_t295_airfield` (11): the generator's copies match the runtime classes; the layout (firebreak to field, hangars
inside with room, the runway on the field, the jet in hangar one and through its door); pockets on flat ground and
outside the walls; the open-ground tiling; the part spots (one per part, one in hangar two, one on the grounds, none
on the runway); the buildable; fitting (none before found, one per use, all five -> flyable, `repaired` once, five
`part_fitted`); the model's parts and anchors and the jacks; the generator; the scene's doors, zones, pickups, region
and links.

`smoke_airfield` (37 checks, real Map 0, the real held Use through `Player._probe_interactable`): the zones shut, the
gate bought by Use opens the firebreak, the field and hangar one (not two); both hangars indoor with a roof 7 m up;
the field open with nothing over it; the runway 110 m and clear at 0.6, 1.6 and 3 m on three lines; the take-off spot
and taxi route; paths from the taproom to the jet, the generator and all five parts; hangar two's door refused before
the generator, the generator started by Use, the door bought; all five parts taken by Use; all five fitted by Use at
the nose; flyable; every part shown and the jacks gone; a zombie from the south woods reaches a player on the field.

## Since UPDATE 23 "WINGS" (T-330..T-337, 2026-11-29/30)

This note describes T-295 as it shipped. What UPDATE 23 changed, and where it is written up:

- **Flight** is no longer `JetRules.step_air`'s rate model: `FlightModel` (forces and moments), mouse-aim through
  `JetInstructor`, gear / flaps / airbrake / engine keys. `docs/u23/flight_model.md`. The speeds above (stall 28,
  cruise 70, top 95) are gone: stall 32 clean / 28 with landing flap, cruise 85, top 120, never-exceed 165 m/s; the
  bounds are 800 / 900 m and a 700 m ceiling. A landing is flown **heading west, from the east**, down the approach
  lane; a touchdown needs the gear down, under 5 m/s of sink and 10 degrees of bank.
- **The model** is rebuilt (30 k triangles + two LODs, moving surfaces, gear with doors, canopy, a working cockpit,
  effects, a wreck): `docs/u23/t335_ho229.md`. The contract below still holds (node names, anchors, the frame); new
  anchors `Eye`, `Gunsight`, `WingTip_L/R`, `Wheel_N/L/R`; the model's root carries `Ho229Model` (`set_pose`,
  `set_instruments`, `set_state`). `jet.json` `flight.body_clearance` is 0: the model's origin is the ground under its
  wheels.
- **The hangars and the field** are lit and dressed, the runway has edge, threshold, end and approach lights and a
  beacon (lit with `airfield_power` or `ho229_flyable`), hangar one's door leaves stand clear of the opening, and an
  approach lane is felled east of the strip (x -44.5..-20, z 56..76): `docs/u23/t336_hangars.md`. The airfield's
  navigation region went from 257 to 308 polygons (furniture); the map's own region is unchanged.
- **From the air** the map no longer disappears: `FlightView` (the flight render profile), `FarCountry`,
  `FlightClouds`, and the jet's ground is the ground as drawn (`LandscapeTerrain.ground_height`):
  `docs/u23/t334_world_from_air.md`.
- **BoundsGuard** leaves pilots and parachutists alone (`play_space`): it used to "rescue" a flying pilot every check
  with a black flash.
- **Not done:** section 8 (demons retuned as fighters, demons seen by co-op partners, landing help, the engine-start
  sequence): DECISIONS T-338.
