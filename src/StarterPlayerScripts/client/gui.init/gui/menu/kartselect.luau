local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local mps = game:GetService('MarketplaceService')
local SoundService = game:GetService('SoundService')

local React = require(rs.dependencies.ReactLua.React)
local Trove = require(rs.dependencies.Trove)
local Observers = require(rs.dependencies.Observers)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local karts = require(rs.karts)
local shopConfig = require(rs.shopConfig)

local UIStrokeScale = require('../components/uistrokescale')
local useMotion = require('../react-hooks/useMotion')

-- Rarity colors with glow
local RARITY_COLORS = {
	common = {
		color1 = Color3.fromRGB(55, 60, 70),
		color2 = Color3.fromRGB(85, 90, 100),
		stroke = Color3.fromRGB(40, 45, 55),
		glow = Color3.fromRGB(120, 120, 130),
		accent = Color3.fromRGB(150, 150, 160),
	},
	rare = {
		color1 = Color3.fromRGB(0, 80, 180),
		color2 = Color3.fromRGB(30, 130, 220),
		stroke = Color3.fromRGB(0, 60, 140),
		glow = Color3.fromRGB(50, 150, 255),
		accent = Color3.fromRGB(100, 180, 255),
	},
	epic = {
		color1 = Color3.fromRGB(100, 0, 180),
		color2 = Color3.fromRGB(160, 60, 220),
		stroke = Color3.fromRGB(80, 0, 140),
		glow = Color3.fromRGB(180, 100, 255),
		accent = Color3.fromRGB(200, 130, 255),
	},
	legendary = {
		color1 = Color3.fromRGB(200, 120, 0),
		color2 = Color3.fromRGB(255, 180, 30),
		stroke = Color3.fromRGB(160, 100, 0),
		glow = Color3.fromRGB(255, 200, 50),
		accent = Color3.fromRGB(255, 220, 100),
	},
	rainbow = {
		color1 = Color3.fromRGB(255, 50, 100),
		color2 = Color3.fromRGB(100, 200, 255),
		stroke = Color3.fromRGB(150, 0, 150),
		glow = Color3.fromRGB(255, 255, 255),
		accent = Color3.fromRGB(255, 200, 255),
		gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 50, 100)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 200, 50)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(50, 255, 150)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 150, 255)),
		}),
	},
}

-- Max speed for calculating bar fill (for visual scaling)
local MAX_DISPLAY_SPEED = 70
local MAX_DISPLAY_NITRO = 90

-- Unlock requirements for reward karts
export type UnlockRequirement = {
	type: "playtime" | "daily" | "wins" | "group",
	value: number, -- minutes for playtime, day for daily, wins count, group id
	description: string,
	icon: string,
}

local UNLOCK_REQUIREMENTS: {[string]: UnlockRequirement} = {
	offroad = {
		type = "playtime",
		value = 50,
		description = "Play for 50 minutes",
		icon = "⏱️",
	},
	magma = {
		type = "playtime",
		value = 100,
		description = "Play for 100 minutes",
		icon = "⏱️",
	},
	taxi = {
		type = "daily",
		value = 2,
		description = "Claim Day 2 reward",
		icon = "📅",
	},
	jet = {
		type = "daily",
		value = 7,
		description = "Claim Day 7 reward",
		icon = "📅",
	},
	lambo = {
		type = "wins",
		value = 10,
		description = "Win 10 races",
		icon = "🏆",
	},
	cyber = {
		type = "wins",
		value = 15,
		description = "Win 15 races",
		icon = "🏆",
	},
	police = {
		type = "group",
		value = 34720562,
		description = "Join our Roblox group",
		icon = "👥",
	},
}

local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

local function formatCash(amount: number): string
	if amount >= 1000000 then
		return string.format("$%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fK", amount / 1000)
	end
	return "$" .. tostring(amount)
end

-- Close button with hover effects (diamond style like timerewards)
local function CloseButton(props: { onActivated: () -> () })
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1.2)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.35, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1.2, { time = 0.2, style = Enum.EasingStyle.Quad })
	end

	local c1 = isHovered and Color3.fromRGB(255, 90, 90):Lerp(Color3.new(0, 0, 0), 0.2) or Color3.fromRGB(255, 90, 90)
	local c2 = isHovered and Color3.fromRGB(180, 50, 50):Lerp(Color3.new(0, 0, 0), 0.2) or Color3.fromRGB(180, 50, 50)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.08, 0.12),
		Position = UDim2.fromScale(1, 0.04),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(220, 60, 60),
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
			Color = Color3.fromRGB(0, 0, 0),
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
				Color = Color3.fromRGB(30, 30, 30),
				Thickness = UDim.new(0.08, 1),
			}),
		}),
	})
