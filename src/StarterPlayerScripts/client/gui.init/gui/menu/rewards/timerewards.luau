local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local React = require(rs.dependencies.ReactLua.React)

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

-- Ice Color Palette
local Ice = {
	darkBlue = Color3.fromRGB(144, 27, 211),
	cardBg = Color3.fromRGB(13, 197, 214),
	cardBgLight = Color3.fromRGB(29, 86, 218),
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),
	panelBg = Color3.fromRGB(120, 180, 220),
	panelBgLight = Color3.fromRGB(160, 210, 240),
	green = Color3.fromRGB(100, 200, 120),
	greenLight = Color3.fromRGB(140, 230, 160),
	greenDark = Color3.fromRGB(70, 160, 90),
	gold = Color3.fromRGB(255, 220, 100),
	goldLight = Color3.fromRGB(255, 240, 150),
	goldDark = Color3.fromRGB(200, 170, 60),
	red = Color3.fromRGB(220, 80, 80),
	redLight = Color3.fromRGB(240, 120, 120),
	cyan = Color3.fromRGB(80, 220, 220),
	magenta = Color3.fromRGB(220, 80, 180),
	yellow = Color3.fromRGB(255, 230, 80),
	white = Color3.fromRGB(255, 255, 255),
	disabled = Color3.fromRGB(80, 90, 105),
	disabledLight = Color3.fromRGB(100, 110, 125),
	violet = Color3.fromRGB(130, 100, 180),
	violetLight = Color3.fromRGB(160, 130, 210),
	teal = Color3.fromRGB(80, 160, 180),
	tealLight = Color3.fromRGB(110, 190, 210),
	pink = Color3.fromRGB(180, 120, 160),
	pinkLight = Color3.fromRGB(210, 150, 190),
	rose = Color3.fromRGB(200, 100, 120),
	roseLight = Color3.fromRGB(230, 140, 160),
	amber = Color3.fromRGB(200, 160, 80),
	amberLight = Color3.fromRGB(230, 190, 120),
	tabActive = Color3.fromRGB(80, 160, 200),
	tabActiveLight = Color3.fromRGB(120, 200, 240),
	tabInactive = Color3.fromRGB(50, 70, 95),
	tabInactiveLight = Color3.fromRGB(70, 90, 115),
}

-- Day border colors (ice themed)
local DAY_COLORS = {
	[1] = Ice.frost,
	[2] = Ice.gold,
	[3] = Ice.ice,
	[4] = Ice.cyan,
	[5] = Ice.frost,
	[6] = Ice.ice,
	[7] = Ice.gold,
}

local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

local function formatTime(seconds: number): string
	if seconds <= 0 then return "00:00" end
	local mins = math.floor(seconds / 60)
	local secs = math.floor(seconds % 60)
	return string.format("%02d:%02d", mins, secs)
end

-- Close button (red circle with X)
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

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.055, 0.09),
		Position = UDim2.fromScale(0.99, 0.01),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = isHovered and Ice.redLight or Ice.red,
		Text = "",
		ZIndex = 100,
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
		React.createElement("UIStroke", {
			Thickness = 3,
			Color = Color3.fromRGB(150, 50, 50),
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.6, 0.6),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "X",
			TextColor3 = Ice.white,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 101,
		}),
	})
end

-- Calendar icon with day number
local function CalendarIcon(props: { day: number })
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ice.white,
		ZIndex = 12,
	}, {
		React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
		React.createElement("UIStroke", {
			Thickness = 2,
			Color = Ice.darkBlue,
		}),
		React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.3),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = Ice.red,
			ZIndex = 13,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.6),
			Position = UDim2.fromScale(0.5, 0.65),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = tostring(props.day),
			TextColor3 = Ice.darkBlue,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 13,
		}),
	})
end

