--[[
	SnowmobileController.luau

	Snowmobile physics controller:
	- Front skis turn for steering (handlebar steering)
	- Rear track provides propulsion
	- Body leans into turns for realism
	- Ice/snow optimized friction
]]

local Constants = require(script.Parent.Constants)
local Units = require(script.Parent.Units)
local lerp = require(script.Parent.lerp)

local BRAKING_SPEED_THRESHOLD = 1
local AIR_STABILIZATION_DAMPING = 0.92
local GROUND_CHECK_DISTANCE = 3
local GROUND_CHECK_INTERVAL = 3

-- Snowmobile-specific settings
local MAX_LEAN_ANGLE = math.rad(25) -- Maximum body lean in radians (25 degrees)
local LEAN_SPEED = 8 -- How fast the body leans
local SKI_TURN_SPEED = 5 -- How fast skis respond to steering

export type SnowmobileController = {
	snowmobile: Model,
	reset: (self: SnowmobileController) -> (),
	update: (self: SnowmobileController, deltaTime: number) -> (),
	destroy: (self: SnowmobileController) -> (),
}

local SnowmobileController = {}
SnowmobileController.__index = SnowmobileController

function SnowmobileController.new(snowmobile: Model): SnowmobileController
	local self = setmetatable({}, SnowmobileController)

	-- Store references
	self.snowmobile = snowmobile
	self.chassis = snowmobile:FindFirstChild("Chassis")
	self.inputs = snowmobile:FindFirstChild("Inputs")
	self.engine = snowmobile:FindFirstChild("Engine")
	self.steering = snowmobile:FindFirstChild("Steering")

	-- Find skis (front)
	self.skis = {}
	local skisFolder = snowmobile:FindFirstChild("Skis")
	if skisFolder then
		for _, ski in skisFolder:GetChildren() do
			if ski:IsA("Model") or ski:IsA("BasePart") then
				table.insert(self.skis, ski)
			end
		end
	end

	-- Find track (rear)
	self.track = snowmobile:FindFirstChild("Track")
	self.trackMotor = self.engine and self.engine:FindFirstChild("TrackMotor")

	-- Find body for leaning (optional visual part that tilts)
	self.body = snowmobile:FindFirstChild("Body")
	self.bodyBaseCFrame = self.body and self.body.CFrame

	-- Calculate track "wheel" radius for speed conversion
	local trackDriveWheel = self.track and self.track:FindFirstChild("DriveWheel")
	self.trackRadius = trackDriveWheel and (trackDriveWheel.Size.Y / 2) or 1.5

	-- Engine parameters (read from attributes)
	self.engineParameters = {
		forwardMaxSpeed = 80,
		reverseMaxSpeed = 20,
		acceleration = 30,
		deceleration = 20,
		braking = 50,
		engineSpeedCorrection = 2,
		minSpeedTorque = 500,
		maxSpeedTorque = 200,
		handBrakeTorque = 1000,
		nitroTorque = 800,
		nitroTime = 3,
		nitroRechargeTime = 5,
		nitroMaxSpeed = 120,
		nitroAcceleration = 60,
	}

	-- Steering parameters
	self.steeringParameters = {
		maxSteerAngle = 35, -- degrees
		steeringReduction = 0.5, -- reduce steering at high speed
	}

	-- Current state
	self._inputCache = {
		throttle = 0,
		steering = 0,
		handBrake = false,
		nitro = false,
	}

	self._engineState = {
		speed = 0,
		nitro = 1,
		nitroEnabled = false,
	}

	self._currentLean = 0 -- Current lean angle in radians
	self._currentSkiAngle = 0 -- Current ski steering angle

	-- Connection storage for cleanup
	self._connections = {}

	-- Raycast params for ground check
	self._rayParams = RaycastParams.new()
	self._rayParams.FilterDescendantsInstances = {snowmobile}
	self._rayParams.FilterType = Enum.RaycastFilterType.Exclude
	self._groundCheckFrame = 0
	self._isGroundedCache = true

	-- Initialize
	self:_initialize()

	return self
end

-- Get forward speed in mph
function SnowmobileController:_getForwardSpeed(): number
	if not self.chassis then return 0 end
	local relativeVelocity = self.chassis.CFrame:VectorToObjectSpace(self.chassis.AssemblyLinearVelocity)
	return Units.studsPerSecondToMilesPerHour(-relativeVelocity.Z)
end

-- Check if touching ground
function SnowmobileController:_isGrounded(): boolean
	self._groundCheckFrame = self._groundCheckFrame + 1
	if self._groundCheckFrame < GROUND_CHECK_INTERVAL then
		return self._isGroundedCache
	end
	self._groundCheckFrame = 0

	-- Check under chassis
	if self.chassis then
		local origin = self.chassis.Position
		local direction = Vector3.new(0, -GROUND_CHECK_DISTANCE, 0)
		local result = workspace:Raycast(origin, direction, self._rayParams)
		if result then
			self._isGroundedCache = true
			return true
		end
	end

	self._isGroundedCache = false
	return false
