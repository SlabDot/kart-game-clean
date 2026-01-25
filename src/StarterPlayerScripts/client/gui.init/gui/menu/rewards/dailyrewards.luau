local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local Trove = require(rs.dependencies.Trove)
local Observers = require(rs.dependencies.Observers)
local rewards = require(rs.rewards)
local globals = require(rs.globals)

local StyledButton = require('../../components/styled-button')
local StyledFrame = require('../../components/styled-frame')
local StyledText = require('../../components/styled-text')
local useMotion = require('../../react-hooks/useMotion')

-- Timed reward times in minutes (for attribute lookup)
local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Pulsing notification badge showing count
local function NotificationBadge(props: {count: number?})
	local count = props.count or 0
	local scale, scaleMotion = useMotion(1)
	local rotation, rotationMotion = useMotion(0)

	React.useEffect(function()
		local running = true
		local threads: {thread} = {}

		local scaleThread = task.spawn(function()
			while running do
				scaleMotion:tween(1.3, { time = 0.4, style = Enum.EasingStyle.Sine })
				task.wait(0.4)
				scaleMotion:tween(1, { time = 0.4, style = Enum.EasingStyle.Sine })
				task.wait(0.4)
			end
		end)
		table.insert(threads, scaleThread)

		local rotationThread = task.spawn(function()
			while running do
				rotationMotion:tween(10, { time = 0.15, style = Enum.EasingStyle.Sine })
				task.wait(0.15)
				rotationMotion:tween(-10, { time = 0.15, style = Enum.EasingStyle.Sine })
				task.wait(0.15)
				rotationMotion:tween(0, { time = 0.1, style = Enum.EasingStyle.Sine })
				task.wait(0.6)
			end
		end)
		table.insert(threads, rotationThread)

		return function()
			running = false
			for _, thread in threads do
				task.cancel(thread)
			end
		end
	end, {})

	if count <= 0 then return nil end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.35, 0.7),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Rotation = rotation,
	}, {
		React.createElement('UIScale', {
			Scale = scale,
		}),
		circle = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 0.2, 0.2),
			ZIndex = 10,
		}, {
			React.createElement('UIAspectRatioConstraint'),
			React.createElement('UICorner', {
				CornerRadius = UDim.new(1, 0),
			}),
			React.createElement('UIStroke', {
				Thickness = 2,
				Color = Color3.new(1, 1, 1),
			}),
			React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.8, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(count),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				ZIndex = 11,
			}),
		}),
	})
end

-- Play button click sound locally
local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

-- Hook to get claimable timed rewards count
local function useClaimableTimedRewardsCount()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function checkRewards()
			globals.editorSafe(nil, function()
				local player = ps.LocalPlayer
				local sessionTime = player:GetAttribute('SessionTime') or 0

				local claimableCount = 0
				for _, requiredMinutes in TIMED_REWARD_MINUTES do
					local requiredSeconds = requiredMinutes * 60
					local claimed = player:GetAttribute('claimed_timed_rewards_' .. requiredMinutes)
					if sessionTime >= requiredSeconds and not claimed then
						claimableCount = claimableCount + 1
					end
				end
				setCount(claimableCount)
			end)
		end

		checkRewards()

		local connections = {}
		globals.editorSafe(nil, function()
			local sessionCnc = ps.LocalPlayer:GetAttributeChangedSignal('SessionTime'):Connect(checkRewards)
			table.insert(connections, sessionCnc)

			for _, requiredMinutes in TIMED_REWARD_MINUTES do
				local cnc = ps.LocalPlayer:GetAttributeChangedSignal('claimed_timed_rewards_' .. requiredMinutes):Connect(checkRewards)
				table.insert(connections, cnc)
			end
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
		end
	end, {})

	return count
end

local function formatTime(seconds)
	local hours = math.floor(seconds / 3600)
	local mins = math.floor((seconds % 3600) / 60)
	local secs = seconds % 60
	return string.format("%02d:%02d:%02d", hours, mins, secs)
end

