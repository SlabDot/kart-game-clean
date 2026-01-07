local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local mps = game:GetService('MarketplaceService')
ps.CharacterAutoLoads = false

local t = require(rs.dependencies.t)
local network = require(rs.network)
local devproducts = require(rs.devproducts)
local isDead = require(rs.utils.isPlayerDead)

local dataService = require('./DataService')
local LeaderstatsService = require('./LeaderstatsService')
local worldsConfig = require(rs.worlds)

local nodes = require('../Components/node')

local debug_config = script.Parent.Parent:FindFirstChild("@debug_config")
local saveHash: {[Player]: CFrame?} = {}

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

-- Helper function to find checkpoint part by stage number
local function findCheckpointPart(stage: number): Instance?
	local checkpointsFolder = workspace:FindFirstChild("Checkpoints")
	if not checkpointsFolder then return nil end

	-- Try different naming conventions
	local checkpointPart = checkpointsFolder:FindFirstChild("Checkpoint" .. stage)
		or checkpointsFolder:FindFirstChild("Checkpont" .. stage)
		or checkpointsFolder:FindFirstChild(tostring(stage))

	-- Search by matching number in name
	if not checkpointPart then
		for _, child in checkpointsFolder:GetChildren() do
			local num = tonumber(child.Name:match("%d+"))
			if num == stage then
				return child
			end
		end
	end

	return checkpointPart
end

