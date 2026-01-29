local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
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

local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Snowy Color Palette
local Snow = {
	darkBlue = Color3.fromRGB(25, 35, 55),
	mediumBlue = Color3.fromRGB(35, 50, 75),
	lightBlue = Color3.fromRGB(50, 70, 100),
	frost = Color3.fromRGB(180, 220, 240),
	ice = Color3.fromRGB(140, 200, 230),
	snow = Color3.fromRGB(235, 245, 255),
	snowWhite = Color3.fromRGB(250, 253, 255),

	-- Reward colors (muted, snowy)
	green = Color3.fromRGB(70, 150, 110),
	greenLight = Color3.fromRGB(100, 180, 140),
	gold = Color3.fromRGB(180, 155, 90),
	goldLight = Color3.fromRGB(210, 190, 130),
	violet = Color3.fromRGB(110, 90, 160),
	violetLight = Color3.fromRGB(145, 125, 195),
	teal = Color3.fromRGB(70, 140, 160),
	tealLight = Color3.fromRGB(100, 175, 195),
	pink = Color3.fromRGB(150, 100, 140),
	pinkLight = Color3.fromRGB(185, 135, 175),

	-- UI
	closeRed = Color3.fromRGB(180, 100, 110),
	closeRedLight = Color3.fromRGB(210, 140, 150),
	claimGreen = Color3.fromRGB(80, 170, 120),
	claimGreenLight = Color3.fromRGB(115, 200, 155),
	disabled = Color3.fromRGB(70, 80, 95),
	disabledLight = Color3.fromRGB(95, 105, 120),
}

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
					local seed = i * 1.8
					local x = 0.05 + ((i - 1) % 6) * 0.16 + math.sin(elapsed * 0.4 + seed) * 0.02
					local y = (elapsed * 0.03 + seed * 0.08) % 1.15 - 0.05
					local alpha = 1 - math.abs(y - 0.5) * 1.8
					ref.current.Position = UDim2.fromScale(x, y)
					ref.current.BackgroundTransparency = 0.65 + (1 - math.max(0, alpha)) * 0.35
				end
			end
		end)
		return function() connection:Disconnect() end
	end, {})

	local flakes = {}
	for i = 1, 12 do
		local size = 0.008 + (i % 3) * 0.004
		flakes["f" .. i] = React.createElement('Frame', {
			ref = flakeRefs[i],
			Size = UDim2.fromScale(size, size * 1.8),
			Position = UDim2.fromScale(0.1, 0.2),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Snow.snowWhite,
			BackgroundTransparency = 0.7,
			ZIndex = 20,
		}, {
			React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		})
	end
	return React.createElement(React.Fragment, {}, flakes)
end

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

-- Notification badge
local function NotificationBadge(props: {count: number?})
	local count = props.count or 0
	if count <= 0 then return nil end

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.3, 0.5),
		Position = UDim2.fromScale(0.95, 0.1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Snow.ice,
		ZIndex = 25,
	}, {
		React.createElement('UICorner', { CornerRadius = UDim.new(1, 0) }),
		React.createElement('UIAspectRatioConstraint', { AspectRatio = 1 }),
		React.createElement(StyledText, {
			Text = tostring(count),
			Size = UDim2.fromScale(0.7, 0.7),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Thickness = UDim.new(0.2),
		}),
	})
end