end

-- Speed stat bar component
local function StatBar(props: {
	label: string,
	value: number,
	maxValue: number,
	color: Color3,
	icon: string,
})
	local fillPercent = math.clamp(props.value / props.maxValue, 0, 1)

	return React.createElement("Frame", {
		Size = UDim2.new(1, 0, 0.45, 0),
		BackgroundTransparency = 1,
	}, {
		-- Icon
		icon = React.createElement("TextLabel", {
			Size = UDim2.new(0.12, 0, 1, 0),
			Position = UDim2.new(0, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = props.icon,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 1.5,
			}),
		}),

		-- Bar background
		barBg = React.createElement("Frame", {
			Size = UDim2.new(0.65, 0, 0.6, 0),
			Position = UDim2.new(0.15, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(30, 30, 35),
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),

			-- Bar fill
			fill = React.createElement("Frame", {
				Size = UDim2.fromScale(fillPercent, 1),
				BackgroundColor3 = props.color,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 200, 200)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.3),
						NumberSequenceKeypoint.new(1, 0),
					}),
					Rotation = 90,
				}),
			}),
		}),

		-- Value text
		valueText = React.createElement("TextLabel", {
			Size = UDim2.new(0.2, 0, 1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Text = tostring(props.value),
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 1.5,
			}),
		}),
	})
end

