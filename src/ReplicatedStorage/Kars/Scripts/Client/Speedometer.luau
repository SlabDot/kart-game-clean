local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- script.Parent = Client, script.Parent.Parent = Scripts
local Scripts = script.Parent.Parent
local Constants = require(Scripts.Constants)
local Units = require(Scripts.Units)
local CurrentCar = require(script.Parent.CurrentCar)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local driveUI = ReplicatedStorage:FindFirstChild("DriveUI")
local guiTemplate = driveUI and driveUI:FindFirstChild("SpeedometerGui")

local enabled = false
local gui = nil
local heartbeatConnection = nil

-- Mobile optimization: Cache GUI element references and throttle updates
local SPEEDOMETER_UPDATE_INTERVAL = 6 -- Only update every N frames (~10 FPS for UI)
local updateFrame = 0
local cachedSpeedometer = nil
local cachedSpeedLabel = nil
local cachedNitroBar = nil
local cachedUIScale = nil
local lastSpeed = -1

-- Update the speedometer dial and nitro bar
local function update()
	-- Throttle updates for mobile performance (UI doesn't need 60fps)
	updateFrame = updateFrame + 1
	if updateFrame < SPEEDOMETER_UPDATE_INTERVAL then return end
	updateFrame = 0

	local chassis = CurrentCar.chassis
	local engine = CurrentCar.engine
	if not chassis or not engine or not gui then return end

	-- Use cached references (avoid FindFirstChild every frame)
	if not cachedSpeedometer then
		cachedSpeedometer = gui:FindFirstChild("Speedometer")
		if cachedSpeedometer then
			cachedSpeedLabel = cachedSpeedometer:FindFirstChild("SpeedLabel")
			cachedNitroBar = cachedSpeedometer:FindFirstChild("NitroBar")
			cachedUIScale = cachedSpeedometer:FindFirstChild("UIScale")
		end
	end
	if not cachedSpeedometer then return end

	-- Update UI size (only when needed - screen size rarely changes)
	if cachedUIScale then
		local minScreenSize = math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		local isSmallScreen = minScreenSize < Constants.UI_SMALL_SCREEN_THRESHOLD
		cachedUIScale.Scale = if isSmallScreen then Constants.UI_SMALL_SCREEN_SCALE else 1
	end

	-- Update speedometer dial (only if speed changed significantly)
	if cachedSpeedLabel then
		local speed = chassis.AssemblyLinearVelocity.Magnitude
		local milesPerHour = math.round(Units.studsPerSecondToMilesPerHour(speed))
		if milesPerHour ~= lastSpeed then
			lastSpeed = milesPerHour
			cachedSpeedLabel.Text = tostring(milesPerHour)
		end
	end

	-- Update the nitro meter
	if cachedNitroBar then
		local nitro = engine:GetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE) or 1
		cachedNitroBar.Size = UDim2.fromScale(nitro, 1)
	end
end

local Speedometer = {}

function Speedometer:enable()
	if enabled then
		return
	end
	if not guiTemplate then
		warn("[Speedometer] SpeedometerGui template not found")
		return
	end
	enabled = true

	local newGui = guiTemplate:Clone()
	newGui.Parent = playerGui
	gui = newGui

	heartbeatConnection = RunService.Heartbeat:Connect(update)
end

function Speedometer:disable()
	if not enabled then
		return
	end
	enabled = false

	if heartbeatConnection then
		heartbeatConnection:Disconnect()
		heartbeatConnection = nil
	end

	if gui then
		gui:Destroy()
		gui = nil
	end

	-- Clear cached references for next enable
	cachedSpeedometer = nil
	cachedSpeedLabel = nil
	cachedNitroBar = nil
	cachedUIScale = nil
	updateFrame = 0
	lastSpeed = -1
end

return Speedometer
