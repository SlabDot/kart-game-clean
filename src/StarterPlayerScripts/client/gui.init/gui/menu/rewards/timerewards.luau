local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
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

local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

local claimedTimedRewardsMemory: {[number]: boolean} = {}
local claimedDailyRewardsMemory: {[number]: boolean} = {}

-- Snowy Color Palette
local Snow = {
	darkBlue = Color3.fromRGB(25, 35, 55),
	mediumBlue = Color3.fromRGB(35, 50, 75),
	lightBlue = Color3.fromRGB(50, 70, 100),
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),
	green = Color3.fromRGB(70, 150, 110),
	greenLight = Color3.fromRGB(100, 180, 140),
	gold = Color3.fromRGB(180, 155, 90),
	goldLight = Color3.fromRGB(210, 190, 130),
	violet = Color3.fromRGB(110, 90, 160),
	violetLight = Color3.fromRGB(145, 125, 195),
	teal = Color3.fromRGB(70, 140, 160),
	tealLight = Color3.fromRGB(100, 175, 195),
	pink = Color3.fromRGB(150, 100, 140),
	pinkLight = Color3.fromRGB(185, 135, 175),
	rose = Color3.fromRGB(160, 95, 110),
	roseLight = Color3.fromRGB(195, 130, 145),
	amber = Color3.fromRGB(175, 140, 80),
	amberLight = Color3.fromRGB(210, 175, 115),
	closeRed = Color3.fromRGB(180, 100, 110),
	closeRedLight = Color3.fromRGB(210, 140, 150),
	claimGreen = Color3.fromRGB(80, 170, 120),
	claimGreenLight = Color3.fromRGB(115, 200, 155),
	disabled = Color3.fromRGB(70, 80, 95),
	disabledLight = Color3.fromRGB(95, 105, 120),
	tabActive = Color3.fromRGB(80, 140, 180),
	tabActiveLight = Color3.fromRGB(120, 180, 220),
	tabInactive = Color3.fromRGB(45, 60, 80),
	tabInactiveLight = Color3.fromRGB(60, 75, 95),
}

-- Snowflakes animation
local function Snowflakes()
	local flakeRefs = {}
	for i = 1, 18 do
		flakeRefs[i] = React.useRef(nil) :: {current: Frame?}
	end

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime
			for i, ref in ipairs(flakeRefs) do
				if ref.current then
					local seed = i * 1.4
					local x = 0.02 + ((i - 1) % 9) * 0.11 + math.sin(elapsed * 0.3 + seed) * 0.015
					local y = (elapsed * 0.02 + seed * 0.06) % 1.1 - 0.05
					local alpha = 1 - math.abs(y - 0.5) * 1.6
					ref.current.Position = UDim2.fromScale(x, y)
					ref.current.BackgroundTransparency = 0.55 + (1 - math.max(0, alpha)) * 0.45
				end
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	local flakes = {}
	for i = 1, 18 do
		local size = 0.005 + (i % 4) * 0.003
		flakes["f" .. i] = React.createElement('Frame', {
			ref = flakeRefs[i],
			Size = UDim2.fromScale(size, size * 1.8),
			Position = UDim2.fromScale(0.1, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Snow.snowWhite,
			BackgroundTransparency = 0.6,
			ZIndex = 2,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end
	return React.createElement(React.Fragment, {}, flakes)
end

local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

-- Notification badge (compact)
local function NotificationBadge(props: {count: number?})
	local count = props.count or 0
	if count <= 0 then return nil end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.22, 0.45),
		Position = UDim2.fromScale(0.92, 0.15),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Snow.ice,
		ZIndex = 15,
	}, {
		React.createElement('UIAspectRatioConstraint', { AspectRatio = 1 }),
		React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		React.createElement('UIGradient', {
			Color = ColorSequence.new(Snow.frost, Snow.ice),
			Rotation = 90,
		}),
		React.createElement('TextLabel', {
			Size = UDim2.fromScale(0.8, 0.8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = tostring(count),
			TextColor3 = Snow.darkBlue,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 16,
		}),
	})
end

-- Tab button (horizontal tab bar style)
local function TabButton(props: {
	text: string,
	isActive: boolean,
	layoutOrder: number,
	onActivated: (() -> ())?,
	notificationCount: number?,
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		if not props.isActive then
			setIsHovered(true)
			buttonScaleMotion:tween(1.03, { time = 0.15, style = Enum.EasingStyle.Quad })
		end
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local c1 = props.isActive and Snow.tabActive or (isHovered and Snow.tabInactive:Lerp(Snow.tabActive, 0.3) or Snow.tabInactive)
	local c2 = props.isActive and Snow.tabActiveLight or (isHovered and Snow.tabInactiveLight:Lerp(Snow.tabActiveLight, 0.3) or Snow.tabInactiveLight)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		LayoutOrder = props.layoutOrder,
		Text = "",
		[React.Event.Activated] = function()
			if props.onActivated then
				playClick()
				props.onActivated()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0, 8) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(c1, c2),
			Rotation = 90,
		}),
		props.isActive and React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.03, 2),
			Color = Snow.frost,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 3,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
		props.notificationCount and React.createElement(NotificationBadge, { count = props.notificationCount }) or nil,
	})
