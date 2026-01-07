local UserInputService = game:GetService("UserInputService")
local UserGameSettings = UserSettings():GetService("UserGameSettings")

local disconnectAndClear = require(script.Parent.Parent.Parent.disconnectAndClear)

local MOUSE_DRAG_INPUT_TYPE = Enum.UserInputType.MouseButton2
local FREE_LOOK_KEY = Enum.KeyCode.C -- Alternative to right-click
-- These variables have been pulled from the default camera scripts
local ROTATION_SPEED_MOUSE = Vector2.new(1, 0.77) * math.rad(0.5) -- (rad/s)
local ROTATION_SPEED_POINTERACTION = Vector2.new(1, 0.77) * math.rad(7) -- (rad/s)

local enabled = false
local dragging = false
local freeLookKeyHeld = false
local connections = {}
local mouseMovement = Vector2.zero
local panMovement = Vector2.zero
local zoomDelta = 0

local function resetInput()
	mouseMovement = Vector2.zero
	panMovement = Vector2.zero
	-- Note: zoomDelta is reset in getZoom(), not here
end

local function onInputChanged(inputObject: InputObject)
	if inputObject.UserInputType == Enum.UserInputType.MouseMovement then
		-- Track mouse movement when right-click dragging OR holding C key
		if dragging or freeLookKeyHeld then
			mouseMovement = Vector2.new(inputObject.Delta.X, inputObject.Delta.Y)
		end
	end
end

local function onInputBegan(inputObject: InputObject, processed: boolean)
	if processed then
		return
	end
	if inputObject.UserInputType == MOUSE_DRAG_INPUT_TYPE then
		-- When the player presses the mouse drag button, lock the mouse in its current position
		if not dragging then
			dragging = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	elseif inputObject.KeyCode == FREE_LOOK_KEY then
		-- C key for free look (GTA5 style)
		freeLookKeyHeld = true
		if not dragging then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end
end

local function onInputEnded(inputObject: InputObject, _processed: boolean)
	if inputObject.UserInputType == MOUSE_DRAG_INPUT_TYPE then
		-- When the mouse drag button is released, unlock the mouse
		if dragging then
			dragging = false
			-- Only reset mouse behavior if C key isn't held
			if not freeLookKeyHeld then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
		end
	elseif inputObject.KeyCode == FREE_LOOK_KEY then
		freeLookKeyHeld = false
		-- Only reset mouse behavior if not also right-click dragging
		if not dragging then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end
end

local function onPointerAction(wheel: number, pan: Vector2, _pinch: number, processed: boolean)
	if processed then
		return
	end
	-- Track panning from e.g. a mousepad
	panMovement = pan
	-- Track scroll wheel for zoom (positive = scroll up = zoom in)
	zoomDelta = zoomDelta + wheel
end

local KeyboardAndMouse = {}

-- Returns true if player is holding right-click or C key for free look
function KeyboardAndMouse:isFreeLooking(): boolean
	return dragging or freeLookKeyHeld
end

function KeyboardAndMouse:getInput(_deltaTime: number): Vector2
	local inversionVector = Vector2.new(1, UserGameSettings:GetCameraYInvertValue())
	local inputVector = mouseMovement * ROTATION_SPEED_MOUSE + panMovement * ROTATION_SPEED_POINTERACTION

	-- getInput() is only expected to be called once per frame. The input values are reset
	-- to prevent them from continuously rolling over into the next frame once they stop.
	resetInput()

	return inputVector * inversionVector
end

-- Returns scroll wheel zoom delta (positive = zoom in, negative = zoom out)
function KeyboardAndMouse:getZoom(): number
	local zoom = zoomDelta
	zoomDelta = 0
	return zoom
end

function KeyboardAndMouse:enable()
	if enabled then
		return
	end
	enabled = true

	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, UserInputService.InputChanged:Connect(onInputChanged))
	table.insert(connections, UserInputService.PointerAction:Connect(onPointerAction))

	resetInput()
end

function KeyboardAndMouse:disable()
	if not enabled then
		return
	end
	enabled = false

	disconnectAndClear(connections)

	dragging = false
	freeLookKeyHeld = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
end

return KeyboardAndMouse
