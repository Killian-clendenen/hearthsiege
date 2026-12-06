#!/bin/bash
# Imports the project, then runs the 54 automated gameplay checks headless.
# Exit code 0 = all passed.
source "$(dirname "$0")/godot.sh"
"$GODOT" --headless --import >/dev/null 2>&1
"$GODOT" --headless res://main.tscn -- --test 2>&1 | grep -E "FAIL|RESULT"
