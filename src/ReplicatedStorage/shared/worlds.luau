--[[
	World configuration for universe teleports
	Each world is a separate Roblox Place in the game universe
]]

export type WorldConfig = {
	id: string,
	name: string,
	placeId: number,
	image: string,
	description: string,
	order: number,  -- Display order in menu (lower = first)

	-- Altitude/progress display settings
	baseAltitude: number,    -- Starting studs (shows as 0 in UI)
	maxAltitude: number,     -- Ending studs (shows as max in UI)
	checkpointCount: number, -- Total number of checkpoints
}

local worlds: {[string]: WorldConfig} = {
	hill_climb = {
		id = "hill_climb",
		name = "Snowy World",
		placeId = 80152691411117,
		image = "rbxassetid://107490982672054",  -- Snowy world background
		description = "Race through the snow and climb to the top!",
		order = 1,

		-- Hill Climb altitude settings
		baseAltitude = 113.6,    -- Starting point (shows as 0)
		maxAltitude = 4152,      -- Ending point
		checkpointCount = 8,     -- Final checkpoint triggers win
	},
}

-- Helper to get current world based on PlaceId
local function getCurrentWorld(): WorldConfig?
	local currentPlaceId = game.PlaceId
	for _, world in worlds do
		if world.placeId == currentPlaceId then
			return world
		end
	end
	-- Fallback to hill_climb for Studio testing (PlaceId = 0) or unmatched places
	return worlds.hill_climb
end

-- Helper to get world by id
local function getWorld(worldId: string): WorldConfig?
	return worlds[worldId]
end

-- Helper to get sorted list of worlds (by order)
local function getWorldsList(): {WorldConfig}
	local list = {}
	for _, world in worlds do
		table.insert(list, world)
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	return list
end

-- The spawn/starting world
local STARTING_WORLD_ID = "hill_climb"

return {
	worlds = worlds,
	getCurrentWorld = getCurrentWorld,
	getWorld = getWorld,
	getWorldsList = getWorldsList,
	STARTING_WORLD_ID = STARTING_WORLD_ID,
}
