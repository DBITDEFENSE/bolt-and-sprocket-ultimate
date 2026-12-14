# Fear check (UPDATE 36 §12, T-422)

Twelve short scripted runs in a real Map 0 match on Fear **Normal**, round 1, nothing else spawning (the round is held
with nothing queued). The probe is `gravelight/tools_src/fear_check.gd`: headless, silent, in **real time**. The spots
time their warning with the wall clock, so a faster run would shorten it. It walks at 1.6 m/s, a careful walk. It
mashes Use at 6 a second, 0.6 s after a grip starts. It fires back 1.5 s after a grip or an ankle lets go, and 0.6 s
after any other hit, the way a player turns on what hit them. Logs, on the PC that ran them (`.smoke_logs/` is not in git):
`.smoke_logs/u36/fear_check_a.log` (runs 1 to 3 and 6 to 8), `fear_check_b.log` (4, 5, 10, and the first 9, 11, 12)
and `fear_check_c.log` (9, 11, 12 again after the fixes below).

**In short:** 9 of 12 landed on paper; 1 half-landed (the cave-in, a pressure more than a fright); 2 didn't land and
were reworked, then landed: the power trip (nothing you could see for 5 s; barely darker) and the director's pacing
(small scares every 10 s). The floor grab (run 3) is the one to soften first if play says it's cheap. Two snatch
questions stay open: a miss seen once, and a drop onto a roof.

**What this can and cannot say.** A script can't be scared. What it gives is the timeline a player meets: how far
away the warning comes, how long before the hit, what the grip does to your health, how you get out. Whether each
scare *lands* is my judgement from that timeline and from the pictures in `docs/u36/shots/`. Nobody has played the
Deep with hands and sound yet (NOT_DONE D13). Where I doubt a scare, I say so. One that clearly didn't land was
reworked and run again.

| # | Run | What the player meets | Landed? |
|---|-----|-----------------------|---------|
| 1 | Root Hall roof | Heard at 8.7 m, about 4 s before it drops at 2.4 m. Grip: −12, then −4 every 0.5 s; mashing frees you in 1.9 s (100 → 76). | **Yes** |
| 2 | Tally Room wall | Heard at 6.1 m, 2.7 s before. Same grip, out in 1.5 s (100 → 80). | **Yes**, but it repeats run 1 |
| 3 | The Crawl's floor | Heard at 5.3 m, 1.9 s before. Rooted 1.6 s with the gun up; its first swipe lands 0.5 s in (100 → 50). | **Yes**, the harshest |
| 4 | The chapel's body under sacking | Heard once at 6 m, then nothing for 20 s. On the third pass it gets up 2.8 m behind you; its first swipe lands 1 s later (100 → 50). | **Yes**, the best of them |
| 5 | The power trip | First run: nothing you could see for 5 s, rooms barely darker. **Reworked**: the first lamp dies 0.7 s after the trip sound, the nine in view go out toward you over 2.6 s, the room goes cold and dark. | **No, then yes** |
| 6 | A cave-in between you and a mate | It falls in the Root Hall to Chapel doorway, 4.0 m from you and 1.9 m from your mate: dust, guttering lamps, the way shut. Cleared by 22 s. | **Half** |
| 7 | Root Hall, shooting the roof on the warning | Heard at 8.7 m; your shot 0.8 s later drops it early, 5.2 m away, with no grip. 3 s later it's 1.5 m from you, an ordinary chase. | **Yes**, as the reward for listening |
| 8 | Root Hall grab with a squadmate 7 m back, no mashing | Grip at 2.0 m; the bot shoots it off you in 1.5 s (100 → 80). | **Yes** |
| 9 | The director alone, 3 min | First run: a silence, a voice, a silence in 22 s. **Reworked.** Now one every 35 s: silence, voice, power trip, voice, silence. | **No, then yes** |
| 10 | A voice behind you, then the silence | A voice or digging 9 m behind you. Then music −9 → −27 dB and ambience −5 → −23 dB over 1.2 s, held, back at 9.5 s. | **Yes**, if rare (see 9) |
| 11 | The snatch in the yard, a squadmate shooting | 4 s of circling, a 2.3 s dive, carried up. The bot shoots it from 520 to 100 but not dead; at 7.5 s it drops you from 34 m. Landing downs you. | **Yes**; see the roof below |
| 12 | The snatch: killed high, DEPLOY | You kill it 3 s into the carry, 23 m up. It lets go; DEPLOY 0.9 s into the fall opens the canopy at once; you land in the horde (100 → 50). | **Yes** |

