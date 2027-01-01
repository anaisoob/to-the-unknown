# To The Unknown

_To The Unknown_ is a real-time strategy game about economy and city building. Sail
to an island, build a warehouse from your ship, and grow a small settlement into a
wealthy colony: clear forests, farm, fish, trade, and give your inhabitants what they
need to rise from sailors to pioneers, settlers, citizens and merchants. Keep a navy against the pirate,
deal or fight with computer players, or play with friends.

It is a continuation of [Unknown Horizons](https://github.com/unknown-horizons/unknown-horizons),
the open-source economy and city building game, rebuilt on the
[Godot Engine](https://godotengine.org) with new high-resolution art.

**Website and downloads:** <https://anaisoob.github.io/to-the-unknown/>

<a href="https://anaisoob.itch.io/to-the-unknown"><img src="https://static.itch.io/images/badge-color.svg" alt="Available on itch.io" height="40"></a>

[![Watch the trailer on YouTube (55 seconds)](docs/img/trailer-small.jpg)](https://youtu.be/s2BWxoy3eag)

[![A merchants' town on its island: fields, mills, churches and ships](docs/img/town-small.jpg)](docs/img/town.jpg)

## Play

Download the newest release for your system from the
[releases page](https://github.com/anaisoob/to-the-unknown/releases/latest):

- **Windows:** `ToTheUnknown-0.4.0-windows-setup.exe` installs the game for you alone (no
  administrator needed) or for all users, with a Start menu entry; a newer version installs
  over it and keeps the saved games. Or `ToTheUnknown-0.4.0-windows.zip`: unpack it and start
  `ToTheUnknown.exe`. The program is not signed yet, so Windows asks once before it runs it.
- **Linux (x86-64):** `ToTheUnknown-0.4.0-linux.tar.gz`. Unpack it and start
  `ToTheUnknown.x86_64`. On a laptop with two graphics cards, start the game with a
  double click on `to-the-unknown.desktop` instead: it asks for the stronger card.
  A Flatpak package will follow if there is interest.
- **macOS:** no download yet. We are looking for players with a Mac who would try a test build:
  please say so in the issue "macOS testers wanted" on the
  [issues page](https://github.com/anaisoob/to-the-unknown/issues).

**Requirements:** Windows 10 or newer, or a Linux system from 2018 or later; a 64-bit Intel or
AMD processor with SSE4.2 (nearly every one since 2011); a graphics card with Vulkan or
OpenGL 3.3; about 2.1 GB of disk space.

Saved games and settings live in `%APPDATA%\to-the-unknown` (Windows) or `~/.local/share/to-the-unknown`
(Linux).

## What is in the game

- **Economy:** five tiers of inhabitants (sailors, pioneers, settlers, citizens, merchants), dozens
  of buildings and production chains from lumber and fish to tools, bricks,
  meat, bread, beer and pastry; taxes, running costs, happiness and houses that can move
  down a tier when their needs go unmet.
- **The sea:** ships to build and steer, trade routes, a free trader, the pirate,
  sea battles with broadsides, warehouses and towers that defend the coast.
- **Opponents:** computer players in four levels of difficulty who settle, trade,
  build a navy and go to war, with diplomacy between all players. Without the Free Trader,
  an AI without access to iron relies on trade, and AI growth may stall, especially on easier levels.
- **Several players (experimental):** games over the local network (or the internet,
  with port 23455/UDP open on the host); everybody plays the same world in step. It
  works in our tests, but has not been played much yet: please report what goes wrong.
- **Maps:** an unexplored sea that your ships discover (or a known map, if you choose), random islands, the maps of Unknown Horizons, scenarios, two interactive tutorials
  (a task card leads you step by step and shows where to click and build), and a map editor.
- **Look and sound:** high-resolution buildings, ships, people of every
  tier and trade, animals that live and breed in the forests, trees that a breeze moves
  now and then; animated sea and coast, seagulls; music and sounds of the original game, and free tracks by other composers.
  The interface can be made larger (100 to 200 %) for big or sharp screens, within the
  space the chosen window size allows.
- **Languages:** English and German.

[![Close up: a market square with its fountain, churches, the doctor and people on the roads](docs/img/street-small.jpg)](docs/img/street.jpg)
[![Another player's town, the map turned, and frigates off its coast](docs/img/harbour-small.jpg)](docs/img/harbour.jpg)

### From tents to a town

| Sailors | Pioneers |
|---|---|
| [![Sailors: tents around the first market place](docs/img/sailors-small.jpg)](docs/img/sailors.jpg) | [![Pioneers: wooden houses, a chapel and a tavern](docs/img/pioneers-small.jpg)](docs/img/pioneers.jpg) |
| **Settlers** | **Citizens** |
| [![Settlers: half-timbered houses around the market place](docs/img/settlers-small.jpg)](docs/img/settlers.jpg) | [![Citizens: stone houses with clay and slate roofs around a market square](docs/img/citizens-small.jpg)](docs/img/citizens.jpg) |
| **Merchants** | |
| [![Merchants: estates and gabled houses, churches, salt ponds and the harbour](docs/img/merchants-small.jpg)](docs/img/merchants.jpg) | |

## Help wanted: art and music

Most of the look of the game and all its music are made by people, from the Unknown Horizons
artists and composers to the authors of the free models and music it uses, and that is what we
want to keep. If you draw (icons for the goods, buildings, people, ships) or compose music, and would
like to give the game something of yours, please open an issue on the
[issues page](https://github.com/anaisoob/to-the-unknown/issues). The goods icons that have no
Unknown Horizons original, four churches, some of the houses and some pictures of the interface
are stand-ins, made with AI assistance; we would gladly replace them with yours. [CONTRIBUTING-ART.md](CONTRIBUTING-ART.md) lists what is
original, what is taken from others and what is a stand-in, what is wanted next (more looks for
the first tiers, people in clothes of the time, the aristocrats, soldiers), the style of the
time the game is set in, and where the sources are.

## Help wanted: a stutter or a slow game

If the game stutters or slows down for you, a log of it helps us find out why. Turn on
**Show FPS** in the settings (Graphics) and play as you did when it happened. Every frame that
takes too long is then written, with what took its time, to `perf/slow-frames.log` in the
game's data folder:

- Linux: `~/.local/share/to-the-unknown/perf/`
- Windows: `%APPDATA%\to-the-unknown\perf\`
- macOS: `~/Library/Application Support/to-the-unknown/perf/`

Open an issue on the [issues page](https://github.com/anaisoob/to-the-unknown/issues), say
roughly when it happened and what you were doing, and attach the log (and, if you can, the
saved game: `saves/` in the same folder). The log holds no personal data: the game's version,
your system, graphics card, driver and processor, the window size and display settings, the
map's size and what is on it, the game's times and what it was doing (saving included). It stays small: past
2 MB it starts again, keeping the one before as `slow-frames.old.log`.

## Build it yourself

The game is built on Linux (x86-64) and exported from there for Linux, Windows and macOS. You need:

- **git**, **Python 3** and [uv](https://docs.astral.sh/uv/) (it fetches the two Python packages
  the converter uses, Pillow and PyYAML);
- **Godot 4.7.2** (the standard editor, not .NET): `Godot_v4.7.2-stable_linux.x86_64` from the
  [Godot download archive](https://godotengine.org/download/archive/);
- **Godot's export templates** of the same version, only to make the programs:
  `Godot_v4.7.2-stable_export_templates.tpz` from the same page. It is a zip file;
  put `templates/linux_release.x86_64` and `templates/windows_release_x86_64.exe` from it
  into one folder of your choice, and `templates/macos.zip` too for the macOS build;
- about 10 GB of disk space (the art, its conversion, Godot's import and the builds).

Then:

    git clone --recursive https://github.com/anaisoob/to-the-unknown.git
    cd to-the-unknown
    uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py uh
    GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 TEMPLATES=/path/to/that/folder tools/export.sh

- `--recursive` also fetches the submodule `uh/` (about 1 GB): our fork of Unknown Horizons,
  where the game's pictures, sounds, maps and texts come from.
- `tools/convert_uh.py` turns them into what Godot reads, in `gen/` (about 10 minutes).
- `tools/export.sh` lets Godot import `gen/` and writes Linux and Windows builds to
  `build/` on main or `build-<branch>/` on another branch. If the macOS export template
  is available, it also writes a zip containing a universal .app, signed ad-hoc. Its
  `README.txt` explains how to open it. An explicit output directory is supported.

To play it without exporting, after the converter: `godot --headless --path . --import` (on a
fresh clone twice: Godot 4.7.2 stops at the end of the very first import), then
`godot --path .`. More for working on the game: [doc/DEVELOPMENT.md](doc/DEVELOPMENT.md);
commands to try parts of it: [TRY.md](TRY.md); plans: [ROADMAP.md](ROADMAP.md).

## Credits and licences

All credit for the original game, its art and its music goes to the
[Unknown Horizons team](https://github.com/unknown-horizons/unknown-horizons/blob/master/doc/AUTHORS.md).
The new art builds on their work and on free models and sounds by many authors; every
one of them is named in `LICENSE.txt` of each download (the fork's `doc/LICENSE` and the
credits of the art made for this game, `art/*/CREDITS.txt`).

- **Code:** GNU General Public License, version 2 or later ([LICENSE](LICENSE)), like
  Unknown Horizons.
- **Art and sound:** mostly Creative Commons Attribution-ShareAlike 3.0, some CC-BY and
  CC0, as listed per file in `LICENSE.txt`.
- **Engine:** Godot, MIT licence (`licenses/GODOT.txt` in each download).

The code of To The Unknown was ported and extended with AI assistance: I decide every change
and play-test the result. Most graphics are the Unknown Horizons artists' own Blender models,
rendered again; some houses, churches and icons are new and were modelled with AI assistance
([CONTRIBUTING-ART.md](CONTRIBUTING-ART.md) lists them). No music is made with AI.

To The Unknown is not affiliated with the Unknown Horizons project; please report problems
here, not to them: <https://github.com/anaisoob/to-the-unknown/issues>.
