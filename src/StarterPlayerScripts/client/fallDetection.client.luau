-- Fall detection: Kill player if ungrounded for too long
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local FALL_TIME_THRESHOLD = 1.5 -- seconds without ground contact before death
local RAYCAST_DISTANCE = 25 -- studs to check for ground below

local ungroundedTime = 0
local running = true

-- Stop when player leaves (prevents shutdown deadline errors)
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		running = false
	end
end)

local function getVehicle(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return nil end

	local seated = humanoid.SeatPart
	if seated then
		-- Find the vehicle model (go up until we find a Model or hit workspace)
		local current = seated.Parent
		while current and current ~= workspace do
			if current:IsA("Model") then
				return current
			end
			current = current.Parent
		end
	end
	return nil
end

local function isGrounded(character)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return true end -- assume grounded if no root

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude

	-- Filter out character AND vehicle if in one
	local filterList = {character}
	local vehicle = getVehicle(character)
	if vehicle then
		table.insert(filterList, vehicle)
	end
	raycastParams.FilterDescendantsInstances = filterList

	local result = workspace:Raycast(rootPart.Position, Vector3.new(0, -RAYCAST_DISTANCE, 0), raycastParams)
	return result ~= nil
end

RunService.Heartbeat:Connect(function(dt)
	if not running then return end

	local character = player.Character
	if not character then return end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		ungroundedTime = 0
		return
	end

	if isGrounded(character) then
		ungroundedTime = 0
	else
		ungroundedTime += dt

		if ungroundedTime >= FALL_TIME_THRESHOLD then
			humanoid.Health = 0
			ungroundedTime = 0
		end
	end
end)
