--[[
	winApp.luau

	Shows a victory animation when the player wins.
	Trophy bounces in with wobble animation, confetti particles, and "YOU WIN!" text.
]]

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local img = require(rs.img)

local useMotion = require('../react-hooks/useMotion')
local StyledText = require('../components/styled-text')

-- Animation timing
local ANIMATION_DURATION = 4 -- seconds before auto-hide

function WinApp()
	-- State
	local visible, setVisible = React.useState(false)

	-- Motion values for animations
	local bgTransparency, bgMotion = useMotion(1)
	local trophyScale, trophyScaleMotion = useMotion(0)
	local trophyY, trophyYMotion = useMotion(-0.5)
	local trophyRotation, setTrophyRotation = React.useState(0)
	local textScale, textScaleMotion = useMotion(0)
	local textY, textYMotion = useMotion(0.2)

	-- Wobble animation for trophy
	React.useEffect(function()
		if not visible then return end

		local startTime = tick()
		local connection: RBXScriptConnection?

		connection = RunService.Heartbeat:Connect(function()
			local elapsed = tick() - startTime
			-- Wobble decreases over time
			local wobbleIntensity = math.max(0, 15 - elapsed * 4)
			local wobble = math.sin(elapsed * 12) * wobbleIntensity
			setTrophyRotation(wobble)
		end)

		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end, {visible})

	-- Hide animation function (defined first so playWinAnimation can reference it)
	local function hideAnimation()
		-- Fade out
		bgMotion:spring(1, {
			mass = 1,
			tension = 200,
			friction = 25
		})
		trophyScaleMotion:spring(0, {
			mass = 1,
			tension = 200,
			friction = 20
		})
		trophyYMotion:spring(-0.5, {
			mass = 1,
			tension = 150,
			friction = 20
		})
		textScaleMotion:spring(0, {
			mass = 1,
			tension = 200,
			friction = 20
		})

		task.delay(0.4, function()
			setVisible(false)
		end)
	end

	-- Trigger animation function
	local function playWinAnimation()
		setVisible(true)

		-- Play win sound
		local winSound = SoundService:FindFirstChild("reward_win")
		if winSound then
			SoundService:PlayLocalSound(winSound)
		end

		-- Animate background fade in
		bgMotion:spring(0.4, {
			mass = 1,
			tension = 150,
			friction = 20
		})

		-- Trophy bounces in from top with spring
		task.delay(0.1, function()
			trophyScaleMotion:spring(1.2, {
				mass = 1,
				tension = 200,
				friction = 12
			})
			trophyYMotion:spring(0.35, {
				mass = 1,
				tension = 180,
				friction = 14
			})

			-- Scale back down after overshoot
			task.delay(0.3, function()
				trophyScaleMotion:spring(1, {
					mass = 1,
					tension = 250,
					friction = 18
				})
			end)
		end)

		-- Text pops in
		task.delay(0.4, function()
			textScaleMotion:spring(1.1, {
				mass = 1,
				tension = 220,
				friction = 15
			})
			textYMotion:spring(0, {
				mass = 1,
				tension = 200,
				friction = 18
			})

			task.delay(0.2, function()
				textScaleMotion:spring(1, {
					mass = 1,
					tension = 300,
					friction = 20
				})
			end)
		end)

		-- Auto-hide after duration
		task.delay(ANIMATION_DURATION, function()
			hideAnimation()
		end)
	end

	-- Listen for win event from server
	React.useEffect(function()
		local conn = net.player_won.OnClientEvent:Connect(function()
			playWinAnimation()
		end)

		return function()
			conn:Disconnect()
		end
	end, {})

	-- Don't render if not visible
	if not visible then
		return nil
	end

	return React.createElement("Frame", {
		key = "win-container",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 100,
	}, {
		-- Dark background overlay
		React.createElement("Frame", {
			key = "background",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = bgTransparency,
			BorderSizePixel = 0,
			ZIndex = 100,
		}),

		-- Confetti particles (gold sparkles)
		React.createElement("Frame", {
			key = "confetti-container",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 101,
		}, {
			-- Left sparkle burst
			React.createElement("ImageLabel", {
				key = "sparkle-left",
				Size = UDim2.fromScale(0.3, 0.3),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Position = UDim2.fromScale(0.2, 0.3),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://6034287594", -- sparkle/star
				ImageColor3 = Color3.fromRGB(255, 215, 0),
				ImageTransparency = bgTransparency:map(function(t) return math.min(1, t + 0.3) end),
				Rotation = 15,
			}),
			-- Right sparkle burst
			React.createElement("ImageLabel", {
				key = "sparkle-right",
				Size = UDim2.fromScale(0.25, 0.25),
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Position = UDim2.fromScale(0.8, 0.35),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://6034287594",
				ImageColor3 = Color3.fromRGB(255, 215, 0),
				ImageTransparency = bgTransparency:map(function(t) return math.min(1, t + 0.3) end),
				Rotation = -20,
			}),
		}),

		-- Trophy
		React.createElement("ImageLabel", {
			key = "trophy",
			Size = trophyScale:map(function(s)
				return UDim2.fromScale(0.35 * s, 0.35 * s)
			end),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = trophyY:map(function(y)
				return UDim2.fromScale(0.5, y)
			end),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = img.trophy,
			ImageColor3 = Color3.fromRGB(255, 215, 0), -- Gold tint
			Rotation = trophyRotation,
			ZIndex = 102,
		}, {
			-- Glow effect behind trophy
			React.createElement("ImageLabel", {
				key = "glow",
				Size = UDim2.fromScale(1.5, 1.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://5028857084", -- circular glow
				ImageColor3 = Color3.fromRGB(255, 200, 50),
				ImageTransparency = 0.7,
				ZIndex = -1,
			}),
		}),

		-- "YOU WIN!" text
		React.createElement("Frame", {
			key = "text-container",
			Size = textScale:map(function(s)
				return UDim2.fromScale(0.8 * s, 0.15 * s)
			end),
			Position = textY:map(function(offset)
				return UDim2.fromScale(0.5, 0.65 + offset)
			end),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 102,
		}, {
			React.createElement(StyledText, {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Text = "YOU WIN!",
				Thickness = UDim.new(0.35),
			}),
		}),
	})
end

return WinApp
