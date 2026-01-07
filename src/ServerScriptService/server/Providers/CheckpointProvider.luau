--[[
	CheckpointProvider.luau

	Centralized checkpoint system that handles ALL checkpoints in workspace.Checkpoints

	Features:
	- Detects when player touches any checkpoint
	- Saves their progress (only if it's a NEW higher checkpoint)
	- Triggers particle/sound effects ONCE per checkpoint per player
	- Fires client event for UI notification
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local shared = ReplicatedStorage:WaitForChild("shared")
local network = require(shared:WaitForChild("network"))
local auth = require(script.Parent:WaitForChild("AuthProvider"))
local nodes = require(script.Parent.Parent:WaitForChild("Components"):WaitForChild("node"))
local BadgeService = require(script.Parent:WaitForChild("BadgeService"))
local worldsConfig = require(shared:WaitForChild("worlds"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local LeaderstatsService = require(script.Parent:WaitForChild("LeaderstatsService"))

local Provider = {}

-- Helper to unsit player from kart before teleporting
local function unsitFromKart(player: Player)
	local character = player.Character
	if not character then return end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		humanoid.Sit = false
		humanoid.Jump = true
		task.wait(0.1)
	end

	local kart = workspace:FindFirstChild("kart_" .. player.Name)
	if kart then
		kart:Destroy()
	end
end

-- Track which checkpoints each player has activated (for effects)
local playerActivatedCheckpoints: {[number]: {[number]: boolean}} = {}

-- Debounce table to prevent rapid checkpoint touches
local playerTouchDebounce: {[number]: number} = {}
local TOUCH_DEBOUNCE_TIME = 0.1

-- Track players who have won (to prevent double-wins)
local playersWon: {[number]: boolean} = {}

-- Track players inside teleporters (for hold delay)
local playerTeleporterTime: {[number]: {part: BasePart, startTime: number, type: string, prompted: boolean?}} = {}

-- Helper to get spawn CFrame from the main Spawn folder
local function getMainSpawnCFrame(): CFrame
	local spawnFolder = workspace:FindFirstChild("Spawn")
	if spawnFolder then
		-- Look for ActualSpawn part
		local actualSpawn = spawnFolder:FindFirstChild("ActualSpawn")
		if actualSpawn and actualSpawn:IsA("BasePart") then
			return actualSpawn.CFrame + Vector3.new(0, 3, 0)
		end

		-- Fallback: look for ActualSpawn in any child
		for _, child in spawnFolder:GetChildren() do
			local actualSpawnInChild = child:FindFirstChild("ActualSpawn", true)
			if actualSpawnInChild and actualSpawnInChild:IsA("BasePart") then
				return actualSpawnInChild.CFrame + Vector3.new(0, 3, 0)
			end
		end
	end

	-- Fallback: try node 0 or node 1
	local nodesFolder = workspace:FindFirstChild("nodes")
	if nodesFolder then
		local spawnNode = nodesFolder:FindFirstChild("0") or nodesFolder:FindFirstChild("1")
		if spawnNode then
			if spawnNode:IsA("Model") then
				return spawnNode:GetPivot() + Vector3.new(0, 5, 0)
			else
				return spawnNode.CFrame + Vector3.new(0, 5, 0)
			end
		end
	end

	-- Final fallback
	return CFrame.new(0, 10, 0)
end

-- Track players who have the restart confirmation panel open
local playerRestartConfirmOpen: {[number]: boolean} = {}

-- ============================================================================
-- CONFIGURATION
-- ============================================================================
local CONFIG = {
	CHECKPOINTS_FOLDER = "Checkpoints",
	WIN_CHECKPOINTS_FOLDER = "WinCheckpoints",
	CHECKPOINT_VALIDATION_RADIUS = 75,
	WIN_VALIDATION_RADIUS = 150, -- Larger radius to account for network lag and fast movement
}

-- ============================================================================
-- TRIGGER EFFECTS (sound, particles, UI handled client-side)
-- ============================================================================
local function triggerEffects(checkpoint: Instance, player: Player)
	if checkpoint:IsA("BasePart") then
		local originalColor = checkpoint.Color
		checkpoint.Color = Color3.fromRGB(255, 255, 200)
		TweenService:Create(checkpoint, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
			Color = originalColor
		}):Play()
	end

	local checkpointNum = tonumber(checkpoint.Name:match("%d+")) or 0
	local checkpointReachedEvent = ReplicatedStorage:FindFirstChild("CheckpointReached")
	if checkpointReachedEvent then
		checkpointReachedEvent:FireClient(player, checkpointNum)
	end
end

-- ============================================================================
-- HANDLE PLAYER WINNING A WORLD
-- ============================================================================
local function handlePlayerWin(player: Player)
	-- Check if player data is loaded
	if not player:GetAttribute("data_loaded") then return end

	if playersWon[player.UserId] then return end
	playersWon[player.UserId] = true

	local currentWorld = worldsConfig.getCurrentWorld()
	local currentWorldId = currentWorld and currentWorld.id or "hill_climb"
	local isFirstWorld = currentWorldId == worldsConfig.STARTING_WORLD_ID

	DataService.markWorldCompleted(player, currentWorldId)

	-- All worlds (including first world) now count as wins
	LeaderstatsService.addWins(player, 1)
	local newWins = player:GetAttribute("wins") or 0
	BadgeService.awardWinnerBadge(player)
	BadgeService.awardWinMilestoneBadges(player, newWins)

	-- Award special badge for first world
	if isFirstWorld then
		BadgeService.awardWorld1WinnerBadge(player)
	end

	-- Unlock win-based karts
	if newWins >= 10 then
		DataService.unlockKart(player, "lambo")
		player:SetAttribute("unlocked_karts_lambo", true)
	end
	if newWins >= 15 then
		DataService.unlockKart(player, "cyber")
		player:SetAttribute("unlocked_karts_cyber", true)
	end

	local nextWorld = DataService.getNextWorld()

	if nextWorld then
		DataService.unlockWorld(player, nextWorld.id)
		-- Player uses portals to teleport - no automatic teleport
		network.player_won:FireClient(player, nextWorld.id)
	else
		network.player_won:FireClient(player, nil)
	end
end

-- ============================================================================
-- WIN CHECKPOINT TELEPORTER SYSTEM
-- ============================================================================
local function setupWinCheckpointTeleporters()
	local winFolder = workspace:FindFirstChild(CONFIG.WIN_CHECKPOINTS_FOLDER)
	if not winFolder then
		warn("[CheckpointProvider] WinCheckpoints folder not found!")
		return
	end

	-- Look for "New World" and "Restart World" directly in WinCheckpoints
	local newWorldObj = winFolder:FindFirstChild("New World")
	local restartObj = winFolder:FindFirstChild("Restart World")

	-- Setup "New World" teleporter
	if newWorldObj then
		local teleporter = newWorldObj:FindFirstChild("Teleporter")
		if teleporter and teleporter:IsA("BasePart") then
			teleporter.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent) or Players:GetPlayerFromCharacter(hit.Parent.Parent)
				if not player then return end

				if not playerTeleporterTime[player.UserId] then
					playerTeleporterTime[player.UserId] = {
						part = teleporter,
						startTime = tick(),
						type = "new_world"
					}
				end
			end)

			teleporter.TouchEnded:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent) or Players:GetPlayerFromCharacter(hit.Parent.Parent)
				if not player then return end

				if playerTeleporterTime[player.UserId] and playerTeleporterTime[player.UserId].part == teleporter then
					playerTeleporterTime[player.UserId] = nil
				end
			end)
		end
	end

	-- Setup "Restart World" teleporter
	if restartObj then
		local teleporter = restartObj:FindFirstChild("Teleporter")
		if teleporter and teleporter:IsA("BasePart") then
			teleporter.Touched:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent) or Players:GetPlayerFromCharacter(hit.Parent.Parent)
				if not player then return end

				if not playerTeleporterTime[player.UserId] then
					playerTeleporterTime[player.UserId] = {
						part = teleporter,
						startTime = tick(),
						type = "restart"
					}
				end
			end)

			teleporter.TouchEnded:Connect(function(hit)
				local player = Players:GetPlayerFromCharacter(hit.Parent) or Players:GetPlayerFromCharacter(hit.Parent.Parent)
				if not player then return end

				if playerTeleporterTime[player.UserId] and playerTeleporterTime[player.UserId].part == teleporter then
					-- Close the confirmation panel if player leaves
					if playerRestartConfirmOpen[player.UserId] then
						network.restart_world_confirm:FireClient(player, false)
						playerRestartConfirmOpen[player.UserId] = nil
					end
					playerTeleporterTime[player.UserId] = nil
				end
			end)
		end
	end

	-- Heartbeat to check if players have been in teleporter
	RunService.Heartbeat:Connect(function()
		for userId, data in pairs(playerTeleporterTime) do
			local player = Players:GetPlayerByUserId(userId)
			if not player then
				playerTeleporterTime[userId] = nil
				continue
			end

			-- Show confirmation panel when player touches restart teleporter (only once)
			if data.type == "restart" and not data.prompted then
				playerTeleporterTime[userId].prompted = true
				playerRestartConfirmOpen[userId] = true
				network.restart_world_confirm:FireClient(player, true)
			end

			-- For new_world, open worlds menu instantly
			if data.type == "new_world" then
				playerTeleporterTime[userId] = nil
				network.open_worlds_menu:FireClient(player)
			end
		end
	end)