-- Tab button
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

	local c1 = props.isActive and Ice.tabActive or (isHovered and Ice.tabInactive:Lerp(Ice.tabActive, 0.3) or Ice.tabInactive)
	local c2 = props.isActive and Ice.tabActiveLight or (isHovered and Ice.tabInactiveLight:Lerp(Ice.tabActiveLight, 0.3) or Ice.tabInactiveLight)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = Ice.white,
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
		React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(c1, c2),
			Rotation = 90,
		}),
		props.isActive and React.createElement("UIStroke", {
			Thickness = 2,
			Color = Ice.frost,
		}) or nil,
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.text,
			TextColor3 = Ice.white,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 3,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}),
		-- Notification badge
		props.notificationCount and props.notificationCount > 0 and React.createElement("Frame", {
			Size = UDim2.fromScale(0.22, 0.5),
			Position = UDim2.fromScale(0.88, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.ice,
			ZIndex = 15,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.8, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(props.notificationCount),
				TextColor3 = Ice.darkBlue,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 16,
			}),
		}) or nil,
	})
end

-- Footer button (matching kartselect style)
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
		local finalColor = (isHovered and not props.isOwned) and color:Lerp(Ice.white, 0.12) or color
		table.insert(gradientKeypoints, ColorSequenceKeypoint.new(t, finalColor))
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ice.white,
		BorderSizePixel = 0,
		LayoutOrder = props.layoutOrder,
		Text = "",
		AutoButtonColor = false,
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
		React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(gradientKeypoints),
			Rotation = #props.colors > 3 and 0 or 90,
		}),
		React.createElement(UIStrokeScale, {
			Color = Color3.new(0, 0, 0),
			Thickness = UDim.new(0.05, 1),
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
		}) or nil,
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(props.icon and 0.65 or 0.9, 0.7),
			Position = UDim2.fromScale(props.icon and 0.58 or 0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.isOwned and "OWNED" or props.text,
			TextColor3 = Ice.white,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.08, 1),
			}),
		}),
	})
end

-- Playtime reward card (ice themed, matching old icons)
local function PlaytimeRewardCard(props: {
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
})
	local requiredSeconds = props.requiredMinutes * 60
	local remaining = math.max(0, requiredSeconds - props.sessionTime)
	local canClaim = props.isReady and not props.isClaimed
	local isKart = props.isKart == true

	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)
	local glowTransparency, glowMotion = useMotion(canClaim and 0.5 or 1)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.03, { time = 0.15, style = Enum.EasingStyle.Quad })
		if canClaim then
			glowMotion:tween(0.3, { time = 0.15, style = Enum.EasingStyle.Quad })
		end
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
		if canClaim then
			glowMotion:tween(0.5, { time = 0.15, style = Enum.EasingStyle.Quad })
		end
	end

	-- Dynamic colors based on state
	local cardGradient1 = props.isClaimed and Ice.disabled or props.color1:Lerp(Ice.darkBlue, 0.6)
	local cardGradient2 = props.isClaimed and Ice.disabledLight or props.color1:Lerp(Ice.cardBg, 0.4)
	local borderColor = props.isClaimed and Ice.disabled or (canClaim and Ice.gold or props.color1)
	local glowColor = canClaim and Ice.gold or props.color1

	-- Time badge text
	local timeBadgeText = props.requiredMinutes .. " MIN"

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ice.white,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = props.index,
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
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, cardGradient1),
				ColorSequenceKeypoint.new(0.5, cardGradient2),
				ColorSequenceKeypoint.new(1, cardGradient1),
			}),
			Rotation = 180,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = (isHovered or canClaim) and UDim.new(0.025, 2) or UDim.new(0.02, 1),
			Color = (isHovered and canClaim) and Ice.white or borderColor,
		}),

		-- Glow effect for claimable
		canClaim and React.createElement("Frame", {
			Size = UDim2.fromScale(1.04, 1.04),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = glowColor,
			BackgroundTransparency = glowTransparency,
			ZIndex = 0,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		}) or nil,

		-- Time badge (top)
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.7, 0.16),
			Position = UDim2.fromScale(0.5, 0.02),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ice.white,
			ZIndex = 6,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, props.color1),
					ColorSequenceKeypoint.new(1, props.color1:Lerp(Ice.white, 0.3)),
				}),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.08, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = timeBadgeText,
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 7,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.12, 1),
				}),
			}),
		}),

		-- Icon container with gradient background
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.75, 0.75),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 3,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, props.isClaimed and Ice.disabled or props.color1:Lerp(Ice.white, 0.2)),
					ColorSequenceKeypoint.new(1, props.isClaimed and Ice.disabledLight or props.color1:Lerp(Ice.darkBlue, 0.3)),
				}),
				Rotation = 135,
			}),
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(0.04, 2),
				Color = props.isClaimed and Ice.disabled or props.color1,
			}),

			-- Inner glow ring
			not props.isClaimed and React.createElement("Frame", {
				Size = UDim2.fromScale(0.85, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIStroke", {
					Thickness = 2,
					Color = Ice.white,
					Transparency = 0.5,
				}),
			}) or nil,

			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(0.65, 0.65),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = props.image,
				ImageTransparency = props.isClaimed and 0.5 or 0,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}),
		}),

		-- Title/Reward
		not isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.14),
			Position = UDim2.fromScale(0.5, 0.7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = props.isClaimed and Ice.frost or Ice.white,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}) or nil,

		isKart and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.8, 0.15),
			Position = UDim2.fromScale(0.5, 0.7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "???",
			TextColor3 = Ice.gold,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}) or nil,

		-- Status button at bottom
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.85, 0.18),
			Position = UDim2.fromScale(0.5, 0.92),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 5,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.35, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or
					(canClaim and ColorSequence.new(Ice.greenLight, Ice.green) or
					ColorSequence.new(Ice.cardBg, Ice.cardBgLight)),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.08, 1),
			}),
				React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = props.isClaimed and "CLAIMED" or (canClaim and "CLAIM!" or formatTime(remaining)),
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 6,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.12, 1),
				}),
			}),
		}),
	})
