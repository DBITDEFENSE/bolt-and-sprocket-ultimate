# UPDATE 25 T-353: recoil profiles (the eight feel.vm_* keys per weapon)

Classic = the row's values after Step A (today's resolved values). Heavy = Classic x the pattern gun's
Heavy / Classic per key (rounded to 4 decimals, capped at 2 x the pattern gun's Heavy). vm_spring has no
Heavy preset on the pattern guns, so its Heavy value is the Classic one. vm_recover is 0 in Classic
(the stiffness is vm_spring), so the pattern gun's Heavy recovery time is used as it is. Launcher and
special weapons and the wonder weapons keep their Classic values (no Heavy entries).

| weapon | class | pattern | Classic: back, lift, climb, side, roll, spring, damp, recover | Heavy: back, lift, climb, side, roll, spring, damp, recover | clamped |
|---|---|---|---|---|---|---|
| walther_p38 | pistol | m1911 | 0.03, 0.3, 9, 0.15, 2.5, 24, 0.5, 0 | 0.06, 0.35, 15, 0.2, 3.5, 24, 0.5, 0.24 | - |
| webley | pistol | m1911 | 0.03, 0.3, 9, 0.15, 2.5, 24, 0.5, 0 | 0.06, 0.35, 15, 0.2, 3.5, 24, 0.5, 0.24 | - |
| luger_p08 | pistol | m1911 | 0.03, 0.3, 9, 0.15, 2.5, 24, 0.5, 0 | 0.06, 0.35, 15, 0.2, 3.5, 24, 0.5, 0.24 | - |
| gewehr43 | rifle | m1_garand | 0.05, 0.12, 7, 0.15, 3, 18, 0.55, 0 | 0.075, 0.2, 8.5, 0.15, 3.5, 18, 0.5, 0.32 | - |
| m1_carbine | rifle | m1_garand | 0.035, 0.12, 5, 0.15, 3, 18, 0.55, 0 | 0.0525, 0.2, 6.0714, 0.15, 3.5, 18, 0.5, 0.32 | - |
| mp40 | smg | thompson | 0.016, 0.12, 2, 0.15, 1.6, 30, 0.62, 0 | 0.0277, 0.15, 2.2857, 0.25, 2.6667, 30, 0.55, 0.15 | - |
| stg44 | assault | m1_garand | 0.02, 0.12, 2.6, 0.15, 1.8, 26, 0.6, 0 | 0.03, 0.2, 3.1571, 0.15, 2.1, 26, 0.5455, 0.17 | - |
| bar | lmg | mg42 | 0.03, 0.25, 3, 0.15, 3, 22, 0.42, 0 | 0.0409, 0.25, 3.25, 0.35, 3, 22, 0.45, 0.2 | - |
| ppsh41 | smg | thompson | 0.014, 0.12, 2, 0.15, 1.6, 32, 0.62, 0 | 0.0242, 0.15, 2.2857, 0.25, 2.6667, 32, 0.55, 0.15 | - |
| m1919 | lmg | mg42 | 0.024, 0.25, 2.4, 0.15, 3, 22, 0.42, 0 | 0.0327, 0.25, 2.6, 0.35, 3, 22, 0.45, 0.2 | - |
| sawed_off | shotgun | trench_gun | 0.075, 0.2, 16, 0.15, 5, 12, 0.5, 0 | 0.1154, 0.25, 18.4615, 0.15, 6, 12, 0.5, 0.4 | - |
| type100 | smg | thompson | 0.016, 0.12, 2, 0.15, 1.6, 30, 0.62, 0 | 0.0277, 0.15, 2.2857, 0.25, 2.6667, 30, 0.55, 0.15 | - |
| fg42 | assault | m1_garand | 0.026, 0.12, 2.8, 0.15, 1.8, 26, 0.6, 0 | 0.039, 0.2, 3.4, 0.15, 2.1, 26, 0.5455, 0.17 | - |
| mosin_nagant | bolt | kar98k | 0.055, 0.15, 11, 0.15, 4, 15, 0.5, 0 | 0.09, 0.2, 12, 0.12, 4.5, 15, 0.48, 0.42 | - |
| bren | lmg | mg42 | 0.026, 0.25, 2.6, 0.15, 3, 22, 0.42, 0 | 0.0355, 0.25, 2.8167, 0.35, 3, 22, 0.45, 0.2 | - |
| sten | smg | thompson | 0.016, 0.12, 2, 0.15, 1.6, 30, 0.62, 0 | 0.0277, 0.15, 2.2857, 0.25, 2.6667, 30, 0.55, 0.15 | - |
| ptrs41 | sniper | kar98k | 0.075, 0.12, 9, 0.15, 4, 10, 0.5, 0 | 0.1227, 0.16, 9.8182, 0.12, 4.5, 10, 0.48, 0.42 | - |
| springfield | sniper | kar98k | 0.06, 0.12, 12, 0.15, 4, 12, 0.5, 0 | 0.0982, 0.16, 13.0909, 0.12, 4.5, 12, 0.48, 0.42 | - |

Hand adjustments (the test's settle check failed for these two; vm_recover was LOWERED from the rule value 0.32 to 0.17, the opposite direction to the pattern value, because a slower settle than Classic cannot be fixed by moving toward the pattern gun's 0.32): stg44 and fg42, vm_recover 0.32 -> 0.17 (feel/weapons.json presets.heavy). No other weapon needed a change.