end

-- Helper function to perform the actual world restart
local function performWorldRestart(player: Player)
	unsitFromKart(player)

	LeaderstatsService.setStage(player, 0)

	local currentWorld = worldsConfig.getCurrentWorld()
	if currentWorld then
		DataService.resetWorldCompleted(player, currentWorld.id)
	end

	player:SetAttribute("checkpoint", nil)
	nodes.clearNode(player)
	-- Tell client to reset its node tracking (only on world reset, not regular checkpoint respawn)
	network.respawn_from_start:FireClient(player)

	playerActivatedCheckpoints[player.UserId] = {}
	playersWon[player.UserId] = nil

	-- Teleport to main spawn
	if player.Character then
		local spawnCFrame = getMainSpawnCFrame()
		player.Character:PivotTo(spawnCFrame)
	end
end

-- ============================================================================
-- VALIDATION HELPERS (for client-reported events)
-- ============================================================================

local function getCheckpointPosition(checkpointsFolder: Folder, checkpointNum: number): Vector3?
	local checkpoint = checkpointsFolder:FindFirstChild("Checkpont" .. checkpointNum)
		or checkpointsFolder:FindFirstChild("Checkpoint" .. checkpointNum)
		or checkpointsFolder:FindFirstChild(tostring(checkpointNum))

	if not checkpoint then return nil end

	if checkpoint:IsA("BasePart") then
		return checkpoint.Position
	elseif checkpoint:IsA("Model") then
		local touchPart = checkpoint:FindFirstChild("CheckpointOnTouch")
		if touchPart and touchPart:IsA("BasePart") then
			return touchPart.Position
		end
		local primary = checkpoint.PrimaryPart or checkpoint:FindFirstChildWhichIsA("BasePart")
		return primary and primary.Position
	end

	return nil