end

-- Daily gift card (flashy ice themed)
local function DailyGiftCard(props: {
	day: number,
	image: string,
	title: string,
	color1: Color3,
	isClaimed: boolean,
	isReady: boolean,
	isCurrentDay: boolean,
	onClaim: (() -> ())?,
})
	local canClaim = props.isReady and not props.isClaimed
	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)
	local glowTransparency, glowMotion = useMotion((canClaim or props.isCurrentDay) and 0.5 or 1)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.03, { time = 0.15, style = Enum.EasingStyle.Quad })
		if canClaim or props.isCurrentDay then
			glowMotion:tween(0.3, { time = 0.15, style = Enum.EasingStyle.Quad })
		end
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
		if canClaim or props.isCurrentDay then
			glowMotion:tween(0.5, { time = 0.15, style = Enum.EasingStyle.Quad })
		end
	end

	local dayColor = DAY_COLORS[props.day] or Ice.frost
	local cardGradient1 = props.isClaimed and Ice.disabled or dayColor:Lerp(Ice.darkBlue, 0.6)
	local cardGradient2 = props.isClaimed and Ice.disabledLight or dayColor:Lerp(Ice.cardBg, 0.4)
	local borderColor = props.isClaimed and Ice.disabled or (props.isCurrentDay and Ice.gold or dayColor)
	local glowColor = props.isCurrentDay and Ice.gold or dayColor

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ice.white,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = props.day,
		ZIndex = isHovered and 10 or 1,
		ClipsDescendants = false,
		[React.Event.Activated] = function()
			playClick()
			if canClaim and props.onClaim then
				props.onClaim()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, cardGradient1),
				ColorSequenceKeypoint.new(0.5, cardGradient2),
				ColorSequenceKeypoint.new(1, cardGradient1),
			}),
			Rotation = 180,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = (isHovered or props.isCurrentDay) and UDim.new(0.025, 2) or UDim.new(0.02, 1),
			Color = (isHovered and canClaim) and Ice.white or borderColor,
		}),

		-- Glow effect for claimable/current day
		(canClaim or props.isCurrentDay) and not props.isClaimed and React.createElement("Frame", {
			Size = UDim2.fromScale(1.04, 1.04),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = glowColor,
			BackgroundTransparency = glowTransparency,
			ZIndex = 0,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.1, 0) }),
		}) or nil,

		-- Day badge (top)
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.65, 0.14),
			Position = UDim2.fromScale(0.5, 0.02),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ice.white,
			ZIndex = 6,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, dayColor),
					ColorSequenceKeypoint.new(1, dayColor:Lerp(Ice.white, 0.3)),
				}),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.08, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = "DAY " .. props.day,
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 7,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.12, 1),
				}),
			}),
		}),

		-- Icon container with gradient background
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.6, 0.45),
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 3,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, props.isClaimed and Ice.disabled or dayColor:Lerp(Ice.white, 0.2)),
					ColorSequenceKeypoint.new(1, props.isClaimed and Ice.disabledLight or dayColor:Lerp(Ice.darkBlue, 0.3)),
				}),
				Rotation = 135,
			}),
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(0.04, 2),
				Color = props.isClaimed and Ice.disabled or dayColor,
			}),

			-- Inner glow ring
			not props.isClaimed and React.createElement("Frame", {
				Size = UDim2.fromScale(0.85, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIStroke", {
					Thickness = 2,
					Color = Ice.white,
					Transparency = 0.5,
				}),
			}) or nil,

			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(0.6, 0.6),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = props.image,
				ImageTransparency = props.isClaimed and 0.5 or 0,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}),
		}),

		-- Reward title
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.12),
			Position = UDim2.fromScale(0.5, 0.75),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = props.isClaimed and Ice.frost or Ice.white,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}),

		-- Status button at bottom
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.85, 0.14),
			Position = UDim2.fromScale(0.5, 0.93),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 5,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or
					(canClaim and ColorSequence.new(Ice.greenLight, Ice.green) or
					ColorSequence.new(Ice.cardBg, Ice.cardBgLight)),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.08, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = props.isClaimed and "CLAIMED" or (canClaim and "CLAIM!" or "LOCKED"),
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 6,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.12, 1),
				}),
			}),
		}),
	})
