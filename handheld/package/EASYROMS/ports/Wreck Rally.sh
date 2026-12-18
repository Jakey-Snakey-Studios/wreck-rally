#!/bin/bash
# Wreck Rally (handheld edition) by Jakey Snakey Studios. Godot 3.5.2 game run by PortMaster's FRT runtime.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="/$directory/ports/wreckrally"
CONFDIR="$GAMEDIR/conf/"
mkdir -p "$CONFDIR"
> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1
cd "$GAMEDIR"

runtime="frt_3.5.2"
# The runtime ships with this zip in PortMaster/libs; if it is missing, PortMaster fetches it (needs Wi-Fi).
if [ ! -f "$controlfolder/libs/${runtime}.squashfs" ]; then
  if [ -f "$GAMEDIR/${runtime}.squashfs" ]; then
    $ESUDO mkdir -p "$controlfolder/libs"
    $ESUDO cp "$GAMEDIR/${runtime}.squashfs" "$controlfolder/libs/"
  elif [ -f "$controlfolder/harbourmaster" ]; then
    $ESUDO $controlfolder/harbourmaster --quiet --no-check runtime_check "${runtime}.squashfs"
  else
    pm_message "Wreck Rally needs the Godot runtime frt_3.5.2. Update PortMaster or copy frt_3.5.2.squashfs into PortMaster/libs."
    sleep 5
    exit 1
  fi
fi

# Saves and settings stay in the port folder.
export XDG_DATA_HOME="$CONFDIR"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"

godot_dir="$HOME/godot"
godot_file="$controlfolder/libs/${runtime}.squashfs"
$ESUDO mkdir -p "$godot_dir"
$ESUDO umount "$godot_file" || true
$ESUDO mount "$godot_file" "$godot_dir"
PATH="$godot_dir:$PATH"

export FRT_NO_EXIT_SHORTCUTS=FRT_NO_EXIT_SHORTCUTS

$GPTOKEYB "$runtime" -c "./wreckrally.gptk" &
pm_platform_helper "$godot_dir/$runtime"
"$runtime" $GODOT_OPTS --main-pack "gamedata/wreckrally.pck"

if [[ "$PM_CAN_MOUNT" != "N" ]]; then
  $ESUDO umount "$godot_dir"
fi
pm_finish
