--[[
	checkpoint_detection.client.luau

	Client-side checkpoint detection using spatial distance checks.
	Same approach as node_detection - polling loop instead of Touched events.
	Server validates and handles stage updates, badges, effects.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local running = true

-- Stop loop when player leaves
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		running = false
	end
end)

local rs = ReplicatedStorage:WaitForChild("shared")
local net = require(rs:WaitForChild("network"))
local isDead = require(rs.utils:WaitForChild("isPlayerDead"))

local CHECKPOINT_RADIUS = 20 -- Default radius
local DETECTION_INTERVAL = 0.2 -- Check 5 times per second
local checkpointsFolder: Folder? = nil
local currentCheckpoint: BasePart? = nil
local currentCheckpointNum: number? = nil

-- Store current checkpoint in attribute so other scripts can access it
local function updateCheckpointAttribute()
	player:SetAttribute("clientCheckpoint", currentCheckpointNum)
end

-- Reset checkpoint tracking on respawn
player.CharacterAdded:Connect(function()
	currentCheckpoint = nil
	currentCheckpointNum = nil
	updateCheckpointAttribute()
end)

-- Wait for checkpoints folder AND for checkpoints to stream in
local function waitForCheckpoints(): boolean
	checkpointsFolder = workspace:WaitForChild("Checkpoints", 10) :: Folder?
	if not checkpointsFolder then
		return false
	end

	-- Wait for at least one checkpoint to stream in (max 10 seconds)
	local attempts = 0
	while running and #checkpointsFolder:GetChildren() == 0 do
		task.wait(0.5)
		attempts += 1
		if attempts > 20 then
			return false
		end
	end

	return true
end

-- Get checkpoint part and radius from a checkpoint instance
local function getCheckpointPart(checkpoint: Instance): (BasePart?, number)
	local part: BasePart? = nil
	local radius = CHECKPOINT_RADIUS

	if checkpoint:IsA("BasePart") then
		part = checkpoint
		radius = math.max(checkpoint.Size.X, checkpoint.Size.Z) / 2
	elseif checkpoint:IsA("Model") then
		local touchPart = checkpoint:FindFirstChild("CheckpointOnTouch")
		if touchPart and touchPart:IsA("BasePart") then
			part = touchPart
			radius = math.max(touchPart.Size.X, touchPart.Size.Z) / 2
		end
	end

	return part, radius
end

-- Get the closest checkpoint to a position (only checks next one based on stage)
local function getClosestCheckpoint(position: Vector3): (BasePart?, number?)
	if not checkpointsFolder then return nil, nil end

	local currentStage = player:GetAttribute("stage") or 0
	local nextStage = currentStage + 1

	local closestPart: BasePart? = nil
	local closestDist = math.huge
	local closestNum: number? = nil

	for _, checkpoint in checkpointsFolder:GetChildren() do
		local checkpointNum = tonumber(checkpoint.Name:match("%d+"))
		if not checkpointNum then continue end

		-- Only check checkpoints we haven't passed yet
		if checkpointNum <= currentStage then continue end

		local part, radius = getCheckpointPart(checkpoint)
		if not part then continue end

		-- 2D distance (ignore Y)
		local dx = part.Position.X - position.X
		local dz = part.Position.Z - position.Z
		local dist = math.sqrt(dx * dx + dz * dz)

		if dist <= radius and dist < closestDist then
			closestDist = dist
			closestPart = part
			closestNum = checkpointNum
		end
	end

	return closestPart, closestNum
end

-- Main detection loop
local function runDetection()
	if not waitForCheckpoints() then
		warn("[CheckpointDetection] Checkpoints folder not found")
		return
	end

	while running do
		task.wait(DETECTION_INTERVAL)
		if not running then break end

		-- Skip if dead
		if isDead(player) then continue end

		-- Get character root
		local character = player.Character
		if not character then continue end

		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end

		-- Find closest checkpoint
		local checkpoint, checkpointNum = getClosestCheckpoint(root.Position)

		-- Only report if checkpoint changed and is a higher number
		if checkpoint and checkpointNum then
			local shouldUpdate = false

			if not currentCheckpoint then
				shouldUpdate = true
			elseif checkpoint ~= currentCheckpoint then
				-- Only update if new checkpoint is higher (prevents going backwards)
				if currentCheckpointNum and checkpointNum > currentCheckpointNum then
					shouldUpdate = true
				elseif not currentCheckpointNum then
					shouldUpdate = true
				end
			end

			if shouldUpdate then
				print("[CHECKPOINT-CLIENT] Detected checkpoint:", checkpointNum, "| prev:", currentCheckpointNum)
				currentCheckpoint = checkpoint
				currentCheckpointNum = checkpointNum
				updateCheckpointAttribute()
				-- Report to server for validation
				net.game.report_checkpoint:FireServer(checkpointNum)
			end
		end
	end
end

task.spawn(runDetection)
