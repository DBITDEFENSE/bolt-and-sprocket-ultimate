# Brief T-394: the flak line ("add anti aircraft guns to buy that will shoot down blimp in first map. bots can buy these")

The blimp is the airship boss TOTENVOGEL on Map 0 (`gravelight/enemies/totenvogel/`,
`data/gravelight/bosses/totenvogel.json`, `docs/u27/t369_totenvogel.md` and its design file). Today the ground can
only help: one free flak gun by the control hut that a player must sit on (a bot on it does a tenth of the damage)
and two searchlights. In the owner's game of 2026-12-08 (`.smoke_logs/u29/owner_game_2026-12-08.log` in the main
checkout) the second visit took 718 s to bring down and the third landed. The owner wants guns that are **bought**
and then **shoot it down themselves**.

## What to build
**Flak emplacements on Map 0 that a player or a squad bot buys with Scrip. A bought gun has a crew of its own, stays
for the rest of the match, and fires on the airship every time it comes.**

- **Three emplacements**, each on open ground with a clear sky toward the ship's arrival and loop (`path` in the
  json) and a walkable spot in front of it: one on the airfield (not on top of the free gun at [-46, 46], which
  stays as it is), one near the Inn's yard or grounds, one on the east side toward the rocket site. You choose the
  spots by probing: on the navmesh's reach for a human and a bot, off the zombies' lanes and off every authored bot
  route, off the runway, the apron and the taxi line, not inside a set piece's area (the V2 launch, the exfil, the
  squads' entry points in the log), nothing gets stuck on it.
- **Data**: `data/gravelight/flak_line.json` (yours): the spots, the price, the gun's numbers, the bots' rules'
  defaults, the lines. Spawn them from that table at map load on every peer (the way `MapRoot` spawns ladders and
  zip lines from map data), with a collider and, if the nav probes show bodies catching on it, the lightest thing
  that cures it. **Do not regenerate Map 0** unless a probe proves you must; if you must, say so to the lead first
  in a hand-back, because it re-sets Map 0's navigation fingerprint.
- **Buying**: an `Interactable` in the game's own pattern (read how a wall-buy, a tonic machine and
  `TotenvogelStation` do prompt, hold, price, refusal, co-op). The prompt says what it is and what it costs and that
  it fires by itself on the airship. Lead's numbers to start from: 4,000 Scrip each, no power needed, buyable from
  the start of the match, never sold twice, never refunded. Host-owned; clients and late joiners see which are
  bought; the buyer's Scrip is charged on the host by the existing path.
- **Firing**: during a visit each bought gun tracks and fires led, time-fused shells at a live part of the current
  phase's kind, by its own rule (nearest in range and in arc; a part in a searchlight's beam first). Damage goes
  through the same `JetTargets.hit` path the station's shells use, host-side, kind flak, so armour by phase, the
  beam's bonus and the co-op rules all hold. Barrel turns at a rate; tracers and bursts on every peer (reuse the
  station's shell pool and the burst look; pooled, nothing allocated per shot); a sound (reuse `totenvogel_flak` or
  the station's; generate a new one with the repo's audio tools only if it reads wrong). The gun idles pointing up
  when there is no ship. If shooting the flying demons (Nachtmahr waves) falls out of the same target list for
  free, a bought gun may do it; if it costs design work, leave it and say so.
- **The numbers that matter** (tune by the smoke below, one human's scaling, Easy, no pilot in the air and nobody
  on the free gun):
  - three guns bought before the siren: the ship is **down in the air**, in 360 to 480 s from the siren;
  - two guns: it reaches the fall and the outcome is close (either way in different seeds is fine);
  - one gun: it **lands** (one gun is help, not the answer);
  - with a scripted Easy pilot flying as well, three guns cut the pilot's own fight time roughly in half.
  Guns do fixed damage, so more human players (more hp) make them matter less: that is intended; write the three-gun
  time at two and at three humans in your note.
