# UPDATE 27 "FINISH HIM, THEN FLY": text for the Field Manual (the wiki of UPDATE 24)

UPDATE 24 (the launcher's wiki, generated from the game data) has not run yet, so there is no wiki to add to; this file
is the copy for its pages, gathered from each section's note (`docs/u27/t36N_*.md`, `## Wiki`). When UPDATE 24 builds
the generator it should read key names from `data/gravelight/input_defaults.json` and numbers from the section tables
(`takedowns.json`, `takedown_fx.json`, `jet_assist.json`, `jet_landing.json`, `jet_weapons.json`, `v2_intercept.json`,
`jet.json demons`, `bosses/totenvogel.json`), not from this text.

**Not in this update:** flight school (section 6) was not built (DECISIONS T-366); the jet keeps its old text how-to.

## Takedowns: the rules

### Takedowns

A takedown is a short finishing move on a zombie that is open to one. It kills outright (bosses excepted) and leaves
you ready for the next.

**When a zombie is open:** it is staggered (a shove, a stagger, a knockdown), crippled and crawling, unaware with its
back to you, or held in your body shield. Right after any takedown, the nearest zombie within 4 m in front of you is
open too: that is the chain. A prompt "[4] Takedown" shows over the one the key would take.

**How:** press **4** (rebindable as "Takedown"), or hold the melee key a moment (on a pad: hold R3). A tap of melee
still swings the knife as before. You lunge in a step and the move plays (0.65–1.1 s). While it plays:
- hits from in front do a fifth of their damage;
- nothing can grab you;
- a hit from behind lands in full, but you can always break out of the move at once.

**Chains:** press 4 again in the last third of a move, or within 1.2 s after it, and you go straight into the next
zombie within 4 m. The meter shows x2, x3 ... with the move's name. Each link pays the kill plus +20 for every link
after the first (at most +100):
- x3 heals you 25;
- x5 reloads the gun in your hands at once;
- x8 sends out a shockwave that staggers everything within 6 m for 1.6 s.

When the chain ends there is a short cooldown (2.5 s, longer after a long chain, at most 6 s).

**Getting out:** from two thirds through a move you can cancel it with a shove, a shot, a reload, the knife or another
takedown. A slide or a dive always gets you out.

**Steering the move:** hold forward for a knife move, back for a throw, sideways to use the wall, table, ledge, fire
or window next to the zombie.

**Bosses:** no takedown kills a boss. The Totenross (both) and the Testpilot can take a boss takedown while they
are staggered in their weak moment: a big hit worth 12 % of their health, once every 20 s. The Cousins, PAUL and the
Slender never take one.

**Never:** companions, named characters, civilians, survivors and Jakub.

**Settings (Gameplay):** Takedowns: Auto (on in Story, off with Classic Rules), On or Off; in co-op the host's
setting decides. Takedown camera: First person, or Cinematic (a quick outside angle for the big moves only; never when
a wall is in the way, and online never when a threat is behind you).

### The moves and when each plays

| Move | Name | When |
| --- | --- | --- |
| knife_front | Under the Ribs | from the front |
| knife_back | A Quiet Word | from behind |
| knife_low | Mercy | a crawler or a body on the ground |
| knife_double | Two for One | from the front on a tall one (Bellringer, Kielholer, or one body in four) |
| gun_pistol | Close Range | a pistol with a round in it |
| gun_smg | Short Burst | an SMG with 3 rounds |
| gun_rifle | Point Blank | a rifle (bolt, semi, assault, sniper) with a round |
| gun_shotgun | Both Barrels | a shotgun with a shell: the body flies |
| gun_butt | Butt Stroke | any long gun (also an empty one) |
| gun_bayonet | Fix Bayonets | a gun with a bayonet (none exists yet) |
| hands_neck | Lights Out | from behind or the side |
| hands_hip_throw | Over You Go | from the front on a standing one: thrown, knocks down the ones behind |
| hands_knee_elbow | Knee and Elbow | from the front on a standing one |
| world_wall | Into the Wall | a wall next to it |
| world_ledge | Mind the Step | a shove ledge next to it: over it goes |
| world_table | On the House | a table, bar or desk next to it |
| world_hazard | Into the Fire | a fire, stove, brazier, the Crane Drop or live cables next to it |
| world_window | Out You Go | a window barricade next to it |
| shield_finish | Spent | the zombie in your body shield |
| flavour_wonder | House Special | a wonder weapon in your hands |
| special_glasshide | Crack the Glass | a Glasshide (its own longer move; nothing else works on it) |
| boss_takedown | (the boss's) | a staggered boss that has one |

## Takedowns: every move, the look and the chain

**Takedowns.** Press the takedown key (or hold melee) near an open zombie (staggered, crippled, or unaware with its
back turned). You finish it up close with a move that suits the moment:
- a knife to the chest or the back, or a mercy stab into a crawler;
- a point-blank shot with whatever gun you hold, or a rifle butt;
- a neck break, a hip throw, a knee and an elbow;
- or the world: against a wall, over a ledge, onto a table, into a fire, through a window.

Holding a direction picks the style. Each move lasts under a second. You are partly protected from the front while
it plays, and you can break out of the last third with a slide or a dive.

Chains: take another open zombie down within the window to chain. The meter counts the links and names each move.
At x3 you heal, at x5 your gun reloads, at x8 everyone near is staggered. The last link of a chain of two or more gets
a short slow beat (single player only).

The open highlight: corner brackets mark the zombie the key would take, and small diamonds mark other open ones you
can see. Never through walls. Turn both the brackets and the key prompt off under Settings, "Takedown highlight and
prompt".

Online: the host decides. If two of you go for the same body, the first press gets it and the other swings their
knife. Squad bots finish open zombies too, but only when it is safe, and never more than two in a row.

Gore follows the Gore setting.

## Flying: Easy, Assisted and Direct

### Flying the Ho 229: the controls

| | Keyboard and mouse | Controller |
|---|---|---|
| Point / fly | mouse (Easy, Assisted); W/S/A/D the stick on Direct, point on Easy | left stick (Easy: points; Assisted / Direct: the stick) |
| Look round | Alt held + mouse | right stick |
| Throttle up / down (Easy: the speed band) | Shift / C | A / B |
| Take-off (Easy) | hold Shift, or wait 2 s | hold A, or wait 2 s |
| Wheel brakes / airbrake | C held on the ground / B held | B held (the lever closed first) |
| Cannon | left mouse | right trigger |
| Bomb | right mouse | left trigger |
| Missile / rockets | R | Y |
| Next target / nearest target | Tab / T | X / RB |
| Look at the target (view only) | H held | LB held |
| Gear (Assisted, Direct) | G | D-pad right |
| Flaps (Assisted, Direct) | Z | X |
| Drag rudders (Assisted, Direct) | Q / E | LB / RB |
| Auto-land (T-364) | L | D-pad right |
| Assist level | K | (bind one) |
| Weapon mode / bomb view | 1 / M | (bind one) |
| Cockpit / chase view | V | R3 |
| Bail out | Space | L3 held |

### The three levels
- **Easy** (the default): point where you want to go and it flies there; let go and it levels its wings and holds its
  height. It cannot stall, spin or hit the ground (a 40 m floor), it turns home gently near the edge of the map, it
  starts its engines in about a second and takes off when you hold throttle up (or by itself after two seconds), the
  throttle keys set a speed (the HUD's SET, about 430 to 760 km/h on its dial), the gear and flaps work themselves, lined up with the
  runway it lowers them and slows for the landing, nothing breaks from hard flying, and the fuel lasts 1.6 times as
  long. The aim help nudges your aim toward a target near the reticle. A calmer camera.
- **Assisted**: UPDATE 23's mouse-aim instructor: point and it flies there, but the throttle, the gear, the flaps and
  the landing are yours, and the airframe can be overstressed. A lighter aim help.
- **Direct**: the stick is yours (W/S pitch, A/D roll, Q/E rudders, or the pad's left stick); no aim help.

## The runway and landing help

**How to land.** Fly the pattern toward the strip: gear down (G) and landing flap (F) before the threshold, hold about
36 m/s over the threshold (the HUD speed is scaled; the callouts tell you), come down the 4 degree line of lights, and
raise the nose a little at 6 m, throttle to idle: the wheel brakes come on when the throttle is back. On Easy you can
touch down at up to 75 m/s and 8 m/s of sink; a hard one bounces and costs health (at most 25), a very hard one only
costs more: the jet is lost when its health is gone, upside down, off the airfield or into something solid. Direct is
as before (60 m/s, 5 m/s of sink, 10 degrees of bank).

**The auto-land.** Press L (Easy or Assisted) when you are lined up with either end of the strip, within 1500 m and
above 30 m: the HUD says AUTO-LAND and the runway number. The jet lowers the gear and flaps, flies the glide path,
flares and rolls out, and brakes; take the stick, or the mouse, for a third of a second, or press L again, to take it
back. If it will not engage the HUD says why. It lands in the first third of the strip: ~35 m/s, 1 to 3 m/s of sink.

**The glide guide.** In the approach cone, nine gold boxes show the path to the touchdown point: fly through them.
TOO HIGH / TOO LOW / TOO FAST / TOO SLOW tell you what is off. The HOME diamond (or the arrow at the screen edge)
points at the field with the distance; the minimap marks the runway.

## Missiles, the salvo, target marks and the bomb sight

**Irrlicht and Hagel: the Ho 229's rockets**

The Ho 229 carries four **Irrlicht** guided rockets and twenty-four **Hagel** unguided rockets besides its cannon and
bombs. Both are rearmed when the ground crew turns the jet round after a landing.

- **Locking on.** With the Irrlicht in hand, keep a demon near the nose. A ring closes round it with a rising beep;
  when it turns solid red and reads LOCK, press **R**. The Irrlicht follows the demon and bursts beside it: one is
  enough for an ordinary Nachtmahr. The lock is lost if the target slips far off the nose, flies out of range, dies or
  goes behind a hill. Easy locks fastest and widest, Direct slowest and narrowest.
- **Firing straight.** Without a lock, R fires the Irrlicht straight ahead. It bursts on whatever it meets, the ground
  and the dead on it included.
- **The Hagel.** Press **1** to switch to the Hagel. Each press of R sends six rockets in a quick ripple. They fall a
  little as they fly: put the round **rocket pip** on the target before you fire.
- **Targets.** Every enemy in the sky or on the ground gets a diamond and its distance; an arrow at the edge of the
  screen points to those out of view. **Tab** cycles them nearest first, **T** picks the one nearest your nose, and
  the lock prefers the one you picked. The small gold circle ahead of a flying enemy is where your cannon rounds meet
  it (Settings can hide it).
- **Bombing.** A ring on the ground shows where a bomb dropped now will land. It turns red when an enemy is inside the
  blast, and on Easy a DROP cue tells you when. **M** gives a look straight down at the point. After each stick the
  HUD tells you whether you hit and how many fell.
- **Together.** In co-op everyone sees your rockets and their trails. The host decides what they hit, and you never
  hurt your partners.

## Rocket intercepts

**The Wiederkehr rocket.** Once the airfield gate on the Schneise is open, the rocket on the table at the Stellung is launched on a timetable: the first one three rounds after the gate, then every four rounds, then five, six, seven, never more than eight apart. A siren, a banner and a call from your squad warn you at the start of its round, and about a minute later it lifts off.

**Shoot it down.** It climbs slowly at first: the first rocket takes twelve seconds to reach the top of its climb, and every launch after it a second less, down to six. That is your window. The cannon takes about three seconds on target, two Irrlicht missiles do it (its lock takes twice as long as on a demon) and so do eight Hagel rockets. The pilot who lands the hit that destroys it gets a **free tonic** you do not own yet (or a tier on one you hold when you are at the cap, or 2,500 Scrip when there is nothing left to give), once per launch. Everyone else who really hurt it gets 400 Scrip. The first time you do it, the pilot's log goes in the Archive and you earn the Rocket Down medal.

**Blow it up on the table.** A grenade, a rocket or a bomb that goes off beside the rocket while it stands on the table hurts it too. Destroy it there and it never launches, and the players who did the damage share 1,200 Scrip; no tonic, because the free tonic is for the sky. That launch is spent: the next one comes on schedule.

**If it gets away**, it comes down somewhere: about six seconds after it is out of sight a STAUB strike is announced on one zone (the Grounds, the Yard, the Airfield or the Stellung) with a purple mark on the map, and at the start of the next round a dust cloud lies over it until that round ends. Inside the cloud you see little and you move slower, but it never hurts you: it cannot kill you and it is never the last hit.

## Demons in the air

**Demons.** Nachtmahre are the night flyers that hunt your jet. They gather ahead of you, hanging in the windscreen,
then one at a time flares its wings and screeches (the tell) and comes straight at your nose: hold the gunsight's
lead marker on it and fire. If it gets past you it claws the airframe, peels off and gathers ahead again. On Easy one
attacks at a time and a single cannon hit brings one down; on Assisted and Direct more attack together, and one may
get on your tail: a red arrow, BEHIND YOU and a warning tone tell you, and a hard break turn shakes it off. Each
demon glows with a warm core and a dark ring, so you see it against snow, cloud and night alike. Shooting a whole wave
down brings a WAVE CLEAR and a quiet 30 seconds. In co-op, both pilots see the same demons and either can shoot them.

## The airship Totenvogel

**TOTENVOGEL** (the airship). A black airship that carried STAUB toward the front on 20 December and never landed;
its crew are still at their stations. It comes to the airfield of the Crossroads Inn once the Ho 229 has flown in
a match, first on round 14 and every 12 rounds after.

- **The fight.** Four phases, each with its goal under the boss bar and a pip per part:
  1. *The Escort*: destroy the flak turrets (4 of 6). Demons launch from its bays.
  2. *The Engines*: destroy the four engine pods (missiles and rockets work best; each one slows it, and the
     turrets on that side lose power for 15 s).
  3. *The Spine*: the armour on its back opens and five gas cells glow. Bomb them from above (the bomb sight
     shows the impact point on the deck) or strafe the spine end to end.
  4. *The Fall*: it burns and comes down on the grass north of the runway. Destroy the gondola before it lands
     and it breaks up in the air. If it lands, its crew come out on foot: hold the airfield.
- **Its attacks** (each has a tell): flak (a turret's lamp swings onto your jet and narrows, a rising whine; turn
  off your line), the broadside (a bell, lamps run down one side: do not fly alongside it), the STAUB vent (a pale
  glow under the tail, then a dust curtain that dims the view and spools your engines down), the escort (the bay
  doors glow red, a horn), the crew drop (canopies under the gondola: crew risen land round the airfield) and
  falling debris in the fall.
- **On the ground.** A flak gun by the control hut and two searchlights: Use to take one, Use or jump to leave.
  A part held in a beam takes more damage and a turret in a beam shoots wide. Squad bots take a free station.
- **Boarding** (optional, phase 3): come down by parachute inside the marked ring on its back and you are inside
  the gondola with its crew and the Kapitan. Kill him: the ship loses half its gondola, you get Scrip and a free
  perk tier, and the floor hatch opens (Use it to drop out under a parachute). You are thrown clear when the fall
  starts.
- **Rewards.** Brought down in the air: a perk tier for every player, a jet upgrade for the rest of the match
  (6 Irrlicht a load, the ground crew twice as fast), the airship's log in the Archive, the medal *Vogelfänger* and
  the calling card *Totenvogel*. Beaten on the ground: the perk tier and the log.
- **The ground crew** turn the jet round in 8 s during the fight and hang drop tanks on it (it burns about half the
  fuel while the airship is up). Losing the jet does not end the fight: the crew have another one ready within
  seconds.
- If nobody brings it down it turns away after a long while and comes back two rounds later.