-- Small reward item (Days 1-5) - square aspect ratio 1
local function SmallRewardItem(props: {
	day: number,
	image: string,
	title: string,
	color1: Color3,
	color2: Color3,
	isClaimed: boolean,
	isReady: boolean,
})
	local strokeColor = Color3.fromRGB(106, 106, 106)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.188, 0.619),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		[React.Event.Activated] = not props.isClaimed and props.isReady and function()
			playClick()
			net.claim_daily_reward:FireServer(props.day)
		end or nil,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1,
		}),

		React.createElement("UICorner", {
			CornerRadius = UDim.new(0, 8),
		}),

		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, props.color1),
				ColorSequenceKeypoint.new(1, props.color2),
			}),
			Rotation = 90,
		}),

		React.createElement("UIStroke", {
			Color = strokeColor,
			Thickness = 3.7,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, {
			React.createElement("UIGradient", {
				Rotation = 90,
			}),
		}),

		-- Day label at top
		dayLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.968, 0.389),
			Position = UDim2.fromScale(0.499, 0.000),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.isClaimed and "CLAIMED" or (props.isReady and "CLAIM!" or "Day " .. props.day),
			TextColor3 = props.isReady and not props.isClaimed and Color3.fromRGB(10, 255, 6) or (props.isClaimed and Color3.fromRGB(136, 136, 136) or Color3.new(1, 1, 1)),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Reward image
		rewardImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.872, 0.941),
			Position = UDim2.fromScale(0.496, 0.478),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = props.image,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UICorner", {
				CornerRadius = UDim.new(0.15, 0),
			}),
		}),

		-- Reward title at bottom
		titleLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.968, 0.389),
			Position = UDim2.fromScale(0.499, 0.805),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.title,
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),
	})
end

-- Day 6 large item (aspect ratio 1.96)
local function Day6Item(props: {
	isClaimed: boolean,
	isReady: boolean,
})
	local strokeColor = Color3.fromRGB(106, 106, 106)

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.485, 0.794),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		[React.Event.Activated] = not props.isClaimed and props.isReady and function()
			playClick()
			net.claim_daily_reward:FireServer(6)
		end or nil,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1.96,
		}),

		React.createElement("UICorner", {
			CornerRadius = UDim.new(0, 8),
		}),

		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(181, 23, 25)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 48, 62)),
			}),
			Rotation = 90,
		}),

		React.createElement("UIStroke", {
			Color = strokeColor,
			Thickness = 3.7,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, {
			React.createElement("UIGradient", {
				Rotation = 90,
			}),
		}),

		-- Day label
		dayLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.875, 0.616),
			Position = UDim2.fromScale(0.500, 0.020),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.isClaimed and "CLAIMED" or (props.isReady and "CLAIM!" or "DAY 6"),
			TextColor3 = props.isReady and not props.isClaimed and Color3.fromRGB(10, 255, 6) or Color3.fromRGB(136, 136, 136),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Money image (left)
		moneyImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.474, 0.977),
			Position = UDim2.fromScale(0.255, 0.441),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = "rbxassetid://75796066448245",
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UICorner", {
				CornerRadius = UDim.new(0.15, 0),
			}),
		}),

		-- Skip image (right)
		skipImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.312, 0.618),
			Position = UDim2.fromScale(0.761, 0.456),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = "rbxassetid://130231962816306",
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UICorner", {
				CornerRadius = UDim.new(0.15, 0),
			}),
			-- Second skip image
			React.createElement("ImageLabel", {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0.742, 0.490),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 5,
				Image = "rbxassetid://130231962816306",
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 1,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0.15, 0),
				}),
			}),
		}),

		-- Plus sign
		plusLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.614, 0.612),
			Position = UDim2.fromScale(0.531, 0.422),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "+",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Money label
		moneyLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.416, 0.296),
			Position = UDim2.fromScale(0.255, 0.758),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "$5,000",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Skips label
		skipsLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.414, 0.344),
			Position = UDim2.fromScale(0.759, 0.775),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "+3 Skips",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),
	})
end

