# gyro4all-sc-linux

Make [Gyro4All](https://github.com/gfgerard/Gyro4All) get gyro from the **Steam Controller (2026)** (wired or through its wireless puck) in games running under **Proton on Linux**.

> [!WARNING]
> **Made for my own system. Use at your own risk.**
> I made this to get Gyro4All working on my machine. It is not a maintained product, there is no support, and it comes with no warranty (see [LICENSE](LICENSE)). It changes how Proton and the game see your controller; if something breaks, remove the launch option.

> [!IMPORTANT]
> **AI usage.** Everything in this repo — the SDL patch, `build.sh`, `gyro4all-sc` and this README — was written by an AI agent (Claude, in OpenCode), including the debugging that found the problem.
> I don't know SDL. I did not review the patch; I only read `build.sh` to check it for malicious code. No SDL developer has reviewed the patch either.

## Tested

Only on my setup:

- Proton-GE 11-12 (`GE-Proton11-12`), Steam with Steam Input on
- Shadow of the Tomb Raider (64-bit, Gyro4All 1.13.1, SDL 3.4.16 inside `gyrolib.dll`)
- Steam Controller (2026) through the puck (`28DE:1304`)

**Not tested:** other games, 32-bit games (the 32-bit DLL was only checked to load and find the controller in a 32-bit test program under Wine), the wired controller (`1302`), Bluetooth (`1303`), the other dongle (`1305`), Valve's Proton builds, Flatpak Steam, Steam Deck.

## The problem

With Gyro4All under Proton the mod loads and its menu opens (F10), but the gyro does nothing and `Gyro4All/Gyro4All.log` says `motion data lost (no controller with a gyro)`. Three things are in the way:

1. **Steam hides the real controller.** Steam Input gives the game a virtual Xbox pad (no gyro) and puts the real controller in `SDL_GAMECONTROLLER_IGNORE_DEVICES`. Proton's HID layer (winebus) drops every device on that list.
2. **Proton doesn't pass the controller's raw HID interfaces** to Windows programs unless asked with `PROTON_ENABLE_HIDRAW`.
3. **SDL (which GyroLib, Gyro4All's gyro library, uses) skips the controller under Wine.** SDL's Steam Controller driver only accepts the puck's interfaces 2–5. SDL's Windows HID code reads the interface number (`MI_02` …) only for devices it recognises as USB, by looking for "USB" in the parent device's compatible IDs. Under Wine the parent is `WINEBUS\…`, so every interface number stays `-1` and the controller is ignored. On real Windows this works, which is why the problem is Linux-only.

Gyro4All's own Steam Input fallback doesn't help in games whose `steam_api64.dll` is too old (`The game's Steam DLL has no compatible public Input exports`).

## The fix

- [`sdl-wine-mi.patch`](sdl-wine-mi.patch): about 10 lines in SDL's `src/hidapi/windows/hid.c`. When the bus type is unknown (Wine), read `&MI_xx` from the device path.
- [`build.sh`](build.sh): downloads SDL and the [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) cross-compiler, applies the patch, builds a 64-bit and a 32-bit SDL3 DLL and installs them to `~/.local/share/gyro4all-sdl/`.
- [`gyro4all-sc`](gyro4all-sc): a Steam launch wrapper. It
  - removes `SDL_GAMECONTROLLER_IGNORE_DEVICES` and sets `PROTON_ENABLE_HIDRAW` for the Steam Controller IDs (`28DE:1302`, `1303`, `1304`, `1305`),
  - finds the game's `Gyro4All/gyrolib.dll`, reads which SDL version is built into it, and if the patched build is at least that new, sets `SDL3_DYNAMIC_API` so GyroLib's SDL uses the patched DLL (SDL's own override mechanism; the 32-bit or 64-bit DLL is picked automatically),
  - sets `WINEDLLOVERRIDES=winmm=n,b` so Proton loads Gyro4All,
  - logs each launch to `~/.local/share/gyro4all-sdl/wrapper.log`.

The game keeps using Steam Input as before; only Gyro4All reads the real controller.

## Install

Needs: `curl`, `tar`, `patch`, `cmake`, `ninja` (the build downloads ~150 MB the first time and takes a few minutes).

```sh
git clone <this repo> && cd gyro4all-sc-linux
./build.sh                                  # builds SDL 3.4.16; or ./build.sh <version>
ln -s "$PWD/gyro4all-sc" ~/.local/bin/      # any directory on Steam's PATH
```

Install Gyro4All into the game as its README says, then set the game's Steam launch options:

```
gyro4all-sc %command%
```

Other launch options go after the wrapper, e.g. `gyro4all-sc mangohud %command%`. Use it only on games with Gyro4All.

If Steam doesn't find the wrapper (Steam started with a different `PATH`), use the full path: `/home/<you>/.local/bin/gyro4all-sc %command%`.

### Check it works

In the game's `Gyro4All/Gyro4All.log`:

- `gyro: Steam Controller grip sensors marked` — Gyro4All found the real controller
- `status: motion 250 samples/s …` — gyro data is arriving (it was `0` before)

Start + Select now opens the Gyro4All panel too.

## Updating

Gyro4All ships its own SDL inside `gyrolib.dll`. The patched build must be the **same version or newer**. The wrapper checks this at every launch; if the game needs a newer SDL it shows a desktop notification (and writes `wrapper.log`), starts the game **without** the fix, and tells you what to run, e.g.:

```sh
./build.sh 3.4.20
```

To check a game by hand: `grep -a -o 'SDL3-3[0-9.]*' Gyro4All/gyrolib.dll`.

If `build.sh` stops at `patch`, the SDL code changed and the patch needs updating.

## Known limits and notes

- **Flatpak Steam:** `~/.local/bin` is not visible inside the sandbox; untested.
- **Permissions:** your user must be able to read the controller's `/dev/hidraw*` devices. Steam's udev rules (`steam-devices` package on most distros) do this.
- The game may see the controller twice (Steam's virtual pad plus Proton's own pad for the raw controller). I didn't notice double input in my game.
- `SDL Dynamic API Failure! Couldn't load an overriding SDL library` may appear in the terminal/Proton log. It comes from the Linux SDL inside Proton's input layer, which reads the same variable and can't load a Windows DLL; it falls back to its normal SDL. Harmless.
- To undo: remove `gyro4all-sc` from the launch options. Nothing in the game folder is changed.

## Credits

- [Gyro4All](https://github.com/gfgerard/Gyro4All) and GyroLib, which do the actual gyro work
- [SDL](https://github.com/libsdl-org/SDL) (zlib license); `sdl-wine-mi.patch` modifies SDL source and is offered under SDL's license as well
- [llvm-mingw](https://github.com/mstorsjo/llvm-mingw) for cross-compiling

This repo's own files are under [0BSD](LICENSE).
