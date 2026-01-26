local rs = game:GetService('ReplicatedStorage').shared
local startergui = game:GetService('StarterGui')
local ps = game:GetService('Players')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local ripple = require(rs.dependencies.ripple)

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')
local SnowTheme = require('../components/snowTheme')

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')

local img = require(rs.img)

-- Snow themed unfill bar for respawn timer
local function UnfillBar(props: {color: Color3})
	local fill, fillMotion = useMotion(UDim2.fromScale(1, 1))
	local timer, setTimer = React.useBinding('30.00')
	local barColor = SnowTheme.colors.icyBlue.medium
	local darker = barColor:Lerp(SnowTheme.colors.midnight.dark, .4)

	React.useEffect(function()
		local goal = tick() + 30
		fillMotion:tween(UDim2.fromScale(0, 1),
			{
				time = 30,
				style = Enum.EasingStyle.Quad,
				Enum.EasingDirection.InOut
			})

		local cleanup2 = fillMotion:onStep(function()
			setTimer(string.format('%.2f', goal - tick()))
		end)

		local cleanup = fillMotion:onComplete(function()
			globals.editorSafe(nil, function() net.respawn_from_start:FireServer() end)
		end)

		return function()
			cleanup()
			cleanup2()
		end
	end, {})

	return React.createElement('Frame', {
		key = 'bar',
		BackgroundColor3 = SnowTheme.bars.background,
		Size = UDim2.fromScale(1, 1)
	}, {
		React.createElement(UIStrokeScale, {Thickness = UDim.new(.1), Color = SnowTheme.strokes.medium}, {}),
		React.createElement('UICorner', {CornerRadius = UDim.new(1)}, {}),

		React.createElement('Frame', {
			key = 'fill',
			Size = fill,
			BackgroundColor3 = barColor
		}, {
			React.createElement('UICorner', {CornerRadius = UDim.new(1)}, {}),
			React.createElement('UIGradient', {Rotation = 90, Color = ColorSequence.new(barColor, darker)})
		}),

		React.createElement(StyledText, {
			key = 'timer',
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.98, 0.8),
			Text = timer,
			AutoLocalize = false,
			Thickness = UDim.new(.1)
		}),

		React.createElement(StyledText, {
			key = 'text',
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, -0.15),
			Size = UDim2.fromScale(0.98, 0.6),
			Text = 'YOU WILL RESPAWN AND LOSE THE DISCOUNT!',
			TextColor3 = SnowTheme.text.primary,
			Thickness = UDim.new(.1)
		}),
	})
end

local function DiscountSticker()
	local rot, setRot = React.useBinding(0)

	React.useEffect(function()
		local bind = game:GetService('RunService').RenderStepped:Connect(function(dt)
			setRot(rot:getValue() + dt * 50)
		end)

		-- Cleanup: disconnect when component unmounts
		return function()
			bind:Disconnect()
		end
	end, {})
	
	return React.createElement("Frame", {
		key = 'sticker-frame',
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(.5, .5),
		AnchorPoint = Vector2.new(.5,.5)
	}, {
		
		sticker = React.createElement("ImageLabel", {
			BackgroundTransparency = 1,
			Image = "rbxassetid://14615657325",
			Size = UDim2.fromScale(1, 1),
			Rotation = rot,
		}, {
			uIAspectRatioConstraint = React.createElement("UIAspectRatioConstraint", {
				DominantAxis = Enum.DominantAxis.Height,
			}),
		}),
		
		text = React.createElement(StyledText, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 0.3),
				Text = "-50%",
				Thickness = UDim.new(.6)
		}),
		
	})
end

