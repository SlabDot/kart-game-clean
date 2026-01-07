--[[
	Redresser.luau

	Auto-flips kart when stuck upside down.
	Reads settings from kart attributes.
]]

local Redresser = {}

local FLIPPED_LIMIT = -0.5
local TILTED_LIMIT = 0.5  -- ~60 degrees - triggers stuck detection
local UPRIGHT_LIMIT = 0.7
local MOVING_LIMIT = 10

function Redresser.init(car: Model)
	local chassis = car:FindFirstChild("Chassis")
	local redress = car:FindFirstChild("Redress")

	if not chassis or not redress then return end

	local redressOrientation = redress:FindFirstChild("RedressOrientation")
	if not redressOrientation then return end

	local redressParameters: { [string]: number } = {
		maxTimeFlipped = 2,
		maxTimeTilted = 1.5,  -- Shorter wait for tilted/stuck state
		redressMaxTorque = 500000,
		redressResponsiveness = 10,
	}

	local timeFlipped = 0
	local timeTilted = 0

	local function isFlipped(): boolean
		local chassisUp = chassis.CFrame.UpVector
		return chassisUp:Dot(Vector3.yAxis) < FLIPPED_LIMIT
	end

	local function isUpright(): boolean
		local chassisUp = chassis.CFrame.UpVector
		return chassisUp:Dot(Vector3.yAxis) > UPRIGHT_LIMIT
	end

	-- Tilted but not fully flipped (stuck at awkward angle like 60-120 degrees)
	local function isTilted(): boolean
		local chassisUp = chassis.CFrame.UpVector
		local dot = chassisUp:Dot(Vector3.yAxis)
		return dot < TILTED_LIMIT and dot >= FLIPPED_LIMIT
	end

	local function isMoving(): boolean
		return chassis.AssemblyLinearVelocity.Magnitude > MOVING_LIMIT
	end

	-- Enable the RedressOrientation constraint until the car has flipped upright
	local function redressAsync()
		local forward = chassis.CFrame.LookVector
		local cframe = CFrame.lookAt(Vector3.zero, forward, Vector3.yAxis)
		redressOrientation.CFrame = cframe
		redressOrientation.Enabled = true
		repeat
			task.wait()
		until isUpright()
		redressOrientation.Enabled = false
	end

	local function initialize()
		-- Cache the attribute values in a table and update them when the attribute changes.
		-- Only override defaults if the attribute actually exists
		for parameter, defaultValue in redressParameters do
			redress:GetAttributeChangedSignal(parameter):Connect(function()
				local attrValue = redress:GetAttribute(parameter)
				redressParameters[parameter] = attrValue or defaultValue
			end)

			local attrValue = redress:GetAttribute(parameter)
			if attrValue ~= nil then
				redressParameters[parameter] = attrValue
			end
		end

		task.spawn(function()
			while car.Parent do
				local deltaTime = task.wait(0.1)
				local moving = isMoving()

				-- If the car is currently flipped, keep track of the amount of time it has been flipped
				if isFlipped() and not moving then
					timeFlipped += deltaTime
					timeTilted = 0
				-- If the car is tilted/stuck at awkward angle (not flipped but not upright)
				elseif isTilted() and not moving then
					timeTilted += deltaTime
					timeFlipped = 0
				else
					timeFlipped = 0
					timeTilted = 0
				end

				-- Once the time flipped exceeds the limit, flip the car back over
				if timeFlipped >= redressParameters.maxTimeFlipped then
					timeFlipped = 0
					timeTilted = 0
					redressAsync()
				-- If tilted/stuck for too long, also trigger redress
				elseif timeTilted >= redressParameters.maxTimeTilted then
					timeFlipped = 0
					timeTilted = 0
					redressAsync()
				end
			end
		end)
	end

	initialize()
end

return Redresser
