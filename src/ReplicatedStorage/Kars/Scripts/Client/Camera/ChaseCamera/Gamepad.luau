local UserInputService = game:GetService("UserInputService")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local disconnectAndClear = require(script.Parent.Parent.Parent.disconnectAndClear)

-- These variables have been pulled from the default camera scripts
local ROTATION_SPEED_GAMEPAD = Vector2.new(1, 0.77) * math.rad(240) -- (rad/s)
local THUMBSTICK_CURVATURE = 2 -- Amount of upwards curvature (0 is flat)
local THUMBSTICK_DEADZONE = 0.1 -- Deadzone
local RIGHT_THUMBSTICK = Enum.KeyCode.Thumbstick2

local FREE_LOOK_BUTTON = Enum.KeyCode.ButtonL3 -- Click left stick to toggle, or just use right stick
local FREE_LOOK_THRESHOLD = 0.2 -- Right stick must exceed this to be considered "free looking"

-- Zoom controls (bumpers)
local ZOOM_IN_BUTTON = Enum.KeyCode.ButtonR1
local ZOOM_OUT_BUTTON = Enum.KeyCode.ButtonL1
local ZOOM_SPEED = 3 -- Units per second

local currentGamepad = Enum.UserInputType.Gamepad1
local enabled = false
local connections = {}
local lastThumbstickMagnitude = 0 -- Track for isFreeLooking
local zoomInHeld = false
local zoomOutHeld = false

-- This function has been pulled from the default camera scripts
local function thumbstickCurve(x: number): number
	-- Remove sign, apply linear deadzone
	local fDeadzone = (math.abs(x) - THUMBSTICK_DEADZONE) / (1 - THUMBSTICK_DEADZONE)

	-- Apply exponential curve and scale to fit in [0, 1]
	local fCurve = (math.exp(THUMBSTICK_CURVATURE * fDeadzone) - 1) / (math.exp(THUMBSTICK_CURVATURE) - 1)

	-- Reapply sign and clamp
	return math.sign(x) * math.clamp(fCurve, 0, 1)
end

local function onLastInputTypeChanged(inputType: Enum.UserInputType)
	if string.find(inputType.Name, "Gamepad") then
		currentGamepad = inputType
	end
end

local function onInputBegan(inputObject: InputObject, processed: boolean)
	if processed then return end
	if inputObject.KeyCode == ZOOM_IN_BUTTON then
		zoomInHeld = true
	elseif inputObject.KeyCode == ZOOM_OUT_BUTTON then
		zoomOutHeld = true
	end
end

local function onInputEnded(inputObject: InputObject)
	if inputObject.KeyCode == ZOOM_IN_BUTTON then
		zoomInHeld = false
	elseif inputObject.KeyCode == ZOOM_OUT_BUTTON then
		zoomOutHeld = false
	end
end

local Gamepad = {}

-- Returns true if player is moving the right thumbstick (free-look on gamepad)
function Gamepad:isFreeLooking(): boolean
	return lastThumbstickMagnitude > FREE_LOOK_THRESHOLD
end

function Gamepad:getInput(deltaTime: number): Vector2
	local inversionVector = Vector2.new(1, UserGameSettings:GetCameraYInvertValue())
	local inputVector = Vector2.zero

	local gamepadState = UserInputService:GetGamepadState(currentGamepad)

	for _, inputObject in gamepadState do
		if inputObject.KeyCode == RIGHT_THUMBSTICK then
			inputVector = Vector2.new(thumbstickCurve(inputObject.Position.X), -thumbstickCurve(inputObject.Position.Y))
			-- Track magnitude for isFreeLooking (use raw position, not curved)
			lastThumbstickMagnitude = Vector2.new(inputObject.Position.X, inputObject.Position.Y).Magnitude
		end
	end

	return inputVector * ROTATION_SPEED_GAMEPAD * inversionVector * deltaTime
end

-- Returns zoom delta based on bumper buttons (RB = zoom in, LB = zoom out)
function Gamepad:getZoom(deltaTime: number): number
	local zoom = 0
	if zoomInHeld then
		zoom = zoom + ZOOM_SPEED * deltaTime
	end
	if zoomOutHeld then
		zoom = zoom - ZOOM_SPEED * deltaTime
	end
	return zoom
end

function Gamepad:enable()
	if enabled then
		return
	end
	enabled = true

	table.insert(connections, UserInputService.LastInputTypeChanged:Connect(onLastInputTypeChanged))
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
end

function Gamepad:disable()
	if not enabled then
		return
	end
	enabled = false

	disconnectAndClear(connections)
	zoomInHeld = false
	zoomOutHeld = false
end

return Gamepad
