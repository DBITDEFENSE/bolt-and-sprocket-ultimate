# Crossroads Inn | Ethan's 24-round playtest

See the commit and file index below. Tests use silent audio. [Last Call](../launcher/media/merge/T-442.mp4) is the 26 s launcher cut. The staged combat uses forced effect rolls. The launcher changes cover feed.json, main.js, package.json, tests/check.js, assets/news/merge_T-442.jpg and the film. Rebuild with tools/trailer/ethan_reel.py.

## 1 - Limit Windows shader workers before renderer startup

The normal Godot 4.7.2 Vulkan launch on this RTX 5090 stopped on a CanvasShaderRD cache miss with 16 workers. Four workers stopped on SceneForwardClusteredShaderRD. Both stopped before autoloads, settings or saves. Windows logged native access violations in Godot on earlier boots. The launcher also has older heap-corruption exits including mid-match, which this test does not explain. An unrelated missing overlay manifest warning occurs on successful starts too. The evidence isolates concurrent cold shader compilation. It does not identify the faulty native instruction or establish the cause of every exit on Ethan's PC.

Changed project.godot, the launcher retry copy and README. Use two workers on Windows, including direct launches. Keep Forward+ and the player's selected driver. The pool is shared so this can cost load time or gameplay throughput. Safe mode still drops experimental render-thread options. No profile or cache repair is performed.

Two separate empty profiles ran through the animated menu and normal teardown, including a normal start with the Windows setting and exit 0. Launcher checks passed. Repeat with tools_src/verify_cold_menu.ps1 from an imported checkout. Ethan should try a fresh launch and enter a match without Safe Mode, then try a warm restart.

## 2 - Bound horde effects and restore airborne damage and flak support

Late-round profiling on Crossroads used perf_marks with a 24-enemy high mix, round 25, two kills/s, High, 1280 x 720, seed 385. The important numbers are wall times. The simulated 60 Hz line is not a throughput measurement. The original 30 s sample averaged 30.51 ms (p95 39.12). A fire zombie burst consumed 136.62 ms in one tick. The scene held 19 dead bodies and 187 ragdoll bones, with seven shadowed local lights. There was no evidence of an unlimited population or projectile leak. Kept the living cap, damage and spawn cadence. In zombie.gd, anim.json, zombie_director.gd and vfx.json shorten corpses to 3 s at 16+ enemies, reuse the correct wound slots, avoid duplicate scatter searches and reach the smallest blood budget at 24. FirePatch now prepares four sleeping fields and places scorches at the hit. ShadowBudget keeps four local shadow views at 16+, releasing the cap at ten. LampSway still animates lanterns.

One repeat averaged 28.92 ms with p95 37.92, ten bodies, 88 bones, and 3,984 draw calls versus 4,996. The worst physics script tick fell to 15.11 ms. A 1,240 ms wall stall occurred outside those script timings while other tests ran. The cause of that outlier is uncertain. An isolated repeat took 30.97 ms on average (p95 37.95, worst 135.05), with nine bodies, 88 bones and 3,964 calls. The long stall did not recur. There is a real workload reduction but no proven average frame rate gain or hour-long soak.

CombatFog and SmokeBudget now coordinate special waves, horde and room fog, world effects, airship and aircraft smoke, blast pools, weather and the rocket. A canceled special previously left the warning density behind. Combat haze cannot overwrite flight depth fog. Use 5/8/10 active smoke slots by quality, shortened lifetimes, capped muzzle wisps, close-range fading and priority for damage warnings. Flight and smoke tests passed 135/135. The horde, gore, lights and tank set passed 125/125.

JetMissiles, JetTargets, TotenvogelShip, Part and Station now distinguish the hull from unrelated world solids. The hull was consuming the missile before its tiny targets. Route a confirmed contact once to the live phase and permit sight to points on that ship. The paid emplacements target the airship once hired. The unoccupied free gun now gets cover after four seconds with a pilot in the air (15 base damage every two seconds). Players and bots take precedence. Hostile boundary flak still holds during the encounter. The airborne smoke_jet_weapons scene confirmed 100% to 93.75% on a broadside hit, a guided hit with 1,200 pilot damage and hits from the free gun plus all three paid guns.