end

-- Close button (top right of header)
local function CloseButton(props: { onActivated: () -> () })
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local c1 = isHovered and Snow.closeRed:Lerp(Color3.new(1, 1, 1), 0.15) or Snow.closeRed
	local c2 = isHovered and Snow.closeRedLight:Lerp(Color3.new(1, 1, 1), 0.15) or Snow.closeRedLight

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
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
		React.createElement("UIGradient", {
			Color = ColorSequence.new(c1, c2),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = Snow.frost,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.6, 0.6),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "X",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

-- Footer action button (for 2x, 5x, Skip, etc)
local function FooterButton(props: {
	text: string,
	icon: string?,
	colors: {Color3},
	isOwned: boolean?,
	layoutOrder: number,
	onActivated: () -> (),
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		if props.isOwned then return end
		setIsHovered(true)
		buttonScaleMotion:tween(1.05, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local gradientKeypoints = {}
	for i, color in ipairs(props.colors) do
		local t = (i - 1) / math.max(1, #props.colors - 1)
		local finalColor = (isHovered and not props.isOwned) and color:Lerp(Color3.new(1, 1, 1), 0.12) or color
		table.insert(gradientKeypoints, ColorSequenceKeypoint.new(t, finalColor))
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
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
		React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = #props.colors > 3 and 0 or 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.04, 2),
			Color = Snow.darkBlue,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		props.icon and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.25, 0.6),
			Position = UDim2.fromScale(0.15, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.icon,
			ZIndex = 2,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(props.icon and 0.65 or 0.9, 0.6),
			Position = UDim2.fromScale(props.icon and 0.58 or 0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isOwned and "OWNED" or props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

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

local function formatTime(seconds: number): string
	if seconds <= 0 then return "00:00" end
	local mins = math.floor(seconds / 60)
	local secs = math.floor(seconds % 60)
	return string.format("%02d:%02d", mins, secs)
end

-- Reward data
local REWARD_DATA = {
	[1] = { image = 'rbxassetid://138638742624684', title = '500', color1 = Snow.green, color2 = Snow.greenLight },
	[2] = { image = 'rbxassetid://88233866393601', title = '1 Spin', color1 = Snow.violet, color2 = Snow.violetLight },
	[3] = { image = 'rbxassetid://130231962816306', title = '1 Skip', color1 = Snow.rose, color2 = Snow.roseLight },
	[4] = { image = 'rbxassetid://87842017184245', title = '1k', color1 = Snow.green, color2 = Snow.greenLight },
	[5] = { image = 'rbxassetid://116787931328566', title = '1 Revive', color1 = Snow.pink, color2 = Snow.pinkLight },
	[6] = { image = 'rbxassetid://138591455641847', title = '1 Troll', color1 = Snow.teal, color2 = Snow.tealLight, isTroll = true },
	[7] = { image = 'rbxassetid://121440812569810', title = 'Car', color1 = Snow.gold, color2 = Snow.goldLight, isKart = true },
	[8] = { image = 'rbxassetid://87842017184245', title = '2.5k', color1 = Snow.green, color2 = Snow.greenLight },
	[9] = { image = 'rbxassetid://138591455641847', title = '1 Scare', color1 = Snow.lightBlue, color2 = Snow.mediumBlue, isTroll = true },
	[10] = { image = 'rbxassetid://116787931328566', title = '2 Revive', color1 = Snow.pink, color2 = Snow.pinkLight },
	[11] = { image = 'rbxassetid://119061609793420', title = '10k', color1 = Snow.green, color2 = Snow.greenLight },
	[12] = { image = 'rbxassetid://121440812569810', title = 'OP Car', color1 = Snow.amber, color2 = Snow.amberLight, isKart = true },
}

-- Playtime reward card (compact)
local function RewardCard(props: {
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
	isKart: boolean?,
	isTroll: boolean?,
})
	local requiredSeconds = props.requiredMinutes * 60
	local remaining = math.max(0, requiredSeconds - props.sessionTime)
	local canClaim = props.isReady and not props.isClaimed
	local isKart = props.isKart == true

	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.05, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local bgColor1 = props.isClaimed and Snow.disabled or props.color1
	local bgColor2 = props.isClaimed and Snow.disabledLight or props.color2
	if isHovered and not props.isClaimed then
		bgColor1 = bgColor1:Lerp(Color3.new(1, 1, 1), 0.1)
		bgColor2 = bgColor2:Lerp(Color3.new(1, 1, 1), 0.1)
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = props.index,
		ZIndex = isHovered and 10 or 1,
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
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(bgColor1, bgColor2),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = (isHovered and canClaim) and UDim.new(0.05, 3) or UDim.new(0.03, 2),
			Color = (isHovered and canClaim) and Snow.snowWhite or Snow.darkBlue,
		}),

		-- Title
		not isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.18),
			Position = UDim2.fromScale(0.5, 0.12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),

		-- Image
		React.createElement("ImageLabel", {
			Size = isKart and UDim2.fromScale(1.1, 0.6) or UDim2.fromScale(0.7, 0.45),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = props.isClaimed and 0.5 or 0,
			ZIndex = 3,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		}),

		-- Mystery for karts
		isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.8, 0.3),
			Position = UDim2.fromScale(0.5, 0.3),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "???",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 6,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.15, 1),
			}),
		}),

		-- Timer/Claim
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.18),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isClaimed and "Claimed" or (canClaim and "CLAIM!" or formatTime(remaining)),
			TextColor3 = props.isClaimed and Snow.ice or (canClaim and Snow.claimGreenLight or Snow.frost),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

