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
