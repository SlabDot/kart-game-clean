--[[
	tutorial.client.luau

	Simple tutorial that guides new players to the Vehicle Selection
	Shows a beam pointing to the nearest vehicle spawn point (ProximityPrompt)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

-- Track if tutorial has already run this session (first join only)
local tutorialShownThisSession = false

-- Check if player has already completed tutorial (spawned a car before)
local function hasSpawnedCar()
	return workspace:FindFirstChild("kart_" .. player.Name) ~= nil
end

-- Get the player's current stage from leaderstats
local function getPlayerStage(): number
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return 0 end
	local stage = leaderstats:FindFirstChild("Stage")
	if not stage then return 0 end
	return stage.Value or 0
end

-- Find checkpoint by stage number
local function findCheckpoint(stage: number): Instance?
	local checkpointsFolder = workspace:FindFirstChild("Checkpoints")
	if not checkpointsFolder then return nil end

	-- Try different naming conventions
	return checkpointsFolder:FindFirstChild("Checkpoint" .. stage)
		or checkpointsFolder:FindFirstChild("Checkpont" .. stage)
		or checkpointsFolder:FindFirstChild(tostring(stage))
end

-- Find spawn points in a folder
local function findSpawnPointsInFolder(spawnFolder: Instance, hrp: BasePart): BasePart?
	local nearestPart: BasePart? = nil
	local nearestDist = math.huge

	for _, spawnModel in spawnFolder:GetChildren() do
		if not spawnModel:IsA("Model") then continue end

		-- Find the part with ProximityPrompt
		for _, part in spawnModel:GetDescendants() do
			if part:IsA("ProximityPrompt") and part.Parent:IsA("BasePart") then
				local dist = (part.Parent.Position - hrp.Position).Magnitude
				if dist < nearestDist then
					nearestDist = dist
					nearestPart = part.Parent
				end
			end
		end
	end

	return nearestPart
end

-- Find the nearest spawn point (checks checkpoint spawn or main spawn based on stage)
local function getNearestSpawn(): BasePart?
	local character = player.Character
	if not character then return nil end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end

	local stage = getPlayerStage()

	-- If player has a checkpoint, look for spawn in that checkpoint
	if stage > 0 then
		local checkpoint = findCheckpoint(stage)
		if checkpoint then
			local checkpointSpawnFolder = checkpoint:FindFirstChild("Spawn")
			if checkpointSpawnFolder then
				local spawn = findSpawnPointsInFolder(checkpointSpawnFolder, hrp)
				if spawn then return spawn end
			end
		end
	end

	-- Fallback to main Spawn folder (stage 0 or no checkpoint spawn found)
	local mainSpawnFolder = workspace:FindFirstChild("Spawn")
	if mainSpawnFolder then
		return findSpawnPointsInFolder(mainSpawnFolder, hrp)
	end

	return nil
end

-- Create the beam effect
local function createBeam()
	local character = player.Character
	if not character then return nil, nil, nil end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil, nil, nil end

	-- Attachment on player
	local playerAttachment = Instance.new("Attachment")
	playerAttachment.Name = "TutorialAttachment"
	playerAttachment.Position = Vector3.new(0, -2, 0)
	playerAttachment.Parent = hrp

	-- Attachment on target (will be moved)
	local targetPart = Instance.new("Part")
	targetPart.Name = "TutorialTarget"
	targetPart.Size = Vector3.new(1, 1, 1)
	targetPart.Anchored = true
	targetPart.CanCollide = false
	targetPart.Transparency = 1
	targetPart.Parent = workspace

	local targetAttachment = Instance.new("Attachment")
	targetAttachment.Parent = targetPart

	-- Create beam with arrow texture
	local beam = Instance.new("Beam")
	beam.Name = "TutorialBeam"
	beam.Attachment0 = playerAttachment
	beam.Attachment1 = targetAttachment
	beam.Texture = "rbxassetid://135779912558900" -- Arrow texture
	beam.Color = ColorSequence.new(Color3.new(1, 1, 1)) -- White to show texture
	beam.Transparency = NumberSequence.new(0)
	beam.Width0 = 4
	beam.Width1 = 5
	beam.FaceCamera = true
	beam.Segments = 30
	beam.TextureLength = 6
	beam.TextureSpeed = 3 -- Positive = arrows flow to target
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.LightEmission = 1
	beam.Parent = playerAttachment

	return playerAttachment, targetPart, beam
end


-- Main tutorial logic
local function runTutorial()
	-- Only show tutorial once per session (on first join)
	if tutorialShownThisSession then
		return
	end
	tutorialShownThisSession = true

	-- Wait for character
	local character = player.Character or player.CharacterAdded:Wait()
	task.wait(1)

	-- Check if already has a vehicle
	if hasSpawnedCar() then
		return
	end

	-- Create beam
	local playerAttachment, targetPart, beam = createBeam()

	if not playerAttachment or not targetPart then
		warn("[Tutorial] Failed to create beam")
		return
	end

	-- Cleanup helper
	local cleaned = false
	local function cleanup()
		if cleaned then return end
		cleaned = true
		if playerAttachment and playerAttachment.Parent then playerAttachment:Destroy() end
		if targetPart and targetPart.Parent then targetPart:Destroy() end
	end

	-- Update loop
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		-- Check if player selected a vehicle
		if hasSpawnedCar() then
			connection:Disconnect()
			cleanup()
			return
		end

		-- Check if beam/attachment was destroyed externally (teleport, etc.)
		if not playerAttachment or not playerAttachment.Parent then
			connection:Disconnect()
			cleanup()
			return
		end

		-- Update beam target
		local nearestSpawn = getNearestSpawn()
		if nearestSpawn and targetPart and targetPart.Parent then
			targetPart.Position = nearestSpawn.Position + Vector3.new(0, 3, 0)
		end
	end)

	-- Cleanup on character death/removal
	character:WaitForChild("Humanoid").Died:Connect(function()
		if connection then connection:Disconnect() end
		cleanup()
	end)
end

-- Start tutorial on first join only
task.spawn(function()
	-- Small delay to let everything load
	task.wait(2)
	runTutorial()
end)