-- Reward Card (Days 1-5)
local function RewardCard(props: {
	day: number,
	image: string,
	title: string,
	color1: Color3,
	color2: Color3,
	isClaimed: boolean,
	isReady: boolean,
})
	return React.createElement(StyledButton, {
		Size = UDim2.fromScale(0.17, 0.9),
		onClick = not props.isClaimed and props.isReady and function()
			playClick()
			net.claim_daily_reward:FireServer(props.day)
		end or nil,
	}, {
		React.createElement('UIAspectRatioConstraint', { AspectRatio = 0.85 }),

		card = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = props.isClaimed and Snow.disabled or props.color1,
			color2 = props.isClaimed and Snow.disabledLight or props.color2,
			cornerRadius = UDim.new(0.1),
			innerCornerRadius = UDim.new(0.08),
			innerScale = 0.94,
			thickness = UDim.new(0.15),
		}, {
			-- Day label
			dayLabel = React.createElement(StyledText, {
				Text = props.isClaimed and "CLAIMED" or (props.isReady and "CLAIM!" or "Day " .. props.day),
				Size = UDim2.fromScale(0.9, 0.18),
				Position = UDim2.fromScale(0.5, 0.12),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.2),
			}),

			-- Reward image
			image = React.createElement('ImageLabel', {
				Size = UDim2.fromScale(0.7, 0.45),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Image = props.image,
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
			}),

			-- Title
			title = React.createElement(StyledText, {
				Text = props.title,
				Size = UDim2.fromScale(0.9, 0.16),
				Position = UDim2.fromScale(0.5, 0.88),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.18),
			}),

			-- Ready glow
			props.isReady and not props.isClaimed and React.createElement('Frame', {
				Size = UDim2.fromScale(1.05, 1.05),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 0,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.1, 0) }),
				React.createElement('UIStroke', {
					Color = Snow.claimGreen,
					Thickness = 2,
					Transparency = 0.3,
				}),
			}) or nil,
		}),
	})
end

-- Large Reward Card (Days 6-7)
local function LargeRewardCard(props: {
	day: number,
	isClaimed: boolean,
	isReady: boolean,
	isDay7: boolean,
})
	local color1 = props.isDay7 and Snow.teal or Snow.violet
	local color2 = props.isDay7 and Snow.tealLight or Snow.violetLight

	return React.createElement(StyledButton, {
		Size = UDim2.fromScale(0.35, 0.9),
		onClick = not props.isClaimed and props.isReady and function()
			playClick()
			net.claim_daily_reward:FireServer(props.day)
		end or nil,
	}, {
		React.createElement('UIAspectRatioConstraint', { AspectRatio = 1.6 }),

		card = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = props.isClaimed and Snow.disabled or color1,
			color2 = props.isClaimed and Snow.disabledLight or color2,
			cornerRadius = UDim.new(0.08),
			innerCornerRadius = UDim.new(0.06),
			innerScale = 0.95,
			thickness = UDim.new(0.1),
		}, {
			-- Day label
			dayLabel = React.createElement(StyledText, {
				Text = props.isClaimed and "CLAIMED" or (props.isReady and "CLAIM!" or "Day " .. props.day),
				Size = UDim2.fromScale(0.9, 0.2),
				Position = UDim2.fromScale(0.5, 0.12),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.22),
			}),

			-- Content for Day 6
			not props.isDay7 and React.createElement('Frame', {
				Size = UDim2.fromScale(0.9, 0.55),
				Position = UDim2.fromScale(0.5, 0.52),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement('UIListLayout', {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0.05),
				}),
				moneyImg = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(0.4, 1),
					Image = "rbxassetid://75796066448245",
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					LayoutOrder = 1,
				}),
				plus = React.createElement(StyledText, {
					Text = '+',
					Size = UDim2.fromScale(0.15, 0.5),
					Thickness = UDim.new(0.2),
					LayoutOrder = 2,
				}),
				skipImg = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(0.3, 0.8),
					Image = "rbxassetid://130231962816306",
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					LayoutOrder = 3,
				}),
			}) or nil,

			not props.isDay7 and React.createElement(StyledText, {
				Text = '$5,000 + 3 Skips',
				Size = UDim2.fromScale(0.9, 0.18),
				Position = UDim2.fromScale(0.5, 0.88),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.18),
			}) or nil,

			-- Content for Day 7 (Mystery)
			props.isDay7 and React.createElement('ImageLabel', {
				Size = UDim2.fromScale(0.6, 0.55),
				Position = UDim2.fromScale(0.5, 0.52),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Image = "rbxassetid://74226899409296",
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
			}, {
				React.createElement(StyledText, {
					Text = '???',
					Size = UDim2.fromScale(0.6, 0.4),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Thickness = UDim.new(0.2),
				}),
			}) or nil,

			props.isDay7 and React.createElement(StyledText, {
				Text = props.isClaimed and 'Airplane!' or 'Mystery Reward',
				Size = UDim2.fromScale(0.9, 0.18),
				Position = UDim2.fromScale(0.5, 0.88),
				AnchorPoint = Vector2.new(0.5, 0.5),
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.18),
			}) or nil,

			-- Ready glow
			props.isReady and not props.isClaimed and React.createElement('Frame', {
				Size = UDim2.fromScale(1.03, 1.03),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 0,
			}, {
				React.createElement('UICorner', { CornerRadius = UDim.new(0.08, 0) }),
				React.createElement('UIStroke', {
					Color = Snow.claimGreen,
					Thickness = 2,
					Transparency = 0.3,
				}),
			}) or nil,
		}),
	})
