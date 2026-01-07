-- Death Effects: Ragdoll body + Camera orbits around nearest node
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- Get nodes folder
local nodesFolder = workspace:FindFirstChild("nodes")

local isDeadCameraActive = false
local orbitConnection = nil
local originalCameraType = nil
local deathProcessed = false

-- Get the player's last node (from attribute set by server)
local function getLastNode(): BasePart?
	if not nodesFolder then return nil end

	local nodeNum = player:GetAttribute("node")
	if not nodeNum then return nil end

	-- Find node by name (node names are numbers like "0", "1", "2"...)
	local node = nodesFolder:FindFirstChild(tostring(nodeNum))
	if node and node:IsA("BasePart") then
		return node
	end

	return nil
end

-- Convert character to ragdoll (rigid body, doesn't break apart)
local function enableRagdoll(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end

	-- Disable humanoid states to prevent default death animation
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	humanoid.AutoRotate = false

	-- Convert Motor6Ds to BallSocketConstraints for ragdoll effect
	for _, motor in character:GetDescendants() do
		if motor:IsA("Motor6D") and motor.Part0 and motor.Part1 then
			-- Skip the root motor (HumanoidRootPart to LowerTorso)
			if motor.Part0.Name == "HumanoidRootPart" or motor.Part1.Name == "HumanoidRootPart" then
				continue
			end

			-- Create attachment points
			local attachment0 = Instance.new("Attachment")
			attachment0.Name = "RagdollAttachment0"
			attachment0.CFrame = motor.C0
			attachment0.Parent = motor.Part0

			local attachment1 = Instance.new("Attachment")
			attachment1.Name = "RagdollAttachment1"
			attachment1.CFrame = motor.C1
			attachment1.Parent = motor.Part1

			-- Create ball socket constraint
			local ballSocket = Instance.new("BallSocketConstraint")
			ballSocket.Name = "RagdollConstraint"
			ballSocket.Attachment0 = attachment0
			ballSocket.Attachment1 = attachment1
			ballSocket.LimitsEnabled = true
			ballSocket.TwistLimitsEnabled = true
			ballSocket.UpperAngle = 45
			ballSocket.TwistLowerAngle = -45
			ballSocket.TwistUpperAngle = 45
			ballSocket.Parent = motor.Part0

			-- Disable the motor
			motor.Enabled = false
		end
	end

	-- Make all parts collidable and affected by physics
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = true
		end
	end
end

-- Start camera orbit around a node
local function startCameraOrbit(nodePosition: Vector3)
	if isDeadCameraActive then return end
	isDeadCameraActive = true

	-- Store original camera type
	originalCameraType = camera.CameraType
	camera.CameraType = Enum.CameraType.Scriptable

	local orbitAngle = 0
	local orbitRadius = 30
	local orbitHeight = 15
	local orbitSpeed = 0.3 -- radians per second

	orbitConnection = RunService.RenderStepped:Connect(function(dt)
		orbitAngle = orbitAngle + (orbitSpeed * dt)

		local x = math.cos(orbitAngle) * orbitRadius
		local z = math.sin(orbitAngle) * orbitRadius

		local cameraPosition = nodePosition + Vector3.new(x, orbitHeight, z)
		camera.CFrame = CFrame.new(cameraPosition, nodePosition)
	end)
end

-- Stop camera orbit and restore normal camera
local function stopCameraOrbit()
	if orbitConnection then
		orbitConnection:Disconnect()
		orbitConnection = nil
	end

	if not isDeadCameraActive then return end
	isDeadCameraActive = false
	deathProcessed = false

	-- Restore camera to follow the player
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = nil -- Will auto-set to humanoid
end

-- Handle character death
local function onCharacterAdded(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then return end

	-- Stop any existing orbit when new character spawns
	stopCameraOrbit()

	-- Set camera to follow new humanoid
	camera.CameraSubject = humanoid
	camera.CameraType = Enum.CameraType.Custom

	humanoid.Died:Connect(function()
		-- Prevent multiple death processing
		if deathProcessed then return end
		deathProcessed = true

		-- Get position before ragdoll
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		local deathPosition = rootPart and rootPart.Position or character:GetPivot().Position

		-- Enable ragdoll
		enableRagdoll(character)

		-- Find last node player was at and orbit around it
		local lastNode = getLastNode()
		if lastNode then
			startCameraOrbit(lastNode.Position)
		else
			startCameraOrbit(deathPosition)
		end
	end)
end

-- Connect to character events
if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)

-- Also stop orbit when character is removed (respawn)
player.CharacterRemoving:Connect(function()
	stopCameraOrbit()
end)
