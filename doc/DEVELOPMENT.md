# Working on To The Unknown

How the game is put together and how to work on it. How to build it from a fresh clone is
in the [README](../README.md#build-it-yourself); commands to try each part of the game are in
[TRY.md](../TRY.md).

## What is where

| Path | What it is |
|---|---|
| `project.godot`, `scenes/` | The Godot project (Godot 4.7.2, GDScript). |
| `scripts/` | The game. `main.gd` is the view (map, input, drawing), `sim.gd` the simulation (settlements, production, ships, combat), `ai/` the computer players, `ui.gd`, `hud.gd`, `tabs.gd` and `buildmenu.gd` the interface, `commands.gd` the players' orders, `net.gd` network games, `cmdline.gd` the test options. |
| `tools/convert_uh.py` | Turns the art, maps, buildings and texts of `uh/` into `gen/`. |
| `tools/convert_lang.py` | The translations (called by the converter). |
| `tools/export.sh`, `package.sh`, `windows-installer.sh`, `release_names.py` | Builds and releases (see below). |
| `tools/paths.sh` | Where the tools look for the art, Godot and the export templates. |
| `tools/extras/` | Building and resource data and pictures added by this game, including the chicken run, eggs, meat and bread. |
| `art/<name>/` | Art made for this game: source or render/export scripts, a README, credits and rendered images. |
| `lang/de.po` | German texts of this game, and better German for some of the fork's. |
| `uh/` | Submodule: our fork of Unknown Horizons, the source of the pictures, sounds, music, maps, scenarios and the fork's texts. |
| `gen/` | Made by the converter, not in git. |
| `docs/` | The web page (GitHub Pages). |
| `audit/` | The comparison of the fork's Python code with this port, function by function. |
| `CHANGELOG.md`, `ROADMAP.md`, `TRY.md` | What changed for players, what is planned, commands to try things. |

The game began as a port of the fork's Python code; comments name the fork's class or
function a piece of code follows (`## UH level_check: ...`), so both can be compared.

## Converting

    uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py uh

writes `gen/`: the atlas pages (`atlas_N.png`), `world.json` (buildings, units, goods, tiers,
build menu, maps), the scenarios, the menu's pictures and fonts, the translations
(`gen/lang/`) and `LICENSE.txt` with every author. It takes about 10 minutes. Run it again
after a change to `tools/convert_uh.py`, `tools/extras/`, `art/` or `uh/`. A change only to
`lang/de.po` needs only

    python3 tools/convert_lang.py uh

Instead of `uh` the converter may read another checkout of the fork (`tools/paths.sh` takes
`../unknown-horizons` beside this one if it is there; `UH=...` sets it).

## Running

    godot --headless --path . --import   # after converting (twice on a fresh clone)
    godot --path .

opens the main menu. Game options after `--` skip the menu and start a test game on the
`development` map by default (or a map or scenario chosen by an option), e.g.
`godot --path . -- --quickstart` (the warehouse already built).
[TRY.md](../TRY.md) lists the options with what each shows. Without a window,
`godot --headless --path . --quit-after 5 -- --autotest=300` builds a small village, runs 300
game seconds and prints its stock every minute; `--report=SECONDS` prints a summary of any
game (`--aitrace=600` adds the computer players' state every 10 minutes).

Saved games and settings are in `~/.local/share/to-the-unknown` (Linux) or
`%APPDATA%\to-the-unknown` (Windows).

## Rules of the code

- **Every order of a player goes through `main.commands.give()`.** Network games are played
  in lockstep: each computer runs the same simulation and only the orders travel. An order
  that changes the game directly works alone but breaks network games and replays.
- **The simulation is deterministic.** It uses only its own random generator (`sim.rng`), no
  wall-clock time and no dictionary order that may differ between machines. The view may
  use `main.view_rng` and real time.
- **Saved games stay loadable.** A new field gets a default when an older save lacks it.
  The current development format is version 3. Version 2 saves can be loaded. An older
  executable refuses version 3 saves, and current network protocol version 4 requires
  compatible peers. The project version remains 0.2.0 until the next release.
- **Texts are English.** Each text a player sees needs its German in `lang/de.po` (unless the
  fork's `po/uh/de.po` has it). Text with values uses `Lang.t("... {name} ...", {"name": ...})`.
- Python in `tools/` and `art/` is checked with `uvx ruff check --select I001,F821`.

## New art

Art made for this game goes into `art/<name>/`: the script that renders it (Blender 4.5,
`blender -b --factory-startup --disable-autoexec --python render.py -- ...`), a README with
its sources, authors and licences, and the images. Before anything is drawn anew, look for its
original in <https://github.com/unknown-horizons/gfx> and render it again from there: the old
Blender scenes render with their own materials only in Blender 2.79 (the scripts of
`art/hud-originals` and `art/buildmenu-icons` run in it). `tools/convert_uh.py` reads the art
by name: `REDRAWN` replaces an image set of the fork, `EXTRA_VARIANTS` adds another look to a
tier, `EXTRA_FRAMES` adds animations. Interface pictures at twice the size
(`<path under content/gui>@2x.png`) in the folders of `HD_GUI` replace the fork's picture of
the same path and stay sharp at every interface size (a later folder wins); the goods icons
come from `HD_RESOURCE_ICONS`, the build menu's from `HD_BUILDMENU_ICONS`. Every author goes
into a `CREDITS.txt` in the art folder, which ends up in the credits (`LICENSE.txt`), CC0
included.

## Builds and releases

    GODOT=... TEMPLATES=... tools/export.sh [out dir]

exports Linux and Windows, and macOS when its export template is available. The default
output directory is `build/` on `main` and `build-<branch>/` on other branches. For branch
artifacts use an explicit output directory, such as `tools/export.sh dist/ui-scale`.
Each Linux or Windows folder holds the program and its `.pck`. Copy the whole folder
to play elsewhere. The macOS folder holds a zip archive and accompanying readme and licences.
The Windows installer is built automatically when Wine and Inno Setup are available.

A release:

1. `CHANGELOG.md`: the "Unreleased" section becomes the version with its date; the version
   goes into `project.godot` (`config/version`); commit, annotated tag `vX.Y.Z`.
2. `tools/export.sh`, then `tools/package.sh` with the same build directory (its default
   is `build/`): `ToTheUnknown-X.Y.Z-linux.tar.gz` and `-windows.zip`. It also points the
   download links of `docs/index.html` and the README to that version. Update the README
   development-feature note to match the release, then commit the download-link changes
   separately.
3. `tools/windows-installer.sh`: the Windows installer (Inno Setup 6 under Wine; see the
   script for setting it up).
4. Push the release commit and the tag, make the GitHub release from the tag with the three
   files; only then push the download links, so the page never links to files that are not
   there yet.

The program checks GitHub's latest release at the start (if the player allowed it) and
tells when a newer version is out.
