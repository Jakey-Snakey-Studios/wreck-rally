# Wreck Rally: Handheld Edition (R36S / ArkOS / PortMaster)

Godot 3.5.2 (GLES2) port of Wreck Rally for 640x480 Linux handhelds, plus the Jakey Snakey Studios ArkOS package (boot logo, menu theme, studio menu section).

- `godot/`: the Godot project. `godot/assets/` is generated from this repo's web game files by `tools/build_all.sh` (tracks, rules, car sprites, track tiles and faces are baked from the web game's own code in Chromium). The baked track tiles (`godot/assets/trk/`, about 38 MB) are not committed: run `tools/build_all.sh` to make them.
- `tools/prep_assets.py`: sounds, music, effects and the car list.
- `CHANGELOG.md`: what changed in each version.
- `tools/make_os_art.py <out>`: boot logo, loading screen and theme art.
- `package/`: the SD card layout (the .pck and PortMaster's frt_3.5.2.squashfs runtime are added at build time).

Build: `godot --path godot --export-pack "Linux/X11" wreckrally.pck`, copy it to `package/EASYROMS/ports/wreckrally/gamedata/`, and add `frt_3.5.2.squashfs` from PortMaster's releases to `package/EASYROMS/ports/wreckrally/`.
Test: `godot --path godot --autotest [--track=N]` walks every screen, races on autopilot and saves screenshots.