Ethan should hold rounds 20-25 inside the inn, compare a Bellringer warning and a canceled one, then fly solo and with another player manning the gun. Check smoke contrast at normal engagement range, frame lows, missile credit and purchased batteries.

## 3 - Ease flight and shorten the Totenvogel encounter

Easy and Assisted now soften mouse input over 62 and 43 ms, retain total travel, level after release and have clearer bank, steering, gun, lock and height cues. At speed, glancing impacts under 18/12 degrees and 18/12 m/s into the surface can deflect with damage. Nose dives and bad landings remain dangerous. Taxi stops now allow 22/17 m/s. Direct retains manual handling. Demon hit radii are 8/6.5/4.5 m and health grows by 4/6/12 per round. Slightly stronger attraction acts only inside the assist cone.

Totenvogel keeps all 16 targets. Objectives now take three turrets, two engines and three cells. Scale part HP by 42% plus 32% per additional human, excluding bots. The former solo-to-duo jump was 60% to 150%. Stage assistance now begins at 55/64/90 seconds, leaving room to rearm. The old timers could exceed the 240-second descent deadline. Removed a test-only extension and changed the timing goal from 5-10 to 2-5 minutes.

The real scripted Easy pilot on the first balance pass scored an air kill in 206 seconds, two sorties, zero crashes, no forced parts, and the round ended. Its only failure was the obsolete minimum duration. The quick ship and recovery scenes passed. Control tests passed 10/10 with five autolands. GUT reported orphan model nodes on shutdown. Ethan should compare turns and scrapes in each mode, try demons on round 24, check the new HUD by eye and time the balloon solo and with a human gunner. Final flight and weapons suite passed 119/119. With normal descent timing the pilot scored the air kill at 189 seconds but the timer broke a turret one second before missile contact and gave out three parts. Delayed the first assistance to protect that first pass. Final normal-timer run passed in 218 seconds with two timer assists, three attack passes, two sorties, one landing, zero crashes, 10,260 missile damage, an air kill and a completed round.

## 4 - Gate the Drowned Bell ritual on three kills and one match owner

The three Inn altars previously advanced shared flags on interaction and granted a separate Totenglocke per survivor. Only a verified guardian death now advances the stage. The Cantor (Chapel), Rail Warden (Sidings) and Last Toll (Bottom) have 1,300/2,300/3,400 base health, +50% per additional player, and up to double for later rounds. They currently use the replicated Screamer, Foreman and enraged Foreman with a faster vent and an exposed core. These are gameplay variants pending Update 39. Keep power and echoes/cache. An abandoned fight resets for another toll after 12 seconds. The final claim is a separate deliberate hold.

The host binds the gun to the first human match seat, including F6. Keep it reserved on death or departure. The owner may reclaim the base gun after loss or a token-authenticated rejoin. Check the locker and Crucible before recovery. Reject secondary grants, upgraded theft, parcels, companion trades and conflicting inventory snapshots. Requiem has its own melody and wrong-note punishment in map01_requiem.json. Left that separate quest alone.

46/46 inventory, claim, locker and forge tests passed. The first Deep run failed to place the Bottom guardian. Added checked floor pads around the shaft. Ethan should split up, double-ring, leave a fight, return, and try to steal an upgraded bell from the Crucible. Bleed out and reclaim as the original owner. Final full smoke_u36_deep passed after matching the pads to the actual navmesh edge. The two-process loopback smoke_claim_online passed with a remote winner. It did not simulate an actual network outage. F6 stalled at the lift frame. Routed the automated player to the real landing. The repeat defeated all three guardians, claimed the gun and returned to the surface.

## 5 - Open district shortcuts and salvage caches on rocket impact