-- Daily reward card
local function DailyCard(props: {
	day: number,
	image: string,
	title: string,
	color1: Color3,
	color2: Color3,
	isClaimed: boolean,
	isReady: boolean,
	onClaim: (() -> ())?,
})
	local canClaim = props.isReady and not props.isClaimed

	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.05, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local bgColor1 = props.isClaimed and Snow.disabled or props.color1
	local bgColor2 = props.isClaimed and Snow.disabledLight or props.color2
	if isHovered and canClaim then
		bgColor1 = bgColor1:Lerp(Color3.new(1, 1, 1), 0.1)
		bgColor2 = bgColor2:Lerp(Color3.new(1, 1, 1), 0.1)
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = props.day,
		ZIndex = isHovered and 10 or 1,
		[React.Event.Activated] = function()
			if canClaim and props.onClaim then
				playClick()
				props.onClaim()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(bgColor1, bgColor2),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = (isHovered and canClaim) and UDim.new(0.05, 3) or UDim.new(0.03, 2),
			Color = (isHovered and canClaim) and Snow.snowWhite or Snow.darkBlue,
		}),

		-- Day label
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.15),
			Position = UDim2.fromScale(0.5, 0.1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Day " .. props.day,
			TextColor3 = Snow.frost,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}),

		-- Title
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.15),
			Position = UDim2.fromScale(0.5, 0.25),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),

		-- Image
		React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.6, 0.4),
			Position = UDim2.fromScale(0.5, 0.55),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ImageTransparency = props.isClaimed and 0.5 or 0,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 3,
		}),

		-- Status
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.15),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isClaimed and "Claimed" or (canClaim and "CLAIM!" or "Locked"),
			TextColor3 = props.isClaimed and Snow.ice or (canClaim and Snow.claimGreenLight or Snow.disabled),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

