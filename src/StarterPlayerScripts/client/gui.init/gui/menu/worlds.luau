local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local RunService = game:GetService('RunService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local worldsConfig = require(rs.worlds)

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')
local SnowTheme = require('../components/snowTheme')

-- Check if this is the current world
local currentWorld = worldsConfig.getCurrentWorld()
local player = ps.LocalPlayer

-- Check if a world is unlocked
local function isWorldUnlocked(worldId: string): boolean
	-- Hill climb is always unlocked
	if worldId == "hill_climb" then return true end
	-- Check attribute set by server
	return player:GetAttribute("unlocked_worlds_" .. worldId) == true
end

-- Check if a world is newly unlocked (for shiny effect)
local function isWorldNewlyUnlocked(worldId: string): boolean
	local newWorldId = player:GetAttribute("new_world_unlocked")
	return newWorldId == worldId
end

-- Get the previous world name (for "Win X to unlock" message)
local function getPreviousWorldName(worldId: string): string?
	local worldsList = worldsConfig.getWorldsList()
	for i, world in ipairs(worldsList) do
		if world.id == worldId and i > 1 then
			return worldsList[i - 1].name
		end
	end
	return nil
end

-- Animated shiny glow component for newly unlocked worlds (aurora themed)
local function ShinyGlow(props: {})
	local glowRef = React.useRef(nil) :: {current: UIStroke?}
	local shimmerRef = React.useRef(nil) :: {current: Frame?}

	-- Aurora colors for cycling
	local auroraColors = {
		Color3.fromRGB(100, 220, 180),  -- Teal
		Color3.fromRGB(120, 200, 230),  -- Cyan
		Color3.fromRGB(150, 180, 255),  -- Light blue
		Color3.fromRGB(180, 150, 230),  -- Violet
		Color3.fromRGB(200, 170, 255),  -- Light purple
	}

	React.useEffect(function()
		-- Animate the glow pulsing
		local connection
		local startTime = tick()

		connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime

			-- Pulse the glow thickness
			if glowRef.current then
				local pulse = math.sin(elapsed * 3) * 0.5 + 0.5 -- 0 to 1
				glowRef.current.Thickness = 4 + pulse * 4 -- 4 to 8

				-- Cycle through aurora colors
				local colorIndex = math.floor((elapsed * 0.5) % #auroraColors) + 1
				local nextIndex = (colorIndex % #auroraColors) + 1
				local t = ((elapsed * 0.5) % 1)
				local color = auroraColors[colorIndex]:Lerp(auroraColors[nextIndex], t)
				glowRef.current.Color = color
			end

			-- Animate shimmer position
			if shimmerRef.current then
				local shimmerPos = (elapsed * 0.3) % 1.4 - 0.2
				shimmerRef.current.Position = UDim2.new(shimmerPos, 0, 0, 0)
			end
		end)

		return function()
			if connection then
				connection:Disconnect()
			end
		end
	end, {})

	return React.createElement(React.Fragment, {}, {
		-- Animated glowing stroke (aurora themed)
		glow = React.createElement('UIStroke', {
			ref = glowRef,
			Color = SnowTheme.colors.icyBlue.light,
			Thickness = 6,
			Transparency = 0.2,
		}),

		-- Shimmer overlay
		shimmerContainer = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 10,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(.15)
			}),
			shimmer = React.createElement('Frame', {
				ref = shimmerRef,
				Size = UDim2.new(0.3, 0, 1, 0),
				Position = UDim2.new(-0.2, 0, 0, 0),
				BackgroundTransparency = 1,
				ZIndex = 11,
			}, {
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, SnowTheme.colors.snow.soft),
						ColorSequenceKeypoint.new(0.5, SnowTheme.colors.snow.soft),
						ColorSequenceKeypoint.new(1, SnowTheme.colors.snow.soft),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.4, 0.7),
						NumberSequenceKeypoint.new(0.5, 0.5),
						NumberSequenceKeypoint.new(0.6, 0.7),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Rotation = 15,
				}),
				React.createElement('Frame', {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = SnowTheme.colors.snow.soft,
				}),
			}),
		}),
	})
end

