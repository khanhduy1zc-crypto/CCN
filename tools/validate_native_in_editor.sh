#!/bin/sh
# Execute ONLY after installing real Godot 4.3+. Not executed in this environment.
set -e
cd "$(dirname "$0")/.."
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 180
