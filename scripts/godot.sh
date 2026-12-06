#!/bin/bash
# Usage: GODOT=/path/to/Godot_v4.7.2 ./scripts/<script>.sh ; or put "godot" on your PATH.
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../game" || exit 1
