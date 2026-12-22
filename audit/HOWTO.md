# How to check that everything of the fork is in the port

Go through the fork step by step and write down what was checked and in which state it is.
The audit entries record the comparison made on their review dates. Game changes made
after those dates may have changed the port further (see CHANGELOG.md). Order: **the AI first, then all the rest that is ported, then multiplayer, the map
editor last**.

`README.md` (made by `audit.py report`) is the state; the `.tsv` files are the lists, one a part.

| Part (folder of `horizons/`) | Functions in the fork | When |
|---|---|---|
| ai | 1048 | read once (2026-11-29): fix what is missing, then prove |
| world (buildings, units, production) | 1021 | after the AI, first |
| component 187, command 61, messaging 29, scenario 83 | 360 | with world (scenarios: not ported yet) |
| gui | 1053 | after world |
| engine 129, util 483, root 203, ext 64, i18n 15 | 894 | last; much of it is FIFE or Python |
| network | 175 | with multiplayer |
| editor | 46 | last of all |

(The lists also hold the constants of classes and modules, so they have more lines.)

## For each part

1. `python3 -I audit/audit.py scan PART`: new or changed code of the fork becomes `todo`.
2. `audit.py todo PART [FILE]`; read the fork's function AND the port's beside each other, in the
   code, never from plans or notes (they were wrong twice). Look for: what it does in which order,
   constants, ties of sorts and the order of lists, conditions on owner and tier, saving, and above
   all what it writes for OTHERS (the biggest find was a side effect: register_change adds to
   land_manager.roads).
3. `audit.py set FILE NAME STATE PLACE NOTE`, or a short script with `audit.load` / `audit.save` for
   many. `same` only if both were read. `different` needs the reason, `missing` what is missing.
4. `audit.py check`, `audit.py report`, commit.
5. The missing ones as a short table with a recommendation; fix what is decided. After a
   fix: the state to `same`, games (below), commit, export, notes.
6. The proof for what matters: the same input through the fork and the port, the results compared
   (fork: `.venv-container`, headless; port: `--headless --script` or a `cmdline.gd` option). For the
   AI: village plan, LandManager._divide, island values, building options and their values, the
   chains' costs. Reading misses things: "same" here means read, not proven, and part of the AI's
   list was marked a whole file at a time.

## AI games

`audit/games/run.sh NAME` (25 minutes), `python3 -I audit/games/people.py notes/ai-games`. Results so
far in `notes/ai-games` (local, not in git) (M_old = before the fixes of 2026-11-29, M_new = with 1-6, a, b, c).
One game says little (seed-6 Hard: 277 to 475 people by the seed alone): compare the same seeds.
At most two headless games at once. Saves to load in tests: `notes/saves` (bench.json: Hard, 75
min; c2.json: chickens; a2.json: old).

## The proof of the AI

`audit/proof/README.md`: `audit/proof/run.sh SAVES`, what was found 2026-11-30, whole games of the fork.

## To confirm (2026-12-01)

The parts world, component, command, messaging and the first half of gui were marked file by file: the fork's files
were read whole, the port's side beside them only where something looked different. Those rows carry the note "not yet
confirmed function by function". Confirm each: read both, then take the note away (or set another state).
Done for the 1192 rows on 2026-12-01; 626 more (never noted, or constants pair.py did not show) got the note after it. For the next ones use it from the start:
`unconfirmed.py [PART]` lists them, `pair.py FILE` prints the fork's function with the port's (the row's place) below.
A row's text after "draft:" is a first guess, not a confirmation.