end

local function validateCheckpointReport(player: Player, checkpointNum: number, checkpointsFolder: Folder): boolean
	local character = player.Character
	if not character then return false end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return false end

	local checkpointPos = getCheckpointPosition(checkpointsFolder, checkpointNum)
	if not checkpointPos then
		warn("[CHECKPOINT]", player.Name, "| checkpoint", checkpointNum, "NOT FOUND in Checkpoints folder!")
		return false
	end

	local dist = (checkpointPos - hrp.Position).Magnitude
	if dist > CONFIG.CHECKPOINT_VALIDATION_RADIUS then
		warn("[CHECKPOINT]", player.Name, "| checkpoint", checkpointNum, "TOO FAR: dist=", math.floor(dist), "max=", CONFIG.CHECKPOINT_VALIDATION_RADIUS)
		return false
	end
	return true
end

local function validateWinReport(player: Player): boolean
	local winFolder = workspace:FindFirstChild(CONFIG.WIN_CHECKPOINTS_FOLDER)
	if not winFolder then return false end

	local character = player.Character
	if not character then return false end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then return false end

	for _, winCheckpoint in winFolder:GetChildren() do
		local pos: Vector3?

		if winCheckpoint:IsA("BasePart") then
			pos = winCheckpoint.Position
		elseif winCheckpoint:IsA("Model") then
			-- Look for WinOnTouch part first (same as client detection)
			local winOnTouch = winCheckpoint:FindFirstChild("WinOnTouch", true)
			if winOnTouch and winOnTouch:IsA("BasePart") then
				pos = winOnTouch.Position
			else
				local primary = winCheckpoint.PrimaryPart or winCheckpoint:FindFirstChildWhichIsA("BasePart")
				pos = primary and primary.Position
			end
		end

		if pos then
			local dist = (pos - hrp.Position).Magnitude
			if dist <= CONFIG.WIN_VALIDATION_RADIUS then
				return true
			end
		end
	end

	return false
