--[[
	Shop UI Component
	Features: VIP, Karts, Gamepasses, Money packs
	Uses pixel-based heights for proper scrolling
]]

-- TEMPORARILY DISABLED - using old shop
return function() return nil end

--[=[ DISABLED CODE BELOW

-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")

-- Shared modules
local shared = ReplicatedStorage.shared
local React = require(shared.dependencies.ReactLua.React)
local globals = require(shared.globals)
local img = require(shared.img)
local karts = require(shared.karts)
local shopConfig = require(shared.shopConfig)

-- Local modules
local useMotion = require(script.Parent.Parent:WaitForChild("react-hooks"):WaitForChild("useMotion"))

--------------------------------------------------------------------------------
-- HELPER FUNCTIONS
--------------------------------------------------------------------------------

local function playClick()
	local sound = SoundService:FindFirstChild("buttonclick")
	if sound and sound:IsA("Sound") then
		SoundService:PlayLocalSound(sound)
	end
end

local function formatCash(amount: number): string
	if amount >= 1000000 then
		return string.format("%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("%.1fK", amount / 1000)
	end
	return tostring(amount)
end

local function promptPurchase(item)
	globals.editorSafe(nil, function()
		if item.productType == "gamepass" then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, item.productId)
		else
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, item.productId)
		end
	end)
end

-- Hook to check if player owns a gamepass (always called - React rules)
local function useOwnsGamepass(gamepassId: number): boolean
	local owns, setOwns = React.useState(false)

	React.useEffect(function()
		if gamepassId == 0 then return end -- Skip for dummy ID

		globals.editorSafe(nil, function()
			local success, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(Players.LocalPlayer.UserId, gamepassId)
			end)
			if success then
				setOwns(result)
			end
		end)
	end, {gamepassId})

	return owns
end

--------------------------------------------------------------------------------
-- CONSTANTS
--------------------------------------------------------------------------------

local MONEY_IMAGES = {
	small = "rbxassetid://113569469731450",   -- $1,000
	medium = "rbxassetid://130386817159174",  -- $2,500
	large = "rbxassetid://139045358989072",   -- $5,000
	huge = "rbxassetid://125305894972077",    -- $15,000
	mega = "rbxassetid://129887135782605",    -- $30,000
}

local CROWN_IMAGE = "rbxassetid://139447606199686"

-- Row heights in pixels (required for AutomaticCanvasSize to work)
local ROW_HEIGHTS = {
	title = 40,
	vip = 140,
	karts = 160,
	gamepasses = 145,
	money = 145,
}

--------------------------------------------------------------------------------
-- CLOSE BUTTON (Red diamond with double outline)
--------------------------------------------------------------------------------

local function CloseButton(props: { onActivated: () -> () })
	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.08, 0.11),
		Position = UDim2.fromScale(0.98, 0.02),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 80, 80),
		Rotation = 45,
		Text = "",
		ZIndex = 100,
		[React.Event.Activated] = function()
			playClick()
			props.onActivated()
		end,
	}, {
		React.createElement("UIAspectRatioConstraint", { AspectRatio = 1 }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.18, 0) }),

		-- Outer stroke (dark red border)
		React.createElement("UIStroke", {
			Color = Color3.fromRGB(80, 30, 30),
			Thickness = 4,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		-- Gradient for main button
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 100, 100)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 50, 50)),
			}),
			Rotation = 90,
		}),

		-- Inner frame for double outline effect
		React.createElement("Frame", {
			Size = UDim2.new(1, -6, 1, -6),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(220, 60, 60),
			ZIndex = 101,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(255, 150, 150),
				Thickness = 2,
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 40, 40)),
				}),
				Rotation = 90,
			}),
		}),

		-- X text (rotated back to normal)
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.55, 0.55),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Rotation = -45,
			Text = "✕",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 102,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
		}),
	})
end

--------------------------------------------------------------------------------
-- SECTION TITLE (with gradient)
--------------------------------------------------------------------------------

local function SectionTitle(props: {
	text: string,
	layoutOrder: number,
	color1: Color3?,
	color2: Color3?,
})
	return React.createElement("Frame", {
		Size = UDim2.new(1, 0, 0, ROW_HEIGHTS.title),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder,
	}, {
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 4 }),
			props.color1 and React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, props.color1),
					ColorSequenceKeypoint.new(1, props.color2 or props.color1),
				}),
			}),
		}),
	})
