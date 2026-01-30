local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local RunService = game:GetService('RunService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local worldsConfig = require(rs.worlds)

local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

local currentWorld = worldsConfig.getCurrentWorld()
local player = ps.LocalPlayer

-- Snowy Color Palette
local Snow = {
	-- Backgrounds
	darkBlue = Color3.fromRGB(56, 214, 222),
	mediumBlue = Color3.fromRGB(43, 70, 227),
	lightBlue = Color3.fromRGB(32, 184, 218),

	-- Accents
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),

	-- Buttons
	playGreen = Color3.fromRGB(90, 180, 130),
	playGreenLight = Color3.fromRGB(130, 210, 165),
	currentBlue = Color3.fromRGB(55, 212, 255),
	currentBlueLight = Color3.fromRGB(53, 235, 255),

	-- Special
	upcoming = Color3.fromRGB(130, 140, 170),
	upcomingLight = Color3.fromRGB(160, 175, 200),
	closeRed = Color3.fromRGB(180, 16, 16),
	closeRedLight = Color3.fromRGB(255, 0, 0),
}

local function isWorldUnlocked(worldId: string): boolean
	if worldId == "hill_climb" then return true end
	return player:GetAttribute("unlocked_worlds_" .. worldId) == true
end

local function isWorldNewlyUnlocked(worldId: string): boolean
	local newWorldId = player:GetAttribute("new_world_unlocked")
	return newWorldId == worldId
end

