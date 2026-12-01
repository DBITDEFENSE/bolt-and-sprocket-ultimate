# T-350 review fixes (branch u25-0-review-fixes, cut from u25-lead c1896e42)

## DECISIONS paragraph
T-350 review (code review of UPDATE 22's T-304 squad work): the solo CoopHud made its bleed-out ProgressBar visible (only `_update_center` hid it, which `_solo_process` never calls): it is now hidden when built. SquadWheel and BotCommandWheel stay open with mouse look dead when the wheel key is released while paused (the release never reaches `_input`): `_process` now closes a wheel whose key is no longer held (`key_up()`). A rejoining client lost the Scoreboard numbers and the chalk marks (both are counted from live events): the host's state broadcast carries `ss` = {stats, live chalk marks (pid, id, spot, facing, rounds_seen)}; `SquadSocial.apply_net` takes the host's stats as the truth and makes only the marks the client lacks (`ChalkMark.age_to` dims them like the others see them); nothing is re-announced (no feed row, no event). Bot mode (`PlayerBot`) ignored its takeover check only for BotCommandWheel; `PlayerBot.input_is_not_play()` adds SquadWheel. `net_by_chalk` checks the cooldown (read-only) before the view ray and `ChalkRules.verdict`; the stamp stays in `_cooled` so a refused ask does not use the cooldown up. rules.json `player_nonsticky: ["QC"]`: a quick-chat line stays tier 2 (cuts a quip, bypasses the chatter gap) but is no longer sticky, so a stale call is dropped after queue_expiry (4 s) instead of waiting forever behind a down / revive. Scoreboard TONICS area widens by 35 px per cap beyond six. input_defaults `_doc`: duplicate T-332 sentence deleted. squad_social.json: `card_gap_px` is now read (SquadFeed canvas); `pose_blend_s` and `min_floor_ny` were never read and are removed.

## Per finding
1. coop_hud solo bar: real; fixed (`_bar.visible = false` in `_ready`). Test: `test_solo_hud_hides_the_bleed_out_bar`.
2. wheels stuck open after pause: real; fixed in SquadWheel and BotCommandWheel (same pattern). Tests on `key_up()`.
3. rejoin loses stats and chalks: real; fixed as above. Tests: `test_state_broadcast_carries_the_numbers_and_the_chalk_marks` (round trip through var_to_bytes).
4. player_bot: real; fixed. Test: `test_bot_mode_ignores_input_while_a_squad_wheel_is_open`.
5. net_by_chalk order: real; fixed (see decision).
6. QC sticky: real (every tier-2 squad line was sticky, `_submit`); fixed with a data key instead of changing the tier, so quick chat still cuts chatter. Tests: rules key and the queued item's `sticky`/`expires`.
7. tonics width: real; fixed.
8. duplicate doc sentence: fixed, nothing else touched in input_defaults.json.
9. data keys: `card_gap_px` read; the other two removed. The pose blend in remote_body.gd is `move_toward(blend, target, delta * 5.0)`, a linear ramp, which is already frame-rate independent (not a `lerp(a, b, k * delta)`); reading `pose_blend_s` would change the blend of every pose (and add a table lookup per body per frame), so I left the 5.0 alone and removed the key. `min_floor_ny` has no behaviour behind it (chalk on floors is allowed), removed.

## Tests and smokes
check_scripts 1151 scripts, 0 failed. GUT (headless): test_t350_review_fixes 9/9 (39 asserts), test_squad_social 34/34, test_squad_panel 11/11, test_player_bot 21/21, test_vo 52/52, test_vo_human 6/6, test_u11_egg_guard 1/1. Smokes: coop PASS, coop_perks PASS, customize PASS.

## Not done / owner
Nothing. Worktree note: a reused worktree holds Git LFS pointers; run `git lfs pull` there before the first import (the first editor pass ran on pointers, turned 570 tracked .import files into `valid=false`, and was undone with `git checkout` on them; the tests and smokes above ran after the pull and a second `tools/wt_import_copy.sh`). The tracked .import files are not in this diff.