-- Kart card component
local function KartCard(props: {
	kart: karts.SharedKartInfo,
	isOwned: boolean,
	isEquipped: boolean,
	playerCash: number,
	onSelect: () -> (),
	onBuy: () -> (),
	onCardClick: () -> (),  -- Opens detail panel (for locked/robux karts)
	onNotEnoughMoney: () -> (),  -- Prompts to buy cash
	LayoutOrder: number?,
})
	local kart = props.kart
	local rarityColors = RARITY_COLORS[kart.rarity] or RARITY_COLORS.common
	local scale, scaleMotion = useMotion(1)
	local glowTransparency, glowMotion = useMotion(props.isEquipped and 0.4 or 1)
	local isHovered, setIsHovered = React.useState(false)

	local canAfford = props.playerCash >= kart.cashPrice

	React.useEffect(function()
		if props.isEquipped then
			glowMotion:spring(0.4, { tension = 200, friction = 20 })
		else
			glowMotion:spring(1, { tension = 200, friction = 20 })
		end
	end, {props.isEquipped})

	local buttonText, buttonColor1, buttonColor2, onClick

	if props.isOwned then
		if props.isEquipped then
			buttonText = "SELECTED"
			buttonColor1 = Color3.fromRGB(0, 160, 70)
			buttonColor2 = Color3.fromRGB(0, 200, 90)
			onClick = props.onSelect
		else
			buttonText = "SELECT"
			buttonColor1 = Color3.fromRGB(50, 50, 60)
			buttonColor2 = Color3.fromRGB(70, 70, 80)
			onClick = props.onSelect
		end
	elseif kart.cashPrice > 0 then
		buttonText = formatCash(kart.cashPrice)
		buttonColor1 = Color3.fromRGB(0, 140, 50)
		buttonColor2 = Color3.fromRGB(0, 180, 70)
		onClick = props.onBuy
	elseif kart.robuxPrice > 0 then
		buttonText = "R$ " .. kart.robuxPrice
		buttonColor1 = Color3.fromRGB(0, 140, 50)
		buttonColor2 = Color3.fromRGB(0, 180, 70)
		onClick = props.onBuy
	else
		buttonText = "LOCKED"
		buttonColor1 = Color3.fromRGB(50, 50, 50)
		buttonColor2 = Color3.fromRGB(70, 70, 70)
		onClick = nil
	end

	-- ZIndex: bring hovered/equipped cards to front
	local cardZIndex = if isHovered then 10 elseif props.isEquipped then 5 else 1

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ClipsDescendants = false,
		ZIndex = cardZIndex,
		LayoutOrder = props.LayoutOrder or 0,
		[React.Event.MouseEnter] = function()
			setIsHovered(true)
			scaleMotion:spring(1.02, { tension = 350, friction = 18 })
		end,
		[React.Event.MouseLeave] = function()
			setIsHovered(false)
			scaleMotion:spring(1, { tension = 350, friction = 18 })
		end,
		-- Clicking the card: owned = select, purchasable = buy/detail, locked = detail
		[React.Event.Activated] = function()
			playClick()
			if props.isOwned then
				-- Owned karts: select directly
				props.onSelect()
			elseif kart.cashPrice > 0 then
				-- Cash purchase: buy if can afford, else prompt to buy cash
				if canAfford then
					props.onBuy()
				else
					props.onNotEnoughMoney()
				end
			elseif kart.robuxPrice > 0 then
				-- Robux purchase: prompt purchase directly
				props.onBuy()
			else
				-- Locked reward kart: open detail panel
				props.onCardClick()
			end
		end,
	}, {
		React.createElement("UIScale", { Scale = scale }),
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 0.75,  -- Width / Height (taller than wide)
			AspectType = Enum.AspectType.ScaleWithParentSize,
			DominantAxis = Enum.DominantAxis.Width,
		}),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 4) }),

		-- Background gradient
		React.createElement("UIGradient", {
			Color = rarityColors.gradient or ColorSequence.new({
				ColorSequenceKeypoint.new(0, rarityColors.color1),
				ColorSequenceKeypoint.new(1, rarityColors.color2),
			}),
			Rotation = 160,
		}),

		-- Border stroke (scale-based)
		React.createElement(UIStrokeScale, {
			Color = props.isEquipped and Color3.fromRGB(80, 255, 120) or rarityColors.stroke,
			Thickness = props.isEquipped and UDim.new(0.02, 2) or UDim.new(0.015, 1),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		-- Glow effect for equipped
		glow = React.createElement("Frame", {
			Size = UDim2.fromScale(1.03, 1.03),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = rarityColors.glow,
			BackgroundTransparency = glowTransparency,
			ZIndex = 0,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 4) }),
		}),

		-- Rarity badge (top)
		rarityBadge = React.createElement("Frame", {
			Size = UDim2.fromScale(0.55, 0.09),
			Position = UDim2.fromScale(0.5, 0.01),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = rarityColors.stroke,
			ZIndex = 5,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.9),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = string.upper(kart.rarity),
				TextColor3 = rarityColors.accent,
				TextScaled = true,
				Font = Enum.Font.GothamBold,
			}),
		}),

		-- Kart image (larger)
		kartImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.95, 0.52),
			Position = UDim2.fromScale(0.5, 0.35),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = kart.image,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 2,
		}),

		-- Kart name
		nameLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.09),
			Position = UDim2.fromScale(0.5, 0.62),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			Text = kart.name,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.06, 1),
			}),
		}),

		-- Stats container (compact)
		statsContainer = React.createElement("Frame", {
			Size = UDim2.fromScale(0.88, 0.14),
			Position = UDim2.fromScale(0.5, 0.72),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			layout = React.createElement("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0.02, 0),
			}),

			-- Speed stat
			speedBar = React.createElement(StatBar, {
				label = "SPD",
				value = kart.speed,
				maxValue = MAX_DISPLAY_SPEED,
				color = Color3.fromRGB(50, 200, 255),
				icon = "Speed",
			}),

			-- Nitro stat
			nitroBar = React.createElement(StatBar, {
				label = "NIT",
				value = kart.nitroSpeed,
				maxValue = MAX_DISPLAY_NITRO,
				color = Color3.fromRGB(0, 180, 255),
				icon = "Nitro",
			}),
		}),

		-- Action button
		actionButton = React.createElement("TextButton", {
			Size = UDim2.fromScale(0.85, 0.12),
			Position = UDim2.fromScale(0.5, 0.98),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			Text = "",
			AutoButtonColor = false,
			ZIndex = 3,
			[React.Event.Activated] = onClick and function()
				playClick()
				onClick()
			end or nil,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, buttonColor1),
					ColorSequenceKeypoint.new(1, buttonColor2),
				}),
				Rotation = 90,
			}),
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.05, 1),
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.95, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = buttonText,
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBold,
			}),
		}),

	})
end

-- Section header - scales with container like kart cards
local function SectionHeader(props: {title: string, layoutOrder: number})
	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 0.05),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 22,
			AspectType = Enum.AspectType.ScaleWithParentSize,
			DominantAxis = Enum.DominantAxis.Width,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.new(0, 0, 0),
				Thickness = UDim.new(0.12, 2),
			}),
		}),
	})
end

-- Large stat bar for detail panel (fully scale-based)
local function DetailStatBar(props: {
	label: string,
	value: number,
	maxValue: number,
	color: Color3,
	icon: string,
})
	local fillPercent = math.clamp(props.value / props.maxValue, 0, 1)

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 0.45),
		BackgroundTransparency = 1,
	}, {
		-- Icon + Label
		label = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.28, 1),
			BackgroundTransparency = 1,
			Text = props.icon .. " " .. props.label,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 1,
			}),
		}),

		-- Bar background
		barBg = React.createElement("Frame", {
			Size = UDim2.fromScale(0.5, 0.6),
			Position = UDim2.fromScale(0.3, 0.5),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(30, 30, 35),
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),

			fill = React.createElement("Frame", {
				Size = UDim2.fromScale(fillPercent, 1),
				BackgroundColor3 = props.color,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 200, 200)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.3),
						NumberSequenceKeypoint.new(1, 0),
					}),
					Rotation = 90,
				}),
			}),
		}),

		-- Value text
		valueText = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.18, 1),
			Position = UDim2.fromScale(0.82, 0),
			BackgroundTransparency = 1,
			Text = tostring(props.value),
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 1,
			}),
		}),
	})
