--[[
	Snow Theme - Centralized winter/ice themed colors and styles
	Use this module for consistent theming across all UI components
]]

local SnowTheme = {}

-- =============================================================================
-- BASE COLORS
-- =============================================================================

SnowTheme.colors = {
	-- Icy Blues (primary theme colors)
	icyBlue = {
		light = Color3.fromRGB(120, 200, 255),
		medium = Color3.fromRGB(80, 160, 220),
		dark = Color3.fromRGB(50, 120, 180),
		darker = Color3.fromRGB(30, 80, 140),
	},

	-- Frosted colors (muted/cool versions)
	frosted = {
		green = Color3.fromRGB(50, 140, 100),
		greenLight = Color3.fromRGB(80, 180, 130),
		violet = Color3.fromRGB(100, 80, 160),
		violetLight = Color3.fromRGB(150, 130, 200),
		rose = Color3.fromRGB(140, 80, 100),
		roseLight = Color3.fromRGB(180, 120, 140),
		pink = Color3.fromRGB(140, 80, 160),
		pinkLight = Color3.fromRGB(180, 130, 200),
		gray = Color3.fromRGB(80, 100, 120),
		grayLight = Color3.fromRGB(110, 130, 150),
	},

	-- Glacial colors (golden/warm but cool)
	glacial = {
		gold = Color3.fromRGB(180, 160, 100),
		goldLight = Color3.fromRGB(220, 200, 140),
		amber = Color3.fromRGB(180, 130, 80),
		amberLight = Color3.fromRGB(220, 170, 120),
	},

	-- Icy Teal (for success/confirm states)
	icyTeal = {
		light = Color3.fromRGB(100, 200, 190),
		medium = Color3.fromRGB(60, 160, 150),
		dark = Color3.fromRGB(40, 120, 110),
	},

	-- Snow White variations
	snow = {
		pure = Color3.fromRGB(255, 255, 255),
		soft = Color3.fromRGB(240, 248, 255),
		offWhite = Color3.fromRGB(220, 235, 250),
		frosted = Color3.fromRGB(200, 220, 240),
	},

	-- Dark blues (for backgrounds)
	midnight = {
		light = Color3.fromRGB(50, 80, 120),
		medium = Color3.fromRGB(40, 65, 100),
		dark = Color3.fromRGB(30, 55, 90),
		darker = Color3.fromRGB(20, 40, 70),
	},
}

-- =============================================================================
-- GRADIENTS
-- =============================================================================

SnowTheme.gradients = {
	-- Aurora Borealis (northern lights) - for special/rainbow items
	aurora = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 220, 180)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(120, 200, 230)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(150, 180, 255)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(180, 150, 230)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 170, 255)),
	}),

	-- Panel background (dark icy blue)
	panelDark = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 80, 120)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 55, 90)),
	}),

	-- Panel background (light icy blue)
	panelLight = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 235, 250)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(180, 210, 240)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 190, 225)),
	}),

	-- Header bar
	header = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 160, 220)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 130, 190)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 100, 160)),
	}),

	-- Notification badge
	badge = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 140, 200)),
	}),

	-- Close button
	closeButton = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 180, 230)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 120, 170)),
	}),

	-- Icy teal button (for buy/confirm)
	icyTealButton = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 190, 170)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 150, 130)),
	}),

	-- Bright icy blue button (for claim/select)
	brightIcyButton = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(120, 200, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 170, 230)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(50, 140, 200)),
	}),

	-- Frosted violet button
	frostedVioletButton = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(160, 140, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 100, 180)),
	}),

	-- Disabled/locked button
	disabledButton = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(110, 130, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 100, 120)),
	}),
}

-- =============================================================================
-- STROKE COLORS
-- =============================================================================

SnowTheme.strokes = {
	light = Color3.fromRGB(200, 230, 255),
	medium = Color3.fromRGB(100, 160, 200),
	dark = Color3.fromRGB(40, 80, 120),
	panel = Color3.fromRGB(100, 160, 200),
	badge = Color3.fromRGB(200, 230, 255),
}

-- =============================================================================
-- RARITY COLORS (for items/karts/rewards)
-- =============================================================================

SnowTheme.rarity = {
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
	},
}

-- Add aurora gradient to rainbow rarity
SnowTheme.rarity.rainbow.gradient = SnowTheme.gradients.aurora

-- =============================================================================
-- BUTTON PRESETS
-- =============================================================================