-- Day 7 mystery item (rainbow gradient, aspect ratio 1.96)
local function Day7Item(props: {
	isClaimed: boolean,
	isReady: boolean,
})
	local rainbowGradient = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(217, 0, 255)),
		ColorSequenceKeypoint.new(0.145329, Color3.fromRGB(91, 0, 165)),
		ColorSequenceKeypoint.new(0.282007, Color3.fromRGB(0, 54, 249)),
		ColorSequenceKeypoint.new(0.429066, Color3.fromRGB(0, 252, 210)),
		ColorSequenceKeypoint.new(0.570934, Color3.fromRGB(26, 255, 0)),
		ColorSequenceKeypoint.new(0.700692, Color3.fromRGB(255, 234, 0)),
		ColorSequenceKeypoint.new(0.83737, Color3.fromRGB(255, 157, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
	})

	return React.createElement("TextButton", {
		Size = UDim2.fromScale(0.485, 0.794),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		AutoButtonColor = false,
		[React.Event.Activated] = not props.isClaimed and props.isReady and function()
			playClick()
			net.claim_daily_reward:FireServer(7)
		end or nil,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1.96,
		}),

		React.createElement("UICorner", {
			CornerRadius = UDim.new(0, 8),
		}),

		React.createElement("UIGradient", {
			Color = rainbowGradient,
			Rotation = 24,
		}),

		React.createElement("UIStroke", {
			Color = Color3.fromRGB(106, 106, 106),
			Thickness = 3.7,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, {
			React.createElement("UIGradient", {
				Color = rainbowGradient,
				Rotation = 24,
			}),
		}),

		-- Day label
		dayLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.875, 0.616),
			Position = UDim2.fromScale(0.500, 0.020),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = props.isClaimed and "CLAIMED" or (props.isReady and "CLAIM!" or "DAY 7"),
			TextColor3 = props.isReady and not props.isClaimed and Color3.fromRGB(10, 255, 6) or Color3.fromRGB(136, 136, 136),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Hidden reward image (only shown when claimed)
		props.isClaimed and React.createElement("ImageLabel", {
			Size = UDim2.fromScale(1.012, 2.008),
			Position = UDim2.fromScale(0.510, 0.529),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 0,
			Image = "rbxassetid://88247360504590",
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UICorner", {
				CornerRadius = UDim.new(0.15, 0),
			}),
		}),

		-- Mystery box image
		mysteryImage = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(1.012, 2.008),
			Position = UDim2.fromScale(0.510, 0.529),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Image = "rbxassetid://74226899409296",
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("UICorner", {
				CornerRadius = UDim.new(0.15, 0),
			}),
			-- ??? text
			React.createElement("TextLabel", {
				Size = UDim2.fromScale(0.551, 0.408),
				Position = UDim2.fromScale(0.487, 0.509),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 7,
				Text = "???",
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.FredokaOne,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 2.62,
				}),
				React.createElement("UIGradient", {
					Color = rainbowGradient,
					Rotation = 24,
				}),
				React.createElement("UIStroke", {
					Color = Color3.new(1, 1, 1),
					Thickness = 1.2,
				}, {
					React.createElement("UIGradient", {
						Rotation = -17,
					}),
				}),
			}),
		}),

		-- Airplane label (hidden until claimed)
		props.isClaimed and React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.773, 0.392),
			Position = UDim2.fromScale(0.500, 0.910),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "Airplane!",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 2.62,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),
	})
end