All 13 non-inn launch chart stops now have paired secret hatches. Five serve Crossroads, four Kaltenbrunn and four Totenhafen. An off-centre or automatic strike opens the closest named district. The campaign restores the last foreign strike on arrival. These use the impact history independently of the eight visual scorch marks. Inn collapse is unchanged.

I chose instantaneous two-way travel with a 0.48 s hold, a brief fade, an amber caged light, a broken steel cover, minimap labels and a single 600 Scrip grant to the first rider per district. Both ends must be accessible. The host checks for occupied landings and the destination zone must be unlocked. The long runway shortcut is clear of the landing strip.

smoke_strike_routes loaded all three maps, validated both floors, opened all thirteen pairs through impact recording or restoration, checked repeated reveals, travelled out and back and verified one reward and the cooldown. This exercises the post-impact code without waiting for thirteen real launches. Ethan should fire at a hangar and a chart mark, find both entrances at night, try a teammate standing on the exit, and check the Inn destruction and campaign arrival. The two-peer evacuation test passed, including impact replay, the Inn ruins and a single shared hatch pair. The launch smoke had been clearing the horde before the countdown. Held that test round while positioning enemies, paused automatic reinforcements and released the hold after liftoff. Launch and rearm passed all 24 checks and the rocket unit tests passed 26/26.

## 6 - Offer a round 30 Army convoy evacuation at Crossroads

A data-driven offer at round 30 brings a six-wheel lorry to Inn Road. The radio ballot works from anywhere. Press 5 to accept or 6 to stay (controller View + D-pad up/down). Give the squad 45 seconds. Require all standing, connected humans. Bots and spectators do not vote. A no or timeout drives the truck out and leaves rounds alone. The host owns the decision and a shared departure lock keeps the bomber and the campaign exit from starting a second sequence. On acceptance play a seven-second boarding shot with the local character and use the existing Squad Evacuated results. The truck is a cinematic vehicle. It cannot crush players or obstruct AI. The Sherman keeps its own schedule.

The three solo outcomes and a loopback pair passed. One vote did not end the online match. The rendered acceptance confirmed the [offer](ethan/army_offer.jpg), [boarding](ethan/army_convoy.jpg) and [results](ethan/army_results.jpg). The earlier co-op run tested voting before the final truck art. Godot logged the same renderer light unpairing errors at shutdown as in earlier benchmarks. A distant interaction label and ongoing dialogue can remain visible during the ride. Ethan should try declining from the cellar, letting a vote expire, accepting with two controllers and racing the existing bomber vote.

## 7 - Give all three Crucible tiers distinct elemental effects

The 33 upgrade pairs use three tiers. Ember has a 25% chance of a three-second burn that spreads to two contacts. Storm keeps it and adds 18% chain lightning with a short stun. Wild rolls 55% for a weighted choice of the five available effects, including slow then shatter, a small blast, and an eight-second ally. Effects have individual per-shooter cooldowns across weapons. Bosses take 35% direct effect damage and resist hard control. The host resolves damage, credit, effects and forged weapon tiers. A shared pool of 256 strokes and five existing sounds keep effects bounded. All tuning lives in data/gravelight/crucible_effects.json.

Focused GUT runs passed 58, 41 and 6 tests. Rendered smoke_crucible_rounds passed with forced rolls, spread, shock, shatter, blast, turn and cooldown checks. See docs/ethan/rounds_*.jpg. The two-peer smoke_crucible_online passed remote forging and inventory replication. The older light unpairing diagnostic still appears on renderer shutdown. Ethan should compare automatic rifles to slow guns in a packed hallway, watch for kill credit after switching, and check that Turn expires without stalling the round. Natural proc pacing and network latency still need human evaluation.

## 8 - Add an offline sandbox to Shooting Range settings

