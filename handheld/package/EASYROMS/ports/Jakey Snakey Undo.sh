#!/bin/bash
# Removes the Jakey Snakey Studios menu section: restores the system list saved by the setup.
ESUDO="sudo"; [ "$(id -u)" = "0" ] && ESUDO=""
ES_DIR="/home/ark/.emulationstation"; [ -d "$ES_DIR" ] || ES_DIR="$HOME/.emulationstation"
CFG="$ES_DIR/es_systems.cfg"
if [ -f "$ES_DIR/.jss-created" ]; then
  $ESUDO rm -f "$CFG" "$ES_DIR/.jss-created" "$CFG.jss-backup"
elif [ -f "$CFG.jss-backup" ]; then
  $ESUDO cp "$CFG.jss-backup" "$CFG" && $ESUDO rm -f "$CFG.jss-backup"
fi
$ESUDO systemctl restart emulationstation
