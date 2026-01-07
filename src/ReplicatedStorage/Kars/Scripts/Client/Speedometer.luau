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

-- Update the speedometer dial and nitro bar
local function update()
	local chassis = CurrentCar.chassis
	local engine = CurrentCar.engine
	if not chassis or not engine or not gui then return end

	local speedometer = gui:FindFirstChild("Speedometer")
	if not speedometer then return end

	-- Update UI size
	local uiScale = speedometer:FindFirstChild("UIScale")
	if uiScale then
		local minScreenSize = math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
		local isSmallScreen = minScreenSize < Constants.UI_SMALL_SCREEN_THRESHOLD
		uiScale.Scale = if isSmallScreen then Constants.UI_SMALL_SCREEN_SCALE else 1
	end

	-- Update speedometer dial
	local speedLabel = speedometer:FindFirstChild("SpeedLabel")
	if speedLabel then
		local speed = chassis.AssemblyLinearVelocity.Magnitude
		local milesPerHour = Units.studsPerSecondToMilesPerHour(speed)
		speedLabel.Text = tostring(math.round(milesPerHour))
	end

	-- Update the nitro meter
	local nitroBar = speedometer:FindFirstChild("NitroBar")
	if nitroBar then
		local nitro = engine:GetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE) or 1
		nitroBar.Size = UDim2.fromScale(nitro, 1)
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
end

return Speedometer
