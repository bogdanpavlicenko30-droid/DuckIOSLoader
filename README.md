# DuckIOSLoader

Skeleton dylib for the iOS `laser` (Brawl Stars) build we analyzed. This
commit builds and loads, shows an overlay menu, and validates the host
process's identity. It does **not** yet aim, dodge, or draw ESP -- those
need live-state offsets this analysis hasn't found (see GameConfig.h).

## What's here

- `src/GameConfig.h` -- every build-dependent value, each tagged with where
  it came from and whether it's confirmed or unknown.
- `src/ModuleUtils.h/.mm` -- finds the main executable in memory via dyld,
  reads its real UUID/__TEXT size, and checks it against the known build.
- `src/MenuOverlay.h/.mm` -- UIKit floating button + panel with ESP /
  Aimbot / Auto Dodge switches. Switches only flip local atomics for now.
- `src/main.mm` -- dylib constructor: logs to Documents/duck_loader.log and
  to the system log, validates build identity, shows the overlay.

## Building (no Mac needed)

This repo includes `.github/workflows/build.yml`, which builds on a GitHub-
hosted macOS runner:

1. Push this folder to a new GitHub repo (can be done from the phone's
   GitHub app or the mobile web UI -- "Add file" -> "Upload files").
2. Go to the repo's **Actions** tab -> **build-dylib** -> **Run workflow**.
3. When it finishes, open the run and download the **DuckIOSLoader-dylib**
   artifact. That's `DuckIOSLoader.dylib`.

The workflow ad-hoc signs the file so it has a valid signature blob, but
that signature will not survive re-signing the host IPA -- your injector
(Ksign/Feather/LiveContainer) re-signs everything together at install time
anyway, so this is just to make the raw file well-formed.

## Installing into the IPA

1. Unzip the IPA, drop `DuckIOSLoader.dylib` next to the existing
   `Tale.dylib` in `Payload/Brawl Stars.app/Frameworks/`.
2. Add an `LC_LOAD_DYLIB` entry for it in the main `laser` executable
   (your injector's "add dylib" / "inject tweak" feature does this --
   this is the same mechanism that added `Tale.framework` and
   `laserx.framework`, which are already present).
3. Re-zip, re-sign with Ksign/Feather, install.

## Verifying it worked

- Launch the game. After about 1.5 seconds you should see a small round
  "D" button near the top-left of the screen that you can drag, and that
  expands into a panel with three switches when tapped.
- Pull `Documents/duck_loader.log` off the device (Files app -> On My
  iPhone -> [app] -> Documents, or via the injector's file browser) and
  send it back. The first lines tell us:
  - the live UUID and `__TEXT` size of the process we're actually running
    in, which may differ from the file we analyzed if Apple or the
    injector altered the binary further.
  - whether "build identity match" came back YES or NO.

## What has to happen next

The switches are inert until `GameConfig.h`'s UNKNOWN fields are filled in:
entity list base/stride, per-entity position/health/team offsets, camera
state, and the joystick/attack input locations. Finding these needs either
a disassembler (Ghidra/IDA on a real computer) pointed at this exact
`laser` binary, or continuing the slower manual ARM64 trace from the
xrefs already recorded in `GameConfig.h`.
