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

-- Rarity colors with glow (snow/ice themed)
local RARITY_COLORS = {
	common = {
		-- Silver frost
		color1 = Color3.fromRGB(180, 195, 210),
		color2 = Color3.fromRGB(210, 220, 230),
		stroke = Color3.fromRGB(140, 160, 180),
		glow = Color3.fromRGB(220, 230, 240),
		accent = Color3.fromRGB(160, 175, 190),
	},
	rare = {
		-- Icy blue
		color1 = Color3.fromRGB(70, 140, 200),
		color2 = Color3.fromRGB(120, 180, 230),
		stroke = Color3.fromRGB(50, 110, 170),
		glow = Color3.fromRGB(150, 200, 255),
		accent = Color3.fromRGB(130, 190, 240),
	},
	epic = {
		-- Frosted violet/aurora
		color1 = Color3.fromRGB(130, 100, 200),
		color2 = Color3.fromRGB(180, 150, 230),
		stroke = Color3.fromRGB(100, 70, 170),
		glow = Color3.fromRGB(200, 180, 255),
		accent = Color3.fromRGB(170, 140, 220),
	},
	legendary = {
		-- Glacial gold / white gold
		color1 = Color3.fromRGB(200, 180, 120),
		color2 = Color3.fromRGB(240, 225, 170),
		stroke = Color3.fromRGB(170, 150, 90),
		glow = Color3.fromRGB(255, 245, 200),
		accent = Color3.fromRGB(230, 215, 150),
	},
	rainbow = {
		-- Aurora borealis (northern lights)
		color1 = Color3.fromRGB(100, 200, 180),
		color2 = Color3.fromRGB(150, 180, 220),
		stroke = Color3.fromRGB(80, 160, 200),
		glow = Color3.fromRGB(200, 240, 255),
		accent = Color3.fromRGB(180, 220, 240),
		gradient = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 220, 180)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(120, 200, 230)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 180, 240)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(180, 160, 220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 210, 200)),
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
	Airplane = {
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

-- Close button with hover effects (snow themed)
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

	-- Icy blue colors for snow theme
	local c1 = isHovered and Color3.fromRGB(80, 140, 190):Lerp(Color3.new(1, 1, 1), 0.2) or Color3.fromRGB(100, 160, 210)
	local c2 = isHovered and Color3.fromRGB(50, 100, 150):Lerp(Color3.new(1, 1, 1), 0.2) or Color3.fromRGB(60, 120, 170)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.08, 0.12),
		Position = UDim2.fromScale(1, 0.04),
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
				Color = Color3.fromRGB(50, 90, 130),
				Thickness = UDim.new(0.08, 1),
			}),
		}),
	})
end

-- Speed stat bar component (snow themed)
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
			TextColor3 = Color3.fromRGB(50, 90, 130),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(200, 220, 240),
				Thickness = 1,
			}),
		}),

		-- Bar background (frosted)
		barBg = React.createElement("Frame", {
			Size = UDim2.new(0.65, 0, 0.6, 0),
			Position = UDim2.new(0.15, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(100, 130, 160),
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(180, 200, 220),
				Thickness = 1,
			}),

			-- Bar fill
			fill = React.createElement("Frame", {
				Size = UDim2.fromScale(fillPercent, 1),
				BackgroundColor3 = props.color,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 230, 240)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.2),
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
			TextColor3 = Color3.fromRGB(50, 90, 130),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(200, 220, 240),
				Thickness = 1,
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
			-- Icy mint/teal for selected
			buttonText = "SELECTED"
			buttonColor1 = Color3.fromRGB(60, 160, 150)
			buttonColor2 = Color3.fromRGB(100, 200, 190)
			onClick = props.onSelect
		else
			-- Icy silver/blue for select
			buttonText = "SELECT"
			buttonColor1 = Color3.fromRGB(100, 140, 170)
			buttonColor2 = Color3.fromRGB(140, 175, 200)
			onClick = props.onSelect
		end
	elseif kart.cashPrice > 0 then
		-- Icy teal for cash buy
		buttonText = formatCash(kart.cashPrice)
		buttonColor1 = Color3.fromRGB(50, 150, 130)
		buttonColor2 = Color3.fromRGB(90, 190, 170)
		onClick = props.onBuy
	elseif kart.robuxPrice > 0 then
		-- Icy blue for robux buy
		buttonText = "R$ " .. kart.robuxPrice
		buttonColor1 = Color3.fromRGB(70, 130, 180)
		buttonColor2 = Color3.fromRGB(110, 170, 210)
		onClick = props.onBuy
	else
		-- Frosted gray for locked
		buttonText = "LOCKED"
		buttonColor1 = Color3.fromRGB(140, 155, 170)
		buttonColor2 = Color3.fromRGB(170, 185, 200)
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
			Color = props.isEquipped and Color3.fromRGB(150, 230, 255) or rarityColors.stroke,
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

			-- Speed stat (icy cyan)
			speedBar = React.createElement(StatBar, {
				label = "SPD",
				value = kart.speed,
				maxValue = MAX_DISPLAY_SPEED,
				color = Color3.fromRGB(100, 200, 220),
				icon = "S",
			}),

			-- Nitro stat (icy blue)
			nitroBar = React.createElement(StatBar, {
				label = "NIT",
				value = kart.nitroSpeed,
				maxValue = MAX_DISPLAY_NITRO,
				color = Color3.fromRGB(120, 180, 230),
				icon = "N",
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

-- Section header - scales with container like kart cards (snow themed)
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
			TextColor3 = Color3.fromRGB(40, 80, 130),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Color3.fromRGB(200, 230, 255),
				Thickness = UDim.new(0.1, 2),
			}),
		}),
	})