function World(props: {worldId: string, name: string, image: string?, isCurrent: boolean?, isNewlyUnlocked: boolean?, layoutOrder: number?})
	local isCurrent = props.isCurrent or false
	local isUnlocked = isWorldUnlocked(props.worldId)
	local isLocked = not isUnlocked
	local isNew = props.isNewlyUnlocked or false

	return React.createElement('Frame', {
		Size = UDim2.fromScale(1, .32),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder or 0,
	}, {
		React.createElement('ImageLabel', {
			Size = UDim2.fromScale(.9, .9),
			Position = UDim2.fromScale(.5, .5),
			AnchorPoint = Vector2.new(.5, .5),
			Image = props.image or 'rbxassetid://1834016689',
			ImageColor3 = isLocked and Color3.new(0.4, 0.4, 0.4) or Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
		}, {
			-- Use shiny glow for newly unlocked, otherwise normal stroke (snow themed)
			isNew and React.createElement(ShinyGlow) or React.createElement(UIStrokeScale, {
				Thickness = UDim.new(.2),
				Color = isCurrent and SnowTheme.colors.icyTeal.medium or SnowTheme.strokes.dark
			}),
			React.createElement('UICorner', {
				CornerRadius = UDim.new(.15)
			}),

			-- Dark overlay for locked worlds (icy tint)
			isLocked and React.createElement('Frame', {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = SnowTheme.colors.midnight.darker,
				BackgroundTransparency = 0.4,
				ZIndex = 2,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(.15)
				}),
			}) or nil,

			React.createElement('Frame', {
				Size = UDim2.fromScale(.965, .91),
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement(UIStrokeScale, {
					Thickness = UDim.new(.27),
					Color = SnowTheme.strokes.dark,
					Transparency = .7
				}),
				React.createElement('UICorner', {
					CornerRadius = UDim.new(.12)
				}),
			}),

			title = React.createElement(StyledText, {
				Text = props.name or 'World',
				Size = UDim2.fromScale(.4, .33),
				Position = UDim2.fromScale(.06, .1),
				Thickness = UDim.new(.4),
				ZIndex = 4,
			}),

			-- "NEW!" badge for newly unlocked worlds (aurora themed)
			newBadge = isNew and React.createElement('Frame', {
				Size = UDim2.fromScale(.18, .13),
				Position = UDim2.fromScale(.95, .05),
				AnchorPoint = Vector2.new(1, 0),
				BackgroundTransparency = 1,
				ZIndex = 15,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.icyBlue.light,
					color2 = SnowTheme.colors.icyBlue.medium,
					cornerRadius = UDim.new(.3),
					innerCornerRadius = UDim.new(.25),
					innerScale = .88,
					thickness = UDim.new(.5),
				}, {
					React.createElement(StyledText, {
						Text = 'NEW!',
						Size = UDim2.fromScale(.9, .85),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(.6),
					}),
				}),
			}) or nil,

			-- Current world indicator (icy teal themed)
			hereBadge = (isCurrent and not isNew) and React.createElement('Frame', {
				Size = UDim2.fromScale(.25, .15),
				Position = UDim2.fromScale(.95, .05),
				AnchorPoint = Vector2.new(1, 0),
				BackgroundTransparency = 1,
				ZIndex = 4,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.icyTeal.medium,
					color2 = SnowTheme.colors.icyTeal.light,
					cornerRadius = UDim.new(.3),
					innerCornerRadius = UDim.new(.25),
					innerScale = .9,
					thickness = UDim.new(.4),
				}, {
					React.createElement(StyledText, {
						Text = 'HERE',
						Size = UDim2.fromScale(.9, .8),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(.5),
					}),
				}),
			}) or nil,

			-- Button or Lock message (frosted blue themed)
			isLocked and React.createElement('Frame', {
				Size = UDim2.fromScale(.8, .5),
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .5),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.frosted.gray,
					color2 = SnowTheme.colors.midnight.medium,
					cornerRadius = UDim.new(.15),
					innerCornerRadius = UDim.new(.12),
					innerScale = .92,
					thickness = UDim.new(.3),
				}, {
					React.createElement(StyledText, {
						Text = "Win " .. (getPreviousWorldName(props.worldId) or "previous world") .. " to unlock!",
						Size = UDim2.fromScale(.9, .7),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(.5),
					}),
				}),

				-- Lock icon decorations
				lockLeft = React.createElement(StyledText, {
					Text = '🔒',
					Size = UDim2.fromScale(.2, .4),
					Position = UDim2.fromScale(-.05, .5),
					AnchorPoint = Vector2.new(.5, .5),
					Rotation = -10,
					Thickness = UDim.new(.5),
					ZIndex = 6,
				}),

				lockRight = React.createElement(StyledText, {
					Text = '🔒',
					Size = UDim2.fromScale(.2, .4),
					Position = UDim2.fromScale(1.05, .5),
					AnchorPoint = Vector2.new(.5, .5),
					Rotation = 10,
					Thickness = UDim.new(.5),
					ZIndex = 6,
				}),
			}) or React.createElement(React.Fragment, {}, {
				-- Teleport button (icy blue themed)
				button = React.createElement(StyledButton, {
					Size = UDim2.fromScale(.33, .36),
					AnchorPoint = Vector2.new(.5, .5),
					Position = UDim2.fromScale(.25, .7),
					ZIndex = 4,
					onClick = globals.editorSafe(nil, function()
						return function()
							if not isCurrent then
								net.world_teleport:FireServer(props.worldId)
							end
						end
					end)
				}, {
					React.createElement(StyledFrame, {
						color1 = isCurrent and SnowTheme.colors.frosted.gray or SnowTheme.colors.icyBlue.medium,
						color2 = isCurrent and SnowTheme.colors.frosted.grayLight or SnowTheme.colors.icyBlue.light,
						Size = UDim2.fromScale(1, 1),
						thickness = UDim.new(.45),
						innerScale = .93,
						AnchorPoint = Vector2.new(0, 0)
					}, {
						React.createElement(StyledText, {
							Text = isCurrent and 'CURRENT' or 'TELEPORT',
							Size = UDim2.fromScale(.95, .9),
							TextXAlignment = Enum.TextXAlignment.Center,
							AnchorPoint = Vector2.new(.5, .5),
							Position = UDim2.fromScale(.5, .5),
							Thickness = UDim.new(.4)
						})
					})
				}),

				-- Arrow indicator pointing left (only for non-current worlds)
				arrow = (not isCurrent) and React.createElement('Frame', {
					Size = UDim2.new(1, 0, 1, 0),
					Position = UDim2.new(0.4, 0, 0.5, 0),
					AnchorPoint = Vector2.new(0, .5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '←',
						Size = UDim2.fromScale(1, 1),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(.5),
					}),
				}) or nil,
			})
		})
	})
