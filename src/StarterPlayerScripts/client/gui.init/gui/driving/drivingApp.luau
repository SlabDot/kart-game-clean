local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local SoundService = game:GetService('SoundService')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')
local useDriving = require('../react-hooks/useDriving')
local useMenu = require('../react-hooks/useMenu')

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

local SPAWN_DISTANCE_THRESHOLD = 50 -- Show button if spawn is farther than this

-- IMPORTANT: Stop the original engine sound if it's playing by default
-- This prevents the shared sound from playing on the server/all clients
do
	local originalEngineSound = SoundService:FindFirstChild("engine")
	if originalEngineSound and originalEngineSound.Playing then
		originalEngineSound.Playing = false
	end
end

-- Check if player has a kart spawned
local function hasKart(): boolean
	local player = Players.LocalPlayer
	return workspace:FindFirstChild("kart_" .. player.Name) ~= nil
end

-- Check if tutorial is active (beam is showing)
local function isTutorialActive(): boolean
	local player = Players.LocalPlayer
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then return false end
	return playerGui:FindFirstChild("TutorialHint") ~= nil
end

-- Get player's current stage
local function getPlayerStage(): number
	local player = Players.LocalPlayer
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return 0 end
	local stage = leaderstats:FindFirstChild("Stage")
	if not stage then return 0 end
	return stage.Value or 0
end

-- Find checkpoint by stage
local function findCheckpoint(stage: number): Instance?
	local checkpointsFolder = workspace:FindFirstChild("Checkpoints")
	if not checkpointsFolder then return nil end
	return checkpointsFolder:FindFirstChild("Checkpoint" .. stage)
		or checkpointsFolder:FindFirstChild("Checkpont" .. stage)
		or checkpointsFolder:FindFirstChild(tostring(stage))
end

-- Get distance to nearest spawn point
local function getDistanceToNearestSpawn(): number
	local player = Players.LocalPlayer
	local character = player.Character
	if not character then return math.huge end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return math.huge end

	local nearestDist = math.huge
	local stage = getPlayerStage()

	-- Find the appropriate spawn folder
	local spawnFolder = nil
	if stage > 0 then
		local checkpoint = findCheckpoint(stage)
		if checkpoint then
			spawnFolder = checkpoint:FindFirstChild("Spawn")
		end
	end
	-- Fallback to main spawn
	if not spawnFolder then
		spawnFolder = workspace:FindFirstChild("Spawn")
	end

	if not spawnFolder then return math.huge end

	-- Find nearest spawn point
	for _, spawnModel in spawnFolder:GetChildren() do
		if not spawnModel:IsA("Model") then continue end
		for _, part in spawnModel:GetDescendants() do
			if part:IsA("ProximityPrompt") and part.Parent:IsA("BasePart") then
				local dist = (part.Parent.Position - hrp.Position).Magnitude
				if dist < nearestDist then
					nearestDist = dist
				end
			end
		end
	end

	return nearestDist
end

local function openVehicleSelection()
	-- Fire signal to open React KartSelectApp via menuApp
	net.client.openVehicleSelection:Fire()
end

function SpawnCarButton(props: {onClick: () -> ()})
	return React.createElement(StyledButton, {
		AnchorPoint = Vector2.new(.5, 1),
		Size = UDim2.fromScale(.38, .11),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Position = UDim2.fromScale(.5, .9),
		onClick = props.onClick,
	}, {
		-- Outer glow effect
		React.createElement('Frame', {
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromScale(.5, .5),
			Size = UDim2.fromScale(1.06, 1.2),
			BackgroundColor3 = Color3.fromRGB(150, 200, 255),
			BackgroundTransparency = 0.5,
			ZIndex = 0,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(0.25),
			}),
		}),
		-- Main button frame (icy with good contrast)
		React.createElement('Frame', {
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromScale(.5, .5),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(60, 120, 180),
			ZIndex = 1,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(0.2),
			}),
			React.createElement('UIStroke', {
				Thickness = 3,
				Color = Color3.fromRGB(200, 230, 255),
			}),
			React.createElement('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 180, 230)),
					ColorSequenceKeypoint.new(0.4, Color3.fromRGB(70, 140, 200)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 100, 160)),
				}),
				Rotation = 90,
			}),
			-- Shimmer highlight (top)
			React.createElement('Frame', {
				Size = UDim2.fromScale(0.9, 0.25),
				Position = UDim2.fromScale(0.5, 0.08),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0.7,
				ZIndex = 2,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.5),
				}),
			}),
			-- Snowflake icon
			React.createElement('TextLabel', {
				Text = '❄️',
				Position = UDim2.fromScale(0.08, 0.5),
				Size = UDim2.fromScale(0.14, 0.7),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				TextScaled = true,
				ZIndex = 3,
			}),
			-- Button text
			React.createElement(StyledText, {
				Text = 'SNOWMOBILE',
				Thickness = UDim.new(.25),
				Position = UDim2.fromScale(0.55, 0.5),
				Size = UDim2.fromScale(0.78, 0.7),
				AnchorPoint = Vector2.new(.5, .5),
				ZIndex = 3,
			}),
		}),
	})
