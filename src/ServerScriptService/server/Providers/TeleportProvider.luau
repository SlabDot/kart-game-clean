local rs = game:GetService('ReplicatedStorage').shared
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local TeleportService = game:GetService('TeleportService')
local net = require(rs.network)
local worldsConfig = require(rs.worlds)

local DataService = require('./DataService')

local Provider = {}

-- Teleport options for better UX
local TELEPORT_OPTIONS = Instance.new("TeleportOptions")
TELEPORT_OPTIONS.ShouldReserveServer = false

-- Track players currently teleporting to prevent double teleports
local teleportingPlayers: {[Player]: boolean} = {}

function Provider:AxisPrepare()

end

function Provider:AxisStarted()
	-- Auto-redirect players who join a world they haven't unlocked
	-- DISABLED FOR NOW
	do end -- skip redirect
	--[[
	local currentWorld = worldsConfig.getCurrentWorld()
	local startingWorldId = worldsConfig.STARTING_WORLD_ID

	-- Only check if not in starting world and not in Studio
	if currentWorld and currentWorld.id ~= startingWorldId and not RunService:IsStudio() then
		local function checkAndRedirectPlayer(player: Player)
			-- Wait for profile to load
			local timeout = 10
			local elapsed = 0
			while not DataService.hasProfile(player) and elapsed < timeout do
				task.wait(0.1)
				elapsed = elapsed + 0.1
			end

			if not DataService.hasProfile(player) then
				warn(`[Teleport]: Timeout waiting for {player.Name}'s profile`)
				return
			end

			-- Check if player has this world unlocked
			if not DataService.isWorldUnlocked(player, currentWorld.id) then
		
				local startingWorld = worldsConfig.getWorld(startingWorldId)
				if not startingWorld then return end

				-- Prepare and teleport
				local prepared = DataService.prepareForTeleport(player)
				if prepared then
					task.wait(0.1)
					pcall(function()
						TeleportService:TeleportAsync(startingWorld.placeId, {player}, TELEPORT_OPTIONS)
					end)
				end
			end
		end

		-- Check existing players
		for _, player in Players:GetPlayers() do
			task.spawn(checkAndRedirectPlayer, player)
		end

		-- Check new players
		Players.PlayerAdded:Connect(function(player)
			task.spawn(checkAndRedirectPlayer, player)
		end)
	end
	]]

	net.world_teleport.OnServerEvent:Connect(function(player: Player, worldId: string)
		-- Prevent double teleports
		if teleportingPlayers[player] then return end

		-- Validate world exists
		local world = worldsConfig.getWorld(worldId)
		if not world then
			warn(`[Teleport]: Invalid world ID: {worldId}`)
			return
		end

		-- Don't teleport if already in this world
		local currentWorld = worldsConfig.getCurrentWorld()
		if currentWorld and currentWorld.id == worldId then
			warn(`[Teleport]: Player {player.Name} already in world {worldId}`)
			return
		end

		-- Check if player has data loaded
		if not DataService.hasProfile(player) then
			warn(`[Teleport]: Player {player.Name} has no profile loaded`)
			return
		end

		-- Mark player as teleporting
		teleportingPlayers[player] = true

	
		-- Reset completed status AND checkpoint progress for the target world (start fresh)
		DataService.resetWorldCompleted(player, worldId)
		DataService.setWorldStage(player, 0, worldId)
		DataService.setWorldCheckpointNode(player, 0, worldId)
	
		-- Destroy player's kart before teleport
		local player_car = workspace:FindFirstChild("kart_" .. player.Name)
		if player_car then
			player_car:Destroy()
		end

		-- Teleport the player (ProfileStore releases session automatically via PlayerRemoving)
		if RunService:IsStudio() then
			-- Studio mode - skip actual teleport
		else
			local success, err = pcall(function()
				TeleportService:TeleportAsync(world.placeId, {player}, TELEPORT_OPTIONS)
			end)

			if not success then
				warn(`[Teleport]: Failed to teleport {player.Name}: {err}`)
			end
		end
	end)

	-- Handle "Next World" button from win screen
	net.go_to_next_world.OnServerEvent:Connect(function(player: Player, worldId: string)
		-- Prevent double teleports
		if teleportingPlayers[player] then return end

		-- Validate world exists
		local world = worldsConfig.getWorld(worldId)
		if not world then
			warn(`[Teleport]: Invalid next world ID: {worldId}`)
			return
		end

		-- Check if world is unlocked for player
		if not DataService.isWorldUnlocked(player, worldId) then
			warn(`[Teleport]: Player {player.Name} hasn't unlocked world {worldId}`)
			return
		end

		-- Check if player has data loaded
		if not DataService.hasProfile(player) then
			warn(`[Teleport]: Player {player.Name} has no profile loaded`)
			return
		end

		-- Mark player as teleporting
		teleportingPlayers[player] = true

	
		-- Only reset completed status (keep checkpoint progress - they earned it by winning)
		DataService.resetWorldCompleted(player, worldId)
	
		-- Destroy player's kart before teleport
		local player_car = workspace:FindFirstChild("kart_" .. player.Name)
		if player_car then
			player_car:Destroy()
		end

		-- Teleport the player (ProfileStore releases session automatically via PlayerRemoving)
		if RunService:IsStudio() then
			-- Studio mode - skip actual teleport
		else
			local success, err = pcall(function()
				TeleportService:TeleportAsync(world.placeId, {player}, TELEPORT_OPTIONS)
			end)

			if not success then
				warn(`[Teleport]: Failed to teleport {player.Name}: {err}`)
			end
		end
	end)

	-- Handle teleport failures (player returns to this place)
	TeleportService.TeleportInitFailed:Connect(function(player, result, errorMessage)
		warn(`[Teleport]: Teleport failed for {player.Name}: {result} - {errorMessage}`)
		-- Clear teleporting flag so player can retry
		teleportingPlayers[player] = nil
	end)

	-- Clean up when player leaves
	Players.PlayerRemoving:Connect(function(player)
		teleportingPlayers[player] = nil
	end)
end

return Provider
