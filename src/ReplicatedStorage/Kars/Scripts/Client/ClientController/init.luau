--[[
	ClientController.luau

	Orchestrates client-side kart control: input, camera, speedometer, and animations.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- script = ClientController folder, script.Parent = Client, script.Parent.Parent = Scripts
local Scripts = script.Parent.Parent
local Constants = require(Scripts.Constants)
local Controller = require(Scripts.Controller)
local TreadController = require(Scripts.TreadController)
local Camera = require(script.Parent.Camera)
local Speedometer = require(script.Parent.Speedometer)
local setJumpingEnabled = require(script.setJumpingEnabled)
local disconnectAndClear = require(script.Parent.disconnectAndClear)
local CurrentCar = require(script.Parent.CurrentCar)

-- Client-side Redresser (moved from server - client owns physics)
local Redresser = require(script.Parent.Redresser)

local ClientController = {}

function ClientController.init(car: Model)
	local player = Players.LocalPlayer

	-- Initialize Redresser on client (runs flip detection loop)
	Redresser.init(car)

	local driverSeat = car:FindFirstChild("DriverSeat")
	if not driverSeat then return end

	local engine = car:FindFirstChild("Engine")
	if not engine then return end

	local remotes = car:FindFirstChild("Remotes")
	if not remotes then return end
	local setNitroEnabledRemote = remotes:FindFirstChild("SetNitroEnabled")

	local animations = car:FindFirstChild("Animations")
	local driveAnimation = animations and animations:FindFirstChild("DriveAnimation")

	local inputs = car:FindFirstChild("Inputs")
	if not inputs then return end

	-- Create controller instance for this car
	local controller = Controller.new(car)

	-- Create tread controllers if tracks exist
	local treadControllers = {}
	local tracksFolder = car:FindFirstChild("Tracks")
	if tracksFolder then
		for _, track in tracksFolder:GetChildren() do
			if track:IsA("Model") then
				table.insert(treadControllers, TreadController.new(track))
			end
		end
	end

	-- Initialize Input module with car reference
	local Input = require(script.Parent.Input)
	Input.init(car)

	local isControlling = false
	local connections = {}
	local lifecycleConnections = {}
	local driveAnimationTrack = nil

	-- Enable the client modules and Controller update loop
	local function startControlling()
		if isControlling then return end
		isControlling = true

		-- Set the current car for other modules to access
		CurrentCar.set(car)

		-- Stop the player from jumping out the seat
		local character = player.Character
		if character then
			setJumpingEnabled(character, false)

			-- Play the driving animation
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid and driveAnimation then
				local animator = humanoid:FindFirstChildOfClass("Animator")
				if animator then
					driveAnimationTrack = animator:LoadAnimation(driveAnimation)
					driveAnimationTrack:Play()
				end
			end
		end

		-- Connect the Controller's update function to RunService.Stepped
		table.insert(
			connections,
			RunService.Stepped:Connect(function(_, deltaTime: number)
				controller:update(deltaTime)

				-- Update tread controllers with wheel angular velocity
				if #treadControllers > 0 then
					-- Get angular velocity from one of the wheel motors
					local wheelAngularVel = engine.WheelFRMotor and engine.WheelFRMotor.AngularVelocity or 0
					for _, treadController in treadControllers do
						treadController:update(deltaTime, wheelAngularVel)
					end
				end
			end)
		)

		-- Enable replication for the nitro audio and VFX
		if setNitroEnabledRemote then
			table.insert(
				connections,
				engine:GetAttributeChangedSignal(Constants.NITRO_ENABLED_ATTRIBUTE):Connect(function()
					local isNitroEnabled = engine:GetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE)
					setNitroEnabledRemote:FireServer(isNitroEnabled)
				end)
			)
		end

		-- Enable the client modules
		Camera:enable()
		Input:enable()
		Speedometer:enable()
	end

	-- Disable the client modules and Controller update loop
	local function stopControlling()
		if not isControlling then return end
		isControlling = false

		-- Clear the current car
		CurrentCar.set(nil)

		-- Disable the client modules
		Camera:disable()
		Input:disable()
		Speedometer:disable()

		-- Disconnect event connections
		disconnectAndClear(connections)

		-- Reset the car Controller
		if car:IsDescendantOf(game) then
			controller:reset()
		end

		-- Reenable jumping for the player
		local character = player.Character
		if character then
			setJumpingEnabled(character, true)
		end

		-- Stop the driving animation
		if driveAnimationTrack then
			driveAnimationTrack:Stop()
			driveAnimationTrack = nil
		end
	end

	-- Call startControlling() or stopControlling() if the player enters or exits the seat
	local function onOccupantChanged()
		local isOccupiedByLocalPlayer = false

		local humanoid = driverSeat.Occupant
		if humanoid then
			local character = humanoid.Parent
			local playerInSeat = Players:GetPlayerFromCharacter(character)
			if playerInSeat == player then
				isOccupiedByLocalPlayer = true
			end
		end

		if isOccupiedByLocalPlayer then
			startControlling()
		else
			stopControlling()
		end
	end

	-- Handle car destruction
	table.insert(lifecycleConnections, car.AncestryChanged:Connect(function()
		if not car:IsDescendantOf(game) then
			stopControlling()
			-- Clean up controller and lifecycle connections
			controller:destroy()
			for _, treadController in treadControllers do
				treadController:destroy()
			end
			disconnectAndClear(lifecycleConnections)
		end
	end))

	table.insert(lifecycleConnections, driverSeat:GetPropertyChangedSignal("Occupant"):Connect(onOccupantChanged))

	-- Check initial occupant state
	onOccupantChanged()
end

return ClientController
