# What of the fork is in the port

Made by `audit.py report`; the lists are the `.tsv` files here, `audit.py` says how to use them.

## ai: 1170 of 1170 reviewed (100 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 728 | 111 | 30 | 301 | 0 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| ai/aiplayer/__init__.py | 32 | 32 |  |
| ai/aiplayer/areabuilder.py | 24 | 24 | 4 |
| ai/aiplayer/basicbuilder.py | 9 | 9 | 3 |
| ai/aiplayer/behavior/__init__.py | 12 | 12 |  |
| ai/aiplayer/behavior/behaviorcomponents.py | 72 | 72 |  |
| ai/aiplayer/behavior/diplomacysettings.py | 4 | 4 |  |
| ai/aiplayer/behavior/movecallbacks.py | 3 | 3 |  |
| ai/aiplayer/behavior/profile.py | 11 | 11 |  |
| ai/aiplayer/building/__init__.py | 23 | 23 | 1 |
| ai/aiplayer/building/boatbuilder.py | 5 | 5 |  |
| ai/aiplayer/building/brickyard.py | 4 | 4 |  |
| ai/aiplayer/building/cannonfoundry.py | 4 | 4 |  |
| ai/aiplayer/building/charcoalburner.py | 4 | 4 |  |
| ai/aiplayer/building/claydeposit.py | 2 | 2 |  |
| ai/aiplayer/building/claypit.py | 5 | 5 |  |
| ai/aiplayer/building/distillery.py | 4 | 4 |  |
| ai/aiplayer/building/doctor.py | 7 | 7 |  |
| ai/aiplayer/building/fakeresourcedeposit.py | 8 | 8 |  |
| ai/aiplayer/building/farm.py | 24 | 24 | 2 |
| ai/aiplayer/building/field.py | 5 | 5 |  |
| ai/aiplayer/building/firestation.py | 7 | 7 |  |
| ai/aiplayer/building/fishdeposit.py | 4 | 4 |  |
| ai/aiplayer/building/fisher.py | 13 | 13 | 1 |
| ai/aiplayer/building/irondeposit.py | 2 | 2 |  |
| ai/aiplayer/building/ironmine.py | 5 | 5 | 1 |
| ai/aiplayer/building/lumberjack.py | 8 | 8 |  |
| ai/aiplayer/building/saltponds.py | 4 | 4 |  |
| ai/aiplayer/building/signalfire.py | 7 | 7 |  |
| ai/aiplayer/building/smeltery.py | 4 | 4 |  |
| ai/aiplayer/building/stonedeposit.py | 2 | 2 |  |
| ai/aiplayer/building/stonemason.py | 4 | 4 |  |
| ai/aiplayer/building/stonepit.py | 5 | 5 |  |
| ai/aiplayer/building/tobacconist.py | 4 | 4 |  |
| ai/aiplayer/building/toolmaker.py | 4 | 4 |  |
| ai/aiplayer/building/tower.py | 8 | 8 |  |
| ai/aiplayer/building/tree.py | 3 | 3 |  |
| ai/aiplayer/building/villagebuilding.py | 8 | 8 |  |
| ai/aiplayer/building/weaver.py | 4 | 4 |  |
| ai/aiplayer/buildingevaluator.py | 14 | 14 | 2 |
| ai/aiplayer/combat/combatmanager.py | 44 | 44 |  |
| ai/aiplayer/combat/fleet.py | 19 | 19 |  |
| ai/aiplayer/combat/unitmanager.py | 31 | 31 |  |
| ai/aiplayer/constants.py | 6 | 6 |  |
| ai/aiplayer/goal/__init__.py | 10 | 10 |  |
| ai/aiplayer/goal/boatbuilder.py | 3 | 3 |  |
| ai/aiplayer/goal/combatship.py | 6 | 6 |  |
| ai/aiplayer/goal/depositcoverage.py | 11 | 11 | 1 |
| ai/aiplayer/goal/doctor.py | 5 | 5 |  |
| ai/aiplayer/goal/donothing.py | 5 | 5 |  |
| ai/aiplayer/goal/enlargecollectorarea.py | 7 | 7 | 1 |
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
| ai/aiplayer/mission/__init__.py | 19 | 19 | 1 |
| ai/aiplayer/mission/domestictrade.py | 10 | 10 |  |
| ai/aiplayer/mission/foundsettlement.py | 10 | 10 | 1 |
| ai/aiplayer/mission/internationaltrade.py | 14 | 14 |  |
| ai/aiplayer/mission/preparefoundationship.py | 10 | 10 |  |
| ai/aiplayer/mission/specialdomestictrade.py | 11 | 11 |  |
| ai/aiplayer/navyplanner.py | 23 | 23 |  |
| ai/aiplayer/personality/default.py | 64 | 64 |  |
| ai/aiplayer/personality/other.py | 1 | 1 |  |
| ai/aiplayer/personalitymanager.py | 7 | 7 |  |
| ai/aiplayer/productionbuilder.py | 27 | 27 | 5 |
| ai/aiplayer/productionchain.py | 34 | 34 | 2 |
| ai/aiplayer/resourcemanager.py | 44 | 44 | 2 |
| ai/aiplayer/roadplanner.py | 1 | 1 |  |
| ai/aiplayer/settlementfounder.py | 14 | 14 |  |
| ai/aiplayer/settlementmanager.py | 26 | 26 |  |
| ai/aiplayer/specialdomestictrademanager.py | 5 | 5 |  |
| ai/aiplayer/strategy/condition.py | 19 | 19 |  |
| ai/aiplayer/strategy/mission/__init__.py | 18 | 18 |  |
| ai/aiplayer/strategy/mission/chaseshipsandattack.py | 14 | 14 |  |
| ai/aiplayer/strategy/mission/pirateroutine.py | 12 | 12 |  |
| ai/aiplayer/strategy/mission/scouting.py | 10 | 10 |  |
| ai/aiplayer/strategy/mission/surpriseattack.py | 12 | 12 |  |
| ai/aiplayer/strategy/strategymanager.py | 26 | 26 |  |
| ai/aiplayer/trademanager.py | 27 | 27 |  |
| ai/aiplayer/unitbuilder.py | 8 | 8 |  |
| ai/aiplayer/villagebuilder.py | 25 | 25 |  |
| ai/generic.py | 8 | 8 |  |
| ai/pirate.py | 16 | 16 |  |
| ai/trader.py | 17 | 17 |  |