end

-- Coming Soon world card (aurora/frosted themed)
function ComingSoonWorld(props: {layoutOrder: number?}?)
	props = props or {}
	return React.createElement('Frame', {
		Size = UDim2.fromScale(1, .32),
		BackgroundTransparency = 1,
		LayoutOrder = props.layoutOrder or 999,
	}, {
		React.createElement('ImageLabel', {
			Size = UDim2.fromScale(.9, .9),
			Position = UDim2.fromScale(.5, .5),
			AnchorPoint = Vector2.new(.5, .5),
			Image = 'rbxassetid://1834016689',
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
			ImageColor3 = Color3.new(0.3, 0.3, 0.3),
		}, {
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(.2),
				Color = SnowTheme.strokes.dark
			}),
			React.createElement('UICorner', {
				CornerRadius = UDim.new(.15)
			}),

			-- Dark overlay (icy tint)
			overlay = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = SnowTheme.colors.midnight.darker,
				BackgroundTransparency = 0.5,
				ZIndex = 2,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(.15)
				}),
			}),

			-- Inner border frame
			React.createElement('Frame', {
				Size = UDim2.fromScale(.965, .91),
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .5),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, {
				React.createElement(UIStrokeScale, {
					Thickness = UDim.new(.27),
					Color = SnowTheme.strokes.dark,
					Transparency = .7
				}),
				React.createElement('UICorner', {
					CornerRadius = UDim.new(.12)
				}),
			}),

			-- Big fancy "COMING SOON!" text (frosted violet themed)
			title = React.createElement('Frame', {
				Size = UDim2.fromScale(.8, .5),
				Position = UDim2.fromScale(.5, .5),
				AnchorPoint = Vector2.new(.5, .5),
				BackgroundTransparency = 1,
				ZIndex = 4,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.frosted.violet,
					color2 = SnowTheme.colors.frosted.violetLight,
					cornerRadius = UDim.new(.15),
					innerCornerRadius = UDim.new(.12),
					innerScale = .92,
					thickness = UDim.new(.3),
				}, {
					React.createElement(StyledText, {
						Text = 'COMING SOON!',
						Size = UDim2.fromScale(.95, .8),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(.5),
					}),
				}),
			}),

			-- Snowflake decorations
			snowflakeLeft = React.createElement(StyledText, {
				Text = '❄',
				Size = UDim2.fromScale(.15, .3),
				Position = UDim2.fromScale(.08, .5),
				AnchorPoint = Vector2.new(.5, .5),
				Rotation = -15,
				Thickness = UDim.new(.5),
				ZIndex = 5,
			}),

			snowflakeRight = React.createElement(StyledText, {
				Text = '❄',
				Size = UDim2.fromScale(.15, .3),
				Position = UDim2.fromScale(.92, .5),
				AnchorPoint = Vector2.new(.5, .5),
				Rotation = 15,
				Thickness = UDim.new(.5),
				ZIndex = 5,
			}),
		})
	})
