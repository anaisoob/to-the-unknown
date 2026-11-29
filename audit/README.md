# What of the fork is in the port

Made by `audit.py report`; the lists are the `.tsv` files here, `audit.py` says how to use them.

## ai: 472 of 1170 reviewed (40 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 331 | 49 | 4 | 88 | 698 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| ai/aiplayer/__init__.py | 32 | 32 |  |
| ai/aiplayer/areabuilder.py | 24 | 0 |  |
| ai/aiplayer/basicbuilder.py | 9 | 0 |  |
| ai/aiplayer/behavior/__init__.py | 12 | 0 |  |
| ai/aiplayer/behavior/behaviorcomponents.py | 72 | 0 |  |
| ai/aiplayer/behavior/diplomacysettings.py | 4 | 0 |  |
| ai/aiplayer/behavior/movecallbacks.py | 3 | 0 |  |
| ai/aiplayer/behavior/profile.py | 11 | 0 |  |
| ai/aiplayer/building/__init__.py | 23 | 0 |  |
| ai/aiplayer/building/boatbuilder.py | 5 | 0 |  |
| ai/aiplayer/building/brickyard.py | 4 | 0 |  |
| ai/aiplayer/building/cannonfoundry.py | 4 | 0 |  |
| ai/aiplayer/building/charcoalburner.py | 4 | 0 |  |
| ai/aiplayer/building/claydeposit.py | 2 | 0 |  |
| ai/aiplayer/building/claypit.py | 5 | 0 |  |
| ai/aiplayer/building/distillery.py | 4 | 0 |  |
| ai/aiplayer/building/doctor.py | 7 | 0 |  |
| ai/aiplayer/building/fakeresourcedeposit.py | 8 | 0 |  |
| ai/aiplayer/building/farm.py | 24 | 0 |  |
| ai/aiplayer/building/field.py | 5 | 0 |  |
| ai/aiplayer/building/firestation.py | 7 | 0 |  |
| ai/aiplayer/building/fishdeposit.py | 4 | 0 |  |
| ai/aiplayer/building/fisher.py | 13 | 0 |  |
| ai/aiplayer/building/irondeposit.py | 2 | 0 |  |
| ai/aiplayer/building/ironmine.py | 5 | 0 |  |
| ai/aiplayer/building/lumberjack.py | 8 | 0 |  |
| ai/aiplayer/building/saltponds.py | 4 | 0 |  |
| ai/aiplayer/building/signalfire.py | 7 | 0 |  |
| ai/aiplayer/building/smeltery.py | 4 | 0 |  |
| ai/aiplayer/building/stonedeposit.py | 2 | 0 |  |
| ai/aiplayer/building/stonemason.py | 4 | 0 |  |
| ai/aiplayer/building/stonepit.py | 5 | 0 |  |
| ai/aiplayer/building/tobacconist.py | 4 | 0 |  |
| ai/aiplayer/building/toolmaker.py | 4 | 0 |  |
| ai/aiplayer/building/tower.py | 8 | 0 |  |
| ai/aiplayer/building/tree.py | 3 | 0 |  |
| ai/aiplayer/building/villagebuilding.py | 8 | 0 |  |
| ai/aiplayer/building/weaver.py | 4 | 0 |  |
| ai/aiplayer/buildingevaluator.py | 14 | 0 |  |
| ai/aiplayer/combat/combatmanager.py | 44 | 0 |  |
| ai/aiplayer/combat/fleet.py | 19 | 0 |  |
| ai/aiplayer/combat/unitmanager.py | 31 | 0 |  |
| ai/aiplayer/constants.py | 6 | 6 |  |
| ai/aiplayer/goal/__init__.py | 10 | 10 |  |
| ai/aiplayer/goal/boatbuilder.py | 3 | 3 |  |
| ai/aiplayer/goal/combatship.py | 6 | 6 |  |
| ai/aiplayer/goal/depositcoverage.py | 11 | 11 | 1 |
| ai/aiplayer/goal/doctor.py | 5 | 5 |  |
| ai/aiplayer/goal/donothing.py | 5 | 5 |  |
| ai/aiplayer/goal/enlargecollectorarea.py | 7 | 5 |  |
| ai/aiplayer/goal/feederchaingoal.py | 20 | 20 |  |
| ai/aiplayer/goal/firestation.py | 5 | 5 |  |
| ai/aiplayer/goal/foundfeederisland.py | 5 | 5 |  |
| ai/aiplayer/goal/improvecollectorcoverage.py | 8 | 8 | 2 |
| ai/aiplayer/goal/productionchaingoal.py | 36 | 36 |  |
| ai/aiplayer/goal/settlementgoal.py | 4 | 4 |  |
| ai/aiplayer/goal/signalfire.py | 3 | 3 |  |
| ai/aiplayer/goal/storagespace.py | 4 | 4 |  |
| ai/aiplayer/goal/tent.py | 3 | 3 |  |
| ai/aiplayer/goal/tower.py | 6 | 6 |  |
| ai/aiplayer/goal/tradingship.py | 3 | 3 |  |
| ai/aiplayer/internationaltrademanager.py | 4 | 4 |  |
| ai/aiplayer/landmanager.py | 18 | 18 | 1 |
| ai/aiplayer/mission/__init__.py | 19 | 0 |  |
| ai/aiplayer/mission/domestictrade.py | 10 | 0 |  |
| ai/aiplayer/mission/foundsettlement.py | 10 | 0 |  |
| ai/aiplayer/mission/internationaltrade.py | 14 | 0 |  |
| ai/aiplayer/mission/preparefoundationship.py | 10 | 0 |  |
| ai/aiplayer/mission/specialdomestictrade.py | 11 | 0 |  |
| ai/aiplayer/navyplanner.py | 23 | 23 |  |
| ai/aiplayer/personality/default.py | 64 | 64 |  |
| ai/aiplayer/personality/other.py | 1 | 1 |  |
| ai/aiplayer/personalitymanager.py | 7 | 7 |  |
| ai/aiplayer/productionbuilder.py | 27 | 0 |  |
| ai/aiplayer/productionchain.py | 34 | 32 |  |
| ai/aiplayer/resourcemanager.py | 44 | 42 |  |
| ai/aiplayer/roadplanner.py | 1 | 1 |  |
| ai/aiplayer/settlementfounder.py | 14 | 14 |  |
| ai/aiplayer/settlementmanager.py | 26 | 26 |  |
| ai/aiplayer/specialdomestictrademanager.py | 5 | 5 |  |
| ai/aiplayer/strategy/condition.py | 19 | 0 |  |
| ai/aiplayer/strategy/mission/__init__.py | 18 | 0 |  |
| ai/aiplayer/strategy/mission/chaseshipsandattack.py | 14 | 0 |  |
| ai/aiplayer/strategy/mission/pirateroutine.py | 12 | 0 |  |
| ai/aiplayer/strategy/mission/scouting.py | 10 | 0 |  |
| ai/aiplayer/strategy/mission/surpriseattack.py | 12 | 0 |  |
| ai/aiplayer/strategy/strategymanager.py | 26 | 0 |  |
| ai/aiplayer/trademanager.py | 27 | 27 |  |
| ai/aiplayer/unitbuilder.py | 8 | 8 |  |
| ai/aiplayer/villagebuilder.py | 25 | 20 |  |
| ai/generic.py | 8 | 0 |  |
| ai/pirate.py | 16 | 0 |  |
| ai/trader.py | 17 | 0 |  |