local function DailyRewardsApp(props: {onExit: ()->(), onTimeButton: ()->()})
	local timedRewardsCount = useClaimableTimedRewardsCount()
	local timeToNextDay, setTimeToNextDay = React.useState(0)
	local streak, setStreak = React.useState(0)
	local claimed1, setClaimed1 = React.useState(false)
	local claimed2, setClaimed2 = React.useState(false)
	local claimed3, setClaimed3 = React.useState(false)
	local claimed4, setClaimed4 = React.useState(false)
	local claimed5, setClaimed5 = React.useState(false)
	local claimed6, setClaimed6 = React.useState(false)
	local claimed7, setClaimed7 = React.useState(false)

	React.useEffect(function()
		local maid = Trove.new()

		globals.editorSafe(nil, function()
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "current_join_streak", function(newStreak: number)
				setStreak(newStreak or 0)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_1", function(claimed: boolean)
				setClaimed1(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_2", function(claimed: boolean)
				setClaimed2(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_3", function(claimed: boolean)
				setClaimed3(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_4", function(claimed: boolean)
				setClaimed4(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_5", function(claimed: boolean)
				setClaimed5(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_6", function(claimed: boolean)
				setClaimed6(claimed == true)
			end))
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_7", function(claimed: boolean)
				setClaimed7(claimed == true)
			end))
		end)

		-- Timer for next day countdown
		local running = true
		maid:Add(function() running = false end)
		task.spawn(function()
			while running do
				local now = os.time()
				local todayDate = os.date("!*t", now)
				local tomorrowMidnight = os.time({
					year = todayDate.year,
					month = todayDate.month,
					day = todayDate.day + 1,
					hour = 0,
					min = 0,
					sec = 0,
				})
				setTimeToNextDay(math.max(0, tomorrowMidnight - now))
				task.wait(1)
			end
		end)

		return function()
			maid:Destroy()
		end
	end, {})

	return React.createElement("Frame", {
		Size = UDim2.fromScale(0.518, 0.477),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	}, {
		React.createElement("UIAspectRatioConstraint", {
			AspectRatio = 1.67,
		}),

		React.createElement("UICorner", {
			CornerRadius = UDim.new(0, 8),
		}),

		React.createElement("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 60, 60)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 40, 40)),
			}),
			Rotation = -90,
		}),

		React.createElement("UIStroke", {
			Color = Color3.new(0, 0, 0),
			Thickness = 5.1,
		}),

		-- Calendar icon
		calendarIcon = React.createElement("ImageLabel", {
			Size = UDim2.fromScale(0.102, 0.187),
			Position = UDim2.fromScale(-0.046, -0.102),
			BackgroundTransparency = 1,
			Image = "rbxassetid://113553245769912",
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
		}),

		-- Title "Daily"
		titleLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.308, 0.164),
			Position = UDim2.fromScale(0.179, -0.020),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "Daily",
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 4,
			}),
		}),

		-- Close button
		closeButton = React.createElement("TextButton", {
			Size = UDim2.fromScale(0.200, 0.248),
			Position = UDim2.fromScale(1.003, -0.010),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Rotation = 45,
			Text = "",
			[React.Event.Activated] = function()
				playClick()
				props.onExit()
			end,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 1,
			}),
			React.createElement("Frame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Color3.new(1, 0.3, 0.3),
			}, {
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0.2, 0),
				}),
				React.createElement("UIStroke", {
					Color = Color3.fromRGB(26, 26, 26),
					Thickness = 4,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				React.createElement("UIGradient", {
					Rotation = -90,
				}),
				React.createElement("Frame", {
					Size = UDim2.fromScale(0.8, 0.8),
					Position = UDim2.fromScale(0.496, 0.503),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Color3.new(0.8, 0.2, 0.2),
					ZIndex = 10,
				}, {
					React.createElement("UICorner", {
						CornerRadius = UDim.new(0.2, 0),
					}),
					React.createElement("UIGradient", {
						Rotation = -90,
					}),
					React.createElement("TextLabel", {
						Size = UDim2.fromScale(1.082, 1),
						Position = UDim2.fromScale(-0.050, 0.009),
						BackgroundTransparency = 1,
						Rotation = -45,
						Text = "X",
						TextColor3 = Color3.new(1, 1, 1),
						TextScaled = true,
						Font = Enum.Font.FredokaOne,
					}, {
						React.createElement("UIStroke", {
							Color = Color3.fromRGB(26, 26, 26),
							Thickness = 2.24,
						}),
					}),
				}),
			}),
		}),

		-- Tab buttons (Daily, Time)
		tabButtons = React.createElement("Frame", {
			Size = UDim2.fromScale(0.533, 0.146),
			Position = UDim2.fromScale(0.680, -0.019),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0.050, 0),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Time button
			timeButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(0.423, 1.346),
				BackgroundColor3 = Color3.fromRGB(80, 80, 80),
				BorderSizePixel = 0,
				LayoutOrder = 1,
				[React.Event.Activated] = function()
					playClick()
					props.onTimeButton()
				end,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 3.04,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0, 8),
				}),
				React.createElement("UIGradient", {
					Rotation = -90,
				}),
				React.createElement("UIStroke", {
					Color = Color3.new(0, 0, 0),
					Thickness = 3.7,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.686, 0.842),
					Position = UDim2.fromScale(0.493, 0.491),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = "Time",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIAspectRatioConstraint", {
						AspectRatio = 2.74,
					}),
					React.createElement("UIStroke", {
						Color = Color3.new(0, 0, 0),
						Thickness = 3.1,
					}),
				}),
				React.createElement(NotificationBadge, {
					count = timedRewardsCount
				}),
			}),

			-- Daily button (active)
			dailyButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(0.423, 1.346),
				BackgroundColor3 = Color3.fromRGB(0, 170, 255),
				BorderSizePixel = 0,
				LayoutOrder = 2,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 3.04,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0, 8),
				}),
				React.createElement("UIGradient", {
					Rotation = -90,
				}),
				React.createElement("UIStroke", {
					Color = Color3.new(0, 0, 0),
					Thickness = 3.7,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.686, 0.842),
					Position = UDim2.fromScale(0.493, 0.491),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = "Daily",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIAspectRatioConstraint", {
						AspectRatio = 2.74,
					}),
					React.createElement("UIStroke", {
						Color = Color3.new(0, 0, 0),
						Thickness = 3.1,
					}),
				}),
			}),
		}),

		-- Content area with reward items
		contentArea = React.createElement("Frame", {
			Size = UDim2.fromScale(0.900, 0.871),
			Position = UDim2.fromScale(0.500, 0.485),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = -1,
		}, {
			React.createElement("UIListLayout", {
				Padding = UDim.new(-0.040, 0),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Top row (Days 1-5)
			topRow = React.createElement("Frame", {
				Size = UDim2.fromScale(1, 0.518),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
			}, {
				React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0.030, 0),
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				day1 = React.createElement(SmallRewardItem, {
					day = 1,
					image = "rbxassetid://114438300745940",
					title = "$500",
					color1 = Color3.fromRGB(15, 150, 0),
					color2 = Color3.fromRGB(0, 255, 17),
					isClaimed = claimed1,
					isReady = streak >= 1,
				}),
				day2 = React.createElement(SmallRewardItem, {
					day = 2,
					image = "rbxassetid://121440812569810",
					title = "CAR",
					color1 = Color3.fromRGB(255, 238, 0),
					color2 = Color3.fromRGB(255, 179, 0),
					isClaimed = claimed2,
					isReady = streak >= 2,
				}),
				day3 = React.createElement(SmallRewardItem, {
					day = 3,
					image = "rbxassetid://121493742335983",
					title = "+2 Spins",
					color1 = Color3.fromRGB(136, 0, 255),
					color2 = Color3.fromRGB(182, 108, 255),
					isClaimed = claimed3,
					isReady = streak >= 3,
				}),
				day4 = React.createElement(SmallRewardItem, {
					day = 4,
					image = "rbxassetid://138591455641847",
					title = "Explode",
					color1 = Color3.fromRGB(0, 174, 255),
					color2 = Color3.fromRGB(0, 89, 255),
					isClaimed = claimed4,
					isReady = streak >= 4,
				}),
				day5 = React.createElement(SmallRewardItem, {
					day = 5,
					image = "rbxassetid://116787931328566",
					title = "+2 Revive",
					color1 = Color3.fromRGB(225, 106, 255),
					color2 = Color3.fromRGB(181, 23, 173),
					isClaimed = claimed5,
					isReady = streak >= 5,
				}),
			}),

			-- Bottom row (Days 6-7)
			bottomRow = React.createElement("Frame", {
				Size = UDim2.fromScale(1, 0.518),
				BackgroundTransparency = 1,
				LayoutOrder = 2,
			}, {
				React.createElement("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0.070, 0),
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				day6 = React.createElement(Day6Item, {
					isClaimed = claimed6,
					isReady = streak >= 6,
				}),
				day7 = React.createElement(Day7Item, {
					isClaimed = claimed7,
					isReady = streak >= 7,
				}),
			}),
		}),

		-- Left side buttons (Skip Day, Claim All)
		leftButtons = React.createElement("Frame", {
			Size = UDim2.fromScale(0.233, 1),
			Position = UDim2.fromScale(-0.176, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			React.createElement("UIListLayout", {
				Padding = UDim.new(0.050, 0),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Skip Day button
			skipDayButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(1.113, 0.211),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				LayoutOrder = 1,
				[React.Event.Activated] = function()
					playClick()
					-- Skip day logic here
				end,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 3.04,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0, 8),
				}),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(83, 181, 9)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(98, 255, 98)),
					}),
					Rotation = 270,
				}),
				React.createElement("UIStroke", {
					Color = Color3.fromRGB(81, 81, 81),
					Thickness = 3.7,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.837, 0.889),
					Position = UDim2.fromScale(0.497, 0.487),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = "SKIP DAY",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIAspectRatioConstraint", {
						AspectRatio = 2.74,
					}),
					React.createElement("UIStroke", {
						Color = Color3.new(0, 0, 0),
						Thickness = 3.1,
					}),
				}),
			}),

			-- Claim All button
			claimAllButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(1.113, 0.211),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				LayoutOrder = 2,
				[React.Event.Activated] = function()
					playClick()
					-- Claim all logic here
				end,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 3.04,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0, 8),
				}),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 126, 253)),
						ColorSequenceKeypoint.new(0.141869, Color3.fromRGB(191, 102, 255)),
						ColorSequenceKeypoint.new(0.299308, Color3.fromRGB(94, 88, 255)),
						ColorSequenceKeypoint.new(0.449827, Color3.fromRGB(131, 255, 247)),
						ColorSequenceKeypoint.new(0.600346, Color3.fromRGB(150, 255, 126)),
						ColorSequenceKeypoint.new(0.742215, Color3.fromRGB(255, 246, 120)),
						ColorSequenceKeypoint.new(0.851211, Color3.fromRGB(255, 197, 131)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 49, 49)),
					}),
					Rotation = -151,
				}),
				React.createElement("UIStroke", {
					Color = Color3.fromRGB(35, 35, 35),
					Thickness = 3.7,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.987, 1.067),
					Position = UDim2.fromScale(0.499, 0.517),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = "CLAIM ALL",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIAspectRatioConstraint", {
						AspectRatio = 2.74,
					}),
					React.createElement("UIStroke", {
						Color = Color3.new(0, 0, 0),
						Thickness = 3.1,
					}),
				}),
			}),
		}),

		-- Timer text at bottom
		timerLabel = React.createElement("TextLabel", {
			Size = UDim2.fromScale(0.745, 0.149),
			Position = UDim2.fromScale(0.499, 0.996),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 7,
			Text = "Next rewards in: " .. formatTime(timeToNextDay),
			TextColor3 = Color3.new(1, 1, 1),
			TextScaled = true,
			Font = Enum.Font.FredokaOne,
		}, {
			React.createElement("UIAspectRatioConstraint", {
				AspectRatio = 10,
			}),
			React.createElement("UIStroke", {
				Color = Color3.new(0, 0, 0),
				Thickness = 3.1,
			}),
		}),

		-- Bottom claim buttons area
		bottomButtons = React.createElement("Frame", {
			Size = UDim2.fromScale(1.010, 0.216),
			Position = UDim2.fromScale(0.504, 1.166),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			React.createElement("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0.050, 0),
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			-- Main Claim button
			claimButton = React.createElement("TextButton", {
				Size = UDim2.fromScale(0.434, 1.025),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				[React.Event.Activated] = function()
					playClick()
					-- Claim current day logic
					for day = 1, 7 do
						local claimed = ({claimed1, claimed2, claimed3, claimed4, claimed5, claimed6, claimed7})[day]
						if not claimed and streak >= day then
							net.claim_daily_reward:FireServer(day)
							break
						end
					end
				end,
			}, {
				React.createElement("UIAspectRatioConstraint", {
					AspectRatio = 3.04,
				}),
				React.createElement("UICorner", {
					CornerRadius = UDim.new(0, 8),
				}),
				React.createElement("UIGradient", {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 200, 0)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 255, 100)),
					}),
					Rotation = 270,
				}),
				React.createElement("UIStroke", {
					Color = Color3.fromRGB(81, 81, 81),
					Thickness = 3.7,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}, {
					React.createElement("UIGradient", {
						Rotation = -90,
					}),
				}),
				React.createElement("TextLabel", {
					Size = UDim2.fromScale(0.686, 0.842),
					Position = UDim2.fromScale(0.493, 0.491),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Text = "CLAIM",
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.FredokaOne,
				}, {
					React.createElement("UIAspectRatioConstraint", {
						AspectRatio = 2.74,
					}),
					React.createElement("UIStroke", {
						Color = Color3.new(0, 0, 0),
						Thickness = 3.1,
					}),
				}),
			}),
		}),
	})
end

return DailyRewardsApp