end

local function DailyRewardsApp(props: {onExit: ()->(), onTimeButton: ()->()})
	local timedRewardsCount = useClaimableTimedRewardsCount()
	local timeToNextDay, setTimeToNextDay = React.useState(0)
	local streak, setStreak = React.useState(0)
	local claimed = {}
	for i = 1, 7 do
		claimed[i], claimed["set" .. i] = React.useState(false)
	end

	React.useEffect(function()
		local maid = Trove.new()

		globals.editorSafe(nil, function()
			maid:Add(Observers.observeAttribute(ps.LocalPlayer, "current_join_streak", function(newStreak: number)
				setStreak(newStreak or 0)
			end))
			for i = 1, 7 do
				maid:Add(Observers.observeAttribute(ps.LocalPlayer, "claimed_daily_rewards_" .. i, function(claimedVal: boolean)
					claimed["set" .. i](claimedVal == true)
				end))
			end
		end)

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
					hour = 0, min = 0, sec = 0,
				})
				setTimeToNextDay(math.max(0, tomorrowMidnight - now))
				task.wait(1)
			end
		end)

		return function() maid:Destroy() end
	end, {})

	return React.createElement('Frame', {
		key = 'root',
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.65),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		sizeConstraint = React.createElement('UISizeConstraint', {
			MaxSize = Vector2.new(900, 550),
		}),

		-- Main panel
		panel = React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Snow.darkBlue,
			color2 = Snow.mediumBlue,
			cornerRadius = UDim.new(0.025),
			innerCornerRadius = UDim.new(0.02),
			innerScale = 0.99,
			thickness = UDim.new(0.05),
		}, {
			snowflakes = React.createElement(Snowflakes),

			-- Header
			header = React.createElement('Frame', {
				Size = UDim2.fromScale(1, 0.14),
				BackgroundTransparency = 1,
				ZIndex = 5,
			}, {
				-- Calendar icon
				icon = React.createElement('ImageLabel', {
					BackgroundTransparency = 1,
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(0.75, 0.75),
					Position = UDim2.fromScale(0.03, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Image = "rbxassetid://113553245769912",
				}),

				-- Title
				title = React.createElement(StyledText, {
					Size = UDim2.fromScale(0.2, 0.6),
					Position = UDim2.fromScale(0.1, 0.5),
					AnchorPoint = Vector2.new(0, 0.5),
					Text = 'Daily Rewards',
					Thickness = UDim.new(0.22),
				}),

				-- Tab buttons
				tabs = React.createElement('Frame', {
					Size = UDim2.fromScale(0.3, 0.7),
					Position = UDim2.fromScale(0.65, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
				}, {
					React.createElement('UIListLayout', {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						Padding = UDim.new(0.03),
					}),

					-- Time tab
					timeTab = React.createElement(StyledButton, {
						Size = UDim2.fromScale(0.48, 1),
						LayoutOrder = 1,
						onClick = function()
							playClick()
							props.onTimeButton()
						end,
					}, {
						React.createElement(StyledFrame, {
							Size = UDim2.fromScale(1, 1),
							color1 = Snow.lightBlue,
							color2 = Snow.mediumBlue,
							cornerRadius = UDim.new(0.2),
							innerCornerRadius = UDim.new(0.15),
							innerScale = 0.9,
							thickness = UDim.new(0.25),
						}, {
							React.createElement(StyledText, {
								Text = 'Time',
								Size = UDim2.fromScale(0.8, 0.6),
								Position = UDim2.fromScale(0.5, 0.5),
								AnchorPoint = Vector2.new(0.5, 0.5),
								Thickness = UDim.new(0.2),
							}),
						}),
						badge = React.createElement(NotificationBadge, { count = timedRewardsCount }),
					}),

					-- Daily tab (active)
					dailyTab = React.createElement('Frame', {
						Size = UDim2.fromScale(0.48, 1),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
					}, {
						React.createElement(StyledFrame, {
							Size = UDim2.fromScale(1, 1),
							color1 = Snow.ice,
							color2 = Snow.frost,
							cornerRadius = UDim.new(0.2),
							innerCornerRadius = UDim.new(0.15),
							innerScale = 0.9,
							thickness = UDim.new(0.25),
						}, {
							React.createElement(StyledText, {
								Text = 'Daily',
								Size = UDim2.fromScale(0.8, 0.6),
								Position = UDim2.fromScale(0.5, 0.5),
								AnchorPoint = Vector2.new(0.5, 0.5),
								Thickness = UDim.new(0.2),
							}),
						}),
					}),
				}),

				-- Close button
				exit = React.createElement(StyledButton, {
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Size = UDim2.fromScale(0.75, 0.75),
					Position = UDim2.fromScale(0.97, 0.5),
					AnchorPoint = Vector2.new(1, 0.5),
					onClick = function()
						playClick()
						props.onExit()
					end,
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

			-- Content area
			content = React.createElement('Frame', {
				Size = UDim2.fromScale(0.94, 0.7),
				Position = UDim2.fromScale(0.5, 0.52),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement('UIListLayout', {
					Padding = UDim.new(0.03),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				-- Top row (Days 1-5)
				topRow = React.createElement('Frame', {
					Size = UDim2.fromScale(1, 0.48),
					BackgroundTransparency = 1,
					LayoutOrder = 1,
				}, {
					React.createElement('UIListLayout', {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0.015),
					}),

					day1 = React.createElement(RewardCard, {
						day = 1, image = "rbxassetid://138638742624684", title = "$500",
						color1 = Snow.green, color2 = Snow.greenLight,
						isClaimed = claimed[1], isReady = streak >= 1,
					}),
					day2 = React.createElement(RewardCard, {
						day = 2, image = "rbxassetid://110351804241564", title = "Car",
						color1 = Snow.gold, color2 = Snow.goldLight,
						isClaimed = claimed[2], isReady = streak >= 2,
					}),
					day3 = React.createElement(RewardCard, {
						day = 3, image = "rbxassetid://88233866393601", title = "+2 Spins",
						color1 = Snow.violet, color2 = Snow.violetLight,
						isClaimed = claimed[3], isReady = streak >= 3,
					}),
					day4 = React.createElement(RewardCard, {
						day = 4, image = "rbxassetid://138591455641847", title = "Explode",
						color1 = Snow.teal, color2 = Snow.tealLight,
						isClaimed = claimed[4], isReady = streak >= 4,
					}),
					day5 = React.createElement(RewardCard, {
						day = 5, image = "rbxassetid://116787931328566", title = "+2 Revive",
						color1 = Snow.pink, color2 = Snow.pinkLight,
						isClaimed = claimed[5], isReady = streak >= 5,
					}),
				}),

				-- Bottom row (Days 6-7)
				bottomRow = React.createElement('Frame', {
					Size = UDim2.fromScale(1, 0.48),
					BackgroundTransparency = 1,
					LayoutOrder = 2,
				}, {
					React.createElement('UIListLayout', {
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0.04),
					}),

					day6 = React.createElement(LargeRewardCard, {
						day = 6, isClaimed = claimed[6], isReady = streak >= 6, isDay7 = false,
					}),
					day7 = React.createElement(LargeRewardCard, {
						day = 7, isClaimed = claimed[7], isReady = streak >= 7, isDay7 = true,
					}),
				}),
			}),

			-- Bottom timer
			timer = React.createElement('Frame', {
				Size = UDim2.fromScale(0.5, 0.1),
				Position = UDim2.fromScale(0.5, 0.94),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = Snow.mediumBlue,
					color2 = Snow.lightBlue,
					cornerRadius = UDim.new(0.3),
					innerCornerRadius = UDim.new(0.25),
					innerScale = 0.92,
					thickness = UDim.new(0.2),
				}, {
					React.createElement(StyledText, {
						Text = 'Next rewards: ' .. formatTime(timeToNextDay),
						Size = UDim2.fromScale(0.9, 0.65),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(0.18),
					}),
				}),
			}),
		}),
	})
end

return DailyRewardsApp
