local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local mps = game:GetService('MarketplaceService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local shopConfig = require(rs.shopConfig)

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')
local SnowTheme = require('../components/snowTheme')

type FetchResult = {
	success: boolean,
	reward: string?
}

local rewards = {'none','spin','revive','savepoint'}

-- Reward display info (snow themed)
local rewardInfo = {
	none = { text = "Nothing!", icon = img.shock, color = SnowTheme.colors.frosted.gray },
	spin = { text = "+1 Spin!", icon = img.spins, color = SnowTheme.colors.icyBlue.medium },
	revive = { text = "+1 Revive!", icon = img.heart, color = SnowTheme.colors.frosted.rose },
	savepoint = { text = "+1 SavePoint!", icon = img.point, color = SnowTheme.colors.glacial.gold },
}

-- Flashy reward popup component with animations
function RewardPopup(props: {reward: string?, onClose: () -> ()})
	if not props.reward then return nil end

	local info = rewardInfo[props.reward] or rewardInfo.none
	local isWin = props.reward ~= 'none'

	-- Animation states
	local scale, scaleMotion = useMotion(0)
	local iconScale, iconScaleMotion = useMotion(0)
	local glowSize, glowSizeMotion = useMotion(1)
	local iconRotation, iconRotationMotion = useMotion(0)
	local bgTransparency, bgTransparencyMotion = useMotion(1)
	local claimButtonScale, claimButtonScaleMotion = useMotion(0)
	local claimButtonGlow, claimButtonGlowMotion = useMotion(0)

	-- Close with animation helper
	local function closeWithAnimation()
		scaleMotion:tween(0, { time = 0.15, style = Enum.EasingStyle.Back, direction = Enum.EasingDirection.In })
		bgTransparencyMotion:tween(1, { time = 0.2 })
		task.delay(0.2, props.onClose)
	end

	React.useEffect(function()
		-- Play sound
		globals.editorSafe(nil, function()
			local sound = game:GetService("SoundService"):FindFirstChild(isWin and "reward_win" or "reward_lose")
			if sound then sound:Play() end
		end)

		-- Animate in sequence
		bgTransparencyMotion:tween(0.4, { time = 0.2, style = Enum.EasingStyle.Quad })

		task.delay(0.1, function()
			-- Pop in the main frame with bounce
			scaleMotion:tween(1.1, { time = 0.3, style = Enum.EasingStyle.Back, direction = Enum.EasingDirection.Out })
			task.delay(0.3, function()
				scaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
			end)
		end)

		task.delay(0.35, function()
			-- Pop in the icon with extra bounce
			iconScaleMotion:tween(1.3, { time = 0.25, style = Enum.EasingStyle.Back, direction = Enum.EasingDirection.Out })
			task.delay(0.25, function()
				iconScaleMotion:tween(1, { time = 0.1, style = Enum.EasingStyle.Quad })
			end)

			-- Spin icon if won
			if isWin then
				iconRotationMotion:tween(360, { time = 0.5, style = Enum.EasingStyle.Quad, direction = Enum.EasingDirection.Out })
			end
		end)

		-- Pop in claim button after icon
		task.delay(0.6, function()
			claimButtonScaleMotion:tween(1.1, { time = 0.2, style = Enum.EasingStyle.Back, direction = Enum.EasingDirection.Out })
			task.delay(0.2, function()
				claimButtonScaleMotion:tween(1, { time = 0.1, style = Enum.EasingStyle.Quad })
			end)
		end)

		-- Pulsing glow effect
		local glowLoop
		task.delay(0.5, function()
			local pulseUp = true
			glowLoop = task.spawn(function()
				while true do
					if pulseUp then
						glowSizeMotion:tween(1.25, { time = 0.6, style = Enum.EasingStyle.Sine })
						claimButtonGlowMotion:tween(1, { time = 0.6, style = Enum.EasingStyle.Sine })
					else
						glowSizeMotion:tween(1.05, { time = 0.6, style = Enum.EasingStyle.Sine })
						claimButtonGlowMotion:tween(0, { time = 0.6, style = Enum.EasingStyle.Sine })
					end
					pulseUp = not pulseUp
					task.wait(0.6)
				end
			end)
		end)

		return function()
			if glowLoop then task.cancel(glowLoop) end
		end
	end, {props.reward})

	-- Create sparkle/star decorations for wins (snow themed - snowflakes!)
	local sparkles = {}
	local sparkleColors = {
		SnowTheme.colors.icyBlue.light,
		SnowTheme.colors.snow.soft,
		SnowTheme.colors.icyTeal.light,
		SnowTheme.colors.snow.pure,
	}
	if isWin then
		for i = 1, 8 do
			local angle = (i - 1) * 45
			local radius = 0.55
			local x = 0.5 + math.cos(math.rad(angle)) * radius
			local y = 0.5 + math.sin(math.rad(angle)) * radius
			sparkles["sparkle" .. i] = React.createElement('TextLabel', {
				Text = '❄',
				Size = UDim2.fromScale(0.08, 0.08),
				Position = UDim2.fromScale(x, y),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				TextColor3 = sparkleColors[(i % #sparkleColors) + 1],
				TextScaled = true,
				Font = Enum.Font.GothamBold,
				ZIndex = 106,
				Rotation = angle + 45,
			})
		end
	end

	-- Get screen size to make truly fullscreen overlay
	local camera = workspace.CurrentCamera
	local viewportSize = camera and camera.ViewportSize or Vector2.new(1920, 1080)

	-- Full screen overlay using absolute pixel sizing
	return React.createElement('Frame', {
		Size = UDim2.fromOffset(viewportSize.X, viewportSize.Y),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = bgTransparency,
		ZIndex = 100,
	}, {
		-- Click background to close
		clickCatcher = React.createElement('TextButton', {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = '',
			ZIndex = 101,
			[React.Event.MouseButton1Click] = closeWithAnimation,
		}),

		-- Main popup container with scale animation
		popup = React.createElement('Frame', {
			Size = UDim2.fromScale(0.4, 0.35),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 102,
		}, {
			React.createElement('UIScale', {
				Scale = scale,
			}),
			React.createElement('UIAspectRatioConstraint', {
				AspectRatio = 1.3,
			}),

			-- Outer glow pulse
			outerGlow = React.createElement('Frame', {
				Size = UDim2.fromScale(glowSize, glowSize),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = info.color,
				BackgroundTransparency = 0.7,
				ZIndex = 102,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.2),
				}),
			}),

			-- Main colored frame
			mainFrame = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = info.color,
				ZIndex = 103,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.12),
				}),
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.7, 0.7)),
					}),
					Rotation = 90,
				}),
				React.createElement('UIStroke', {
					Thickness = 4,
					Color = Color3.new(1, 1, 1),
					Transparency = 0.3,
				}),

				-- Inner darker frame
				innerFrame = React.createElement('Frame', {
					Size = UDim2.fromScale(0.94, 0.92),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Color3.new(
						info.color.R * 0.5,
						info.color.G * 0.5,
						info.color.B * 0.5
					),
					ZIndex = 104,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(0.1),
					}),
					React.createElement('UIGradient', {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
							ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.7, 0.7)),
						}),
						Rotation = 90,
					}),

					-- Header with glow
					header = React.createElement('TextLabel', {
						Text = isWin and '🎉 YOU WON! 🎉' or '😢 OH NO!',
						Size = UDim2.fromScale(1, 0.22),
						Position = UDim2.fromScale(0.5, 0.13),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						TextColor3 = isWin and Color3.new(1, 1, 0.3) or Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.GothamBlack,
						ZIndex = 105,
					}, {
						React.createElement('UIStroke', {
							Thickness = 3,
							Color = Color3.new(0, 0, 0),
						}),
					}),

					-- Reward icon container with animation
					iconContainer = React.createElement('Frame', {
						Size = UDim2.fromScale(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						ZIndex = 105,
						SizeConstraint = Enum.SizeConstraint.RelativeYY,
					}, {
						React.createElement('UIScale', {
							Scale = iconScale,
						}),
						React.createElement('UIAspectRatioConstraint', {
							AspectRatio = 1,
						}),

						icon = React.createElement('ImageLabel', {
							Image = info.icon,
							Size = UDim2.fromScale(1, 1),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							BackgroundTransparency = 1,
							ZIndex = 105,
							Rotation = iconRotation,
							ScaleType = Enum.ScaleType.Fit,
						}),
					}),

					-- Reward text
					rewardText = React.createElement('TextLabel', {
						Text = info.text,
						Size = UDim2.fromScale(1, 0.18),
						Position = UDim2.fromScale(0.5, 0.85),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.GothamBlack,
						ZIndex = 105,
					}, {
						React.createElement('UIStroke', {
							Thickness = 2,
							Color = Color3.new(0, 0, 0),
						}),
					}),

					-- Sparkles for wins
					table.unpack((function()
						local arr = {}
						for k, v in sparkles do
							table.insert(arr, v)
						end
						return arr
					end)()),
				}),
			}),

			-- Icy teal CLAIM button below the popup
			claimButton = React.createElement('Frame', {
				Size = UDim2.fromScale(0.5, 0.18),
				Position = UDim2.fromScale(0.5, 1.15),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 106,
			}, {
				React.createElement('UIScale', {
					Scale = claimButtonScale,
				}),

				-- Outer glow (icy teal)
				glow = React.createElement('Frame', {
					Size = UDim2.fromScale(1.15, 1.4),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = SnowTheme.colors.icyTeal.light,
					BackgroundTransparency = claimButtonGlow:map(function(v) return 0.5 + (v * 0.3) end),
					ZIndex = 106,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(0.4),
					}),
				}),

				-- Main button (icy teal)
				button = React.createElement('TextButton', {
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = SnowTheme.colors.icyTeal.medium,
					Text = '',
					ZIndex = 107,
					[React.Event.MouseButton1Click] = closeWithAnimation,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(0.3),
					}),
					React.createElement('UIGradient', {
						Color = ColorSequence.new({
							ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
							ColorSequenceKeypoint.new(0.5, Color3.new(0.95, 0.95, 0.95)),
							ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.7, 0.7)),
						}),
						Rotation = 90,
					}),
					React.createElement('UIStroke', {
						Thickness = 3,
						Color = SnowTheme.darken(SnowTheme.colors.icyTeal.dark, 0.3),
					}),

					-- Inner darker frame (icy teal)
					inner = React.createElement('Frame', {
						Size = UDim2.fromScale(0.94, 0.8),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundColor3 = SnowTheme.colors.icyTeal.dark,
						ZIndex = 108,
					}, {
						React.createElement('UICorner', {
							CornerRadius = UDim.new(0.25),
						}),
						React.createElement('UIGradient', {
							Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
								ColorSequenceKeypoint.new(1, Color3.new(0.85, 0.85, 0.85)),
							}),
							Rotation = 90,
						}),

						-- CLAIM text
						text = React.createElement('TextLabel', {
							Text = 'CLAIM',
							Size = UDim2.fromScale(1, 1),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							BackgroundTransparency = 1,
							TextColor3 = Color3.new(1, 1, 1),
							TextScaled = true,
							Font = Enum.Font.GothamBlack,
							ZIndex = 109,
						}, {
							React.createElement('UIStroke', {
								Thickness = 2,
								Color = SnowTheme.darken(SnowTheme.colors.icyTeal.dark, 0.4),
							}),
						}),
					}),
				}),
			}),
		}),
	})
