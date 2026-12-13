# Music

In-game tracks added in To The Unknown. `tools/convert_uh.py` copies them into
`gen/audio/music/` beside the fork's tracks and merges `tracks.yaml` (title, measured
loudness) into `gen/audio/tracks.json`. Authors and licences are in `CREDITS.txt`, which
the converter appends to the shipped licence file.

To add a track: put the `.ogg` here, measure its integrated loudness
(`ffmpeg -nostdin -i FILE -af ebur128 -f null -`, the "I:" value of the summary), add
it to `tracks.yaml` and credit it in `CREDITS.txt`.
