#!/usr/bin/env bash
# Export printable STLs and the README renders from hardware/enclosure/chime_box.scad.
set -euo pipefail
cd "$(dirname "$0")/.."
scad=hardware/enclosure/chime_box.scad
stl=hardware/enclosure/stl
img=docs/renders
mkdir -p "$stl" "$img"

for part in box baffle faceplate ear cutout_template; do
  openscad --backend=manifold -q -D "part=\"$part\"" -o "$stl/$part.stl" "$scad"
  echo "stl: $stl/$part.stl"
done

render() {
  local name=$1 camera=$2; shift 2
  openscad -q --imgsize 1600,1200 --autocenter --viewall \
    --camera "$camera" "$@" -o "$img/$name.png" "$scad"
  echo "png: $img/$name.png"
}

render installed  0,0,0,15,15,0,0 -D 'show_wall=true'  -D 'show_faceplate=true' -D 'show_glow=true'
render internals  0,0,0,22,18,0,0 -D 'show_wall=false' -D 'show_faceplate=false'
render exploded   0,0,0,20,48,0,0 -D 'show_wall=false' -D 'explode=110' --projection=o
render back       0,0,0,160,25,0,0 -D 'show_wall=true'  -D 'show_faceplate=true'
render ring_pocket 0,0,0,160,0,180,0 -D 'show_wall=false' -D 'show_box=false'
