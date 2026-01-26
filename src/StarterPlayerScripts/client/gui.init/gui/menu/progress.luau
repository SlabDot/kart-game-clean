--[[
	Progress Bar - Shows player height progress with icons for all players

	Architecture:
	- Single Heartbeat tracks ALL players' heights (efficient)
	- Heights stored in state, passed down to icons
	- Player join/leave properly handled
]]

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local RunService = game:GetService('RunService')

local React = require(rs.dependencies.ReactLua.React)
local Trove = require(rs.dependencies.Trove)

local globals = require(rs.globals)
local img = require(rs.img)
local worldsConfig = require(rs.worlds)

local UIStrokeScale = require('../components/uistrokescale')
local StyledText = require('../components/styled-text')
local useMotion = require('../react-hooks/useMotion')

-- World configuration
local currentWorld = worldsConfig.getCurrentWorld()
local BASE_ALTITUDE = currentWorld and currentWorld.baseAltitude or 0
local MAX_ALTITUDE = currentWorld and currentWorld.maxAltitude or 4025
local HEIGHT_RANGE = MAX_ALTITUDE - BASE_ALTITUDE

-- Checkpoint positions per world
local CHECKPOINT_POSITIONS_BY_WORLD = {
	hill_climb = {
		[1] = 0.141,
		[2] = 0.241,
		[3] = 0.378,
		[4] = 0.444,
		[5] = 0.514,
		[6] = 0.724,
		[7] = 0.869,
	},
	spiral = {
		[1] = 0.115,
		[2] = 0.207,
		[3] = 0.260,
		[4] = 0.275,
		[5] = 0.419,
		[6] = 0.496,
		[7] = 0.627,
		[8] = 0.758,
	},
}

local currentWorldId = currentWorld and currentWorld.id or "spiral"
local CHECKPOINT_POSITIONS = CHECKPOINT_POSITIONS_BY_WORLD[currentWorldId] or CHECKPOINT_POSITIONS_BY_WORLD.spiral

-- ============================================================================
-- UTILITY FUNCTIONS
-- ============================================================================

local function formatNumber(num: number): string
	local formatted = tostring(num)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

local function getPlayerHeight(player: Player): number?
	local char = player.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	return hrp.Position.Y
end

local function calcRatio(height: number): number
	local adjustedHeight = height - BASE_ALTITUDE
	return math.clamp(adjustedHeight / HEIGHT_RANGE, 0, 1)
end

local function getDisplayHeight(rawHeight: number): number
	return math.max(0, rawHeight - BASE_ALTITUDE)
end

-- ============================================================================
-- CHECKPOINT MARKER
-- ============================================================================

local function CheckpointMarker(props: {position: number, num: number, passed: boolean})
	-- Passed checkpoints: grayed out and more transparent
	-- Upcoming checkpoints: full color and visible
	local imageColor = if props.passed then Color3.fromRGB(180, 180, 180) else Color3.fromRGB(255, 255, 255)
	local transparency = if props.passed then 0.4 else 0

	return React.createElement('ImageLabel', {
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Size = UDim2.fromScale(0.95, 0.95),
		AnchorPoint = Vector2.new(0.6, 0.5),
		Position = UDim2.fromScale(props.position, 0.5),
		BackgroundTransparency = 1,
		Image = img.checkpoint,
		ImageColor3 = imageColor,
		ImageTransparency = transparency,
		ZIndex = 5, -- Above the fill bar
	})
end

-- ============================================================================
-- TROPHY (optimized - updates 5x/sec instead of 60x/sec)
-- ============================================================================

