# Changelog

What changed for players, newest first. Release notes are taken from here.

## Unreleased (0.1.1)

- The game can tell you when a newer version is out. At the first start it asks whether it may look
  online (it only fetches the number of the latest release from GitHub); Settings, Game, "Check for
  updates" changes it later. Before the release: `application/config/version` in project.godot to 0.1.1.
- The sea beyond where ships may sail is darker, so the edge of the map can be seen (a click past it
  was refused with nothing to show why).
- A warning when your gold runs low while your buildings cost more than taxes and trade bring in,
  and another when the treasury is empty.
- When your last ship sinks and you have no settlement yet, the game says it is over and offers the
  main menu (before, nothing happened and nothing could be done).
- Build menu: the brewery comes with the citizens, beside its hop fields (before, it came with the
  settlers and had nothing to brew until then). The citizens' tab has a "Mining" row for the stone
  pit and the stonemason, which were listed under "Fields".
- The stone pit's description: it gets stone from a deposit (not from a mountain).
- A red shape no longer flashes over the sea when a ship turns or sets sail. The pennant at the masthead
  now shows the owner's colour, as it should have from the start.
- The citizens' defense tower stands in the middle of its round plinth (it stood off to one side).
  Before the release: point the `uh/` submodule at the art fork's commit with this fix (d8e990fd4),
  so that a build from a fresh clone has it too.

## 0.1.0 (2026-12-06)

The first release: Windows and Linux, English and German.