Extras > Shooting Range > Pause > Settings > Shooting range sandbox. Use 0.1 to 100 times player damage, set 0 to 999999 Scrip without earnings, mix any survivor and passive (or None), select all 33 weapons at base or any of three tiers, and spawn nine types. Firing lanes keep spawns clear of the player. Limit to 24 active with three heavy enemies combined. Exclude story fights that depend on a specific map. Switching survivors also updates sleeves and hands. Range and gym now block direct XP and best-round records as well as match progression. See [the panel](ethan/sandbox.jpg).

The first rendered check exposed stale SpinBox text overwriting slider edits. After the fix smoke_range_sandbox passed controller focus, all nine spawns, all 132 loadouts, an actual kill, 2.5x damage and an unchanged profile. 78 focused unit tests passed. The existing missing minimap warning on test_range remains. Ethan should type a precise balance, try changing perks and weapons at the bench, switch traits on a controller, then return to Crossroads and check normal damage and progression.

## 9 - Save active match time and show hours in the launcher

ProfileSave tracks fractional playtime_seconds with the monotonic clock. Start older profiles at zero because the game has no reliable historical total. Count time in active, tracked matches including online matches. Omit paused gameplay, practice, loading and menus. A campaign time credit does not count twice. Save every two active minutes and on match end or clean exit. Closing the process forcibly may lose the interval since the last save. The Electron launcher's build panel reads only the total across IPC, updates on focus and at exit, and shows seconds for a first minute. No installed binaries were overwritten.

77 focused Godot tests passed. smoke_playtime verified an actual Crossroads clock, pause, resume, campaign carry, menu return, disk reload and no menu credit. The launcher passed 44 checks, seven Node tests and the hidden Electron UI tests. See [small window](ethan/launcher_hours.png) with synthetic 25 h 28 min. Ethan should play a short game with a long pause, exit normally and relaunch to verify the increase in a rebuilt launcher.

### Full-map follow-up

A direct, fresh-profile Vulkan launch captured for the trailer exited after graphics setup (0xC0000374). A separate D3D12 recording failed after map setup too. Isolated cold Vulkan entry into Crossroads passed with one worker and again with two. The cold loading cover had been accruing 122 and 64 seconds respectively on these busy runs before the first playable frames. Start the clock only once ArrivalFade is gone. The repeat rendered check credited 0.438 s for the sampled gameplay, with no load or pause credit. Retain two workers because reducing to one roughly doubled this wait and native heap corruption has not been isolated to one API or thread count. A cold launch is still a retest priority. Use tools_src/verify_cold_menu.ps1 -FullMap to repeat the deeper test.

## Commit and file index

Every phase updates this report and PROGRESS.md. Companion Godot UID files are omitted.

### Phase 1 (c4a459c3a)

- `launcher/README.md`
- `launcher/renderer/app.js`
- `project.godot`
- `tools_src/verify_cold_menu.ps1`

### Phase 2 (498f06a28)