end

-- ============================================================================
-- HANDLE CHECKPOINT REPORT (from client)
-- ============================================================================
local function handleCheckpointReport(player: Player, checkpointNum: number, checkpointsFolder: Folder)
	local now = tick()
	local lastTouch = playerTouchDebounce[player.UserId]
	if lastTouch and (now - lastTouch) < TOUCH_DEBOUNCE_TIME then
		return
	end
	playerTouchDebounce[player.UserId] = now

	if not validateCheckpointReport(player, checkpointNum, checkpointsFolder) then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChild("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	if not playerActivatedCheckpoints[player.UserId] then
		playerActivatedCheckpoints[player.UserId] = {}
	end

	if playerActivatedCheckpoints[player.UserId][checkpointNum] then
		return
	end

	-- Get stage from attribute (single source of truth)
	local currentStage = player:GetAttribute("stage") or 0

	if checkpointNum <= currentStage then
		return
	end

	-- Allow skipping up to 5 checkpoints (touch detection isn't 100% reliable)
	if checkpointNum - currentStage > 5 then
		warn("[CHECKPOINT]", player.Name, "| REJECTED: skipped too many:", currentStage, "->", checkpointNum, "(diff:", checkpointNum - currentStage, ")")
		return
	end

	local checkpoint = checkpointsFolder:FindFirstChild("Checkpont" .. checkpointNum)
		or checkpointsFolder:FindFirstChild("Checkpoint" .. checkpointNum)
		or checkpointsFolder:FindFirstChild(tostring(checkpointNum))

	print("[CHECKPOINT]", player.Name, "| stage:", currentStage, "->", checkpointNum)
	LeaderstatsService.setStage(player, checkpointNum)

	playerActivatedCheckpoints[player.UserId][checkpointNum] = true

	BadgeService.awardCheckpointBadge(player, checkpointNum)

	if checkpoint then
		triggerEffects(checkpoint, player)
	end

	-- Check if player reached final checkpoint - trigger win for ALL worlds
	local currentWorld = worldsConfig.getCurrentWorld()
	if currentWorld and checkpointNum >= currentWorld.checkpointCount then
		handlePlayerWin(player)
	end
end

-- ============================================================================
-- HANDLE WIN REPORT (from client)
-- ============================================================================
local function handleWinReport(player: Player)
	if not validateWinReport(player) then
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChild("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end

	handlePlayerWin(player)
end

-- ============================================================================
-- PROVIDER LIFECYCLE
-- ============================================================================
function Provider:AxisPrepare()
	if not ReplicatedStorage:FindFirstChild("CheckpointReached") then
		local remoteEvent = Instance.new("RemoteEvent")
		remoteEvent.Name = "CheckpointReached"
		remoteEvent.Parent = ReplicatedStorage
	end
end

function Provider:AxisStarted()
	local checkpointsFolder = workspace:FindFirstChild(CONFIG.CHECKPOINTS_FOLDER)

	if not checkpointsFolder then
		warn("[CheckpointProvider] No Checkpoints folder found!")
		return
	end

	-- Setup win checkpoint teleporters (New World / Restart Level portals)
	setupWinCheckpointTeleporters()

	-- Disable streaming for all checkpoints (load immediately)
	for _, checkpoint in checkpointsFolder:GetChildren() do
		if checkpoint:IsA("Model") then
			checkpoint.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
	end

	-- Debug: Skip to next checkpoint
	network.debug.nextCheckpoint.OnServerEvent:Connect(function(player)
		-- Get stage from attribute (single source of truth)
		local currentStage = player:GetAttribute("stage") or 0
		local nextCheckpointNum = currentStage + 1

		local nextCheckpoint = checkpointsFolder:FindFirstChild("Checkpont" .. nextCheckpointNum)
			or checkpointsFolder:FindFirstChild("Checkpoint" .. nextCheckpointNum)
			or checkpointsFolder:FindFirstChild(tostring(nextCheckpointNum))

		if not nextCheckpoint then
			handlePlayerWin(player)
			return
		end

		local spawnCFrame
		if nextCheckpoint:IsA("Model") then
			local modelChild = nextCheckpoint:FindFirstChild("Model") or nextCheckpoint:FindFirstChildWhichIsA("Model")
			if modelChild then
				spawnCFrame = modelChild:GetPivot() + Vector3.new(0, 5, 0)
			else
				spawnCFrame = nextCheckpoint:GetPivot() + Vector3.new(0, 5, 0)
			end
		elseif nextCheckpoint:IsA("BasePart") then
			spawnCFrame = nextCheckpoint.CFrame + Vector3.new(0, 5, 0)
		else
			spawnCFrame = CFrame.new(nextCheckpoint:GetPivot().Position + Vector3.new(0, 5, 0))
		end

		unsitFromKart(player)

		local character = player.Character
		if character and character:FindFirstChild("HumanoidRootPart") then
			character.HumanoidRootPart.CFrame = spawnCFrame
		end
	end)

	-- Handle client-reported checkpoint touches
	network.game.report_checkpoint.OnServerEvent:Connect(function(player: Player, checkpointNum: number)
		if typeof(checkpointNum) ~= "number" then return end
		handleCheckpointReport(player, checkpointNum, checkpointsFolder)
	end)

	-- Handle client-reported win zone touches
	network.game.report_win.OnServerEvent:Connect(function(player: Player)
		handleWinReport(player)
	end)

	-- Handle Play Again request
	network.play_again.OnServerEvent:Connect(function(player)
		unsitFromKart(player)

		-- Reset stage via LeaderstatsService
		LeaderstatsService.setStage(player, 0)

		local currentWorld = worldsConfig.getCurrentWorld()
		if currentWorld then
			DataService.resetWorldCompleted(player, currentWorld.id)
		end

		player:SetAttribute("checkpoint", nil)
		nodes.clearNode(player)
		-- Tell client to reset its node tracking (only on world reset, not regular checkpoint respawn)
		network.respawn_from_start:FireClient(player)

		playerActivatedCheckpoints[player.UserId] = {}
		playersWon[player.UserId] = nil

		local nodesFolder = workspace:FindFirstChild("nodes")
		local spawnNode = nodesFolder and nodesFolder:FindFirstChild("0")

		if spawnNode and player.Character then
			local spawnCFrame
			if spawnNode:IsA("Model") then
				spawnCFrame = spawnNode:GetPivot() + Vector3.new(0, 5, 0)
			else
				spawnCFrame = spawnNode.CFrame + Vector3.new(0, 5, 0)
			end

			-- Use PivotTo for consistency with CharacterLoader (not hrp.CFrame)
			player.Character:PivotTo(spawnCFrame)
		end
	end)

	-- Debug: Reset stage to 0
	network.debug.resetStage.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end

		-- Reset stage via LeaderstatsService
		LeaderstatsService.setStage(player, 0)

		player:SetAttribute("checkpoint", nil)
		nodes.clearNode(player)

		playerActivatedCheckpoints[player.UserId] = {}
		playersWon[player.UserId] = nil
	end)

	-- Handle confirmed restart from client
	network.do_restart_world.OnServerEvent:Connect(function(player)
		-- Only allow if they have the confirm panel open
		if not playerRestartConfirmOpen[player.UserId] then return end

		-- Clear the confirm state
		playerRestartConfirmOpen[player.UserId] = nil
		playerTeleporterTime[player.UserId] = nil

		-- Perform the restart
		performWorldRestart(player)
	end)

	-- Cleanup when player leaves
	Players.PlayerRemoving:Connect(function(player)
		playerActivatedCheckpoints[player.UserId] = nil
		playersWon[player.UserId] = nil
		playerTouchDebounce[player.UserId] = nil
		playerTeleporterTime[player.UserId] = nil
		playerRestartConfirmOpen[player.UserId] = nil
	end)
end

return Provider
