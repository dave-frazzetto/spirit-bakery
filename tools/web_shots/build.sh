#!/bin/bash
# build.sh <project> <out dir>: exports a copy of the project whose main scene runs a probe script (see run.mjs). No window.
set -e; P=$1; O=$2; D=$(dirname "$0"); C=$O/project; mkdir -p "$C" "$O/web"
rsync -a --delete --exclude .git --exclude web/ "$P/" "$C/"; [ -d "$P/web" ] && rsync -a "$P/web/" "$C/web/"
cp "$D/probe_host.gd" "$C/probe_host.gd"; printf '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://probe_host.gd" id="1"]\n\n[node name="Probe" type="Node"]\nscript = ExtResource("1")\n' > "$C/probe_host.tscn"
sed -i '' 's#^run/main_scene=.*#run/main_scene="res://probe_host.tscn"#' "$C/project.godot"
/Applications/Godot.app/Contents/MacOS/Godot --headless --path "$C" --export-release Web "$O/web/index.html" > "$O/build.log" 2>&1
[ -s "$O/web/index.pck" ] && echo built
