local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local MarketplaceService = game:GetService("MarketplaceService")
local React = require(rs.dependencies.ReactLua.React)

local StyledButton = require('../../components/styled-button')
local StyledFrame = require('../../components/styled-frame')
local StyledText = require('../../components/styled-text')
local UIStrokeScale = require('../../components/uistrokescale')
local useMotion = require('../../react-hooks/useMotion')

local Trove = require(rs.dependencies.Trove)
local Observers = require(rs.dependencies.Observers)
local rewards = require(rs.rewards)
local net = require(rs.network)
local ShopConfig = require(rs.shopConfig)
local globals = require(rs.globals)

-- Timed reward times in MINUTES (for attribute lookup)
local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Module-level memory to persist claimed rewards across menu open/close
local claimedTimedRewardsMemory: {[number]: boolean} = {}
local claimedDailyRewardsMemory: {[number]: boolean} = {}

-- Play button click sound locally
local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

-- Pulsing notification badge showing count (snow themed - icy blue)
local function NotificationBadge(props: {count: number?})
	local count = props.count or 0
	local scale, scaleMotion = useMotion(1)
	local rotation, rotationMotion = useMotion(0)

	React.useEffect(function()
		local running = true
		local threads: {thread} = {}

		local scaleThread = task.spawn(function()
			while running do
				scaleMotion:tween(1.2, { time = 1.5, style = Enum.EasingStyle.Sine })
				task.wait(1.5)
				scaleMotion:tween(1, { time = 1.5, style = Enum.EasingStyle.Sine })
				task.wait(1.5)
			end
		end)
		table.insert(threads, scaleThread)

		local rotationThread = task.spawn(function()
			while running do
				rotationMotion:tween(8, { time = 0.3, style = Enum.EasingStyle.Sine })
				task.wait(0.3)
				rotationMotion:tween(-8, { time = 0.3, style = Enum.EasingStyle.Sine })
				task.wait(0.3)
				rotationMotion:tween(0, { time = 0.2, style = Enum.EasingStyle.Sine })
				task.wait(2)
			end
		end)
		table.insert(threads, rotationThread)

		return function()
			running = false
			for _, thread in threads do
				task.cancel(thread)
			end
		end
	end, {})

	if count <= 0 then return nil end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.35, 0.7),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Rotation = rotation,
	}, {
		React.createElement('UIScale', {
			Scale = scale,
		}),
		circle = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(80, 160, 220),
			ZIndex = 10,
		}, {
			React.createElement('UIAspectRatioConstraint'),
			React.createElement('UICorner', {
				CornerRadius = UDim.new(1, 0),
			}),
			React.createElement('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 200, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 140, 200)),
				}),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(0.08, 1),
				Color = Color3.fromRGB(200, 230, 255),
			}),
			React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.8, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(count),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				ZIndex = 11,
			}),
		}),
	})
end

-- Tab button with hover effects
local function TabButton(props: {
	size: UDim2,
	aspectRatio: number,
	layoutOrder: number,
	text: string,
	isActive: boolean,
	color1: Color3,
	color2: Color3,
	color3: Color3?,
	onActivated: (() -> ())?,
	notificationCount: number?,
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.08, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	-- Darken colors on hover
	local c1 = isHovered and props.color1:Lerp(Color3.new(0, 0, 0), 0.2) or props.color1
	local c2 = isHovered and props.color2:Lerp(Color3.new(0, 0, 0), 0.2) or props.color2
	local c3 = props.color3 and (isHovered and props.color3:Lerp(Color3.new(0, 0, 0), 0.2) or props.color3) or nil

	local gradientKeypoints = if c3 then {
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(0.7, c2),
		ColorSequenceKeypoint.new(1, c3),
	} else {
		ColorSequenceKeypoint.new(0, c1),
		ColorSequenceKeypoint.new(1, c2),
	}

	return React.createElement("TextButton", {
		Size = props.size,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		LayoutOrder = props.layoutOrder,
		Text = "",
		[React.Event.Activated] = props.onActivated,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UIAspectRatioConstraint", { AspectRatio = props.aspectRatio }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 1),
			Color = Color3.new(0, 0, 0),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.8, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Text = props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),
		props.notificationCount and React.createElement(NotificationBadge, { count = props.notificationCount }) or nil,
	})
end

-- Close button with hover effects (snow themed - icy blue)
local function CloseButton(props: { onActivated: () -> () })
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.15, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local c1 = isHovered and Color3.fromRGB(120, 180, 230):Lerp(Color3.new(1, 1, 1), 0.2) or Color3.fromRGB(120, 180, 230)
	local c2 = isHovered and Color3.fromRGB(60, 120, 170):Lerp(Color3.new(1, 1, 1), 0.2) or Color3.fromRGB(60, 120, 170)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.1, 0.14),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(100, 160, 210),
		Rotation = 45,
		Text = "",
		ZIndex = 999,
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.15, 2),
			Color = Color3.fromRGB(200, 230, 255),
		}),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, c1),
				ColorSequenceKeypoint.new(1, c2),
			}),
			Rotation = 90,
		}),
		xLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.7, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Rotation = -45,
			Text = "X",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 1000,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(40, 80, 120),
				Thickness = UDim.new(0.08, 1),
			}),
		}),
	})
end

-- Speed button with hover effects (disabled when owned)
local function SpeedButton(props: {
	layoutOrder: number,
	text: string,
	isOwned: boolean,
	isRainbow: boolean?,
	colors: {Color3}?,
	borderColor: Color3,
	onActivated: () -> (),
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		if props.isOwned then return end
		setIsHovered(true)
		buttonScaleMotion:tween(1.1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	-- Build gradient keypoints
	local gradientKeypoints = {}
	local colors = props.colors or {}
	for i, color in ipairs(colors) do
		local t = (i - 1) / math.max(1, #colors - 1)
		local finalColor = (isHovered and not props.isOwned) and color:Lerp(Color3.new(0, 0, 0), 0.2) or color
		table.insert(gradientKeypoints, ColorSequenceKeypoint.new(t, finalColor))
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 0.41),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		LayoutOrder = props.layoutOrder,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			if not props.isOwned then
				props.onActivated()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		corner = React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
		gradient = React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = props.isRainbow and 0 or 90,
		}),
		border = React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = props.borderColor,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		arrowIcon = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.18, 0.84),
			Position = UDim2.fromScale(0.12, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "rbxassetid://81975501213010",
		}, {
			aspectRatio = React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		}),
		label = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.65, 0.7),
			Position = UDim2.fromScale(0.58, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isOwned and "OWNED" or props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			stroke = React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),
	})
end

