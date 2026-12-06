# What the interface changes in the simulation (for multiplayer: each becomes a command)

Found while reading the gui beside the fork (2026-12-01). Decision: lockstep as in the fork (every computer runs the simulation, only commands travel). In brackets the fork's command.

**Since 2026-12-02 everything in the table goes through scripts/commands.gd**, chat and game speed too (speed, pause and chat are
carried out at once, not at a tick: no tick comes while paused). The pause menu, the logbook and the quit question pause only a game of
one player (main.suggest_speed, the fork's suggestion=True). With `commands.delay` > 0 an order waits for its tick (run_due before each
tick); the interface gets what it may expect at once and the player is told at the tick if it failed (commands._tell_failed: build,
found, trails, trees, sail, transfer, equip). Still to do with the network: the interface must not show what is not yet done (e.g. the
route window until the tick), `LOCAL` is "player" on every computer, and the lots below.

| What | Where now |
|---|---|
| build a building, trail, tree; fill the range with trees (Build) | main.gd `_unhandled_input`, `_build_paid`, `_finish_road`, `_plant_tree`, `fill_tree_area` |
| found a settlement from a ship and unload it (Build, TransferResource) | main.gd `_unhandled_input` |
| tear down, also an area and what falls outside the range (Tear) | main.gd `_demolish`, `_tear_down`, `_remove_road`, `_abandon` |
| give up what is selected (RemoveUnit, Tear) | selection.gd `remove_selected` |
| sail, attack, stance (Act, Attack, SetStance) | selection.gd `sail`, `attack`; tabs.gd `_stances`, `_multi` |
| declare war by a shift attack, ally, neutral, enemy (AddEnemyPair ...) | main.gd `_unhandled_input`; diplomacy.gd `_show_tab` |
| cannons in and out (EquipWeaponFromInventory, UnequipWeaponToInventory) | tabs.gd `_ship`, `_weapons` |
| cargo to and from a warehouse, buy and sell there, throw it overboard (TransferResource, BuyResource, SellResource) | tabs.gd `_trade`, `_ship` |
| trade route: every change, start, stop (CreateRoute, RouteConfigCommand) | routeconfig.gd |
| trade offers (SetTradeSlot, ClearTradeSlot) | tabs.gd `_buysell` |
| pause a production line (ToggleActive) | tabs.gd `_line` |
| ships: order, pause, cancel, out of the queue (AddProduction, CancelCurrentProduction, RemoveFromQueue) | tabs.gd `_boatbuilder`, `_showcase` |
| taxes, upgrade permission (SetTaxSetting, SetSettlementUpgradePermissions) | tabs.gd `tax_slider`, `_tier` |
| rename a settlement or a ship (RenameObject) | main.gd `rename` |
| chat (Chat) | main.gd `send_chat` |
| game speed and pause (SpeedUpCommand ...): for all | main.gd `set_speed`, pausemenu.gd, logbook.gd, main.gd `_ask_quit` |

A build or trail tile that fails when the command is carried out (Build._notify_aborted): say why, once a tick.

Drawing lots that change the game but use the global or the view's generator (must be the simulation's): main.gd `start_building`
(the first rotation), `_add_object` (the look: `view_rng`, saved, but drawn with the local player's actions).
The local player alone: sim.gd `LOCAL` (messages, `notify`, `owner_of(null)`, `status_of`), main.gd `_own_tile`, `can_build` (owner "player").
