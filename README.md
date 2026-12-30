# KartGame

A Roblox kart game where you drive up a snowy hill climb, saving progress at checkpoints while other players troll you.

<!-- GIF: driving up the hill, a checkpoint, the kart select menu -->

Short paths start in `src/ServerScriptService/server` (`Providers/...`), `src/ReplicatedStorage` (`Kars/...`, `shared/...`) or `src/StarterPlayerScripts/client` (`gui.init/...`).

## Features

- **Interface in React.** Kart select, worlds, shop, spins, trolls, rewards and the driving HUD are components with shared contexts, hooks and a snow theme (`gui.init/gui`).
- **Kart physics from attributes.** Motors, springs and a steering rack, with nitro, damping in the air and tracked vehicles that steer with the speed of their two sides (`Kars/Scripts/Controller.luau`).
- **Karts that get up again.** A flipped or stuck kart is turned back after a moment (`Kars/Scripts/Client/Redresser.luau`).
- **Three inputs, three cameras.** Keyboard, gamepad and touch; chase, interior and fixed camera (`Kars/Scripts/Client`).
- **Checkpoints checked by the server.** The client reports them, the server decides (`Providers/CheckpointProvider.luau`).
- **Saves with a session lock.** ProfileStore, with progress per world (`Providers/DataService.luau`).
- **Server split into providers.** Karts, products, trolls, spins, rewards, leaderboards and teleports are one file each (`AxisServer.server.luau`).
- **Trolls.** Players can push, blow up or scare others, who get the chance to pay it back (`Providers/TrollProvider.luau`, `gui.init/gui/trollback.luau`).

## Built with

| Technology | What it does here | Where |
|---|---|---|
| [react-lua](https://github.com/jsdotlua/react-lua) (React 17 for Roblox) | all menus and the driving HUD | `gui.init/gui` |
| [ripple](https://github.com/littensy/ripple) | springs for buttons and labels | `gui.init/gui/react-hooks/useMotion.luau` |
| [Luau](https://luau.org) | client and server, with types in the shared modules | `src` |
| [ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) | saves with a session lock | `Providers/DataService.luau` |
| [Axis](https://github.com/Sleitnick/Axis) and [RbxUtil](https://github.com/Sleitnick/RbxUtil) | start order of the server, remotes, signals, clean-up | `AxisServer.server.luau`, `shared/network.luau` |
| [CylindricalConstraint](https://create.roblox.com/docs/reference/engine/classes/CylindricalConstraint) and springs | wheels and suspension | `Kars/Scripts/Server/ConstraintUpdater.luau` |
| [OrderedDataStore](https://create.roblox.com/docs/reference/engine/classes/OrderedDataStore) | wins, time and cash boards | `Providers/LeaderboardProvider.luau` |
| [MarketplaceService](https://create.roblox.com/docs/reference/engine/classes/MarketplaceService) | products and passes from one list | `Providers/ProductProvider/init.luau` |
| [Iris](https://github.com/SirMallard/Iris) | debug window in Studio | `debug.init.client.luau` |
| [Argon](https://argon.wiki) | syncs the files into Studio | `default.project.json` |

[docs/TECHNOLOGY.md](docs/TECHNOLOGY.md) shows how each part is used, with code.

## Work shown here

In git from January 7 to February 12, 2026; the first commit brings in an existing project. Without the libraries: 161 Luau files with about 29,600 lines (counted on December 31, 2026).

| Work | In the history | Open first |
|---|---|---|
| Loading screen, checkpoints by distance | January 7 | `src/ReplicatedFirst/LoadingScreen.client.luau` |
| Purchase prompts with limits | January 7 to 8 | `src/StarterPlayerScripts/client/nitro.client.luau` |
| Snowmobile and tread controllers | January 25 | `Kars/Scripts/TreadController.luau` |
| Winter theme for all menus | January 26 | `gui.init/gui/components/snowTheme.luau` |
| Menus rebuilt: worlds, shop, trolls, rewards | January 29 | `gui.init/gui/menu/worlds.luau` |
| VIP doors, menus for phones | January 29 | `src/StarterPlayerScripts/client/vip_doors.client.luau` |
| Timed rewards and spin wheel | January 30 | `gui.init/gui/menu/spins.luau` |

## Running it

Run `aftman install`, then `argon serve --port 8000`, and connect the Argon plugin in Studio.
The map, the kart models, some interface objects and the React packages behind `ReactLua` are in the place file, so `src/` alone is not a playable build.

## Credits

- Kart physics in `src/ReplicatedStorage/Kars` adapted from Roblox's open-source vehicle sample; the snowmobile and tread controllers were added in this repo
- React Lua by Roblox, maintained by jsdotlua, MIT
- ProfileStore by loleris
- Iris by Michael_48 and SirMallard, MIT
- TopbarPlus by ForeverHD
- Axis, Component, Net, Observers, Signal, Symbol and Trove by Stephen Leitnick, MIT; Signal is based on GoodSignal by stravant, MIT
- Promise by evaera, MIT
- t by osyrisrblx, MIT
- ripple by littensy, MIT

All rights reserved. The libraries above keep their own licences.