-- Day 7 special card
local function Day7Card(props: {
	isClaimed: boolean,
	isReady: boolean,
	onClaim: (() -> ())?,
})
	local canClaim = props.isReady and not props.isClaimed
	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.03, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local auroraGradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 180, 150)),
		ColorSequenceKeypoint.new(0.3, Color3.fromRGB(100, 160, 190)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(120, 140, 200)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 130, 190)),
	})

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 7,
		[React.Event.Activated] = function()
			if canClaim and props.onClaim then
				playClick()
				props.onClaim()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),
		React.createElement("UIGradient", {
			Color = props.isClaimed and ColorSequence.new(Snow.disabled, Snow.disabledLight) or auroraGradient,
			Rotation = 30,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = (isHovered and canClaim) and UDim.new(0.03, 3) or UDim.new(0.02, 2),
			Color = (isHovered and canClaim) and Snow.snowWhite or Snow.violet,
		}),

		-- Title
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.12),
			Position = UDim2.fromScale(0.5, 0.1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Day 7 - Grand Prize!",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Snow.pinkLight),
					ColorSequenceKeypoint.new(0.5, Snow.goldLight),
					ColorSequenceKeypoint.new(1, Snow.claimGreenLight),
				}),
			}),
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.15, 1),
			}),
		}),

		-- Subtitle
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.8, 0.1),
			Position = UDim2.fromScale(0.5, 0.22),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Kart Airplane",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),

		-- Car image (flipped)
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.7, 0.5),
			Position = UDim2.fromScale(0.5, 0.55),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 3,
		}, {
			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(-1, 1),
				Position = UDim2.fromScale(1, 0),
				BackgroundTransparency = 1,
				Image = "rbxassetid://88247360504590",
				ImageTransparency = props.isClaimed and 0.5 or 0,
				ScaleType = Enum.ScaleType.Fit,
			}),
		}),

		-- Claim button
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.8, 0.12),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isClaimed and "Claimed" or (canClaim and "CLAIM!" or "Locked"),
			TextColor3 = props.isClaimed and Snow.ice or (canClaim and Snow.claimGreenLight or Snow.disabled),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

-- Daily rewards data
local DAILY_REWARD_DATA = {
	[1] = { image = "rbxassetid://119638251917527", title = "$500", color1 = Snow.green, color2 = Snow.greenLight },
	[2] = { image = "rbxassetid://110351804241564", title = "Off-Road", color1 = Snow.gold, color2 = Snow.goldLight },
	[3] = { image = "rbxassetid://88233866393601", title = "2 Spins", color1 = Snow.violet, color2 = Snow.violetLight },
	[4] = { image = "rbxassetid://138591455641847", title = "1 Troll", color1 = Snow.teal, color2 = Snow.tealLight },
	[5] = { image = "rbxassetid://116787931328566", title = "2 Revives", color1 = Snow.pink, color2 = Snow.pinkLight },
	[6] = { image = "rbxassetid://122606892160621", title = "$5K +3 Skip", color1 = Snow.tabActive, color2 = Snow.tabActiveLight },
}

