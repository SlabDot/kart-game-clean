--[[
	Controller.luau

	Core kart physics controller - handles engine, steering, wheels, and nitro.
	Reads all parameters from kart attributes.
]]

local Constants = require(script.Parent.Constants)
local Units = require(script.Parent.Units)
local lerp = require(script.Parent.lerp)

local BRAKING_SPEED_THRESHOLD = 1
local AIR_STABILIZATION_DAMPING = 0.92 -- Angular velocity damping while airborne (0-1, lower = more damping)
local GROUND_CHECK_DISTANCE = 3 -- Distance below wheel to check for ground
local GROUND_CHECK_INTERVAL = 3 -- Only check ground every N frames (mobile optimization)

-- Track mode settings
local DEFAULT_TRACK_TURN_RATIO = 1.5 -- How aggressive track turning is (1.0 = one track stops, 1.5 = one track reverses slightly)

export type Controller = {
	car: Model,
	reset: (self: Controller) -> (),
	update: (self: Controller, deltaTime: number) -> (),
	destroy: (self: Controller) -> (),
}

local Controller = {}
Controller.__index = Controller

function Controller.new(car: Model): Controller
	local self = setmetatable({}, Controller)

	-- Store car reference
	self.car = car
	self.chassis = car.Chassis
	self.inputs = car.Inputs
	self.engine = car.Engine
	self.steering = car.Steering
	self.wheels = car.Wheels

	-- Wheel parts
	self.wheelParts = {
		self.wheels.WheelFR.Wheel,
		self.wheels.WheelFL.Wheel,
		self.wheels.WheelRR.Wheel,
		self.wheels.WheelRL.Wheel,
	}

	-- Calculate wheel radius based on the front right wheel
	self.wheelRadius = self.wheelParts[1].Size.Y / 2

	-- Track mode: uses differential steering instead of wheel steering
	self.trackMode = car:GetAttribute("TrackMode") == true
	self.trackTurnRatio = car:GetAttribute("TrackTurnRatio") or DEFAULT_TRACK_TURN_RATIO

	-- Engine parameters (read from attributes)
	self.engineParameters = {
		forwardMaxSpeed = 0,
		reverseMaxSpeed = 0,
		acceleration = 0,
		deceleration = 0,
		braking = 0,
		engineSpeedCorrection = 0,
		minSpeedTorque = 0,
		maxSpeedTorque = 0,
		handBrakeTorque = 0,
		nitroTorque = 0,
		nitroTime = 0,
		nitroRechargeTime = 0,
		nitroMaxSpeed = 0,
		nitroAcceleration = 100,
	}

	-- Steering parameters (read from attributes)
	self.steeringParameters = {
		steeringReduction = 0,
	}

	-- Wheel parameters (read from attributes)
	self.wheelParameters = {
		density = 0,
		elasticity = 0,
		staticFriction = 0,
		kineticFriction = 0,
		slipThreshold = 0,
	}

	-- Connection storage for cleanup
	self._connections = {}

	-- Performance optimization: Cache RaycastParams (avoid allocation every frame)
	self._rayParams = RaycastParams.new()
	self._rayParams.FilterDescendantsInstances = {car}
	self._rayParams.FilterType = Enum.RaycastFilterType.Exclude

	-- Performance optimization: Cache ground state and check less frequently
	self._groundCheckFrame = 0
	self._isGroundedCache = true

	-- Performance optimization: Cache last friction per wheel to avoid redundant PhysicalProperties updates
	self._lastWheelFriction = {}

	-- Performance optimization: Cache input values locally (updated via signals, not read every frame)
	self._inputCache = {
		throttle = 0,
		steering = 0,
		handBrake = false,
		nitro = false,
	}

	-- Performance optimization: Cache engine state locally (reduces GetAttribute calls)
	self._engineState = {
		speed = 0,
		nitro = 1,
		nitroEnabled = false,
	}

	-- Initialize parameters from attributes
	self:_initialize()

	return self
end

-- Return the current chassis speed on the local Z axis in miles per hour
function Controller:_getChassisForwardSpeed(): number
	local relativeVelocity = self.chassis.CFrame:VectorToObjectSpace(self.chassis.AssemblyLinearVelocity)
	local milesPerHour = Units.studsPerSecondToMilesPerHour(-relativeVelocity.Z)
	return milesPerHour
end

-- Check if any wheel is touching the ground (with frame throttling for mobile)
function Controller:_isGrounded(): boolean
	-- Only perform raycast check every N frames to save CPU
	self._groundCheckFrame = self._groundCheckFrame + 1
	if self._groundCheckFrame < GROUND_CHECK_INTERVAL then
		return self._isGroundedCache
	end
	self._groundCheckFrame = 0

	-- Use cached RaycastParams (allocated once in constructor)
	for _, wheelPart in self.wheelParts do
		local origin = wheelPart.Position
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