local function Trophy()
	local rotation, rotationMotion = useMotion(0)
	local scale, scaleMotion = useMotion(1)

	React.useEffect(function()
		if globals.isEditor then return end

		local cycleTime = 0
		local CYCLE_DURATION = 8
		local running = true

		-- Use task.spawn with wait instead of Heartbeat (5x/sec instead of 60x/sec)
		task.spawn(function()
			while running do
				local dt = task.wait(0.2) -- 5 times per second
				cycleTime = (cycleTime + dt) % CYCLE_DURATION

				if cycleTime < 1 then
					scaleMotion:spring(1.15, { tension = 100, friction = 10 })
					rotationMotion:spring(0, { tension = 60, friction = 10 })
				elseif cycleTime < 6 then
					scaleMotion:spring(1.15, { tension = 100, friction = 10 })
					local wobble = math.sin((cycleTime - 1) * math.pi * 2) * 15
					rotationMotion:spring(wobble, { tension = 80, friction = 8 })
				else
					scaleMotion:spring(1, { tension = 100, friction = 10 })
					rotationMotion:spring(0, { tension = 60, friction = 10 })
				end
			end
		end)

		return function()
			running = false
		end
	end, {})

	return React.createElement('ImageLabel', {
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Size = scale:map(function(s) return UDim2.fromScale(1.3 * s, 1.3 * s) end),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 8, 0.5, 0), -- Slightly past end of bar
		BackgroundTransparency = 1,
		Image = img.trophy,
		Rotation = rotation,
		ZIndex = 1,
	})
end

-- ============================================================================
-- PLAYER ICON (memoized - only re-renders when ratio changes significantly)
-- ============================================================================

local PlayerIcon = React.memo(function(props: {
	player: Player,
	ratio: number,
	isLocal: boolean,
})
	local ratio, ratioMotion = useMotion(props.ratio)
	local prevRatio = React.useRef(props.ratio)
	local initialized = React.useRef(false)

	-- Animate when ratio changes
	React.useEffect(function()
		local newRatio = props.ratio
		local prev = prevRatio.current

		if not initialized.current then
			initialized.current = true
			prevRatio.current = newRatio
			ratioMotion:tween(newRatio, {
				time = 0.8,
				style = Enum.EasingStyle.Quart,
				direction = Enum.EasingDirection.Out,
			})
			return
		end

		prevRatio.current = newRatio

		if newRatio < prev - 0.005 then
			ratioMotion:spring(newRatio, {tension = 40, friction = 12})
		else
			ratioMotion:spring(newRatio, {tension = 100, friction = 20})
		end
	end, {props.ratio})

	-- Get player thumbnail (cached - only runs once per player)
	local image, setImage = React.useState("")
	React.useEffect(function()
		local userId = props.player.UserId
		local thumbType = Enum.ThumbnailType.HeadShot
		local thumbSize = Enum.ThumbnailSize.Size48x48 -- Smaller size = faster load

		task.spawn(function()
			local success, result = pcall(function()
				return ps:GetUserThumbnailAsync(userId, thumbType, thumbSize)
			end)
			if success then
				setImage(result)
			end
		end)
	end, {props.player})

	local size = if props.isLocal then 1 else 0.85

	return React.createElement('ImageLabel', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = ratio:map(function(r) return UDim2.fromScale(r, 0.5) end),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Size = UDim2.fromScale(size, size),
		BackgroundTransparency = 1,
		Image = image,
		ZIndex = if props.isLocal then 10 else 8, -- Above checkpoint flags (ZIndex 5)
	}, {
		React.createElement('UICorner', {
			CornerRadius = UDim.new(1)
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.12),
			Color = Color3.new(1, 1, 1)
		})
	})
end, function(prevProps, nextProps)
	-- Only re-render if ratio changed by more than 0.5% or player changed
	if prevProps.player ~= nextProps.player then return false end
	if prevProps.isLocal ~= nextProps.isLocal then return false end
	if math.abs(prevProps.ratio - nextProps.ratio) > 0.005 then return false end
	return true -- Skip re-render
end)

-- ============================================================================
-- MAIN PROGRESS APP
-- ============================================================================

