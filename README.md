# Weasel Out! 3D

A weasel who gets longer and fatter as he eats, until he is hilariously enormous. Godot 4.7 (Mobile renderer), Android first.

**Install the latest test build:** open the [test build release](../../releases/tag/test-build) on your phone and download the APK.

## Controls
| | Touch | Controller | Keyboard |
|---|---|---|---|
| Steer | drag on the left | left stick / d-pad | WASD |
| Sprint | SPRINT button | A, R1 or R2 | Shift |
| Camera | drag on the right | right stick | |

## Layout
- `game/` the Godot project. `scripts/weasel.gd` is the body simulation, `shaders/weasel_deform.gdshaderinc` turns it into flesh, `shaders/weasel_fur.gdshader` puts the coat on.
- `tools/` everything is sculpted, painted and synthesised by these Python scripts. `tools/bake.sh <scratch dir>` rebuilds the models (needs numpy, scipy, scikit-image, pyacvd and Godot on the path).
- `tools/test_input.gd` plays the game with pretend fingers and a pretend controller in both orientations, and checks he can always turn onto food. CI runs it before every build.
- `signing/` a throwaway key for test builds only, so updates install over each other. A store release needs its own private key.

To replace a sound, drop a WAV, OGG or MP3 with the same name into `game/assets/voice/` (for example `burp3.ogg` or `dook1.wav`).

Fonts: Lilita One and Fredoka, both under the SIL Open Font License (see `game/assets/fonts`).
