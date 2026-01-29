local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)

local useMenu = require('../react-hooks/useMenu')

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

local getPlayerInfo = require('./util/getPlayerInfo')
type PlayerLike = getPlayerInfo.PlayerLike
type PlayerInfo = getPlayerInfo.PlayerInfo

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
		Size = UDim2.fromScale(.32, .32),
		BackgroundTransparency = 1,
		onClick = function()
			props.onSelect(info)
		end,
	}, {
		React.createElement('ImageLabel', {
			Size = UDim2.fromScale(.9, .9),
			Position = UDim2.fromScale(.5, .5),
			AnchorPoint = Vector2.new(.5, .5),
			Image = info.Image,
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
		}, {
			React.createElement(UIStrokeScale, {
				Thickness = UDim.new(.2),
				Color = Color3.new(.1, .1, .1)
			}),
			React.createElement('UICorner', {
				CornerRadius = UDim.new(.15)
			}),

			React.createElement('Frame', {
				Size = UDim2.fromScale(.965, .91),
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(UIStrokeScale, {
					Thickness = UDim.new(.27),
					Color = Color3.new(.1, .1, .1),
					Transparency = .7
				}),
				React.createElement('UICorner', {
					CornerRadius = UDim.new(.12)
				}),
			}),

			title = React.createElement(StyledText, {
				Text = info.DisplayName,
				Size = UDim2.fromScale(.9, .2),
				Position = UDim2.fromScale(.5, 0),
				Thickness = UDim.new(.4),
				AnchorPoint = Vector2.new(.5, .25)
			}),
		})
	})
end

-- Troll type selection menu (shown after selecting a player)
function TrollTypeMenu(props: {targetPlayer: PlayerInfo, onBack: () -> (), onExit: () -> ()})
	local menu, setMenu = useMenu()
	local localPlayer = ps.LocalPlayer

	-- Get troll counts from player attributes with state to enable reactivity
	local flingCount, setFlingCount = React.useState(localPlayer:GetAttribute("trolls") or 0)
	local jumpscareCount, setJumpscareCount = React.useState(localPlayer:GetAttribute("jumpscares") or 0)

	-- Listen for attribute changes to update counts in real-time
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

	return React.createElement('Frame', {
		key = 'troll-type-menu',
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(.5, .5),
		Size = UDim2.fromScale(.55, .45),
		Position = UDim2.fromScale(.5, .5),
		BackgroundTransparency = 1,
	}, {
		React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Color3.new(.2, .2, .2),
			color2 = Color3.new(.3, .3, .3),
			cornerRadius = UDim.new(.05),
			innerCornerRadius = UDim.new(.05),
			innerScale = 1,
			thickness = UDim.new(.17)
		}, {
			-- Title with target name
			title = React.createElement(StyledText, {
				Size = UDim2.fromScale(.7, .15),
				Position = UDim2.fromScale(0.5, 0.02),
				AnchorPoint = Vector2.new(0.5, 0),
				Text = 'Troll ' .. props.targetPlayer.DisplayName
			}),
               
			-- Back button
			back = React.createElement(StyledButton, {
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(.15, .15),
				Position = UDim2.fromScale(0, 0),
				AnchorPoint = Vector2.new(.5, .5),
				onClick = props.onBack
			}, 
			
			
			{
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = Color3.new(0.5, 0.5, 0.5),
					color2 = Color3.new(0.6, 0.6, 0.6),
					thickness = UDim.new(1),
					cornerRadius = UDim.new(.2),
					innerCornerRadius = UDim.new(.2),
					innerScale = .8
				}, {
					React.createElement(StyledText, {
						Size = UDim2.fromScale(1, 1),
						Text = '<',
						Thickness = UDim.new(.5)
					})
				})
			}),

			-- Exit button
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
					color1 = Color3.new(1, 0.26, 0.26),
					color2 = Color3.new(1, 0.26, 0.26),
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

			-- Troll buttons container
			buttons = React.createElement('Frame', {
				Size = UDim2.fromScale(.9, .6),
				Position = UDim2.fromScale(.5, .55),
				AnchorPoint = Vector2.new(.5, .5),
				BackgroundTransparency = 1,
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(.05),
				}),

				-- Fling button
				fling = React.createElement(StyledButton, {
					Size = UDim2.fromScale(.4, .9),
					onClick = useFling
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = flingCount > 0 and Color3.fromRGB(255, 100, 50) or Color3.fromRGB(100, 100, 100),
						color2 = flingCount > 0 and Color3.fromRGB(255, 150, 80) or Color3.fromRGB(120, 120, 120),
						thickness = UDim.new(.15),
						cornerRadius = UDim.new(.1),
						innerCornerRadius = UDim.new(.1),
						innerScale = .9
					}, {
						
						React.createElement(StyledText, {
							Size = UDim2.fromScale(.9, .4),
							Position = UDim2.fromScale(.5, .02),
							AnchorPoint = Vector2.new(.5, .5),
							Text = 'FLING',
							Thickness = UDim.new(.3)
						}),
						React.createElement(StyledText, {
							Size = UDim2.fromScale(.9, .3),
							Position = UDim2.fromScale(.5, .9),
							AnchorPoint = Vector2.new(.5, .5),
							Text = '(' .. flingCount .. ')',
							Thickness = UDim.new(.25)
						}),
					})
				}),

				-- Jumpscare button
				jumpscare = React.createElement(StyledButton, {
					Size = UDim2.fromScale(.4, .9),
					onClick = useJumpscare
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = jumpscareCount > 0 and Color3.fromRGB(150, 50, 200) or Color3.fromRGB(100, 100, 100),
						color2 = jumpscareCount > 0 and Color3.fromRGB(180, 80, 230) or Color3.fromRGB(120, 120, 120),
						thickness = UDim.new(.15),
						cornerRadius = UDim.new(.1),
						innerCornerRadius = UDim.new(.1),
						innerScale = .9
					},
					{ React.createElement('ImageLabel', {
						Size = UDim2.fromScale(.9, .9),
						Position = UDim2.fromScale(.5, .5),
						AnchorPoint = Vector2.new(.5, .5),
						Image = "rbxassetid://138591455641847",
						BackgroundTransparency = 1,
						ScaleType = Enum.ScaleType.Fit,
					}),
					
					{
						React.createElement(StyledText, {
							Size = UDim2.fromScale(.9, .4),
							Position = UDim2.fromScale(.5, .02),
							AnchorPoint = Vector2.new(.5, .5),
							Text = 'SCARE',
							Thickness = UDim.new(.3)
						}),
						React.createElement(StyledText, {
							Size = UDim2.fromScale(.9, .3),
							Position = UDim2.fromScale(.5, .9),
							AnchorPoint = Vector2.new(.5, .5),
							Text = '(' .. jumpscareCount .. ')',
							Thickness = UDim.new(.25)
						}),
					},
					})
				}),
			}),
		})
	})