## The runs

**1. Root Hall roof.** You come in from the Crawl. 8.7 m out you hear the scrape and the breath and see earth trickle
from the roots, a good 4 s before anything happens. At 2.4 m it drops: your view snaps onto it, aiming down sights is
locked, the edges close in. Mashing Use frees you in 1.9 s. The warning is long enough that a player who knows the
Deep can answer it (run 7). Someone who doesn't will be caught, and that is the scare. *Landed.*

**2. Tally Room wall.** The same grab from a wall, heard at 6.1 m, 2.7 s before. It works for the same reasons, but the
wall and roof grabs are one mechanic. Two in a row on the same floor will feel like a pattern, not a fright. The
director already never repeats a scare kind back to back. *Landed; keep them apart in a match.*

**3. The Crawl's floor.** Heard at 5.3 m, 1.9 s before. A hand takes your ankle and roots you for 1.6 s, gun still up.
Its first swipe lands 0.5 s in, for 50: half your health, in the prone-only Crawl. That is the strongest moment on
paper and close to unfair. The 0.5 s is shorter than most players' reaction. It stays because you keep your gun and
the warning came first, but it's the first one to soften if your play test says it's cheap (`fear.json` ambush
`rooted_s`, or a later first swipe). *Landed.*

**4. The chapel's body under sacking.** A shape under a sack by the chapel wall. Walking in, you hear the scrape once,
6 m out, and then nothing: two passes go by and it stays a sack. On the third pass it gets up 2.8 m behind you, with
the snarl. Its first swipe lands a second later, for 50. A player who answers that hit kills it (the probe did, 0.6 s
later). One who walks on is down in 2.5 s; the first run without the answer showed that. It's the slowest scare and
the strongest one: it works on suspicion, and the dread of the second pass is the part a script can't measure. In
the first run it also downed a probe that had already been weakened. On Normal that's fair, since you were warned 20 s
before. *Landed.*

**5. The power trip.** You stand in the Salt Drift looking down it, nine lamps within 26 m. *The first run:* the trip's
sound played and nothing you could see changed for 5.2 s. The wave had started at the far end of the *whole* Deep,
0.32 s a lamp, and the lamps in view went out 5 to 8 s after the sound. A dead lamp also kept 0.42 of its light, so
the power-off pictures looked only a little darker. The sound and the dark came apart and neither was frightening.
*Didn't land: reworked* (below). *The rerun:* the first lamp in view dies 0.7 s after the sound, then the others
toward you, the nearest (2.7 m) last, 2.6 s for the nine. The rooms go from warm lamplight to the cold pool of your
own lamp (compare any `*_power_on.jpg` with its `*_power_off.jpg` in `docs/u36/shots/`). The dark stays until someone
throws the Pump Hall switch on Level −3, which is the second half of the scare: somebody has to go. *Landed after the
rework.*

**6. A cave-in.** You're in Root Hall, a squadmate in the Chapel. The roof comes down in the doorway between you, 4.0 m
from you and 1.9 m from them: a dust screen, the lamps near it gutter, the way is shut until it clears (22 s later the
two of you met again). It isn't a fright by itself but a pressure: you're cut off for a while, with your mate's
voice on the other side. With zombies around it bites. In an empty corridor it's a curiosity. *Half landed; keep.*

**7. Shooting the roof on the warning.** The same roof as run 1. You hear it at 8.7 m and put a round into the roots
0.8 s later. It drops early, 5.2 m away, with no grip, and becomes an ordinary chase. This is the scare's other half:
the Deep teaches you to listen, and listening pays. *Works as designed.*

**8. A grab with a squadmate behind you.** You don't mash. The bot 7 m back shoots it off you in 1.5 s, faster than you
can mash out yourself. The squad matters down there, which is the point. *Landed.*