local function DeadApp(props: {deadcontext: () -> boolean})
	local deadcontext = props.deadcontext or useDead
	local dead = deadcontext()
	local udim, udimMotion = useMotion(UDim2.fromScale(.5, 1.5))
	local udim2, udim2Motion = useMotion(UDim2.fromScale(.5, 1.5))
	local opacity, opacityMotion = useMotion(1)

	-- Use state instead of global variable for debounce (fixes thread-safety issue)
	local debounce, setDebounce = React.useState(false)

	local revives = globals.editorSafe(0, function() return ps.LocalPlayer:GetAttribute('revives') end)
	local hasSave = globals.editorSafe(true, function() return ps.LocalPlayer:GetAttribute('savepoint') end)
	local hasCheck = globals.editorSafe(true, function() return ps.LocalPlayer:GetAttribute('checkpoint') end)

	-- Memoized click handlers to prevent re-renders
	local handleSavepoint = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function() net.respawn_from_save:FireServer() end)
	end, {debounce})

	local handleRestart = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function() net.respawn_from_start:FireServer() end)
	end, {debounce})

	local handleNode = React.useCallback(function()
		if debounce then return end
		setDebounce(true)
		task.delay(1, function() setDebounce(false) end)
		globals.editorSafe(nil, function()
			-- Send the server's node (same one camera shows) for revive
			-- Fall back to clientNode if server node not available
			local nodeNum = ps.LocalPlayer:GetAttribute('node') or ps.LocalPlayer:GetAttribute('clientNode')
			net.respawn_from_node:FireServer(nodeNum)
		end)
	end, {debounce})

	React.useEffect(function()
		local blur = globals.editorSafe({Destroy = function()end} :: typeof(Instance :: BlurEffect), function()
			return Instance.new('BlurEffect', game:GetService('Lighting'))
		end)
		blur.Size = 0

		if not dead then
			opacityMotion:linear(1, 1)
			udimMotion:linear(UDim2.fromScale(.5, 1.5))
			udim2Motion:linear(UDim2.fromScale(.5, 1.5))
			
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		else
			opacityMotion:linear(.3, .5)
			udimMotion:spring(UDim2.fromScale(.5, .5), {
				mass = 10,
				tension = 100,
				friction = 60
			})
			udim2Motion:spring(UDim2.fromScale(.5, .9), {
				mass = 10,
				tension = 100,
				friction = 60
			})
			blur.Size = 12
			
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
			end)
		end

		return function()
			blur:Destroy()
			blur = nil
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		end

	end, {dead})

	if not dead then return end

	return React.createElement("Frame", {
		key = 'bg',
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = opacity,
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
	}, {
		React.createElement("Frame", {
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(.5, .5),
			Size = UDim2.fromScale(.8, .4),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = udim
		}, {
			React.createElement('UIListLayout', {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(.05, 0),
				Wraps = true,
			}),
			
			-- Savepoint button (glacial gold)
			if hasSave then React.createElement(StyledButton, {
				Size = UDim2.fromScale(.447, .5),
				onClick = handleSavepoint,
			}, {
					React.createElement(StyledFrame, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						color1 = SnowTheme.colors.glacial.gold,
						color2 = SnowTheme.colors.glacial.goldLight,
					}, {
						React.createElement('UIListLayout', {
							FillDirection = Enum.FillDirection.Horizontal,	
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							Padding = UDim.new(.01,0),
						}),

						React.createElement("ImageLabel", {
							BackgroundTransparency = 1,
							Size = UDim2.fromScale(.483, .483),
							Image = img.point,
							ScaleType = Enum.ScaleType.Fit,
							SizeConstraint = Enum.SizeConstraint.RelativeYY,
						}),

						React.createElement(StyledText, {
							Size = UDim2.fromScale(.715, .52),
							Text = 'USE SAVEPOINT',
							Thickness = UDim.new(.3)
						})
					}),
				}) else nil,
			
			-- Checkpoint/Restart button (icy blue)
			React.createElement(StyledButton, {
				Size = UDim2.fromScale(.447, .5),
				onClick = handleRestart,
			}, {
				React.createElement(StyledFrame, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.icyBlue.dark,
					color2 = SnowTheme.colors.icyBlue.light,
				}, {
					React.createElement('UIListLayout', {
						FillDirection = Enum.FillDirection.Horizontal,	
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(.01,0),
					}),

					React.createElement("ImageLabel", {
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(.483, .483),
						Image = if hasCheck then img.flag else img.reset,
						ScaleType = Enum.ScaleType.Fit,
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
					}),

					React.createElement(StyledText, {
						Size = UDim2.fromScale(.715, .52),
						Text = if hasCheck then 'USE CHECKPOINT' else 'RESTART',
						Thickness = UDim.new(.3)
					})
				}),
			}),
			
			-- Revive button (icy teal)
			React.createElement(StyledButton, {
				Size = UDim2.fromScale(.447, .5),
				onClick = handleNode,
			}, {
				React.createElement(StyledFrame, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					color1 = SnowTheme.colors.icyTeal.dark,
					color2 = SnowTheme.colors.icyTeal.light,
				}, {
					React.createElement('UIListLayout', {
						FillDirection = Enum.FillDirection.Horizontal,	
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(.01,0),
					}),
					
					React.createElement("ImageLabel", {
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(.483, .483),
						Image = img.heart,
						ScaleType = Enum.ScaleType.Fit,
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
					}),

					React.createElement(StyledText, {
						Size = UDim2.fromScale(.715, .52),
						Text = 'REVIVE',
						Thickness = UDim.new(.3)
					})
				}),
				
				if revives > 0 then
					React.createElement(StyledText, {
						key = 'revive amount',
						AnchorPoint = Vector2.new(.5, .5),
						Position = UDim2.fromScale(.93, .05),
						Size = UDim2.fromScale(.38, .38),
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
						Text = `({revives})`,
						Rotation = 12,
						Thickness = UDim.new(.6),
					})
				else
					React.createElement("Frame", {
						BackgroundTransparency = 1,
						AnchorPoint = Vector2.new(.5, .5),
						Position = UDim2.fromScale(.9, 0),
						Size = UDim2.fromScale(.7, .7),
						SizeConstraint = Enum.SizeConstraint.RelativeYY
					}, {
					React.createElement(DiscountSticker, {})	
				}),
			})
			
		}),

		React.createElement("Frame", {
			key = 'fillbar',
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(.5, 1),
			Size = UDim2.fromScale(1, .05),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = udim2
		}, {
			bar = React.createElement(UnfillBar, {color = Color3.new(1)}, {})
		})
	})
end

return DeadApp
