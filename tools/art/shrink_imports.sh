#!/bin/sh
# Makes Godot store the sculpted models' pictures small. Run after Godot has first imported a new model, then import again.
cd "$(dirname "$0")/../../assets" || exit 1
sed -i 's/^compress\/mode=.*/compress\/mode=1/; s/^compress\/lossy_quality=.*/compress\/lossy_quality=0.85/' \
	characters/*.jpg.import weapons/*.jpg.import props/*.jpg.import town/*.jpg.import
