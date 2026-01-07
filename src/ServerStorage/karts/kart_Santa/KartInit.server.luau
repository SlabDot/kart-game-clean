--[[
	KartInit.server.luau

	Server-side initialization script for karts.
	This tiny script should be placed in each kart model in ServerStorage.
	It requires the shared modules from ReplicatedStorage and initializes them with this kart.

	INSTRUCTIONS:
	1. Copy this script into each kart model in ServerStorage
	2. Delete the old Scripts folder from each kart
	3. The shared modules in ReplicatedStorage.Kars.Scripts will handle everything
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

print("[KartInit.server] Script started for:", script.Parent.Name)

-- Get the kart model (this script's parent)
local car = script.Parent

-- Check if Kars folder exists
local Kars = ReplicatedStorage:FindFirstChild("Kars")
if not Kars then
	warn("[KartInit.server] ERROR: ReplicatedStorage.Kars not found!")
	return
end

local Scripts = Kars:FindFirstChild("Scripts")
if not Scripts then
	warn("[KartInit.server] ERROR: ReplicatedStorage.Kars.Scripts not found!")
	return
end

print("[KartInit.server] Found Scripts folder, requiring modules...")

-- Require shared server modules from ReplicatedStorage
local success, err = pcall(function()
	local Replication = require(Scripts.Server.Replication)
	print("[KartInit.server] Loaded Replication")

	local Occupant = require(Scripts.Server.Occupant)
	print("[KartInit.server] Loaded Occupant")

	local Redresser = require(Scripts.Server.Redresser)
	print("[KartInit.server] Loaded Redresser")

	local ConstraintUpdater = require(Scripts.Server.ConstraintUpdater)
	print("[KartInit.server] Loaded ConstraintUpdater")

	-- Initialize all server modules with this kart
	print("[KartInit.server] Initializing modules for:", car.Name)
	Replication.init(car)
	print("[KartInit.server] Replication.init done")

	Occupant.init(car)
	print("[KartInit.server] Occupant.init done")

	Redresser.init(car)
	print("[KartInit.server] Redresser.init done")

	ConstraintUpdater.init(car)
	print("[KartInit.server] ConstraintUpdater.init done")
end)

if not success then
	warn("[KartInit.server] ERROR:", err)
else
	print("[KartInit.server] SUCCESS - Server initialized for:", car.Name)
end
