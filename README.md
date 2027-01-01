# Xbox Snake

A first playable Snake for Andrew's Xbox Series X in Developer Mode. The game is Godot 4.7.1 and GDScript only. The console build uses the community UWP port, because official Godot 4 has no UWP export.

## How to play

The board is 32×18. The snake moves on a timer. Eat the red food to grow and score. Hitting a wall or a body ends that snake. Speed starts at 7 ticks per second, rises by 0.35 for each food, and caps at 14.

You cannot reverse 180 degrees. One turn is buffered per tick; a later press replaces the buffered turn.

### Modes

- **1 Player** — classic Snake. The game-over screen shows the score and the local high score, saved under `user://`.
- **2 Player Versus** — two controllers, two snakes, last one alive wins.

Versus collision rules:

- Hitting a wall, your own body, or the other snake's body kills that snake.
- **Head-on:** if both heads enter the same cell on the same tick, both snakes die.
- **Cross:** if the snakes swap head cells on the same tick (each steps into the cell the other is leaving as its head), both snakes die.
- If both snakes die on the same tick, the round is a draw.
- A dead snake stays on the board as an obstacle.

### Controls

Godot's standard Xbox mapping is used. Each controller drives its own player.

| Action | Controller | Keyboard (testing) |
| --- | --- | --- |
| Steer | D-pad or left stick (deadzone 0.45) | Player 1: arrows. Player 2: WASD. In 1-player, both steer the only snake. |
| Confirm | A | Enter or Space |
| Back | B | Backspace, or Esc |
| Pause | Menu / Start | Esc or P |

Menus: Up/Down to move, A to confirm, B to go back.

## Play on a PC

1. Install [Godot 4.7.1](https://github.com/godotengine/godot/releases/tag/4.7.1-stable).
2. Open this folder as a project, or run:

```bash
godot --path . 
```

Headless logic tests:

```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/test_snake_logic.gd
```

Pack export sanity check:

```bash
godot --headless --path . --export-pack "Linux" /tmp/game.pck
```

On Windows, use the `Desktop` preset instead of `Linux`.

## Build the Xbox package

The GitHub Actions workflow `.github/workflows/xbox.yml` does this on `windows-2022`:

1. Builds the UWP engine from [sjb9999/xbox-engine-test](https://github.com/sjb9999/xbox-engine-test) at commit `080f376e99000c0a7081c50be4c358f329a56a83` (Godot 4.7.1, based on a-zhirnov/godot-xbox). That commit is the tip of the `engine-8` branch, which has successful Windows CI builds of the engine.
2. Exports `game.pck` with the official Godot 4.7.1 editor.
3. Creates a self-signed test certificate in the job, packages with `makeappx`, and signs with `signtool`. The manifest `Publisher` is `CN=XboxSnakeTest`, matching the certificate subject. The package version is `1.0.<run_number>.0`.
4. Collects `Microsoft.VCLibs.140.00` x64. The workflow first tries `https://aka.ms/Microsoft.VCLibs.x64.14.00.appx`. If that Microsoft shortcut no longer returns the package, it copies the same framework package from the Windows SDK on the runner.
5. Uploads the `.msix`, the VCLibs `.appx`, and the public `.cer`.

No Store, Partner Center, or ID@Xbox account is used. Private keys and `.pfx` files are never committed.

`jajdp/smw-remastered-xbox` was also reviewed. It is a Series X-tested recipe for one game on Godot 4.7.2, not a standalone engine tree with a public Windows CI build, so this repo pins the sjb9999 engine commit above.

### Local Windows build notes

You need Windows, Visual Studio 2022 with the UWP C++ tools, Python 3, SCons, and Godot 4.7.1.

```powershell
git clone https://github.com/sjb9999/xbox-engine-test
cd xbox-engine-test
git checkout 080f376e99000c0a7081c50be4c358f329a56a83
python -m pip install scons
python misc/scripts/install_d3d12_sdk_windows.py
# then patch libNIR with xbox/patch_static_crt_lib.py and xbox/patch_dxil_atomics.py
# build from a VS x64 prompt:
./xbox/engine.ps1
```

Export the pack with Godot 4.7.1:

```powershell
Godot_v4.7.1-stable_win64_console.exe --headless --path C:\path\to\xbox-snake --import
Godot_v4.7.1-stable_win64_console.exe --headless --path C:\path\to\xbox-snake --export-pack Desktop game.pck
```

Then run `xbox/package.ps1` from this repo, pointing at the built engine exe and `game.pck`.

## Install on the Xbox with Device Portal

1. Put the console in Developer Mode and open Dev Home.
2. Enable Xbox Device Portal and note the address, user name, and password.
3. Download the workflow artifacts: the `.msix`, `Microsoft.VCLibs.x64.14.00.appx`, and `XboxSnake.cer`.

Install with the Device Portal package API. Use placeholders for the host and credentials:

```bash
curl -k -u "<PORTAL_USER>:<PORTAL_PASSWORD>" \
  -F "file=@XboxSnake_1.0.<RUN>_x64.msix" \
  -F "file=@Microsoft.VCLibs.x64.14.00.appx" \
  -F "file=@XboxSnake.cer" \
  "https://<XBOX_IP>:11443/api/app/packagemanager/package"
```

The request is `POST /api/app/packagemanager/package` with a multipart body. Include the VCLibs dependency. Include the `.cer` if the console does not already trust the test certificate.

After it installs, open Dev Home, find **Xbox Snake**, and set **App type** to **Game**.

A profile must be signed in on the console before the game will launch.

## License

MIT. See [LICENSE](LICENSE).