end

-- Kart Detail Panel (modal overlay)
local function KartDetailPanel(props: {
	kart: karts.SharedKartInfo,
	isOwned: boolean,
	isEquipped: boolean,
	playerCash: number,
	playerWins: number,
	sessionTime: number, -- in minutes
	currentDay: number,
	onClose: () -> (),
	onSelect: () -> (),
	onBuy: () -> (),
})
	local kart = props.kart
	local rarityColors = RARITY_COLORS[kart.rarity] or RARITY_COLORS.common
	local unlockReq = UNLOCK_REQUIREMENTS[kart.id]
	local canAfford = props.playerCash >= kart.cashPrice

	-- Calculate progress for locked reward karts
	local progress = 0
	local progressText = ""
	if unlockReq and not props.isOwned then
		if unlockReq.type == "playtime" then
			progress = math.clamp(props.sessionTime / unlockReq.value, 0, 1)
			progressText = string.format("%d / %d min", math.floor(props.sessionTime), unlockReq.value)
		elseif unlockReq.type == "wins" then
			progress = math.clamp(props.playerWins / unlockReq.value, 0, 1)
			progressText = string.format("%d / %d wins", props.playerWins, unlockReq.value)
		elseif unlockReq.type == "daily" then
			progress = math.clamp(props.currentDay / unlockReq.value, 0, 1)
			progressText = string.format("Day %d / Day %d", props.currentDay, unlockReq.value)
		elseif unlockReq.type == "group" then
			progress = 0
			progressText = "Not joined"
		end
	end

	-- Determine action button
	local buttonText, buttonColor1, buttonColor2, onClick
	if props.isOwned then
		if props.isEquipped then
			buttonText = "✓ EQUIPPED"
			buttonColor1 = Color3.fromRGB(0, 160, 70)
			buttonColor2 = Color3.fromRGB(0, 200, 90)
			onClick = nil
		else
			buttonText = "🚗 SELECT THIS KART"
			buttonColor1 = Color3.fromRGB(0, 140, 200)
			buttonColor2 = Color3.fromRGB(0, 180, 255)
			onClick = props.onSelect
		end
	elseif kart.cashPrice > 0 then
		buttonText = "💰 BUY FOR " .. formatCash(kart.cashPrice)
		buttonColor1 = Color3.fromRGB(0, 140, 50)
		buttonColor2 = Color3.fromRGB(0, 180, 70)
		onClick = props.onBuy
	elseif kart.robuxPrice > 0 then
		buttonText = "⭐ BUY FOR R$ " .. kart.robuxPrice
		buttonColor1 = Color3.fromRGB(0, 140, 50)
		buttonColor2 = Color3.fromRGB(0, 180, 70)
		onClick = props.onBuy
	else
		buttonText = "🔒 LOCKED"
		buttonColor1 = Color3.fromRGB(50, 50, 50)
		buttonColor2 = Color3.fromRGB(70, 70, 70)
		onClick = nil
	end

	return React.createElement("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.5,
		ZIndex = 100,
	}, {
		-- Close on background click
		bgButton = React.createElement("TextButton", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			ZIndex = 100,
			[React.Event.Activated] = props.onClose,
		}),

		-- Detail panel (responsive sizing)
		panel = React.createElement("Frame", {
			Size = UDim2.fromScale(0.85, 0.75),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(40, 42, 48),
			ZIndex = 101,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.02, 8) }),
			React.createElement("UIStroke", { Thickness = 3, Color = rarityColors.stroke }),
			React.createElement("UISizeConstraint", {
				MinSize = Vector2.new(280, 350),
				MaxSize = Vector2.new(450, 520),
			}),
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 0.85,
				AspectType = Enum.AspectType.ScaleWithParentSize,
				DominantAxis = Enum.DominantAxis.Height,
			}),

			-- Stop click propagation
			blocker = React.createElement("TextButton", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Text = "",
				ZIndex = 101,
			}),

			-- Close button
			closeBtn = React.createElement(CloseButton, {
				onActivated = props.onClose,
			}),

			-- Rarity banner at top
			rarityBanner = React.createElement("Frame", {
				Size = UDim2.new(1, 0, 0.07, 0),
				BackgroundColor3 = rarityColors.color1,
				ZIndex = 102,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.02, 8) }),
				cornerFix = React.createElement("Frame", {
					Size = UDim2.new(1, 0, 0.5, 0),
					Position = UDim2.fromScale(0, 0.5),
					BackgroundColor3 = rarityColors.color1,
					BorderSizePixel = 0,
					ZIndex = 102,
				}),
				React.createElement("UIGradient", {
					Color = rarityColors.gradient or ColorSequence.new({
						ColorSequenceKeypoint.new(0, rarityColors.color1),
						ColorSequenceKeypoint.new(1, rarityColors.color2),
					}),
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(1, 0.9),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = string.upper(kart.rarity),
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBold,
					ZIndex = 103,
				}, {
					React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
				}),
			}),

			-- Kart image (larger)
			kartImage = React.createElement("ImageLabel", {
				Size = UDim2.fromScale(0.8, 0.36),
				Position = UDim2.fromScale(0.5, 0.09),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				Image = kart.image,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 102,
			}),

			-- Kart name
			kartName = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.07),
				Position = UDim2.fromScale(0.5, 0.46),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				Text = kart.name,
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 102,
			}, {
				React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
			}),

			-- Stats container
			statsContainer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.85, 0.11),
				Position = UDim2.fromScale(0.5, 0.54),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				ZIndex = 102,
			}, {
				React.createElement("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0.1, 0),
				}),

				speedBar = React.createElement(DetailStatBar, {
					label = "",
					value = kart.speed,
					maxValue = MAX_DISPLAY_SPEED,
					color = Color3.fromRGB(50, 200, 255),
					icon = "Speed",
				}),

				nitroBar = React.createElement(DetailStatBar, {
					label = "",
					value = kart.nitroSpeed,
					maxValue = MAX_DISPLAY_NITRO,
					color = Color3.fromRGB(0, 180, 255),
					icon = "Nitro",
				}),
			}),

			-- Unlock requirement (for locked reward karts)
			unlockInfo = unlockReq and not props.isOwned and React.createElement("Frame", {
				Size = UDim2.fromScale(0.85, 0.22),
				Position = UDim2.fromScale(0.5, 0.66),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Color3.fromRGB(30, 32, 38),
				ZIndex = 102,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),
				React.createElement("UIStroke", { Color = rarityColors.accent, Thickness = 2 }),

				-- "HOW TO UNLOCK" header
				header = React.createElement("TextLabel", {
					Size = UDim2.fromScale(1, 0.2),
					Position = UDim2.fromScale(0.5, 0.05),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundTransparency = 1,
					Text = "🔓 HOW TO UNLOCK",
					TextColor3 = rarityColors.accent,
					TextScaled = true,
					Font = Enum.Font.GothamBold,
					ZIndex = 103,
				}),

				-- Requirement description
				requirement = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.9, 0.18),
					Position = UDim2.fromScale(0.5, 0.27),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundTransparency = 1,
					Text = unlockReq.icon .. " " .. unlockReq.description,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamMedium,
					ZIndex = 103,
				}),

				-- Progress bar (for playtime/wins/daily)
				progressBar = unlockReq.type ~= "group" and React.createElement("Frame", {
					Size = UDim2.fromScale(0.85, 0.14),
					Position = UDim2.fromScale(0.5, 0.47),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundColor3 = Color3.fromRGB(20, 20, 25),
					ZIndex = 103,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),

					fill = React.createElement("Frame", {
						Size = UDim2.fromScale(progress, 1),
						BackgroundColor3 = rarityColors.accent,
					}, {
						React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
					}),

					progressLabel = React.createElement("TextLabel", {
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Text = progressText,
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.GothamBold,
						ZIndex = 104,
					}),
				}),

				-- "Go to" button
				goToButton = React.createElement("TextButton", {
					Size = UDim2.fromScale(0.7, 0.22),
					Position = UDim2.fromScale(0.5, 0.93),
					AnchorPoint = Vector2.new(0.5, 1),
					BackgroundColor3 = rarityColors.accent,
					Text = "",
					AutoButtonColor = false,
					ZIndex = 103,
					[React.Event.Activated] = function()
						playClick()
						net.client.closeVehicleSelection:Fire()
						if unlockReq.type == "group" then
							net.client.openGroupModal:Fire()
						elseif unlockReq.type == "daily" then
							net.client.openDailyRewards:Fire()
						elseif unlockReq.type == "playtime" then
							net.client.openTimedRewards:Fire()
						end
					end,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 200, 200)),
						}),
						Transparency = NumberSequence.new(0.1),
						Rotation = 90,
					}),
					React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.9, 0.8),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Text = unlockReq.type == "group" and "👥 JOIN GROUP"
							or unlockReq.type == "daily" and "📅 DAILY REWARDS"
							or unlockReq.type == "playtime" and "⏱️ PLAYTIME REWARDS"
							or "VIEW PROGRESS",
						TextColor3 = Color3.fromRGB(30, 30, 35),
						TextScaled = true,
						Font = Enum.Font.GothamBold,
						ZIndex = 104,
					}),
				}),
			}),

			-- Action button (anchored to bottom)
			actionButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(0.8, 0.1),
				Position = UDim2.fromScale(0.5, 0.96),
				AnchorPoint = Vector2.new(0.5, 1),
				BackgroundColor3 = Color3.new(1, 1, 1),
				Text = "",
				AutoButtonColor = false,
				ZIndex = 102,
				[React.Event.Activated] = onClick and function()
					playClick()
					onClick()
				end or nil,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, buttonColor1),
						ColorSequenceKeypoint.new(1, buttonColor2),
					}),
					Rotation = 90,
				}),
				React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.9, 0.8),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = buttonText,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					ZIndex = 103,
				}),
			}),
		}),
	})
