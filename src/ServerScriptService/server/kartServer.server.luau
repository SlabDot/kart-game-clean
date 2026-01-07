--[[
	kartServer.server.luau

	Handles server-side kart initialization when karts are added to workspace.
	Centralizes all server kart logic - no need for scripts inside each kart.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Get the shared modules
local Kars = ReplicatedStorage:WaitForChild("Kars", 10)
if not Kars then
	warn("[KartServer] ERROR: ReplicatedStorage.Kars not found!")
	return
end

local Scripts = Kars:WaitForChild("Scripts", 5)
if not Scripts then
	warn("[KartServer] ERROR: ReplicatedStorage.Kars.Scripts not found!")
	return
end

-- Require server modules
local Replication = require(Scripts.Server.Replication)
local Occupant = require(Scripts.Server.Occupant)
local ConstraintUpdater = require(Scripts.Server.ConstraintUpdater)

-- Track initialized karts to prevent duplicates
local initializedKarts: {[Model]: boolean} = {}

-- Check if a model is a kart
local function isKart(model: Instance): boolean
	if not model:IsA("Model") then return false end
	-- Karts are named kart_something
	if not model.Name:match("^kart_") then return false end
	-- Must have required parts
	if not model:FindFirstChild("DriverSeat") then return false end
	if not model:FindFirstChild("Engine") then return false end
	if not model:FindFirstChild("Chassis") then return false end
	return true
end

-- Initialize a kart
local function initializeKart(kart: Model)
	if initializedKarts[kart] then
		return -- Already initialized
	end

	initializedKarts[kart] = true

	local success, err = pcall(function()
		Replication.init(kart)
		Occupant.init(kart)
		ConstraintUpdater.init(kart)
	end)

	if not success then
		warn("[KartServer] Error initializing", kart.Name, "-", err)
		initializedKarts[kart] = nil -- Allow retry
		return
	end

	-- Clean up tracking when kart is destroyed
	kart.Destroying:Connect(function()
		initializedKarts[kart] = nil
	end)
end

-- Listen for karts added to workspace
workspace.ChildAdded:Connect(function(child)
	if isKart(child) then
		initializeKart(child)
	end
end)

-- Initialize any karts already in workspace
for _, child in workspace:GetChildren() do
	if isKart(child) then
		initializeKart(child)
	end
end
