--[[
	Death Screen - Revamped layout and animations
	Responsive sizing based on screen size
]]

local rs = game:GetService('ReplicatedStorage').shared
local startergui = game:GetService('StarterGui')
local ps = game:GetService('Players')
local RunService = game:GetService('RunService')
local TweenService = game:GetService('TweenService')
local SoundService = game:GetService('SoundService')
local GuiService = game:GetService('GuiService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')
local SnowTheme = require('../components/snowTheme')

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')

local img = require(rs.img)
local Progress = require('../menu/progress')

-- Get screen size category and scaling factor
local function useScreenSize()
	local camera = workspace.CurrentCamera
	local viewportSize, setViewportSize = React.useState(camera and camera.ViewportSize or Vector2.new(1920, 1080))

	React.useEffect(function()
		if not camera then return end
		local connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setViewportSize(camera.ViewportSize)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	local width = viewportSize.X
	local height = viewportSize.Y
	local minDim = math.min(width, height)

	-- Determine if mobile (small screen or portrait)
	local isMobile = minDim < 600 or (height > width)
	local isTablet = minDim >= 600 and minDim < 1000

	-- Calculate scale factor based on screen height
	local baseHeight = 800
	local scaleFactor = math.clamp(height / baseHeight, 0.5, 1.5)

	if isMobile then
		scaleFactor = scaleFactor * 0.75
	elseif isTablet then
		scaleFactor = scaleFactor * 0.9
	end

	return {
		isMobile = isMobile,
		isTablet = isTablet,
		scale = scaleFactor,
		width = width,
		height = height,
	}
end

-- Play button click sound
local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

-- Hide/show topbar icons
local function setTopbarVisible(visible: boolean)
	globals.editorSafe(nil, function()
		local playerGui = ps.LocalPlayer:FindFirstChild("PlayerGui")
		if not playerGui then return end

		-- Hide TopbarStandard (left/right icons)
		local topbarStandard = playerGui:FindFirstChild("TopbarStandard")
		if topbarStandard then
			topbarStandard.Enabled = visible
		end

		-- Hide TopbarCentered (progress bar area)
		local topbarCentered = playerGui:FindFirstChild("TopbarCentered")
		if topbarCentered then
			topbarCentered.Enabled = visible
		end
	end)
end

-- Dramatic "YOU DIED" title with slam animation
local function DeathTitle(props: { screen: any })
	local screen = props.screen
	local scale, scaleMotion = useMotion(2)
	local yOffset, yOffsetMotion = useMotion(-100)
	local rotation, rotationMotion = useMotion(-8)
	local textAlpha, textAlphaMotion = useMotion(1)

	React.useEffect(function()
		local running = true

		task.spawn(function()
			task.wait(0.1)
			scaleMotion:spring(1, { tension = 300, friction = 18 })
			yOffsetMotion:spring(0, { tension = 300, friction = 18 })
			rotationMotion:spring(0, { tension = 300, friction = 18 })
			textAlphaMotion:tween(0, { time = 0.25, style = Enum.EasingStyle.Quad })
		end)

		return function()
			running = false
		end
	end, {})

	-- Calculate pixel size based on screen
	local titleHeight = math.floor(screen.height * 0.1)
	titleHeight = math.clamp(titleHeight, 40, 90)
	local titleWidth = titleHeight * 4

	return React.createElement('Frame', {
		Size = UDim2.new(0, titleWidth, 0, titleHeight),
		Position = yOffset:map(function(y) return UDim2.new(0.5, 0, 0.15, y) end),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 25,
	}, {
		React.createElement('UIScale', { Scale = scale }),

		-- Shadow
		shadow = React.createElement('TextLabel', {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.502, 0.52),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "YOU DIED",
			TextColor3 = Color3.fromRGB(60, 0, 0),
			TextTransparency = 0.4,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			Rotation = rotation,
			ZIndex = 24,
		}),

		-- Main title
		title = React.createElement('TextLabel', {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "YOU DIED",
			TextColor3 = Color3.fromRGB(255, 70, 70),
			TextTransparency = textAlpha,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			Rotation = rotation,
			ZIndex = 25,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(30, 0, 0),
				Thickness = UDim.new(0.05, 2),
			}),
		}),
	})
end