-- Skip All button with aurora borealis gradient and hover effects (snow themed)
local function SkipAllButton(props: { onActivated: () -> () })
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)
	local isPulsing = React.useRef(false)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		if not isPulsing.current then
			buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
		end
	end

	-- Subtle pulse every 2.5 seconds (scale bump)
	React.useEffect(function()
		local running = true
		local thread = task.spawn(function()
			while running do
				task.wait(2.5)
				if not running then break end
				-- Pulse up (only if not hovered)
				isPulsing.current = true
				buttonScaleMotion:tween(1.08, { time = 0.15, style = Enum.EasingStyle.Quad })
				task.wait(0.15)
				-- Pulse down
				buttonScaleMotion:tween(1, { time = 0.3, style = Enum.EasingStyle.Quad })
				task.wait(0.3)
				isPulsing.current = false
			end
		end)
		return function()
			running = false
			task.cancel(thread)
		end
	end, {})

	-- Aurora borealis colors (snow themed), darken on hover
	local colors = {
		Color3.fromRGB(100, 220, 180),
		Color3.fromRGB(120, 200, 230),
		Color3.fromRGB(150, 180, 255),
		Color3.fromRGB(180, 150, 230),
		Color3.fromRGB(200, 170, 255),
	}

	local gradientKeypoints = {}
	for i, color in ipairs(colors) do
		local t = (i - 1) / (#colors - 1)
		local finalColor = isHovered and color:Lerp(Color3.new(0, 0, 0), 0.2) or color
		table.insert(gradientKeypoints, ColorSequenceKeypoint.new(t, finalColor))
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.25, 0.7),
		Position = UDim2.fromScale(0.98, 0.05),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = 0,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = Color3.fromRGB(180, 210, 240),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Skip All",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(40, 60, 80),
				Thickness = UDim.new(0.06, 1),
			}),
		}),
	})
end

-- Daily Skip button (styled like SpeedButton with calendar icon)
local function DailySkipButton(props: {
	layoutOrder: number,
	text: string,
	isRainbow: boolean?,
	colors: {Color3}?,
	borderColor: Color3,
	onActivated: () -> (),
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	-- Build gradient keypoints
	local gradientKeypoints = {}
	local colors = props.colors or {}
	for i, color in ipairs(colors) do
		local t = (i - 1) / math.max(1, #colors - 1)
		local finalColor = isHovered and color:Lerp(Color3.new(0, 0, 0), 0.2) or color
		table.insert(gradientKeypoints, ColorSequenceKeypoint.new(t, finalColor))
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 0.41),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		LayoutOrder = props.layoutOrder,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = props.isRainbow and 0 or 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = props.borderColor,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		label = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),
	})
end

-- Claim All Daily button (snow themed - bright icy blue)
local function ClaimAllDailyButton(props: { onActivated: () -> () })
	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.32, 0.7),
		Position = UDim2.fromScale(0.82, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
	}, {
		React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 200, 255)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 170, 230)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 140, 200)),
			}),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = Color3.fromRGB(180, 220, 255),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Claim All",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(30, 70, 100),
				Thickness = UDim.new(0.06, 1),
			}),
		}),
	})
end

-- Hook to get claimable daily rewards count
local function useClaimableDailyRewardsCount()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function checkRewards()
			globals.editorSafe(nil, function()
				local player = ps.LocalPlayer
				local streak = player:GetAttribute('current_join_streak') or 0

				local claimableCount = 0
				for day = 1, math.min(streak, 7) do
					local claimed = player:GetAttribute('claimed_daily_rewards_' .. day)
					if not claimed then
						claimableCount = claimableCount + 1
					end
				end
				setCount(claimableCount)
			end)
		end

		checkRewards()

		local connections = {}
		globals.editorSafe(nil, function()
			local streakCnc = ps.LocalPlayer:GetAttributeChangedSignal('current_join_streak'):Connect(checkRewards)
			table.insert(connections, streakCnc)

			for i = 1, 7 do
				local cnc = ps.LocalPlayer:GetAttributeChangedSignal('claimed_daily_rewards_' .. i):Connect(checkRewards)
				table.insert(connections, cnc)
			end
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
		end
	end, {})

	return count
end

-- Format time as MM:SS
local function formatTime(seconds: number): string
	if seconds <= 0 then return "00:00" end
	local mins = math.floor(seconds / 60)
	local secs = math.floor(seconds % 60)
	return string.format("%02d:%02d", mins, secs)
end

-- Reward data with images and titles (snow themed colors)
local REWARD_DATA = {
	[1] = { image = 'rbxassetid://138638742624684', title = '500', color1 = Color3.fromRGB(50, 140, 100), color2 = Color3.fromRGB(80, 180, 130) }, -- Frosted green
	[2] = { image = 'rbxassetid://88233866393601', title = '1 Spin', color1 = Color3.fromRGB(100, 80, 160), color2 = Color3.fromRGB(150, 130, 200) }, -- Frosted violet
	[3] = { image = 'rbxassetid://130231962816306', title = '1 Skip', color1 = Color3.fromRGB(140, 80, 100), color2 = Color3.fromRGB(180, 120, 140) }, -- Frosted rose
	[4] = { image = 'rbxassetid://87842017184245', title = '1k', color1 = Color3.fromRGB(50, 140, 100), color2 = Color3.fromRGB(80, 180, 130) }, -- Frosted green
	[5] = { image = 'rbxassetid://116787931328566', title = '1 Revive', color1 = Color3.fromRGB(140, 80, 160), color2 = Color3.fromRGB(180, 130, 200) }, -- Frosted pink
	[6] = { image = 'rbxassetid://138591455641847', title = '1 Troll', color1 = Color3.fromRGB(60, 130, 180), color2 = Color3.fromRGB(100, 170, 220), isTroll = true }, -- Icy blue
	[7] = { image = 'rbxassetid://121440812569810', title = 'Car', color1 = Color3.fromRGB(180, 160, 100), color2 = Color3.fromRGB(220, 200, 140), isKart = true }, -- Glacial gold
	[8] = { image = 'rbxassetid://87842017184245', title = '2.5k', color1 = Color3.fromRGB(50, 140, 100), color2 = Color3.fromRGB(80, 180, 130) }, -- Frosted green
	[9] = { image = 'rbxassetid://138591455641847', title = '1 Scare', color1 = Color3.fromRGB(60, 70, 90), color2 = Color3.fromRGB(80, 95, 120), isTroll = true }, -- Frosted gray
	[10] = { image = 'rbxassetid://116787931328566', title = '2 Revive', color1 = Color3.fromRGB(140, 80, 160), color2 = Color3.fromRGB(180, 130, 200) }, -- Frosted pink
	[11] = { image = 'rbxassetid://119061609793420', title = '10k', color1 = Color3.fromRGB(50, 140, 100), color2 = Color3.fromRGB(80, 180, 130) }, -- Frosted green
	[12] = { image = 'rbxassetid://121440812569810', title = 'OP Car', color1 = Color3.fromRGB(180, 130, 80), color2 = Color3.fromRGB(220, 170, 120), isKart = true }, -- Glacial amber
}

