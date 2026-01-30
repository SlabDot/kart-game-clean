local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local RunService = game:GetService('RunService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)

local useMenu = require('../react-hooks/useMenu')

local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

local getPlayerInfo = require('./util/getPlayerInfo')
type PlayerLike = getPlayerInfo.PlayerLike
type PlayerInfo = getPlayerInfo.PlayerInfo

-- Snowy Color Palette (matching worlds menu)
local Snow = {
	-- Backgrounds
	darkBlue = Color3.fromRGB(93, 35, 218),
	mediumBlue = Color3.fromRGB(21, 126, 195),
	lightBlue = Color3.fromRGB(14, 186, 213),

	-- Accents
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),

	-- Troll colors
	flingOrange = Color3.fromRGB(220, 130, 70),
	flingOrangeLight = Color3.fromRGB(245, 170, 110),
	scarePurple = Color3.fromRGB(140, 90, 180),
	scarePurpleLight = Color3.fromRGB(175, 130, 210),

	-- UI
	disabled = Color3.fromRGB(70, 80, 95),
	disabledLight = Color3.fromRGB(90, 100, 115),
	closeRed = Color3.fromRGB(180, 12, 12),
	closeRedLight = Color3.fromRGB(210, 16, 16),
	backGray = Color3.fromRGB(100, 115, 140),
	backGrayLight = Color3.fromRGB(130, 145, 170),
}

-- Snowflake particles
local function Snowflakes()
	local flakeRefs = {}
	for i = 1, 8 do
		flakeRefs[i] = React.useRef(nil) :: {current: Frame?}
	end

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime
			for i, ref in ipairs(flakeRefs) do
				if ref.current then
					local seed = i * 2.3
					local x = 0.1 + ((i - 1) % 4) * 0.25 + math.sin(elapsed * 0.5 + seed) * 0.03
					local y = (elapsed * 0.04 + seed * 0.12) % 1.2 - 0.1
					local alpha = 1 - math.abs(y - 0.5) * 1.5
					ref.current.Position = UDim2.fromScale(x, y)
					ref.current.BackgroundTransparency = 0.6 + (1 - math.max(0, alpha)) * 0.4
				end
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	local flakes = {}
	for i = 1, 8 do
		local size = 0.012 + (i % 3) * 0.006
		flakes["f" .. i] = React.createElement('Frame', {
			ref = flakeRefs[i],
			Size = UDim2.fromScale(size, size * 1.5),
			Position = UDim2.fromScale(0.1, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Snow.snowWhite,
			BackgroundTransparency = 0.7,
			ZIndex = 15,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end
	return React.createElement(React.Fragment, {}, flakes)
end

-- Player card component
function PlayerCard(props: {player: (PlayerLike | Player)?, onSelect: (PlayerInfo) -> ()})
	props.player = props.player or getPlayerInfo():expect() :: PlayerLike
	local info, setInfo = React.useState(getPlayerInfo():expect())

	React.useEffect(function()
		local promise = getPlayerInfo(props.player):andThen(function(data)
			setInfo(data)
		end)

		return function()
			promise:cancel()
			promise = nil
		end
	end, {})

	return React.createElement(StyledButton, {
		Size = UDim2.fromScale(0.3, 0.42),
		BackgroundTransparency = 1,
		onClick = function()
			props.onSelect(info)
		end,
	}, {
		-- Card container
		card = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(0.92, 0.92),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			color1 = Snow.mediumBlue,
			color2 = Snow.lightBlue,
			cornerRadius = UDim.new(0.1),
			innerCornerRadius = UDim.new(0.08),
			innerScale = 0.94,
			thickness = UDim.new(0.2),
		}, {
			-- Player avatar
			avatar = React.createElement('ImageLabel', {
				Size = UDim2.fromScale(0.85, 0.7),
				Position = UDim2.fromScale(0.5, 0.42),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Image = info.Image,
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.1, 0) }),
			}),

			-- Player name
			name = React.createElement(StyledText, {
				Text = info.DisplayName,
				Size = UDim2.fromScale(0.9, 0.18),
				Position = UDim2.fromScale(0.5, 0.88),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.2),
			}),
		}),
	})
end