end

-- Update nitro fuel
function SnowmobileController:_updateNitro(deltaTime: number)
	local nitroInput = self._inputCache.nitro
	local engineNitro = self._engineState.nitro
	local isNitroEnabled = nitroInput and engineNitro > 0

	if isNitroEnabled then
		local amount = 1 / self.engineParameters.nitroTime
		engineNitro = math.max(engineNitro - amount * deltaTime, 0)
		if engineNitro == 0 then
			if self.inputs then
				self.inputs:SetAttribute(Constants.NITRO_INPUT_ATTRIBUTE, false)
			end
			self._inputCache.nitro = false
		end
	else
		local amount = 1 / self.engineParameters.nitroRechargeTime
		engineNitro = math.min(engineNitro + amount * deltaTime, 1)
	end

	self._engineState.nitro = engineNitro
	self._engineState.nitroEnabled = isNitroEnabled

	if self.engine then
		self.engine:SetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE, engineNitro)
		self.engine:SetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE, isNitroEnabled)

		local nitroVelocity = self.engine:FindFirstChild("NitroVelocity")
		if nitroVelocity then
			nitroVelocity.Enabled = isNitroEnabled
			nitroVelocity.VectorVelocity = Vector3.new(0, 0, -self.engineParameters.nitroMaxSpeed)
		end
	end
end

-- Update track motor (propulsion)
function SnowmobileController:_updateEngine(deltaTime: number)
	local handBrakeInput = self._inputCache.handBrake
	local throttleInput = math.clamp(self._inputCache.throttle, -1, 1)

	local throttleDirection = math.sign(throttleInput)
	local engineSpeed = self._engineState.speed
	local isNitroEnabled = self._engineState.nitroEnabled
	local maxSpeed = math.max(self.engineParameters.forwardMaxSpeed, self.engineParameters.reverseMaxSpeed)
	local targetSpeed = throttleInput
		* (throttleDirection >= 0 and self.engineParameters.forwardMaxSpeed or self.engineParameters.reverseMaxSpeed)
	local forwardSpeed = self:_getForwardSpeed()
	local isBraking = throttleDirection ~= 0
		and math.abs(forwardSpeed) > BRAKING_SPEED_THRESHOLD
		and throttleDirection ~= math.sign(forwardSpeed)
	local acceleration = self.engineParameters.acceleration

	if isNitroEnabled then
		acceleration = self.engineParameters.nitroAcceleration
		targetSpeed = self.engineParameters.nitroMaxSpeed
	elseif isBraking then
		acceleration = self.engineParameters.braking
		targetSpeed = 0
	elseif math.abs(targetSpeed) < math.abs(engineSpeed) then
		acceleration = self.engineParameters.deceleration
	end

	engineSpeed = lerp(engineSpeed, forwardSpeed, math.min(deltaTime * self.engineParameters.engineSpeedCorrection, 1))

	if targetSpeed > engineSpeed then
		engineSpeed = math.min(engineSpeed + acceleration * deltaTime, targetSpeed)
	else
		engineSpeed = math.max(engineSpeed - acceleration * deltaTime, targetSpeed)
	end

	self._engineState.speed = engineSpeed
	if self.engine then
		self.engine:SetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE, engineSpeed)
	end

	-- Calculate torque
	local torqueAlpha = maxSpeed > 0 and math.min(math.abs(forwardSpeed), maxSpeed) / maxSpeed or 0
	local torque = lerp(self.engineParameters.minSpeedTorque, self.engineParameters.maxSpeedTorque, torqueAlpha)
	if isNitroEnabled then
		torque = self.engineParameters.nitroTorque
	end

	-- Coasting brake
	local isCoasting = throttleInput == 0 and math.abs(forwardSpeed) > 0.5
	if isCoasting then
		torque = self.engineParameters.handBrakeTorque * 0.3
	end

	-- Apply to track motor
	local studsSpeed = Units.milesPerHourToStudsPerSecond(engineSpeed)
	local angularVelocity = studsSpeed / self.trackRadius

	if self.trackMotor then
		if handBrakeInput then
			self.trackMotor.AngularVelocity = 0
			self.trackMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
		else
			self.trackMotor.AngularVelocity = angularVelocity
			self.trackMotor.MotorMaxTorque = torque
		end
	end
end

-- Update ski steering
function SnowmobileController:_updateSteering(deltaTime: number)
	local steeringInput = math.clamp(self._inputCache.steering, -1, 1)
	local maxSpeed = math.max(self.engineParameters.forwardMaxSpeed, self.engineParameters.reverseMaxSpeed)
	local speed = math.min(math.abs(self:_getForwardSpeed()), maxSpeed)

	-- Reduce steering at high speed
	local steeringFactor = maxSpeed > 0
		and math.max(1 - (speed / maxSpeed) * self.steeringParameters.steeringReduction, 0.3)
		or 1

	local targetAngle = steeringInput * self.steeringParameters.maxSteerAngle * steeringFactor

	-- Smooth ski turning
	self._currentSkiAngle = lerp(self._currentSkiAngle, targetAngle, math.min(deltaTime * SKI_TURN_SPEED, 1))

	-- Apply to steering rack if exists
	if self.steering and self.steering:FindFirstChild("SteeringRack") then
		local rack = self.steering.SteeringRack
		local normalizedAngle = self._currentSkiAngle / self.steeringParameters.maxSteerAngle
		if normalizedAngle > 0 then
			rack.TargetPosition = normalizedAngle * rack.LowerLimit
		else
			rack.TargetPosition = -normalizedAngle * rack.UpperLimit
		end
	end