- **Check the scaling line.** The log says `[totenvogel] begins on round 14 (visit 2, 3 players' scaling, horde 55)`
  for one human with two bots, while `_doc_hp_solo` says one human pilot "with or without bots" gets the solo row.
  Find out which of hp and horde that 3 applies to. If bots count as humans for the ship's hp, that is a bug against
  the file's own rule: fix it, with a test, and give the hp before and after.
- **The look**: our own procedural model in the repo's style (`docs/ART_BIBLE.md`, `docs/WEAPON_MODELS.md`,
  how `TotenvogelStation` and the Sherman are built): a light four-barrel gun on a cross mount in a ring of sandbags
  with shell crates, a tarpaulin over it until it is bought, two crew figures at it once it is (the game's own
  people models, standing; no new animation needed beyond turning with the mount). No insignia, no maker's names;
  the game text calls it a flak emplacement. It must read at night (a shaded work lamp once bought) and from the
  air. Render it under WSL (one render at a time, the lock): unbought, bought, firing at night, and from a jet at
  300 m; look at the frames yourself; put them in `morning/screenshots/u29/flak_line/` in the main checkout.
- **Telling the player**: the Tower says once that an emplacement is crewed and, on the siren, how many guns are on
  the line (text lines in the json, played by the encounter's own `say`; no voice bake). The emplacements are on
  the minimap and the wiki data the way wall-buys are. A hint the first time the ship comes with none bought.
- **Bots buy them** (`gravelight/bots/`, `data/gravelight/ai/economy.json`: a new kind beside the others, additive).
  **Wait for the lead's word that T-391's bot fixes are merged into `u29-lead`, then merge `u29-lead` into your
  branch, before you write this part**; build everything above first. Rules to start from, all in the json:
  - a squad bot buys an unbought emplacement when the airship is here or due (the jet has flown this match and the
    round is within `due_rounds` of the next visit), it has the price on top of its reserve, and no other bot is
    already on the way to that one; while the ship is in the sky this errand ranks above everything but a revive
    and its own survival;
  - at most `per_bot` (1) each per match unless the ship is in the sky and guns are still unbought;
  - it walks there by T-382's rule (`BotBrain.shop_stand`, a stand on the shop's own floor, a give-up with a
    reason), the same for the bot-mode agent (`AgentPlan.errand_for`, with `shop_stand` and `shop_skipped`);
  - a human's order on the command wheel or a mark on the gun sends a bot to buy it, if those systems take a new
    kind cheaply; if not, say so.
- **A dev launcher button** ("Airship — the flak line bought") beside UPDATE 27's, the same way `play_u27.gd` does.

## Show it
- `test_u29_flak_line.gd`: the table loads; buying charges once and refuses a second buyer; a bought gun fires only
  in a visit, only at live parts of the phase's kind, through `JetTargets.hit`; a client's view of the bought set;
  the bots' rule (buys when due and rich, not when poor, not two bots for one gun).
- `smoke_flak_line` (headless, seeded): the four cases above (three, two, one gun, three with the pilot) with the
  times printed; `smoke_flak_line_bots`: a squad of three bots with 6,000 Scrip each and the ship due, no human
  buying: at least two emplacements bought before or during the visit, each from a stand on the ground, no bot
  stuck at one.
- Once on your final code: the script check, your test, `-gselect=test_u27_totenvogel`, `-gselect=test_bot_brain`,
  and the smokes `smoke_totenvogel`, `smoke_totenvogel_online`, `smoke_map00*`, `smoke_bots_shop_m0`,
  `smoke_botmode`.

## Not yours
The jet's scripts and start (T-392 and T-380), Kaltenbrunn, the review's lines in `gravelight/bots/` (T-391: build
on them, do not redo them), the free flak gun and the searchlights' own rules (they stay), `gen_map00*.gd` unless
the rule above allows it.

Worktree `C:/Users/Devin/PROJECTS/bolt-and-sprocket-ultimate/.claude/worktrees/agent-adb142f259e7543fb`, branch `u29-4-flak`.
Note: `docs/u29/t394_flak_line.md`.