-- Snowflake particles
local function Snowflakes()
	local flakeRefs = {}
	for i = 1, 10 do
		flakeRefs[i] = React.useRef(nil) :: {current: Frame?}
	end

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime
			for i, ref in ipairs(flakeRefs) do
				if ref.current then
					local seed = i * 2.1
					local x = 0.08 + ((i - 1) % 5) * 0.2 + math.sin(elapsed * 0.4 + seed) * 0.04
					local y = (elapsed * 0.03 + seed * 0.1) % 1.2 - 0.1
					local alpha = 1 - math.abs(y - 0.5) * 1.5
					ref.current.Position = UDim2.fromScale(x, y)
					ref.current.BackgroundTransparency = 0.5 + (1 - math.max(0, alpha)) * 0.5
					ref.current.Rotation = elapsed * 30 + i * 45
				end
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	local flakes = {}
	for i = 1, 10 do
		local size = 0.015 + (i % 3) * 0.008
		flakes["f" .. i] = React.createElement('Frame', {
			ref = flakeRefs[i],
			Size = UDim2.fromScale(size, size * 1.2),
			Position = UDim2.fromScale(0.1, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Snow.snowWhite,
			BackgroundTransparency = 0.6,
			ZIndex = 15,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end
	return React.createElement(React.Fragment, {}, flakes)
end

-- World Page
local function WorldPage(props: {world: typeof(worldsConfig.getWorld("")), visible: boolean})
	local world = props.world
	local isCurrent = currentWorld and currentWorld.id == world.id
	local isNew = isWorldNewlyUnlocked(world.id)
	local isUnlocked = isWorldUnlocked(world.id)
	local glowRef = React.useRef(nil) :: {current: UIStroke?}

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			if glowRef.current then
				local elapsed = tick() - startTime
				local pulse = math.sin(elapsed * 2) * 0.5 + 0.5
				glowRef.current.Transparency = 0.4 + pulse * 0.25
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	if not props.visible then return nil end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		card = React.createElement('Frame', {
			Size = UDim2.fromScale(0.9, 0.95),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			-- Image container
			
			imageFrame = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.75),
				Position = UDim2.fromScale(0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Snow.darkBlue,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.04, 0) }),

				-- Glow border
				React.createElement('UIStroke', {
					ref = glowRef,
					Color = isCurrent and Snow.ice or Snow.frost,
					Thickness = 2,
					Transparency = 0.5,
				}),

				-- Image
				image = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(1, 1),
					Image = world.image or 'rbxassetid://1834016689',
					ImageColor3 = isUnlocked and Color3.new(1, 1, 1) or Color3.new(0.5, 0.5, 0.5),
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Crop,
				}, {
					React.createElement('UICorner', { CornerRadius = UDim.new(0.04, 0) }),
				}),

				-- Bottom gradient
				gradient = React.createElement('Frame', {
					Size = UDim2.fromScale(1, 0.4),
					Position = UDim2.fromScale(0, 1),
					AnchorPoint = Vector2.new(0, 1),
					BackgroundColor3 = Snow.darkBlue,
					ZIndex = 2,
				}, {
					React.createElement('UICorner', { CornerRadius = UDim.new(0.04, 0) }),
					React.createElement('UIGradient', {
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1),
							NumberSequenceKeypoint.new(0.5, 0.7),
							NumberSequenceKeypoint.new(1, 0),
						}),
						Rotation = 90,
					}),
				}),

				-- Snowflakes
				snowflakes = React.createElement(Snowflakes),

				-- Badge
				badge = (isCurrent or isNew) and React.createElement('Frame', {
					Size = UDim2.fromScale(0.2, 0.15), 
					Position = UDim2.fromScale(0.97, 0.03),
					AnchorPoint = Vector2.new(1, 0),
					BackgroundTransparency = 1,
					ZIndex = 20,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = isNew and Color3.fromRGB(220, 180, 100) or Snow.ice,
						color2 = isNew and Color3.fromRGB(240, 210, 140) or Snow.frost,
						cornerRadius = UDim.new(0.35),
						innerCornerRadius = UDim.new(0.3),
						innerScale = 0.88,
						thickness = UDim.new(0.3),
					}, {
						React.createElement(StyledText, {
							Text = isNew and 'NEW!' or 'HERE',
							Size = UDim2.fromScale(0.9, 0.8),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.25),
						}),
					}),
				}) or nil,

				-- World number
				worldNum = React.createElement('Frame', {
					Size = UDim2.fromScale(0.2, 0.15),
					Position = UDim2.fromScale(0.03, 0.03),
					BackgroundTransparency = 1,
					ZIndex = 20,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.mediumBlue,
						color2 = Snow.lightBlue,
						cornerRadius = UDim.new(0.35),
						innerCornerRadius = UDim.new(0.3),
						innerScale = 0.88,
						thickness = UDim.new(0.3),
					}, {
						React.createElement(StyledText, {
							Text = 'WORLD 1',
							Size = UDim2.fromScale(0.88, 0.8),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.25),
						}),
					}),
				}),

				-- Title
				titleContainer = React.createElement('Frame', {
					Size = UDim2.fromScale(0.94, 0.2),
					Position = UDim2.fromScale(0.03, 0.88),
					AnchorPoint = Vector2.new(0, 1),
					BackgroundTransparency = 1,
					ZIndex = 10,
				}, {
					title = React.createElement(StyledText, {
						Text = world.name,
						Size = UDim2.fromScale(1, 0.55),
						Position = UDim2.fromScale(0, 0),
						Thickness = UDim.new(0.25),
					}),
					desc = React.createElement(StyledText, {
						Text = world.description,
						Size = UDim2.fromScale(0.85, 0.4),
						Position = UDim2.fromScale(0, 0.58),
						Thickness = UDim.new(0.15),
					}),
				}),
			}),

			-- Play button
			bottomSection = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.2),
				Position = UDim2.fromScale(0.5, 1),
				AnchorPoint = Vector2.new(0.5, 1),
				BackgroundTransparency = 1,
			}, {
				playButton = React.createElement(StyledButton, {
					Size = UDim2.fromScale(0.5, 0.8),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					onClick = globals.editorSafe(nil, function()
						return function()
							if isUnlocked and not isCurrent then
								net.world_teleport:FireServer(world.id)
							end
						end
					end)
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = isCurrent and Snow.currentBlue or Snow.playGreen,
						color2 = isCurrent and Snow.currentBlueLight or Snow.playGreenLight,
						cornerRadius = UDim.new(0.2),
						innerCornerRadius = UDim.new(0.15),
						innerScale = 0.92,
						thickness = UDim.new(0.25),
					}, {
						React.createElement(StyledText, {
							Text = isCurrent and 'PLAYING' or 'PLAY',
							Size = UDim2.fromScale(0.9, 0.65),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.25),
						}),
					}),
				}),
			}),
		}),
	})