-- Troll type selection menu
function TrollTypeMenu(props: {targetPlayer: PlayerInfo, onBack: () -> (), onExit: () -> ()})
	local menu, setMenu = useMenu()
	local localPlayer = ps.LocalPlayer

	local flingCount, setFlingCount = React.useState(localPlayer:GetAttribute("trolls") or 0)
	local jumpscareCount, setJumpscareCount = React.useState(localPlayer:GetAttribute("jumpscares") or 0)

	React.useEffect(function()
		local conn1 = localPlayer:GetAttributeChangedSignal("trolls"):Connect(function()
			setFlingCount(localPlayer:GetAttribute("trolls") or 0)
		end)
		local conn2 = localPlayer:GetAttributeChangedSignal("jumpscares"):Connect(function()
			setJumpscareCount(localPlayer:GetAttribute("jumpscares") or 0)
		end)

		return function()
			conn1:Disconnect()
			conn2:Disconnect()
		end
	end, {})

	local function useFling()
		globals.editorSafe(nil, function()
			setMenu(0)
			net.troll_target:FireServer(props.targetPlayer.UserId)
		end)
		props.onExit()
	end

	local function useJumpscare()
		globals.editorSafe(nil, function()
			setMenu(0)
			net.jumpscare_target:FireServer(props.targetPlayer.UserId)
		end)
		props.onExit()
	end

	local hasFlings = flingCount > 0
	local hasScares = jumpscareCount > 0

	return React.createElement('Frame', {
		key = 'troll-type-menu',
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.65, 0.75),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		sizeConstraint = React.createElement('UISizeConstraint', {
			MaxSize = Vector2.new(750, 500),
		}),

		-- Main panel
		panel = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Snow.darkBlue,
			color2 = Snow.mediumBlue,
			cornerRadius = UDim.new(0.03),
			innerCornerRadius = UDim.new(0.025),
			innerScale = 0.99,
			thickness = UDim.new(0.06),
		}, {
			-- Snowflakes
			snowflakes = React.createElement(Snowflakes),

			-- Header
			header = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.15),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, {
				-- Back button
				back = React.createElement(StyledButton, {
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(0.7, 0.7),
					Position = UDim2.fromScale(0.03, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					onClick = props.onBack,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.backGray,
						color2 = Snow.backGrayLight,
						thickness = UDim.new(0.35),
						cornerRadius = UDim.new(0.25),
						innerCornerRadius = UDim.new(0.2),
						innerScale = 0.9,
					}, {
						React.createElement(StyledText, {
							Size = UDim2.fromScale(0.6, 0.6),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = '<',
							Thickness = UDim.new(0.25),
						}),
					}),
				}),

				-- Title
				title = React.createElement(StyledText, {
					Size = UDim2.fromScale(0.6, 0.6),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Text = 'Troll ' .. props.targetPlayer.DisplayName,
					TextXAlignment = Enum.TextXAlignment.Center,
					Thickness = UDim.new(0.25),
				}),

				-- Close button
				exit = React.createElement(StyledButton, {
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(0.7, 0.7),
					Position = UDim2.fromScale(0.97, 0.5),
					AnchorPoint = Vector2.new(1, 0.5),
					onClick = props.onExit,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.closeRed,
						color2 = Snow.closeRedLight,
						thickness = UDim.new(0.35),
						cornerRadius = UDim.new(0.25),
						innerCornerRadius = UDim.new(0.2),
						innerScale = 0.9,
					}, {
						React.createElement(StyledText, {
							Size = UDim2.fromScale(0.55, 0.55),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = 'X',
							Thickness = UDim.new(0.25),
						}),
					}),
				}),

				-- Header line
				line = React.createElement('Frame', {
					Size = UDim2.new(0.94, 0, 0, 1),
					Position = UDim2.fromScale(0.5, 1),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Snow.frost,
					BackgroundTransparency = 0.7,
					BorderSizePixel = 0,
				}),
			}),

			-- Target player avatar
			targetAvatar = React.createElement('Frame', {
				Size = UDim2.fromScale(0.25, 0.35),
				Position = UDim2.fromScale(0.5, 0.38),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = Snow.mediumBlue,
					color2 = Snow.lightBlue,
					cornerRadius = UDim.new(0.15),
					innerCornerRadius = UDim.new(0.12),
					innerScale = 0.92,
					thickness = UDim.new(0.2),
				}, {
					avatar = React.createElement('ImageLabel', {
						Size = UDim2.fromScale(0.85, 0.85),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Image = props.targetPlayer.Image,
						BackgroundTransparency = 1,
						ScaleType = Enum.ScaleType.Fit,
					}, {
						React.createElement('UICorner', { CornerRadius = UDim.new(0.1, 0) }),
					}),
				}),
			}),

			-- Troll buttons
			buttons = React.createElement('Frame', {
				Size = UDim2.fromScale(0.9, 0.35),
				Position = UDim2.fromScale(0.5, 0.78),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0.04),
				}),

				-- Fling button
				fling = React.createElement(StyledButton, {
					Size = UDim2.fromScale(0.42, 0.9),
					LayoutOrder = 1,
					onClick = useFling,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = hasFlings and Snow.flingOrange or Snow.disabled,
						color2 = hasFlings and Snow.flingOrangeLight or Snow.disabledLight,
						thickness = UDim.new(0.12),
						cornerRadius = UDim.new(0.1),
						innerCornerRadius = UDim.new(0.08),
						innerScale = 0.94,
					}, {
						label = React.createElement(StyledText, {
							Size = UDim2.fromScale(0.9, 0.35),
							Position = UDim2.fromScale(0.5, 0.3),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = 'FLING',
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.22),
						}),
						count = React.createElement(StyledText, {
							Size = UDim2.fromScale(0.9, 0.28),
							Position = UDim2.fromScale(0.5, 0.68),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = 'x' .. flingCount,
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.18),
						}),
					}),
				}),

				-- Scare button
				scare = React.createElement(StyledButton, {
					Size = UDim2.fromScale(0.42, 0.9),
					LayoutOrder = 2,
					onClick = useJumpscare,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = hasScares and Snow.scarePurple or Snow.disabled,
						color2 = hasScares and Snow.scarePurpleLight or Snow.disabledLight,
						thickness = UDim.new(0.12),
						cornerRadius = UDim.new(0.1),
						innerCornerRadius = UDim.new(0.08),
						innerScale = 0.94,
					}, {
						label = React.createElement(StyledText, {
							Size = UDim2.fromScale(0.9, 0.35),
							Position = UDim2.fromScale(0.5, 0.3),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = '67 JUMPSCARE',
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.22),
							ZIndex = 2,
						}),
						icon = React.createElement('ImageLabel', {
							BackgroundTransparency = 1,
							SizeConstraint = Enum.SizeConstraint.RelativeYY,
							Size = UDim2.fromScale(1.5,1),
							Position = UDim2.fromScale(0.125,0.5),
							AnchorPoint = Vector2.new(0, 0.5),
							Image = img.troll,
							ZIndex = 1,
						}),
						count = React.createElement(StyledText, {
							Size = UDim2.fromScale(0.9, 0.28),
							Position = UDim2.fromScale(0.5, 0.68),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = 'x' .. jumpscareCount,
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.18),
							ZIndex = 2,
						}),
					}),
				}),
			}),
		}),
	})