end

function WorldsApp(props: {onExit: () -> ()})
	-- Get sorted list of worlds from config
	local worldsList = worldsConfig.getWorldsList()

	-- Build world elements
	local worldElements = {}

	-- Add UIListLayout first
	worldElements.layout = React.createElement('UIListLayout', {
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0.05),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	-- Add each world from config (in order: Hill Climb = 1, Spiral = 2)
	for i, world in ipairs(worldsList) do
		local isCurrent = currentWorld and currentWorld.id == world.id
		local isNew = isWorldNewlyUnlocked(world.id)
		worldElements[world.id] = React.createElement(World, {
			worldId = world.id,
			name = world.name,
			image = world.image,
			isCurrent = isCurrent,
			isNewlyUnlocked = isNew,
			layoutOrder = world.order,
			key = world.id,
		})
	end

	-- Add coming soon placeholder (last)
	worldElements.comingSoon = React.createElement(ComingSoonWorld, {
		layoutOrder = 999,
	})

	return React.createElement('Frame', {
		key = 'root',
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(.5, .5),
		Size = UDim2.fromScale(.55, .65),
		Position = UDim2.fromScale(.5, .5),
		BackgroundTransparency = 1,
	}, {
		-- Main panel (icy blue themed)
		React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = SnowTheme.colors.midnight.light,
			color2 = SnowTheme.colors.midnight.medium,
			cornerRadius = UDim.new(.05),
			innerCornerRadius = UDim.new(.05),
			innerScale = 1,
			thickness = UDim.new(.17)
		}, {
			title = React.createElement(StyledText, {
				Size = UDim2.fromScale(.5, .1),
				Position = UDim2.fromScale(0.05, 0),
				AnchorPoint = Vector2.new(0, .5),
				Text = '❄ Worlds!'
			}),

			image = React.createElement('ImageLabel', {
				BackgroundTransparency = 1,
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(.1, .1),
				Position = UDim2.fromScale(-0.01, 0),
				AnchorPoint = Vector2.new(.5, .5),
				Image = img.globe
			}),

			-- Close button (icy blue themed)
			exit = React.createElement(StyledButton, {
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(.15, .15),
				Position = UDim2.fromScale(1, 0),
				AnchorPoint = Vector2.new(.5, .5),
				Rotation = 45,
				onClick = props.onExit
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.icyBlue.medium,
					color2 = SnowTheme.colors.icyBlue.light,
					thickness = UDim.new(1),
					cornerRadius = UDim.new(.2),
					innerCornerRadius = UDim.new(.2),
					innerScale = .8
				}, {
					React.createElement(StyledText, {
						Size = UDim2.fromScale(1, 1),
						Text = 'X',
						Rotation = -45,
						Thickness = UDim.new(.7)
					})
				})
			}),

			-- Scrolling content (icy scrollbar)
			React.createElement('ScrollingFrame', {
				Size = UDim2.fromScale(1, .9),
				Position = UDim2.fromScale(0, .05),
				BackgroundTransparency = 1,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 6,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarImageColor3 = SnowTheme.colors.icyBlue.medium,
				BorderSizePixel = 0,
			}, worldElements)
		})
	})
end


return WorldsApp