local function RewardItem(props: {
	index: number,
	requiredMinutes: number,
	image: string,
	title: string,
	color1: Color3,
	color2: Color3,
	isReady: boolean,
	isClaimed: boolean,
	sessionTime: number,
	onClaim: ((minutes: number) -> ())?,
	layoutOrder: number?,
	isKart: boolean?,
	isTroll: boolean?,
})
	local requiredSeconds = props.requiredMinutes * 60
	local remaining = math.max(0, requiredSeconds - props.sessionTime)
	local canClaim = props.isReady and not props.isClaimed
	local isKart = props.isKart == true
	local isTroll = props.isTroll == true

	-- Hover state and animations
	local isHovered, setIsHovered = React.useState(false)
	local iconRotation, iconRotationMotion = useMotion(0)
	local iconScale, iconScaleMotion = useMotion(1)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		iconRotationMotion:tween(10, { time = 0.2, style = Enum.EasingStyle.Quad })
		iconScaleMotion:tween(1.15, { time = 0.2, style = Enum.EasingStyle.Quad })
		buttonScaleMotion:tween(1.04, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		iconRotationMotion:tween(0, { time = 0.2, style = Enum.EasingStyle.Quad })
		iconScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = props.isClaimed and Color3.fromRGB(80, 80, 80) or Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = props.layoutOrder or props.index,
		ZIndex = isHovered and 10 or 1,
		ClipsDescendants = false,
		[React.Event.Activated] = function()
			if canClaim and props.onClaim then
				props.onClaim(props.requiredMinutes)
			else
				playClick()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", {
			Scale = buttonScale,
		}),

		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1.4,
			DominantAxis = Enum.DominantAxis.Height,
		}),

		React.createElement("UICorner", {
			CornerRadius = UDim.new(0.06, 4),
		}),

		-- Colored gradient background (darkens on hover)
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, props.isClaimed and Color3.fromRGB(80, 80, 80) or (isHovered and props.color1:Lerp(Color3.new(0, 0, 0), 0.2) or props.color1)),
				ColorSequenceKeypoint.new(1, props.isClaimed and Color3.fromRGB(100, 100, 100) or (isHovered and props.color2:Lerp(Color3.new(0, 0, 0), 0.2) or props.color2)),
			}),
			Rotation = 90,
		}),

		-- Black outer stroke (thicker)
		outerStroke = React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.05, 4),
			Color = Color3.new(0, 0, 0),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Outer,
		}),
		-- Light inner stroke (thinner) - uses lighter version of box color
		innerStroke = React.createElement(UIStrokeScale, {
			Thickness = (isHovered and canClaim) and UDim.new(0.08, 2) or UDim.new(0.04, 1),
			Color = (isHovered and canClaim) and Color3.fromRGB(255, 255, 255) or props.color1:Lerp(Color3.new(1, 1, 1), 0.4),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),

		-- Title at TOP (hidden for karts)
		titleLabel = not isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.23),
			Position = UDim2.fromScale(0.5, 0.12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Reward image in CENTER (larger for karts), tilts and scales on hover
		rewardImage = React.createElement("ImageLabel", {
			Size = isKart and UDim2.fromScale(1.5, 1.2) or UDim2.fromScale(1, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = props.image,
			ImageTransparency = props.isClaimed and 0.5 or 0,
			Rotation = iconRotation,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UIScale", {
				Scale = iconScale,
			}),
		}),

		-- Mystery "???" for karts
		mysteryText = isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.65),
			Position = UDim2.fromScale(0.5, 0.38),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 8,
			Text = "???",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.08, 1),
			}),
		}),

		-- Timer/Claim/Claimed text at BOTTOM (snow themed)
		timerLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.23),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.isClaimed and "Claimed" or (canClaim and "CLAIM!" or formatTime(remaining)),
			TextColor3 = props.isClaimed and Color3.fromRGB(100, 180, 255) or (canClaim and Color3.fromRGB(100, 255, 220) or Color3.fromRGB(200, 230, 255)),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Troll corner icons (decorative)
		trollCorner1 = isTroll and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.4, 0.4),
			Position = UDim2.fromScale(0.18, 0.25),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = 0.6,
			Rotation = -15,
			ZIndex = 3,
		}),
		trollCorner2 = isTroll and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.38, 0.38),
			Position = UDim2.fromScale(0.82, 0.28),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = 0.5,
			Rotation = 20,
			ZIndex = 3,
		}),
		trollCorner3 = isTroll and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.35, 0.35),
			Position = UDim2.fromScale(0.2, 0.72),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = 0.55,
			Rotation = 10,
			ZIndex = 3,
		}),
		trollCorner4 = isTroll and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.4, 0.4),
			Position = UDim2.fromScale(0.78, 0.7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = 0.65,
			Rotation = -12,
			ZIndex = 3,
		}),
	})
end

-- Row of 4 reward items
local function RewardRow(props: {
	startIndex: number,
	sessionTime: number,
	claimedRewards: {[number]: boolean},
	layoutOrder: number?,
	onClaim: ((minutes: number) -> ())?,
})
	local items = {}
	for i = 0, 3 do
		local idx = props.startIndex + i
		if idx <= #TIMED_REWARD_MINUTES then
			local minutes = TIMED_REWARD_MINUTES[idx]
			local data = REWARD_DATA[idx] or REWARD_DATA[1]
			local requiredSeconds = minutes * 60
			local isReady = props.sessionTime >= requiredSeconds
			local isClaimed = props.claimedRewards[minutes] == true

			-- Wrap in container so layout controls container, button can scale freely
			items["reward" .. string.format("%02d", idx)] = React.createElement("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				LayoutOrder = idx,
				ClipsDescendants = false,
			}, {
				React.createElement(RewardItem, {
					index = idx,
					requiredMinutes = minutes,
					image = data.image,
					title = data.title,
					color1 = data.color1,
					color2 = data.color2,
					isReady = isReady,
					isClaimed = isClaimed,
					sessionTime = props.sessionTime,
					onClaim = props.onClaim,
					isKart = data.isKart,
					isTroll = data.isTroll,
				}),
			})
		end
	end

	local children = {
		layout = React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0.02),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalFlex = Enum.UIFlexAlignment.Fill,
		}),
	}
	for k, v in pairs(items) do
		children[k] = v
	end

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 0.31),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder or 0,
		ClipsDescendants = false,
	}, children)
end

