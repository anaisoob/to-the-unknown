# The proof of the AI against the fork

Reading says "same"; this shows it. A saved game of the port is loaded by the port and built up
in the fork (headless, no FIFE: the fork's own game test session), and both work out the same
things from it:

    audit/proof/run.sh ../notes/ai-games/proof/*.json       # absolute or relative paths, about a minute

Compared: every island's value and its division into village and production land; the village plan
made anew (sections, roads, tents in order, services, which tents they serve); the coast, the
collectors' area, free squares, the road planner's costs, the road to the twelve best spots of each
kind; every spot and value of 18 kinds of buildings; farms (spots, raw options, values), unused
fields; what each chain needs, reserves (from no quotas), costs, and whether it needs more.
Random samples are off on both sides. Saves: Easy only (Standard and Hard are the port's own),
and from 7692b1d on (the land must be in the save).

- `port.gd` the port's half (put into a copy of the project), `fork.py` the fork's, `compare.py`.
- `patch.py` changes the copy: no random samples, and the differences kept on purpose (below) as in
  the fork, so that others show. `PROOF_KNOWN=1 run.sh` leaves them as they are in the port.
- `forkgame.py MAP SEED MINUTES [AIS]`: a whole game of the fork's AI (90 minutes in 75 s), to compare
  people and gold with the port's games. The seeds do not give the same game: compare several.

## 2026-11-30: 11 saves (development, seed-6, random 23; 10 to 90 minutes; 17 settlements, 2 of them feeder islands)

With the differences below corrected in the copy everything compared is equal, in every save (83974 spots of buildings with their values, 2612 roads).

Found, and fixed the same day (user: yes; the port need not be 1:1, bugs and illogical things are
fixed at once) except:
- 2: Easy as the fork; Standard and Hard count the settlement's fishermen;
- 9: doubles, but the right count; 11 and 12: kept as in the port (no ship comes to a lake).

"Port" below is the port before.

| # | Difference | Fork | Port |
|---|---|---|---|
| 1 | AI players' taxes (EasySettings.tax_multiplier) | x 1.5 | x 1: the AI is always poor |
| 2 | Cost of a fisherman (AIPlayer.fishers is always empty: a fork bug) | as if it were the only one | counts the settlement's fishermen, so potatoes instead |
| 3 | A deposit partly in reach (Island.assign_settlement) | belongs to the settlement as a whole | only its tiles in reach: no pit possible |
| 4 | Ground 2 (shallow to deep water) | no water for ships | ships sail there |
| 5 | Fish are 2 x 2 tiles | yes | the AI counts 1 x 1 |
| 6 | Salt ponds (CoastalProducer) | by the open sea only | also at a lake |
| 7 | Where a road is better not near the plan's edge (path nodes) | beaches are not walked on | are |
| 8 | Roads in LandManager.coords_usable | not usable | usable |
| 9 | Place of the services in the village: middle of the tents | divides by one less, doubles | by the count, 32 bit floats |
| 10 | Blocks of tents equally far | by their places | any order |
| 11 | Tower, signal fire | lakes are water too | only the sea |
| 12 | The map's edge | at least -10, one tile less right and bottom | one tile more |
| - | Farms: the production plan counts for the alignment; 10 options instead of 100 | no; 100 | known, on purpose (ai.tsv) |

Number 1 is not the AI's code but decides its games (development, Easy, people after 90 minutes; the
seeds of the fork and the port are not the same games):

| | seeds | people |
|---|---|---|
| fork | 1-6 | 435 347 368 426 402 334 |
| port as it is (7692b1d) | 1-3 | 324 107 101 |
| port, only 1 corrected | 1-3 | 481 493 380 |
| port, 1 and 2 | 1-3 | 478 454 393 |
| port, 1 to 12 | 1-3 | 465 309 526 |

After the fixes (`audit/games/run.sh tax`; people, before -> after): development Easy 324 107 101 -> 465
405 526; seed-6 Easy, 60 min 272 -> 359 (fork, seeds 6-8: 280 310 326); random 23 Easy (3 AIs) 546 ->
996, Hard 1252 -> 1398; seed-6 Hard, seeds 6-8: 272 492 514 -> 547 296 639. Standard with an idle player
(development): 60 (slowed down on purpose).

Not proven: goals in order and their execution, the chains of feeder islands, trade, ships and combat.