### Missing

- `ai/aiplayer/areabuilder.py` AreaBuilder._get_road_to_builder: a mine: the fork takes its loading area, the port its whole rectangle
- `ai/aiplayer/areabuilder.py` AreaBuilder.build_road: see register_change
- `ai/aiplayer/areabuilder.py` AreaBuilder.register_change: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/areabuilder.py` AreaBuilder.register_change_list: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/basicbuilder.py` BasicBuilder.(constants): the fork turns square buildings at random (not warehouse, fisher, boat builder, mine, salt ponds); the port always builds them at 45
- `ai/aiplayer/basicbuilder.py` BasicBuilder._get_rotation: the fork turns square buildings at random (not warehouse, fisher, boat builder, mine, salt ponds); the port always builds them at 45
- `ai/aiplayer/basicbuilder.py` BasicBuilder.get_loading_area: the mine's loading area is not used
- `ai/aiplayer/building/__init__.py` AbstractBuilding.iter_potential_locations: the brickyard (2x4) and the charcoal burner (2x3) are only tried one way round, the fork tries both
- `ai/aiplayer/building/farm.py` FarmOptionCache.__init__: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/building/farm.py` AbstractFarm._get_option_cache: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/building/fisher.py` FisherEvaluator.create: fish in another shallow water body is not left out
- `ai/aiplayer/building/ironmine.py` AbstractIronMine.iter_potential_locations: the mine's orientation (the mountain's rotation) is not looked at by the AI
- `ai/aiplayer/buildingevaluator.py` BuildingEvaluator._get_alignment_from_outline: the port counts any road on the map, the fork those of the plan (goes with areabuilder.register_change)
- `ai/aiplayer/buildingevaluator.py` BuildingEvaluator._get_alignment: the port counts any road on the map, the fork those of the plan (goes with areabuilder.register_change)
- `ai/aiplayer/goal/depositcoverage.py` DepositCoverageGoal._improve_deposit_coverage: tiles off the island count as aligned in the port; the fork skips them
- `ai/aiplayer/goal/enlargecollectorarea.py` EnlargeCollectorAreaGoal._enlarge_collector_area: see areabuilder.register_change (production roads)
- `ai/aiplayer/goal/improvecollectorcoverage.py` ImproveCollectorCoverageGoal._build_extra_road_connection: a mine: the fork takes its loading area, the port its whole rectangle
- `ai/aiplayer/goal/improvecollectorcoverage.py` ImproveCollectorCoverageGoal._build_extra_storage: a mine: the fork takes its loading area, the port its whole rectangle; and see areabuilder.register_change
- `ai/aiplayer/landmanager.py` LandManager.refresh_resource_deposits: an empty deposit still counts in have_deposit and _free_deposits (the fork leaves out those with nothing in them)
- `ai/aiplayer/mission/__init__.py` ShipMission._move_to_warehouse_area: half a tile off: the fork takes the middle tile, the port the middle of the rectangle; a new warehouse: the fork sails to its corner tile
- `ai/aiplayer/mission/foundsettlement.py` FoundSettlement.find_warehouse_location: the distance to the own warehouses: the fork from the rectangle, the port from its corner
- `ai/aiplayer/productionbuilder.py` ProductionBuilder._load: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.have_deposit: an empty deposit still counts (landmanager.refresh_resource_deposits)
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.get_collector_area: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.register_change: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.register_change_list: MAJOR: roads built in the production area never get into land_manager.roads (only the village's do), so collector area, reachable tiles, farm road strips and their reuse ignore them
- `ai/aiplayer/productionchain.py` ProductionChain._get_chain: the order of the ways to make a good (fork: by the import order, farm before fisher, boat builder ... weaver) is another in KNOWN
- `ai/aiplayer/productionchain.py` ProductionChain.create: the order of the ways to make a good (fork: by the import order, farm before fisher, boat builder ... weaver) is another in KNOWN
- `ai/aiplayer/resourcemanager.py` ResourceManager._get_chain: the order of the ways to make a good (fork: by the import order, farm before fisher, boat builder ... weaver) is another in KNOWN
- `ai/aiplayer/resourcemanager.py` ResourceManager._make_chain: the order of the ways to make a good (fork: by the import order, farm before fisher, boat builder ... weaver) is another in KNOWN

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
- `ai/aiplayer/areabuilder.py` AreaBuilder.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/areabuilder.py` AreaBuilder._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/areabuilder.py` AreaBuilder._road_tile_available: the fork also refuses a tile a unit stands on (not seen as worth it, 2026-11-29)
- `ai/aiplayer/behavior/__init__.py` BehaviorManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/behavior/__init__.py` BehaviorManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/behavior/__init__.py` BehaviorManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/behavior/behaviorcomponents.py` BehaviorRegular.fighting_ships_in_sight: the fork had the power check inverted (user, 2026-11-28)
- `ai/aiplayer/building/farm.py` FarmOptionCache.get_positive_alignment: the fork leaves the production plan out by a mistake; weight 0.001
- `ai/aiplayer/building/farm.py` AbstractFarm.get_evaluators: at most 10 plans looked at, the fork 100 (speed)
- `ai/aiplayer/building/fisher.py` FisherEvaluator.get_expected_production_level: the fork's owner.fishers is never filled; the port counts the standing fishermen
- `ai/aiplayer/combat/combatmanager.py` CombatManager.save: saved as JSON, not in the SQLite tables; the states never change
- `ai/aiplayer/combat/combatmanager.py` CombatManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/combatmanager.py` CombatManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/combatmanager.py` PirateCombatManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/combatmanager.py` PirateCombatManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/fleet.py` Fleet.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/fleet.py` Fleet._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/fleet.py` Fleet.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/unitmanager.py` UnitManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/unitmanager.py` UnitManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/combat/unitmanager.py` UnitManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/internationaltrademanager.py` InternationalTradeManager._add_route: no routes to enemies (user, 2026-11-29)
- `ai/aiplayer/landmanager.py` LandManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/landmanager.py` LandManager._get_coastline: made again when buildings change; the fork keeps the first list. Looks harmless, to be proven
- `ai/aiplayer/mission/domestictrade.py` DomesticTrade.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/domestictrade.py` DomesticTrade.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/domestictrade.py` DomesticTrade._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/foundsettlement.py` FoundSettlement.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/foundsettlement.py` FoundSettlement.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/foundsettlement.py` FoundSettlement._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/internationaltrade.py` InternationalTrade.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/internationaltrade.py` InternationalTrade.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/internationaltrade.py` InternationalTrade._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/internationaltrade.py` InternationalTrade._get_max_sellable_amount: the fork compares the wrong way round and never sells (user, 2026-11-27)
- `ai/aiplayer/mission/preparefoundationship.py` PrepareFoundationShip.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/preparefoundationship.py` PrepareFoundationShip.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/preparefoundationship.py` PrepareFoundationShip._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/specialdomestictrade.py` SpecialDomesticTrade.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/specialdomestictrade.py` SpecialDomesticTrade.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/mission/specialdomestictrade.py` SpecialDomesticTrade._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personality/default.py` DefaultPersonality.FarmEvaluator.(constants): max_options 10 instead of 100 (speed)
- `ai/aiplayer/personality/other.py` OtherPersonality.LandManager.(constants): written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.(constants): written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.__init__: written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/personalitymanager.py` PersonalityManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/personalitymanager.py` PersonalityManager.prepare_personalities_list: written, off until the user decides (RANDOM_PERSONALITY)
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.add_building: the buildings are looked up
- `ai/aiplayer/productionbuilder.py` ProductionBuilder.handle_mine_empty: torn a tick later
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
- `ai/aiplayer/strategy/mission/__init__.py` FleetMission.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/__init__.py` FleetMission.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/__init__.py` FleetMission._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/chaseshipsandattack.py` ChaseShipsAndAttack.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/chaseshipsandattack.py` ChaseShipsAndAttack._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/pirateroutine.py` PirateRoutine.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/pirateroutine.py` PirateRoutine._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/surpriseattack.py` SurpriseAttack.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/mission/surpriseattack.py` SurpriseAttack._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/strategymanager.py` StrategyManager.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/strategymanager.py` StrategyManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/strategymanager.py` StrategyManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/strategy/strategymanager.py` PirateStrategyManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` TradeManager.save: saved as JSON, not in the SQLite tables; the ships under way too
- `ai/aiplayer/trademanager.py` TradeManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` TradeManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager.save: saved as JSON, not in the SQLite tables; the ships under way too
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/trademanager.py` SingleResourceTradeManager.load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/unitbuilder.py` UnitBuilder._ship_built: the new ship is found at the next tick
- `ai/aiplayer/villagebuilder.py` VillageBuilder.save: saved as JSON, not in the SQLite tables
- `ai/aiplayer/villagebuilder.py` VillageBuilder._load: saved as JSON, not in the SQLite tables
- `ai/aiplayer/villagebuilder.py` VillageBuilder.build_tent: Standard and Hard: a new section begins with its main square (user, 2026-11-29); Easy the same
- `ai/pirate.py` Pirate.save: saved as JSON, not in the SQLite tables
- `ai/pirate.py` Pirate._load: saved as JSON, not in the SQLite tables
- `ai/pirate.py` Pirate.finish_loading: saved as JSON, not in the SQLite tables
- `ai/trader.py` Trader.save: saved as JSON, not in the SQLite tables; goes on exactly
- `ai/trader.py` Trader._load: saved as JSON, not in the SQLite tables
- `ai/trader.py` Trader.load_ship_states: saved as JSON, not in the SQLite tables
- `ai/trader.py` Trader.send_ship_random_warehouse: the 12 nearest sea tiles in the circle are tried, the fork asks its route finder for the circle

## command: 0 of 62 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 62 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| command/__init__.py | 11 | 0 |  |
| command/building.py | 9 | 0 |  |
| command/diplomacy.py | 4 | 0 |  |
| command/game.py | 8 | 0 |  |
| command/misc.py | 2 | 0 |  |
| command/production.py | 5 | 0 |  |
| command/sounds.py | 2 | 0 |  |
| command/uioptions.py | 12 | 0 |  |
| command/unit.py | 9 | 0 |  |

## component: 0 of 209 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 209 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| component/__init__.py | 10 | 0 |  |
| component/ambientsoundcomponent.py | 15 | 0 |  |
| component/collectingcomponent.py | 12 | 0 |  |
| component/coloroverlaycomponent.py | 13 | 0 |  |
| component/commandablecomponent.py | 3 | 0 |  |
| component/componentholder.py | 13 | 0 |  |
| component/depositcomponent.py | 5 | 0 |  |
| component/fieldbuilder.py | 7 | 0 |  |
| component/healthcomponent.py | 10 | 0 |  |
| component/inventoryoverlaycomponent.py | 12 | 0 |  |
| component/namedcomponent.py | 14 | 0 |  |
| component/restrictedpickup.py | 3 | 0 |  |
| component/selectablecomponent.py | 30 | 0 |  |
| component/stancecomponent.py | 35 | 0 |  |
| component/storagecomponent.py | 8 | 0 |  |
| component/tradepostcomponent.py | 19 | 0 |  |

## editor: 0 of 50 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 50 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| editor/gui.py | 21 | 0 |  |
| editor/intermediatemap.py | 13 | 0 |  |
| editor/session.py | 9 | 0 |  |
| editor/worldeditor.py | 7 | 0 |  |

## engine: 0 of 111 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 111 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| engine/engine.py | 36 | 0 |  |
| engine/generate_atlases.py | 30 | 0 |  |
| engine/pychan_util.py | 5 | 0 |  |
| engine/settings.py | 12 | 0 |  |
| engine/sound.py | 28 | 0 |  |

## ext: 0 of 63 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 63 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| ext/enum.py | 32 | 0 |  |
| ext/speaklater.py | 31 | 0 |  |

## gui: 0 of 1118 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 1118 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| gui/gui.py | 37 | 0 |  |
| gui/i18n.py | 4 | 0 |  |
| gui/ingamegui.py | 43 | 0 |  |
| gui/keylisteners/ingamekeylistener.py | 5 | 0 |  |
| gui/keylisteners/keyconfig.py | 13 | 0 |  |
| gui/keylisteners/mainlistener.py | 11 | 0 |  |
| gui/modules/aidataselection.py | 7 | 0 |  |
| gui/modules/editorstartmenu.py | 17 | 0 |  |
| gui/modules/help.py | 3 | 0 |  |
| gui/modules/hotkeys_settings.py | 21 | 0 |  |
| gui/modules/ingame.py | 17 | 0 |  |
| gui/modules/loadingscreen.py | 9 | 0 |  |
| gui/modules/multiplayermenu.py | 55 | 0 |  |
| gui/modules/pausemenu.py | 14 | 0 |  |
| gui/modules/playerdataselection.py | 8 | 0 |  |
| gui/modules/quitsession.py | 5 | 0 |  |
| gui/modules/select_savegame.py | 7 | 0 |  |
| gui/modules/settings.py | 27 | 0 |  |
| gui/modules/singleplayermenu.py | 51 | 0 |  |
| gui/mousetools/attackingtool.py | 7 | 0 |  |
| gui/mousetools/buildingtool.py | 52 | 0 |  |
| gui/mousetools/cursortool.py | 21 | 0 |  |
| gui/mousetools/navigationtool.py | 16 | 0 |  |
| gui/mousetools/pipettetool.py | 11 | 0 |  |
| gui/mousetools/selectiontool.py | 16 | 0 |  |
| gui/mousetools/tearingtool.py | 14 | 0 |  |
| gui/mousetools/tilelayingtool.py | 13 | 0 |  |
| gui/style.py | 7 | 0 |  |
| gui/tabs/__init__.py | 1 | 0 |  |
| gui/tabs/barrackstabs.py | 9 | 0 |  |
| gui/tabs/barriertab.py | 2 | 0 |  |
| gui/tabs/boatbuildertabs.py | 25 | 0 |  |
| gui/tabs/buildingtabs.py | 7 | 0 |  |
| gui/tabs/buildrelatedtab.py | 5 | 0 |  |
| gui/tabs/buildtabs.py | 15 | 0 |  |
| gui/tabs/buyselltab.py | 20 | 0 |  |
| gui/tabs/diplomacytab.py | 12 | 0 |  |
| gui/tabs/enemybuildingtabs.py | 5 | 0 |  |
| gui/tabs/inventorytab.py | 6 | 0 |  |
| gui/tabs/mainsquaretabs.py | 27 | 0 |  |
| gui/tabs/overviewtab.py | 11 | 0 |  |
| gui/tabs/productiontabs.py | 20 | 0 |  |
| gui/tabs/residentialtabs.py | 8 | 0 |  |
| gui/tabs/selectmultitab.py | 18 | 0 |  |
| gui/tabs/shiptabs.py | 22 | 0 |  |
| gui/tabs/tabinterface.py | 14 | 0 |  |
| gui/tabs/tabwidget.py | 7 | 0 |  |
| gui/tabs/tradetab.py | 13 | 0 |  |
| gui/translations.py | 2 | 0 |  |
| gui/util.py | 11 | 0 |  |
| gui/widgets/buysellinventory.py | 4 | 0 |  |
| gui/widgets/fpsdisplay.py | 5 | 0 |  |
| gui/widgets/icongroup.py | 10 | 0 |  |
| gui/widgets/imagebutton.py | 18 | 0 |  |
| gui/widgets/imagefillstatusbutton.py | 6 | 0 |  |
| gui/widgets/inventory.py | 7 | 0 |  |
| gui/widgets/logbook.py | 29 | 0 |  |
| gui/widgets/menufooter.py | 2 | 0 |  |
| gui/widgets/messagewidget.py | 16 | 0 |  |
| gui/widgets/minimap.py | 43 | 0 |  |
| gui/widgets/pickbeltwidget.py | 9 | 0 |  |
| gui/widgets/playersoverview.py | 4 | 0 |  |
| gui/widgets/playerssettlements.py | 7 | 0 |  |
| gui/widgets/playersships.py | 6 | 0 |  |
| gui/widgets/productionoverview.py | 12 | 0 |  |
| gui/widgets/progressbar.py | 18 | 0 |  |
| gui/widgets/resourceoverviewbar.py | 39 | 0 |  |
| gui/widgets/routeconfig.py | 29 | 0 |  |
| gui/widgets/statswidget.py | 10 | 0 |  |
| gui/widgets/stepslider.py | 9 | 0 |  |
| gui/widgets/textbox.py | 3 | 0 |  |
| gui/widgets/tooltip.py | 9 | 0 |  |
| gui/widgets/tradehistoryitem.py | 1 | 0 |  |
| gui/widgets/unitoverview.py | 14 | 0 |  |
| gui/windows.py | 37 | 0 |  |

## i18n: 0 of 19 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 19 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| i18n/__init__.py | 10 | 0 |  |
| i18n/objecttranslations.py | 1 | 0 |  |
| i18n/voice.py | 8 | 0 |  |

## messaging: 0 of 53 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 53 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| messaging/message.py | 30 | 0 |  |
| messaging/messagebus.py | 10 | 0 |  |
| messaging/queuingmessagebus.py | 7 | 0 |  |
| messaging/simplemessagebus.py | 6 | 0 |  |

## network: 0 of 192 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 192 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| network/__init__.py | 4 | 0 |  |
| network/common.py | 33 | 0 |  |
| network/connection.py | 11 | 0 |  |
| network/localserver.py | 7 | 0 |  |
| network/networkinterface.py | 46 | 0 |  |
| network/packets/__init__.py | 14 | 0 |  |
| network/packets/client.py | 28 | 0 |  |
| network/packets/server.py | 8 | 0 |  |
| network/server.py | 41 | 0 |  |

## root: 0 of 244 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 244 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| constants.py | 43 | 0 |  |
| entities.py | 9 | 0 |  |
| extscheduler.py | 11 | 0 |  |
| globals.py | 1 | 0 |  |
| main.py | 21 | 0 |  |
| manager.py | 30 | 0 |  |
| mpsession.py | 12 | 0 |  |
| savegamemanager.py | 31 | 0 |  |
| scheduler.py | 18 | 0 |  |
| session.py | 27 | 0 |  |
| spsession.py | 9 | 0 |  |
| timer.py | 10 | 0 |  |
| view.py | 22 | 0 |  |

## scenario: 0 of 85 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 85 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| scenario/actions.py | 14 | 0 |  |
| scenario/conditions.py | 38 | 0 |  |
| scenario/scenarioeventhandler.py | 33 | 0 |  |

## util: 0 of 486 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 486 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| util/__init__.py | 1 | 0 |  |
| util/atlasloading.py | 1 | 0 |  |
| util/buildingindexer.py | 12 | 0 |  |
| util/changelistener.py | 18 | 0 |  |
| util/checkupdates.py | 7 | 0 |  |
| util/cmdlineoptions.py | 8 | 0 |  |
| util/color.py | 8 | 0 |  |
| util/dbreader.py | 6 | 0 |  |
| util/difficultysettings.py | 6 | 0 |  |
| util/inventorychecker.py | 3 | 0 |  |
| util/lastactiveplayersettlementmanager.py | 11 | 0 |  |
| util/living.py | 5 | 0 |  |
| util/loaders/actionsetloader.py | 5 | 0 |  |
| util/loaders/jsondecoder.py | 1 | 0 |  |
| util/loaders/loader.py | 6 | 0 |  |
| util/loaders/ownercolor.py | 1 | 0 |  |
| util/loaders/sqliteanimationloader.py | 7 | 0 |  |
| util/loaders/sqliteatlasloader.py | 5 | 0 |  |
| util/loaders/tilesetloader.py | 4 | 0 |  |
| util/loaders/water.py | 4 | 0 |  |
| util/migratepaths.py | 10 | 0 |  |
| util/pathfinding/pather.py | 35 | 0 |  |
| util/pathfinding/pathfinder.py | 3 | 0 |  |
| util/pathfinding/pathfinding.py | 3 | 0 |  |
| util/pathfinding/pathnodes.py | 12 | 0 |  |
| util/platform.py | 8 | 0 |  |
| util/preloader.py | 3 | 0 |  |
| util/pychananimation.py | 4 | 0 |  |
| util/pychanchildfinder.py | 3 | 0 |  |
| util/python/__init__.py | 5 | 0 |  |
| util/python/callback.py | 7 | 0 |  |
| util/python/decorators.py | 9 | 0 |  |
| util/python/defaultweakkeydictionary.py | 2 | 0 |  |
| util/python/registry.py | 4 | 0 |  |
| util/python/singleton.py | 5 | 0 |  |
| util/python/weaklist.py | 28 | 0 |  |
| util/python/weakmethod.py | 6 | 0 |  |
| util/python/weakmethodlist.py | 7 | 0 |  |
| util/random_map.py | 7 | 0 |  |
| util/savegameaccessor.py | 40 | 0 |  |
| util/savegameupgrader.py | 10 | 0 |  |
| util/shapes/__init__.py | 5 | 0 |  |
| util/shapes/annulus.py | 7 | 0 |  |
| util/shapes/circle.py | 9 | 0 |  |
| util/shapes/distances.py | 15 | 0 |  |
| util/shapes/point.py | 13 | 0 |  |
| util/shapes/radiusshape.py | 2 | 0 |  |
| util/shapes/rect.py | 26 | 0 |  |
| util/startgameoptions.py | 13 | 0 |  |
| util/systemlocale.py | 3 | 0 |  |
| util/tile_orientation.py | 1 | 0 |  |
| util/uhdbaccessor.py | 31 | 0 |  |
| util/worldobject.py | 11 | 0 |  |
| util/yamlcache.py | 8 | 0 |  |
| util/yamlcachestorage.py | 12 | 0 |  |

## world: 0 of 1091 reviewed (0 %)

| same | different | missing | unneeded | todo |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 1091 |

| File | Items | Reviewed | Missing |
|---|---|---|---|
| world/__init__.py | 41 | 0 |  |
| world/buildability/binarycache.py | 11 | 0 |  |
| world/buildability/connectedareacache.py | 6 | 0 |  |
| world/buildability/freeislandcache.py | 4 | 0 |  |
| world/buildability/partialbinarycache.py | 5 | 0 |  |
| world/buildability/potentialroadconnectivitycache.py | 3 | 0 |  |
| world/buildability/settlementcache.py | 3 | 0 |  |
| world/buildability/simplecollectorareacache.py | 3 | 0 |  |
| world/buildability/terraincache.py | 9 | 0 |  |
| world/building/__init__.py | 7 | 0 |  |
| world/building/battery.py | 11 | 0 |  |
| world/building/buildable.py | 32 | 0 |  |
| world/building/building.py | 34 | 0 |  |
| world/building/buildingresourcehandler.py | 8 | 0 |  |
| world/building/nature.py | 17 | 0 |  |
| world/building/path.py | 10 | 0 |  |
| world/building/production.py | 12 | 0 |  |
| world/building/rubble.py | 5 | 0 |  |
| world/building/settler.py | 37 | 0 |  |
| world/building/storages.py | 14 | 0 |  |
| world/building/unitproduction.py | 4 | 0 |  |
| world/building/war.py | 15 | 0 |  |
| world/buildingowner.py | 10 | 0 |  |
| world/combateffects.py | 18 | 0 |  |
| world/concreteobject.py | 13 | 0 |  |
| world/depthshading.py | 7 | 0 |  |
| world/diplomacy.py | 14 | 0 |  |
| world/disaster/__init__.py | 12 | 0 |  |
| world/disaster/blackdeathdisaster.py | 5 | 0 |  |
| world/disaster/buildinginfluencingdisaster.py | 12 | 0 |  |
| world/disaster/disastermanager.py | 8 | 0 |  |
| world/disaster/firedisaster.py | 2 | 0 |  |
| world/grass.py | 4 | 0 |  |
| world/ground.py | 12 | 0 |  |
| world/healthbar.py | 3 | 0 |  |
| world/ingametype.py | 8 | 0 |  |
| world/island.py | 22 | 0 |  |
| world/managers/productionfinishediconmanager.py | 10 | 0 |  |
| world/managers/statusiconmanager.py | 8 | 0 |  |
| world/player.py | 17 | 0 |  |
| world/playerstats.py | 10 | 0 |  |
| world/production/producer.py | 59 | 0 |  |
| world/production/producers.py | 5 | 0 |  |
| world/production/production.py | 44 | 0 |  |
| world/production/productionline.py | 8 | 0 |  |
| world/production/unitproduction.py | 7 | 0 |  |
| world/production/utilization.py | 5 | 0 |  |
| world/providerhandler.py | 3 | 0 |  |
| world/resourcehandler.py | 22 | 0 |  |
| world/seagulls.py | 17 | 0 |  |
| world/settlement.py | 24 | 0 |  |
| world/status.py | 12 | 0 |  |
| world/storage.py | 41 | 0 |  |
| world/traderoute.py | 23 | 0 |  |
| world/units/__init__.py | 5 | 0 |  |
| world/units/animal.py | 33 | 0 |  |
| world/units/collectors/animalcollector.py | 18 | 0 |  |
| world/units/collectors/buildingcollector.py | 33 | 0 |  |
| world/units/collectors/collector.py | 45 | 0 |  |
| world/units/fightingship.py | 7 | 0 |  |
| world/units/groundunit.py | 8 | 0 |  |
| world/units/movingobject.py | 19 | 0 |  |
| world/units/pirateship.py | 2 | 0 |  |
| world/units/ship.py | 46 | 0 |  |
| world/units/unit.py | 19 | 0 |  |
| world/units/weapon.py | 22 | 0 |  |
| world/units/weaponholder.py | 52 | 0 |  |
| world/wakes.py | 15 | 0 |  |
| world/worldutils.py | 11 | 0 |  |
