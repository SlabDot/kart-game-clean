--[[
	kartClient.client.luau

	Handles client-side kart initialization when player enters a kart.
	This script runs in StarterPlayerScripts and listens for seat changes.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

-- Get the shared modules
local Kars = ReplicatedStorage:WaitForChild("Kars", 10)
if not Kars then
	warn("[KartClient] ERROR: ReplicatedStorage.Kars not found!")
	return
end

local Scripts = Kars:WaitForChild("Scripts", 5)
if not Scripts then
	warn("[KartClient] ERROR: ReplicatedStorage.Kars.Scripts not found!")
	return
end

-- Require modules
local ClientController = require(Scripts.Client.ClientController)
local FX = require(Scripts.Client.FX)

-- Track which karts we've initialized and their cleanup functions
local initializedKarts: {[Model]: boolean} = {}
local kartCleanups: {[Model]: () -> ()} = {}

-- Initialize a kart for the client
local function initializeKart(kart: Model)
	if initializedKarts[kart] then
		return -- Already initialized
	end

	initializedKarts[kart] = true

	local fxCleanup = nil
	local success, err = pcall(function()
		ClientController.init(kart)
		fxCleanup = FX.init(kart)
	end)

	if not success then
		warn("[KartClient] Error initializing", kart.Name, "-", err)
		initializedKarts[kart] = nil -- Allow retry
		return
	end

	-- Store cleanup function
	if fxCleanup then
		kartCleanups[kart] = fxCleanup
	end

	-- Clean up when kart is destroyed
	kart.Destroying:Connect(function()
		if kartCleanups[kart] then
			kartCleanups[kart]()
			kartCleanups[kart] = nil
		end
		initializedKarts[kart] = nil
	end)
end

-- Check if a model is a kart
local function isKart(model: Instance): boolean
	if not model:IsA("Model") then return false end
	-- Karts are named kart_something
	if not model.Name:match("^kart_") then return false end
	-- Must have required parts
	if not model:FindFirstChild("DriverSeat") then return false end
	if not model:FindFirstChild("Engine") then return false end
	return true
end

-- Get the kart the player is sitting in
local function getKartFromSeat(seat: Seat?): Model?
	if not seat then return nil end
	local model = seat:FindFirstAncestorOfClass("Model")
	if model and isKart(model) then
		return model
	end
	return nil
end

-- Clean up all kart sounds and reset tracking
local function cleanupAllKarts()
	for kart, cleanup in pairs(kartCleanups) do
		pcall(cleanup)
		kartCleanups[kart] = nil
		initializedKarts[kart] = nil -- Also clear initialized flag so kart can be re-initialized
	end
end

-- Handle when player's character is added
local function onCharacterAdded(character: Model)
	-- Clean up any sounds from previous character (in case death cleanup didn't fire)
	cleanupAllKarts()

	local humanoid = character:WaitForChild("Humanoid", 5)
	if not humanoid then return end

	-- Debounce to prevent double cleanup
	local deathHandled = false

	-- Clean up sounds when player dies
	local function onDeath()
		if deathHandled then return end
		deathHandled = true

		-- Unsit the player (removes from kart seat)
		pcall(function()
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		end)

		-- Clean up all kart sounds immediately
		cleanupAllKarts()
	end

	-- Trigger on Died event
	humanoid.Died:Connect(onDeath)

	-- Also trigger when health hits 0 (death screen appears)
	humanoid:GetPropertyChangedSignal("Health"):Connect(function()
		if humanoid.Health <= 0 then
			onDeath()
		end
	end)

	-- Listen for seat changes
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		local seat = humanoid.SeatPart
		local kart = getKartFromSeat(seat)

		if kart then
			initializeKart(kart)
		end
	end)

	-- Check if already in a seat
	if humanoid.SeatPart then
		local kart = getKartFromSeat(humanoid.SeatPart)
		if kart then
			initializeKart(kart)
		end
	end
end

-- Connect to character events
if player.Character then
	onCharacterAdded(player.Character)
end
player.CharacterAdded:Connect(onCharacterAdded)