- `assets/ours/vfx/blast/blast_puff.gdshader`
- `data/gravelight/airfield_lights.json`
- `data/gravelight/anim.json`
- `data/gravelight/bosses/totenvogel.json`
- `data/gravelight/crossroads.json`
- `data/gravelight/rounds.json`
- `data/gravelight/v2_intercept.json`
- `data/gravelight/vfx.json`
- `data/gravelight/zombie_terror.json`
- `data/look/map00_crossroads.json`
- `gravelight/autoload/effects.gd`
- `gravelight/autoload/round_manager.gd`
- `gravelight/enemies/homage/boss_fx.gd`
- `gravelight/enemies/totenvogel/totenvogel_model.gd`
- `gravelight/enemies/totenvogel/totenvogel_part.gd`
- `gravelight/enemies/totenvogel/totenvogel_ship.gd`
- `gravelight/enemies/totenvogel/totenvogel_station.gd`
- `gravelight/enemies/zombie.gd`
- `gravelight/enemies/zombie_director.gd`
- `gravelight/enemies/zombie_fire.gd`
- `gravelight/enemies/zombie_terror.gd`
- `gravelight/tests/unit/test_combat_smoke.gd`
- `gravelight/tests/unit/test_gore_craters.gd`
- `gravelight/tools_src/smoke_jet_weapons.gd`
- `gravelight/world/airfield/ho229_model.gd`
- `gravelight/world/hitch_warm.gd`
- `gravelight/world/jet/jet_missiles.gd`
- `gravelight/world/jet/jet_targets.gd`
- `gravelight/world/landscape/lamp_sway.gd`
- `gravelight/world/landscape/landscape.gd`
- `gravelight/world/landscape/map_ambience.gd`
- `gravelight/world/look/combat_fog.gd`
- `gravelight/world/look/look_zones.gd`
- `gravelight/world/props.gd`
- `gravelight/world/rocket/impact_cloud.gdshader`
- `gravelight/world/rocket/impact_ground.gd`
- `gravelight/world/rocket/impact_plume.gd`
- `gravelight/world/rocket/impact_stage.gd`
- `gravelight/world/rocket/inn_ruins.gd`
- `gravelight/world/rocket/v2_strike.gd`
- `gravelight/world/shadow_budget.gd`
- `gravelight/world/sherman/fire_patch.gd`
- `gravelight/world/vfx/blast_fx.gd`
- `gravelight/world/vfx/flash_pool.gd`
- `gravelight/world/vfx/smoke_budget.gd`

### Phase 3 (7aee8d520, bff1860fb)

- `data/gravelight/bosses/totenvogel.json`
- `data/gravelight/jet.json`
- `data/gravelight/jet_assist.json`
- `data/gravelight/jet_controls.json`
- `gravelight/enemies/nachtmahr.gd`
- `gravelight/enemies/totenvogel/totenvogel_rules.gd`
- `gravelight/tests/unit/test_u27_demons.gd`
- `gravelight/tests/unit/test_u27_totenvogel.gd`
- `gravelight/tests/unit/test_u29_flak_line.gd`
- `gravelight/tools_src/smoke_jet_flight.gd`
- `gravelight/tools_src/smoke_totenvogel.gd`
- `gravelight/world/jet/jet_assist_hud.gd`
- `gravelight/world/jet/jet_controls_mod.gd`
- `gravelight/world/jet/jet_flight.gd`
- `gravelight/world/jet/jet_target_hud.gd`

### Phase 4 (f47189af1, c0ceb7730)

- `data/gravelight/bell_guardians.json`
- `gravelight/bots/bot_crossroads.gd`
- `gravelight/tests/unit/test_bell_claim.gd`
- `gravelight/tools_src/smoke_bot_crossroads.gd`
- `gravelight/tools_src/smoke_claim_online.gd`
- `gravelight/tools_src/smoke_claim_online.tscn`
- `gravelight/tools_src/smoke_evac_online.gd`
- `gravelight/tools_src/smoke_u36_deep.gd`
- `gravelight/weapons/weapon_holder.gd`
- `gravelight/weapons/weapon_kit.gd`
- `gravelight/world/bell_claim.gd`
- `gravelight/world/bell_guardian.gd`
- `gravelight/world/crucible.gd`
- `gravelight/world/deep_bell.gd`
- `gravelight/world/weapon_parcel.gd`

### Phase 5 (2777f9113)

- `data/gravelight/strike_passage.json`
- `data/gravelight/strike_routes.json`
- `gravelight/tools_src/smoke_evac_online.gd`
- `gravelight/tools_src/smoke_rocket_launch.gd`
- `gravelight/tools_src/smoke_strike_routes.gd`
- `gravelight/tools_src/smoke_strike_routes.tscn`
- `gravelight/world/rocket/launch_desk.gd`
- `gravelight/world/rocket/strike_passage.gd`
- `gravelight/world/rocket/strike_routes.gd`

### Phase 6 (a5a05f649)