local function ProgressApp()
	local localPlayer = ps.LocalPlayer

	-- Track all players and their heights
	local players, setPlayers = React.useState(function()
		return globals.editorSafe({localPlayer}, function()
			return ps:GetPlayers()
		end)
	end)

	-- Heights map: {[userId]: ratio}
	local heights, setHeights = React.useState({} :: {[number]: number})

	-- Local player display height (for text)
	local displayHeight, setDisplayHeight = React.useState(0)

	-- Progress bar fill ratio
	local fillRatio, fillRatioMotion = useMotion(0)
	local prevFillRatio = React.useRef(0)
	local initialized = React.useRef(false)

	-- Cache player list ref to avoid ps:GetPlayers() every update
	local cachedPlayers = React.useRef(players)
	React.useEffect(function()
		cachedPlayers.current = players
	end, {players})

	-- Cache last display height to avoid unnecessary setState
	local lastDisplayHeight = React.useRef(0)

	-- Main effect: track players and heights
	React.useEffect(function()
		if globals.isEditor then return end

		local maid = Trove.new()

		-- Handle player join
		maid:Add(ps.PlayerAdded:Connect(function(player)
			setPlayers(ps:GetPlayers())
		end))

		-- Handle player leave
		maid:Add(ps.PlayerRemoving:Connect(function(player)
			-- Remove from heights
			setHeights(function(prev)
				local new = table.clone(prev)
				new[player.UserId] = nil
				return new
			end)
			-- Update player list after a frame
			task.defer(function()
				setPlayers(ps:GetPlayers())
			end)
		end))

		-- Optimized: Use task.spawn loop instead of Heartbeat (less overhead)
		local running = true
		local UPDATE_INTERVAL = 0.15 -- 6.6x per second (was 10x)

		task.spawn(function()
			while running do
				task.wait(UPDATE_INTERVAL)

				local newHeights = {}
				local currentPlayers = cachedPlayers.current -- Use cached list

				for _, player in currentPlayers do
					local height = getPlayerHeight(player)
					if height then
						newHeights[player.UserId] = calcRatio(height)

						-- Update local player display (only if changed by more than 1 stud)
						if player == localPlayer then
							local displayH = math.round(getDisplayHeight(height))
							if math.abs(displayH - lastDisplayHeight.current) >= 1 then
								lastDisplayHeight.current = displayH
								setDisplayHeight(displayH)
							end

							local cratio = calcRatio(height)

							if not initialized.current then
								initialized.current = true
								prevFillRatio.current = cratio
								fillRatioMotion:tween(cratio, {
									time = 0.8,
									style = Enum.EasingStyle.Quart,
									direction = Enum.EasingDirection.Out,
								})
							else
								local prev = prevFillRatio.current
								prevFillRatio.current = cratio

								if cratio < prev - 0.005 then
									fillRatioMotion:spring(cratio, {tension = 40, friction = 12})
								else
									fillRatioMotion:spring(cratio, {tension = 100, friction = 20})
								end
							end
						end
					end
				end

				setHeights(newHeights)
			end
		end)

		return function()
			running = false
			maid:Destroy()
		end
	end, {})

	-- Build player icons
	local playerIcons = {}
	for _, player in players do
		local ratio = heights[player.UserId] or 0
		table.insert(playerIcons, React.createElement(PlayerIcon, {
			key = tostring(player.UserId),
			player = player,
			ratio = ratio,
			isLocal = player == localPlayer,
		}))
	end

	-- Build checkpoint markers
	local checkpoints = {}
	local localRatio = heights[localPlayer.UserId] or 0
	for i, pos in CHECKPOINT_POSITIONS do
		table.insert(checkpoints, React.createElement(CheckpointMarker, {
			key = "checkpoint_" .. i,
			position = pos,
			num = i,
			passed = localRatio >= pos,
		}))
	end

	return React.createElement('Frame', {
		Name = "ProgressBar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10), -- 10px from top, centered
		Size = UDim2.new(0.5, 0, 0, 32), -- 50% width, 32px height (fixed height)
		BackgroundTransparency = 1,
	}, {
		-- Aspect ratio constraint to maintain bar proportions
		AspectRatio = React.createElement('UIAspectRatioConstraint', {
			AspectRatio = 15, -- Wide bar (15:1 ratio)
			AspectType = Enum.AspectType.ScaleWithParentSize,
			DominantAxis = Enum.DominantAxis.Width,
		}),

		-- Size constraint for max/min size
		SizeConstraint = React.createElement('UISizeConstraint', {
			MinSize = Vector2.new(300, 20), -- Minimum 300px wide, 20px tall
			MaxSize = Vector2.new(800, 50), -- Maximum 800px wide, 50px tall
		}),

		-- Outer glow (frost effect)
		OuterGlow = React.createElement('Frame', {
			Size = UDim2.fromScale(1.02, 1.3),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromRGB(200, 230, 255),
			BackgroundTransparency = 0.8,
			BorderSizePixel = 0,
			ZIndex = 0,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(0.5),
			}),
		}),

		-- Background (frosted glass snow theme)
		Background = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(180, 210, 240),
			BackgroundTransparency = 0.25,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(0.5),
			}),
			React.createElement('UIStroke', {
				Thickness = 3,
				Color = Color3.fromRGB(220, 240, 255),
			}),
			React.createElement('UIGradient', {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(230, 245, 255)),
					ColorSequenceKeypoint.new(0.5, Color3.fromRGB(180, 210, 240)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 190, 230)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0.4),
					NumberSequenceKeypoint.new(1, 0.2),
				}),
				Rotation = 90,
			}),

			-- Fill bar (snow theme - icy blue with shimmer)
			Fill = React.createElement('Frame', {
				Size = fillRatio:map(function(r) return UDim2.fromScale(math.max(0.02, r), 1) end),
				BackgroundColor3 = Color3.fromRGB(100, 180, 230),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.5),
				}),
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 245, 255)),
						ColorSequenceKeypoint.new(0.3, Color3.fromRGB(150, 210, 250)),
						ColorSequenceKeypoint.new(0.7, Color3.fromRGB(100, 180, 240)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 150, 220)),
					}),
					Rotation = 90,
				}),
				-- Shimmer highlight
				React.createElement('Frame', {
					Size = UDim2.fromScale(1, 0.3),
					Position = UDim2.fromScale(0, 0.1),
					BackgroundColor3 = Color3.fromRGB(255, 255, 255),
					BackgroundTransparency = 0.6,
					BorderSizePixel = 0,
					ZIndex = 3,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(0.5),
					}),
				}),
			}),

			-- Frost sparkles on bar
			Sparkle1 = React.createElement('Frame', {
				Size = UDim2.fromScale(0.015, 0.4),
				Position = UDim2.fromScale(0.25, 0.3),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0.5,
				Rotation = 45,
				ZIndex = 4,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(1) }),
			}),
			Sparkle2 = React.createElement('Frame', {
				Size = UDim2.fromScale(0.012, 0.35),
				Position = UDim2.fromScale(0.6, 0.7),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(255, 255, 255),
				BackgroundTransparency = 0.6,
				Rotation = -30,
				ZIndex = 4,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(1) }),
			}),
		}),

		-- Height text
		HeightText = React.createElement(StyledText, {
			Size = UDim2.new(0, 120, 0, 24), -- Fixed size text
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 5), -- 5px below bar
			BackgroundTransparency = 1,
			Text = formatNumber(displayHeight) .. " studs",
			TextScaled = true,
			Thickness = UDim.new(0.25),
		}),

		-- Trophy
		TrophyIcon = React.createElement(Trophy),

		-- Checkpoints
		Checkpoints = React.createElement(React.Fragment, nil, checkpoints),

		-- Player icons
		Players = React.createElement(React.Fragment, nil, playerIcons),
	})
end

return ProgressApp