-- Apply angular damping when airborne to prevent excessive nose diving
function Controller:_updateAirStabilization()
	if self:_isGrounded() then return end

	-- Dampen pitch rotation (X axis in local space) while in air
	local angularVel = self.chassis.AssemblyAngularVelocity
	local localAngularVel = self.chassis.CFrame:VectorToObjectSpace(angularVel)

	-- Only dampen pitch (X) rotation, leave yaw and roll alone
	local dampedLocalAngularVel = Vector3.new(
		localAngularVel.X * AIR_STABILIZATION_DAMPING,
		localAngularVel.Y,
		localAngularVel.Z
	)

	local dampedWorldAngularVel = self.chassis.CFrame:VectorToWorldSpace(dampedLocalAngularVel)
	self.chassis.AssemblyAngularVelocity = dampedWorldAngularVel
end

-- Update the amount of nitro available
function Controller:_updateNitro(deltaTime: number)
	-- Use cached input values (updated via signals, not GetAttribute every frame)
	local nitroInput = self._inputCache.nitro
	local engineNitro = self._engineState.nitro
	local isNitroEnabled = nitroInput and engineNitro > 0

	-- If the nitro input is enabled, lower the nitro level
	if isNitroEnabled then
		local amount = 1 / self.engineParameters.nitroTime
		engineNitro = math.max(engineNitro - amount * deltaTime, 0)
		-- If the nitro level reaches 0, disable the nitro input
		if engineNitro == 0 then
			self.inputs:SetAttribute(Constants.NITRO_INPUT_ATTRIBUTE, false)
			self._inputCache.nitro = false
			nitroInput = false
		end
	else
		-- Recharge the nitro level
		local amount = 1 / self.engineParameters.nitroRechargeTime
		engineNitro = math.min(engineNitro + amount * deltaTime, 1)
	end

	-- Update local cache
	self._engineState.nitro = engineNitro
	self._engineState.nitroEnabled = isNitroEnabled

	-- Only sync to attributes for UI/network (throttle writes by checking if changed)
	self.engine:SetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE, engineNitro)
	self.engine:SetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE, isNitroEnabled)

	-- Update the nitro constraint
	self.engine.NitroVelocity.Enabled = isNitroEnabled
	self.engine.NitroVelocity.VectorVelocity = Vector3.new(0, 0, -self.engineParameters.nitroMaxSpeed)
end