- `data/gravelight/army_transport.json`
- `data/gravelight/extractions.json`
- `docs/ethan/.gdignore`
- `docs/ethan/army_convoy.jpg`
- `docs/ethan/army_offer.jpg`
- `docs/ethan/army_results.jpg`
- `gravelight/maps/map_root.gd`
- `gravelight/net/net_match.gd`
- `gravelight/tools_src/smoke_army_exfil.gd`
- `gravelight/tools_src/smoke_army_exfil.tscn`
- `gravelight/tools_src/smoke_army_online.gd`
- `gravelight/tools_src/smoke_army_online.tscn`
- `gravelight/ui/extraction_ballot.gd`
- `gravelight/world/airfield/evac_bomber.gd`
- `gravelight/world/exfil_point.gd`
- `gravelight/world/extraction/army_lorry.gd`
- `gravelight/world/extraction/army_transport.gd`
- `gravelight/world/extraction/extraction.gd`

### Phase 7 (f7621c1e2)

- `data/gravelight/crucible_effects.json`
- `docs/ethan/rounds_blast.jpg`
- `docs/ethan/rounds_burn.jpg`
- `docs/ethan/rounds_freeze.jpg`
- `docs/ethan/rounds_shock.jpg`
- `docs/ethan/rounds_turn.jpg`
- `gravelight/bots/bot_aim.gd`
- `gravelight/enemies/turned_ally.gd`
- `gravelight/enemies/zombie.gd`
- `gravelight/net/net_match.gd`
- `gravelight/tests/unit/test_crucible_control.gd`
- `gravelight/tests/unit/test_crucible_effects.gd`
- `gravelight/tests/unit/test_crucible_fx.gd`
- `gravelight/tools_src/smoke_crucible_online.gd`
- `gravelight/tools_src/smoke_crucible_online.tscn`
- `gravelight/tools_src/smoke_crucible_rounds.gd`
- `gravelight/tools_src/smoke_crucible_rounds.tscn`
- `gravelight/weapons/crucible_effects.gd`
- `gravelight/weapons/crucible_fx.gd`
- `gravelight/weapons/crucible_hit.gd`
- `gravelight/weapons/explosion.gd`
- `gravelight/weapons/projectile.gd`
- `gravelight/weapons/totenglocke.gd`
- `gravelight/weapons/undertow.gd`
- `gravelight/weapons/weapon_holder.gd`
- `gravelight/world/crucible.gd`

### Phase 8 (a02ae6105)

- `data/gravelight/range_sandbox.json`
- `docs/ethan/sandbox.jpg`
- `gravelight/autoload/game_state.gd`
- `gravelight/autoload/profile_save.gd`
- `gravelight/enemies/foreman.gd`
- `gravelight/enemies/zombie.gd`
- `gravelight/enemies/zombie_director.gd`
- `gravelight/maps/test_range/range_controls.gd`
- `gravelight/player/player.gd`
- `gravelight/tests/unit/test_progression.gd`
- `gravelight/tests/unit/test_range_character.gd`
- `gravelight/tools_src/smoke_range_sandbox.gd`
- `gravelight/tools_src/smoke_range_sandbox.tscn`
- `gravelight/ui/main_menu.gd`
- `gravelight/ui/pause_menu.gd`
- `gravelight/ui/range_sandbox.gd`
- `gravelight/weapons/weapon_holder.gd`

### Phase 9 (79828d553)

- `data/gravelight/progression.json`
- `docs/ethan/launcher_hours.png`
- `gravelight/autoload/profile_save.gd`
- `gravelight/tests/unit/test_playtime.gd`
- `gravelight/tools_src/smoke_playtime.gd`
- `gravelight/tools_src/smoke_playtime.tscn`
- `launcher/README.md`
- `launcher/main.js`
- `launcher/package.json`
- `launcher/preload.js`
- `launcher/renderer/app.js`
- `launcher/renderer/index.html`
- `launcher/renderer/styles.css`
- `launcher/src/playtime.js`
- `launcher/tests/playtime.js`
- `launcher/tests/ui.js`

## Traversal follow-up

