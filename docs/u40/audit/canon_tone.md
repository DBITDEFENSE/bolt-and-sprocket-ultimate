# UPDATE 40 audit: canon, tone and naming material

Reader: canon_tone. Read-only. No Godot run, no test run. Paths are relative to the checkout root (`.wt/u40-00`).
"Not verified" means I did not open the code or line. Everything in sections 5 and 7 marked NEW is raw material I wrote, not canon.

## 1. Files read (path, lines)

| File | Lines | How read |
|---|---|---|
| docs/work_orders/UPDATE_40.md | 196 | whole |
| docs/CANON.md | 397 | whole |
| docs/LAZARUS.md | 621 | whole |
| docs/TIMELINE.md | 62 | whole |
| docs/gravelight/LORE.md | 889 | whole |
| docs/gravelight/CHARACTERS.md | 1110 | whole |
| docs/gravelight/PERKS_LORE.md | 1244 | whole |
| docs/gravelight/CANON_GRAVELIGHT_NAMES.md | 124 | whole |
| data/gravelight/perk_lore.json | 414 | whole |
| data/gravelight/tips.json | 85 | whole |
| data/gravelight/quests/map00_radio.json | 64 | whole |
| gravelight/tests/unit/test_u11_egg_guard.gd | 23 | whole |
| gravelight/tools_src/egg_guard.gd | 60 | whole |
| gravelight/tests/unit/test_tips.gd | 63 | whole |
| gravelight/tests/unit/test_game_mode_name.gd | 51 | whole |
| gravelight/tests/unit/test_machine_lore.gd | 61 | 50-61 |
| data/gravelight/perks.json | 791 | ids, names, tier names (script + grep) |
| data/gravelight/machine_lore.json | 652 | keys only |
| data/gravelight/cosmetics/*.json (stamps 90, charms 148, chalk 375, gestures 73, others) | - | `_doc` + every `name` (script) |
| data/gravelight/powerups.json | 28 | names, bag (script) |
| data/gravelight/bell_ritual.json, bell_guardians.json | 38, 67 | ids, names (script) |
| data/gravelight/map00.json | 629 | top keys, `round_bosses` |
| data/gravelight/vo/lines.json | 34100 | about 50 Operator and Jakub lines (script) |
| gravelight/weapons/weapon_cosmetics.gd | 467 | 1-80 |
| gravelight/autoload/scrip_bonuses.gd | 249 | grep hits only |
| docs/gravelight/EASTER_EGGS.md | 704 | headings, 226-245 |
| docs/gravelight/MULTIPLAYER_PROGRESSION.md | 386 | 36-85 |
| docs/STORE.md | 176 | headings, Coupon lines |
| docs/work_orders/UPDATE_36.md | 331 | 48-62 |
| docs/work_orders/UPDATE_39.md | 183 | grep (bell, boss, guard, file list) |
| docs/u36/GRAVELIGHT_LEFTOVERS.md | 191 | grep hits |
| docs/HOMAGE_BOSSES.md, docs/THE_BAR.md | 1423, 1087 | grep hits / headings only |

Not read: docs/JINGLES.md, docs/gravelight/VO_SCRIPT.md, ECONOMY.md, WEAPONS.md, docs/u36/DEEP_LAYOUT.md (headings only), the other notes in docs/u40/audit/.

## 2. What exists today (precise: classes, functions, signals, data keys with example values, profile keys, tests)

### 2.1 The world's own nouns (all usable as roots for new names)

| Kind | Canon items | Evidence |
|---|---|---|
| Substance | Nachtglas (black glass, violet-amber veins; "the only saturated thing in the world"); STAUB (violet dust); Lazarusblut | docs/CANON.md:112; docs/gravelight/LORE.md:18; docs/CANON.md:11-90 |
| Nachtglas behaviour | hums at about 19 cps; remembers impulses (Nachhall-Hypothese: dead tissue replays its last impulse); spreads along nerves (Verglaste); enhances living tissue when diluted; responds to sound (a tuned bell shatters saturated tissue); moves things (objects go missing, others turn up) | docs/gravelight/LORE.md:36-45 (41, 44, 45) |
| Cost of use | every benefit has a price | docs/gravelight/LORE.md:54-57 |
| Firms | Helvetia Automaten AG (motto "Ein Griff, ein Genuss."; mascots Fassl, Flitzi, Feldwebel Pomp, Esel Ede, Kaboomer); Darkmatter Subscriptions LLC (never known to the squad) | docs/gravelight/CANON_GRAVELIGHT_NAMES.md:112-114; docs/CANON.md §2 |
| Departments | Abt. I Physiology (Reinholt), Abt. II Resonance (Fasbender; Pylons, the Ashlight prototype bench), Abt. III Formulation (Venner), Mine Ops (Mahlknecht), Security (Maj. Lenz), Infirmary (Brandauer) | docs/gravelight/LORE.md:196-203 |
| Systems | the Ledger, Scrip (symbol ǂ), the Operator, the Crucible ("MOD. R-E · PAT. PEND. BLZ-40417"), the requisition crate and Liesl's tin drummer ("Herr Tamtam", the one true mystery), the Marke, the Hauptschalter | docs/CANON.md:207-220; docs/gravelight/LORE.md §4.2, §7 |
| Map 0 people | Käthe Vogt (innkeeper; inn opened 1836), Josef Brenner, Gerd Lanz (deserter, hayloft), Hanne Ebert (carter's widow, Room 3), Lotte Hager (courier), Jakub (coal cage), the Cousins (round 10), Lutz the farmhand (trench gun chalk) | docs/gravelight/LORE.md:669-677; docs/gravelight/CHARACTERS.md:982-984; docs/gravelight/PERKS_LORE.md §4 |
| Map 0 objects | bar radio and 3 frequency notes; Kreuzweg guest book, wireless log, Käthe's drawing, unsent letter (Room 3), Helvetia delivery docket, Marke poster; the burning C-47 in the east field | docs/gravelight/EASTER_EGGS.md:234-236; docs/gravelight/LORE.md:646-654; docs/gravelight/MAPS.md:90, 259 |
| Tonic makers (one human per tonic) | Otto Kessler (brewmaster), Sr. Agnieszka Wróbel (nurse who counted pulses aloud), Dr. Ilse Vogt (shift chemist, son Pauli), Maj. Anselm Brück (moustache, rate-of-fire tables), Verena "Grossmüeti" Gähwiler, Halina "Sowa" Kurek (sniper, teacher), Fw. Gustl Ammer (quartermaster who counted everything), the Pionierschule + Res Gähwiler, "no human. A friend." (Overclock), Jette Maurer (glider pilot), Sgt. Dee Marchetti (salvage yard), Rudi Fenske (pay clerk), Ignaz Wolff (propellant fitter), Konrad Fehr (slaughterman), Jost Hollerbach (well-digger, dowser) | data/gravelight/perk_lore.json `perks.<id>.human`, `.human_story` (16 rows; fine_print_fernet is lore only, not in perks.json) |
| Guns with a past already | Standing Order 17 (Ammer logs every weapon; chalk and token clamps); "*Beutewaffe, Herkunft ungeklärt*"; trench gun "Lutz the farmhand's"; Sten "chalked by Jakub"; Deacon names machines ("That turbine down there's called Hattie.") | docs/gravelight/PERKS_LORE.md:187, 193, §4; docs/gravelight/CHARACTERS.md:766 |

### 2.2 Naming patterns in use

| Thing | Pattern | Examples | Evidence |
|---|---|---|---|
| Tonics | trait compound + a drink, mostly alliterative; one exception | Ironhide Stout, Marathon Malt, Packmule Porter, Blastproof Bock, Skyhook Sekt, Magpie Mead, Ledger Lager, Cutthroat Kirsch, Mole Rat Rum; exception Rocket Man | data/gravelight/perks.json:8-712 |
| In-match tiers II/III/IV | a phrase from the maker's own story | Sunday Best; The Nurse's Count; Sowa's Patience; Ammer's Ledger; Vreni's Step; Brennschluss; Last Rites | data/gravelight/perks.json:22-740 |
| Plans (corporate) | one capital word | DURABILITY+, THROUGHPUT, DIVIDEND, SOFT GROUND | data/gravelight/perk_lore.json `plan_name` |
| Crucible gun names | funeral or liturgy pun | Eight-Ping Benediction, Stille Nacht, Chicago Lament, The Long Amen, Cheap Funeral, Stovepipe Sermon | docs/gravelight/CANON_GRAVELIGHT_NAMES.md:62-92 |
| Power-ups | one plain capital word | RESUPPLY, DEATH'S DOOR, DOUBLE SCRIP, BLACKOUT, FORTIFY, CLEARANCE, TONIC BOTTLE | data/gravelight/powerups.json:15-17 |
| Menu systems (T-267) | **plain word first, in-world name as subtitle** | Player Card / "Service Record"; Weapon Level / "Range Book"; Kill Stamps / "Tally"; Charms / "Keepsakes"; Outfits / "Kit Issue"; Medals / "Citations"; Requisition Token / "Requisition Chit"; Daily-Weekly / "Standing Orders"; Deployment / "Marching Orders"; Map Mastery / "Field Record" | docs/gravelight/MULTIPLAYER_PROGRESSION.md:54-85 |
| Store | Coupons / "Canteen Coupons"; the Store's subtitle "The Canteen" | docs/STORE.md:16 |
| Challenges, cards, charms | short period nouns, dry | "Mend Fences", "Not a Penny", "Regular's Stool", "Dented Tag", "Horseshoe Nail" | data/gravelight/challenges.json, cosmetics/*.json (names by script) |
| Ids | snake_case; VO ids `{SPK}_{CAT}_{NNN}` | `OPR_PWR_RESUPPLY_01` | docs/gravelight/CANON_GRAVELIGHT_NAMES.md:9-14 |

### 2.3 Humour register (five quotes from the game's own text)

1. Dutch, deadpan complaint: "Nine-fifty. For this. [exhausted] There's loan sharks on Polish Hill who'd be ashamed." (docs/gravelight/CHARACTERS.md:89)
2. Peg, posh understatement: "I shall file a complaint with the quartermaster. If anyone finds out who, or what, that is, do tell me." (docs/gravelight/CHARACTERS.md:202)
3. Deacon, warm and scriptural: "Fifty rounds. [exhausted] Even Job got to sit down." (docs/gravelight/CHARACTERS.md:368)
4. Wren, dark and precise: "I could do more with a sharpened spoon. I have." (docs/gravelight/CHARACTERS.md:433)
5. The Operator, sponsor cheer: "Oh dear, wrong bell! The Ledger is disappointed, but never surprised." (docs/gravelight/CHARACTERS.md:950)

Also on file: the contract voice ("There is no procedure for cancellation. The undersigned looked for one.", data/gravelight/perk_lore.json:25; "Unlimited stamina. Destination not included.", :117), the tip voice ("A crate costs a fair price and gives an unfair gun, sometimes. Sometimes not.", data/gravelight/tips.json:21; "Aim for the hat.", :26), and Reinholt ("Please. Wipe your feet.", docs/gravelight/CHARACTERS.md:940).
Register rules: "Nobody gives speeches. When someone tries, someone else cuts them off with a joke." (docs/gravelight/CHARACTERS.md:36); humour comes "from the characters, never at the expense of the dead" (docs/gravelight/LORE.md:12-22); the Operator is "always polite, always cheerful, never swears" (docs/gravelight/LORE.md:348).

### 2.4 Hard rules (every new name, item and line must pass these)

| Rule | Evidence |
|---|---|
| Nothing from any commercial game: no names, assets, audio, characters, logos or lore. Banned by name: "Pack-a-Punch", "Juggernog", "Element 115", "Monkey Bomb", "Ray Gun", "Samantha", "Group 935" and others | docs/CANON.md:393-397 |
| Player-visible text says Claude Zombies, never Gravelight; internal paths, class names and save keys keep `gravelight` | docs/work_orders/UPDATE_36.md:53-57 |
| The squad never learns the word "subscription" and never links Nachtglas to Darkmatter | docs/CANON.md:372; docs/gravelight/LORE.md:73 |
| Jakub is a person and a hero, never a joke, never a zombie, never spectacle; he refuses tonics ("I've seen what they put in those") | docs/CANON.md:299-358 |
| The Cousins are never sexualized | CLAUDE.md:32; docs/HOMAGE_BOSSES.md:58, 86 |
| The Marke is never a camp tattoo, never a number, never on a forced labourer | docs/CANON.md:197-199, 375 |
| No real Nazi symbols; the fictional Sunburst-and-Split-Bell only | docs/CANON.md:376, 389 |
| Faith is never the villain; the miracle is never mocked; labourers and prisoners are never zombies; Soviet and German soldiers are people | docs/LAZARUS.md:18-30; docs/CANON.md:376 |
| The Operator never says "Lazarus" | docs/LAZARUS.md:495-506 |
| No real-world brand names in game text; tips under 140 characters | CLAUDE.md "Rules that always apply"; data/gravelight/tips.json:2 |
| Classic Rules already turns off traits and the Marke bonus | docs/gravelight/CHARACTERS.md:32; data/gravelight/tips.json:29; docs/CANON.md:196 |

### 2.5 Existing code and data my material must attach to

| Item | Facts | Evidence |
|---|---|---|
| Gun tally | `WeaponCosmetics.dress(model, base_id, entry)` with `entry = {"charm": id, "stamp": id, "tally": kills}`; `WeaponCosmetics.tally_marks(kills, pistol)`; `stamps.json` `tally = {kills_per_mark: 50, group: 5, max_marks: 20, max_marks_pistol: 10}`; profile `weapon_cosmetics.<weapon>.{camo, charm, stamp}` | gravelight/weapons/weapon_cosmetics.gd:3-8, 66; data/gravelight/cosmetics/stamps.json:2-4 |
| Dog tags (taken) | Scrip salvage pickup `ScripTag`, toast "DOG TAGS"; charm `charm_dog_tag`; emblem `emblem_dog_tag`; calling card "Dented Tag"; tip text | gravelight/autoload/scrip_bonuses.gd:9, 238; data/gravelight/cosmetics/charms.json:22-23; cards.json:1343-1344; data/gravelight/tips.json:14 |
| Chalk and gestures | chalk "Here Before You" (first row); gesture "Slow Clap", "Salute", "Tip the Cap"; `ChalkRules` keeps chalk off egg surfaces | data/gravelight/cosmetics/chalk.json:2, 6; gestures.json:56 |
| Name filter | `name_filter.json` (`words`, `exact`), `PlayerIdentity.is_filtered` (function not verified in code) | data/gravelight/cosmetics/name_filter.json `_doc` |
| First map's egg | `map00_radio` "Glasmacher Calling", `version: 2`, two steps `s1_notes` (collect 3 `radio_note`) and `s2_tune` (sequence `["3.120","5.785","7.440"]` on `radio_m0`); quest `on_complete` `grant_all_perks: true` | data/gravelight/quests/map00_radio.json (whole); docs/gravelight/EASTER_EGGS.md:226-240 |
| Bell egg (UPDATE 39) | `data/gravelight/bell_ritual.json` (`bells`: cantor, rail_warden, last_toll; `claim: totenglocke`; `echoes: 5`); guardians "The Cantor", "The Rail Warden", "The Last Toll"; code `gravelight/world/quest_bell.gd` (not read) | script output; gravelight/tools_src/egg_guard.gd:50-58 |
| Map 0 bosses today | `round_bosses`: `totenross` round 20, `totenross_fuhrmann` round 25; the Cousins round 10; Koloss on a schedule. No boss tied to the church was found by me | data/gravelight/map00.json:422-431; data/gravelight/bosses/cousins.json, koloss.json `_doc` |

### 2.6 Tests in this area

| Test | What it holds | Evidence |
|---|---|---|
| test_tips | 30 tips, 20-140 chars, full sentence, `BANNED` = "call of duty", "treyarch", "activision", "nazi zombies", "wunderwaffe", "pack-a-punch", "juggernog", "quick revive", "mystery box", "gravelight zombies"; lore lines never say "zombie" | gravelight/tests/unit/test_tips.gd:5-6, 9-29 |
| test_machine_lore | no "subscription" or "darkmatter" in world text | gravelight/tests/unit/test_machine_lore.gd:58-61 |
| test_game_mode_name | `Game.GAME_MODE_NAME == "CLAUDE ZOMBIES"`, `Game.GAME_TITLE == "GRAVELIGHT"` (internal) | gravelight/tests/unit/test_game_mode_name.gd:8-11 |
| test_u11_egg_guard | same number of quest files; every part hash unchanged; no new part | gravelight/tests/unit/test_u11_egg_guard.gd (whole) |
| test_u27_totenvogel, test_u27_v2 | banned real designations and insignia words in boss text | gravelight/tests/unit/test_u27_totenvogel.gd:247; test_u27_v2.gd:510 |

## 3. How it is wired (who calls what and when; host or client authority; test and headless seams)

- Canon order: docs/CANON.md wins; docs/LAZARUS.md is the origin bible; docs/gravelight/LORE.md, CHARACTERS.md and PERKS_LORE.md hold the detail. CANON_GRAVELIGHT_NAMES.md is partly superseded.
- Docs feed data: `tools/build_perk_lore.py` builds `data/gravelight/perk_lore.json` (from docs/JINGLES.md) and `data/gravelight/machine_lore.json` (from the per-map sections of PERKS_LORE.md) (docs/gravelight/PERKS_LORE.md:8). `test_machine_lore` wants an entry for every `Perk_*`, `WallBuy_*` and `Crucible` node (docs/gravelight/PERKS_LORE.md:700-701). New perk flavour therefore goes into the doc first, then the generator.
- VO: lines live in `data/gravelight/vo/lines.json` with emotion tags (`[excited]`) and `{braces}` for stress; each baked line has a `data/gravelight/vo/lipsync/<ID>.json` and an `audio_manifest.json` row. New egg lines must go the same way (UPDATE_40.md:152-163). The bake needs the network and a key, so it is outside a headless audit.
- Quest text and VO hooks are data: `map00_radio.json` action keys `on_start, on_item, on_input_ok, on_complete, reset, vo, vo_squad, vo_actor, vo_category, on_vo, bot_task`; VO categories `M0_EGG_*`. The runner `QuestManager._run_actions` is named in the file's `_story` (not verified in code).
- The egg guard digests each quest file as `_file` + `key:<k>` + `step:<id>` hashes with `_`-prefixed keys stripped, plus one hash for `bell_ritual.json`; fixture `gravelight/tests/fixtures/u11_egg_guard.json`; re-snapshot tool `gravelight/tools_src/egg_guard_snapshot.gd` (gravelight/tools_src/egg_guard.gd:5-10, 33-58).
- Authority: canon text has none. Anything a player types and friends see (a gun's name, a fallen tag's name) must pass the identity sanitizer and `name_filter.json` before it leaves the machine (docs/gravelight/MULTIPLAYER_PROGRESSION.md:46; the code path is not verified).
- Perk cabinets on Map 0 are dealt onto perk spots each match by `PerkLayout` (docs/gravelight/PERKS_LORE.md:206-210), so no text or egg hint may point at a fixed cabinet position.

## 4. The work order against what exists (a table: clause | exists? | evidence path:line | what must be added)

| Clause | Exists? | Evidence | What must be added |
|---|---|---|---|
| A4 original name, look and fiction for consumables (UPDATE_40.md:85-90) | No category, no items. Nearest things: power-ups, `tonic_bottle`, Requisition Tokens, Coupons | data/gravelight/powerups.json:15-17; docs/STORE.md:16-17 | A category name, rarity names, about 20 items with fiction. Raw material in 7.1-7.3 |
| A4 "rooted in our world and the 1940s" | The world's nouns are rich and unused for items | section 2.1 | Pick a root that is not a Helvetia tonic (7.1) |
| A2 experimental Nachtglas attachments (UPDATE_40.md:67-68) | Six Nachtglas properties and the Abt. II bench exist; no attachment fiction | docs/gravelight/LORE.md:36-45, 196-203 | Eight candidates with source and trade-off (7.4) |
| A2 "works with the Crucible and the Pack-a-Punch tier effects" (UPDATE_40.md:72) | The Crucible is ours; the other name is banned | docs/CANON.md:394; test_tips.gd:5 | In all game text say "Crucible" only |
| A3 perk upgrade flavour (UPDATE_40.md:78-81) | In-match tiers have names and a fiction (three chambers, *Stammgast-Ausschank*, "the loyalty measure") | docs/gravelight/PERKS_LORE.md:134-146; data/gravelight/perks.json:22-740 | A second, clearly different fiction and one line per perk (7.5) |
| Part B silly steps in our voices (UPDATE_40.md:152-163) | The egg is two steps and wholly serious (Fasbender's confession) | data/gravelight/quests/map00_radio.json; docs/gravelight/EASTER_EGGS.md:230 | Ten silly step ideas (7.6); new VO; guard fixture update for this egg only (UPDATE_40.md:14) |
| Part B "an item taken from a boss in the church" (UPDATE_40.md:156) | No church boss found in Map 0 data | data/gravelight/map00.json:422-431 | The lead must say which boss; see section 9 |
| A8 fallen tags (UPDATE_40.md:135-140) | "Dog tags" already mean Scrip salvage, a charm and an emblem | scrip_bonuses.gd:238; charms.json:22 | A distinct name and fiction (7.7) |
| A8 a gun with a history | Kill tally on the stock exists; "Range Book" and "Service Record" are taken as names | weapon_cosmetics.gd:3-8; MULTIPLAYER_PROGRESSION.md:58, 70, 83 | Extend the tally; a new name; engraving fiction; naming through the name filter (7.7) |
| Rule 3 Classic Rules turns bonuses off (UPDATE_40.md:49-51) | Classic already disables traits and the Marke bonus | CHARACTERS.md:32; tips.json:29 | Tip and help text for the new systems in the same words |

## 5. Extension points (where new code and data should attach so nothing is rebuilt)

- **Perk upgrade flavour:** add a block per perk in docs/gravelight/PERKS_LORE.md and let `tools/build_perk_lore.py` carry it into `perk_lore.json` beside `human` and `human_story`; the makers are already there, one per tonic.
- **Gun history:** grow from `stamps.json` `tally` and `WeaponCosmetics.dress` (the entry already carries `tally`); engravings are a third dressed node beside `Charm` and `Tally` (node names at weapon_cosmetics.gd:15-16). Do not add a second kill counter.
- **Fallen tag marker:** reuse the chalk art path (`chalk.json` rows drawn by `ChalkArt`) and the existing dog-tag charm model key `dog_tag` (weapon_cosmetics.gd:76) for the look; keep ids apart from `ScripTag`.
- **Consumable and attachment names:** one new data file each under `data/gravelight/`, with `name` (plain) and `subtitle` (in-world), the same shape cosmetics rows use (charms.json `_doc`).
- **Silly egg steps:** new steps inside `map00_radio.json` (not a new quest file: the guard counts files) with `vo_category` names in the `M0_EGG_*` family; the gesture wheel (`gestures.json`) and chalk are ready verbs.
- **Text guard:** copy the `BANNED` loop of test_tips.gd:17-19 into one test that walks every new data file.
- **Archive entries:** makers' plates and Standing Order 17 entries already sit in the Intel Archive (docs/gravelight/PERKS_LORE.md:323-373); new fiction (Ammer's card, the off-ledger shelf) can be more entries of the same kind.

## 6. Hazards (UPDATE 39 files, the egg guard, the real profile, performance, the web build, net authority, anything fragile)

1. **UPDATE 39, the bell egg.** Any bell-shaped consumable, bell-bronze attachment or bell joke sits on top of U39's egg (bells cantor, rail_warden, last_toll; the Totenglocke) and its Operator lines `OPR_BELL_WRONG_*`. A consumable must never count as a ritual input. Candidates that touch bells are marked (U39) below; I advise leaving them out.
2. **UPDATE 39, the joined map.** Part B must use the church, crypt, Deep and grounds (UPDATE_40.md:152-163); U39 is rebuilding how Map 0 joins Kaltenbrunn and reads `data/gravelight/map00.json` and `quests/` (docs/work_orders/UPDATE_39.md:36). Step locations must be chosen after U39's layout is known.
3. **UPDATE 39, perk_layout.json.** Cabinets are dealt per match (PERKS_LORE.md:206-210). Plates still say fixed places ("kept under the altar steps", :323; "Smugglers' Chapel, Level −2", :333). No egg step, hint or perk-upgrade line may depend on where a cabinet stands.
4. **UPDATE 39, the vehicles' flight code.** "Ride" steps should use the horses or motorcycles (`map00.json` keys `horses`, `motorcycles`), never an aircraft.
5. **Egg guard.** It fails on any added or removed quest file and on any changed part (test_u11_egg_guard.gd). U39 and U40 both re-snapshot the same fixture (UPDATE_39.md:16; UPDATE_40.md:14): a certain merge conflict, and a full re-snapshot would silently bless changes to the other nine eggs. Update only the `map00_radio.json` entries.
6. **A banned name in the work order itself.** UPDATE_40.md:72 says "Pack-a-Punch"; docs/CANON.md:394 bans it and test_tips.gd:5 fails on it. It must not reach any string, `_doc` or VO line.
7. **Copying by effect.** The clause "never copying another game's names, art or exact effects" (UPDATE_40.md:85-90) rules out the usual chewing-gum shape: a gum machine, a dispenser with a jingle, single-use sweets. I kept every candidate tied to one of our own systems (boards, the Ledger, chalk, horses, the fourth-day rise, gestures) for that reason. The lead should still check the final twenty against known games; I did not and cannot check exhaustively.
8. **Tonics are taken.** Consumables must not be bottles, drinks or Helvetia products: `tonic_bottle` is a power-up (powerups.json:17) and tonics are the perk system. Jakub refuses tonics (CANON.md:299-358).
9. **"Dog tags", "Service Record", "Range Book", "Tally", "Field Kit", "Head Count", "Roll Call", "Signal Flare", "Chalk Stub", "Margin Note", "Maker's Plate"** are all in use (sections 2.2, 2.5; collision grep run on data/gravelight, docs/gravelight, gravelight/ui).
10. **Humour at the expense of the dead.** LORE.md:12-22 forbids it, and the Returned are victims (LAZARUS.md:18-30). A silly item that makes the dead do something funny must rest on the Nachhall rule (a dead body replays a habit, LORE.md:41) and the joke must be the squad's line, not the corpse.
11. **Jakub.** Never the target or the butt of a silly item or step; never given a tonic-like consumable; the chalk mark "three strokes and a hook" means "weak, ours, don't trust it" (CANON.md:299-358) and must not become a rarity mark or a cosmetic.
12. **The Marke and tags.** A fallen tag must never look like a number stamped on a person. No camp numbers, no tattoos (CANON.md:197-199).
13. **The Cousins.** Any engraving or tag for beating them stays in the doll register (three stitched dolls), never a pin-up.
14. **Engravings must not leak egg answers.** No frequencies (3.120, 5.785, 7.440) and no bell order on a gun friends can see.
15. **The tone of the first map's egg.** Its ending is Fasbender's confession and the Operator's first cut-in (EASTER_EGGS.md:230-238). Silly steps belong in the middle; the three locks and the cut-in stay unjoked. The final reward stays (`grant_all_perks`).
16. **"Gravelight" in fiction.** The squad's call sign is GRAVELIGHT ONE (LORE.md:177) and the current egg has Fasbender say "Glasmacher calling Gravelight" (EASTER_EGGS.md:234-238). UPDATE 36 §1 bans the word in new player-visible strings. New egg lines need a ruling (section 9).
17. **Net and the real profile.** Gun names and fallen-tag names are typed text shown to friends: filter and sanitise before sending; keep probes off the owner's save. The fallen-tag reward must be small and not farmable between two friends.
18. **Performance and the web build.** Per-zombie props (hats) and per-gun engraving meshes add draw calls; `WeaponCosmetics` caches tally meshes per count and ink (weapon_cosmetics.gd:18-21), engravings should cache the same way. Every new VO line adds an audio file and a lip-sync file to the download.
19. **The tin drummer.** Liesl's drummer is "the one true mystery" (CANON.md:207-220). No consumable should explain, summon or mock him.

## 7. "You decide" inputs (each open design call in your area: the options and your recommendation with one reason)

### 7.1 Consumables: five candidate category names (all NEW; plain word first, in-world subtitle, per T-267)

| # | Plain name / subtitle | Fiction | For | Against |
|---|---|---|---|---|
| 1 | **Sundries** / "Ammer's off-ledger issue" (*Sonderzuteilung, nicht gebucht*) | Fw. Gustl Ammer counted everything and hid bread for the labourers as "training loads" (perk_lore.json, packmule_porter). His unlogged shelf is the one thing in the district the Ledger cannot see: small tins and tools with a chalk token, issued for deeds | Fits the Canteen and Coupons; anything can be on a quartermaster's shelf; gives the Operator a running joke (he cannot find it in the account) | Ammer is Packmule Porter's maker; keep the two apart in art |
| 2 | **Pitch Pipes** / "Glasmacher's Stimmpfeifen" | Off-cuts from Fasbender's Abt. II resonance bench: a reed that sounds one note once, then cracks. Nachtglas answers sound (LORE.md:44) | Sound reaches the whole squad: a true in-world reason for squad-wide plays; the squad already knows Glasmacher | Close to the bell egg's sound theme (U39) |
| 3 | **Preserves** / "Käthe's Larder" (*Eingemachtes*) | Jars from the Kreuzweg cellar with the innkeeper's hand-written labels; home-made, warm, nothing corporate | Best home for the silly ones | Map 0 only in fiction; jars can read as drinks |
| 4 | **Parcels** / "Mail Call" | The undelivered mail sack from the C-47 in the east field: parcels from home addressed to the squad | Strong character voice (Dutch's Babcia, Deacon's mama) | Weak reason for tactical tools; "parcel" is used in other map text |
| 5 | **Iron Rations** / "Last Tins" | Sealed tins from the Canteen, opened only on Peg's order: the in-world reason for a limited pack and cooldowns | Explains the limits by itself | Sounds like food only; "Iron" sits near Ironhide |

**Recommendation:** name the category **Sundries**, and use 2 and 3 as families inside it: Ammer's tins for tactical helpers, Glasmacher's pitch pipes for squad-wide plays, Käthe's preserves and parcels for the silly ones. One reason: each family then explains its own kind of effect without a line of help text.

**Rarity (NEW):** plain Common / Scarce / Rare / One of a Kind, with Ammer's ledger marks as subtitles: "Logged" / "Late entry" (*Nachtrag*) / "Under the counter" (*unter der Hand*) / "Never logged". Reason: the T-267 rule, and the marks are a joke the Ledger cannot share.

### 7.2 Thirty candidate items (all NEW; effects are concepts, numbers are placeholders; none checked against code)

**Tactical (Ammer's tins)**

| # | Name | One line |
|---|---|---|
| T1 | Carter's Wedge | Hanne Ebert's wheel chock: jam one boarded window shut for 20 s. |
| T2 | Pit Lamp Wick | A safety-lamp wick whose flame leans violet toward the nearest special enemy for 30 s; direction only. |
| T3 | Sowa's Thread | A white thread on the muzzle: your next magazine has no sway on the first shot after aiming. |
| T4 | Receipt Book | Your next chalk ammo buy is refunded if that gun gets ten kills within 30 s. |
| T5 | Blackout Cloth | Hang it on one window: the dead pick other windows for 25 s. |
| T6 | Fitter's Shim | The next trap you arm resets in half the time. |
| T7 | Spare Valve | The wireless crackles ten seconds before the next special arrives and names the side. |
| T8 | Stretcher Strap | One revive from a step further away with your gun still up. |
| T9 | Fehr's Stone | The parish knife-sharpener's whetstone: your next five knife lunges reach further. |
| T10 | Dry Socks | Peg's order of the day: your next sprint after emptying your stamina refills at once. |

**Squad-wide (Glasmacher's pitch pipes and shared kit)**

| # | Name | One line |
|---|---|---|
| S1 | Sound Off | One note: every squadmate shows through walls for 20 s and bleed-out clocks stop for 5 s. |
| S2 | Kitchen Bell (U39: rename to Dinner Gong) | Every one of the dead chasing a downed squadmate turns to the ringer for 8 s. |
| S3 | Marching Song | For 30 s, two squadmates who reload within a second of each other both reload faster. Jakub: "In the mine we sang to keep time." |
| S4 | Pass the Hat | For 30 s every kill puts 10 Scrip in a hat that is split evenly at the end. |
| S5 | The Third Note | Specials near any squadmate show their weak points for 15 s; bosses do not answer it. |
| S6 | Lantern Line | Five chalk-ringed lanterns: squadmates in their light revive each other faster. |
| S7 | Brück's Timetable | For the rest of the round everyone sees a countdown to the next wave. |
| S8 | The Wake | This round, a squadmate who bleeds out rises after twenty seconds, not four (our fourth-day rule, LAZARUS.md:370-373). |
| S9 | Soup Kettle | Otto Kessler's field soup: three servings; each restores one squadmate to full health once. |
| S10 | Flare Cartridge | For 20 s the dead out of doors are lit for everyone. |

**Silly on purpose (Käthe's preserves and parcels)**

| # | Name | One line |
|---|---|---|
| Y1 | Doormat | Laid at a door: the dead pause half a second to wipe their feet (a body remembers its manners). From Reinholt's "Please. Wipe your feet." |
| Y2 | Heavy Tea | Peg's flask: your next grenade is rolled underarm, stops at the first pair of boots and waits one polite second. |
| Y3 | Sunday Hats | For 60 s every one of the dead wears a hat; a hat shot off pays 5 Scrip; hit boxes do not change. "Aim for the hat." |
| Y4 | Complaint Form | File it at the crate: if the next gun is one you already carry, the Operator apologises and half the price comes back. |
| Y5 | Sharpened Spoon | Your knife is a spoon for five kills; spoon kills pay triple and go *tink*. Wren: "I have." |
| Y6 | Loan Shark's Marker | 500 Scrip now; the Ledger takes 650 from what you earn next. The Operator is delighted. |
| Y7 | Babcia's Pierogi | Thrown: the dead within five metres stop and turn their heads for three seconds. Dutch mourns the pierogi. |
| Y8 | Sugar Lump | The nearest horse trots over and follows you like a dog for a minute. |
| Y9 | Feldwebel Pomp's Whistle | The mascot's whistle: bots salute, and the dead within six metres stand to attention for one second. |
| Y10 | Postcard Home | No effect in the match; the After-Action Report shows a postcard your survivor wrote. |

Each silly item stays weak by design; Y6 is a net loss. None opens a door, skips a step or touches a boss.

### 7.3 Who speaks for the Sundries

Options: (a) the Operator announces them like power-ups; (b) the squad only; (c) the squad, and the Operator only notices. **Recommend (c):** the shelf is off the Ledger, so his line is puzzled politeness ("That item is not in our catalogue. How... resourceful."). Reason: it keeps the writer rule (LORE.md:73) and stops the items sounding like power-ups.

### 7.4 Eight candidate experimental attachments (all NEW)

Proposed label: plain **Experimental**, subtitle "Abt. II bench piece". Each has a source in the story and a cost (UPDATE_40.md:68; LORE.md:54-57).

| # | Name | In-world reason | Effect (not a number) | Trade-off |
|---|---|---|---|---|
| X1 | Tuning-Fork Muzzle (*Stimmgabel*) | Nachtglas answers struck metal (LORE.md:44) | Every fifth shot rings; a rung target staggers veined bodies next to it | The ring draws the nearest stragglers to you |
| X2 | Echo Trigger (*Nachhall-Abzug*) | It remembers impulses (LORE.md:41) | After a kill, the next pull within a second fires a free "remembered" round at the same point in space | The echo cannot be aimed |
| X3 | Glassed Bead (*Verglastes Korn*) | A front sight of veined glass | What you hit glows for you through smoke and dark for three seconds | The bead hums; your aimed view is narrower |
| X4 | Pit-Lamp Shroud | Mine Ops safety lamps turn violet near the ore | The muzzle flash turns violet when a special is close behind a wall | Shorter effective range |
| X5 | Wandering Stock | "It moves things" (LORE.md:45) | Rounds left in a dropped magazine turn up in your reserve | Now and then one round simply goes missing |
| X6 | Infirmary Sling | Brandauer's diluted dose in the leather | A run of kills slowly mends you | Lower health cap while fitted; violet veins on your hands |
| X7 | Nineteen-Cycle Compensator | The 19 cps hum (LORE.md:36-45) | Recoil settles into a fixed rhythm you can learn | Marked dead near you speed up |
| X8 | Bronze Reed Bolt (U39: bell bronze) | A tuned bronze note shatters saturated tissue | A head-shot kill chimes and cracks armour on the next body | Heavy: slower handling. Leave out if U39's bells own this idea |

**Recommendation on the maker:** Abt. II (Fasbender), not Vendelin and not miner-made. Reason: the squad already knows Glasmacher from this very map, and Abt. II owns the Ashlight prototype bench (LORE.md:196-203).

### 7.5 Perk upgrades: the fiction and one line per perk (all NEW)

Options for telling the menu upgrades apart from in-match tiers: (a) **the Maker's Note**: a pencilled paper tag tied to the bottle neck by the human in the bottle; (b) Vendelin's service amendments; (c) your own tankard at the Kreuzweg (*Stammkrug*). **Recommend (a).** Reason: every tonic already has one named human with a story, so fifteen looks and sounds come free. Contrast: in-match tiers are the cabinet's chambers (brass, enamel, the jingle, the Operator's "loyalty measure"); the Maker's Note is paper, pencil and one human sound, and the Operator never mentions it.

| Perk | Maker | Upgrade flavour line |
|---|---|---|
| Ironhide Stout | Otto Kessler | "Kessler's note: brew it like the pioneers' soup, thick enough to stand a spoon in." (sound: a cooper's mallet) |
| Second Wind Schnapps | Sr. Agnieszka Wróbel | "Count the pulse aloud. Let them think it is a prayer." (sound: a whispered count) |
| Trigger Tonic | Dr. Ilse Vogt | "So many seconds lost per hand per hour. Pauli's hare was faster." (sound: a shift whistle) |
| Twin Barrel Bitters | Maj. Anselm Brück | "Moustache first, boots second, tables third. Do not tell the Major the order." (sound: boot heels) |
| Marathon Malt | Verena Gähwiler | "Grossmüeti's hand: gentian from above the treeline, and the taste of running home." (sound: a kitchen door) |
| Hawkeye Brandy | Halina "Sowa" Kurek | "A teacher's note in the margin: wait for the second breath." (sound: an owl, once) |
| Packmule Porter | Fw. Gustl Ammer | "Training load, one loaf. Entered as rounds. Nobody counts bread." (sound: a ledger stamp) |
| Blastproof Bock | the Pionierschule, Res Gähwiler | "Course note: stand where the instructor stands. He has all his fingers." (sound: a far thump) |
| Overclock Cordial | "no human. A friend." | "No handwriting. A row of punched holes that reads: again." (sound: a relay click) |
| Skyhook Sekt | Jette Maurer | "You open Sekt when something lifts off. The point was always the landing." (sound: wind over a wing) |
| Magpie Mead | Sgt. Dee Marchetti | "Bayonne rule: nothing is scrap until I say it is." (sound: a scrapyard magnet) |
| Ledger Lager | Rudi Fenske | "Thirty years of a coal merchant's books. The pennies are where the truth is." (sound: an adding machine) |
| Rocket Man | Ignaz Wolff | "Forty minutes before, keep your hands. After, keep your head down." (sound: a hose coupling) |
| Cutthroat Kirsch | Konrad Fehr | "Kept the parish knives sharp for nothing. Once, and cleanly." (sound: a steel on a stone) |
| Mole Rat Rum | Jost Hollerbach | "The rod dips before the ground does. Listen with your feet." (sound: a pebble down a well) |

Each line is new text in the maker's voice and must be checked against the full `human_story` before use (I had the stories on screen; I did not cross-check every clause). No line names a cabinet position (hazard 3).

### 7.6 Ten silly step ideas for the first map's egg (all NEW; in the middle of the quest, before the three locks)

| # | Kind | Step | Voice |
|---|---|---|---|
| 1 | carry | The radio needs a spare valve from the wireless log's drawer; it is glass, and sprinting breaks it. | Peg: "Walk, Sergeant." Dutch: "I am walking." Peg: "Walk like it's your mother's china." |
| 2 | defend, time | Peg will not solder until the kettle has boiled on the taproom fire; hold the room until it whistles. | Dutch: "Uh-huh. Heavy tea." |
| 3 | solve | The church hymn board's three numbers are the order of the aerial posts; Deacon hums the wrong hymn first. | Wren: "That is a Christmas one." Deacon: "It's December." |
| 4 | ride | Drag the aerial wire from the inn to the church on horseback without stopping. | Dutch: "I'm from Pittsburgh. We have streetcars." |
| 5 | shoot | Shoot the church weathercock until it points east, down the rail line. | Wren: "East. Other east." |
| 6 | solve | A chalk sign in the miners' alphabet must be read aloud; Dutch reads the Polish wrong, Wren reads it right. | Wren: "You have told the wall you are a hungry woman." (the joke is on Dutch; the sign itself is serious) |
| 7 | find | Nobody is served unsigned: every squad member signs the Kreuzweg guest book before the till drawer opens. | Peg signs "Mr and Mrs Smith, and party." Bots sign too. |
| 8 | time | The Operator asks his listeners for applause. Give him a Slow Clap (the gesture) or stand quite still for ten seconds. | Operator: "...I can wait." |
| 9 | carry | Carry Hanne Ebert's hen from the hayloft to Room 3 without firing; a shot and she is back in the loft. | Deacon: "Blessed are the meek." Dutch: "She bit me." |
| 10 | boss item | The church boss has been using the radio's tuning knob as something it is not for; take it back. | Peg: "It was wearing it. As a monocle. I'd rather not discuss it." |

Every step needs a hint in the world, a retry without a restart, a solo path and a `bot_task` (UPDATE_40.md:152-163); steps 4, 8 and 9 are the hardest for bots. Step 6 must not mock Jakub or the labourers (hazard 11).

### 7.7 Fallen tags, gun records and engravings (all NEW)

**Fallen tags.** Options: (a) keep the word "dog tag"; (b) **Fallen Tag** / "Here Before You"; (c) "Wren's Good Page" (a notebook entry, no object). **Recommend (b).** Reason: "dog tags" already means Scrip salvage (hazard 9), and "Here Before You" is already the first chalk mark in `chalk.json`.
Fiction: when the line breaks, the squad that held there hangs one tag on the nearest nail of Ammer's chalk wall and chalks "Here Before You" under it. The tag is what stays human when the fourth day comes. A friend's squad that finds it reads a name and a round, takes the tag home and is paid a little for the courtesy. The tag carries a name and a round only: no number, nothing that reads as a mark on a person. The squad in the story does not die, so the text says "held here" and "fell back", never "died here".

**The gun's record.** Options: (a) "Service Record" (the order's word; taken twice); (b) extend "Range Book"; (c) **Gun History** / "Ammer's Card". **Recommend (c).** Reason: Standing Order 17 says every weapon in the district is logged, and "Range Book" already means the weapon level.
Fiction: each gun has a card in Ammer's hand whose first line always reads "*Beutewaffe, Herkunft ungeklärt*"; everything under it is written by what the player did: where it has been (map names), what it faced (boss names), how long it lasted. Naming the gun follows Deacon, who names every machine.

**Engravings (trench art, each cut by the survivor who carries the gun).** Dutch scratches with a nail; Peg stamps neat inspection marks; Deacon cuts chapter and verse as numbers only; Wren cuts exact notches and keeps the names on "the good page".

| Deed | Mark |
|---|---|
| A horse boss faced (Totenross, Fuhrmann) | a small horse head; a carter's whip |
| The Cousins faced | three stitched dolls in a row |
| Round 30 on a map | the map's emblem shape (tankard, headframe, anchor: emblems of these names exist) |
| The first map's egg finished | a radio dial with no numbers on it |
| An exfil | a chevron pointing off the stock |
| Revives with this gun in hand | crossed stretcher poles (no red cross) |
| Carried through a whole match without a down | a clean band left bare |
| Put through the Crucible | the furnace door mark, small |

Never on a gun: real insignia, a count of people, the answers to an egg, the labourers' "three strokes and a hook".

### 7.8 Smaller calls

| Call | Options | Recommendation and reason |
|---|---|---|
| Jakub and Sundries | all / none / some | Tins and food only, never a pitch pipe or anything with Nachtglas in it: it is his stated distrust (CANON.md:299-358). |
| How the dead react to silly items | freely / by the Nachhall rule | The Nachhall rule only: a habit replayed, and the squad makes the joke (LORE.md:41, 12-22). |
| Where silly steps sit in the egg | anywhere / the middle | The middle; the confession locks stay serious (hazard 15). |
| Classic Rules wording | new words / the tip's words | Reuse "for a straight fight" from tips.json:29 so players meet one phrase. |

## 8. Tests and smokes (what covers this area now; what new ones the order needs here)

**Now:** the five tests in section 2.6. `test_challenge_board` and `test_outfits_data` are named in data `_doc` lines (not read). No test checks new systems' text against the banned list, and no test stops "Gravelight" in new player-visible strings beyond the fixed checks in test_game_mode_name.gd.

**Needed for this area:**

| New test | Checks |
|---|---|
| Text guard over every new data file (Sundries, attachments, perk upgrade lines, engravings, tags, new egg VO) | the `BANNED` list of test_tips.gd:5-6; no "gravelight" in a `name`, `subtitle`, `text` or `desc`; no "subscription" or "darkmatter" in squad-facing text; plain name and subtitle both present |
| Name uniqueness | no new `name` equals an existing perk, tier, power-up, cosmetic, challenge or medal name (section 6, hazard 9) |
| Gun and tag names | a typed gun name passes `name_filter.json`; a filtered name never enters the identity payload |
| Jakub | he is never handed a Nachtglas Sundry and never the target of a silly effect |
| Silly Sundries | each leaves hit boxes, boss health and quest state untouched (data assertion per row) |
| Egg guard | fixture changed only under `map00_radio.json`; quest file count still equal; `bell_ritual.json` hash as U39 leaves it |
| Egg VO | every new `M0_EGG_*` line has a lines.json row, a lip-sync file and a manifest row |
| Tips | if tips are added, the count assertion `30` at test_tips.gd:11 must change with them |

No smoke is needed for canon text itself.

## 9. Open questions for the lead

1. **Which boss is "a boss in the church"?** Map 0 data has the horse bosses, the Cousins and the Koloss; U39 adds three bell guardians (The Cantor, The Rail Warden, The Last Toll). Is the church boss one of U39's guardians (then Part B depends on U39's file), or a new boss this update must write?
2. **May new egg lines say "Gravelight"** as the squad's call sign, as the existing lines do, or does UPDATE 36 §1 require a new call sign in new lines?
3. **Is Ammer alive or dead in canon** by December 1944? The off-ledger shelf works either way, but the Sundries' voice depends on it (not found in what I read; docs/JINGLES.md not read).
4. **Do bell-themed candidates (S2, X8) go or stay** given U39 owns the bells?
5. **Rarity:** four tiers as proposed, or three?
6. **The fallen tag's reward:** Coupons, XP or a cosmetic? Canon has no view; the name and fiction fit any of them.
7. **Should the Maker's Note be findable in the world** (an Archive entry per note) or menu-only? Archive entries would touch `machine_lore.json` generation.
8. **Who bakes the new VO and when?** Silly steps need about four squad voices each plus the Operator; the bake needs the network and the owner's key.