-- Daily reward item (smaller, similar to screenshot design)
local function DailyRewardItem(props: {
	day: number,
	image: string,
	title: string,
	color1: Color3,
	color2: Color3,
	isClaimed: boolean,
	isReady: boolean,
	onClaim: (() -> ())?,
})
	local isButtonHovered, setIsButtonHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)
	local textFlash, textFlashMotion = useMotion(0)

	local canClaim = props.isReady and not props.isClaimed

	-- Flash green when ready to claim
	React.useEffect(function()
		if not canClaim then return end
		local running = true
		local thread = task.spawn(function()
			while running do
				textFlashMotion:tween(1, { time = 0.5, style = Enum.EasingStyle.Sine })
				task.wait(0.5)
				if not running then break end
				textFlashMotion:tween(0, { time = 0.5, style = Enum.EasingStyle.Sine })
				task.wait(0.5)
			end
		end)
		return function()
			running = false
			task.cancel(thread)
		end
	end, {canClaim})

	local function onButtonHoverStart()
		if not canClaim then return end
		setIsButtonHovered(true)
		buttonScaleMotion:tween(1.08, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onButtonHoverEnd()
		setIsButtonHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	-- Background color: snow themed gradient, gray if already claimed
	local bgGradient
	if props.isClaimed then
		-- Claimed: grayed out
		bgGradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 50, 50)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(35, 35, 35)),
		})
	else
		-- Normal background (icy blue)
		bgGradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 80, 110)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 55, 80)),
		})
	end

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = false,
	}, {
		React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 4) }),
		-- Background gradient based on state
		React.createElement("UIGradient", {
			Color = bgGradient,
			Rotation = 90,
		}),
		-- Black outer stroke (thicker)
		outerStroke = React.createElement(UIStrokeScale, {
			Color = Color3.new(0, 0, 0),
			Thickness = UDim.new(0.05, 4),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Outer,
		}),
		-- Light inner stroke (thinner, icy blue)
		innerStroke = React.createElement(UIStrokeScale, {
			Color = Color3.fromRGB(80, 140, 180),
			Thickness = UDim.new(0.02, 2),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),

		-- Title at top (smaller)
		titleLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.85, 0.15),
			Position = UDim2.fromScale(0.5, 0.12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.title,
			TextColor3 = canClaim and textFlash:map(function(t)
				return Color3.new(1, 1, 1):Lerp(Color3.fromRGB(100, 220, 255), t)
			end) or Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Reward image
		rewardImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.8, 0.55),
			Position = UDim2.fromScale(0.5, 0.48),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = props.image,
			ImageTransparency = props.isClaimed and 0.5 or 0,
			ScaleType = Enum.ScaleType.Fit,
		}),

		-- Claim button at bottom (interactive with hover effects)
		claimButton = React.createElement("TextButton", {
			Size = UDim2.fromScale(0.75, 0.18),
			Position = UDim2.fromScale(0.5, 0.86),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 10,
			[React.Event.Activated] = function()
				if canClaim and props.onClaim then
					playClick()
					props.onClaim()
				end
			end,
			[React.Event.MouseEnter] = onButtonHoverStart,
			[React.Event.MouseLeave] = onButtonHoverEnd,
		}, {
			React.createElement("UIScale", { Scale = buttonScale }),
			React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 180, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 120, 200)),
				}) or (canClaim and ColorSequence.new({
					ColorSequenceKeypoint.new(0, isButtonHovered and Color3.fromRGB(180, 250, 255) or Color3.fromRGB(140, 230, 255)),
					ColorSequenceKeypoint.new(1, isButtonHovered and Color3.fromRGB(50, 180, 230) or Color3.fromRGB(0, 150, 200)),
				}) or ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 120, 120)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 50, 50)),
				})),
				Rotation = 90,
			}),
			-- Black outer stroke (thicker)
			outerStroke = React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.12, 3),
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Outer,
			}),
			-- Inner stroke (changes color on hover)
			innerStroke = React.createElement(UIStrokeScale, {
				Color = props.isClaimed and Color3.fromRGB(100, 200, 255) or (canClaim and (isButtonHovered and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 240, 255)) or Color3.fromRGB(150, 150, 150)),
				Thickness = UDim.new(0.06, 2),
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}),
			-- Text label
			textLabel = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.85, 0.75),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 2,
				Text = props.isClaimed and "Claimed" or (canClaim and "Claim!" or "Day " .. props.day),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.08, 1),
				}),
			}),
		}),
	})
end

-- Day 7 large reward item (right side, bigger)
local function Day7RewardItem(props: {
	isClaimed: boolean,
	isReady: boolean,
	onClaim: (() -> ())?,
})
	local isButtonHovered, setIsButtonHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)
	local blushX, blushXMotion = useMotion(0)
	local blushY, blushYMotion = useMotion(0)

	local canClaim = props.isReady and not props.isClaimed

	local function onButtonHoverStart()
		if not canClaim then return end
		setIsButtonHovered(true)
		buttonScaleMotion:tween(1.08, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onButtonHoverEnd()
		setIsButtonHovered(false)
		buttonScaleMotion:tween(1, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	-- Blush moves around corners clockwise
	React.useEffect(function()
		if props.isClaimed then return end

		local running = true
		local thread = task.spawn(function()
			-- Start at top-left corner
			blushXMotion:set(0.15)
			blushYMotion:set(0.15)

			while running do
				-- Top-left to top-right
				blushXMotion:tween(0.85, { time = 1.2, style = Enum.EasingStyle.Sine, direction = Enum.EasingDirection.InOut })
				task.wait(1.2)
				if not running then break end

				-- Top-right to bottom-right
				blushYMotion:tween(0.85, { time = 1.2, style = Enum.EasingStyle.Sine, direction = Enum.EasingDirection.InOut })
				task.wait(1.2)
				if not running then break end

				-- Bottom-right to bottom-left
				blushXMotion:tween(0.15, { time = 1.2, style = Enum.EasingStyle.Sine, direction = Enum.EasingDirection.InOut })
				task.wait(1.2)
				if not running then break end

				-- Bottom-left to top-left
				blushYMotion:tween(0.15, { time = 1.2, style = Enum.EasingStyle.Sine, direction = Enum.EasingDirection.InOut })
				task.wait(1.2)
			end
		end)

		return function()
			running = false
			task.cancel(thread)
		end
	end, {props.isClaimed})

	-- Aurora borealis gradient (snow themed)
	local auroraGradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 220, 180)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(120, 200, 230)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 180, 255)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(180, 150, 230)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 170, 255)),
	})

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = false,
	}, {
		React.createElement("UICorner", { CornerRadius = UDim.new(0.04, 4) }),

		React.createElement("UIGradient", {
			Color = props.isClaimed and ColorSequence.new(Color3.fromRGB(80, 80, 80), Color3.fromRGB(100, 100, 100)) or auroraGradient,
			Rotation = 25,
		}),

		-- Black outer stroke (thicker)
		outerStroke = React.createElement(UIStrokeScale, {
			Color = Color3.new(0, 0, 0),
			Thickness = UDim.new(0.03, 4),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Outer,
		}),
		-- Purple inner stroke (thinner)
		innerStroke = React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.03, 2),
			Color = Color3.fromRGB(180, 50, 180),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),

		-- Purple blush that moves around corners
		blushOverlay = not props.isClaimed and React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 2,
			ClipsDescendants = true,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.04, 4) }),
			-- Soft circular blush glow
			blushGlow = React.createElement("ImageLabel", {
				Size = UDim2.fromScale(0.7, 0.9),
				Position = UDim2.fromScale(blushX, blushY),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://7669129997", -- radial gradient
				ImageColor3 = Color3.fromRGB(200, 130, 255),
				ImageTransparency = 0.5,
				ZIndex = 2,
			}),
		}) or nil,

		-- Title "Kart Airplane" with gradient colors
		titleLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.14),
			Position = UDim2.fromScale(0.5, 0.08),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "Kart Airplane",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 50, 150)),
					ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 220, 50)),
					ColorSequenceKeypoint.new(0.65, Color3.fromRGB(50, 255, 150)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 100, 255)),
				}),
			}),
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.08, 1),
			}),
		}),

		-- Day 7 subtitle
		dayLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.5, 0.1),
			Position = UDim2.fromScale(0.5, 0.18),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "Day 7",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Large car image (flipped horizontally, smaller to fit)
		carImage = React.createElement("Frame", {
			Size = UDim2.fromScale(0.85, 0.55),
			Position = UDim2.fromScale(0.5, 0.52),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			ClipsDescendants = false,
		}, {
			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(-1, 1), -- Negative X flips horizontally
				Position = UDim2.fromScale(1, 0), -- Reposition due to flip
				BackgroundTransparency = 1,
				Image = "rbxassetid://88247360504590",
				ImageTransparency = props.isClaimed and 0.5 or 0,
				ScaleType = Enum.ScaleType.Fit,
			}),
		}),

		-- Claim button at bottom (interactive with hover effects)
		claimButton = React.createElement("TextButton", {
			Size = UDim2.fromScale(0.85, 0.1),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 10,
			[React.Event.Activated] = function()
				if canClaim and props.onClaim then
					playClick()
					props.onClaim()
				end
			end,
			[React.Event.MouseEnter] = onButtonHoverStart,
			[React.Event.MouseLeave] = onButtonHoverEnd,
		}, {
			React.createElement("UIScale", { Scale = buttonScale }),
			React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 180, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 120, 200)),
				}) or (canClaim and ColorSequence.new({
					ColorSequenceKeypoint.new(0, isButtonHovered and Color3.fromRGB(80, 240, 255) or Color3.fromRGB(0, 220, 255)),
					ColorSequenceKeypoint.new(1, isButtonHovered and Color3.fromRGB(50, 190, 240) or Color3.fromRGB(0, 160, 220)),
				}) or ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 70, 70)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 50, 50)),
				})),
				Rotation = 90,
			}),
			-- Black outer stroke (thicker)
			outerStroke = React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.15, 3),
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Outer,
			}),
			-- Inner stroke (changes color on hover)
			innerStroke = React.createElement(UIStrokeScale, {
				Color = props.isClaimed and Color3.fromRGB(100, 200, 255) or (canClaim and (isButtonHovered and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(0, 200, 255)) or Color3.fromRGB(80, 80, 80)),
				Thickness = UDim.new(0.08, 2),
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.95, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = props.isClaimed and "Claimed" or (canClaim and "Claim!" or "Locked"),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.08, 1),
				}),
			}),
		}),
	})