end

-- Large stat bar for detail panel (snow themed)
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
			TextColor3 = Color3.fromRGB(220, 235, 250),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(60, 100, 140),
				Thickness = 1,
			}),
		}),

		-- Bar background (frosted)
		barBg = React.createElement("Frame", {
			Size = UDim2.fromScale(0.5, 0.6),
			Position = UDim2.fromScale(0.3, 0.5),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(80, 110, 140),
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(150, 180, 210),
				Thickness = 1,
			}),

			fill = React.createElement("Frame", {
				Size = UDim2.fromScale(fillPercent, 1),
				BackgroundColor3 = props.color,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(1, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 235, 250)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0.2),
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
			TextColor3 = Color3.fromRGB(220, 235, 250),
			TextXAlignment = Enum.TextXAlignment.Right,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(60, 100, 140),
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

	-- Determine action button (snow themed)
	local buttonText, buttonColor1, buttonColor2, onClick
	if props.isOwned then
		if props.isEquipped then
			-- Icy teal for equipped
			buttonText = "✓ EQUIPPED"
			buttonColor1 = Color3.fromRGB(60, 160, 150)
			buttonColor2 = Color3.fromRGB(100, 200, 190)
			onClick = nil
		else
			-- Bright icy blue for select
			buttonText = "❄️ SELECT THIS SNOWMOBILE"
			buttonColor1 = Color3.fromRGB(80, 160, 220)
			buttonColor2 = Color3.fromRGB(120, 200, 255)
			onClick = props.onSelect
		end
	elseif kart.cashPrice > 0 then
		-- Frosted teal for cash buy
		buttonText = "💰 BUY FOR " .. formatCash(kart.cashPrice)
		buttonColor1 = Color3.fromRGB(50, 150, 130)
		buttonColor2 = Color3.fromRGB(90, 190, 170)
		onClick = props.onBuy
	elseif kart.robuxPrice > 0 then
		-- Aurora violet for robux buy
		buttonText = "⭐ BUY FOR R$ " .. kart.robuxPrice
		buttonColor1 = Color3.fromRGB(120, 100, 180)
		buttonColor2 = Color3.fromRGB(160, 140, 220)
		onClick = props.onBuy
	else
		-- Frosted gray/blue for locked
		buttonText = "🔒 LOCKED"
		buttonColor1 = Color3.fromRGB(80, 100, 120)
		buttonColor2 = Color3.fromRGB(110, 130, 150)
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

		-- Detail panel (responsive sizing, snow themed)
		panel = React.createElement("Frame", {
			Size = UDim2.fromScale(0.85, 0.75),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(60, 90, 120),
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
					label = "SPEED",
					value = kart.speed,
					maxValue = MAX_DISPLAY_SPEED,
					color = Color3.fromRGB(100, 200, 220),
					icon = "S",
				}),

				nitroBar = React.createElement(DetailStatBar, {
					label = "NITRO",
					value = kart.nitroSpeed,
					maxValue = MAX_DISPLAY_NITRO,
					color = Color3.fromRGB(120, 180, 230),
					icon = "N",
				}),
			}),

			-- Unlock requirement (for locked reward karts)
			unlockInfo = unlockReq and not props.isOwned and React.createElement("Frame", {
				Size = UDim2.fromScale(0.85, 0.22),
				Position = UDim2.fromScale(0.5, 0.66),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Color3.fromRGB(70, 100, 130),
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

				-- Progress bar (for playtime/wins/daily, frosted)
				progressBar = unlockReq.type ~= "group" and React.createElement("Frame", {
					Size = UDim2.fromScale(0.85, 0.14),
					Position = UDim2.fromScale(0.5, 0.47),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundColor3 = Color3.fromRGB(40, 60, 80),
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
		-- Main panel (snow themed)
		mainPanel = React.createElement("Frame", {
			Size = UDim2.fromScale(0.7, 0.8),
			Position = UDim2.fromScale(0.5, 0.53),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(180, 210, 235),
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
				Thickness = UDim.new(0.008, 3),
				Color = Color3.fromRGB(220, 240, 255),
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 235, 250)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(180, 210, 240)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 190, 225)),
				}),
				Rotation = 90,
			}),

			-- Close button (diamond style at top right corner)
			closeBtn = React.createElement(CloseButton, {
				onActivated = props.onExit,
			}),

			-- Header bar (snow/ice themed)
			header = React.createElement("Frame", {
				Size = UDim2.fromScale(1, 0.09),
				BackgroundColor3 = Color3.fromRGB(60, 120, 180),
				ZIndex = 5,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 160, 220)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 130, 190)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 100, 160)),
					}),
					Rotation = 90,
				}),
				cornerFix = React.createElement("Frame", {
					Size = UDim2.fromScale(1, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(40, 100, 160),
					BorderSizePixel = 0,
					ZIndex = 0,
				}),
				-- Shimmer highlight
				shimmer = React.createElement("Frame", {
					Size = UDim2.fromScale(0.95, 0.2),
					Position = UDim2.fromScale(0.5, 0.1),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BackgroundTransparency = 0.7,
					ZIndex = 6,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
				}),

				-- Snowflake icon
				icon = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.06, 0.75),
					Position = UDim2.fromScale(0.02, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					Text = "❄️",
					TextScaled = true,
					ZIndex = 7,
				}),

				-- Title
				title = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.42, 0.7),
					Position = UDim2.fromScale(0.09, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					Text = "CHOOSE YOUR SNOWMOBILE",
					TextColor3 = Color3.new(1, 1, 1),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					ZIndex = 7,
				}, {
					React.createElement("UIStroke", { Color = Color3.fromRGB(30, 60, 100), Thickness = 2 }),
				}),

				-- Wins badge (icy blue themed)
				winsBadge = React.createElement("Frame", {
					Size = UDim2.fromScale(0.12, 0.65),
					Position = UDim2.fromScale(0.55, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(80, 160, 220),
					ZIndex = 7,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement("UIStroke", { Color = Color3.fromRGB(200, 230, 255), Thickness = 2 }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(140, 200, 250)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 150, 210)),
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
						ZIndex = 8,
					}),
				}),

				-- Cash badge (icy green themed)
				cashBadge = React.createElement("Frame", {
					Size = UDim2.fromScale(0.15, 0.65),
					Position = UDim2.fromScale(0.68, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromRGB(60, 160, 140),
					ZIndex = 7,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.3, 0) }),
					React.createElement("UIStroke", { Color = Color3.fromRGB(180, 240, 230), Thickness = 2 }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 200, 180)),
							ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 140, 120)),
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
						ZIndex = 8,
					}),
				}),
			}),

			-- Scrolling content (snow themed scrollbar)
			content = React.createElement("ScrollingFrame", {
				Size = UDim2.fromScale(0.98, 0.89),
				Position = UDim2.fromScale(0.5, 0.1),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				ScrollBarThickness = 8,
				ScrollBarImageColor3 = Color3.fromRGB(100, 160, 210),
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
					title = "❄️ YOUR SNOWMOBILES",
					layoutOrder = 1,
				}),
				ownedGrid = #ownedKartsList > 0 and renderKartGrid(ownedKartsList, 2),

				cashHeader = #cashKartsList > 0 and React.createElement(SectionHeader, {
					title = "💵 BUY WITH CASH",
					layoutOrder = 3,
				}),
				cashGrid = #cashKartsList > 0 and renderKartGrid(cashKartsList, 4),

				robuxHeader = #robuxKartsList > 0 and React.createElement(SectionHeader, {
					title = "⭐ PREMIUM SNOWMOBILES",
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
