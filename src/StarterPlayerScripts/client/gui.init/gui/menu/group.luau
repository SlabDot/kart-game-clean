--[[
	group.luau

	Group join modal - shows group link and rewards for joining
	Styled to match daily rewards panel
]]

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local GroupService = game:GetService('GroupService')
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local karts = require(rs.karts)

local UIStrokeScale = require('../components/uistrokescale')
local useMotion = require('../react-hooks/useMotion')

-- Get police kart image
local policeKart = karts.police
local REWARD_IMAGE = policeKart and policeKart.image or img.kart_placeholder

-- Snowy Color Palette (matching timerewards)
local Snow = {
	darkBlue = Color3.fromRGB(25, 35, 55),
	mediumBlue = Color3.fromRGB(35, 50, 75),
	lightBlue = Color3.fromRGB(50, 70, 100),
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),
	green = Color3.fromRGB(70, 150, 110),
	greenLight = Color3.fromRGB(100, 180, 140),
	gold = Color3.fromRGB(180, 155, 90),
	goldLight = Color3.fromRGB(210, 190, 130),
	closeRed = Color3.fromRGB(180, 100, 110),
	closeRedLight = Color3.fromRGB(210, 140, 150),
	claimGreen = Color3.fromRGB(80, 170, 120),
	claimGreenLight = Color3.fromRGB(115, 200, 155),
	disabled = Color3.fromRGB(70, 80, 95),
	disabledLight = Color3.fromRGB(95, 105, 120),
	joinBlue = Color3.fromRGB(70, 130, 180),
	joinBlueLight = Color3.fromRGB(100, 165, 215),
}

local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