The Pump Hall training route crosses a deliberate break in the bake. Verified the live navigation link and the physical crossing in `gravelight/bots/training_route.gd`. A short nudge now preserves the long recovery timer in `gravelight/bots/bot_locomotion.gd`. The coverage in `gravelight/tests/unit/test_bot_locomotion.gd` passed 19 tests and the full locomotion smoke passed 63 checks on the last rerun. A previous run missed the randomized horde proximity threshold. Repeat this on a fresh seed.

## Flight regression follow-up

Changed `data/gravelight/jet_assist.json` and `gravelight/world/jet/jet_instructor.gd`. Five five-minute seeded flights passed. The final 33 flight tests and 280 assertions covered lift, gear, throttle, pitch, authority and return turns. Seed 3635 originally stalled at 23.7 degrees. With the guard and return lead it stayed below 11.9 degrees and within 1,058 m of home against a 1,235 m limit. Retest Easy with a low-speed reversal near the outer warning, then land manually.

## Storm formation

A storm now supersedes loose defence spacing in `gravelight/bots/bot_brain.gd`. The regression and per-bot diagnostics are in `gravelight/tests/unit/test_bot_u10.gd` and `gravelight/tools_src/smoke_bots_u10.gd`. All 69 targeted tests and the smoke passed. The three escorts stood 2.50, 5.26 and 3.39 metres from their leader after four seconds.

## Forge approach

A bot trying to reach the raised machine stopped at X 39.015 against the west riser. The two 15 cm box lips now have sloping collision in gen_map00_dynamo.gd and map00.tscn. The isolated shopping rerun forged a Thompson and refilled it, the companion check passed and the full smoke_bots.gd scenario upgraded two guns and revived both a teammate and the player.

## Launch regression fixture

The fixture emptied round 6 before its delayed launch could start. A later wave downed the stationary tester. smoke_after_launch.gd now holds only the required stage and asserts the rocket departs in round 6. Passed all 45 checks.

## Bot flak priorities

Updated gravelight/bots/bot_crossroads.gd. All 34 focused tests passed along with smoke_flak_line_bots, its sky and lone-agent variants. The agent paid 4,000 at the Inn after seven seconds. The separate sky scenario brought down the airship in 154 seconds.

## Ammo route and charge fixtures

smoke_ammo_box.gd counted six before the Deep. ammoGateB passed seven boxes including the west arch approach and TallyAmmo plus both other maps. The restock test now measures wall time as the shop does. smoke_brute_boss.gd used a lane through the taproom wall. kolossLaneA passed 32 checks including 65 damage to player one, knockdown and a wall stagger.

## Curtain route

The acceptance run stopped on the way to CurtainLever. The post blocked the navigation link and the synthetic player parked across the staircase. Rebuilt only that link in gen_map02.gd and map02.tscn. Updated smoke_letzte_fahrt.gd to sample prior steps. smoke_curtain_route passed twice without a rescue or teleport. Full repeat started in curtainFull. No egg data changed.

## Balloon timing regression

smoke_flak_line.gd expected the former six-to-eight-minute raid. fixPhaseFlak passed. Three purchased guns finished at 200.4 seconds, the best pair at 287.6 and a single battery at 352.1 with parity across one to three humans. Live and simulated 60-second damage were 2,153 and 2,163. The full playtest GUT rerun passed 3,999 tests with dummy-renderer and teardown warnings. The separate scene sweep continues.

## Mystery Crate projectile coverage

smoke_m2.gd now checks the shot is from the selected slot after buying, forging and reviving. The M2 rerun passed with the rocket forced into the crate and all four equip assertions green. The previous failing run did not log which gun it drew.

## Jakub and the chapel