-- Update the car's target speed and wheel motors' torque and angular velocity
function Controller:_updateEngine(deltaTime: number)
	-- Use cached input values (updated via signals, not GetAttribute every frame)
	local handBrakeInput = self._inputCache.handBrake
	local throttleInput = math.clamp(self._inputCache.throttle, -1, 1)

	local throttleDirection = math.sign(throttleInput)
	-- Use local engine state instead of GetAttribute
	local engineSpeed = self._engineState.speed
	local isNitroEnabled = self._engineState.nitroEnabled
	local maxSpeed = math.max(self.engineParameters.forwardMaxSpeed, self.engineParameters.reverseMaxSpeed)
	local targetSpeed = throttleInput
		* (if throttleDirection >= 0 then self.engineParameters.forwardMaxSpeed else self.engineParameters.reverseMaxSpeed)
	local forwardSpeed = self:_getChassisForwardSpeed()
	local isBraking = throttleDirection ~= 0
		and math.abs(forwardSpeed) > BRAKING_SPEED_THRESHOLD
		and throttleDirection ~= math.sign(forwardSpeed)
	local acceleration = self.engineParameters.acceleration

	-- Adjust the acceleration based on whether the car is using nitro, braking, or slowing down
	if isNitroEnabled then
		acceleration = self.engineParameters.nitroAcceleration
		targetSpeed = self.engineParameters.nitroMaxSpeed
	elseif isBraking then
		acceleration = self.engineParameters.braking
		targetSpeed = 0
	elseif math.abs(targetSpeed) < math.abs(engineSpeed) then
		acceleration = self.engineParameters.deceleration
	end

	-- Proportionally adjust the engine speed towards the car's actual speed
	engineSpeed = lerp(engineSpeed, forwardSpeed, math.min(deltaTime * self.engineParameters.engineSpeedCorrection, 1))

	if targetSpeed > engineSpeed then
		engineSpeed = math.min(engineSpeed + acceleration * deltaTime, targetSpeed)
	else
		engineSpeed = math.max(engineSpeed - acceleration * deltaTime, targetSpeed)
	end

	-- Update local cache and sync to attribute for UI/network
	self._engineState.speed = engineSpeed
	self.engine:SetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE, engineSpeed)

	-- Calculate the torque and angular velocity required to reach the target linear velocity
	local torqueAlpha = if maxSpeed > 0 then math.min(math.abs(forwardSpeed), maxSpeed) / maxSpeed else 0
	local torque = lerp(self.engineParameters.minSpeedTorque, self.engineParameters.maxSpeedTorque, torqueAlpha)
	if isNitroEnabled then
		torque = self.engineParameters.nitroTorque
	end

	-- When no throttle input, use braking torque to actually stop the car
	-- (normal torque at low speeds is too weak to overcome momentum)
	local isCoasting = throttleInput == 0 and math.abs(forwardSpeed) > 0.5
	if isCoasting then
		torque = self.engineParameters.handBrakeTorque
	end

	local studsSpeed = Units.milesPerHourToStudsPerSecond(engineSpeed)
	local angularVelocity = studsSpeed / self.wheelRadius

	-- Track mode: differential steering (left/right tracks have different speeds)
	if self.trackMode then
		local steeringInput = math.clamp(self._inputCache.steering, -1, 1)

		-- Calculate left and right track multipliers
		-- Steering right (positive): left track faster, right track slower/reverse
		-- Steering left (negative): right track faster, left track slower/reverse
		local leftMultiplier = math.clamp(1 + steeringInput * self.trackTurnRatio, -1, 1)
		local rightMultiplier = math.clamp(1 - steeringInput * self.trackTurnRatio, -1, 1)

		local leftAngularVel = angularVelocity * leftMultiplier
		local rightAngularVel = angularVelocity * rightMultiplier

		-- Apply to all left-side motors (FL, RL)
		self.engine.WheelFLMotor.AngularVelocity = -leftAngularVel
		self.engine.WheelFLMotor.MotorMaxTorque = torque
		self.engine.WheelRLMotor.AngularVelocity = -leftAngularVel
		self.engine.WheelRLMotor.MotorMaxTorque = torque

		-- Apply to all right-side motors (FR, RR)
		self.engine.WheelFRMotor.AngularVelocity = rightAngularVel
		self.engine.WheelFRMotor.MotorMaxTorque = torque
		self.engine.WheelRRMotor.AngularVelocity = rightAngularVel
		self.engine.WheelRRMotor.MotorMaxTorque = torque

		-- Hand brake stops both tracks
		if handBrakeInput then
			self.engine.WheelFRMotor.AngularVelocity = 0
			self.engine.WheelFLMotor.AngularVelocity = 0
			self.engine.WheelRRMotor.AngularVelocity = 0
			self.engine.WheelRLMotor.AngularVelocity = 0
			self.engine.WheelFRMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
			self.engine.WheelFLMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
			self.engine.WheelRRMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
			self.engine.WheelRLMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
		end
	else
		-- Normal wheel mode: all wheels same speed, steering via steering rack
		self.engine.WheelFRMotor.AngularVelocity = angularVelocity
		self.engine.WheelFRMotor.MotorMaxTorque = torque
		self.engine.WheelFLMotor.AngularVelocity = -angularVelocity
		self.engine.WheelFLMotor.MotorMaxTorque = torque
		if handBrakeInput then
			self.engine.WheelRRMotor.AngularVelocity = 0
			self.engine.WheelRRMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
			self.engine.WheelRLMotor.AngularVelocity = 0
			self.engine.WheelRLMotor.MotorMaxTorque = self.engineParameters.handBrakeTorque
		else
			self.engine.WheelRRMotor.AngularVelocity = angularVelocity
			self.engine.WheelRRMotor.MotorMaxTorque = torque
			self.engine.WheelRLMotor.AngularVelocity = -angularVelocity
			self.engine.WheelRLMotor.MotorMaxTorque = torque
		end
	end
end

-- Update the steering rack position based on the steering input and current speed of the car
function Controller:_updateSteering()
	-- Track mode: steering is handled by differential drive in _updateEngine, skip steering rack
	if self.trackMode then
		-- Keep steering rack centered
		if self.steering and self.steering:FindFirstChild("SteeringRack") then
			self.steering.SteeringRack.TargetPosition = 0
		end
		return
	end

	-- Use cached input value (updated via signal, not GetAttribute every frame)
	local steeringInput = math.clamp(self._inputCache.steering, -1, 1)
	local maxSpeed = math.max(self.engineParameters.forwardMaxSpeed, self.engineParameters.reverseMaxSpeed)
	local speed = math.min(math.abs(self:_getChassisForwardSpeed()), maxSpeed)
	local steeringFactor = if maxSpeed > 0
		then math.max(1 - (speed / maxSpeed) * self.steeringParameters.steeringReduction, 0)
		else 1
	local steeringAmount = steeringInput * steeringFactor

	if steeringAmount > 0 then
		self.steering.SteeringRack.TargetPosition = steeringAmount * self.steering.SteeringRack.LowerLimit
	else
		self.steering.SteeringRack.TargetPosition = -steeringAmount * self.steering.SteeringRack.UpperLimit
	end
