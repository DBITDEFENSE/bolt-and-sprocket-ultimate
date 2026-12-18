# Regression ledger

First run pinned to 79828d553. 209 of 209 reported. Subsequent checks are separate launches on changed files. Original results are preserved. See the [repair notes](../ETHAN_PLAYTEST.md) for scope. This is not a fresh all-green run on a single build.
The first run has 180 passes, 28 failures, 1 unparsed result and 0 timeouts. 29 focused follow-ups returned a passing result.

| Scene | First result | Seconds | Follow-up log | Follow-up result |
| --- | --- | ---: | --- | --- |
| smoke_act_bosses | PASS | 105.67 |  |  |
| smoke_after_launch | FAIL | 152.12 | afterStage | PASS |
| smoke_air_raid | PASS | 88.36 |  |  |
| smoke_airfield | PASS | 119.07 |  |  |
| smoke_ammo_box | FAIL | 89.55 | ammoGateB | PASS |
| smoke_army_exfil | PASS | 123.47 |  |  |
| smoke_army_online | PASS | 123.4 |  |  |
| smoke_arrival | FAIL | 41.94 | verify_arrival | PASS (Vulkan) |
| smoke_autoland | PASS | 159.11 |  |  |
| smoke_bailout | PASS | 103.4 |  |  |
| smoke_bailout_online | PASS | 110.59 |  |  |
| smoke_ballast2 | PASS | 71.83 |  |  |
| smoke_bank | PASS | 92.37 |  |  |
| smoke_body_shield | PASS | 43.16 |  |  |
| smoke_body_view | FAIL | 49.99 | verify_body_view | PASS (Vulkan) |
| smoke_bot_ai | PASS | 140.74 |  |  |
| smoke_bot_crossroads | PASS | 292.81 |  |  |
| smoke_bot_loco | FAIL | 218.13 | locoSmoke3 | PASS |
| smoke_botmode | PASS | 99.66 |  |  |
| smoke_botmode_jet | PASS | 69.86 |  |  |
| smoke_botmode_rocket | PASS | 78.93 |  |  |
| smoke_botmode_tank | PASS | 109.26 |  |  |
| smoke_bots | FAIL | 768.1 | botsDais | PASS |
| smoke_bots_shop | PASS | 411.59 |  |  |
| smoke_bots_shop_m0 | FAIL | 421.94 | shopDais | PASS |
| smoke_bots_u10 | FAIL | 209.42 | asset_u10A | PASS |
| smoke_bounds | PASS | 342.37 |  |  |
| smoke_brass | PASS | 69.78 |  |  |
| smoke_brute_boss | FAIL | 102.04 | kolossLaneA | PASS |
| smoke_campaign | PASS | 74.62 |  |  |
| smoke_card | PASS | 31.49 |  |  |
| smoke_choir | PASS | 60.47 |  |  |
| smoke_cinema_lazarus | PASS | 198.41 |  |  |
| smoke_cinema_online | PASS | 113.78 |  |  |
| smoke_cinema_reels | PASS | 372.82 |  |  |
| smoke_cinema_reels_online | PASS | 113.32 |  |  |
| smoke_claim_online | PASS | 98.78 |  |  |
| smoke_companion_perks | PASS | 93.97 |  |  |
| smoke_coop | PASS | 151.67 |  |  |
| smoke_coop_perks | PASS | 110.96 |  |  |
| smoke_coop_shield | PASS | 113.34 |  |  |
| smoke_coop_takedown | PASS | 125.44 |  |  |
| smoke_cousins | PASS | 209.38 |  |  |
| smoke_crossroads_evac | PASS | 96.45 |  |  |
| smoke_crucible_online | PASS | 115.41 |  |  |
| smoke_crucible_rounds | PASS | 53.66 |  |  |
| smoke_customize | PASS | 46.39 |  |  |
| smoke_decompression | PASS | 66.14 |  |  |
| smoke_depths_polish | PASS | 69.75 |  |  |
| smoke_dive | PASS | 50.8 |  |  |
| smoke_dust_storm | PASS | 66.54 |  |  |
| smoke_dynamo | PASS | 87.98 |  |  |
| smoke_earthrise | PASS | 63.32 |  |  |
| smoke_ee_bots | PASS | 126.26 |  |  |
| smoke_egg_mode | PASS | 701.19 |  |  |
| smoke_evac_online | PASS | 131.01 |  |  |
| smoke_feel | PASS | 75.52 |  |  |
| smoke_field_art | PASS | 63.83 |  |  |
| smoke_field_paths | PASS | 89.63 |  |  |
| smoke_field_rounds | PASS | 78.23 |  |  |
| smoke_flak_line | FAIL | 286.8 | fixPhaseFlak | PASS |
| smoke_flak_line_bots | PASS | 93.93 |  |  |
| smoke_flak_line_bots_agent | FAIL | 302.77 | agentDue | PASS |
| smoke_flak_line_bots_sky | PASS | 214.43 |  |  |
| smoke_flight_census | PASS | 95.21 |  |  |
| smoke_friends | PASS | 56.53 |  |  |
| smoke_gym | PASS | 71.83 |  |  |
| smoke_hangar_doors | PASS | 83.23 |  |  |
| smoke_hard_truth | PASS | 114.63 |  |  |
| smoke_haul_lift | PASS | 73.79 |  |  |
| smoke_hidden_spawns | PASS | 64.09 |  |  |
| smoke_ho229_canopy | PASS | 35.89 |  |  |
| smoke_horde_paths | PASS | 56.45 |  |  |
| smoke_horse | PASS | 133.62 |  |  |
| smoke_horse_boss | PASS | 239.11 |  |  |
| smoke_horse_tack | PASS | 73.14 |  |  |
| smoke_hud_playtest | PASS | 71.81 |  |  |
| smoke_impact_cycle | PASS | 68.65 |  |  |
| smoke_inn_opening_paths | PASS | 366.49 |  |  |
| smoke_inn_ruins | PASS | 75.65 |  |  |
| smoke_inn_survivors | PASS | 106.84 |  |  |
| smoke_interact | PASS | 103.2 |  |  |
| smoke_is2 | PASS | 87.01 |  |  |
| smoke_jakub | FAIL | 783.52 | releaseJakub | PASS (GIVE, NOT YET, CARRY) |
| smoke_jet_demons_online | PASS | 125.65 |  |  |
| smoke_jet_flak | PASS | 106.82 |  |  |
| smoke_jet_flight | PASS | 377.17 |  |  |
| smoke_jet_weapons | PASS | 112.08 |  |  |
| smoke_jet_weapons_online | PASS | 118.14 |  |  |
| smoke_jetpack_zombie | PASS | 92.26 |  |  |
| smoke_kielholer | PASS | 85.01 |  |  |
| smoke_krad_garage | PASS | 74.54 |  |  |
| smoke_ladder_safety | PASS | 82.58 |  |  |
| smoke_ladders | PASS | 313.81 |  |  |
| smoke_landscape | PASS | 102.07 |  |  |
| smoke_late_kit | PASS | 71.25 |  |  |
| smoke_launcher | PASS | 56.26 |  |  |
| smoke_letzte_fahrt | FAIL | 3375.21 | curtainFullReviveE | PASS |
| smoke_lf_start | PASS | 61.89 |  |  |
| smoke_lobby | PASS | 116.33 |  |  |
| smoke_low_g | PASS | 72.36 |  |  |
| smoke_m2 | FAIL | 119.31 | m2Slot | PASS |
| smoke_map00 | PASS | 169.11 |  |  |
| smoke_map00_alive | PASS | 114.93 |  |  |
| smoke_map00_cellar_bay | PASS | 94.55 |  |  |
| smoke_map00_loop | PASS | 111.89 |  |  |
| smoke_map01 | PASS | 136.8 |  |  |
| smoke_map01_opening | PASS | 92.68 |  |  |
| smoke_map01_perks | PASS | 73.26 |  |  |
| smoke_map01_reactive | PASS | 62.33 |  |  |
| smoke_map01_sherman | FAIL | 147.73 | kSherman | PASS (new round 25) |
| smoke_map01_survivors | PASS | 82.19 |  |  |
| smoke_map01_systems | PASS | 150.55 |  |  |
| smoke_map01_tower | PASS | 182.87 |  |  |
| smoke_map01_world | PASS | 112.49 |  |  |
| smoke_map02 | FAIL | 268.26 | tideDeck | PASS |
| smoke_map02_art | PASS | 76.09 |  |  |
| smoke_map02_opening | PASS | 87.86 |  |  |
| smoke_map02_survivors | PASS | 82.14 |  |  |
| smoke_map02_world | PASS | 108.04 |  |  |
| smoke_map04_egg | PASS | 212.0 |  |  |
| smoke_map04_flow | PASS | 64.35 |  |  |
| smoke_map04_full | PASS | 100.76 |  |  |
| smoke_map04a | PASS | 244.07 |  |  |
| smoke_map04a_world | FAIL | 127.86 | stageBLoad | PASS |
| smoke_map04b | PASS | 242.91 |  |  |
| smoke_map04b_world | PASS | 111.69 |  |  |
| smoke_map04c | FAIL | 108.14 | burrowTune | PASS |
| smoke_map04c_world | PASS | 83.02 |  |  |
| smoke_map04d | PASS | 99.97 |  |  |
| smoke_map04d_world | PASS | 66.82 |  |  |
| smoke_map_companions | FAIL | 1008.02 | compRoundD | PASS |
| smoke_map_detail | FAIL | 269.56 | releaseDetail | PASS (all 125 checks) |
| smoke_marks | PASS | 138.87 |  |  |
| smoke_match_start | PASS | 155.45 |  |  |
| smoke_menus | PASS | 67.57 |  |  |
| smoke_menus_pad | PASS | 73.26 |  |  |
| smoke_meteors | PASS | 131.63 |  |  |
| smoke_milestone_r5 | PASS | 117.44 |  |  |
| smoke_mine_solids | PASS | 75.38 |  |  |
| smoke_motorcycle | PASS | 107.66 |  |  |
| smoke_move_feel | PASS | 136.78 |  |  |
| smoke_muster | PASS | 78.51 |  |  |
| smoke_near_boss | PASS | 78.57 |  |  |
| smoke_npc_walls | PASS | 563.77 |  |  |
| smoke_objective_parts | PASS | 76.95 |  |  |
| smoke_offhand | PASS | 66.28 |  |  |
| smoke_paul | PASS | 157.85 |  |  |
| smoke_people_extra | PASS | 75.92 |  |  |
| smoke_playtime | PASS | 60.5 |  |  |
| smoke_polish | FAIL | 78.66 | engine | PASS |
| smoke_radar_ping | PASS | 61.74 |  |  |
| smoke_rail_cart | PASS | 90.38 |  |  |
| smoke_rail_exits | PASS | 106.9 |  |  |
| smoke_rail_line | PASS | 70.24 |  |  |
| smoke_range_sandbox | PASS | 48.03 |  |  |
| smoke_requiem | PASS | 293.66 |  |  |
| smoke_ride_routes | FAIL | 245.66 | engine | PASS |
| smoke_rivet_line | PASS | 70.59 |  |  |
| smoke_rocket_launch | PASS | 119.52 |  |  |
| smoke_rocket_man | PASS | 65.83 |  |  |
| smoke_rocket_site | PASS | 115.01 |  |  |
| smoke_round_recovery | PASS | 61.72 |  |  |
| smoke_runway_end | PASS | 69.39 |  |  |
| smoke_sail | PASS | 123.41 |  |  |
| smoke_score_pressure | FAIL | 51.23 | scoreVariable | PASS |
| smoke_sherman | FAIL | 205.65 | shermanB | PASS (new round 25) |
| smoke_shop_floors | FAIL | 477.82 | engine | PASS |
| smoke_shove | PASS | 73.81 |  |  |
| smoke_signal_door | PASS | 86.3 |  |  |
| smoke_slender | PASS | 116.16 |  |  |
| smoke_squads | PASS | 174.19 |  |  |
| smoke_store | PASS | 39.54 |  |  |
| smoke_story_props | FAIL | 61.71 | story11Report | PASS |
| smoke_strike_routes | INCOMPLETE | 83.07 | strikeFinal | PASS |
| smoke_subtitle_queue | PASS | 35.1 |  |  |
| smoke_t294_climb | PASS | 72.62 |  |  |
| smoke_takedown | PASS | 56.89 |  |  |
| smoke_terminator | PASS | 71.42 |  |  |
| smoke_tide2 | PASS | 148.9 |  |  |
| smoke_totenvogel | PASS | 262.52 |  |  |
| smoke_totenvogel_online | PASS | 151.25 |  |  |
| smoke_tour | PASS | 72.99 |  |  |
| smoke_tower_zip | PASS | 181.53 |  |  |
| smoke_transitions | PASS | 97.69 |  |  |
| smoke_tuning_panel | PASS | 60.17 |  |  |
| smoke_turbulence | PASS | 58.52 |  |  |
| smoke_tv_landing | PASS | 64.14 |  |  |
| smoke_tv_station | PASS | 64.62 |  |  |
| smoke_u19_box | PASS | 79.51 |  |  |
| smoke_u28_jakub_breakouts | PASS | 230.31 |  |  |
| smoke_u28_power_carry | PASS | 150.44 |  |  |
| smoke_u28_tonic_places | FAIL | 81.46 | tonicFixB | PASS |
| smoke_u36_deep | PASS | 171.76 |  |  |
| smoke_undertow | PASS | 59.69 |  |  |
| smoke_v2_intercept | FAIL | 253.7 | interceptLatest | PASS |
| smoke_v2_online | PASS | 163.48 |  |  |
| smoke_v2_pressure | PASS | 58.48 |  |  |
| smoke_vo | PASS | 257.81 |  |  |
| smoke_weapon_bar | PASS | 66.16 |  |  |
| smoke_weapon_grips | PASS | 44.4 |  |  |
| smoke_weapon_locker | PASS | 112.94 |  |  |
| smoke_webrtc | PASS | 316.43 |  |  |
| smoke_wind_tunnel | PASS | 55.72 |  |  |
| smoke_wing_walk | PASS | 68.98 |  |  |
| smoke_world_routes | PASS | 65.37 |  |  |
| smoke_wreck_collapse | PASS | 60.53 |  |  |
| smoke_wreck_pilot | PASS | 67.36 |  |  |
| smoke_zombie_anim | PASS | 79.85 |  |  |
