# To The Unknown, Godot proof

A first look at the game in Godot 4.7: one map of the FIFE version (`development`),
its ground tiles, the open sea, trees with forest litter, ambient objects, trails, the
warehouse and the storage tent, converted from the UH checkout, in all four camera
rotations. Not a port yet: there is no simulation.

    uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py <uh checkout>
    godot --path .

Controls: arrow keys / WASD or middle mouse to scroll, wheel to zoom, comma / period
(or the arrow buttons) to rotate, the tent button (or B) to build a storage tent, the
trail button (or R) to build trails by dragging, right click or Esc to stop.
