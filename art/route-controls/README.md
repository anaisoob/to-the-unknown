# Trade route window controls

The controls of the trade route window drawn again at twice the size of the Unknown Horizons
ones, as vector shapes (CairoSVG) with AI assistance: the route's start button in its four
states, the move up, move down and delete buttons of a stop (with their hover states), the
load and unload arrows and the warehouse mark of the route's map. The start button shows the
game's HD huker.

`tools/convert_uh.py` (`HD_GUI`) shows each `<path>@2x.png` here at the size of the fork's
`content/gui/<path>.png`.

Render them again from the project root (Pillow and CairoSVG; the huker is read from `gen/`):

```sh
python3 art/route-controls/render_route.py
```

With `--all` it also draws a few pictures the game does not use yet (the OK buttons, the
inventory slot, the stock bar, the slider handle and the empty slot marks) into `unused/`.