end

-- Map players to cards
local function mapPlayers(players: {PlayerLike}, onSelect: (PlayerInfo) -> ())
	local t = {}
	local localPlayer = ps.LocalPlayer

	for _, plr in players do
		if plr == localPlayer then
			continue
		end
		t[#t + 1] = React.createElement(PlayerCard, {
			player = plr,
			onSelect = onSelect,
		})
	end

	return t
end

-- Main Trolls App
function TrollsApp(props: {onExit: () -> ()})
	local selectedPlayer, setSelectedPlayer = React.useState(nil :: PlayerInfo?)

	if selectedPlayer then
		return React.createElement(TrollTypeMenu, {
			targetPlayer = selectedPlayer,
			onBack = function()
				setSelectedPlayer(nil)
			end,
			onExit = props.onExit,
		})
	end

	return React.createElement('Frame', {
		key = 'root',
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.8),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		sizeConstraint = React.createElement('UISizeConstraint', {
			MaxSize = Vector2.new(850, 550),
		}),

		-- Main panel
		panel = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Snow.darkBlue,
			color2 = Snow.mediumBlue,
			cornerRadius = UDim.new(0.03),
			innerCornerRadius = UDim.new(0.025),
			innerScale = 0.99,
			thickness = UDim.new(0.06),
		}, {
			-- Snowflakes
			snowflakes = React.createElement(Snowflakes),

			-- Header
			header = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.12),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, {
				-- Troll icon
				icon = React.createElement('ImageLabel', {
					BackgroundTransparency = 1,
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(2.25, 2.25),
					Position = UDim2.fromScale(-0.025, 0.45),
					AnchorPoint = Vector2.new(0, 0.5),
					Image = img.troll,
				}),

				-- Title
				title = React.createElement(StyledText, {
					Size = UDim2.fromScale(0.4, 0.75),
					Position = UDim2.fromScale(0.125, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Text = 'TROLL  Player',
					Thickness = UDim.new(0.25),
				}),

				-- Close button
				exit = React.createElement(StyledButton, {
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(1.2, 1.2),
					Position = UDim2.fromScale(1.01, 0.5),
					AnchorPoint = Vector2.new(1, 0.5),
					onClick = props.onExit,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Snow.closeRed,
						color2 = Snow.closeRedLight,
						thickness = UDim.new(0.35),
						cornerRadius = UDim.new(0.25),
						innerCornerRadius = UDim.new(0.2),
						innerScale = 0.9,
					}, {
						React.createElement(StyledText, {
							Size = UDim2.fromScale(0.55, 0.55),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							Text = 'X',
							Thickness = UDim.new(0.25),
						}),
					}),
				}),

				-- Header line
				line = React.createElement('Frame', {
					Size = UDim2.new(0.94, 0, 0, 1),
					Position = UDim2.fromScale(0.5, 1),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Snow.frost,
					BackgroundTransparency = 0.7,
					BorderSizePixel = 0,
				}),
			}),

			-- Player list
			playerList = React.createElement('ScrollingFrame', {
				Size = UDim2.fromScale(0.94, 0.82),
				Position = UDim2.fromScale(0.5, 0.56),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 5,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarImageColor3 = Snow.ice,
				BorderSizePixel = 0,
				CanvasSize = UDim2.fromScale(0, 0),
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Top,
					Padding = UDim.new(0.01),
					Wraps = true,
				}),

				table.unpack(
					mapPlayers(
						globals.editorSafe(
							{ getPlayerInfo():expect() :: PlayerLike },
							function() return ps:GetPlayers() end
						),
						function(playerInfo)
							setSelectedPlayer(playerInfo)
						end
					)
				),
			}),
		}),
	})
end

return TrollsApp