### Missing

- `ai/aiplayer/goal/depositcoverage.py` DepositCoverageGoal._improve_deposit_coverage: tiles off the island count as aligned in the port; the fork skips them
- `ai/aiplayer/goal/improvecollectorcoverage.py` ImproveCollectorCoverageGoal._build_extra_road_connection: a mine: the fork takes its loading area, the port its whole rectangle
- `ai/aiplayer/goal/improvecollectorcoverage.py` ImproveCollectorCoverageGoal._build_extra_storage: a mine: the fork takes its loading area, the port its whole rectangle
- `ai/aiplayer/landmanager.py` LandManager.refresh_resource_deposits: an empty deposit still counts in have_deposit and _free_deposits (the fork leaves out those with nothing in them)

### Different on purpose

- `ai/aiplayer/__init__.py` AIPlayer.refresh_ships: looked at every tick, not when a ship is added; NoneStance and the navy update as there
- `ai/aiplayer/__init__.py` AIPlayer.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/__init__.py` AIPlayer._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/__init__.py` AIPlayer.finish_loading: saved as JSON, not in the SQLite tables
- `ai/aiplayer/__init__.py` AIPlayer.tick: also ends trade with enemies and pulls idle warships back from shore guns (user, 2026-11-29); dead fleets are removed when the ship sinks
- `ai/aiplayer/__init__.py` AIPlayer.handle_settlements: Standard and Hard adjust the goals (difficulty.gd); Easy the same
- `ai/aiplayer/__init__.py` AIPlayer.add_building: the buildings are looked up, no lists are kept
- `ai/aiplayer/__init__.py` AIPlayer.count_buildings: the buildings are looked up, no lists are kept
- `ai/aiplayer/__init__.py` AIPlayer.notify_mine_empty: torn a tick later, the mine is being worked on
- `ai/aiplayer/internationaltrademanager.py` InternationalTradeManager._add_route: no routes to enemies (user, 2026-11-29)
- `ai/aiplayer/landmanager.py` LandManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager._get_coastline: made again when buildings change; the fork keeps the first list. Looks harmless, to be proven
- `ai/aiplayer/personality/default.py` DefaultPersonality.FarmEvaluator.(constants): max_options 10 instead of 100 (speed)
- `ai/aiplayer/personality/other.py` OtherPersonality.LandManager.(constants): written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.(constants): written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.__init__: written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager.prepare_personalities_list: written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/productionchain.py` ProductionChainSubtreeChoice.(constants): only get-together; the square, pavilion and school go through village_building_missing
- `ai/aiplayer/productionchain.py` ProductionChainSubtreeChoice.assign_identifier: eggs have their own name (the chicken run)
- `ai/aiplayer/productionchain.py` ProductionChainSubtreeChoice.build: Standard and Hard: butcheries only for the MeatGoal, potatoes and chickens mixed; Easy the same
- `ai/aiplayer/productionchain.py` ProductionChainSubtreeChoice.reserve: Standard and Hard: the meat first; Easy the same
- `ai/aiplayer/productionchain.py` ProductionChainSubtree.assign_identifier: eggs have their own name (the chicken run)
- `ai/aiplayer/resourcemanager.py` ResourceManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` ResourceManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` ResourceManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` ResourceManager.manager_buysell: never sells the last 4 cannons (user, 2026-11-28); Hard buys materials to expand
- `ai/aiplayer/resourcemanager.py` SingleResourceManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` SingleResourceManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` SingleResourceManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/resourcemanager.py` SimpleProductionChainSubtreeChoice.assign_identifier: eggs have their own name (the chicken run)
- `ai/aiplayer/resourcemanager.py` SimpleProductionChainSubtree.assign_identifier: eggs have their own name (the chicken run)
- `ai/aiplayer/settlementmanager.py` SettlementManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/settlementmanager.py` SettlementManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/settlementmanager.py` SettlementManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/settlementmanager.py` SettlementManager._set_taxes_and_permissions: Standard may hold upgrades back (difficulty.may_upgrade)
- `ai/aiplayer/settlementmanager.py` SettlementManager.add_building: the buildings are looked up
- `ai/aiplayer/trademanager.py` TradeManager.save: saved as JSON, not in the SQLite tables; the ships under way too
- `ai/aiplayer/trademanager.py` TradeManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` TradeManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager.save: saved as JSON, not in the SQLite tables; the ships under way too
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/unitbuilder.py` UnitBuilder._ship_built: the new ship is found at the next tick
- `ai/aiplayer/villagebuilder.py` VillageBuilder.build_tent: Standard and Hard: a new section begins with its main square (user, 2026-11-29); Easy the same
