# UPDATE 25 "HEAVY HANDS": text for the Field Manual (the wiki of UPDATE 24)

UPDATE 24 (the launcher's wiki, generated from the game data) has not run yet, so there is no wiki to add to. This
file is the copy for its Controls and Combat pages; when UPDATE 24 builds the generator it should read the key
names from `data/gravelight/input_defaults.json` (actions `prone`, `shove`, `check_watch`, `tuning_panel`,
`tuning_ab`) and the numbers from `data/gravelight/melee.json`, `movement.json` (`dive`) and `perks.json`, not from
this text.

## New controls

| Action | Keyboard and mouse | Controller |
|---|---|---|
| Prone | P, or the mouse's back thumb button; hold Crouch also goes prone | hold B |
| Dolphin dive | sprint, then Prone; or sprint and HOLD Crouch (a tap still slides) | sprint, then hold B |
| Shove / kick | Alt, or the mouse's forward thumb button | hold LT and press R3 |
| Grab a body shield | Shove again on a staggered risen | the same |
| Throw the shield | Shove, or Grenade (G) while you hold a body | LT + R3, or RB |
| Check watch | hold O | not bound (bind it in Settings > Controls) |
| Tuning panel | F1 (dev runs, or Settings > Gameplay > Developer) | not bound |
| Tuning panel A/B | hold F2 | not bound |

Every key can be rebound in Settings > Controls. No older binding moved.

## The dolphin dive

Sprint and press Prone, or hold Crouch out of a sprint. You leave the ground in a committed forward arc, about half
a second in the air and close to five metres from take-off to stop. You cannot aim, fire or reload in the air. You
land on your belly, prone, and take a short moment to get up; hold Sprint through it to come up running.

- A dive that lands more than three metres below where it started hurts, more the further you fall. An ordinary
  fall still costs nothing.
- Diving into the risen knocks the ones you land among back a little.
- With no room ahead the dive becomes a slide.

## The shove

A shove pushes up to two risen in front of you back about a metre and a half and staggers them for a moment. It
does very little damage and pays no Scrip; it buys room. It costs stamina and has a short cooldown.

- Bosses do not move. Heavier kinds give ground only a little.
- A body pushed over a drop of two and a half metres or more dies by the fall, and the kill is yours. On Totenhafen
  the quay and the piers have gaps in their rails; so does the wing walk of der Kranich.

## The body shield

On in Story mode, off under Classic Rules (Settings > Gameplay > Body shield; online the host decides).

Shove an ordinary risen, then press Shove again while it is staggered: you take it by the collar and hold it in
front of you with your left arm.

- Swings from in front land on the body, not on you, until it gives out.
- A hit from behind, or any boss's hit, breaks your hold.
- You move at aiming speed and can use a pistol one-handed. No sprint, slide, dive or climbing while you hold.
- Throw it with Shove (or the Grenade key): it knocks down the risen it flies into.
- Only the ordinary risen can be held. Never a named person, a villager or a nurse, a crawler, one that burns, or
  any special kind.

## The knife

The lunge is as before in Classic. In Heavy it reaches three metres, needs a clear line to the target, and turns
your view a little onto it.

## Perks that touch the new moves

| Perk | What it adds |
|---|---|
| Marathon Malt | the shove costs no stamina; you get up from a dive faster (more with each tier) |
| Blastproof Bock | no fall damage from a dive; a dive from two metres or more lands with a shockwave |
| Ironhide Stout | a body shield takes more before it gives out (more with each tier) |
| Hawkeye Brandy | faster aiming (as before) |
| Trigger Tonic, Twin Barrel, Packmule Porter | reload, fire rate, third weapon slot (as before) |

## The weapon bar

A bar across the top of the screen shows your weapons as silhouettes with their ammunition, the Crucible tier as
pips, and your knife and grenades at the end. Settings > Gameplay > Weapon readout: Top bar, Classic corner, or Off.

## Heavy and Classic

Settings > Gameplay > Feel picks how the game handles. Heavy: the gun has weight when you turn and strafe, your aim
comes back to where it was after a burst, you stop and start faster. Classic: the game as it played before this
update. Online the host's choice is the match's.

## Accessibility

Settings > Accessibility > Reduce camera motion switches off the head bob, the camera's roll and the landing dip.