end

-- Map players to cards (excluding local player)
local function mapPlayers(players: {PlayerLike}, onSelect: (PlayerInfo) -> ())
	local t = {}
	local localPlayer = ps.LocalPlayer

	for _, plr in players do
		-- Always filter out local player (not just in studio)
		if plr == localPlayer then
			continue
		end
		t[#t + 1] = React.createElement(PlayerCard, {
			player = plr,
			onSelect = onSelect
		})
	end

	return t
end

-- Main Trolls App
function TrollsApp(props: {onExit: () -> ()})
	-- State: nil = player list, PlayerInfo = troll type selection
	local selectedPlayer, setSelectedPlayer = React.useState(nil :: PlayerInfo?)

	-- If a player is selected, show troll type menu
	if selectedPlayer then
		return React.createElement(TrollTypeMenu, {
			targetPlayer = selectedPlayer,
			onBack = function()
				setSelectedPlayer(nil)
			end,
			onExit = props.onExit
		})
	end

	-- Show player list
	return React.createElement('Frame', {
		key = 'root',
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(.5, .5),
		Size = UDim2.fromScale(.55, .55),
		Position = UDim2.fromScale(.5, .5),
		BackgroundTransparency = 1,
	}, {
		React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Color3.new(.2, .2, .2),
			color2 = Color3.new(.3, .3, .3),
			cornerRadius = UDim.new(.05),
			innerCornerRadius = UDim.new(.05),
			innerScale = 1,
			thickness = UDim.new(.17)
		}, {
			title = React.createElement(StyledText, {
				Size = UDim2.fromScale(.5, .1),
				Position = UDim2.fromScale(0.05, 0),
				AnchorPoint = Vector2.new(0, .5),
				Text = 'Select Player'
			}),
            
			image = React.createElement('ImageLabel', {
				BackgroundTransparency = 1,
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(.1, .1),
				Position = UDim2.fromScale(-0.01, 0),
				AnchorPoint = Vector2.new(.5, .5),
				Image = img.troll
			}),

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
					color1 = Color3.new(1, 0.26, 0.26),
					color2 = Color3.new(1, 0.26, 0.26),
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

			React.createElement('ScrollingFrame', {
				Size = UDim2.fromScale(1, .9),
				Position = UDim2.fromScale(0, .05),
				BackgroundTransparency = 1,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				ScrollBarThickness = 6,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				ScrollBarImageColor3 = Color3.new(),
				BorderSizePixel = 0,
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0),
					Wraps = true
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
		})
	})
end

return TrollsApp
