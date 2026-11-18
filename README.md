# To The Unknown, Godot proof

A first look at the game in Godot 4.7: one map of the FIFE version (`development`),
its ground tiles, the open sea, trees with forest litter, ambient objects, trails, the
warehouse and the storage tent, converted from the UH checkout, in all four camera
rotations. The start of the simulation: ticks, the settlement with its storage, gold
and running costs, the lumberjack and the collectors (ported from the Python code).

    uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py <uh checkout>
    godot --headless --path . --import   # after converting
    godot --path .

Controls: arrow keys / WASD or middle mouse to scroll, wheel to zoom, comma / period
(or the arrow buttons) to rotate, the tent button (or B) to build a storage tent, the
trail button (or R) to build trails by dragging, the lumberjack button (or L), right
click or Esc to stop; P or space pauses, + and - change the speed.

Check the simulation without a window: `godot --path . -- --autotest=300` builds a
lumberjack and a trail next to the warehouse, runs 300 game seconds and prints the stock.
