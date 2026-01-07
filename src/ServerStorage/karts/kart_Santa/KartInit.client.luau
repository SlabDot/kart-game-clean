--[[
	KartInit.client.luau

	Client-side initialization script for karts.
	This tiny script should be placed in each kart model in ServerStorage.
	It requires the shared modules from ReplicatedStorage and initializes them with this kart.

	INSTRUCTIONS:
	1. Copy this script into each kart model in ServerStorage
	2. Delete the old Scripts folder from each kart
	3. The shared modules in ReplicatedStorage.Kars.Scripts will handle everything
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

print("[KartInit.client] Script started for:", script.Parent.Name)

-- Get the kart model (this script's parent)
local car = script.Parent

-- Check if Kars folder exists
local Kars = ReplicatedStorage:FindFirstChild("Kars")
if not Kars then
	warn("[KartInit.client] ERROR: ReplicatedStorage.Kars not found!")
	return
end

local Scripts = Kars:FindFirstChild("Scripts")
if not Scripts then
	warn("[KartInit.client] ERROR: ReplicatedStorage.Kars.Scripts not found!")
	return
end

print("[KartInit.client] Found Scripts folder, requiring modules...")

-- Require shared client modules from ReplicatedStorage
-- NOTE: FX.init is handled by StarterPlayerScripts/client/kartClient.client.luau
-- to avoid duplicate sound initialization
local success, err = pcall(function()
	local ClientController = require(Scripts.Client.ClientController)
	print("[KartInit.client] Loaded ClientController")

	-- Initialize client controller with this kart
	print("[KartInit.client] Initializing modules for:", car.Name)

	ClientController.init(car)
	print("[KartInit.client] ClientController.init done")
end)

if not success then
	warn("[KartInit.client] ERROR:", err)
else
	print("[KartInit.client] SUCCESS - Client initialized for:", car.Name)
end