end

function Controller:_updateWheelFriction()
	for i, wheelPart in self.wheelParts do
		local speed = wheelPart.AssemblyLinearVelocity.Magnitude
		local angularVelocity = wheelPart.AssemblyAngularVelocity
		local targetSpeed = self.wheelRadius * angularVelocity.Magnitude
		local speedDiff = math.abs(speed - targetSpeed)

		local isKineticFriction = speedDiff > self.wheelParameters.slipThreshold
		local friction = if isKineticFriction then self.wheelParameters.kineticFriction else self.wheelParameters.staticFriction

		-- Only update PhysicalProperties if friction actually changed (avoid allocation)
		if self._lastWheelFriction[i] ~= friction then
			self._lastWheelFriction[i] = friction
			wheelPart.CustomPhysicalProperties =
				PhysicalProperties.new(self.wheelParameters.density, friction, self.wheelParameters.elasticity)
		end
	end
end

function Controller:_initialize()
	-- Cache all parameters in tables and update them when the corresponding Attribute updates.
	for parameter in self.engineParameters do
		local connection = self.engine:GetAttributeChangedSignal(parameter):Connect(function()
			self.engineParameters[parameter] = self.engine:GetAttribute(parameter)
		end)
		table.insert(self._connections, connection)
		self.engineParameters[parameter] = self.engine:GetAttribute(parameter)
	end

	for parameter in self.steeringParameters do
		local connection = self.steering:GetAttributeChangedSignal(parameter):Connect(function()
			self.steeringParameters[parameter] = self.steering:GetAttribute(parameter)
		end)
		table.insert(self._connections, connection)
		self.steeringParameters[parameter] = self.steering:GetAttribute(parameter)
	end

	for parameter in self.wheelParameters do
		local connection = self.wheels:GetAttributeChangedSignal(parameter):Connect(function()
			self.wheelParameters[parameter] = self.wheels:GetAttribute(parameter)
		end)
		table.insert(self._connections, connection)
		self.wheelParameters[parameter] = self.wheels:GetAttribute(parameter)
	end

	-- Cache input values via signals (avoid GetAttribute every frame)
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

function Controller:reset()
	-- Reset engine state cache
	self._engineState.speed = 0
	self._engineState.nitro = 1
	self._engineState.nitroEnabled = false

	-- Reset engine attributes
	self.engine:SetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE, 0)
	self.engine:SetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE, 1)
	-- Reset motors
	self.engine.WheelFRMotor.AngularVelocity = 0
	self.engine.WheelFRMotor.MotorMaxTorque = self.engineParameters.minSpeedTorque
	self.engine.WheelFLMotor.AngularVelocity = 0
	self.engine.WheelFLMotor.MotorMaxTorque = self.engineParameters.minSpeedTorque
	self.engine.WheelRRMotor.AngularVelocity = 0
	self.engine.WheelRRMotor.MotorMaxTorque = self.engineParameters.minSpeedTorque
	self.engine.WheelRLMotor.AngularVelocity = 0
	self.engine.WheelRLMotor.MotorMaxTorque = self.engineParameters.minSpeedTorque
	-- Reset nitro
	self.engine.NitroVelocity.Enabled = false
	-- Reset steering
	self.steering.SteeringRack.TargetPosition = 0
	-- Reset wheel friction and clear cache
	table.clear(self._lastWheelFriction)
	for _, wheelPart in self.wheelParts do
		wheelPart.CustomPhysicalProperties =
			PhysicalProperties.new(self.wheelParameters.density, self.wheelParameters.staticFriction, self.wheelParameters.elasticity)
	end
	-- Reset ground check cache
	self._groundCheckFrame = 0
	self._isGroundedCache = true
end

function Controller:destroy()
	-- Disconnect all connections
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

function Controller:update(deltaTime: number)
	self:_updateNitro(deltaTime)
	self:_updateEngine(deltaTime)
	self:_updateSteering()
	self:_updateWheelFriction()
	self:_updateAirStabilization()
end

return Controller
