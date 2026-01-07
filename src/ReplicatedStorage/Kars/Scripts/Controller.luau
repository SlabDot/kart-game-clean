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

-- Check if any wheel is touching the ground
function Controller:_isGrounded(): boolean
	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = {self.car}
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	for _, wheelPart in self.wheelParts do
		local origin = wheelPart.Position
		local direction = Vector3.new(0, -GROUND_CHECK_DISTANCE, 0)
		local result = workspace:Raycast(origin, direction, rayParams)
		if result then
			return true
		end
	end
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
	local nitroInput = self.inputs:GetAttribute(Constants.NITRO_INPUT_ATTRIBUTE)
	local engineNitro = self.engine:GetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE) or 1
	local isNitroEnabled = nitroInput and engineNitro > 0

	-- If the nitro input is enabled, lower the nitro level
	if isNitroEnabled then
		local amount = 1 / self.engineParameters.nitroTime
		engineNitro = math.max(engineNitro - amount * deltaTime, 0)
		-- If the nitro level reaches 0, disable the nitro input
		if engineNitro == 0 then
			self.inputs:SetAttribute(Constants.NITRO_INPUT_ATTRIBUTE, false)
			nitroInput = false
		end
	else
		-- Recharge the nitro level
		local amount = 1 / self.engineParameters.nitroRechargeTime
		engineNitro = math.min(engineNitro + amount * deltaTime, 1)
	end
	self.engine:SetAttribute(Constants.ENGINE_NITRO_ATTRIBUTE, engineNitro)
	self.engine:SetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE, isNitroEnabled)

	-- Update the nitro constraint
	self.engine.NitroVelocity.Enabled = isNitroEnabled
	self.engine.NitroVelocity.VectorVelocity = Vector3.new(0, 0, -self.engineParameters.nitroMaxSpeed)
end

-- Update the car's target speed and wheel motors' torque and angular velocity
function Controller:_updateEngine(deltaTime: number)
	local handBrakeInput = self.inputs:GetAttribute(Constants.HAND_BRAKE_INPUT_ATTRIBUTE)
	local throttleInput = math.clamp(self.inputs:GetAttribute(Constants.THROTTLE_INPUT_ATTRIBUTE), -1, 1)

	local throttleDirection = math.sign(throttleInput)
	local engineSpeed = self.engine:GetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE)
	local isNitroEnabled = self.engine:GetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE)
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

	-- Update the wheel motor constraints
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

-- Update the steering rack position based on the steering input and current speed of the car
function Controller:_updateSteering()
	local steeringInput = math.clamp(self.inputs:GetAttribute(Constants.STEERING_INPUT_ATTRIBUTE), -1, 1)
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
	for _, wheelPart in self.wheelParts do
		local speed = wheelPart.AssemblyLinearVelocity.Magnitude
		local angularVelocity = wheelPart.AssemblyAngularVelocity
		local targetSpeed = self.wheelRadius * angularVelocity.Magnitude
		local speedDiff = math.abs(speed - targetSpeed)

		local isKineticFriction = speedDiff > self.wheelParameters.slipThreshold
		local friction = if isKineticFriction then self.wheelParameters.kineticFriction else self.wheelParameters.staticFriction
		wheelPart.CustomPhysicalProperties =
			PhysicalProperties.new(self.wheelParameters.density, friction, self.wheelParameters.elasticity)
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
end

function Controller:reset()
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
	-- Reset wheel friction
	for _, wheelPart in self.wheelParts do
		wheelPart.CustomPhysicalProperties =
			PhysicalProperties.new(self.wheelParameters.density, self.wheelParameters.staticFriction, self.wheelParameters.elasticity)
	end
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
