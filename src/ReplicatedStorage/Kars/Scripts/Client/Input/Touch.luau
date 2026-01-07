local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Constants = require(script.Parent.Parent.Parent.Constants)
local disconnectAndClear = require(script.Parent.Parent.disconnectAndClear)
local cycleCameraModeHandler = require(script.Parent.cycleCameraModeHandler)
local exitHandlerAsync = require(script.Parent.exitHandlerAsync)
local handBrakeHandler = require(script.Parent.handBrakeHandler)
local nitroHandler = require(script.Parent.nitroHandler)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player.PlayerGui
local driveUI = ReplicatedStorage:FindFirstChild("DriveUI")
local touchGuiTemplate = driveUI and driveUI:FindFirstChild("TouchGui")

local enabled = false
local gui = nil
local arrowGui = nil
local connections = {}
local throttleAmount = 0
local brakeAmount = 0
local steeringTouchInputObject = nil
local gasPedalInputObject = nil
local brakePedalInputObject = nil
local nitroInputObject = nil
local handBrakeInputObject = nil

-- Arrow steering state
local leftArrowInputObject = nil
local rightArrowInputObject = nil
local steeringDirection = 0 -- -1 left, 0 none, +1 right

local function onInputEnded(inputObject: InputObject)
	inputObject:RemoveTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)

	if inputObject == steeringTouchInputObject then
		steeringTouchInputObject = nil
	elseif inputObject == leftArrowInputObject then
		leftArrowInputObject = nil
		steeringDirection = if rightArrowInputObject then 1 else 0
	elseif inputObject == rightArrowInputObject then
		rightArrowInputObject = nil
		steeringDirection = if leftArrowInputObject then -1 else 0
	elseif inputObject == gasPedalInputObject then
		gasPedalInputObject = nil
		throttleAmount = 0
	elseif inputObject == brakePedalInputObject then
		brakePedalInputObject = nil
		brakeAmount = 0
	elseif inputObject == nitroInputObject then
		nitroInputObject = nil
		nitroHandler(Constants.TOUCH_NITRO_BIND_NAME, Enum.UserInputState.End)
	elseif inputObject == handBrakeInputObject then
		handBrakeInputObject = nil
		handBrakeHandler(Constants.TOUCH_HAND_BRAKE_BIND_NAME, Enum.UserInputState.End)
	end
end

local function onGasPedalInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	gasPedalInputObject = inputObject
	throttleAmount = 1
end

local function onBrakePedalInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	brakePedalInputObject = inputObject
	brakeAmount = 1
end

local function onLeftArrowInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	leftArrowInputObject = inputObject
	steeringDirection = -1
end

local function onRightArrowInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	rightArrowInputObject = inputObject
	steeringDirection = 1
end

local function onNitroButtonInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	nitroInputObject = inputObject
	nitroHandler(Constants.TOUCH_NITRO_BIND_NAME, Enum.UserInputState.Begin)
end

local function onHandBrakeInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	inputObject:AddTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG)
	handBrakeInputObject = inputObject
	handBrakeHandler(Constants.TOUCH_HAND_BRAKE_BIND_NAME, Enum.UserInputState.Begin)
end

local function onExitButtonInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	exitHandlerAsync(Constants.TOUCH_EXIT_BIND_NAME, Enum.UserInputState.Begin)
end

local function onCycleCameraModeButtonInputBegan(inputObject: InputObject)
	if inputObject:HasTag(Constants.TOUCH_INPUT_OBJECT_IGNORE_TAG) then return end
	cycleCameraModeHandler(Constants.TOUCH_CYCLE_CAMERA_MODE_BIND_NAME, Enum.UserInputState.Begin)
end

local function updateScale()
	if not gui then return end
	local minScreenSize = math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
	local isSmallScreen = minScreenSize < Constants.UI_SMALL_SCREEN_THRESHOLD
	local uiScale = gui:FindFirstChild("UIScale")
	if uiScale then
		uiScale.Scale = if isSmallScreen then Constants.UI_SMALL_SCREEN_SCALE else 1
	end
end