end

local slice = function(i: number) return (i-1)*90 end
local interval_spins = function(i: number, spins: number)
	local j = i%4 + 1 --[[next slice]]
	local from, to = slice(i)+1, slice(j)-1
	local interval = math.random(from, to + if from<to then 0 else 360)
	
	--[[
	print(rewards[i])
	print(from, to)
	print((360*spins + interval)%360)
	--]]
	
	return 360*spins + interval
end

function SpinsApp(props: {onExit: () -> ()})
	local spinsNum, setSpinsNum = React.useState(0)
	local rotation, rotatioMotion = useMotion(0)
	local clean: (() -> ())? = nil
	local showReward, setShowReward = React.useState(nil :: string?)

	-- Button hover/pulse animation
	local buttonScale, buttonScaleMotion = useMotion(1)
	local buttonGlow, buttonGlowMotion = useMotion(0)

	React.useEffect(function()
		local cnc: RBXScriptConnection?

		globals.editorSafe(nil, function()
			cnc = ps.LocalPlayer:GetAttributeChangedSignal('spins'):Connect(function()
				setSpinsNum(ps.LocalPlayer:GetAttribute('spins') or 0)
			end)

			setSpinsNum(ps.LocalPlayer:GetAttribute('spins') or 0)
		end)

		-- Subtle pulse animation for button
		local running = true
		task.spawn(function()
			while running do
				buttonGlowMotion:tween(0.5, { time = 0.8, style = Enum.EasingStyle.Sine })
				task.wait(0.8)
				buttonGlowMotion:tween(0, { time = 0.8, style = Enum.EasingStyle.Sine })
				task.wait(0.8)
			end
		end)

		return function()
			running = false
			if clean then clean() end
			if cnc then cnc:Disconnect() end
		end
	end, {})

	-- Full screen container
	return React.createElement('Frame', {
		key = 'root',
		AnchorPoint = Vector2.new(.5,.5),
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(.5,.5),
		BackgroundTransparency = 1,
	}, {
		-- Close button - icy blue diamond close to wheel for mobile accessibility
		exit = React.createElement(StyledButton, {
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Size = UDim2.fromScale(.12, .12),
			Position = UDim2.fromScale(0.67, 0.15),
			AnchorPoint = Vector2.new(.5, .5),
			Rotation = 45,
			ZIndex = 50,
			onClick = props.onExit
		}, {
			React.createElement('Frame', {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = SnowTheme.colors.icyBlue.medium,
				ZIndex = 50,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.2),
				}),
				React.createElement('UIStroke', {
					Thickness = 3,
					Color = SnowTheme.colors.icyBlue.darker,
				}),
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.7, 0.7)),
					}),
					Rotation = 90,
				}),
				-- X using simple letter
				React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.8, 0.8),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = 'X',
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBlack,
					Rotation = -45,
					ZIndex = 51,
				}, {
					React.createElement('UIStroke', {
						Thickness = 2,
						Color = SnowTheme.colors.midnight.dark,
					}),
				}),
			})
		}),

		-- Wheel container - centered and large
		wheelContainer = React.createElement('Frame', {
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			AnchorPoint = Vector2.new(.5,.5),
			Size = UDim2.fromScale(.95, .95),
			Position = UDim2.fromScale(.5,.48),
			BackgroundTransparency = 1,
			ZIndex = 10,
		}, {
			arrow = React.createElement('ImageLabel', {
				Image = img.arrow,
				Size = UDim2.fromScale(.12,.12),
				AnchorPoint = Vector2.new(.5,.3),
				Position = UDim2.fromScale(.5, 0.02),
				BackgroundTransparency = 1,
				Rotation = 180,
				ZIndex = 15,
			}),

			wheel = React.createElement('Frame', {
				Size = UDim2.fromScale(.88,.88),
				AnchorPoint = Vector2.new(.5,.5),
				Position = UDim2.fromScale(.5, .45),
				BackgroundTransparency = 1,
			}, {
				React.createElement('ImageLabel', {
					Size = UDim2.fromScale(1,1),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.5,.5),
					Image = img.spinner,
					BackgroundTransparency = 1,
					Rotation = rotation,
				}, {
				none = React.createElement(StyledText, {
					Text = 'Nothing!',
					Size = UDim2.fromScale(.34,.064),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.25, .25),
					Rotation = -45,
				}),
				React.createElement('ImageLabel', {
					Image = img.shock,
					Size = UDim2.fromScale(.15,.15),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.5*.7,.5*.7),-- -x -y
					BackgroundTransparency = 1,
					Rotation = -45,
				}),
				
				spin = React.createElement(StyledText, {
					Text = '+1 Spin!',
					Size = UDim2.fromScale(.34,.064),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.25, .25*3),-- -x +y
					Rotation = -45*3,
				}),
				React.createElement('ImageLabel', {
					Image = img.spins,
					Size = UDim2.fromScale(.15,.15),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.5*.7,.5*1.3),
					BackgroundTransparency = 1,
					Rotation = -45*3,
				}),
				
				revive = React.createElement(StyledText, {
					Text = '+1 Revive!',
					Size = UDim2.fromScale(.34,.064),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.25*3, .25*3),-- +x -y
					Rotation = 45*3,
				}),
				React.createElement('ImageLabel', {
					Image = img.heart,
					Size = UDim2.fromScale(.15,.15),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.5*1.3,.5*1.3),
					BackgroundTransparency = 1,
					Rotation = 45*3,
				}),
				
				savepoint = React.createElement(StyledText, {
					Text = '+1 SavePoint!',
					Size = UDim2.fromScale(.34,.064),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.25*3, .25),-- +x +y
					Rotation = 45,
				}),
				
				React.createElement('ImageLabel', {
					Image = img.point,
					Size = UDim2.fromScale(.15,.15),
					AnchorPoint = Vector2.new(.5,.5),
					Position = UDim2.fromScale(.5*1.3,.5*.7),
					BackgroundTransparency = 1,
					Rotation = 45,
				}),
			}),
		}),

		-- Buttons container - 3 buttons in a row
		buttonsContainer = React.createElement('Frame', {
			Size = UDim2.fromScale(0.7, .12),
			AnchorPoint = Vector2.new(.5, .5),
			Position = UDim2.fromScale(.5, 0.92),
			BackgroundTransparency = 1,
			ZIndex = 30,
		}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0.02, 0),
				}),

				-- SPIN button (icy teal - main action)
				spinBtn = React.createElement('Frame', {
					Size = UDim2.fromScale(.32, 1),
					AnchorPoint = Vector2.new(0, 0),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
				}, {
					React.createElement('UIScale', { Scale = buttonScale }),
					React.createElement(StyledButton, {
						Size = UDim2.fromScale(1, 1),
						ZIndex = 31,
						onClick = function()
							if not rotatioMotion:isComplete() then return end
							if clean then clean() end

							buttonScaleMotion:tween(0.9, { time = 0.1, style = Enum.EasingStyle.Quad })
							task.delay(0.1, function()
								buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Back, direction = Enum.EasingDirection.Out })
							end)

							if spinsNum <= 0 then
								if globals.editorSafe(false, function()
										mps:PromptProductPurchase(ps.LocalPlayer, shopConfig.getItem("spin_1x").productId)
										return true
									end)
								then
									return
								end
							end

							local result: FetchResult = globals.editorSafe(
								{success = true, reward = rewards[math.random(1,#rewards)]},
								function()
									return net.request_spin:InvokeServer() :: FetchResult
								end
							)

							if not result.success or not result.reward then return end

							local wonReward = result.reward

							local rewardpos = (function()
								for i, r in rewards do
									if r == wonReward then
										return i
									end
								end
							end)()

							rotatioMotion:tween(
								interval_spins(rewardpos, math.random(8, 10)), {
									time = 5,
									style = Enum.EasingStyle.Quart,
									direction = Enum.EasingDirection.Out
								})
							local SoundService = game:GetService("SoundService")

							local sound = Instance.new("Sound")
							sound.SoundId = "rbxassetid://9128579655"
							sound.Volume = 1
							sound.Parent = SoundService
							sound:Play()
							clean = rotatioMotion:onComplete(function(rot)
								rotatioMotion:immediate(rot%360)
								sound:Destroy()
								setShowReward(wonReward)
							end)
						end,
					}, {
						React.createElement('Frame', {
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = SnowTheme.colors.icyTeal.dark,
							ZIndex = 31,
						}, {
							React.createElement('UICorner', { CornerRadius = UDim.new(0.3) }),
							React.createElement('UIStroke', {
								Thickness = 4,
								Color = SnowTheme.darken(SnowTheme.colors.icyTeal.dark, 0.3),
							}),
							inner = React.createElement('Frame', {
								Size = UDim2.fromScale(0.94, 0.82),
								Position = UDim2.fromScale(0.03, 0.09),
								AnchorPoint = Vector2.new(0, 0),
								BackgroundColor3 = SnowTheme.colors.icyTeal.light,
								ZIndex = 32,
							}, {
								React.createElement('UICorner', { CornerRadius = UDim.new(0.25) }),
								React.createElement('UIGradient', {
									Color = ColorSequence.new({
										ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
										ColorSequenceKeypoint.new(0.5, Color3.new(0.95, 1, 0.98)),
										ColorSequenceKeypoint.new(1, Color3.new(0.7, 0.9, 0.8)),
									}),
									Rotation = 90,
								}),
								text = React.createElement('TextLabel', {
									Size = UDim2.fromScale(0.9, 0.8),
									Position = UDim2.fromScale(0.5, 0.5),
									AnchorPoint = Vector2.new(0.5, 0.5),
									BackgroundTransparency = 1,
									Text = spinsNum > 0 and `SPIN ({spinsNum})` or 'BUY 1x',
									TextColor3 = Color3.new(1, 1, 1),
									TextScaled = true,
									Font = Enum.Font.GothamBlack,
									ZIndex = 33,
								}, {
									React.createElement('UIStroke', {
										Thickness = 2,
										Color = SnowTheme.darken(SnowTheme.colors.icyTeal.dark, 0.4),
									}),
								}),
							}),
						}),
					}),
				}),

				-- 3x button (glacial gold)
				buy3x = React.createElement('Frame', {
					Size = UDim2.fromScale(.32, 1),
					AnchorPoint = Vector2.new(0, 0),
					BackgroundTransparency = 1,
					LayoutOrder = 2,
				}, {
					React.createElement(StyledButton, {
						Size = UDim2.fromScale(1, 1),
						ZIndex = 31,
						onClick = function()
							globals.editorSafe(nil, function()
								local item = shopConfig.getItem("spin_3x")
								if item and item.productId > 0 then
									mps:PromptProductPurchase(ps.LocalPlayer, item.productId)
								end
							end)
						end,
					}, {
						React.createElement('Frame', {
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = SnowTheme.colors.glacial.gold,
							ZIndex = 31,
						}, {
							React.createElement('UICorner', { CornerRadius = UDim.new(0.3) }),
							React.createElement('UIStroke', {
								Thickness = 4,
								Color = SnowTheme.darken(SnowTheme.colors.glacial.gold, 0.3),
							}),
							inner = React.createElement('Frame', {
								Size = UDim2.fromScale(0.94, 0.82),
								Position = UDim2.fromScale(0.03, 0.09),
								AnchorPoint = Vector2.new(0, 0),
								BackgroundColor3 = SnowTheme.lighten(SnowTheme.colors.glacial.gold, 0.2),
								ZIndex = 32,
							}, {
								React.createElement('UICorner', { CornerRadius = UDim.new(0.25) }),
								React.createElement('UIGradient', {
									Color = ColorSequence.new({
										ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
										ColorSequenceKeypoint.new(0.5, Color3.new(1, 0.98, 0.9)),
										ColorSequenceKeypoint.new(1, Color3.new(0.9, 0.8, 0.6)),
									}),
									Rotation = 90,
								}),
								text = React.createElement('TextLabel', {
									Size = UDim2.fromScale(0.9, 0.8),
									Position = UDim2.fromScale(0.5, 0.5),
									AnchorPoint = Vector2.new(0.5, 0.5),
									BackgroundTransparency = 1,
									Text = 'BUY 3x',
									TextColor3 = Color3.new(1, 1, 1),
									TextScaled = true,
									Font = Enum.Font.GothamBlack,
									ZIndex = 33,
								}, {
									React.createElement('UIStroke', {
										Thickness = 2,
										Color = SnowTheme.darken(SnowTheme.colors.glacial.gold, 0.5),
									}),
								}),
							}),
						}),
					}),
				}),

				-- 5x button (frosted rose/purple)
				buy5x = React.createElement('Frame', {
					Size = UDim2.fromScale(.32, 1),
					AnchorPoint = Vector2.new(0, 0),
					BackgroundTransparency = 1,
					LayoutOrder = 3,
				}, {
					React.createElement(StyledButton, {
						Size = UDim2.fromScale(1, 1),
						ZIndex = 31,
						onClick = function()
							globals.editorSafe(nil, function()
								local item = shopConfig.getItem("spin_5x")
								if item and item.productId > 0 then
									mps:PromptProductPurchase(ps.LocalPlayer, item.productId)
								end
							end)
						end,
					}, {
						React.createElement('Frame', {
							Size = UDim2.fromScale(1, 1),
							BackgroundColor3 = SnowTheme.colors.frosted.violet,
							ZIndex = 31,
						}, {
							React.createElement('UICorner', { CornerRadius = UDim.new(0.3) }),
							React.createElement('UIStroke', {
								Thickness = 4,
								Color = SnowTheme.darken(SnowTheme.colors.frosted.violet, 0.3),
							}),
							inner = React.createElement('Frame', {
								Size = UDim2.fromScale(0.94, 0.82),
								Position = UDim2.fromScale(0.03, 0.09),
								AnchorPoint = Vector2.new(0, 0),
								BackgroundColor3 = SnowTheme.lighten(SnowTheme.colors.frosted.violet, 0.2),
								ZIndex = 32,
							}, {
								React.createElement('UICorner', { CornerRadius = UDim.new(0.25) }),
								React.createElement('UIGradient', {
									Color = ColorSequence.new({
										ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
										ColorSequenceKeypoint.new(0.5, Color3.new(0.98, 0.95, 1)),
										ColorSequenceKeypoint.new(1, Color3.new(0.8, 0.7, 0.9)),
									}),
									Rotation = 90,
								}),
								text = React.createElement('TextLabel', {
									Size = UDim2.fromScale(0.9, 0.8),
									Position = UDim2.fromScale(0.5, 0.5),
									AnchorPoint = Vector2.new(0.5, 0.5),
									BackgroundTransparency = 1,
									Text = 'BUY 5x',
									TextColor3 = Color3.new(1, 1, 1),
									TextScaled = true,
									Font = Enum.Font.GothamBlack,
									ZIndex = 33,
								}, {
									React.createElement('UIStroke', {
										Thickness = 2,
										Color = SnowTheme.darken(SnowTheme.colors.frosted.violet, 0.5),
									}),
								}),
							}),
						}),
					}),
				}),
			}),
		}),

		-- Reward popup
		rewardPopup = React.createElement(RewardPopup, {
			reward = showReward,
			onClose = function()
				setShowReward(nil)
			end,
		})
	})
end


return SpinsApp