end

-- Upcoming Page
local function UpcomingPage(props: {visible: boolean})
	local questionRefs = {}
	for i = 1, 5 do
		questionRefs[i] = React.useRef(nil) :: {current: Frame?}
	end
	local glowRef = React.useRef(nil) :: {current: UIStroke?}

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime
			local positions = {
				{x = 0.2, y = 0.3}, {x = 0.5, y = 0.4}, {x = 0.8, y = 0.25},
				{x = 0.35, y = 0.65}, {x = 0.7, y = 0.6}
			}
			for i, ref in ipairs(questionRefs) do
				if ref.current then
					local base = positions[i]
					local floatX = math.sin(elapsed * 0.5 + i * 1.3) * 0.025
					local floatY = math.cos(elapsed * 0.4 + i * 1.7) * 0.03
					ref.current.Position = UDim2.fromScale(base.x + floatX, base.y + floatY)
					ref.current.Rotation = math.sin(elapsed * 0.6 + i) * 8
				end
			end
			if glowRef.current then
				local pulse = math.sin(elapsed * 1.5) * 0.5 + 0.5
				glowRef.current.Transparency = 0.5 + pulse * 0.2
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	if not props.visible then return nil end

	local questionSizes = {0.18, 0.24, 0.16, 0.14, 0.2}

	return React.createElement('Frame', {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		card = React.createElement('Frame', {
			Size = UDim2.fromScale(0.9, 0.95),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			-- Mystery container
			mysteryFrame = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.75),
				Position = UDim2.fromScale(0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundColor3 = Snow.darkBlue,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.04, 0) }),
				React.createElement('UIStroke', {
					ref = glowRef,
					Color = Snow.upcoming,
					Thickness = 2,
					Transparency = 0.6,
				}),

				-- Gradient bg
				bgGradient = React.createElement('Frame', {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Snow.mediumBlue,
					ZIndex = 1,
				}, {
					React.createElement('UICorner', { CornerRadius = UDim.new(0.04, 0) }),
					React.createElement('UIGradient', {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Snow.lightBlue),
							ColorSequenceKeypoint.new(0.5, Snow.mediumBlue),
							ColorSequenceKeypoint.new(1, Snow.darkBlue),
						}),
						Rotation = 45,
					}),
				}),

				-- Snowflakes
				snowflakes = React.createElement(Snowflakes),

				-- Question marks
				q1 = React.createElement('Frame', {
					ref = questionRefs[1],
					Size = UDim2.fromScale(questionSizes[1], questionSizes[1] * 1.2),
					Position = UDim2.fromScale(0.2, 0.3),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '?',
						Size = UDim2.fromScale(1, 1),
						Thickness = UDim.new(0.2),
					}),
				}),
				q2 = React.createElement('Frame', {
					ref = questionRefs[2],
					Size = UDim2.fromScale(questionSizes[2], questionSizes[2] * 1.2),
					Position = UDim2.fromScale(0.5, 0.4),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '?',
						Size = UDim2.fromScale(1, 1),
						Thickness = UDim.new(0.2),
					}),
				}),
				q3 = React.createElement('Frame', {
					ref = questionRefs[3],
					Size = UDim2.fromScale(questionSizes[3], questionSizes[3] * 1.2),
					Position = UDim2.fromScale(0.8, 0.25),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '?',
						Size = UDim2.fromScale(1, 1),
						Thickness = UDim.new(0.2),
					}),
				}),
				q4 = React.createElement('Frame', {
					ref = questionRefs[4],
					Size = UDim2.fromScale(questionSizes[4], questionSizes[4] * 1.2),
					Position = UDim2.fromScale(0.35, 0.65),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '?',
						Size = UDim2.fromScale(1, 1),
						Thickness = UDim.new(0.2),
					}),
				}),
				q5 = React.createElement('Frame', {
					ref = questionRefs[5],
					Size = UDim2.fromScale(questionSizes[5], questionSizes[5] * 1.2),
					Position = UDim2.fromScale(0.7, 0.6),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 5,
				}, {
					React.createElement(StyledText, {
						Text = '?',
						Size = UDim2.fromScale(1, 1),
						Thickness = UDim.new(0.2),
					}),
				}),

				-- World 2 badge
				worldNum = React.createElement('Frame', {
					Size = UDim2.fromScale(0.2, 0.15),
					Position = UDim2.fromScale(0.03, 0.03),
					BackgroundTransparency = 1,
					ZIndex = 20,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.upcoming,
						color2 = Snow.upcomingLight,
						cornerRadius = UDim.new(0.35),
						innerCornerRadius = UDim.new(0.3),
						innerScale = 0.88,
						thickness = UDim.new(0.3),
					}, {
						React.createElement(StyledText, {
							Text = 'WORLD 2',
							Size = UDim2.fromScale(0.88, 0.8),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.25),
						}),
					}),
				}),

				-- Mystery title
				titleContainer = React.createElement('Frame', {
					Size = UDim2.fromScale(0.94, 0.18),
					Position = UDim2.fromScale(0.03, 0.95),
					AnchorPoint = Vector2.new(0, 1),
					BackgroundTransparency = 1,
					ZIndex = 10,
				}, {
					title = React.createElement(StyledText, {
						Text = '??? Mystery World ???',
						Size = UDim2.fromScale(1, 0.55),
						Position = UDim2.fromScale(0, 0),
						Thickness = UDim.new(0.2),
					}),
					desc = React.createElement(StyledText, {
						Text = 'Something new is coming...',
						Size = UDim2.fromScale(0.7, 0.4),
						Position = UDim2.fromScale(0, 0.58),
						Thickness = UDim.new(0.12),
					}),
				}),
			}),

			-- Upcoming badge
			bottomSection = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.2),
				Position = UDim2.fromScale(0.5, 1),
				AnchorPoint = Vector2.new(0.5, 1),
				BackgroundTransparency = 1,
			}, {
				upcomingBadge = React.createElement('Frame', {
					Size = UDim2.fromScale(0.5, 0.8),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.upcoming,
						color2 = Snow.upcomingLight,
						cornerRadius = UDim.new(0.2),
						innerCornerRadius = UDim.new(0.15),
						innerScale = 0.92,
						thickness = UDim.new(0.25),
					}, {
						React.createElement(StyledText, {
							Text = 'UPCOMING!',
							Size = UDim2.fromScale(0.9, 0.65),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.25),
						}),
					}),
				}),
			}),
		}),
	})