-- Helper to get spawn point from a Spawn folder (prioritizes ActualSpawn)
local function getRandomSpawnFromFolder(spawnFolder: Instance): CFrame?
	-- First, look for ActualSpawn part directly in the Spawn folder
	local actualSpawn = spawnFolder:FindFirstChild("ActualSpawn")
	if actualSpawn and actualSpawn:IsA("BasePart") then
		return actualSpawn.CFrame + Vector3.new(0, 3, 0)
	end

	-- Fallback: look for ActualSpawn in any child model
	for _, child in spawnFolder:GetChildren() do
		local actualSpawnInChild = child:FindFirstChild("ActualSpawn", true)
		if actualSpawnInChild and actualSpawnInChild:IsA("BasePart") then
			return actualSpawnInChild.CFrame + Vector3.new(0, 3, 0)
		end
	end

	-- Legacy fallback: find spawn points with ProximityPrompt
	local spawnPoints = {}
	for _, spawnModel in spawnFolder:GetChildren() do
		if not spawnModel:IsA("Model") then continue end

		for _, part in spawnModel:GetDescendants() do
			if part:IsA("ProximityPrompt") and part.Parent:IsA("BasePart") then
				table.insert(spawnPoints, part.Parent)
				break
			end
		end

		if #spawnPoints == 0 then
			local basePart = spawnModel:FindFirstChildWhichIsA("BasePart")
			if basePart then
				table.insert(spawnPoints, basePart)
			end
		end
	end

	if #spawnPoints > 0 then
		local randomSpawn = spawnPoints[math.random(1, #spawnPoints)]
		return randomSpawn.CFrame + Vector3.new(0, 5, 0)
	end

	return nil
end

-- Helper to get spawn CFrame from a checkpoint (looks for Spawn folder first)
local function getCheckpointSpawnCFrame(checkpointPart: Instance): CFrame
	-- Look for Spawn folder inside the checkpoint
	local spawnFolder = checkpointPart:FindFirstChild("Spawn")
	if spawnFolder then
		local spawnCFrame = getRandomSpawnFromFolder(spawnFolder)
		if spawnCFrame then
			return spawnCFrame
		end
	end

	-- Fallback to checkpoint position
	if checkpointPart:IsA("Model") then
		return checkpointPart:GetPivot() + Vector3.new(0, 5, 0)
	else
		return checkpointPart.CFrame + Vector3.new(0, 5, 0)
	end
end

-- Helper to get spawn CFrame from the main Spawn folder (stage 0)
local function getMainSpawnCFrame(): CFrame
	local spawnFolder = workspace:FindFirstChild("Spawn")
	if spawnFolder then
		local spawnCFrame = getRandomSpawnFromFolder(spawnFolder)
		if spawnCFrame then
			return spawnCFrame
		end
	end

	-- Fallback to default spawn location
	return CFrame.new(0, 10, 0)
end

local Provider = {}

function Provider.nodeRespawn(player: Player)
	local cf: CFrame? = nil
	local spawnType = "unknown"

	-- Simple: just use the node attribute (same as camera does on death)
	local nodeNum = player:GetAttribute("node")
	print("[REVIVE]", player.Name, "| node attr:", nodeNum)

	if nodeNum then
		local nodesFolder = workspace:FindFirstChild("nodes")
		if nodesFolder then
			local node = nodesFolder:FindFirstChild(tostring(nodeNum))
			if node and node:IsA("BasePart") then
				cf = node.CFrame
				spawnType = "node " .. tostring(nodeNum)
			else
				print("[REVIVE]", player.Name, "| node", nodeNum, "NOT FOUND in workspace!")
			end
		end
	end

	-- Fallback to checkpoint if no node
	if not cf then
		local stage = player:GetAttribute("stage") or 0
		print("[REVIVE]", player.Name, "| no node, falling back to stage:", stage)

		if stage > 0 then
			local checkpointPart = findCheckpointPart(stage)
			if checkpointPart then
				cf = getCheckpointSpawnCFrame(checkpointPart)
				spawnType = "checkpoint " .. tostring(stage)
			else
				print("[REVIVE]", player.Name, "| checkpoint", stage, "NOT FOUND!")
			end
		end

		-- Final fallback: main spawn
		if not cf then
			cf = getMainSpawnCFrame()
			spawnType = "main spawn"
		end
	end

	print("[REVIVE]", player.Name, "| spawning at:", spawnType)
	player:LoadCharacterAsync()

	local char = player.Character or player.CharacterAdded:Wait()
	char:PivotTo(cf + Vector3.new(0, 3, 0))

	return true
end

function Provider.nodeSkip(player:Player)
	local skipAmount = if debug_config then debug_config:GetAttribute('nodes_per_skip') else 1
	local cf = nodes.getNextNodeCFrame(player, skipAmount) :: CFrame?
	if not cf then return false end

	if isDead(player) then return false end

	local char = player.Character
	if not char or not char.Parent then return false end

	local kart = workspace:FindFirstChild(`kart_{player.Name}`) :: Model? or char

	kart:PivotTo(cf)

	return true
end

-- Checkpoint to node mapping per world
local CHECKPOINT_TO_NODE = {
	hill_climb = {
		[1] = 8,
		[2] = 13,
		[3] = 21,
		[4] = 31,
		[5] = 39,
		[6] = 58,
		[7] = 69,
		[8] = 83,
	},
	snow = {
		[1] = 8,
		[2] = 16,
		[3] = 23,
		[4] = 30,
		[5] = 39,
		[6] = 50,
		[7] = 56,
		[8] = 69,
	},
	spiral = {
		[1] = 9,
		[2] = 14,
		[3] = 20,
		[4] = 25,
		[5] = 38,
		[6] = 46,
		[7] = 60,
		[8] = 82,
		[9] = 101, -- Final checkpoint, triggers win
	},
}

local function getNodeForCheckpoint(checkpointNum: number): number
	local currentWorld = worldsConfig.getCurrentWorld()
	local worldId = currentWorld and currentWorld.id or "hill_climb"
	local worldMap = CHECKPOINT_TO_NODE[worldId]

	if worldMap and worldMap[checkpointNum] then
		return worldMap[checkpointNum]
	end

	-- Fallback: estimate based on checkpoint number
	warn("[NODE] getNodeForCheckpoint fallback! worldId:", worldId, "checkpoint:", checkpointNum, "-> node:", checkpointNum * 10)
	return checkpointNum * 10
end

function Provider.stageSkip(player: Player): boolean
	if isDead(player) then return false end

	local char = player.Character
	if not char or not char.Parent then return false end

	-- Get current stage from attribute (single source of truth)
	local currentStage = player:GetAttribute("stage") or 0
	local nextStageNum = currentStage + 1

	-- Find the next checkpoint
	local checkpointsFolder = workspace:FindFirstChild("Checkpoints")
	if not checkpointsFolder then return false end

	local nextCheckpoint = checkpointsFolder:FindFirstChild("Checkpont" .. nextStageNum)
		or checkpointsFolder:FindFirstChild("Checkpoint" .. nextStageNum)
		or checkpointsFolder:FindFirstChild(tostring(nextStageNum))

	if not nextCheckpoint then
		return false
	end

	-- Get spawn position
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
		return false
	end

	-- Unsit from kart before teleporting
	unsitFromKart(player)

	-- Teleport player
	char:PivotTo(spawnCFrame)

	-- Update stage via LeaderstatsService
	local prevStage = player:GetAttribute("stage") or 0
	LeaderstatsService.setStage(player, nextStageNum)

	-- Update revive node (set attribute directly - single source of truth)
	local prevNode = player:GetAttribute('node')
	local nodeNum = getNodeForCheckpoint(nextStageNum)
	player:SetAttribute('node', nodeNum)
	print("[SKIP]", player.Name, "| stage:", prevStage, "->", nextStageNum, "| node:", prevNode, "->", nodeNum)

	-- Check if skipped to final checkpoint - trigger win
	local currentWorld = worldsConfig.getCurrentWorld()
	if currentWorld and nextStageNum >= currentWorld.checkpointCount then
		-- Fire win event to client (triggers win animation)
		local nextWorld = dataService.getNextWorld and dataService.getNextWorld()
		if nextWorld then
			dataService.unlockWorld(player, nextWorld.id)
			network.player_won:FireClient(player, nextWorld.id)
		else
			network.player_won:FireClient(player, nil)
		end

		-- Award win
		dataService.markWorldCompleted(player, currentWorld.id)
		LeaderstatsService.addWins(player, 1)
		print("[SKIP] Player won via skip!", player.Name)
	end

	return true
end

function Provider.setSavepoint(player: Player): boolean
	if isDead(player) then return false end
	local char = player.Character :: Model
	
	local kart = workspace:FindFirstChild(`kart_{player.Name}`) :: Model? or char
	
	local cf = kart:GetPivot() + Vector3.yAxis*2
	
	saveHash[player] = cf
	player:SetAttribute('savepoint', cf)
	
	return true
end

function Provider.hasSavepoint(player: Player): boolean
	return saveHash[player] ~= nil
end

function Provider.savepointRespawn(player: Player)
	local cf = saveHash[player]
	player:LoadCharacterAsync()
	
	if cf then
		local char = player.Character or player.CharacterAdded:Wait()
		char:PivotTo(cf)
	end
	
	return cf ~= nil
end

function Provider:AxisPrepare()
	ps.PlayerAdded:Connect(function(player)
		task.spawn(function()
			-- Wait for DataService to fully load the profile (sets data_loaded attribute at the end)
			local maxWait = 15
			local waited = 0
			while waited < maxWait do
				if player:GetAttribute("data_loaded") then
					break
				end
				task.wait(0.1)
				waited += 0.1
			end

			if waited >= maxWait then
				warn("[CharacterLoader] Timed out waiting for data_loaded for", player.Name)
			end

			-- Now get the stage (guaranteed to be the real value from profile)
			local savedStage = player:GetAttribute("stage") or 0

			-- Pre-calculate spawn CFrame BEFORE loading character (prevents double-teleport)
			local spawnCFrame: CFrame
			if savedStage > 0 then
				local checkpointPart = findCheckpointPart(savedStage)
				if checkpointPart then
					spawnCFrame = getCheckpointSpawnCFrame(checkpointPart)
				else
					spawnCFrame = getMainSpawnCFrame()
					warn("[CharacterLoader] Checkpoint", savedStage, "not found for", player.Name, "- spawning at main spawn")
				end
			else
				spawnCFrame = getMainSpawnCFrame()
			end

			player:LoadCharacterAsync()

			local char = player.Character or player.CharacterAdded:Wait()
			char:PivotTo(spawnCFrame) -- Immediate teleport, no delay

			-- If player is at or past the final checkpoint, open worlds menu
			local currentWorld = worldsConfig.getCurrentWorld()
			if currentWorld and savedStage >= currentWorld.checkpointCount then
				task.delay(1.5, function() -- Small delay to let UI initialize
					network.open_worlds_menu:FireClient(player)
				end)
			end
		end)
	end)

	ps.PlayerRemoving:Connect(function(player)
		if saveHash[player] then saveHash[player] = nil end
	end)
end

function Provider:AxisStarted()
	
	-- RESPAWN: Goes to saved checkpoint (FREE)
	network.respawn_from_start.OnServerEvent:Connect(function(player)
		-- Get stage from attribute (single source of truth)
		local stage = player:GetAttribute("stage") or 0

		local nodeAttr = player:GetAttribute("node")
		print("[RESTART]", player.Name, "| stage:", stage, "| node attr:", nodeAttr, "(kept for revive)")

		-- Pre-calculate spawn CFrame BEFORE loading character (prevents double-teleport)
		local spawnCFrame: CFrame
		local spawnType = "unknown"
		if stage > 0 then
			local checkpointPart = findCheckpointPart(stage)
			if checkpointPart then
				spawnCFrame = getCheckpointSpawnCFrame(checkpointPart)
				spawnType = "checkpoint " .. tostring(stage)
			else
				spawnCFrame = getMainSpawnCFrame()
				spawnType = "main spawn (checkpoint not found)"
				warn("[RESTART]", player.Name, "| checkpoint", stage, "NOT FOUND!")
			end
		else
			spawnCFrame = getMainSpawnCFrame()
			spawnType = "main spawn (stage 0)"
		end
		print("[RESTART]", player.Name, "| spawning at:", spawnType)

		-- Don't touch node - player keeps their node attribute for revive
		-- Only world reset clears nodes
		player:LoadCharacter()

		local char = player.Character or player.CharacterAdded:Wait()
		char:PivotTo(spawnCFrame) -- Immediate teleport, no delay
	end)
	
	local function hasRevives(player)
		local data = dataService.getData(player)
		return data and data.revives > 0
	end

	local function hasSkips(player)
		local data = dataService.getData(player)
		return data and data.skips > 0
	end

	local function hasSaves(player)
		local data = dataService.getData(player)
		return data and data.saves > 0
	end

	-- REVIVE: Goes to current/closest node (COSTS 1 REVIVE)
	network.respawn_from_node.OnServerEvent:Connect(function(player, clientNodeNum)
		if not isDead(player) then return end

		if not hasRevives(player) then
			mps:PromptProductPurchase(player, devproducts.revive)
			return
		end

		-- Use client-provided node number if valid
		local nodeNum = nil
		if typeof(clientNodeNum) == "number" and clientNodeNum > 0 then
			nodeNum = clientNodeNum
		end

		local success = Provider.nodeRespawn(player, nodeNum)
		if success then
			dataService.consumeRevive(player)
		else
			warn("[CharacterLoader] nodeRespawn failed for", player.Name)
		end
	end)
	
	network.skip_current_node.OnServerEvent:Connect(function(player)
		if isDead(player) then return end
		if not hasSkips(player) then
			mps:PromptProductPurchase(player, devproducts.skip)
			return
		end

		-- Skip to next checkpoint (not just node)
		if Provider.stageSkip(player) then dataService.consumeSkip(player) end
	end)
	
	network.respawn_from_save.OnServerEvent:Connect(function(player)
		if not isDead(player) then return end
		if not Provider.hasSavepoint(player) then return end
		
		Provider.savepointRespawn(player)
	end)
	
	network.set_savepoint.OnServerEvent:Connect(function(player)
		if isDead(player) then return end
		if not hasSaves(player) then
			mps:PromptProductPurchase(player, devproducts.savepoint)
			return
		end

		if Provider.setSavepoint(player) then dataService.consumeSavepoint(player) end
	end)

	-- Note: Checkpoint saving is handled by CheckpointProvider (updates stage in leaderstats)
	-- This handler is for nodes with the 'checkpoint' attribute (legacy support)
	nodes.onNewNode:Connect(function(player, nodeNum, lastNodeNum)
		-- Get the actual node Instance from the nodeNum
		local nodesFolder = workspace:FindFirstChild("nodes")
		if not nodesFolder then return end

		local nodeInstance = nodesFolder:FindFirstChild(tostring(nodeNum))
		if not nodeInstance then return end

		if not nodeInstance:GetAttribute('checkpoint') :: boolean? then return end

		local player_cp = player:GetAttribute('checkpoint') :: number?

		if player_cp and player_cp >= nodeNum then
			return
		end

		-- Update checkpoint attribute (for tracking current node)
		player:SetAttribute('checkpoint', nodeNum)
	end)
end

return Provider