**9. The director alone, three minutes.** You walk between Root Hall and the Chapel alone, at full health, shooting the
horde as it comes. The director picks scares while you're calm. *The first run:* a silence at 28 s, a voice at 40 s,
another silence at 50 s. The gap rule counted only from the last *big* scare, so the small ones could come every 10 to
12 s, and a silence that comes every 20 s stops being a silence. *Didn't land: reworked* (below). *The rerun:* a
silence at 28 s, a voice at 63 s, the power trip at 98 s, a voice at 133 s, a silence at 168 s. That's one every 35 s,
one big among them, and the dark stayed because nobody threw the switch. In the same 3 minutes about 30 horde zombies
came down to you, one every 5 s, which kept the calm score from climbing to "bored". No director ambush or cave-in came
on this walk; those need a spot ahead of you that is asleep (run 1 to 8 used them) or a doorway with a second way
round. *Landed after the rework; pacing is still the part a real match tests best.*

**10. A voice behind you, then silence.** In the Galleries' Salt Drift: a far voice or digging plays 9 m behind you, from
the side you just came from. Then the silence: the music falls from −9 to −27 dB and the ambience from −5 to −23 dB over
1.2 s, stays down, and comes back at 9.5 s. Both are cheap, and both work only if they're rare. The voice is a lie
you check over your shoulder; the silence is the held breath before something that may not come. Run 9 showed they
weren't rare enough (below). *Landed, after the pacing fix.*

**11. The snatch in the yard, with a squad.** Round 1, the yard north of the Inn, a bot 8 m away. A screech and its
shadow: it comes in from 73 m and circles 30 m over you for 4 s, then dives 2.3 s and takes you up. The bot fires the whole time and takes it from
520 to 100 health, not enough. After 7.5 s of carry it lets you go on purpose from 34 m, over where the zombies are.
You hit 2.2 s later and are downed, never killed. It's the most spectacular moment in the update and it reads as fair:
long warning, a squad that can save you, a fall you survive. **One problem:** the drop landed the player on a roof
10.7 m up (they were still there 2 s later). Downed on a roof, a squadmate has to find a way up to revive you. That's
not checked (NOT_DONE B20). *Landed.*

**12. The snatch, alone: kill it high and deploy.** The same approach. You shoot it dead 3 s into the carry, 23 m up.
It lets go; you rise 2 m on its climb, then fall; DEPLOY 0.9 s in (on screen as `DEPLOY [F]`, in the pictures) opens
the canopy at once at 25.6 m. You drift down for about 6 s into the horde under you and take a hit for 50 before you
can answer. A good scare with an exit you earn. *Landed.*

## What changed because of this check

- **The power trip (run 5) didn't land, so it was reworked.** The wave took every lamp in the Deep, farthest first,
  0.32 s apart. In view of you nothing happened for 5 s, then the near lamps died 5 to 8 s after the trip's sound,
  long after the sound. A dead lamp also kept 0.42 of its 3.8, so the power-off pictures were barely darker. Now only
  the lamps within 26 m take part (the rest go at once, out of sight), the first 0.6 s after the sound, and a dead
  lamp keeps 0.12, leaving your own lamp's 6.7 m pool and dark past it. `fear.json` lights `wave_m`, `lead_s`,
  `off_energy`. The power-off pictures were rendered again.
- **The director's pacing (run 9) didn't land, so it was reworked.** `min_gap_s` counted from the last big scare only,
  so the small ones (a voice, a silence) came every 10 to 12 s while you were calm. Now no scare of any kind comes
  within `small_gap_s` (35 s) of the last on the same player (`fear.json`, `FearDirector.may_scare`, a test).
- **Seen once, not reproduced:** in an earlier probe run the snatch dived twice and left without taking anyone, right
  after a down and a revive in the run before. In the clean rerun it took the player both times. The probe now logs
  each condition of the catch at the dive; NOT_DONE B19.
- **The snatch's carry view** (found in the pictures, not by the probe): reared up 55° with you under its chest, it
  showed its belly and the sky. It now carries you nose up 25°, 1.35 m ahead of its centre, so you look up into the
  mask and the open jaw between its hands (`snatch.json` carry).