end

-- Arrow Button
local function ArrowButton(props: {direction: "left" | "right", onClick: () -> (), enabled: boolean})
	local isLeft = props.direction == "left"

	return React.createElement(StyledButton, {
		Size = UDim2.fromScale(0.08, 0.1),
		Position = UDim2.fromScale(isLeft and 0.01 or 0.99, 0.48),
		AnchorPoint = Vector2.new(isLeft and 0 or 1, 0.5),
		onClick = props.enabled and props.onClick or nil,
	}, {
		React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = props.enabled and Snow.ice or Snow.mediumBlue,
			color2 = props.enabled and Snow.frost or Snow.lightBlue,
			cornerRadius = UDim.new(0.25),
			innerCornerRadius = UDim.new(0.2),
			innerScale = 0.9,
			thickness = UDim.new(0.25),
		}, {
			React.createElement(StyledText, {
				Text = isLeft and '<' or '>',
				Size = UDim2.fromScale(0.6, 0.6),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.25),
			}),
		}),
	})
end

-- Page Dots
local function PageDots(props: {currentPage: number, totalPages: number})
	local dots = {}

	dots.layout = React.createElement('UIListLayout', {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0.02, 0),
	})

	for i = 1, props.totalPages do
		local isActive = i == props.currentPage
		dots["dot" .. i] = React.createElement('Frame', {
			Size = UDim2.fromScale(isActive and 0.12 or 0.06, isActive and 0.5 or 0.35),
			BackgroundColor3 = isActive and Snow.frost or Snow.lightBlue,
			LayoutOrder = i,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.25, 0.04),
		Position = UDim2.fromScale(0.5, 1),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
	}, dots)