end

local function NitroBar(props: {nitro: React.Binding<number>})
	local nitroBlue = Color3.fromRGB(0, 150, 255)    -- Nitro blue
	local nitroBlueLight = Color3.fromRGB(50, 180, 255) -- Lighter when full

	local ratio = props.nitro:map(function(num)
		return math.clamp(num, 0, 1)
	end)

	local barColor = ratio:map(function(num)
		return nitroBlue:Lerp(nitroBlueLight, num)
	end)

	return React.createElement('Frame', {
		key = 'nitro-container',
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1)
	}, {
		-- "Nitro" label on the left
		React.createElement('TextLabel', {
			key = 'nitro-label',
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.18, 2.5),
			Position = UDim2.fromScale(0, -0.75),
			Text = 'Nitro',
			TextColor3 = nitroBlue,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement('UIStroke', {
				key = 'text-stroke',
				Color = Color3.new(0, 0, 0),
				Thickness = 2,
			})
		}),
		-- The bar
		React.createElement('Frame', {
			key = 'nitro-bar',
			BackgroundColor3 = Color3.new(.15,.15,.15),
			Size = UDim2.fromScale(0.8, 1),
			Position = UDim2.fromScale(0.2, 0),
		}, {
			React.createElement(UIStrokeScale, {Thickness = UDim.new(.3), Color = Color3.fromRGB(0, 80, 150)}, {}),
			React.createElement('UICorner', {CornerRadius = UDim.new(.5)}, {}),

			React.createElement('Frame', {
				key = 'fill',
				Size = ratio:map(function(num) return UDim2.fromScale(num, 1) end),
				BackgroundColor3 = barColor
			}, {
				React.createElement('UICorner', {CornerRadius = UDim.new(.5)}, {}),
				React.createElement('UIGradient', {Rotation = 90, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(.8,.8,.8))})
			})
		})
	})
end

local function SpeedBar(props: {speed: React.Binding<number>})
	local color0 = Color3.new(0,1,.2)
	local color1 = Color3.new(1,0,0)
	
	local ratio = props.speed:map(function(num)
		return math.clamp(num/105, 0, 1)
	end)
	
	local barColor = ratio:map(function(num)
		return color0:Lerp(color1, num)
	end)
	
	local speed_text = props.speed:map(function(num)
		return string.format('%.2f', num)
	end)

	return React.createElement('Frame', {
		key = 'bar',
		BackgroundColor3 = Color3.new(.1,.1,.1),
		Size = UDim2.fromScale(1, 1)
	}, {
		React.createElement(UIStrokeScale, {Thickness = UDim.new(.17), Color = Color3.new(.1,.1,.1)}, {}),
		React.createElement('UICorner', {CornerRadius = UDim.new(.1)}, {}),

		React.createElement('Frame', {
			key = 'fill',
			Size = ratio:map(function(num) return UDim2.fromScale(num, 1) end),
			BackgroundColor3 = barColor
		}, {
			React.createElement('UICorner', {CornerRadius = UDim.new(.1)}, {}),
			React.createElement('UIGradient', {Rotation = 90, Color = ColorSequence.new(Color3.new(1,1,1), Color3.new(.7,.7,.7))})
		}),

		React.createElement(StyledText, {
			key = 'speed',
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.98, 0.8),
			Text = speed_text,
			AutoLocalize = false,
			Thickness = UDim.new(.1)
		})
	})
end