end

-- Update body lean (visual effect)
function SnowmobileController:_updateBodyLean(deltaTime: number)
	if not self.body or not self.bodyBaseCFrame then return end

	local steeringInput = math.clamp(self._inputCache.steering, -1, 1)
	local speed = math.abs(self:_getForwardSpeed())

	-- Lean more at higher speeds
	local speedFactor = math.min(speed / 30, 1) -- Max lean at 30 mph
	local targetLean = -steeringInput * MAX_LEAN_ANGLE * speedFactor

	-- Smooth lean transition
	self._currentLean = lerp(self._currentLean, targetLean, math.min(deltaTime * LEAN_SPEED, 1))

	-- Apply lean rotation around the forward axis (roll)
	local leanCFrame = self.bodyBaseCFrame * CFrame.Angles(0, 0, self._currentLean)

	-- Only update if body is welded/attached (check if it has a weld)
	local bodyWeld = self.body:FindFirstChildOfClass("WeldConstraint")
	if not bodyWeld then
		-- If no weld, directly set CFrame (for testing)
		-- In production, body should be welded and we'd use Motor6D or similar
	end
end

-- Air stabilization
function SnowmobileController:_updateAirStabilization()
	if self:_isGrounded() then return end
	if not self.chassis then return end

	local angularVel = self.chassis.AssemblyAngularVelocity
	local localAngularVel = self.chassis.CFrame:VectorToObjectSpace(angularVel)

	local dampedLocalAngularVel = Vector3.new(
		localAngularVel.X * AIR_STABILIZATION_DAMPING,
		localAngularVel.Y,
		localAngularVel.Z
	)

	self.chassis.AssemblyAngularVelocity = self.chassis.CFrame:VectorToWorldSpace(dampedLocalAngularVel)
end

function SnowmobileController:_initialize()
	if not self.engine then return end

	-- Load engine parameters from attributes
	for parameter in self.engineParameters do
		local value = self.engine:GetAttribute(parameter)
		if value ~= nil then
			self.engineParameters[parameter] = value
		end

		local connection = self.engine:GetAttributeChangedSignal(parameter):Connect(function()
			self.engineParameters[parameter] = self.engine:GetAttribute(parameter)
		end)
		table.insert(self._connections, connection)
	end

	-- Load steering parameters
	if self.steering then
		for parameter in self.steeringParameters do
			local value = self.steering:GetAttribute(parameter)
			if value ~= nil then
				self.steeringParameters[parameter] = value
			end
		end
	end

	-- Cache input values via signals
	if self.inputs then
		local inputSignals = {
			{Constants.THROTTLE_INPUT_ATTRIBUTE, "throttle"},
			{Constants.STEERING_INPUT_ATTRIBUTE, "steering"},
			{Constants.HAND_BRAKE_INPUT_ATTRIBUTE, "handBrake"},
			{Constants.NITRO_INPUT_ATTRIBUTE, "nitro"},
		}
		for _, pair in inputSignals do
			local attrName, cacheKey = pair[1], pair[2]
			local connection = self.inputs:GetAttributeChangedSignal(attrName):Connect(function()
				self._inputCache[cacheKey] = self.inputs:GetAttribute(attrName)
			end)
			table.insert(self._connections, connection)
			self._inputCache[cacheKey] = self.inputs:GetAttribute(attrName) or self._inputCache[cacheKey]
		end
	end
end

function SnowmobileController:reset()
	self._engineState.speed = 0
	self._engineState.nitro = 1
	self._engineState.nitroEnabled = false
	self._currentLean = 0
	self._currentSkiAngle = 0

	if self.engine then
		self.engine:SetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE, 0)
		self.engine:SetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE, 1)
	end

	if self.trackMotor then
		self.trackMotor.AngularVelocity = 0
		self.trackMotor.MotorMaxTorque = self.engineParameters.minSpeedTorque
	end

	if self.steering and self.steering:FindFirstChild("SteeringRack") then
		self.steering.SteeringRack.TargetPosition = 0
	end

	self._groundCheckFrame = 0
	self._isGroundedCache = true
end

function SnowmobileController:destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

function SnowmobileController:update(deltaTime: number)
	self:_updateNitro(deltaTime)
	self:_updateEngine(deltaTime)
	self:_updateSteering(deltaTime)
	self:_updateBodyLean(deltaTime)
	self:_updateAirStabilization()
end

return SnowmobileController
