# Status icons

The paused building's ZZZ (`as_decommissioned`), easier to see on every roof: the letters of
the fork's HD animation (rendered again for To The Unknown by
`development/render_hd_status_icons.py` in the fork, after Daniel Stephens' 2012 icon) are
turned white and get a dark outline one logical pixel wide. The 18 frames keep their size,
place and timing.

`tools/convert_uh.py` (`RERENDERED`) takes these frames instead of the fork's.

Make them again from the project root (Pillow, NumPy):

```sh
python3 art/status-icons/outline.py ../unknown-horizons
```