-- Create arrow steering buttons programmatically
local function createArrowButtons()
	arrowGui = Instance.new("ScreenGui")
	arrowGui.Name = "SteeringArrows"
	arrowGui.ResetOnSpawn = false
	arrowGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	arrowGui.Parent = playerGui

	-- Container for both arrows (bottom left)
	local container = Instance.new("Frame")
	container.Name = "ArrowContainer"
	container.Size = UDim2.new(0.25, 0, 0.15, 0)
	container.Position = UDim2.new(0.02, 0, 0.88, 0)
	container.AnchorPoint = Vector2.new(0, 0.5)
	container.BackgroundTransparency = 1
	container.Parent = arrowGui

	-- Left arrow button
	local leftArrow = Instance.new("TextButton")
	leftArrow.Name = "LeftArrow"
	leftArrow.Size = UDim2.new(0.48, 0, 1, 0)
	leftArrow.Position = UDim2.new(0, 0, 0, 0)
	leftArrow.BackgroundColor3 = Color3.new(0.15, 0.15, 0.15)
	leftArrow.BackgroundTransparency = 0.3
	leftArrow.Text = "<"
	leftArrow.TextColor3 = Color3.new(1, 1, 1)
	leftArrow.TextScaled = true
	leftArrow.Font = Enum.Font.GothamBold
	leftArrow.AutoButtonColor = true
	leftArrow.Active = true
	leftArrow.Parent = container

	local leftCorner = Instance.new("UICorner")
	leftCorner.CornerRadius = UDim.new(0.15, 0)
	leftCorner.Parent = leftArrow

	local leftStroke = Instance.new("UIStroke")
	leftStroke.Color = Color3.new(1, 1, 1)
	leftStroke.Thickness = 1
	leftStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	leftStroke.Parent = leftArrow

	-- Right arrow button
	local rightArrow = Instance.new("TextButton")
	rightArrow.Name = "RightArrow"
	rightArrow.Size = UDim2.new(0.48, 0, 1, 0)
	rightArrow.Position = UDim2.new(0.52, 0, 0, 0)
	rightArrow.BackgroundColor3 = Color3.new(0.15, 0.15, 0.15)
	rightArrow.BackgroundTransparency = 0.3
	rightArrow.Text = ">"
	rightArrow.TextColor3 = Color3.new(1, 1, 1)
	rightArrow.TextScaled = true
	rightArrow.Font = Enum.Font.GothamBold
	rightArrow.AutoButtonColor = true
	rightArrow.Active = true
	rightArrow.Parent = container

	local rightCorner = Instance.new("UICorner")
	rightCorner.CornerRadius = UDim.new(0.15, 0)
	rightCorner.Parent = rightArrow

	local rightStroke = Instance.new("UIStroke")
	rightStroke.Color = Color3.new(1, 1, 1)
	rightStroke.Thickness = 1
	rightStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rightStroke.Parent = rightArrow

	-- Connect arrow inputs
	table.insert(connections, leftArrow.InputBegan:Connect(onLeftArrowInputBegan))
	table.insert(connections, rightArrow.InputBegan:Connect(onRightArrowInputBegan))

	return leftArrow, rightArrow
end

local Touch = {}

function Touch:getThrottleAndSteering(): (number, number)
	local throttle = throttleAmount - brakeAmount
	local steering = steeringDirection
	return throttle, steering
end

function Touch:enable()
	if enabled then return end
	if not touchGuiTemplate then
		warn("[Touch] TouchGui template not found - touch controls disabled")
		return
	end
	enabled = true

	gui = touchGuiTemplate:Clone()
	gui.Parent = playerGui

	-- Hide the wheel since we're using arrows instead
	local wheel = gui:FindFirstChild("Wheel")
	if wheel then
		wheel.Visible = false
	end

	-- Create arrow buttons for steering
	createArrowButtons()

	-- Setup connections (use FindFirstChild for optional buttons)
	local controls = gui:FindFirstChild("Controls")
	if controls then
		local gasButton = controls:FindFirstChild("GasButton")
		if gasButton then
			table.insert(connections, gasButton.InputBegan:Connect(onGasPedalInputBegan))
		end

		local brakeButton = controls:FindFirstChild("BrakeButton")
		if brakeButton then
			table.insert(connections, brakeButton.InputBegan:Connect(onBrakePedalInputBegan))
		end

		local handBrakeButton = controls:FindFirstChild("HandBrakeButton")
		if handBrakeButton then
			table.insert(connections, handBrakeButton.InputBegan:Connect(onHandBrakeInputBegan))
		end

		local nitroButton = controls:FindFirstChild("NitroButton")
		if nitroButton then
			table.insert(connections, nitroButton.InputBegan:Connect(onNitroButtonInputBegan))
		end
	end

	local misc = gui:FindFirstChild("Misc")
	if misc then
		local exitButton = misc:FindFirstChild("ExitButton")
		if exitButton then
			table.insert(connections, exitButton.InputBegan:Connect(onExitButtonInputBegan))
		end

		local cycleCameraButton = misc:FindFirstChild("CycleCameraModeButton")
		if cycleCameraButton then
			table.insert(connections, cycleCameraButton.InputBegan:Connect(onCycleCameraModeButtonInputBegan))
		end
	end

	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale))

	updateScale()
end

function Touch:disable()
	if not enabled then return end
	enabled = false

	disconnectAndClear(connections)

	-- Reset all input state
	throttleAmount = 0
	brakeAmount = 0
	steeringTouchInputObject = nil
	gasPedalInputObject = nil
	brakePedalInputObject = nil
	nitroInputObject = nil
	handBrakeInputObject = nil
	leftArrowInputObject = nil
	rightArrowInputObject = nil
	steeringDirection = 0

	if gui then
		gui:Destroy()
		gui = nil
	end

	if arrowGui then
		arrowGui:Destroy()
		arrowGui = nil
	end
end

return Touch
