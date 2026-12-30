# Technology

What this game uses, which problem each part solved, and where to look. The code excerpts are copied from this repo. Interface paths (`gui/...`) are in `src/StarterPlayerScripts/client/gui.init`, `Kars/` and `shared/` in `src/ReplicatedStorage`, `Providers/` in `src/ServerScriptService/server`.

## React Lua

[react-lua](https://github.com/jsdotlua/react-lua) is React 17 for Luau. All menus and the driving HUD are built with it: 43 modules with about 13,400 lines in `gui`.

**Structure.** `gui/app.luau` is the root. Three context providers wrap it, and each answers one question for the whole tree: is the player dead, is the player driving, which menu is open. A component asks with a hook (`gui/react-hooks/useDead.luau`, `useDriving.luau`, `useMenu.luau`) and does not care where the answer comes from. The value of the menu context is memoized, so that consumers only render when the menu really changes:

```lua
	local contextValue = React.useMemo(function()
		return {menu = menu, setMenu = setMenu}
	end, {menu} :: {any})
```

**Listeners that go away.** A provider listens to the character, and the character is replaced at every respawn. `gui/context/drivingProvider.luau` keeps two lists of connections: one for the life of the component, one that is emptied with each new character. The effect returns a function that clears both.

**Motion without renders.** `gui/react-hooks/useMotion.luau` connects [ripple](https://github.com/littensy/ripple) springs to a React binding. The spring moves in every frame, and the binding writes the value straight to the property. The component does not render again:

```lua
	local binding, setValue = React.useBinding(initialValue)
	
	React.useEffect(function()
		local connection = Runs.Heartbeat:Connect(function(dt)
			local value = motion:step(dt)
			
			if value ~= binding:getValue() then setValue(value) end
		end)
		
		return function() connection:Disconnect() end
	end, {})
```

A button then only says `sizeMotion:spring(upscale, ripple.config.spring.wobbly)` (`gui/components/style-button.luau`).

**Strokes that scale.** Roblox gives a UIStroke a width in pixels, which looks fat on a phone. `gui/components/uistrokescale.luau` measures its parent through a ref and works out the width from its size.

**Stories.** The files in `gui/stories` show a single component in a preview plugin, without starting the game. `globals.editorSafe` keeps code that needs a player from running there.

**Limits.** The menu files are too long: `menuApp` and `timerewards` have about 1,900 lines each. The height label sets state ten times a second, where a binding would do. Every `useMotion` has its own Heartbeat connection, also when nothing moves.

## Kart physics with constraints

The karts are physical models: motors turn the wheels, springs carry the chassis, a rack steers. `Kars/Scripts/Controller.luau` sets their targets in every step. All values come from attributes on the kart, so a new kart is a model with other numbers. The base is Roblox's open-source vehicle sample.

**Mobile.** Reading attributes and casting rays in every step costs time on phones. The controller copies inputs and settings into tables and updates them through signals. It looks for the ground only in every third step, and changes the wheel friction only when it is a different value:

```lua
		-- Only update PhysicalProperties if friction actually changed (avoid allocation)
		if self._lastWheelFriction[i] ~= friction then
			self._lastWheelFriction[i] = friction
			wheelPart.CustomPhysicalProperties =
				PhysicalProperties.new(self.wheelParameters.density, friction, self.wheelParameters.elasticity)
		end
```

**Vehicles with tracks.** A kart with the attribute `TrackMode` has no steering rack. The two sides turn at different speeds:

```lua
		local leftMultiplier = math.clamp(1 + steeringInput * self.trackTurnRatio, -1, 1)
		local rightMultiplier = math.clamp(1 - steeringInput * self.trackTurnRatio, -1, 1)
```

`TreadController.luau` moves the visible track: the texture scrolls, and the lower segments follow the slope of the ground with a ray for each one.

**Limits.** `SnowmobileController.luau` (skis, lean) is a separate controller that no kart uses yet, and its lean is worked out but not applied.

## Checkpoints checked by the server

Karts are simulated by the player who drives them, and touch events on the server miss fast karts. The client therefore reports checkpoints, and the server checks them (`Providers/CheckpointProvider.luau`). A checkpoint must exist, be higher than the last one, and not be too far ahead:

```lua
	-- Allow skipping up to 5 checkpoints (touch detection isn't 100% reliable)
	if checkpointNum - currentStage > 5 then
```

The finish and the smaller nodes between checkpoints are also checked by distance, with room for network delay (`Components/node.luau`).

**Limits.** Checkpoints are not checked by distance, so a modified client could walk up in steps of five. The debug remote for the next checkpoint has no permission check, unlike the other debug remotes. Both have to be closed.

## ProfileStore

[ProfileStore](https://github.com/MadStudioRoblox/ProfileStore) keeps the saves and locks a profile to one server. This matters here because every world is planned as its own place, and a teleport changes the server. `Providers/DataService.luau` is the only module that touches profiles. It copies the values a client may see to player attributes, and only the ones that changed:

```lua
function Provider.addRevive(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.revives += amount
	replicateKeys(player, {"revives"})
	return true
end
```

## Axis providers

[Axis](https://github.com/Sleitnick/Axis) starts the server. Each file in `Providers` is one system with two steps: `AxisPrepare` runs for all of them first, then `AxisStarted`. A provider can therefore use the others in its second step without caring about the order. `AxisServer.server.luau` finds the files by itself.

## Purchases

`shared/shopConfig.luau` lists all products and passes with their rewards, and the menu and the server read the same list. `Providers/ProductProvider` looks up the handler for a receipt. If the handler fails or there is an error, the answer is `NotProcessedYet`:

```lua
	local handler = functions[receiptInfo.ProductId]
	local no_errors, success = pcall(handler, player)
	
	if not (no_errors and success) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
```

## Iris

`src/StarterPlayerScripts/client/debug.init.client.luau` draws a debug window with [Iris](https://github.com/SirMallard/Iris): frame time, draw calls, memory by category, and buttons for test commands. It only runs in Studio, and only when `globals.isDebug` is on.
