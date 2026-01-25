--[[
	ChaseCamera - Kart Racing Camera System

	Features:
	- Critically damped spring smoothing (no overshoot, frame-independent)
	- Height smoothed separately (floats above bumps like a drone)
	- Follows velocity direction when moving
	- Slope compensation with deadzone (ignores small bumps)
	- Look-ahead based on velocity
	- Manual orbit control (right-click/C/touch/thumbstick)

	Based on research from Mario Kart, GTA 5, Forza, and industry best practices.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CurrentCar = require(script.Parent.Parent.CurrentCar)
local InputCategorizer = require(script.Parent.Parent.InputCategorizer)
local SmoothDamp = require(script.SmoothDamp)

local InputModules = {
	[InputCategorizer.InputCategory.KeyboardAndMouse] = require(script.KeyboardAndMouse),
	[InputCategorizer.InputCategory.Gamepad] = require(script.Gamepad),
	[InputCategorizer.InputCategory.Touch] = require(script.Touch),
}

local camera = Workspace.CurrentCamera

local STEPPED_BIND_NAME = "CarChaseCamera"

-- Settings (tune these!)
local SETTINGS = {
	-- Smoothing times (seconds to reach ~63% of target)
	positionSmoothTime = 0.04,   -- XZ following (lower = less lag behind at speed)
	heightSmoothTime = 0.6,      -- Height smoothing (balanced)
	yawSmoothTime = 0.2,         -- Rotation following
	lookAheadSmoothTime = 0.5,   -- Look-ahead smoothing
	kartPositionSmoothTime = 0.05, -- Smooth the kart position itself to filter jitter
	orbitCenterSmoothTime = 0.02,  -- Very light smoothing for orbit center (filters jitter but stays responsive)

	-- Slope handling
	slopeDeadzone = math.rad(10),  -- Ignore slopes less than 10 degrees
	uphillHeightBonus = 6,         -- Extra height per radian when going uphill
	downhillHeightBonus = 3,       -- Extra height per radian when going downhill

	-- Look-ahead (disabled for now to isolate vibration)
	lookAheadDistance = 0,         -- How far ahead to look based on velocity
	lookAheadMinSpeed = 999,       -- Effectively disabled

	-- Speed threshold for velocity-based yaw
	velocityYawThreshold = 12,

	-- Manual orbit
	maxPitch = math.rad(80),
	minPitch = math.rad(-80),
	resetToAutomaticTime = 2.0,    -- Seconds after releasing orbit to return to auto

	-- Zoom
	zoomSpeed = 4,                 -- Scroll wheel zoom speed (units per scroll)
	minZoomMultiplier = 0.5,       -- Minimum zoom (50% of base distance)
	maxZoomMultiplier = 2.5,       -- Maximum zoom (250% of base distance)
}

-- Velocity trackers for SmoothDamp
local velocities = {
	positionX = SmoothDamp.newNumberVelocity(),
	positionZ = SmoothDamp.newNumberVelocity(),
	height = SmoothDamp.newNumberVelocity(),
	yaw = SmoothDamp.newNumberVelocity(),
	lookAhead = SmoothDamp.newVector3Velocity(),
	-- Smooth the kart position itself to filter physics jitter
	kartX = SmoothDamp.newNumberVelocity(),
	kartY = SmoothDamp.newNumberVelocity(),
	kartZ = SmoothDamp.newNumberVelocity(),
	-- Light smoothing for orbit center
	orbitX = SmoothDamp.newNumberVelocity(),
	orbitY = SmoothDamp.newNumberVelocity(),
	orbitZ = SmoothDamp.newNumberVelocity(),
}

-- Smoothed state
local smoothedPositionX = 0
local smoothedPositionZ = 0
local smoothedHeight = 0
local smoothedYaw = 0
local smoothedLookAhead = Vector3.zero
local smoothedKartPos = Vector3.zero
local orbitCenter = Vector3.zero -- Lightly smoothed position for manual orbit

-- Manual orbit state
local manualPitch = 0
local manualYaw = 0
local isManualControl = false
local lastManualInputTime = 0

-- Zoom state (multiplier, 1.0 = default distance)
local zoomMultiplier = 1.0

-- Other state
local steppedConnection = nil
local inputCategoryConnection = nil
local currentInputCategory = InputCategorizer.getLastInputCategory()
local enabled = false
local parameters = {
	height = 8,
	distance = 16,
}

local function onInputCategoryChanged(category)
	currentInputCategory = category
	for cat, module in InputModules do
		if cat == category then
			module:enable()
		else
			module:disable()
		end
	end
end

local function initializeState()
	local chassis = CurrentCar.chassis
	if not chassis then return end

	local pos = chassis.Position
	local lookDir = chassis.CFrame.LookVector

	-- Initialize smoothed values to current state
	smoothedPositionX = pos.X
	smoothedPositionZ = pos.Z
	smoothedHeight = pos.Y + parameters.height
	smoothedYaw = math.atan2(-lookDir.X, -lookDir.Z)
	smoothedLookAhead = Vector3.zero

	-- Initialize manual orbit
	manualYaw = smoothedYaw
	manualPitch = math.rad(-10)
	isManualControl = false

	-- Initialize smoothed kart position
	smoothedKartPos = pos
	orbitCenter = pos

	-- Reset velocities
	velocities.positionX.value = 0
	velocities.positionZ.value = 0
	velocities.height.value = 0
	velocities.yaw.value = 0
	velocities.lookAhead.x.value = 0
	velocities.lookAhead.y.value = 0
	velocities.lookAhead.z.value = 0
	velocities.kartX.value = 0
	velocities.kartY.value = 0
	velocities.kartZ.value = 0
	velocities.orbitX.value = 0
	velocities.orbitY.value = 0
	velocities.orbitZ.value = 0
end

local function update(deltaTime: number)
	local chassis = CurrentCar.chassis
	if not chassis then return end

	local rawKartPos = chassis.Position
	local kartVelocity = chassis.AssemblyLinearVelocity
	local speed = kartVelocity.Magnitude

	-- Smooth the kart position itself to filter physics micro-jitter
	local smoothedX = SmoothDamp.number(smoothedKartPos.X, rawKartPos.X, velocities.kartX, SETTINGS.kartPositionSmoothTime, deltaTime)
	local smoothedY = SmoothDamp.number(smoothedKartPos.Y, rawKartPos.Y, velocities.kartY, SETTINGS.kartPositionSmoothTime, deltaTime)
	local smoothedZ = SmoothDamp.number(smoothedKartPos.Z, rawKartPos.Z, velocities.kartZ, SETTINGS.kartPositionSmoothTime, deltaTime)
	smoothedKartPos = Vector3.new(smoothedX, smoothedY, smoothedZ)
	local kartPos = smoothedKartPos

	-- Very light smoothing for orbit center (responsive but filters physics jitter)
	local orbitX = SmoothDamp.number(orbitCenter.X, rawKartPos.X, velocities.orbitX, SETTINGS.orbitCenterSmoothTime, deltaTime)
	local orbitY = SmoothDamp.number(orbitCenter.Y, rawKartPos.Y, velocities.orbitY, SETTINGS.orbitCenterSmoothTime, deltaTime)
	local orbitZ = SmoothDamp.number(orbitCenter.Z, rawKartPos.Z, velocities.orbitZ, SETTINGS.orbitCenterSmoothTime, deltaTime)
	orbitCenter = Vector3.new(orbitX, orbitY, orbitZ)

	-- Read manual orbit input
	local inputModule = InputModules[currentInputCategory]
	local inputVector = inputModule:getInput(deltaTime)
	local isInputting = inputVector.Magnitude > 0.01

	-- Handle zoom input (scroll wheel, bumpers, or pinch)
	local zoomInput = inputModule:getZoom(deltaTime) or 0
	if zoomInput ~= 0 then
		-- Scroll up/pinch out = zoom in (smaller multiplier), scroll down/pinch in = zoom out (larger multiplier)
		zoomMultiplier = math.clamp(
			zoomMultiplier - zoomInput * SETTINGS.zoomSpeed * 0.1,
			SETTINGS.minZoomMultiplier,
			SETTINGS.maxZoomMultiplier
		)
	end

	-- Calculate effective distance with zoom
	local effectiveDistance = parameters.distance * zoomMultiplier

	if isInputting then
		local justEnteredManual = not isManualControl
		if justEnteredManual then
			-- Just entered manual mode - calculate current yaw/pitch from camera position
			local camPos = camera.CFrame.Position
			local toCamera = camPos - orbitCenter
			manualYaw = math.atan2(toCamera.X, toCamera.Z)
			local horizontalDist = math.sqrt(toCamera.X^2 + toCamera.Z^2)
			manualPitch = -math.atan2(toCamera.Y - parameters.height, horizontalDist)
		end
		isManualControl = true
		lastManualInputTime = os.clock()
		-- Only apply input if we didn't just enter manual mode (prevents snap)
		if not justEnteredManual then
			manualPitch = math.clamp(manualPitch - inputVector.Y, SETTINGS.minPitch, SETTINGS.maxPitch)
			manualYaw = (manualYaw - inputVector.X) % (math.pi * 2)
		end
	end

	-- Check if manual control should end
	if isManualControl and os.clock() - lastManualInputTime > SETTINGS.resetToAutomaticTime then
		isManualControl = false
	end

	if isManualControl then
		-- MANUAL ORBIT MODE - orbit around lightly smoothed position (centered, no jitter)
		local horizontalDist = math.cos(manualPitch) * effectiveDistance
		local verticalOffset = math.sin(-manualPitch) * effectiveDistance

		local cameraPosition = Vector3.new(
			orbitCenter.X + math.sin(manualYaw) * horizontalDist,
			orbitCenter.Y + parameters.height + verticalOffset,
			orbitCenter.Z + math.cos(manualYaw) * horizontalDist
		)

		local lookAtPoint = orbitCenter + Vector3.new(0, 2, 0)
		camera.CFrame = CFrame.lookAt(cameraPosition, lookAtPoint)
		camera.Focus = CFrame.new(orbitCenter)

		-- Keep smoothed state synced for smooth transition back
		smoothedPositionX = cameraPosition.X
		smoothedPositionZ = cameraPosition.Z
		smoothedHeight = cameraPosition.Y
		smoothedYaw = manualYaw
		smoothedLookAhead = Vector3.zero

		-- Reset velocities
		velocities.positionX.value = 0
		velocities.positionZ.value = 0
		velocities.height.value = 0
		velocities.yaw.value = 0
	else
		-- AUTOMATIC FOLLOW MODE

		-- 1. Calculate target yaw (velocity direction when moving, chassis when slow)
		local targetYaw
		local horizontalVelocity = Vector3.new(kartVelocity.X, 0, kartVelocity.Z)
		if horizontalVelocity.Magnitude > SETTINGS.velocityYawThreshold then
			local velDir = horizontalVelocity.Unit
			targetYaw = math.atan2(-velDir.X, -velDir.Z)
		else
			local lookDir = chassis.CFrame.LookVector
			targetYaw = math.atan2(-lookDir.X, -lookDir.Z)
		end

		-- 2. Smooth the yaw
		smoothedYaw = SmoothDamp.angle(smoothedYaw, targetYaw, velocities.yaw, SETTINGS.yawSmoothTime, deltaTime)

		-- Sync manual yaw for smooth transition to manual mode
		manualYaw = smoothedYaw
		manualPitch = math.rad(-10)

		-- 3. Calculate target XZ position (behind kart based on yaw)
		local targetX = kartPos.X + math.sin(smoothedYaw) * effectiveDistance
		local targetZ = kartPos.Z + math.cos(smoothedYaw) * effectiveDistance

		-- 4. Smooth XZ position (faster at higher speeds to reduce lag)
		local speedFactor = math.clamp(speed / 50, 0.3, 1) -- At 50+ speed, smoothing is 3x faster
		local adaptivePositionSmooth = SETTINGS.positionSmoothTime * speedFactor
		smoothedPositionX = SmoothDamp.number(smoothedPositionX, targetX, velocities.positionX, adaptivePositionSmooth, deltaTime)
		smoothedPositionZ = SmoothDamp.number(smoothedPositionZ, targetZ, velocities.positionZ, adaptivePositionSmooth, deltaTime)

		-- 5. Calculate target height with slope compensation
		local lookVector = chassis.CFrame.LookVector
		local kartPitch = math.asin(-lookVector.Y) -- Positive when facing downhill, negative when uphill

		-- Apply deadzone - only react to slopes beyond threshold
		local slopeBonus = 0
		if kartPitch > SETTINGS.slopeDeadzone then
			-- Downhill: raise camera slightly to see ahead
			slopeBonus = (kartPitch - SETTINGS.slopeDeadzone) * SETTINGS.downhillHeightBonus
		elseif kartPitch < -SETTINGS.slopeDeadzone then
			-- Uphill: raise camera more to see over the hill
			slopeBonus = (-kartPitch - SETTINGS.slopeDeadzone) * SETTINGS.uphillHeightBonus
		end

		local targetHeight = kartPos.Y + parameters.height + slopeBonus

		-- 6. Smooth height (this is what makes it stable over bumps!)
		smoothedHeight = SmoothDamp.number(smoothedHeight, targetHeight, velocities.height, SETTINGS.heightSmoothTime, deltaTime)

		-- 7. Calculate look-ahead based on velocity
		local lookAheadTarget = Vector3.zero
		if speed > SETTINGS.lookAheadMinSpeed then
			lookAheadTarget = kartVelocity.Unit * SETTINGS.lookAheadDistance
		end
		smoothedLookAhead = SmoothDamp.vector3(smoothedLookAhead, lookAheadTarget, velocities.lookAhead, SETTINGS.lookAheadSmoothTime, deltaTime)

		-- 8. Final camera position and look-at
		local cameraPosition = Vector3.new(smoothedPositionX, smoothedHeight, smoothedPositionZ)
		local lookAtPoint = kartPos + smoothedLookAhead + Vector3.new(0, 2, 0)

		camera.CFrame = CFrame.lookAt(cameraPosition, lookAtPoint)
		camera.Focus = CFrame.new(kartPos)
	end
end

local ChaseCamera = {}

function ChaseCamera:setParameters(newParameters: typeof(parameters))
	parameters = newParameters
end

function ChaseCamera:enable()
	if enabled then return end
	enabled = true

	inputCategoryConnection = InputCategorizer.lastInputCategoryChanged:Connect(onInputCategoryChanged)
	onInputCategoryChanged(InputCategorizer.getLastInputCategory())

	initializeState()

	-- Use Stepped (not RenderStepped) to sync with physics and prevent jitter
	steppedConnection = RunService.Stepped:Connect(function(_, deltaTime)
		update(deltaTime)
	end)
end

function ChaseCamera:disable()
	if not enabled then return end
	enabled = false

	if inputCategoryConnection then
		inputCategoryConnection:Disconnect()
		inputCategoryConnection = nil
	end

	if steppedConnection then
		steppedConnection:Disconnect()
		steppedConnection = nil
	end

	for _, module in InputModules do
		module:disable()
	end
end

return ChaseCamera