-- Animated button with staggered entrance
local function DeathButton(props: {
	icon: string,
	text: string,
	color1: Color3,
	color2: Color3,
	onClick: () -> (),
	delay: number,
	badge: string?,
	badgeColor: Color3?,
	featured: boolean?,
	screen: any,
})
	local screen = props.screen
	local slideX, slideXMotion = useMotion(-1)
	local buttonAlpha, buttonAlphaMotion = useMotion(1)
	local buttonScale, buttonScaleMotion = useMotion(0.8)
	local isHovered, setIsHovered = React.useState(false)
	local pulseScale, pulseScaleMotion = useMotion(1)

	React.useEffect(function()
		local running = true
		task.spawn(function()
			task.wait(props.delay)
			if not running then return end
			slideXMotion:spring(0, { tension = 250, friction = 18 })
			buttonAlphaMotion:tween(0, { time = 0.3, style = Enum.EasingStyle.Quad })
			buttonScaleMotion:spring(1, { tension = 300, friction = 15 })
		end)

		if props.featured then
			task.spawn(function()
				task.wait(props.delay + 0.5)
				while running do
					pulseScaleMotion:spring(1.03, { tension = 150, friction = 8 })
					task.wait(0.8)
					pulseScaleMotion:spring(1, { tension = 150, friction = 8 })
					task.wait(0.8)
				end
			end)
		end

		return function() running = false end
	end, {})

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:spring(1.05, { tension = 400, friction = 12 })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:spring(1, { tension = 300, friction = 15 })
	end

	local baseColor1 = props.color1 or Color3.fromRGB(50, 120, 180)
	local baseColor2 = props.color2 or Color3.fromRGB(120, 200, 255)
	local c1 = isHovered and baseColor1:Lerp(Color3.new(1, 1, 1), 0.2) or baseColor1
	local c2 = isHovered and baseColor2:Lerp(Color3.new(1, 1, 1), 0.2) or baseColor2

	-- Calculate pixel size based on screen
	local buttonHeight = math.floor(screen.height * 0.1)
	buttonHeight = math.clamp(buttonHeight, 50, 90)
	local buttonWidth = math.floor(screen.width * 0.35)
	buttonWidth = math.clamp(buttonWidth, 220, 450)

	return React.createElement('Frame', {
		Size = UDim2.new(0, buttonWidth, 0, buttonHeight),
		Position = UDim2.fromScale(slideX:map(function(v) return 0.5 + v end), 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 20,
	}, {
		React.createElement('UIScale', { Scale = props.featured and pulseScale or buttonScale }),

		-- Button
		button = React.createElement('TextButton', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = buttonAlpha,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 20,
			[React.Event.Activated] = function()
				playClick()
				props.onClick()
			end,
			[React.Event.MouseEnter] = onHoverStart,
			[React.Event.MouseLeave] = onHoverEnd,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(0.3, 0) }),
			React.createElement('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, c1),
					ColorSequenceKeypoint.new(1, c2),
				}),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = isHovered and Color3.new(1, 1, 1) or SnowTheme.strokes.light,
				Thickness = UDim.new(0.06, 2),
			}),

			-- Content layout
			layout = React.createElement('Frame', {
				Size = UDim2.fromScale(0.95, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 21,
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0.02, 0),
				}),

				-- Icon
				icon = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(0.75, 0.75),
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					BackgroundTransparency = 1,
					Image = props.icon,
					ScaleType = Enum.ScaleType.Fit,
					LayoutOrder = 1,
					ZIndex = 22,
				}),

				-- Text
				text = React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.65, 0.55),
					BackgroundTransparency = 1,
					Text = props.text,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					TextXAlignment = Enum.TextXAlignment.Left,
					LayoutOrder = 2,
					ZIndex = 22,
				}, {
					React.createElement(UIStrokeScale, {
						Color = SnowTheme.colors.midnight.darker,
						Thickness = UDim.new(0.06, 1),
					}),
				}),
			}),

			-- Badge
			props.badge and React.createElement('Frame', {
				Size = UDim2.fromScale(0.15, 0.45),
				Position = UDim2.fromScale(0.92, 0.18),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = props.badgeColor or Color3.fromRGB(255, 80, 80),
				Rotation = 10,
				ZIndex = 25,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.3, 0) }),
				React.createElement('UIStroke', {
					Color = Color3.new(1, 1, 1),
					Thickness = 1.5,
				}),
				React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.9, 0.85),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = props.badge,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBlack,
					ZIndex = 26,
				}),
			}),
		}),
	})