end

function WorldsApp(props: {onExit: () -> ()})
	local worldsList = worldsConfig.getWorldsList()
	local totalPages = #worldsList + 1

	local currentPage, setCurrentPage = React.useState(1)

	local function goLeft()
		if currentPage > 1 then
			setCurrentPage(currentPage - 1)
		end
	end

	local function goRight()
		if currentPage < totalPages then
			setCurrentPage(currentPage + 1)
		end
	end

	local pages = {}
	for i, world in ipairs(worldsList) do
		pages["world_" .. world.id] = React.createElement(WorldPage, {
			world = world,
			visible = currentPage == i,
			key = world.id,
		})
	end
	pages.upcoming = React.createElement(UpcomingPage, {
		visible = currentPage == totalPages,
		key = "upcoming",
	})

	return React.createElement('Frame', {
		key = 'root',
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.75, 0.85),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		sizeConstraint = React.createElement('UISizeConstraint', {
			MaxSize = Vector2.new(900, 600),
		}),
	
		-- Main panel
		panel = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Snow.darkBlue,
			color2 = Snow.mediumBlue,
			cornerRadius = UDim.new(0.03),
			innerCornerRadius = UDim.new(0.025),
			innerScale = 0.99,
			thickness = UDim.new(0.06)
		}, {
			-- Header
			header = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.12),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, {
				icon = React.createElement('ImageLabel', {
					BackgroundTransparency = 1,
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(1.5, 1.5),
					Position = UDim2.fromScale(0.04, 0.25),
					AnchorPoint = Vector2.new(0, 0.5),
					Image = img.globe,
				}),
				title = React.createElement(StyledText, {
					Size = UDim2.fromScale(0.2, 0.8),
					Position = UDim2.fromScale(0.132, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Text = 'Worlds',
					Thickness = UDim.new(0.25),
				}),
				line = React.createElement('Frame', {
					Size = UDim2.new(0.94, 0, 0, 1),
					Position = UDim2.fromScale(0.5, 1),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Snow.frost,
					BackgroundTransparency = 0,
					BorderSizePixel = 0,
				}),
			}),
			React.createElement("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(13, 159, 212)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 106, 198)),
				}),
				Rotation = 90,
			}),
			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(1,1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = "rbxassetid://96261029340087",
				ScaleType = Enum.ScaleType.Stretch,
				ZIndex = 0,
			}),
			-- Close button
			exit = React.createElement(StyledButton, {
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(0.1, 0.1),
				Position = UDim2.fromScale(0.98, 0.01),
				AnchorPoint = Vector2.new(1, 0),
				onClick = props.onExit,
				ZIndex = 10,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = Snow.closeRed,
					color2 = Snow.closeRedLight,
					thickness = UDim.new(0.4),
					cornerRadius = UDim.new(0.25),
					innerCornerRadius = UDim.new(0.2),
					innerScale = 0.9
				}, {
					React.createElement(StyledText, {
						Size = UDim2.fromScale(0.6, 0.6),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Text = 'X',
						Thickness = UDim.new(0.25)
					})
				})
			}),

			-- Content
			content = React.createElement('Frame', {
				Size = UDim2.fromScale(0.88, 0.84),
				Position = UDim2.fromScale(0.5, 0.56),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
			}, pages),

			-- Arrows
			leftArrow = React.createElement(ArrowButton, {
				direction = "left",
				onClick = goLeft,
				enabled = currentPage > 1,
			}),
			rightArrow = React.createElement(ArrowButton, {
				direction = "right",
				onClick = goRight,
				enabled = currentPage < totalPages,
			}),

			-- Dots
			pageDots = React.createElement(PageDots, {
				currentPage = currentPage,
				totalPages = totalPages,
			}),
		}),
	})
end


return WorldsApp
