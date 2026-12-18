#!/bin/bash
# Adds a "Jakey Snakey Studios" section to the EmulationStation menu (games in /roms/jss),
# keeping a backup of the original menu list. "Jakey Snakey Undo" puts everything back.
ESUDO="sudo"; [ "$(id -u)" = "0" ] && ESUDO=""
ES_DIR="/home/ark/.emulationstation"; [ -d "$ES_DIR" ] || ES_DIR="$HOME/.emulationstation"
CFG="$ES_DIR/es_systems.cfg"
LOG="/roms/jss/setup-log.txt"
exec > "$LOG" 2>&1
echo "Jakey Snakey setup $(date)"

if [ ! -f "$CFG" ]; then
  $ESUDO cp /etc/emulationstation/es_systems.cfg "$CFG" || { echo "No es_systems.cfg found"; exit 1; }
  $ESUDO touch "$ES_DIR/.jss-created"
  echo "Copied the system list from /etc"
fi
[ -f "$CFG.jss-backup" ] || $ESUDO cp "$CFG" "$CFG.jss-backup"

if grep -q "<name>jss</name>" "$CFG"; then
  echo "Studio section already there"
else
  BLOCK='  <system>\n    <name>jss</name>\n    <fullname>Jakey Snakey Studios</fullname>\n    <path>/roms/jss/</path>\n    <extension>.sh .SH</extension>\n    <command>sudo perfmax %GOVERNOR% %ROM%; nice -n -19 %ROM%; sudo perfnorm</command>\n    <platform>pc</platform>\n    <theme>jss</theme>\n  </system>'
  $ESUDO sed -i "s|</systemList>|${BLOCK}\n</systemList>|" "$CFG"
  echo "Added the studio section"
fi
$ESUDO chown ark:ark "$CFG" 2>/dev/null
grep -q "<name>jss</name>" "$CFG" || { echo "Could not add the section; restoring"; $ESUDO cp "$CFG.jss-backup" "$CFG"; exit 1; }
echo "Restarting EmulationStation"
$ESUDO systemctl restart emulationstation