end

--------------------------------------------------------------------------------
-- MONEY CARD (Green cards with hover animation)
--------------------------------------------------------------------------------

local function MoneyCard(props: {
	item: any,
	packName: string,
	cashAmount: string,
	moneyImage: string?,
})
	local price = props.item and props.item.price or 0
	local hovered, setHovered = React.useState(false)
	local scale, scaleMotion = useMotion(1)

	React.useEffect(function()
		if hovered then
			scaleMotion:spring(1.05, { tension = 300, friction = 20 })
		else
			scaleMotion:spring(1, { tension = 250, friction = 22 })
		end
	end, {hovered})

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.3, 1),
		BackgroundColor3 = Color3.fromRGB(140, 230, 50),
		AutoButtonColor = false,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			if props.item then promptPurchase(props.item) end
		end,
		[React.Event.MouseEnter] = function() setHovered(true) end,
		[React.Event.MouseLeave] = function() setHovered(false) end,
	}, {
		React.createElement("UIScale", { Scale = scale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),

		-- Outer stroke (dark green)
		React.createElement("UIStroke", {
			Color = Color3.fromRGB(80, 140, 30),
			Thickness = 4,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		-- Green gradient
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(180, 255, 80)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(140, 230, 50)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 200, 30)),
			}),
			Rotation = 90,
		}),

		-- Inner frame (double outline)
		React.createElement("Frame", {
			Size = UDim2.new(1, -8, 1, -8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(200, 255, 150),
				Thickness = 3,
				Transparency = 0.2,
			}),
		}),

		-- Pack name (top)
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.2),
			Position = UDim2.fromScale(0.5, 0.12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.packName,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 3,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(50, 100, 20),
				Thickness = 3,
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 200)),
					ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 255, 150)),
				}),
			}),
		}),

		-- Money image (center)
		React.createElement("ImageLabel", {
			Size = UDim2.new(0.55, 0, 0.7, 0),
			Position = UDim2.new(0.5, 0, 0.45, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.moneyImage or MONEY_IMAGES.small,
			ScaleType = Enum.ScaleType.Fit,
		}),

		-- Cash amount (yellow gradient)
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.15),
			Position = UDim2.fromScale(0.5, 0.72),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.cashAmount,
			TextColor3 = Color3.fromRGB(255, 230, 100),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIStroke", { Color = Color3.fromRGB(100, 80, 0), Thickness = 2 }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 150)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 200, 50)),
				}),
				Rotation = 90,
			}),
		}),

		-- Robux price
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.14),
			Position = UDim2.fromScale(0.5, 0.88),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "⊛ " .. tostring(price),
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2.5 }),
		}),
	})
end

--------------------------------------------------------------------------------
-- SHOP CARD (Karts, VIP, Gamepasses with hover effects)
-- Layout zones (for regular cards):
--   Icon:  top 50% of card
--   Title: 50-70%
--   Price: 70-95%
--------------------------------------------------------------------------------

