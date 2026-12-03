# UPDATE 27b: the contract (who owns what)

Stands on UPDATE 27's contract (`docs/u27/CONTRACT.md`): one data table per section, flight sections hang on
`JetMods` hooks, per-level numbers through `JetAssist.pick`, every weapon target through the `jet_target` group.

## Tables, mods, files

| T | Section | Table (`data/gravelight/`) | Mod / main scripts (new unless said) | May also edit |
|---|---|---|---|---|
| T-373 | flight performance | `jet_perf.json` | `gravelight/world/jet/jet_perf.gd`, tool `gravelight/tools_src/perf_flight.gd/.tscn` | `flight_view.gd`, `flight_clouds.gd`, `detail_range.gd`, `light_range.gd`, `view_cells.gd`, `shadow_budget.gd`, `render_tune.gd`, `landscape/`, `jet_camera.gd`, the jet HUD scripts' per-frame code, `JetFlight._process` and the ground queries |
| T-374 | flight controls | `jet_controls.json` | `jet_controls_mod.gd` (`JetControlsMod`), `jet_gcas.gd` (`JetGcas`), `jet_key_hints.gd` (`JetKeyHints`) | `JetFlight._read_input` (the key handling only), `_warnings`, `howto_text`; `jet_assist.gd` (`easy_aim`'s key path); `menu_settings.gd` (the flight rows); `jet_hud.gd` |
| T-375 | flak at the edge | `jet_flak.json` | `jet_flak_mod.gd` (`JetFlakMod`), `flak_burst.gd` | `JetFlight._step_air` (the bounds lines, 466 to 475) and the BOUNDARY line of `_warnings`; `jet.json` `bounds` |
| T-376 | the fall | `jet_bailout.json` | `jet_bailout_mod.gd` (`JetBailoutMod`), `parachute.gd` (exists: extend), `fall_demons.gd`, `fall_hud.gd` | `JetFlight.bail`, `_airframe_end`; `nachtmahr.gd` (a state for the fall, small); `horror_layer.gd` (a hook, small) |
| T-377 | bot mode in vehicles | `vehicle_bots.json` | `gravelight/bots/jet_bot_pilot.gd` (`JetBotPilot`), `gravelight/bots/tank_bot_driver.gd` (`TankBotDriver`) | `player_bot.gd`; `sherman_tank.gd` (the seat check near line 979 and the input read near 1238); `sherman_event.gd` only if the gunner must be told |

The lead has registered the five tables in `GLData.TABLES` and in `JetMods.TABLES` (order: `jet_assist`,
`jet_landing`, `jet_controls`, `jet_weapons`, `flight_school`, `v2_intercept`, `bosses/totenvogel`, `jet_flak`,
`jet_bailout`, `vehicle_bots`, `jet_perf`). Each stub holds `_doc` and `"jet_mod": ""`: put your mod's `res://` path
there if you have one. Do not edit `jet_mods.gd` or `data.gd`.

## Frozen calls between sections

- **Ground avoidance and everyone else.** `JetGcas` (T-374) is the only thing that takes the stick to miss the
  ground. Others ask `JetControlsMod.gcas_of(flight)` (null when not merged) and never fight it. It must stay out of
  the auto-land (`JetLandingMod`'s approach) and off when the gear is down near the strip.
- **Who owns the edge.** T-375 owns what happens past `bounds.warn_m`. T-377's bot pilot and T-374's Easy keys read
  `JetRules.bounds_state` and stay inside; they do not change it.
- **The fall's defender.** `Parachute` (T-376) keeps `drop()`, `input_override` (steering) and `home`, and adds
  `aim_override: Variant` (a world direction to look along, or null) and `fire_override: bool` so a script can defend
  the pilot. T-376's smoke uses them; T-377's bot mode uses them when bot mode is on under the canopy (only if the
  property exists: `"aim_override" in chute`).
- **Bot mode takes over through the same doors a test does**: `JetFlight.input_override` (a Dictionary with `aim`),
  `ShermanTank.input_override`. T-377 adds no second input path into either vehicle.
- **Key hints.** `JetKeyHints` (T-374) draws the strip. A section with a key the pilot must know gives it a row
  through `JetKeyHints.add_row(flight, id: StringName, action: StringName, label: String, when: Callable)` (only if
  the class is there: `ClassDB`/global class list check, as `play_u27.gd` does for the airship). T-376 adds the eject
  row's "EJECT NOW" state; T-374 ships the plain rows (bomb, bomb sight, view, missile, weapon mode, auto-land,
  assist level, airbrake, eject, bot mode).
- **Settings keys** (all in `GLSettings.values`, defaults in the section's table): T-374 `jet_key_hints`
  (`always` / `first` / `off`), `jet_ground_avoid` (`level` / `auto` / `warn` / `off`), `jet_keys_w_climbs` (bool);
  T-375 none (flak is a rule, its strength is data); T-376 `fall_cues` (bool: a faint cue at the screen edge for a
  demon about to strike; default on for Easy only through the table); T-377 none new (`bot_mode` exists).
- **No new default on a mouse thumb button, and check the pad tests before any pad default** (UPDATE 27's rules).

## Names
No real-world brand names or designations in player-facing text. "Flak" as a common word is fine. The demons are the
Nachtmahr (existing). The jet stays "Ho 229" as the game already shows it.
