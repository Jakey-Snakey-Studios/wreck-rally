# Jakey Snakey Studios For ArkOS (R36S): Install Guide

Version 0.3.0, December 18, 2026. Built for ArkOS, dArkOS and ArkOS4Clone on the R36S (640x480).

## Before You Start
- Turn the R36S off and put the SD card in your computer. Two drives show up: **BOOT** and **EASYROMS**.
- PortMaster must be installed once (ArkOS: Options → Tools → PortMaster, or it may already be there).
- Make a copy of anything you're about to replace: `BOOT/logo.bmp` and `EASYROMS/launchimages/loading.jpg`.

## Step 1: Copy The Files
Copy the contents of this zip's folders onto the card, merging folders:
- `BOOT/logo.bmp` → the **BOOT** drive (replaces the boot picture).
- Everything in `EASYROMS/` → the **EASYROMS** drive:
  - `ports/Wreck Rally.sh` and `ports/wreckrally/`: the game (it brings its own Godot runtime, no Wi-Fi needed).
  - `ports/Jakey Snakey Setup.sh` and `ports/Jakey Snakey Undo.sh`: add or remove the studio's own menu section.
  - `jss/`: the studio section's game list and pictures.
  - `themes/jakey-snakey/`: the studio menu theme.
  - `launchimages/loading.jpg`: the studio loading screen.

## Step 2: On The R36S
1. Put the card back and turn it on. You should see the neon Jakey Snakey Studios boot screen.
2. Press **Start** → **Game Settings** (or the main menu) → **Update Gamelists**, or restart EmulationStation, so the new files appear.
3. **Ports → Wreck Rally** works straight away.
4. For the studio menu section: **Ports → Jakey Snakey Setup**. The menu restarts with a "Jakey Snakey Studios" section.
5. For the studio look: **Start → UI Settings → Theme Set → jakey-snakey**.
6. For the loading screen: **Start → UI Settings → Game Loading Image Mode → Pic**.

## Wreck Rally Controls
Same buttons as the web game on a gamepad.

| Button | Action |
|---|---|
| R2 (or D-Pad Up) | Gas |
| L2 (or D-Pad Down) | Brake / reverse |
| D-Pad / Left Stick | Steer, menus |
| A | Fire, choose |
| B | Special, back |
| X | Drop mine |
| Y | Rocket |
| R1 | Turbo |
| L1 | Handbrake / drift |
| L3 or R3 | Blast |
| Start or Select | Pause |
| Select + Start | Quit to the menu |

### City Map (Pause → City Map)
| Button | Action |
|---|---|
| D-Pad | Move the map |
| A | Set a route to that street |
| L1 / R1 | Zoom out / in |
| X | Find Me |
| Y | Clear Route |
| B | Done |

Button changes are one line each in `ports/wreckrally/wreckrally.gptk`.

## Undo
- Menu section: **Ports → Jakey Snakey Undo**.
- Theme: pick your old theme in UI Settings.
- Boot picture and loading screen: copy your saved originals back.

## If Something Goes Wrong
- The game writes `ports/wreckrally/log.txt`; the setup writes `jss/setup-log.txt`. Send them to Claude.
