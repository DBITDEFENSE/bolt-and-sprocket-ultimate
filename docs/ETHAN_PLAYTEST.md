# Crossroads Inn | Ethan's 24-round playtest

See each phase commit for the complete file list. Tests use silent audio.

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

The real scripted Easy pilot on the first balance pass scored an air kill in 206 seconds, two sorties, zero crashes, no forced parts, and the round ended. Its only failure was the obsolete minimum duration. The quick ship and recovery scenes passed. Control tests passed 10/10 with five autolands. GUT reported orphan model nodes on shutdown. Ethan should compare turns and scrapes in each mode, try demons on round 24, check the new HUD by eye and time the balloon solo and with a human gunner. Final flight and weapons suite passed 119/119. With normal descent timing the pilot scored the air kill at 189 seconds but the timer broke a turret one second before missile contact and gave out three parts. Delayed the first assistance to protect that first pass.
