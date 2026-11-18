# To The Unknown, Godot proof

A first look at the game in Godot 4.7: one map of the FIFE version (`development`),
its ground tiles, the open sea, the warehouse and the storage tent, converted from the
UH checkout. Not a port yet: there is no simulation.

    uv run --no-project --with pillow python tools/convert_uh.py <uh checkout>
    godot --path .

Controls: arrow keys / WASD or middle mouse to scroll, wheel to zoom, the tent button
(or B) to build a storage tent, left click to place, right click or Esc to stop.