-- Snowflakes animation
local function Snowflakes()
	local flakeRefs = {}
	for i = 1, 12 do
		flakeRefs[i] = React.useRef(nil) :: {current: Frame?}
	end

	React.useEffect(function()
		local startTime = tick()
		local connection = RunService.RenderStepped:Connect(function()
			local elapsed = tick() - startTime
			for i, ref in ipairs(flakeRefs) do
				if ref.current then
					local seed = i * 1.4
					local x = 0.05 + ((i - 1) % 6) * 0.15 + math.sin(elapsed * 0.3 + seed) * 0.02
					local y = (elapsed * 0.025 + seed * 0.08) % 1.1 - 0.05
					local alpha = 1 - math.abs(y - 0.5) * 1.6
					ref.current.Position = UDim2.fromScale(x, y)
					ref.current.BackgroundTransparency = 0.55 + (1 - math.max(0, alpha)) * 0.45
				end
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	local flakes = {}
	for i = 1, 12 do
		local size = 0.008 + (i % 4) * 0.004
		flakes["f" .. i] = React.createElement('Frame', {
			ref = flakeRefs[i],
			Size = UDim2.fromScale(size, size * 1.8),
			Position = UDim2.fromScale(0.1, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Snow.snowWhite,
			BackgroundTransparency = 0.6,
			ZIndex = 2,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end
	return React.createElement(React.Fragment, {}, flakes)
end

-- Close button (top right of header)
local function CloseButton(props: { onActivated: () -> () })
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		setIsHovered(true)
		buttonScaleMotion:tween(1.1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local c1 = isHovered and Snow.closeRed:Lerp(Color3.new(1, 1, 1), 0.15) or Snow.closeRed
	local c2 = isHovered and Snow.closeRedLight:Lerp(Color3.new(1, 1, 1), 0.15) or Snow.closeRedLight

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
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
		React.createElement("UIGradient", {
			Color = ColorSequence.new(c1, c2),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.08, 2),
			Color = Snow.frost,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.6, 0.6),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "X",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.GothamBold,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

-- Action button
local function ActionButton(props: {
	text: string,
	color1: Color3,
	color2: Color3,
	disabled: boolean?,
	onActivated: () -> (),
})
	local isHovered, setIsHovered = React.useState(false)
	local buttonScale, buttonScaleMotion = useMotion(1)

	local function onHoverStart()
		if props.disabled then return end
		setIsHovered(true)
		buttonScaleMotion:tween(1.05, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local function onHoverEnd()
		setIsHovered(false)
		buttonScaleMotion:tween(1, { time = 0.15, style = Enum.EasingStyle.Quad })
	end

	local c1 = props.disabled and Snow.disabled or props.color1
	local c2 = props.disabled and Snow.disabledLight or props.color2
	if isHovered and not props.disabled then
		c1 = c1:Lerp(Color3.new(1, 1, 1), 0.12)
		c2 = c2:Lerp(Color3.new(1, 1, 1), 0.12)
	end

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
		[React.Event.Activated] = function()
			if not props.disabled then
				playClick()
				props.onActivated()
			end
		end,
		[React.Event.MouseEnter] = onHoverStart,
		[React.Event.MouseLeave] = onHoverEnd,
	}, {
		React.createElement("UIScale", { Scale = buttonScale }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new(c1, c2),
			Rotation = 90,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.05, 2),
			Color = isHovered and Snow.snowWhite or Snow.frost,
		}),
		React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.9, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = props.text,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
			ZIndex = 2,
		}, {
			React.createElement(UIStrokeScale, {
				Color = Snow.darkBlue,
				Thickness = UDim.new(0.12, 1),
			}),
		}),
	})
end

function GroupApp(props: {onExit: () -> ()})
	local inGroup, setInGroup = React.useState(false)
	local claimed, setClaimed = React.useState(false)
	local groupId, setGroupId = React.useState(0)
	local loading, setLoading = React.useState(true)
	local claiming, setClaiming = React.useState(false)

	-- Check group status on mount
	React.useEffect(function()
		globals.editorSafe(nil, function()
			task.spawn(function()
				local result = net.check_group:InvokeServer()
				if result then
					setInGroup(result.inGroup)
					setClaimed(result.claimed)
					setGroupId(result.groupId)
				end
				setLoading(false)
			end)
		end)

		-- Editor fallback
		if globals.isEditor then
			setLoading(false)
		end
	end, {})

	-- Claim reward handler
	local function claimReward()
		if claiming or claimed or not inGroup then return end

		setClaiming(true)
		globals.editorSafe(nil, function()
			task.spawn(function()
				local result = net.claim_group_reward:InvokeServer()
				if result and result.success then
					setClaimed(true)
				end
				setClaiming(false)
			end)
		end)
	end

	-- Open group join prompt
	local function openGroupPage()
		if groupId == 0 then
			warn("[Group] Group ID not set")
			return
		end

		globals.editorSafe(nil, function()
			task.spawn(function()
				local success, result = pcall(function()
					return GroupService:PromptJoinAsync(groupId)
				end)

				if success then
					if result == Enum.GroupMembershipStatus.Joined then
						setInGroup(true)
					elseif result == Enum.GroupMembershipStatus.AlreadyMember then
						setInGroup(true)
					end
				end

				-- Refresh group status after prompt
				task.delay(1, function()
					local serverResult = net.check_group:InvokeServer()
					if serverResult then
						setInGroup(serverResult.inGroup)
						setClaimed(serverResult.claimed)
					end
				end)
			end)
		end)
	end

	return React.createElement('Frame', {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.55, 0.7),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		React.createElement("UISizeConstraint", {
			MaxSize = Vector2.new(600, 500),
		}),
		React.createElement("UIAspectRatioConstraint", { AspectRatio = 1.2 }),
		React.createElement("UICorner", { CornerRadius = UDim.new(0.03, 0) }),
		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Snow.mediumBlue),
				ColorSequenceKeypoint.new(1, Snow.darkBlue),
			}),
			Rotation = 180,
		}),
		React.createElement(UIStrokeScale, {
			Thickness = UDim.new(0.008, 2),
			Color = Snow.frost,
		}),

		snowflakes = React.createElement(Snowflakes),

		-- ===== HEADER BAR =====
		header = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.12),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = Snow.darkBlue,
			ZIndex = 10,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.15, 0) }),

			-- Title (center)
			title = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.7, 0.6),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = "JOIN OUR GROUP!",
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 11,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Snow.darkBlue,
					Thickness = UDim.new(0.1, 1),
				}),
			}),

			-- Close button (right side)
			closeContainer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.08, 0.75),
				Position = UDim2.fromScale(0.96, 0.5),
				AnchorPoint = Vector2.new(1, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(CloseButton, {
					onActivated = props.onExit,
				}),
			}),
		}),

		-- ===== MAIN CONTENT =====
		content = React.createElement("Frame", {
			Size = UDim2.fromScale(0.9, 0.65),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			-- Subtitle
			subtitle = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.1),
				Position = UDim2.fromScale(0.5, 0.02),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				Text = "Join for a FREE exclusive kart!",
				TextColor3 = Snow.goldLight,
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 5,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Snow.darkBlue,
					Thickness = UDim.new(0.1, 1),
				}),
			}),

			-- Reward card
			rewardCard = React.createElement("Frame", {
				Size = UDim2.fromScale(0.5, 0.65),
				Position = UDim2.fromScale(0.5, 0.52),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
			}, {
				React.createElement("UICorner", { CornerRadius = UDim.new(0.08, 0) }),
				React.createElement("UIGradient", {
					Color = ColorSequence.new(Snow.gold, Snow.goldLight),
					Rotation = 90,
				}),
				React.createElement(UIStrokeScale, {
					Thickness = UDim.new(0.03, 2),
					Color = Snow.frost,
				}),

				-- FREE tag
				freeTag = React.createElement("Frame", {
					Size = UDim2.fromScale(0.35, 0.12),
					Position = UDim2.fromScale(0.5, 0.08),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Snow.claimGreen,
					ZIndex = 10,
				}, {
					React.createElement("UICorner", { CornerRadius = UDim.new(0.4, 0) }),
					React.createElement("UIGradient", {
						Color = ColorSequence.new(Snow.claimGreenLight, Snow.claimGreen),
						Rotation = 90,
					}),
					React.createElement("TextLabel", {
						Size = UDim2.fromScale(0.9, 0.8),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Text = "FREE!",
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
						ZIndex = 11,
					}, {
						React.createElement(UIStrokeScale, {
							Color = Snow.darkBlue,
							Thickness = UDim.new(0.12, 1),
						}),
					}),
				}),

				-- Reward image
				image = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(0.8, 0.55),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = REWARD_IMAGE,
					ScaleType = Enum.ScaleType.Fit,
					ZIndex = 5,
				}),

				-- Reward label
				label = React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.9, 0.12),
					Position = UDim2.fromScale(0.5, 0.9),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = "Police Mobile",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
					ZIndex = 5,
				}, {
					React.createElement(UIStrokeScale, {
						Color = Snow.darkBlue,
						Thickness = UDim.new(0.12, 1),
					}),
				}),
			}),

			-- Instructions
			instructions = React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.9, 0.08),
				Position = UDim2.fromScale(0.5, 0.92),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = if inGroup and not claimed then "Click to claim your free kart!"
					elseif not inGroup then "Join our Roblox group to unlock!"
					else "Thank you for joining!",
				TextColor3 = Snow.frost,
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
				ZIndex = 5,
			}, {
				React.createElement(UIStrokeScale, {
					Color = Snow.darkBlue,
					Thickness = UDim.new(0.08, 1),
				}),
			}),
		}),

		-- ===== FOOTER BAR =====
		footer = React.createElement("Frame", {
			Size = UDim2.fromScale(1, 0.14),
			Position = UDim2.fromScale(0, 1),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = Snow.darkBlue,
			ZIndex = 10,
		}, {
			React.createElement("UICorner", { CornerRadius = UDim.new(0.2, 0) }),

			-- Action button (centered)
			buttonContainer = React.createElement("Frame", {
				Size = UDim2.fromScale(0.5, 0.7),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(ActionButton, {
					text = if loading then "Loading..."
						elseif claimed then "CLAIMED!"
						elseif claiming then "Claiming..."
						elseif inGroup then "CLAIM REWARD"
						else "JOIN GROUP",
					color1 = if claimed then Snow.disabled
						elseif inGroup then Snow.claimGreen
						else Snow.joinBlue,
					color2 = if claimed then Snow.disabledLight
						elseif inGroup then Snow.claimGreenLight
						else Snow.joinBlueLight,
					disabled = loading or claimed or claiming,
					onActivated = if inGroup then claimReward else openGroupPage,
				}),
			}),
		}),
	})
end

return GroupApp