end

-- Countdown timer bar
local function CountdownBar(props: { onComplete: () -> (), screen: any })
	local screen = props.screen
	local fillWidth, fillWidthMotion = useMotion(1)
	local timer, setTimer = React.useBinding(30)
	local barScale, barScaleMotion = useMotion(0)
	local textPulse, textPulseMotion = useMotion(1)

	React.useEffect(function()
		local goal = tick() + 30
		local running = true

		task.wait(0.6)
		barScaleMotion:spring(1, { tension = 300, friction = 15 })
		fillWidthMotion:tween(0, { time = 30, style = Enum.EasingStyle.Linear })

		local timerThread = task.spawn(function()
			while running do
				local remaining = math.max(0, goal - tick())
				setTimer(math.ceil(remaining))

				if remaining <= 5 and remaining > 0 then
					textPulseMotion:spring(1.2, { tension = 400, friction = 8 })
					task.wait(0.1)
					textPulseMotion:spring(1, { tension = 400, friction = 8 })
				end

				if remaining <= 0 then
					if props.onComplete then props.onComplete() end
					break
				end
				task.wait(0.05)
			end
		end)

		return function()
			running = false
			task.cancel(timerThread)
		end
	end, {})

	-- Calculate pixel size based on screen
	local barHeight = math.floor(screen.height * 0.035 * screen.scale)
	barHeight = math.clamp(barHeight, 18, 28)
	local barWidth = math.floor(screen.width * 0.4 * screen.scale)
	barWidth = math.clamp(barWidth, 200, 350)

	return React.createElement('Frame', {
		Size = UDim2.new(0, barWidth, 0, barHeight),
		Position = UDim2.fromScale(0.5, 0.88),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 20,
	}, {
		React.createElement('UIScale', { Scale = barScale }),

		-- Warning text
		warning = React.createElement('TextLabel', {
			Size = UDim2.new(0, barWidth, 0, 16),
			Position = UDim2.fromScale(0.5, -0.8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "RESPAWNING IN...",
			TextColor3 = Color3.fromRGB(160, 160, 160),
			TextScaled = true,
			Font = Enum.Font.GothamMedium,
			ZIndex = 21,
		}),

		-- Bar background
		barBg = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(30, 30, 40),
			ZIndex = 20,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(0.5, 0) }),
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(70, 70, 90),
				Thickness = UDim.new(0.1, 1),
			}),

			-- Fill
			fill = React.createElement('Frame', {
				Size = fillWidth:map(function(w) return UDim2.fromScale(w, 1) end),
				BackgroundColor3 = SnowTheme.colors.icyBlue.medium,
				ZIndex = 21,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.5, 0) }),
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, SnowTheme.colors.icyBlue.light),
						ColorSequenceKeypoint.new(1, SnowTheme.colors.icyBlue.dark),
					}),
					Rotation = 90,
				}),
			}),
		}),

		-- Timer number
		timerNum = React.createElement('Frame', {
			Size = UDim2.fromScale(0.15, 1.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 25,
		}, {
			React.createElement('UIScale', { Scale = textPulse }),
			React.createElement('TextLabel', {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = timer:map(function(t) return tostring(t) end),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				ZIndex = 25,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.fromRGB(20, 20, 30),
					Thickness = UDim.new(0.08, 1),
				}),
			}),
		}),
	})
end