local function ShopCard(props: {
	item: any,
	image: string?,
	title: string,
	subtitle: string?,
	color1: Color3,
	color2: Color3,
	wide: boolean?,
	badge: string?,
	badgeRed: boolean?,
	originalPriceText: string?,
	showCrown: boolean?,
	smallImage: boolean?,
})
	-- IMPORTANT: Always call hooks unconditionally (React rules)
	local isGamepass = props.item and props.item.productType == "gamepass"
	local gamepassId = isGamepass and props.item.productId or 0
	local ownsGamepass = useOwnsGamepass(gamepassId)
	local owns = isGamepass and ownsGamepass or false

	local price = props.item and props.item.price or 0
	local originalPrice = props.item and props.item.originalPrice

	local hovered, setHovered = React.useState(false)
	local scale, scaleMotion = useMotion(1)
	local darkOverlay, darkOverlayMotion = useMotion(1) -- 1 = transparent, 0.7 = 30% dark

	React.useEffect(function()
		if hovered then
			scaleMotion:spring(1.05, { tension = 300, friction = 20 })
			darkOverlayMotion:spring(0.7, { tension = 300, friction = 20 })
		else
			scaleMotion:spring(1, { tension = 250, friction = 22 })
			darkOverlayMotion:spring(1, { tension = 250, friction = 22 })
		end
	end, {hovered})

	--[[
		LAYOUT ZONES (consistent percentages):
		Regular cards:
		- Image: 5% to 50% (45% height, centered at 27.5%)
		- Title: 52% to 72% (20% height, centered at 62%)
		- Price: 75% to 95% (20% height, centered at 85%)

		Wide cards (VIP):
		- Image: left 30%
		- Content: right 70%
	]]

	return React.createElement("TextButton", {
		Size = props.wide and UDim2.fromScale(0.95, 1) or UDim2.fromScale(0.31, 1),
		BackgroundColor3 = props.color1,
		AutoButtonColor = false,
		Text = "",
		[React.Event.Activated] = function()
			playClick()
			if not owns and props.item then promptPurchase(props.item) end
		end,
		[React.Event.MouseEnter] = function() setHovered(true) end,
		[React.Event.MouseLeave] = function() setHovered(false) end,
	}, {
		React.createElement("UIScale", { Scale = scale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),

		-- Outer stroke (darker border)
		React.createElement("UIStroke", {
			Color = props.color1:Lerp(Color3.new(0, 0, 0), 0.5),
			Thickness = 4,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		-- Card gradient
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, props.color1),
				ColorSequenceKeypoint.new(0.5, props.color2),
				ColorSequenceKeypoint.new(1, props.color1:Lerp(Color3.new(0, 0, 0), 0.2)),
			}),
			Rotation = 45,
		}),

		-- VIP Background image (only for wide/VIP cards)
		props.wide and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "rbxassetid://139447606199686",
			ImageTransparency = 0.7,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.new(0, 100, 0, 100),
			ZIndex = 0,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),
		}),

		-- VIP Sparkle overlay (only for wide/VIP cards)
		props.wide and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.4, 0.8),
			Position = UDim2.fromScale(0.75, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "rbxassetid://91015826923312",
			ImageTransparency = 0.2,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 4,
		}),

		-- Dark overlay for hover effect (karts only, not gamepasses)
		not props.smallImage and React.createElement("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = darkOverlay,
			ZIndex = 1,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),
		}),

		-- Inner frame (double outline - lighter)
		React.createElement("Frame", {
			Size = UDim2.new(1, -8, 1, -8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.06, 0) }),
			React.createElement("UIStroke", {
				Color = props.color1:Lerp(Color3.new(1, 1, 1), 0.4),
				Thickness = 3,
				Transparency = 0.2,
			}),
		}),

		-- Highlighter glow behind karts (not for wide/VIP cards)
		not props.wide and props.image and React.createElement("ImageLabel", {
			Size = UDim2.new(1, 0, 0.9, 0),
			Position = UDim2.new(0.5, 0, 0.4, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "rbxassetid://70546872802786",
			ImageTransparency = 0.3,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 2,
		}),

		-- IMAGE ZONE (big for karts, left side for VIP)
		props.image and React.createElement("ImageLabel", {
			Size = props.wide and UDim2.new(0.3, 0, 1.5, 0) or UDim2.new(0.85, 0, 0.8, 0),
			Position = props.wide and UDim2.fromScale(0.16, 0.5) or UDim2.new(0.5, 0, 0.4, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = props.image,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 3,
		}),

		-- TITLE ZONE (52-72% for regular, right side for wide)
		React.createElement("TextLabel", {
			Size = props.wide and UDim2.fromScale(0.5, 0.25) or UDim2.fromScale(0.9, 0.18),
			Position = props.wide and UDim2.fromScale(0.58, 0.28) or UDim2.fromScale(0.5, 0.6),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement("UIStroke", {
				Color = props.color1:Lerp(Color3.new(0, 0, 0), 0.6),
				Thickness = 3,
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, props.color1:Lerp(Color3.new(1, 1, 1), 0.5)),
					ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, props.color2:Lerp(Color3.new(1, 1, 1), 0.5)),
				}),
			}),
		}),

		-- SUBTITLE ZONE (only for VIP/wide cards)
		props.subtitle and React.createElement("TextLabel", {
			Size = props.wide and UDim2.fromScale(0.5, 0.12) or UDim2.fromScale(0.9, 0.1),
			Position = props.wide and UDim2.fromScale(0.58, 0.48) or UDim2.fromScale(0.5, 0.72),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.subtitle,
			TextColor3 = Color3.fromRGB(255, 255, 200),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 5,
		}),

		-- PRICE ZONE (75-95% for regular, bottom right for wide)
		React.createElement("TextLabel", {
			Size = props.wide and UDim2.fromScale(0.25, 0.2) or UDim2.fromScale(0.9, 0.18),
			Position = props.wide and UDim2.fromScale(0.58, 0.72) or UDim2.fromScale(0.5, 0.84),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = owns and "✓ OWNED" or ("⊛ " .. tostring(price)),
			TextColor3 = owns and Color3.fromRGB(150, 255, 150) or Color3.fromRGB(130, 255, 130),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 5,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2.5 }),
		}),

		-- Badge (LIMITED, SALE, etc.)
		props.badge and React.createElement("Frame", {
			Size = props.badgeRed and UDim2.fromScale(0.35, 0.22) or UDim2.fromScale(0.3, 0.2),
			Position = UDim2.fromScale(0.85, 0.15),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = props.badgeRed and Color3.fromRGB(255, 60, 60) or Color3.fromRGB(255, 200, 50),
			Rotation = props.badgeRed and 12 or -8,
			ZIndex = 10,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.25, 0) }),
			React.createElement("UIStroke", {
				Color = props.badgeRed and Color3.fromRGB(150, 30, 30) or Color3.fromRGB(180, 120, 0),
				Thickness = 3,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			React.createElement("UIGradient", {
				Color = props.badgeRed and ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 100, 100)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 40, 40)),
				}) or ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 230, 100)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 180, 0)),
				}),
				Rotation = 90,
			}),
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = props.badge,
				TextColor3 = props.badgeRed and Color3.new(1, 1, 1) or Color3.fromRGB(100, 50, 0),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 11,
			}, {
				React.createElement("UIStroke", {
					Color = props.badgeRed and Color3.new(0, 0, 0) or Color3.fromRGB(255, 220, 150),
					Thickness = props.badgeRed and 2 or 1,
				}),
			}),
		}),

		-- Original price strikethrough (for sales)
		props.originalPriceText and not owns and React.createElement("TextLabel", {
			Size = props.wide and UDim2.fromScale(0.15, 0.1) or UDim2.fromScale(0.5, 0.1),
			Position = props.wide and UDim2.fromScale(0.58, 0.88) or UDim2.fromScale(0.5, 0.94),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.originalPriceText,
			TextColor3 = Color3.fromRGB(200, 200, 200),
			TextScaled = true,
			Font = Enum.Font.Gotham,
			ZIndex = 5,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1 }),
			-- Strikethrough line
			React.createElement("Frame", {
				Size = UDim2.new(1, 0, 0, 2),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(255, 80, 80),
				BorderSizePixel = 0,
			}),
		}),

		-- Sparkle decorations
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.15, 0.15),
			Position = UDim2.fromScale(0.1, 0.1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "✦",
			TextColor3 = Color3.new(1, 1, 1),
			TextTransparency = 0.3,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 5,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.1, 0.1),
			Position = UDim2.fromScale(0.92, 0.85),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "✦",
			TextColor3 = Color3.new(1, 1, 1),
			TextTransparency = 0.5,
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 5,
		}),

		-- Crown icon for VIP
		props.showCrown and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.12, 0.35),
			Position = UDim2.fromScale(0.05, 0.18),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = CROWN_IMAGE,
			ScaleType = Enum.ScaleType.Fit,
			Rotation = -15,
			ZIndex = 15,
		}),
	})