The pinned sweep failed four tonic checks in smoke_jakub. Reproduced an invalid seed fallback plus a stale reachability rejection after opening the way. Seed 353 now puts both machines behind the cellar door. A deliberately primed failed route recovered, Jakub drank the tonic, charged the player 3,000 once and lost it on down. The notyet case passed all 26 checks. Four GUT scripts passed 40 tests and 922 assertions with 26 orphan nodes reported. Files in gravelight include bots/bot_brain.gd, world/perk_layout.gd, tests/unit/test_u28_jakub.gd and tools_src/smoke_jakub.gd.

## Full Partner wipe diagnostics

In tools_src/smoke_letzte_fahrt.gd the first revised full run reached step 8 of 16 at round 12. Thirty-three real four-second holds kept the last teammate going until 22.4 game minutes. They bled out with two zombies left. This counts as a loss. The earlier isolated physical curtain route remains green.

## Flood and boarding isolation

The pinned map02 smoke measured a x1.00 walker without checking whether it survived bot fire. The isolated repeat measured a living walker and human at x0.55 and finished the live waves with all three bots. The Act I scene printed PASS then hit a parse error in a pending threaded load on teardown. The new check confirmed the Act II PackedScene could instantiate, then exited cleanly. Files are gravelight/tools_src/smoke_map02.gd and smoke_map04a_world.gd.

## Rail yard clearance

gravelight/maps/map01_kaltenbrunn/map01.tscn and gravelight/tools_src/gen_map01.gd now face the yard plate north. Repeated smoke_map_detail for map01 at seed 297517881. Packmule clearance 3.0 m, 27/27 checks with three leaked objects at shutdown.

## Lakebed burrow formation

gravelight/world/map04/groom_controller.gd, data/gravelight/map04c.json and gravelight/tools_src/smoke_map04c.gd. The old test assumed one player while teammates moved onto the salt. Clamping a point by a berm could also violate the targeting radius. smoke_map04c passed twice through the Act IV transition, with 6/6 burrows around one player, then three for each person. The existing ObjectDB shutdown warning remained.

## Room 2 hinge travel

gravelight/tools_src/smoke_polish.gd. Verified the hinge and visible leaf both reached 106 degrees from 96, using the original seed 2959010461. 29/29 checks, exit zero and empty stderr. No change to the door.

## Wait for navigation and companion readiness

The first delivery GUT run sampled an empty map on test_bot_locomotion. Its 19 tests passed on repeat with 337 assertions including an explicit readiness assertion. smoke_map_companions now waits for round one as well as later arrivals and checks all four NPCs under a close-follow command. 68/68 checks, one kill each, two leaked objects at exit. Loose idle formation is still allowed to exceed six metres.

## Dynamo landing

gravelight/tools_src/smoke_ride_routes.gd. Krad and YardHorse drove down to y=-4.381 and back to -3.181 without refusal or rescue. Seed 3473712816 passed all 264 checks, with empty stderr.

## Music envelope timing

gravelight/tools_src/smoke_score_pressure.gd. Both variable and fixed 60 passed all 19 checks within 0.15 dB. Fixed timing printed six leaked objects on shutdown. No change to the score.

## Validate both sources of story props and quote the route result clearly

gravelight/tools_src/smoke_story_props.gd and smoke_strike_routes.gd. The first found 11/11 distinct props, passed 51 checks and returned zero. All 13 rocket passages reported success on three maps. A missing space had concatenated PASS and the failure count into PASS0. The repeat emitted RESULT PASS.

## Keep the crew together during Letzte Fahrt

Updated bot actions, aim, economy and egg planning. The nine bot suites passed 159 tests with 1,491 assertions. After four wipes the full 16-step Letzte Fahrt smoke passed on curtainFullReviveE. This accelerated fixture uses a protected non-shooting human with limited revives and permits the captain key timeout.

## Walkable church thresholds and wreck

Updated gen_map00, gen_map00_church and map00.tscn. Replayed the same 3944980728 shop walk seed. The result improved from 38 of 42 used to 42 of 42 across the 48-shop map with 40 stacked shops.

## Test the Deep after opening the well

Updated smoke_u28_tonic_places. The Inn passed all nine checks and the seven-map run passed all 57.