local function TimeRewardsApp(props: {onExit: ()->()})
	local activeTab, setActiveTab = React.useState("playtime")
	local dailyRewardsCount = useClaimableDailyRewardsCount()
	local sessionTime, setSessionTime = React.useState(0)
	local claimedRewards, setClaimedRewards = React.useState(function()
		local initial = {}
		for minutes, claimed in pairs(claimedTimedRewardsMemory) do
			if claimed then initial[minutes] = true end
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
	local streak, setStreak = React.useState(0)
	local dailyClaimed, setDailyClaimed = React.useState(function()
		local initial = {}
		for day, claimed in pairs(claimedDailyRewardsMemory) do
			if claimed then initial[day] = true end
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

	local function claimReward(minutes: number)
		local requiredSeconds = minutes * 60
		if claimedRewards[minutes] then return end
		if sessionTime < requiredSeconds then return end
		playClick()
		claimedTimedRewardsMemory[minutes] = true
		ps.LocalPlayer:SetAttribute("claimed_timed_rewards_" .. minutes, true)
		setClaimedRewards(function(old)
			local new = table.clone(old)
			new[minutes] = true
			return new
		end)
		net.claim_timed_reward:FireServer(minutes)
		net.client.timedRewardClaimed:Fire(requiredSeconds)
	end

	local function claimDailyReward(day: number)
		if dailyClaimed[day] then return end
		if streak < day then return end
		playClick()
		claimedDailyRewardsMemory[day] = true
		ps.LocalPlayer:SetAttribute("claimed_daily_rewards_" .. day, true)
		setDailyClaimed(function(old)
			local new = table.clone(old)
			new[day] = true
			return new
		end)
		net.claim_daily_reward:FireServer(day)
	end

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

	React.useEffect(function()
		local maid = Trove.new()
		globals.editorSafe(nil, function()
			for _, minutes in TIMED_REWARD_MINUTES do
				local attrName = "claimed_timed_rewards_" .. minutes
				maid:Add(Observers.observeAttribute(ps.LocalPlayer, attrName, function(val)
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
			maid:Add(net.reset_timed_rewards_client.OnClientEvent:Connect(function()
				table.clear(claimedTimedRewardsMemory)
				setClaimedRewards({})
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "current_join_streak", function(newStreak: number)
				setStreak(newStreak or 0)
			end))
			for day = 1, 7 do
				local attrName = "claimed_daily_rewards_" .. day
				maid:Add(Observers.observeAttribute(ps.LocalPlayer, attrName, function(claimed: boolean)
					claimedDailyRewardsMemory[day] = claimed == true
					setDailyClaimed(function(old)
						local new = table.clone(old)
						new[day] = claimed == true
						return new
					end)
				end))
			end
		end)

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
					hour = 0, min = 0, sec = 0,
				})
				setTimeToNextDay(math.max(0, tomorrowMidnight - now))
				task.wait(1)
			end
		end)

		return function() maid:Destroy() end
	end, {})

	local function formatDailyTime(seconds: number): string
		if seconds <= 0 then return "00:00:00" end
		local hours = math.floor(seconds / 3600)
		local mins = math.floor((seconds % 3600) / 60)
		local secs = math.floor(seconds % 60)
		return string.format("%02d:%02d:%02d", hours, mins, secs)
	end

	-- Calculate counts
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

	local claimableDailyCount = 0
	for day = 1, 7 do
		if not dailyClaimed[day] and streak >= day then
			claimableDailyCount = claimableDailyCount + 1
		end
	end

	return React.createElement('Frame', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.75, 0.85),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		React.createElement("UISizeConstraint", {
			MaxSize = Vector2.new(950, 620),
		}),
		React.createElement("UIAspectRatioConstraint", { AspectRatio = 1.55 }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.03, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Snow.mediumBlue),
				ColorSequenceKeypoint.new(1, Snow.darkBlue),
			}),
			Rotation = 180,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.008, 2),
			Color = Snow.frost,
		}),

		snowflakes = React.createElement(Snowflakes),

		-- ===== HEADER BAR =====
		header = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.1),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = Snow.darkBlue,
			ZIndex = 10,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),

			-- Tab buttons (left side)
			tabContainer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.28, 0.75),
				Position = UDim2.fromScale(0.02, 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0.03),
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
				playtimeTab = React.createElement(TabButton, {
					text = "Time",
					isActive = activeTab == "playtime",
					layoutOrder = 1,
					onActivated = function() setActiveTab("playtime") end,
					notificationCount = claimableTimedCount,
				}),
				dailyTab = React.createElement(TabButton, {
					text = "Daily",
					isActive = activeTab == "daily",
					layoutOrder = 2,
					onActivated = function() setActiveTab("daily") end,
					notificationCount = claimableDailyCount,
				}),
			}),

			-- Title (center-right)
			title = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.35, 0.6),
				Position = UDim2.fromScale(0.55, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = activeTab == "playtime" and "Playtime Rewards" or "Daily Rewards",
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 11,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Snow.darkBlue,
					Thickness = UDim.new(0.1, 1),
				}),
			}),

			-- Close button (right side)
			closeContainer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.06, 0.75),
				Position = UDim2.fromScale(0.97, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(CloseButton, {
					onActivated = props.onExit,
				}),
			}),
		}),

		-- ===== MAIN CONTENT =====
		content = activeTab == "playtime" and React.createElement("Frame", {
			Size = UDim2.fromScale(0.96, 0.72),
			Position = UDim2.fromScale(0.5, 0.48),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			-- 4x3 grid of rewards
			React.createElement("UIGridLayout", {
				CellSize = UDim2.fromScale(0.22, 0.3),
				CellPadding = UDim2.fromScale(0.02, 0.02),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				FillDirection = Enum.FillDirection.Horizontal,
				FillDirectionMaxCells = 4,
			}),

			-- Reward cards
			table.unpack((function()
				local cards = {}
				for idx = 1, math.min(12, #TIMED_REWARD_MINUTES) do
					local minutes = TIMED_REWARD_MINUTES[idx]
					local data = REWARD_DATA[idx] or REWARD_DATA[1]
					local requiredSeconds = minutes * 60
					local isReady = sessionTime >= requiredSeconds
					local isClaimed = claimedRewards[minutes] == true

					table.insert(cards, React.createElement("Frame", {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						LayoutOrder = idx,
						key = "reward" .. idx,
					}, {
						React.createElement(RewardCard, {
							index = idx,
							requiredMinutes = minutes,
							image = data.image,
							title = data.title,
							color1 = data.color1,
							color2 = data.color2,
							isReady = isReady,
							isClaimed = isClaimed,
							sessionTime = sessionTime,
							onClaim = claimReward,
							isKart = data.isKart,
							isTroll = data.isTroll,
						}),
					}))
				end
				return cards
			end)()),
		}) or React.createElement("Frame", {
			-- Daily content
			Size = UDim2.fromScale(0.96, 0.72),
			Position = UDim2.fromScale(0.5, 0.48),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			-- Days 1-6 grid (left)
			daysGrid = React.createElement("Frame", {
				Size = UDim2.fromScale(0.55, 1),
				Position = UDim2.fromScale(0, 0.5),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement("UIGridLayout", {
					CellSize = UDim2.fromScale(0.3, 0.46),
					CellPadding = UDim2.fromScale(0.025, 0.02),
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					FillDirection = Enum.FillDirection.Horizontal,
					FillDirectionMaxCells = 3,
				}),

				table.unpack((function()
					local cards = {}
					for day = 1, 6 do
						local data = DAILY_REWARD_DATA[day]
						table.insert(cards, React.createElement("Frame", {
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							LayoutOrder = day,
							key = "day" .. day,
						}, {
							React.createElement(DailyCard, {
								day = day,
								image = data.image,
								title = data.title,
								color1 = data.color1,
								color2 = data.color2,
								isClaimed = dailyClaimed[day] == true,
								isReady = streak >= day,
								onClaim = function() claimDailyReward(day) end,
							}),
						}))
					end
					return cards
				end)()),
			}),

			-- Day 7 (right)
			day7Container = React.createElement("Frame", {
				Size = UDim2.fromScale(0.42, 0.95),
				Position = UDim2.fromScale(1, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(Day7Card, {
					isClaimed = dailyClaimed[7] == true,
					isReady = streak >= 7,
					onClaim = function() claimDailyReward(7) end,
				}),
			}),
		}),

		-- ===== FOOTER BAR =====
		footer = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.12),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Snow.darkBlue,
			ZIndex = 10,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),

			-- PLAYTIME FOOTER
			activeTab == "playtime" and React.createElement(React.Fragment, {}, {
				-- Progress bar (left)
				progressContainer = React.createElement("Frame", {
					Size = UDim2.fromScale(0.38, 0.6),
					Position = UDim2.fromScale(0.02, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Snow.mediumBlue,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement(UIStrokeScale, {
						Thickness = UDim.new(0.06, 2),
						Color = Snow.lightBlue,
					}),
					fill = React.createElement("Frame", {
						Size = UDim2.new(math.max(0.02, progress), 0, 1, 0),
						BackgroundColor3 = Snow.claimGreen,
					}, {
						React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
						React.createElement("UIGradient", {
							Color = ColorSequence.new(Snow.claimGreenLight, Snow.claimGreen),
							Rotation = -90,
						}),
					}),
					text = React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.95, 0.8),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Text = allClaimed and "All Claimed!" or string.format("%d/%d Claimed", claimedCount, totalRewards),
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
						ZIndex = 3,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Snow.darkBlue,
							Thickness = UDim.new(0.1, 1),
						}),
					}),
				}),

				-- Warning (small, center)
				warning = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.12, 0.35),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = "Resets on leave!",
					TextColor3 = Snow.roseLight,
					TextScaled = true,
					Font = Enum.Font.GothamBold,
					ZIndex = 11,
				}, {
					React.createElement(UIStrokeScale, {
						Color = Snow.darkBlue,
						Thickness = UDim.new(0.08, 1),
					}),
				}),

				-- Speed buttons (right)
				buttonsContainer = React.createElement("Frame", {
					Size = UDim2.fromScale(0.4, 0.75),
					Position = UDim2.fromScale(0.98, 0.5),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundTransparency = 1,
				}, {
					React.createElement("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0.02),
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
					}),

					speed2x = React.createElement("Frame", {
						Size = UDim2.fromScale(0.32, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 1,
					}, {
						React.createElement(FooterButton, {
							text = "2X",
							icon = "rbxassetid://81975501213010",
							colors = { Snow.greenLight, Snow.green, Color3.fromRGB(55, 120, 85) },
							isOwned = speed2x,
							layoutOrder = 1,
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
					}),

					speed5x = React.createElement("Frame", {
						Size = UDim2.fromScale(0.32, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
					}, {
						React.createElement(FooterButton, {
							text = "5X",
							icon = "rbxassetid://81975501213010",
							colors = { Snow.roseLight, Snow.goldLight, Snow.claimGreenLight, Snow.tealLight, Snow.violetLight },
							isOwned = speed5x,
							layoutOrder = 2,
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
					}),

					skipAll = not allClaimed and React.createElement("Frame", {
						Size = UDim2.fromScale(0.32, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
					}, {
						React.createElement(FooterButton, {
							text = "Skip All",
							colors = { Color3.fromRGB(100, 170, 150), Color3.fromRGB(100, 150, 180), Color3.fromRGB(120, 130, 190), Color3.fromRGB(140, 120, 180) },
							layoutOrder = 3,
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
					}) or nil,
				}),
			}),

			-- DAILY FOOTER
			activeTab == "daily" and React.createElement(React.Fragment, {}, {
				-- Streak info (left)
				streakInfo = React.createElement("Frame", {
					Size = UDim2.fromScale(0.35, 0.8),
					Position = UDim2.fromScale(0.02, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
				}, {
					React.createElement("UIListLayout", {
						SortOrder = Enum.SortOrder.LayoutOrder,
						HorizontalAlignment = Enum.HorizontalAlignment.Left,
					}),
					streakText = React.createElement("TextLabel", {
						Size = UDim2.fromScale(1, 0.5),
						BackgroundTransparency = 1,
						Text = string.format("Current Streak: Day %d", math.min(streak, 7)),
						TextColor3 = Snow.goldLight,
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Left,
						LayoutOrder = 1,
						ZIndex = 11,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Snow.darkBlue,
							Thickness = UDim.new(0.1, 1),
						}),
					}),
					timerText = React.createElement("TextLabel", {
						Size = UDim2.fromScale(1, 0.45),
						BackgroundTransparency = 1,
						Text = "Next: " .. formatDailyTime(timeToNextDay),
						TextColor3 = Snow.frost,
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
						TextXAlignment = Enum.TextXAlignment.Left,
						LayoutOrder = 2,
						ZIndex = 11,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Snow.darkBlue,
							Thickness = UDim.new(0.1, 1),
						}),
					}),
				}),

				-- Action buttons (right)
				dailyButtons = React.createElement("Frame", {
					Size = UDim2.fromScale(0.5, 0.75),
					Position = UDim2.fromScale(0.98, 0.5),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundTransparency = 1,
				}, {
					React.createElement("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						Padding = UDim.new(0.02),
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
					}),

					skipDay = React.createElement("Frame", {
						Size = UDim2.fromScale(0.3, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 1,
					}, {
						React.createElement(FooterButton, {
							text = "Skip Day",
							colors = { Snow.goldLight, Snow.gold, Snow.amber },
							layoutOrder = 1,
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
					}),

					skipAllDays = React.createElement("Frame", {
						Size = UDim2.fromScale(0.3, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
					}, {
						React.createElement(FooterButton, {
							text = "Skip All",
							colors = { Snow.roseLight, Snow.goldLight, Snow.claimGreenLight, Snow.tealLight, Snow.violetLight },
							layoutOrder = 2,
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
					}),

					claimAll = claimableDailyCount > 0 and React.createElement("Frame", {
						Size = UDim2.fromScale(0.3, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 3,
					}, {
						React.createElement(FooterButton, {
							text = "Claim All",
							colors = { Snow.claimGreenLight, Snow.claimGreen, Color3.fromRGB(60, 140, 100) },
							layoutOrder = 3,
							onActivated = claimAllDailyRewards,
						}),
					}) or nil,
				}),
			}),
		}),
	})
end

return TimeRewardsApp