end

-- Daily rewards data (days 1-6) - matches rewards.luau (snow themed)
local DAILY_REWARD_DATA = {
	[1] = { image = "rbxassetid://119638251917527", title = "$500", color1 = Color3.fromRGB(50, 140, 100), color2 = Color3.fromRGB(80, 180, 130) }, -- Frosted green
	[2] = { image = "rbxassetid://110351804241564", title = "Off-Road", color1 = Color3.fromRGB(180, 160, 100), color2 = Color3.fromRGB(220, 200, 140) }, -- Glacial gold
	[3] = { image = "rbxassetid://88233866393601", title = "2 Spins", color1 = Color3.fromRGB(100, 80, 160), color2 = Color3.fromRGB(150, 130, 200) }, -- Frosted violet
	[4] = { image = "rbxassetid://138591455641847", title = "1 Troll", color1 = Color3.fromRGB(60, 130, 180), color2 = Color3.fromRGB(100, 170, 220) }, -- Icy blue
	[5] = { image = "rbxassetid://116787931328566", title = "2 Revives", color1 = Color3.fromRGB(140, 80, 160), color2 = Color3.fromRGB(180, 130, 200) }, -- Frosted pink
	[6] = { image = "rbxassetid://122606892160621", title = "$5K +3 Skip", color1 = Color3.fromRGB(80, 160, 200), color2 = Color3.fromRGB(120, 200, 240) }, -- Bright icy blue
}