end

-- Main component
local function KartSelectApp(props: {onExit: () -> ()})
	local currentKart, setCurrentKart = React.useState(
		globals.editorSafe('default', function()
			return ps.LocalPlayer:GetAttribute('current_kart') or 'default'
		end)
	)

	local playerCash, setPlayerCash = React.useState(
		globals.editorSafe(10000, function()
			local leaderstats = ps.LocalPlayer:FindFirstChild("leaderstats")
			return leaderstats and leaderstats:FindFirstChild("Cash") and leaderstats.Cash.Value or 0
		end)
	)

	local playerWins, setPlayerWins = React.useState(
		globals.editorSafe(5, function()
			local leaderstats = ps.LocalPlayer:FindFirstChild("leaderstats")
			return leaderstats and leaderstats:FindFirstChild("Wins") and leaderstats.Wins.Value or 0
		end)
	)

	local ownedKarts, setOwnedKarts = React.useState({ default = true })

	-- State for detail panel
	local detailKart, setDetailKart = React.useState(nil :: karts.SharedKartInfo?)

	-- Spawn cooldown to prevent spamming
	local isSpawning, setIsSpawning = React.useState(false)

	-- Session time (in minutes) for playtime progress
	local sessionTime, setSessionTime = React.useState(
		globals.editorSafe(30, function()
			return (ps.LocalPlayer:GetAttribute("SessionTime") or 0) / 60
		end)
	)

	-- Current daily reward streak day
	local currentDay, setCurrentDay = React.useState(
		globals.editorSafe(3, function()
			return ps.LocalPlayer:GetAttribute("daily_streak") or 1
		end)
	)

	React.useEffect(function()
		local maid = Trove.new()

		globals.editorSafe(nil, function()
			local player = ps.LocalPlayer

			maid:Add(Observers.observeAttribute(player, "current_kart", function(value)
				setCurrentKart(value or "default")
			end))

			local leaderstats = player:WaitForChild("leaderstats", 5)
			if leaderstats then
				local cashValue = leaderstats:FindFirstChild("Cash")
				if cashValue then
					maid:Add(cashValue.Changed:Connect(function(newVal)
						setPlayerCash(newVal)
					end))
					setPlayerCash(cashValue.Value)
				end

				local winsValue = leaderstats:FindFirstChild("Wins")
				if winsValue then
					maid:Add(winsValue.Changed:Connect(function(newVal)
						setPlayerWins(newVal)
					end))
					setPlayerWins(winsValue.Value)
				end
			end

			local function updateOwnedKarts()
				local owned = { default = true }
				for kartId, _ in pairs(karts) do
					if player:GetAttribute("unlocked_karts_" .. kartId) then
						owned[kartId] = true
					end
				end
				setOwnedKarts(owned)
			end

			updateOwnedKarts()

			maid:Add(player.AttributeChanged:Connect(function(attrName)
				if attrName:match("^unlocked_karts_") then
					updateOwnedKarts()
				elseif attrName == "SessionTime" then
					setSessionTime((player:GetAttribute("SessionTime") or 0) / 60)
				elseif attrName == "daily_streak" then
					setCurrentDay(player:GetAttribute("daily_streak") or 1)
				end
			end))
		end)

		return function()
			maid:Destroy()
		end
	end, {})

	-- Categorize and sort karts
	local ownedKartsList, cashKartsList, robuxKartsList, rewardKartsList = {}, {}, {}, {}

	for _, kart in pairs(karts) do
		if ownedKarts[kart.id] then
			table.insert(ownedKartsList, kart)
		elseif kart.cashPrice > 0 then
			table.insert(cashKartsList, kart)
		elseif kart.robuxPrice > 0 then
			table.insert(robuxKartsList, kart)
		else
			table.insert(rewardKartsList, kart)
		end
	end

	local rarityOrder = { common = 1, rare = 2, epic = 3, legendary = 4, rainbow = 5 }
	local function sortByRarity(a, b)
		return (rarityOrder[a.rarity] or 0) < (rarityOrder[b.rarity] or 0)
	end

	table.sort(ownedKartsList, sortByRarity)
	table.sort(cashKartsList, function(a, b) return a.cashPrice < b.cashPrice end)
	table.sort(robuxKartsList, function(a, b) return a.robuxPrice < b.robuxPrice end)
	table.sort(rewardKartsList, sortByRarity)

	local function selectKart(kartId: string)
		if isSpawning then return end
		setIsSpawning(true)
		globals.editorSafe(nil, function()
			net.pick_kart:FireServer(kartId)
			net.spawn_car:FireServer()
			net.client.closeVehicleSelection:Fire()
		end)
		-- Reset cooldown after delay (in case menu doesn't close)
		task.delay(2, function()
			setIsSpawning(false)
		end)
	end

	local function buyKart(kart: karts.SharedKartInfo)
		globals.editorSafe(nil, function()
			if kart.cashPrice > 0 then
				net.buy_kart:FireServer(kart.id)
			elseif kart.robuxPrice > 0 then
				local shopItem = shopConfig.getItem(kart.id)
				if shopItem then
					if shopItem.productType == "gamepass" then
						mps:PromptGamePassPurchase(ps.LocalPlayer, shopItem.productId)
					else
						mps:PromptProductPurchase(ps.LocalPlayer, shopItem.productId)
					end
				end
			end
		end)
	end

	-- Prompt to buy cash when player can't afford a kart
	local function promptBuyCash(neededAmount: number)
		globals.editorSafe(nil, function()
			-- Find the best cash pack for the amount needed
			local cashItem = nil
			if neededAmount <= 1000 then
				cashItem = shopConfig.getItem("cash_1000")
			elseif neededAmount <= 2500 then
				cashItem = shopConfig.getItem("cash_2500")
			elseif neededAmount <= 5000 then
				cashItem = shopConfig.getItem("cash_5000")
			elseif neededAmount <= 15000 then
				cashItem = shopConfig.getItem("cash_15000")
			else
				cashItem = shopConfig.getItem("cash_30000")
			end

			if cashItem then
				mps:PromptProductPurchase(ps.LocalPlayer, cashItem.productId)
			end
		end)
	end

	-- Render kart grid with UIGridLayout
	local function renderKartGrid(kartsList: {karts.SharedKartInfo}, layoutOrder: number)
		local gridChildren = {
			layout = React.createElement("UIGridLayout", {
				CellSize = UDim2.new(0.22, 0, 0, 140), -- 22% width, fixed 140px height for mobile compatibility
				CellPadding = UDim2.new(0.025, 0, 0, 12),
				SortOrder = Enum.SortOrder.LayoutOrder,
				FillDirection = Enum.FillDirection.Horizontal,
				FillDirectionMaxCells = 4,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Top,
			}),
		}

		for idx, kartItem in ipairs(kartsList) do
			gridChildren["card_" .. kartItem.id] = React.createElement(KartCard, {
				kart = kartItem,
				isOwned = ownedKarts[kartItem.id] == true,
				isEquipped = currentKart == kartItem.id,
				playerCash = playerCash,
				onSelect = function() selectKart(kartItem.id) end,
				onBuy = function() buyKart(kartItem) end,
				onCardClick = function() setDetailKart(kartItem) end,
				onNotEnoughMoney = function()
					local needed = kartItem.cashPrice - playerCash
					promptBuyCash(needed)
				end,
				LayoutOrder = idx,
			})
		end

		return React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			LayoutOrder = layoutOrder,
		}, gridChildren)
	end

	local selectedKartInfo = karts[currentKart] or karts.default

	return React.createElement(React.Fragment, nil, {
		-- Main panel
		mainPanel = React.createElement("Frame", {
			Size = UDim2.fromScale(0.7, 0.8),
			Position = UDim2.fromScale(0.5, 0.53),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(45, 48, 55),
			BorderSizePixel = 0,
			ClipsDescendants = true,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1.4,
				AspectType = Enum.AspectType.ScaleWithParentSize,
				DominantAxis = Enum.DominantAxis.Height,
			}),
			React.createElement("UICorner", { CornerRadius = UDim.new(0.02, 0) }),
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(0.006, 2),
				Color = Color3.new(0, 0, 0),
			}),

			-- Close button (diamond style at top right corner)
			closeBtn = React.createElement(CloseButton, {
				onActivated = props.onExit,
			}),

			-- Header bar (inside panel)
			header = React.createElement("Frame", {
				Size = UDim2.fromScale(1, 0.08),
				BackgroundColor3 = Color3.fromRGB(30, 32, 38),
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				cornerFix = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(30, 32, 38),
					BorderSizePixel = 0,
					ZIndex = 0,
				}),

				-- Car emoji
				icon = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.06, 0.8),
					Position = UDim2.fromScale(0.02, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					Text = "🏎️",
					TextScaled = true,
				}),

				-- Title
				title = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.35, 0.7),
					Position = UDim2.fromScale(0.09, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					Text = "CHOOSE YOUR RIDE",
					TextColor3 = Color3.new(1, 1, 1),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
				}),

				-- Wins badge (right side)
				winsBadge = React.createElement("Frame", {
					Size = UDim2.fromScale(0.12, 0.7),
					Position = UDim2.fromScale(0.55, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(255, 200, 50),
					ZIndex = 2,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 80)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 150, 30)),
						}),
						Rotation = 90,
					}),
					React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.9, 0.85),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Text = "🏆" .. tostring(playerWins),
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.GothamBold,
					}),
				}),

				-- Cash badge (right side)
				cashBadge = React.createElement("Frame", {
					Size = UDim2.fromScale(0.15, 0.7),
					Position = UDim2.fromScale(0.68, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(50, 180, 80),
					ZIndex = 2,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 220, 100)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 150, 60)),
						}),
						Rotation = 90,
					}),
					React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.9, 0.85),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Text = "💰" .. formatCash(playerCash),
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.GothamBold,
					}),
				}),
			}),

			-- Scrolling content (more space without bottom bar)
			content = React.createElement("ScrollingFrame", {
				Size = UDim2.fromScale(0.98, 0.9),
				Position = UDim2.fromScale(0.5, 0.09),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				ScrollBarThickness = 6,
				ScrollBarImageColor3 = Color3.fromRGB(80, 80, 90),
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.fromScale(0, 0),
				ScrollingDirection = Enum.ScrollingDirection.Y,
			}, {
				layout = React.createElement("UIListLayout", {
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0.015, 6),
				}),
				padding = React.createElement("UIPadding", {
					PaddingLeft = UDim.new(0, 12),
					PaddingRight = UDim.new(0, 12),
					PaddingTop = UDim.new(0, 10),
					PaddingBottom = UDim.new(0, 10),
				}),

				ownedHeader = #ownedKartsList > 0 and React.createElement(SectionHeader, {
					title = "🚗 YOUR KARTS",
					layoutOrder = 1,
				}),
				ownedGrid = #ownedKartsList > 0 and renderKartGrid(ownedKartsList, 2),

				cashHeader = #cashKartsList > 0 and React.createElement(SectionHeader, {
					title = "💵 BUY WITH CASH",
					layoutOrder = 3,
				}),
				cashGrid = #cashKartsList > 0 and renderKartGrid(cashKartsList, 4),

				robuxHeader = #robuxKartsList > 0 and React.createElement(SectionHeader, {
					title = "⭐ PREMIUM KARTS",
					layoutOrder = 5,
				}),
				robuxGrid = #robuxKartsList > 0 and renderKartGrid(robuxKartsList, 6),

				rewardHeader = #rewardKartsList > 0 and React.createElement(SectionHeader, {
					title = "🎁 UNLOCK THROUGH REWARDS",
					layoutOrder = 7,
				}),
				rewardGrid = #rewardKartsList > 0 and renderKartGrid(rewardKartsList, 8),
			}),
		}),

		-- Detail panel overlay (shown when a kart is selected)
		detailPanel = detailKart and React.createElement(KartDetailPanel, {
			kart = detailKart,
			isOwned = ownedKarts[detailKart.id] == true,
			isEquipped = currentKart == detailKart.id,
			playerCash = playerCash,
			playerWins = playerWins,
			sessionTime = sessionTime,
			currentDay = currentDay,
			onClose = function()
				setDetailKart(nil)
			end,
			onSelect = function()
				selectKart(detailKart.id)
				setDetailKart(nil)
			end,
			onBuy = function()
				buyKart(detailKart)
				setDetailKart(nil)
			end,
		}),
	})
end

return KartSelectApp