end

--------------------------------------------------------------------------------
-- CARD ROW (Container with pixel height for proper scrolling)
--------------------------------------------------------------------------------

local function CardRow(props: { height: number, layoutOrder: number, children: any })
	return React.createElement("Frame", {
		Size = UDim2.new(1, 0, 0, props.height),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder,
	}, {
		React.createElement("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0.02, 0),
		}),
		props.children,
	})
end

--------------------------------------------------------------------------------
-- MAIN SHOP APP
--------------------------------------------------------------------------------

local function ShopApp(props: { onExit: () -> () })
	-- Player cash state
	local playerCash, setPlayerCash = React.useState(
		globals.editorSafe(10000, function()
			local leaderstats = Players.LocalPlayer:FindFirstChild("leaderstats")
			return leaderstats and leaderstats:FindFirstChild("Cash") and leaderstats.Cash.Value or 0
		end)
	)

	-- Listen to cash changes
	React.useEffect(function()
		local connection
		globals.editorSafe(nil, function()
			local leaderstats = Players.LocalPlayer:WaitForChild("leaderstats", 5)
			if leaderstats then
				local cash = leaderstats:FindFirstChild("Cash")
				if cash then
					connection = cash.Changed:Connect(function(value)
						setPlayerCash(value)
					end)
					setPlayerCash(cash.Value)
				end
			end
		end)
		return function()
			if connection then connection:Disconnect() end
		end
	end, {})

	-- Get shop items
	local vipItem = shopConfig.getItem("vip")
	local BrainRot67Item = shopConfig.getItem("BrainRot67")
	local NewYearRocketItem = shopConfig.getItem("NewYearRocket")
	local doubleCashItem = shopConfig.getItem("double_cash")
	local doubleWinsItem = shopConfig.getItem("double_wins")
	local nitroItem = shopConfig.getItem("nitro")
	local cash1000 = shopConfig.getItem("cash_1000")
	local cash2500 = shopConfig.getItem("cash_2500")
	local cash5000 = shopConfig.getItem("cash_5000")
	local cash15000 = shopConfig.getItem("cash_15000")
	local cash30000 = shopConfig.getItem("cash_30000")

	return React.createElement("Frame", {
		Size = UDim2.fromScale(0.7, 0.8),
		Position = UDim2.fromScale(0.5, 0.53),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1.4,
			DominantAxis = Enum.DominantAxis.Height,
		}),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.03, 0) }),

		-- Outer stroke (black)
		React.createElement("UIStroke", {
			Color = Color3.new(0, 0, 0),
			Thickness = 5,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		-- Dark gray gradient background
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 60, 60)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 40, 40)),
			}),
			Rotation = -90,
		}),

		-- Inner border (double outline)
		React.createElement("Frame", {
			Size = UDim2.new(1, -8, 1, -8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.025, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(90, 90, 90),
				Thickness = 3,
				Transparency = 0.3,
			}),
		}),

		-- Close button
		React.createElement(CloseButton, { onActivated = props.onExit }),

		-- Shop icon image
		React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.08, 0.12),
			Position = UDim2.fromScale(0.02, 0.01),
			BackgroundTransparency = 1,
			Image = "rbxassetid://95336000445321",
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 50,
		}),

		-- Shop title text
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.25, 0.1),
			Position = UDim2.fromScale(0.1, 0.02),
			BackgroundTransparency = 1,
			Text = "Shop!",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Enum.Font.FredokaOne,
			ZIndex = 50,
		}, {
			React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 4 }),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 230, 150)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 200, 100)),
				}),
			}),
		}),

		-- Cash display (top right, left of close button)
		React.createElement("Frame", {
			Size = UDim2.fromScale(0.18, 0.07),
			Position = UDim2.fromScale(0.78, 0.045),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(100, 200, 80),
			ZIndex = 50,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
			React.createElement("UIStroke", {
				Color = Color3.fromRGB(50, 120, 40),
				Thickness = 4,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 240, 110)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 180, 60)),
				}),
				Rotation = 90,
			}),
			-- Inner glow
			React.createElement("Frame", {
				Size = UDim2.new(1, -6, 1, -6),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.35, 0) }),
				React.createElement("UIStroke", {
					Color = Color3.fromRGB(200, 255, 180),
					Thickness = 2,
					Transparency = 0.4,
				}),
			}),
			-- Cash text
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = "💵 " .. formatCash(playerCash),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }),
			}),
		}),

		-- Scrolling content
		React.createElement("ScrollingFrame", {
			Size = UDim2.fromScale(0.96, 0.88),
			Position = UDim2.fromScale(0.5, 0.1),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			ScrollBarThickness = 6,
			ScrollBarImageColor3 = Color3.fromRGB(150, 150, 160),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			CanvasSize = UDim2.fromScale(0, 0),
			ScrollingDirection = Enum.ScrollingDirection.Y,
		}, {
			React.createElement("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 15),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
			}),
			React.createElement("UIPadding", {
				PaddingTop = UDim.new(0, 10),
				PaddingBottom = UDim.new(0, 20),
			}),

			-- ==================== VIP SECTION ====================
			React.createElement(SectionTitle, {
				text = "⭐ VIP PASS ⭐",
				layoutOrder = 1,
				color1 = Color3.fromRGB(255, 220, 100),
				color2 = Color3.fromRGB(255, 180, 50),
			}),
			React.createElement(CardRow, { height = ROW_HEIGHTS.vip, layoutOrder = 2 }, {
				React.createElement(ShopCard, {
					item = vipItem,
					image = karts.gold_race_car and karts.gold_race_car.image,
					title = "VIP PASS",
					subtitle = "25% more cash • VIP chat tag • Special kart",
					color1 = Color3.fromRGB(255, 180, 60),
					color2 = Color3.fromRGB(255, 120, 180),
					wide = true,
					badge = "75% SALE",
					badgeRed = true,
					originalPriceText = "⊛ 999",
					showCrown = true,
				}),
			}),

			-- ==================== KARTS SECTION ====================
			React.createElement(SectionTitle, {
				text = "🏎️ KARTS",
				layoutOrder = 3,
				color1 = Color3.fromRGB(150, 200, 255),
				color2 = Color3.fromRGB(100, 150, 255),
			}),
			React.createElement(CardRow, { height = ROW_HEIGHTS.karts, layoutOrder = 4 }, {
				React.createElement(ShopCard, {
					item = BrainRot67Item,
					image = karts.BrainRot67 and karts.BrainRot67.image,
					title = "BrainRot67 Kart",
					color1 = Color3.fromRGB(200, 80, 255),
					color2 = Color3.fromRGB(100, 50, 180),
				}),
				React.createElement(ShopCard, {
					item = NewYearRocketItem,
					image = karts.NewYearRocket and karts.NewYearRocket.image,
					title = "NewYearRocket Kart",
					color1 = Color3.fromRGB(80, 220, 255),
					color2 = Color3.fromRGB(40, 120, 200),
					badge = "LIMITED",
				}),
			}),

			-- ==================== GAMEPASSES SECTION ====================
			React.createElement(SectionTitle, {
				text = "🎮 GAMEPASSES",
				layoutOrder = 5,
				color1 = Color3.fromRGB(255, 150, 200),
				color2 = Color3.fromRGB(200, 100, 255),
			}),
			React.createElement(CardRow, { height = ROW_HEIGHTS.gamepasses, layoutOrder = 6 }, {
				React.createElement(ShopCard, {
					item = doubleCashItem,
					image = "rbxassetid://72742406209557",
					title = "2x Cash",
					color1 = Color3.fromRGB(100, 220, 100),
					color2 = Color3.fromRGB(50, 150, 80),
				}),
				React.createElement(ShopCard, {
					item = doubleWinsItem,
					image = "rbxassetid://127269050748782",
					title = "2x Wins",
					color1 = Color3.fromRGB(255, 100, 200),
					color2 = Color3.fromRGB(180, 50, 150),
				}),
				React.createElement(ShopCard, {
					item = nitroItem,
					image = "rbxassetid://101188923097575",
					title = "Infinite Nitro",
					color1 = Color3.fromRGB(255, 160, 60),
					color2 = Color3.fromRGB(220, 100, 40),
				}),
			}),

			-- ==================== MONEY SECTION ====================
			React.createElement(SectionTitle, {
				text = "💵 MONEY",
				layoutOrder = 7,
				color1 = Color3.fromRGB(150, 255, 100),
				color2 = Color3.fromRGB(100, 200, 50),
			}),
			-- First row: Small, Medium, Large
			React.createElement(CardRow, { height = ROW_HEIGHTS.money, layoutOrder = 8 }, {
				React.createElement(MoneyCard, {
					item = cash1000,
					packName = "Small pack",
					cashAmount = "1,000",
					moneyImage = MONEY_IMAGES.small,
				}),
				React.createElement(MoneyCard, {
					item = cash2500,
					packName = "Medium pack",
					cashAmount = "2,500",
					moneyImage = MONEY_IMAGES.medium,
				}),
				React.createElement(MoneyCard, {
					item = cash5000,
					packName = "Large pack",
					cashAmount = "5,000",
					moneyImage = MONEY_IMAGES.large,
				}),
			}),
			-- Second row: Huge, Mega
			React.createElement(CardRow, { height = ROW_HEIGHTS.money, layoutOrder = 9 }, {
				React.createElement(MoneyCard, {
					item = cash15000,
					packName = "Huge pack",
					cashAmount = "15,000",
					moneyImage = MONEY_IMAGES.huge,
				}),
				React.createElement(MoneyCard, {
					item = cash30000,
					packName = "Mega pack",
					cashAmount = "30,000",
					moneyImage = MONEY_IMAGES.mega,
				}),
			}),
		}),
	})
end

return ShopApp

--]=] -- END DISABLED CODE