SnowTheme.buttons = {
	-- Primary action (claim, select, confirm)
	primary = {
		color1 = Color3.fromRGB(80, 160, 220),
		color2 = Color3.fromRGB(120, 200, 255),
		stroke = Color3.fromRGB(200, 230, 255),
	},

	-- Secondary action (close, back)
	secondary = {
		color1 = Color3.fromRGB(60, 120, 170),
		color2 = Color3.fromRGB(120, 180, 230),
		stroke = Color3.fromRGB(200, 230, 255),
	},

	-- Success/equipped state
	success = {
		color1 = Color3.fromRGB(60, 160, 150),
		color2 = Color3.fromRGB(100, 200, 190),
		stroke = Color3.fromRGB(180, 240, 230),
	},

	-- Buy with cash
	buyCash = {
		color1 = Color3.fromRGB(50, 150, 130),
		color2 = Color3.fromRGB(90, 190, 170),
		stroke = Color3.fromRGB(180, 240, 230),
	},

	-- Buy with robux
	buyRobux = {
		color1 = Color3.fromRGB(120, 100, 180),
		color2 = Color3.fromRGB(160, 140, 220),
		stroke = Color3.fromRGB(200, 190, 255),
	},

	-- Disabled/locked
	disabled = {
		color1 = Color3.fromRGB(80, 100, 120),
		color2 = Color3.fromRGB(110, 130, 150),
		stroke = Color3.fromRGB(140, 160, 180),
	},

	-- Tab active
	tabActive = {
		color1 = Color3.fromRGB(100, 200, 255),
		color2 = Color3.fromRGB(0, 120, 215),
	},

	-- Tab inactive
	tabInactive = {
		color1 = Color3.fromRGB(90, 90, 90),
		color2 = Color3.fromRGB(60, 60, 60),
		color3 = Color3.fromRGB(35, 35, 35),
	},
}

-- =============================================================================
-- TEXT COLORS
-- =============================================================================

SnowTheme.text = {
	primary = Color3.new(1, 1, 1),
	secondary = Color3.fromRGB(200, 220, 240),
	accent = Color3.fromRGB(100, 220, 255),
	muted = Color3.fromRGB(150, 170, 190),
	dark = Color3.fromRGB(40, 80, 130),

	-- Flash/pulse colors
	flashClaim = Color3.fromRGB(100, 220, 255),
	flashTimer = Color3.fromRGB(200, 230, 255),
}

-- =============================================================================
-- PANEL PRESETS
-- =============================================================================

SnowTheme.panels = {
	-- Dark modal panel (like rewards, popups)
	dark = {
		background = Color3.fromRGB(50, 80, 120),
		gradient = SnowTheme.gradients.panelDark,
		stroke = Color3.fromRGB(100, 160, 200),
		strokeThickness = UDim.new(0.015, 2),
	},

	-- Light panel (like kart select)
	light = {
		background = Color3.fromRGB(180, 210, 235),
		gradient = SnowTheme.gradients.panelLight,
		stroke = Color3.fromRGB(220, 240, 255),
		strokeThickness = UDim.new(0.008, 3),
	},

	-- Card/item panel
	card = {
		background = Color3.fromRGB(50, 80, 110),
		stroke = Color3.fromRGB(80, 140, 180),
		strokeThickness = UDim.new(0.02, 2),
	},
}

-- =============================================================================
-- BAR/PROGRESS COLORS
-- =============================================================================

SnowTheme.bars = {
	-- Progress bar background
	background = Color3.fromRGB(40, 60, 80),
	backgroundLight = Color3.fromRGB(100, 130, 160),

	-- Speed bar fill
	speed = Color3.fromRGB(100, 200, 220),

	-- Nitro bar fill
	nitro = Color3.fromRGB(120, 180, 230),

	-- Generic progress fill
	progress = Color3.fromRGB(100, 200, 255),

	-- Stat bar stroke
	stroke = Color3.fromRGB(180, 200, 220),
}

-- =============================================================================
-- HELPER FUNCTIONS
-- =============================================================================

-- Darken a color (for hover states)
function SnowTheme.darken(color: Color3, amount: number?): Color3
	local amt = amount or 0.2
	return color:Lerp(Color3.new(0, 0, 0), amt)
end

-- Lighten a color (for hover states)
function SnowTheme.lighten(color: Color3, amount: number?): Color3
	local amt = amount or 0.2
	return color:Lerp(Color3.new(1, 1, 1), amt)
end

-- Create a simple two-color gradient
function SnowTheme.makeGradient(color1: Color3, color2: Color3): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, color1),
		ColorSequenceKeypoint.new(1, color2),
	})
end

-- Create a gradient from button preset
function SnowTheme.buttonGradient(preset: {color1: Color3, color2: Color3, color3: Color3?}): ColorSequence
	if preset.color3 then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, preset.color1),
			ColorSequenceKeypoint.new(0.7, preset.color2),
			ColorSequenceKeypoint.new(1, preset.color3),
		})
	else
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, preset.color1),
			ColorSequenceKeypoint.new(1, preset.color2),
		})
	end
end

-- Get rarity colors with fallback
function SnowTheme.getRarity(rarity: string): typeof(SnowTheme.rarity.common)
	return SnowTheme.rarity[rarity] or SnowTheme.rarity.common
end

return SnowTheme
