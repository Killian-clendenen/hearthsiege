#!/bin/bash
# Exports a single-file Windows exe to ./export-win/Hearthsiege.exe
# Needs Godot 4.7.2 export templates installed (Editor > Manage Export Templates).
source "$(dirname "$0")/godot.sh"
mkdir -p ../export-win
"$GODOT" --headless --import >/dev/null 2>&1
"$GODOT" --headless --export-release "Windows Desktop" ../export-win/Hearthsiege.exe