end

-- Day 7 Big Gift card (SUPER FLASHY!)
local function Day7BigGiftCard(props: {
	isClaimed: boolean,
	isReady: boolean,
	onClaim: (() -> ())?,
})
	local canClaim = props.isReady and not props.isClaimed
	local isHovered, setIsHovered = React.useState(false)
	local cardScale, cardScaleMotion = useMotion(1)
	local glowTransparency, glowMotion = useMotion(canClaim and 0.3 or 0.6)

	local function onHoverStart()
		setIsHovered(true)
		cardScaleMotion:tween(1.02, { time = 0.15, style = Enum.EasingStyle.Quad })
		glowMotion:tween(0.15, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		cardScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
		glowMotion:tween(canClaim and 0.3 or 0.6, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	-- Rainbow/aurora gradient
	local auroraGradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 100, 150)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 200, 100)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(100, 255, 200)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(100, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 100, 255)),
	})

	local cardGradient = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(40, 20, 80)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 40, 100)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 15, 60)),
		})

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ice.white,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = 7,
		ClipsDescendants = false,
		[React.Event.Activated] = function()
			playClick()
			if canClaim and props.onClaim then
				props.onClaim()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = cardScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 0) }),
		React.createElement("UIGradient", {
			Color = cardGradient,
			Rotation = 180,
		}),

		-- Outer rainbow glow
		not props.isClaimed and React.createElement("Frame", {
			Size = UDim2.fromScale(1.03, 1.03),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.gold,
			BackgroundTransparency = glowTransparency,
			ZIndex = 0,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 0) }),
			React.createElement("UIGradient", {
				Color = auroraGradient,
				Rotation = 45,
			}),
		}) or nil,

		-- Rainbow border
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.02, 3),
			Color = props.isClaimed and Ice.disabled or Ice.gold,
		}),

		-- Inner decorative border
		not props.isClaimed and React.createElement("Frame", {
			Size = UDim2.fromScale(0.95, 0.95),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.05, 0) }),
			React.createElement("UIStroke", {
				Thickness = 2,
				Color = Ice.white,
				Transparency = 0.7,
			}),
		}) or nil,

		-- DAY 7 badge (top)
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.5, 0.1),
			Position = UDim2.fromScale(0.5, 0.03),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Ice.white,
			ZIndex = 6,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or auroraGradient,
				Rotation = 0,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = "DAY 7",
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 7,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.15, 1),
				}),
			}),
		}),

		-- Icon container with gradient background
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.55, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 3,
		}, {
			React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or
					ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 100)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 180, 80)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 150, 50)),
					}),
				Rotation = 135,
			}),
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(0.04, 3),
				Color = props.isClaimed and Ice.disabled or Ice.gold,
			}),

			-- Inner rings for extra flair
			not props.isClaimed and React.createElement("Frame", {
				Size = UDim2.fromScale(0.9, 0.9),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIStroke", {
					Thickness = 2,
					Color = Ice.white,
					Transparency = 0.4,
				}),
			}) or nil,

			not props.isClaimed and React.createElement("Frame", {
				Size = UDim2.fromScale(0.75, 0.75),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIStroke", {
					Thickness = 1,
					Color = Ice.white,
					Transparency = 0.6,
				}),
			}) or nil,

			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(0.7, 0.7),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://88247360504590",
				ImageTransparency = props.isClaimed and 0.5 or 0,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 4,
			}),
		}),

		-- Reward name
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.1),
			Position = UDim2.fromScale(0.5, 0.72),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Kart Airplane",
			TextColor3 = props.isClaimed and Ice.frost or Ice.gold,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
		}),

		-- Status button at bottom
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.7, 0.12),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 5,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			React.createElement("UIGradient", {
				Color = props.isClaimed and ColorSequence.new(Ice.disabled, Ice.disabledLight) or
					(canClaim and ColorSequence.new(Ice.greenLight, Ice.green) or
					ColorSequence.new(Ice.cardBg, Ice.cardBgLight)),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Ice.darkBlue,
				Thickness = UDim.new(0.1, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = props.isClaimed and "CLAIMED" or (canClaim and "CLAIM!" or "LOCKED"),
				TextColor3 = Ice.white,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 6,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Ice.darkBlue,
					Thickness = UDim.new(0.12, 1),
				}),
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

-- Original reward data with proper icons
local REWARD_DATA = {
	[1] = { image = 'rbxassetid://138638742624684', title = '500', color1 = Ice.green },
	[2] = { image = 'rbxassetid://88233866393601', title = '1 Spin', color1 = Ice.violet },
	[3] = { image = 'rbxassetid://130231962816306', title = '1 Skip', color1 = Ice.rose },
	[4] = { image = 'rbxassetid://87842017184245', title = '1k', color1 = Ice.green },
	[5] = { image = 'rbxassetid://116787931328566', title = '1 Revive', color1 = Ice.pink },
	[6] = { image = 'rbxassetid://138591455641847', title = '1 Troll', color1 = Ice.teal },
	[7] = { image = 'rbxassetid://121440812569810', title = 'Car', color1 = Ice.gold, isKart = true },
	[8] = { image = 'rbxassetid://87842017184245', title = '2.5k', color1 = Ice.green },
	[9] = { image = 'rbxassetid://138591455641847', title = '1 Scare', color1 = Ice.cyan },
	[10] = { image = 'rbxassetid://116787931328566', title = '2 Revive', color1 = Ice.pink },
	[11] = { image = 'rbxassetid://119061609793420', title = '10k', color1 = Ice.green },
	[12] = { image = 'rbxassetid://121440812569810', title = 'OP Car', color1 = Ice.amber, isKart = true },
}

-- Daily rewards data with proper icons
local DAILY_REWARD_DATA = {
	[1] = { image = "rbxassetid://119638251917527", title = "$500", color1 = Ice.green },
	[2] = { image = "rbxassetid://110351804241564", title = "Off-Road", color1 = Ice.gold },
	[3] = { image = "rbxassetid://88233866393601", title = "2 Spins", color1 = Ice.violet },
	[4] = { image = "rbxassetid://138591455641847", title = "1 Troll", color1 = Ice.teal },
	[5] = { image = "rbxassetid://116787931328566", title = "2 Revives", color1 = Ice.pink },
	[6] = { image = "rbxassetid://122606892160621", title = "$5K +3 Skip", color1 = Ice.tabActive },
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

	return React.createElement('Frame', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.85),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, {
		-- Main panel
		mainPanel = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Ice.white,
			ZIndex = 2,
		}, {
			React.createElement("ImageLabel", {
					Size = UDim2.fromScale(1,1),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = "rbxassetid://96261029340087",
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 0,
				}),
				
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1.6,
				AspectType = Enum.AspectType.ScaleWithParentSize,
				DominantAxis = Enum.DominantAxis.Width,
			}),
			React.createElement("UICorner", { CornerRadius = UDim.new(0.03, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Ice.panelBgLight),
					ColorSequenceKeypoint.new(1, Ice.panelBg),
				}),
				Rotation = 180,
			}),
			React.createElement("UIStroke", {
				Thickness = 4,
				Color = Ice.frost,
			}),

			-- Header bar (inside mainPanel, fixed to top-left)
			header = React.createElement("Frame", {
				Size = UDim2.fromScale(0.55, 0.1),
				Position = UDim2.fromScale(0.01, 0.01),
				AnchorPoint = Vector2.new(0, 0),
				BackgroundColor3 = Ice.darkBlue,
				ZIndex = 10,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				React.createElement("UIStroke", {
					Thickness = 3,
					Color = Ice.cardBg,
				}),

				-- Calendar icon
				calendarContainer = React.createElement("Frame", {
					Size = UDim2.fromScale(0.09, 0.9),
					Position = UDim2.fromScale(0.02, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 11,
				}, {
					React.createElement("UIAspectRatioConstraint", { AspectRatio = 0.85 }),
					React.createElement(CalendarIcon, {
						day = math.min(streak, 7),
					}),
				}),

				-- Tab buttons
				tabContainer = React.createElement("Frame", {
					Size = UDim2.fromScale(0.38, 0.75),
					Position = UDim2.fromScale(0.13, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 11,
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
						notificationCount = dailyRewardsCount,
					}),
				}),

				-- Title
				title = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.42, 0.6),
					Position = UDim2.fromScale(0.76, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = activeTab == "playtime" and "PLAYTIME REWARDS" or "DAILY REWARDS",
					TextColor3 = Ice.white,
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					ZIndex = 11,
				}, {
					React.createElement(UIStrokeScale, {
						Color = Ice.darkBlue,
						Thickness = UDim.new(0.1, 1),
					}),
				}),
			}),

			-- Inner content area
			contentArea = React.createElement("Frame", {
				Size = UDim2.fromScale(0.95, 0.72),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Ice.darkBlue,
				ZIndex = 3,
				ClipsDescendants = true,
			}, {
				React.createElement("ImageLabel", {
					Size = UDim2.fromScale(2,2),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = "rbxassetid://96261029340087",
					ScaleType = Enum.ScaleType.Stretch,
					ZIndex = 0,
				}),
				React.createElement("UICorner", { CornerRadius = UDim.new(0.02, 0) }),
				React.createElement("UIStroke", {
					Thickness = 3,
					Color = Ice.cardBg,
				}),
				React.createElement("UIPadding", {
					PaddingLeft = UDim.new(0.02, 0),
					PaddingRight = UDim.new(0.02, 0),
					PaddingTop = UDim.new(0.03, 0),
					PaddingBottom = UDim.new(0.03, 0),
				}),

				-- PLAYTIME TAB CONTENT
				activeTab == "playtime" and React.createElement("ScrollingFrame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					ScrollBarThickness = 6,
					ScrollBarImageColor3 = Ice.frost,
					CanvasSize = UDim2.fromScale(0, 0),
					AutomaticCanvasSize = Enum.AutomaticSize.Y,
					ScrollingDirection = Enum.ScrollingDirection.Y,
					BorderSizePixel = 0,
				}, {
					React.createElement("UIGridLayout", {
						CellSize = UDim2.fromScale(0.22, 0.32),
						CellPadding = UDim2.fromScale(0.02, 0.02),
						SortOrder = Enum.SortOrder.LayoutOrder,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Top,
						FillDirection = Enum.FillDirection.Horizontal,
						FillDirectionMaxCells = 4,
					}),
					React.createElement("UIPadding", {
						PaddingTop = UDim.new(0.01, 0),
						PaddingBottom = UDim.new(0.05, 0),
					}),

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
								React.createElement(PlaytimeRewardCard, {
									index = idx,
									requiredMinutes = minutes,
									image = data.image,
									title = data.title,
									color1 = data.color1,
									color2 = data.color1:Lerp(Ice.white, 0.3),
									isReady = isReady,
									isClaimed = isClaimed,
									sessionTime = sessionTime,
									onClaim = claimReward,
									isKart = data.isKart,
								}),
							}))
						end
						return cards
					end)()),
				}) or nil,

				-- DAILY TAB CONTENT
				activeTab == "daily" and React.createElement("Frame", {
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
				}, {
					-- Days 1-6 grid
					daysGrid = React.createElement("Frame", {
						Size = UDim2.fromScale(0.6, 1),
						Position = UDim2.fromScale(0, 0),
						BackgroundTransparency = 1,
						ZIndex = 4,
					}, {
						React.createElement("UIGridLayout", {
							CellSize = UDim2.fromScale(0.3, 0.47),
							CellPadding = UDim2.fromScale(0.025, 0.03),
							SortOrder = Enum.SortOrder.LayoutOrder,
							HorizontalAlignment = Enum.HorizontalAlignment.Left,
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
									React.createElement(DailyGiftCard, {
										day = day,
										image = data.image,
										title = data.title,
										color1 = data.color1,
										isClaimed = dailyClaimed[day] == true,
										isReady = streak >= day,
										isCurrentDay = streak == day,
										onClaim = function() claimDailyReward(day) end,
									}),
								}))
							end
							return cards
						end)()),
					}),

					-- Day 7
					day7Container = React.createElement("Frame", {
						Size = UDim2.fromScale(0.35, 0.95),
						Position = UDim2.fromScale(1, 0.5),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 4,
					}, {
						React.createElement(Day7BigGiftCard, {
							isClaimed = dailyClaimed[7] == true,
							isReady = streak >= 7,
							onClaim = function() claimDailyReward(7) end,
						}),
					}),
				}) or nil,
			}),

			-- Footer
			footer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.95, 0.08),
				Position = UDim2.fromScale(0.5, 0.99),
				AnchorPoint = Vector2.new(0.5, 1),
				BackgroundColor3 = Ice.darkBlue,
				ZIndex = 5,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
				React.createElement("UIStroke", {
					Thickness = 2,
					Color = Ice.cardBg,
				}),

				-- PLAYTIME FOOTER
				activeTab == "playtime" and React.createElement(React.Fragment, {}, {
					-- Progress bar
					progressContainer = React.createElement("Frame", {
						Size = UDim2.fromScale(0.35, 0.65),
						Position = UDim2.fromScale(0.02, 0.5),
						AnchorPoint = Vector2.new(0, 0.5),
						BackgroundColor3 = Ice.cardBg,
						ZIndex = 6,
					}, {
						React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
						React.createElement("UIStroke", {
							Thickness = 2,
							Color = Ice.cardBgLight,
						}),
						fill = React.createElement("Frame", {
							Size = UDim2.new(math.max(0.02, progress), 0, 1, 0),
							BackgroundColor3 = Ice.green,
							ZIndex = 7,
						}, {
							React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
							React.createElement("UIGradient", {
								Color = ColorSequence.new(Ice.greenLight, Ice.green),
								Rotation = -90,
							}),
						}),
						text = React.createElement("TextLabel", {
							Size = UDim2.fromScale(0.95, 0.8),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							BackgroundTransparency = 1,
							Text = allClaimed and "All Claimed!" or string.format("%d/%d", claimedCount, totalRewards),
							TextColor3 = Ice.white,
							TextScaled = true,
							Font = Enum.Font.GothamBold,
							ZIndex = 8,
						}, {
							React.createElement(UIStrokeScale, {
								Color = Ice.darkBlue,
								Thickness = UDim.new(0.1, 1),
							}),
						}),
					}),

					-- Warning
					warning = React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.1, 0.7),
						Position = UDim2.fromScale(0.4, 0.5),
						AnchorPoint = Vector2.new(0, 0.5),
						BackgroundTransparency = 1,
						Text = "Resets on leave!",
						TextColor3 = Ice.roseLight,
						TextScaled = true,
						Font = Enum.Font.GothamBold,
						ZIndex = 6,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Ice.darkBlue,
							Thickness = UDim.new(0.1, 1),
						}),
					}),

					-- Buttons
					buttonsContainer = React.createElement("Frame", {
						Size = UDim2.fromScale(0.45, 0.8),
						Position = UDim2.fromScale(0.98, 0.5),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 6,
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
								colors = { Ice.greenLight, Ice.green, Ice.greenDark },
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
								colors = { Ice.roseLight, Ice.goldLight, Ice.greenLight, Ice.tealLight, Ice.violetLight },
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
								colors = { Ice.tealLight, Ice.ice, Ice.violetLight, Ice.pinkLight },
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
				}) or nil,

				-- DAILY FOOTER
				activeTab == "daily" and React.createElement(React.Fragment, {}, {
					-- Timer
					timerLabel = React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.4, 0.7),
						Position = UDim2.fromScale(0.02, 0.5),
						AnchorPoint = Vector2.new(0, 0.5),
						BackgroundTransparency = 1,
						Text = "Next reward: " .. formatDailyTime(timeToNextDay),
						TextColor3 = Ice.white,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextScaled = true,
						Font = Enum.Font.GothamBold,
						ZIndex = 6,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Ice.darkBlue,
							Thickness = UDim.new(0.08, 1),
						}),
					}),

					-- Buttons
					buttonsContainer = React.createElement("Frame", {
						Size = UDim2.fromScale(0.5, 0.8),
						Position = UDim2.fromScale(0.98, 0.5),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 6,
					}, {
						React.createElement("UIListLayout", {
							FillDirection = Enum.FillDirection.Horizontal,
							Padding = UDim.new(0.02),
							HorizontalAlignment = Enum.HorizontalAlignment.Right,
							VerticalAlignment = Enum.VerticalAlignment.Center,
						}),

						skipDay = React.createElement("Frame", {
							Size = UDim2.fromScale(0.32, 1),
							BackgroundTransparency = 1,
							LayoutOrder = 1,
						}, {
							React.createElement(FooterButton, {
								text = "Skip Day",
								colors = { Ice.goldLight, Ice.gold, Ice.goldDark },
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
							Size = UDim2.fromScale(0.32, 1),
							BackgroundTransparency = 1,
							LayoutOrder = 2,
						}, {
							React.createElement(FooterButton, {
								text = "Skip All",
								colors = { Ice.roseLight, Ice.goldLight, Ice.greenLight, Ice.tealLight, Ice.violetLight },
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

						claimAll = dailyRewardsCount > 0 and React.createElement("Frame", {
							Size = UDim2.fromScale(0.32, 1),
							BackgroundTransparency = 1,
							LayoutOrder = 3,
						}, {
							React.createElement(FooterButton, {
								text = "Claim All",
								colors = { Ice.greenLight, Ice.green, Ice.greenDark },
								layoutOrder = 3,
								onActivated = function()
									for day = 1, 7 do
										if not dailyClaimed[day] and streak >= day then
											claimDailyReward(day)
										end
									end
								end,
							}),
						}) or nil,
					}),
				}) or nil,
			}),
			-- Close button (inside mainPanel)
			closeButton = React.createElement(CloseButton, {
				onActivated = props.onExit,
			}),
		}),
	})
end

return TimeRewardsApp
