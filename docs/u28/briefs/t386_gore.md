# Brief T-386: gore, second pass (the owner's list, item 3) — wave 2

"Blood that reads on snow and on dark floorboards, boot prints laid by your real footfalls, and blood on the weapon
in your hands."

Read `docs/gore/gore_rework_2026-11.md` and DECISIONS T-257 (the first pass: wall and floor marks, runs, pools,
the neck) and whatever came after it (search DECISIONS for "gore", "blood"); read how footfalls are decided
(UPDATE 25's movement sound, `test_u25_move_sound`: there is a real footfall event) before you touch prints.

1. **Blood that reads.** Today a mark is dark and glossy, which vanishes on a dark floorboard and looks like a
   grey smear on snow. Find out what the surface under a mark is (the system the footstep sounds already use, or
   the material hit) and give the marks a look per kind of ground: on snow, bright, soaking in, pink at the edge,
   melting a shallow pit; on dark wood, a wet shine that catches the lamps rather than a darker dark; on stone and
   plaster as now. Night and lamp light are where it must read: check there. Budget: the first pass's caps on live
   marks stay; say what a mark costs.
2. **Boot prints from real footfalls.** A player (and a squad bot, and a zombie if it is cheap) who walks through a
   pool leaves prints at the positions and facings of their actual footfalls, left and right, fading over a number
   of steps (the table), strongest on snow. Not a timer, not a trail behind the capsule: the footfall event. Bare
   snow takes plain prints too if the first pass did not already do it and it costs little (say what you found).
   Co-op: everyone sees the same prints, cheaply (derive them on each machine from the footfalls it already has;
   do not send a message per print).
3. **Blood on the weapon in your hands.** Close kills, melee and takedowns mark the viewmodel: spatter on the
   barrel and the hands, more with each, drying and wearing off with time and when the gun is fired or wiped by a
   reload (the table). Third-person and co-op views can stay clean (say so). It must not hide the sights. Every
   gun and both melee weapons: do it by a shader or overlay on the viewmodel's materials, not by hand per gun, and
   list any gun where it does not work.
4. A setting: the existing gore setting covers all three (off means off). No new gore on the survivors themselves,
   on Jakub or on the Cousins.

Frames (WSL, behind the lock, looked at): the same pool on snow, on dark boards and on stone, by day and under a
lamp at night, before and after; a line of prints leaving a pool; a pistol and a rifle after three close kills.
Copy to the main checkout's `morning/screenshots/u28/gore/`. Tests `test_u28_gore.gd` (the look chosen by ground;
prints at the footfalls and their fade; the weapon's wear; the caps; frame-rate independence); the first pass's
tests and `test_u25_move_sound` stay green. Say what it costs per frame in a fight.