-- Main Death Screen
local function DeadApp(props: {deadcontext: () -> boolean})
	local deadcontext = props.deadcontext or useDead
	local dead = deadcontext()
	local screen = useScreenSize()

	local opacity, opacityMotion = useMotion(1)
	local debounce, setDebounce = React.useState(false)
	local shakeX, setShakeX = React.useState(0)

	-- Get player data
	local revives = globals.editorSafe(0, function() return ps.LocalPlayer:GetAttribute('revives') or 0 end)
	local hasSave = globals.editorSafe(false, function() return ps.LocalPlayer:GetAttribute('savepoint') ~= nil end)
	local hasCheck = globals.editorSafe(false, function() return ps.LocalPlayer:GetAttribute('checkpoint') ~= nil end)

	-- Click handlers
	local handleSavepoint = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function() net.respawn_from_save:FireServer() end)
	end, {debounce})

	local handleRestart = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function() net.respawn_from_start:FireServer() end)
	end, {debounce})

	local handleRevive = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function()
			local nodeNum = ps.LocalPlayer:GetAttribute('node') or ps.LocalPlayer:GetAttribute('clientNode')
			net.respawn_from_node:FireServer(nodeNum)
		end)
	end, {debounce})

	local handleAutoRespawn = React.useCallback(function()
		globals.editorSafe(nil, function() net.respawn_from_start:FireServer() end)
	end, {})

	-- Animation effects
	React.useEffect(function()
		local blur = globals.editorSafe({Destroy = function()end}, function()
			return Instance.new('BlurEffect', game:GetService('Lighting'))
		end)
		blur.Size = 0

		if not dead then
			opacityMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
			Progress.show()
			setTopbarVisible(true)
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		else
			opacityMotion:tween(0.3, { time = 0.4, style = Enum.EasingStyle.Quad })
			blur.Size = 20
			Progress.hide()
			setTopbarVisible(false)

			-- Screen shake on death
			task.spawn(function()
				for i = 1, 6 do
					local intensity = 0.012 * (1 - i/6)
					setShakeX(math.random(-1, 1) * intensity)
					task.wait(0.04)
				end
				setShakeX(0)
			end)

			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
			end)
		end

		return function()
			blur:Destroy()
			Progress.show()
			setTopbarVisible(true)
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		end
	end, {dead})

	if not dead then return nil end

	-- Calculate button delays for stagger effect
	local buttonIndex = 0
	local function getDelay()
		buttonIndex = buttonIndex + 1
		return 0.25 + (buttonIndex * 0.1)
	end

	-- Calculate container size based on screen
	local containerWidth = math.floor(screen.width * 0.45)
	containerWidth = math.clamp(containerWidth, 250, 500)
	local buttonSpacing = math.floor(screen.height * 0.02)
	buttonSpacing = math.clamp(buttonSpacing, 10, 20)

	return React.createElement('Frame', {
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(shakeX, 0),
		BackgroundColor3 = Color3.fromRGB(5, 5, 15),
		BackgroundTransparency = opacity,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, {
		-- Title
		title = React.createElement(DeathTitle, { screen = screen }),

		-- Buttons container (vertical stack in center)
		buttons = React.createElement('Frame', {
			Size = UDim2.new(0, containerWidth, 0.5, 0),
			Position = UDim2.fromScale(0.5, 0.52),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 15,
		}, {
			React.createElement('UIListLayout', {
				FillDirection = Enum.FillDirection.Vertical,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, buttonSpacing),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Revive button (first, featured)
			revive = React.createElement(DeathButton, {
				icon = img.heart,
				text = "REVIVE HERE",
				color1 = SnowTheme.colors.icyTeal.dark,
				color2 = SnowTheme.colors.icyTeal.light,
				onClick = handleRevive,
				delay = getDelay(),
				badge = revives > 0 and tostring(revives) or "-50%",
				badgeColor = revives > 0 and Color3.fromRGB(100, 200, 100) or Color3.fromRGB(255, 180, 50),
				featured = true,
				screen = screen,
			}),

			-- Savepoint button (if available)
			hasSave and React.createElement(DeathButton, {
				icon = img.point,
				text = "SAVEPOINT",
				color1 = SnowTheme.colors.glacial.gold,
				color2 = SnowTheme.colors.glacial.goldLight,
				onClick = handleSavepoint,
				delay = getDelay(),
				screen = screen,
			}),

			-- Checkpoint/Restart button
			restart = React.createElement(DeathButton, {
				icon = hasCheck and img.flag or img.reset,
				text = hasCheck and "CHECKPOINT" or "RESTART",
				color1 = SnowTheme.colors.icyBlue.dark,
				color2 = SnowTheme.colors.icyBlue.light,
				onClick = handleRestart,
				delay = getDelay(),
				screen = screen,
			}),
		}),

		-- Countdown bar
		countdown = React.createElement(CountdownBar, {
			onComplete = handleAutoRespawn,
			screen = screen,
		}),
	})
end

return DeadApp
