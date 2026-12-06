# Depth maps of the Main Squares

One grey picture per Main Square image set and rotation, with the same pixels as the fork's
HD image (768x448): 255 where the square is flat (paving, earth), otherwise 1 + the row of the
ground under that pixel in the 384x224 logical image (houses, stalls, the fountain), 0 where
nothing is. `tools/convert_uh.py` cuts each square by it into a flat part and upright bands,
so walkers are drawn over the paving and behind or in front of the houses.

Made by `tools/render_mainsquare_depth.py` (see its docstring) from the same Blender scenes and
cameras as the images, which come from the Unknown Horizons gfx repository. The maps are
derived from those scenes and have their licences and authors: see the Main Square entries
of the fork's `doc/LICENSE`.
