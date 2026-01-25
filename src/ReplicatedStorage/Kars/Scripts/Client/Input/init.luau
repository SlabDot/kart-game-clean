--[[
	Input.luau

	Handles player input for kart control (keyboard, gamepad, touch).
]]

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")

-- script = Input folder, script.Parent = Client, script.Parent.Parent = Scripts
local Scripts = script.Parent.Parent
local Constants = require(Scripts.Constants)
local InputCategorizer = require(script.Parent.InputCategorizer)
local InputModules = {
	[InputCategorizer.InputCategory.KeyboardAndMouse] = require(script.KeyboardAndMouse),
	[InputCategorizer.InputCategory.Gamepad] = require(script.Gamepad),
	[InputCategorizer.InputCategory.Touch] = require(script.Touch),
}
local disconnectAndClear = require(script.Parent.disconnectAndClear)

local Input = {}

local car = nil
local inputs = nil
local currentInputCategory = InputCategorizer.getLastInputCategory()
local enabled = false
local connections = {}

-- Cache last values to avoid redundant SetAttribute calls (mobile optimization)
local lastThrottle = 0
local lastSteering = 0

function Input.init(carRef: Model)
	car = carRef
	inputs = car:FindFirstChild("Inputs")
end

local function onLastInputCategoryChanged(lastInputCategory)
	currentInputCategory = lastInputCategory

	for inputCategory, module in InputModules do
		if inputCategory == lastInputCategory then
			module:enable()
		else
			module:disable()
		end
	end
end

local function update()
	if not inputs then return end

	local inputModule = InputModules[currentInputCategory]
	if not inputModule then return end

	local throttle, steering = inputModule:getThrottleAndSteering()

	-- Only SetAttribute when value actually changes (mobile optimization)
	if throttle ~= lastThrottle then
		lastThrottle = throttle
		inputs:SetAttribute(Constants.THROTTLE_INPUT_ATTRIBUTE, throttle)
	end
	if steering ~= lastSteering then
		lastSteering = steering
		inputs:SetAttribute(Constants.STEERING_INPUT_ATTRIBUTE, steering)
	end
end

function Input:enable()
	if enabled then return end
	enabled = true

	-- Disable touch controls
	GuiService.TouchControlsEnabled = false

	table.insert(connections, InputCategorizer.lastInputCategoryChanged:Connect(onLastInputCategoryChanged))
	table.insert(connections, RunService.Stepped:Connect(update))

	onLastInputCategoryChanged(InputCategorizer.getLastInputCategory())
end

function Input:disable()
	if not enabled then return end
	enabled = false

	-- Reenable touch controls
	GuiService.TouchControlsEnabled = true

	-- Disable all input modules
	for _, module in InputModules do
		module:disable()
	end

	-- Disconnect all connections
	disconnectAndClear(connections)

	-- Reset cached values for next enable
	lastThrottle = 0
	lastSteering = 0
end

return Input
