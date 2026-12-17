# Crossroads Inn | Ethan's 24-round playtest

See each phase commit for the complete file list. Tests use silent audio.

## 1 - Limit Windows shader workers before renderer startup

The normal Godot 4.7.2 Vulkan launch on this RTX 5090 stopped on a CanvasShaderRD cache miss with 16 workers. Four workers stopped on SceneForwardClusteredShaderRD. Both stopped before autoloads, settings or saves. Windows logged native access violations in Godot on earlier boots. The launcher also has older heap-corruption exits including mid-match, which this test does not explain. An unrelated missing overlay manifest warning occurs on successful starts too. The evidence isolates concurrent cold shader compilation. It does not identify the faulty native instruction or establish the cause of every exit on Ethan's PC.

Changed project.godot, the launcher retry copy and README. Use two workers on Windows, including direct launches. Keep Forward+ and the player's selected driver. The pool is shared so this can cost load time or gameplay throughput. Safe mode still drops experimental render-thread options. No profile or cache repair is performed.

Two separate empty profiles ran through the animated menu and normal teardown, including a normal start with the Windows setting and exit 0. Launcher checks passed. Repeat with tools_src/verify_cold_menu.ps1 from an imported checkout. Ethan should try a fresh launch and enter a match without Safe Mode, then try a warm restart.