local function drivingApp()
	local dead = useDead()
	local driving = useDriving()
	local speed, setSpeed = React.useBinding(0)
	local nitro, setNitro = React.useBinding(1)
	local menu, setMenu = useMenu()

	-- Track tutorial state
	local tutorialActive, setTutorialActive = React.useState(false)

	-- Check tutorial state periodically
	React.useEffect(function()
		if globals.isEditor then return end

		local function checkTutorial()
			setTutorialActive(isTutorialActive())
		end

		checkTutorial()
		local connection = RunService.Heartbeat:Connect(checkTutorial)

		return function()
			connection:Disconnect()
		end
	end, {})

	-- Spawn button visible when not driving, not dead, and tutorial not active
	local showSpawnButton = not driving and not dead and not tutorialActive

	React.useEffect(function()
		if menu > 0 then return end

		local cnc: RBXScriptConnection?
		local nitroConn: RBXScriptConnection?
		local localEngineSound: Sound? = nil

		globals.editorSafe(nil, function()
			local camera = workspace.CurrentCamera
			local speedVal = game:GetService('Players').LocalPlayer.speed :: NumberValue

			-- Clone the engine sound to avoid network replication issues
			-- The original SoundService.engine might have Playing=true by default
			local originalSound = SoundService:FindFirstChild("engine")
			if originalSound then
				localEngineSound = originalSound:Clone()
				localEngineSound.Name = "engine_local_" .. Players.LocalPlayer.Name
				localEngineSound.Parent = SoundService
				localEngineSound.Playing = false -- Ensure it starts stopped
			end

			cnc = speedVal.Changed:Connect(function(new)
				setSpeed(new)

				if driving and localEngineSound then
					camera.FieldOfView = 70 + new/4
					if not localEngineSound.Playing then
						localEngineSound.Playing = true
					end
					-- Update pitch based on speed
					local pitchEffect = localEngineSound:FindFirstChild("pitch")
					if pitchEffect then
						pitchEffect.Octave = 0.5 + new/80
					end
				end
			end)

			-- Read nitro from kart engine
			local player = Players.LocalPlayer
			local kart = workspace:FindFirstChild("kart_" .. player.Name)
			if kart then
				local engine = kart:FindFirstChild("Engine")
				if engine then
					-- Initial value
					setNitro(engine:GetAttribute("_nitro") or 1)
					-- Listen for changes
					nitroConn = engine:GetAttributeChangedSignal("_nitro"):Connect(function()
						setNitro(engine:GetAttribute("_nitro") or 1)
					end)
				end
			end
		end)

		return function()
			globals.editorSafe(nil, function()
				workspace.CurrentCamera.FieldOfView = 70
			end)
			-- Clean up the cloned sound
			if localEngineSound then
				localEngineSound:Stop()
				localEngineSound:Destroy()
				localEngineSound = nil
			end
			if cnc then cnc:Disconnect() end
			if nitroConn then nitroConn:Disconnect() end
		end

	end, {driving, menu})

	if menu > 0 then return end

	return React.createElement('Frame', {
		key = 'driver-main',
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1)
	}, {
		-- Show spawn button when not driving and not dead
		if showSpawnButton then
			React.createElement(SpawnCarButton, {
				onClick = function()
					openVehicleSelection()
				end
			})
			else nil,
		if driving and not dead then
			React.createElement('Frame', {
				key = 'bars-container',
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(.6, .08),
				AnchorPoint = Vector2.new(.5, 1),
				Position = UDim2.fromScale(.5, .95),
				BackgroundTransparency = 1,
			}, {
				React.createElement('UIListLayout', {
					key = 'layout',
					FillDirection = Enum.FillDirection.Vertical,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0.15, 0),
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
				}),
				-- Nitro bar
				React.createElement('Frame', {
					key = 'nitro-holder',
					Size = UDim2.fromScale(1, 0.18),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
				}, {
					React.createElement(NitroBar, {nitro = nitro})
				}),
				-- Speed bar
				React.createElement('Frame', {
					key = 'speed-holder',
					Size = UDim2.fromScale(1, 0.6),
					BackgroundTransparency = 1,
					LayoutOrder = 2,
				}, {
					React.createElement(SpeedBar, {speed = speed})
				})
			})
			else nil
	})
end

return drivingApp
