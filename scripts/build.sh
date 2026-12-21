#!/usr/bin/env bash
# Export printable STLs and the README renders for both enclosures.
set -euo pipefail
cd "$(dirname "$0")/.."
img=docs/renders
mkdir -p "$img"

export_stls() {
  local scad=$1; shift
  local stl
  stl="$(dirname "$scad")/stl"
  mkdir -p "$stl"
  for part in "$@"; do
    openscad --backend=manifold -q -D "part=\"$part\"" -o "$stl/$part.stl" "$scad"
    echo "stl: $stl/$part.stl"
  done
}

render() {
  local scad=$1 name=$2 camera=$3; shift 3
  openscad -q --imgsize 1600,1200 --autocenter --viewall \
    --camera "$camera" "$@" -o "$img/$name.png" "$scad"
  echo "png: $img/$name.png"
}

pico=hardware/enclosure/chime_box.scad
export_stls "$pico" box baffle faceplate ear cutout_template
render "$pico" installed   0,0,0,15,15,0,0  -D 'show_wall=true'  -D 'show_faceplate=true' -D 'show_glow=true'
render "$pico" internals   0,0,0,22,18,0,0  -D 'show_wall=false' -D 'show_faceplate=false'
render "$pico" exploded    0,0,0,20,48,0,0  -D 'show_wall=false' -D 'explode=110' --projection=o
render "$pico" back        0,0,0,160,25,0,0 -D 'show_wall=true'  -D 'show_faceplate=true'
render "$pico" ring_pocket 0,0,0,160,0,180,0 -D 'show_wall=false' -D 'show_box=false'

ka10=hardware/ka10-enclosure/ka10_box.scad
export_stls "$ka10" box ring cover
render "$ka10" ka10_installed 0,0,0,15,15,0,0  -D 'part="installed"'
render "$ka10" ka10_inside    0,0,0,22,18,0,0  -D 'part="assembly"'
render "$ka10" ka10_exploded  0,0,0,20,48,0,0  -D 'part="exploded"' --projection=o
render "$ka10" ka10_section   0,0,0,58,0,22,0  -D 'part="section"'