local function TimeRewardsApp(props: {onExit: ()->()})
	-- Tab state
	local activeTab, setActiveTab = React.useState("playtime") -- "playtime" or "daily"

	-- Tab transition animation (slide only)
	local tabOffset, tabOffsetMotion = useMotion(0)

	local function switchTab(newTab: string)
		if newTab == activeTab then return end
		playClick()

		-- Slide out in direction based on which tab we're going to
		local slideDirection = newTab == "daily" and -1 or 1

		-- Animate out
		tabOffsetMotion:tween(slideDirection * 0.05, { time = 0.1, style = Enum.EasingStyle.Quad })

		task.delay(0.1, function()
			setActiveTab(newTab)
			-- Start from opposite side
			tabOffsetMotion:set(-slideDirection * 0.05)
			-- Animate in
			tabOffsetMotion:tween(0, { time = 0.12, style = Enum.EasingStyle.Quad, direction = Enum.EasingDirection.Out })
		end)
	end

	local dailyRewardsCount = useClaimableDailyRewardsCount()
	local sessionTime, setSessionTime = React.useState(0)
	local claimedRewards, setClaimedRewards = React.useState(function()
		-- Initialize from module-level memory first (persists across menu open/close)
		-- Then check attributes as fallback
		local initial = {}
		for minutes, claimed in pairs(claimedTimedRewardsMemory) do
			if claimed then
				initial[minutes] = true
			end
		end
		globals.editorSafe(nil, function()
			for _, minutes in TIMED_REWARD_MINUTES do
				local attrName = "claimed_timed_rewards_" .. minutes
				if ps.LocalPlayer:GetAttribute(attrName) == true then
					initial[minutes] = true
					claimedTimedRewardsMemory[minutes] = true
				end
			end
		end)
		return initial
	end)
	local speed2x, setSpeed2x = React.useState(false)
	local speed5x, setSpeed5x = React.useState(false)

	-- Daily rewards state
	local streak, setStreak = React.useState(0)
	local dailyClaimed, setDailyClaimed = React.useState(function()
		-- Initialize from module-level memory first
		local initial = {}
		for day, claimed in pairs(claimedDailyRewardsMemory) do
			if claimed then
				initial[day] = true
			end
		end
		globals.editorSafe(nil, function()
			for day = 1, 7 do
				local attrName = "claimed_daily_rewards_" .. day
				if ps.LocalPlayer:GetAttribute(attrName) == true then
					initial[day] = true
					claimedDailyRewardsMemory[day] = true
				end
			end
		end)
		return initial
	end)
	local timeToNextDay, setTimeToNextDay = React.useState(0)

	-- Claim a reward with INSTANT local feedback (like StarterGui version)
	local function claimReward(minutes: number)
		local requiredSeconds = minutes * 60
		if claimedRewards[minutes] then return end -- Already claimed
		if sessionTime < requiredSeconds then return end -- Not ready

		playClick()
		-- Update module-level memory (persists across menu open/close)
		claimedTimedRewardsMemory[minutes] = true
		-- Set attribute locally so menuApp hooks update immediately
		ps.LocalPlayer:SetAttribute("claimed_timed_rewards_" .. minutes, true)
		-- Instant local update (don't wait for server)
		setClaimedRewards(function(old)
			local new = table.clone(old)
			new[minutes] = true
			return new
		end)
		-- Fire to server
		net.claim_timed_reward:FireServer(minutes)
		-- Notify other systems (badge, etc.)
		net.client.timedRewardClaimed:Fire(requiredSeconds)
	end

	-- Claim daily reward
	local function claimDailyReward(day: number)
		if dailyClaimed[day] then return end
		if streak < day then return end

		playClick()
		-- Update module-level memory
		claimedDailyRewardsMemory[day] = true
		-- Set attribute locally so menuApp hooks update immediately
		ps.LocalPlayer:SetAttribute("claimed_daily_rewards_" .. day, true)
		setDailyClaimed(function(old)
			local new = table.clone(old)
			new[day] = true
			return new
		end)
		net.claim_daily_reward:FireServer(day)
	end

	-- Claim all available daily rewards at once
	local function claimAllDailyRewards()
		local anyToClaim = false
		for day = 1, 7 do
			if not dailyClaimed[day] and streak >= day then
				anyToClaim = true
				break
			end
		end
		if not anyToClaim then return end

		playClick()
		for day = 1, 7 do
			if not dailyClaimed[day] and streak >= day then
				-- Update memory and attribute
				claimedDailyRewardsMemory[day] = true
				ps.LocalPlayer:SetAttribute("claimed_daily_rewards_" .. day, true)
				setDailyClaimed(function(old)
					local new = table.clone(old)
					new[day] = true
					return new
				end)
				net.claim_daily_reward:FireServer(day)
			end
		end
	end

	-- Listen for SessionTime, speed attributes, and daily rewards
	React.useEffect(function()
		local maid = Trove.new()

		globals.editorSafe(nil, function()
			-- Observe each timed reward attribute for changes
			for _, minutes in TIMED_REWARD_MINUTES do
				local attrName = "claimed_timed_rewards_" .. minutes
				maid:Add(Observers.observeAttribute(ps.LocalPlayer, attrName, function(val)
					-- Update memory table
					claimedTimedRewardsMemory[minutes] = val == true
					setClaimedRewards(function(old)
						local new = table.clone(old)
						new[minutes] = val == true
						return new
					end)
				end))
			end

			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "SessionTime", function(time)
				setSessionTime(time or 0)
			end))

			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "speed_2x", function(val)
				setSpeed2x(val == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "speed_5x", function(val)
				setSpeed5x(val == true)
			end))

			-- Listen for server reset of timed rewards
			maid:Add(net.reset_timed_rewards_client.OnClientEvent:Connect(function()
				-- Clear memory table
				table.clear(claimedTimedRewardsMemory)
				setClaimedRewards({})
			end))

			-- Daily rewards observers
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "current_join_streak", function(newStreak: number)
				setStreak(newStreak or 0)
			end))

			for day = 1, 7 do
				local attrName = "claimed_daily_rewards_" .. day
				maid:Add(Observers.observeAttribute(ps.LocalPlayer, attrName, function(claimed: boolean)
					-- Update memory table
					claimedDailyRewardsMemory[day] = claimed == true
					setDailyClaimed(function(old)
						local new = table.clone(old)
						new[day] = claimed == true
						return new
					end)
				end))
			end
		end)

		-- Timer for next day countdown
		local running = true
		maid:Add(function() running = false end)
		task.spawn(function()
			while running do
				local now = os.time()
				local todayDate = os.date("!*t", now)
				local tomorrowMidnight = os.time({
					year = todayDate.year,
					month = todayDate.month,
					day = todayDate.day + 1,
					hour = 0,
					min = 0,
					sec = 0,
				})
				setTimeToNextDay(math.max(0, tomorrowMidnight - now))
				task.wait(1)
			end
		end)

		return function()
			maid:Destroy()
		end
	end, {})

	-- Format time as HH:MM:SS for daily countdown
	local function formatDailyTime(seconds: number): string
		if seconds <= 0 then return "00:00:00" end
		local hours = math.floor(seconds / 3600)
		local mins = math.floor((seconds % 3600) / 60)
		local secs = math.floor(seconds % 60)
		return string.format("%02d:%02d:%02d", hours, mins, secs)
	end

	-- Calculate playtime claimed count and progress
	local claimedCount = 0
	local claimableTimedCount = 0
	local totalRewards = #TIMED_REWARD_MINUTES
	for _, minutes in TIMED_REWARD_MINUTES do
		if claimedRewards[minutes] then
			claimedCount = claimedCount + 1
		elseif sessionTime >= minutes * 60 then
			claimableTimedCount = claimableTimedCount + 1
		end
	end
	local progress = claimedCount / totalRewards
	local allClaimed = claimedCount >= totalRewards

	-- Calculate daily claimed count
	local dailyClaimedCount = 0
	local claimableDailyCount = 0
	for day = 1, 7 do
		if dailyClaimed[day] then
			dailyClaimedCount = dailyClaimedCount + 1
		elseif streak >= day then
			claimableDailyCount = claimableDailyCount + 1
		end
	end
	local dailyAllClaimed = dailyClaimedCount >= 7

	return React.createElement('Frame', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.53, 0.5),
		Size = UDim2.fromScale(0.77, 0.6),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ClipsDescendants = false,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 2,
		}),
		React.createElement("UICorner", {
			CornerRadius = UDim.new(0.04, 0),
		}),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 80, 120)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 55, 90)),
			}),
			Rotation = -90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.015, 2),
			Color = Color3.fromRGB(100, 160, 200),
		}),

		-- Icon (gift for playtime, calendar for daily)
		tabIcon = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.15, 0.15),
			Position = UDim2.fromScale(-0.02, -0.1),
			AnchorPoint = Vector2.new(0, 0),
			BackgroundTransparency = 1,
			Image = activeTab == "playtime" and "rbxassetid://130447456852047" or "rbxassetid://113553245769912",
			ZIndex = 5,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		}),

		-- Title (changes based on tab)
		title = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.25, 0.1),
			Position = UDim2.fromScale(0.09, -0.07),
			AnchorPoint = Vector2.new(0, 0),
			BackgroundTransparency = 1,
			Text = activeTab == "playtime" and "Playtime!" or "Daily!",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			TextXAlignment = Enum.TextXAlignment.Left,
			ZIndex = 5,
			Rotation = -3,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Tab buttons (Playtime / Daily)
		tabButtons = React.createElement("Frame", {
			Size = UDim2.fromScale(0.4, 0.11),
			Position = UDim2.fromScale(0.72, -0.08),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 5,
		}, {
			React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0.03),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Playtime button
			playtimeBtn = React.createElement(TabButton, {
				size = UDim2.fromScale(0.63, 1),
				aspectRatio = 2.8,
				layoutOrder = 1,
				text = "Playtime",
				isActive = activeTab == "playtime",
				color1 = activeTab == "playtime" and Color3.fromRGB(100, 200, 255) or Color3.fromRGB(90, 90, 90),
				color2 = activeTab == "playtime" and Color3.fromRGB(0, 120, 215) or Color3.fromRGB(60, 60, 60),
				color3 = activeTab == "playtime" and nil or Color3.fromRGB(35, 35, 35),
				onActivated = activeTab ~= "playtime" and function()
					switchTab("playtime")
				end or nil,
				notificationCount = claimableTimedCount,
			}),

			-- Daily button
			dailyBtn = React.createElement(TabButton, {
				size = UDim2.fromScale(0.46, 1),
				aspectRatio = 2.2,
				layoutOrder = 2,
				text = "Daily",
				isActive = activeTab == "daily",
				color1 = activeTab == "daily" and Color3.fromRGB(100, 200, 255) or Color3.fromRGB(90, 90, 90),
				color2 = activeTab == "daily" and Color3.fromRGB(0, 120, 215) or Color3.fromRGB(60, 60, 60),
				color3 = activeTab == "daily" and nil or Color3.fromRGB(35, 35, 35),
				onActivated = activeTab ~= "daily" and function()
					switchTab("daily")
				end or nil,
				notificationCount = claimableDailyCount,
			}),
		}),

		-- Close button (top right corner, diamond shape)
		closeBtn = React.createElement(CloseButton, {
			onActivated = props.onExit,
		}),

		-- Content area - switches between playtime and daily (with slide animation)
		rewardsContainer = activeTab == "playtime" and React.createElement("Frame", {
			Size = UDim2.fromScale(0.95, 0.9),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(0.5 + offset, 0.5)
			end),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
		}, {
			React.createElement("UIListLayout", {
				Padding = UDim.new(0.05),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),

			-- Playtime rows - lowest times first (top), highest times last (bottom)
			row1 = React.createElement(RewardRow, {
				startIndex = 1,
				sessionTime = sessionTime,
				claimedRewards = claimedRewards,
				layoutOrder = 1,
				onClaim = claimReward,
			}),
			row2 = React.createElement(RewardRow, {
				startIndex = 5,
				sessionTime = sessionTime,
				claimedRewards = claimedRewards,
				layoutOrder = 2,
				onClaim = claimReward,
			}),
			row3 = React.createElement(RewardRow, {
				startIndex = 9,
				sessionTime = sessionTime,
				claimedRewards = claimedRewards,
				layoutOrder = 3,
				onClaim = claimReward,
			}),
		}) or React.createElement("Frame", {
			-- Daily rewards layout (6 small + 1 large Day 7) with slide animation
			Size = UDim2.fromScale(0.95, 0.9),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(0.5 + offset, 0.5)
			end),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
		}, {
			-- Left side: 3x2 grid of small rewards (Days 1-6)
			leftGrid = React.createElement("Frame", {
				Size = UDim2.fromScale(0.58, 1),
				Position = UDim2.fromScale(0, 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				ClipsDescendants = false,
			}, {
				React.createElement("UIGridLayout", {
					CellSize = UDim2.fromScale(0.29, 0.44),
					CellPadding = UDim2.fromScale(0.025, 0.04),
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					FillDirection = Enum.FillDirection.Horizontal,
					FillDirectionMaxCells = 3,
				}),

				-- Days 1-6
				day1 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
				}, {
					React.createElement(DailyRewardItem, {
						day = 1,
						image = DAILY_REWARD_DATA[1].image,
						title = DAILY_REWARD_DATA[1].title,
						color1 = DAILY_REWARD_DATA[1].color1,
						color2 = DAILY_REWARD_DATA[1].color2,
						isClaimed = dailyClaimed[1] == true,
						isReady = streak >= 1,
						onClaim = function() claimDailyReward(1) end,
					}),
				}),
				day2 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 2,
				}, {
					React.createElement(DailyRewardItem, {
						day = 2,
						image = DAILY_REWARD_DATA[2].image,
						title = DAILY_REWARD_DATA[2].title,
						color1 = DAILY_REWARD_DATA[2].color1,
						color2 = DAILY_REWARD_DATA[2].color2,
						isClaimed = dailyClaimed[2] == true,
						isReady = streak >= 2,
						onClaim = function() claimDailyReward(2) end,
					}),
				}),
				day3 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 3,
				}, {
					React.createElement(DailyRewardItem, {
						day = 3,
						image = DAILY_REWARD_DATA[3].image,
						title = DAILY_REWARD_DATA[3].title,
						color1 = DAILY_REWARD_DATA[3].color1,
						color2 = DAILY_REWARD_DATA[3].color2,
						isClaimed = dailyClaimed[3] == true,
						isReady = streak >= 3,
						onClaim = function() claimDailyReward(3) end,
					}),
				}),
				day4 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 4,
				}, {
					React.createElement(DailyRewardItem, {
						day = 4,
						image = DAILY_REWARD_DATA[4].image,
						title = DAILY_REWARD_DATA[4].title,
						color1 = DAILY_REWARD_DATA[4].color1,
						color2 = DAILY_REWARD_DATA[4].color2,
						isClaimed = dailyClaimed[4] == true,
						isReady = streak >= 4,
						onClaim = function() claimDailyReward(4) end,
					}),
				}),
				day5 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 5,
				}, {
					React.createElement(DailyRewardItem, {
						day = 5,
						image = DAILY_REWARD_DATA[5].image,
						title = DAILY_REWARD_DATA[5].title,
						color1 = DAILY_REWARD_DATA[5].color1,
						color2 = DAILY_REWARD_DATA[5].color2,
						isClaimed = dailyClaimed[5] == true,
						isReady = streak >= 5,
						onClaim = function() claimDailyReward(5) end,
					}),
				}),
				day6 = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					LayoutOrder = 6,
				}, {
					React.createElement(DailyRewardItem, {
						day = 6,
						image = DAILY_REWARD_DATA[6].image,
						title = DAILY_REWARD_DATA[6].title,
						color1 = DAILY_REWARD_DATA[6].color1,
						color2 = DAILY_REWARD_DATA[6].color2,
						isClaimed = dailyClaimed[6] == true,
						isReady = streak >= 6,
						onClaim = function() claimDailyReward(6) end,
					}),
				}),
			}),

			-- Right side: Large Day 7 reward
			day7Container = React.createElement("Frame", {
				Size = UDim2.fromScale(0.38, 0.95),
				Position = UDim2.fromScale(1, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1,
				ClipsDescendants = false,
			}, {
				React.createElement(Day7RewardItem, {
					isClaimed = dailyClaimed[7] == true,
					isReady = streak >= 7,
					onClaim = function() claimDailyReward(7) end,
				}),
			}),
		}),

		-- Speed buttons (LEFT side, outside main frame) - only show on playtime tab
		speedButtons = activeTab == "playtime" and React.createElement("Frame", {
			Size = UDim2.fromScale(0.25, 0.28),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(-0.02 + offset, 0.5)
			end),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
		}, {
			React.createElement("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
			}),
			React.createElement("UIListLayout", {
				Padding = UDim.new(0.2),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- 2x Speed button (GREEN gradient)
			speed2xButton = React.createElement(SpeedButton, {
				layoutOrder = 1,
				text = "X2 SPEED",
				isOwned = speed2x,
				isRainbow = false,
				colors = {
					Color3.fromRGB(180, 255, 150),
					Color3.fromRGB(120, 255, 80),
					Color3.fromRGB(80, 230, 50),
					Color3.fromRGB(60, 200, 40),
				},
				borderColor = Color3.fromRGB(20, 80, 10),
				onActivated = function()
					local item = ShopConfig.getItem("speed_2x")
					if item and item.productId > 0 then
						globals.editorSafe(nil, function()
							if item.productType == "gamepass" then
								MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, item.productId)
							else
								MarketplaceService:PromptProductPurchase(ps.LocalPlayer, item.productId)
							end
						end)
					end
				end,
			}),

			-- 5x Speed button (RAINBOW gradient)
			speed5xButton = React.createElement(SpeedButton, {
				layoutOrder = 2,
				text = "X5 SPEED",
				isOwned = speed5x,
				isRainbow = true,
				colors = {
					Color3.fromRGB(255, 50, 50),
					Color3.fromRGB(255, 180, 0),
					Color3.fromRGB(255, 255, 0),
					Color3.fromRGB(0, 255, 100),
					Color3.fromRGB(50, 150, 255),
					Color3.fromRGB(255, 50, 255),
				},
				borderColor = Color3.fromRGB(180, 50, 180),
				onActivated = function()
					local item = ShopConfig.getItem("speed_5x")
					if item and item.productId > 0 then
						globals.editorSafe(nil, function()
							if item.productType == "gamepass" then
								MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, item.productId)
							else
								MarketplaceService:PromptProductPurchase(ps.LocalPlayer, item.productId)
							end
						end)
					end
				end,
			}),
		}) or nil,

		-- Skip Day buttons (LEFT side, outside main frame) - only show on daily tab
		skipDayButtons = activeTab == "daily" and React.createElement("Frame", {
			Size = UDim2.fromScale(0.18, 0.28),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(-0.02 + offset, 0.5)
			end),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			ClipsDescendants = false,
		}, {
			React.createElement("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
			}),
			React.createElement("UIListLayout", {
				Padding = UDim.new(0.2),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Skip 1 Day button (orange gradient, like 2x speed)
			skipDayBtn = React.createElement(DailySkipButton, {
				layoutOrder = 1,
				text = "SKIP DAY",
				isRainbow = false,
				colors = {
					Color3.fromRGB(255, 200, 100),
					Color3.fromRGB(255, 160, 50),
					Color3.fromRGB(255, 120, 0),
					Color3.fromRGB(220, 100, 0),
				},
				borderColor = Color3.fromRGB(150, 80, 0),
				onActivated = function()
					local item = ShopConfig.getItem("skip_day")
					if item and item.productId > 0 then
						globals.editorSafe(nil, function()
							if item.productType == "gamepass" then
								MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, item.productId)
							else
								MarketplaceService:PromptProductPurchase(ps.LocalPlayer, item.productId)
							end
						end)
					end
				end,
			}),

			-- Skip All Days button (rainbow gradient, like 5x speed)
			skipAllDaysBtn = React.createElement(DailySkipButton, {
				layoutOrder = 2,
				text = "SKIP ALL",
				isRainbow = true,
				colors = {
					Color3.fromRGB(255, 50, 50),
					Color3.fromRGB(255, 180, 0),
					Color3.fromRGB(255, 255, 0),
					Color3.fromRGB(0, 255, 100),
					Color3.fromRGB(50, 150, 255),
					Color3.fromRGB(255, 50, 255),
				},
				borderColor = Color3.fromRGB(180, 50, 180),
				onActivated = function()
					local item = ShopConfig.getItem("skip_all")
					if item and item.productId > 0 then
						globals.editorSafe(nil, function()
							if item.productType == "gamepass" then
								MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, item.productId)
							else
								MarketplaceService:PromptProductPurchase(ps.LocalPlayer, item.productId)
							end
						end)
					end
				end,
			}),
		}) or nil,

		-- Bottom section (below main frame) - different for playtime vs daily
		bottomSection = activeTab == "playtime" and React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.18),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(0.5 + offset, 1.02)
			end),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
		}, {
			-- Progress bar
			progressBar = React.createElement("Frame", {
				Size = UDim2.new(0.7, 0, 0.5, 0),
				Position = UDim2.fromScale(0.02, 0.1),
				BackgroundColor3 = Color3.new(1, 1, 1),
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.08, 2),
				}),
				fill = React.createElement("Frame", {
					Size = UDim2.new(math.max(0.01, progress), 0, 1, 0),
					BackgroundColor3 = Color3.fromRGB(126, 255, 71),
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),
					React.createElement("UIGradient", { Rotation = -90 }),
				}),
				text = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.95, 0.9),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = allClaimed and "ALL PLAYTIME REWARDS CLAIMED!" or string.format("%d/%d Rewards Claimed!", claimedCount, totalRewards),
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement(UIStrokeScale, {
						Color = Color3.new(0, 0, 0),
						Thickness = UDim.new(0.06, 1),
					}),
				}),
			}),

			-- Skip All button
			skipAllBtn = not allClaimed and React.createElement(SkipAllButton, {
				onActivated = function()
					local item = ShopConfig.getItem("skip_all_time")
					if item and item.productId > 0 then
						globals.editorSafe(nil, function()
							if item.productType == "gamepass" then
								MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, item.productId)
							else
								MarketplaceService:PromptProductPurchase(ps.LocalPlayer, item.productId)
							end
						end)
					end
				end,
			}),

			-- Warning text (below the bars)
			warningText = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.7, 0.4),
				Position = UDim2.fromScale(0.5, 0.83),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = "Leaving resets the Rewards!",
				TextColor3 = Color3.fromRGB(255, 56, 56),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.06, 1),
				}),
			}),
		}) or React.createElement("Frame", {
			-- Daily bottom section
			Size = UDim2.fromScale(1, 0.18),
			Position = tabOffset:map(function(offset)
				return UDim2.fromScale(0.5 + offset, 1.02)
			end),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
		}, {
			-- Timer countdown to next day
			timerText = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.7, 0.5),
				Position = UDim2.fromScale(0.38, 0.25),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = dailyAllClaimed and "ALL DAILY REWARDS CLAIMED!" or ("Next rewards in: " .. formatDailyTime(timeToNextDay)),
				TextColor3 = dailyAllClaimed and Color3.fromRGB(100, 255, 100) or Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.06, 1),
				}),
			}),

			-- Current streak info
			streakText = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.5, 0.4),
				Position = UDim2.fromScale(0.38, 0.7),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = string.format("Current Streak: Day %d", math.min(streak, 7)),
				TextColor3 = Color3.fromRGB(255, 200, 100),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Color3.new(0, 0, 0),
					Thickness = UDim.new(0.06, 1),
				}),
			}),

			-- Claim All button (rainbow, like Skip All in playtime)
			claimAllBtn = claimableDailyCount > 0 and React.createElement(ClaimAllDailyButton, {
				onActivated = claimAllDailyRewards,
			}),
		}),
	})
end

return TimeRewardsApp
