local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RS = game:GetService("ReplicatedStorage")

local UIEffects = require(RS:WaitForChild("Modules"):WaitForChild("UIEffects"))
local rewards = require(RS:WaitForChild("shared"):WaitForChild("rewards"))
local net = require(RS:WaitForChild("shared"):WaitForChild("network"))

UIEffects.ApplyButtonHoverScaling(script.Parent)

-- Timed reward times in minutes (for attribute lookup)
local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Get parent DailyRewards panel for proper badge positioning
local timeButton = script.Parent
local dailyRewardsPanel = timeButton.Parent.Parent -- Top -> DailyRewards

-- Create notification badge (parented to DailyRewards to avoid clipping/overlap)
local function createBadge()
	local badge = Instance.new("Frame")
	badge.Name = "NotificationBadge"
	badge.Size = UDim2.fromOffset(24, 24) -- Fixed size for visibility
	badge.Position = UDim2.fromScale(1, 0)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = Color3.new(1, 0.2, 0.2)
	badge.ZIndex = 1000
	badge.Visible = false
	badge.Parent = dailyRewardsPanel -- Parent to panel instead of button

	-- Position badge relative to TimeButton
	local function updatePosition()
		local btnPos = timeButton.AbsolutePosition
		local btnSize = timeButton.AbsoluteSize
		local parentPos = dailyRewardsPanel.AbsolutePosition

		-- Position at top-right corner of TimeButton
		local relX = (btnPos.X + btnSize.X - parentPos.X) / dailyRewardsPanel.AbsoluteSize.X
		local relY = (btnPos.Y - parentPos.Y) / dailyRewardsPanel.AbsoluteSize.Y
		badge.Position = UDim2.fromScale(relX, relY)
	end

	timeButton:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePosition)
	timeButton:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition)
	dailyRewardsPanel:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePosition)
	dailyRewardsPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition)
	task.defer(updatePosition)

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Parent = badge

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "Count"
	countLabel.Size = UDim2.fromScale(0.8, 0.8)
	countLabel.Position = UDim2.fromScale(0.5, 0.5)
	countLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	countLabel.BackgroundTransparency = 1
	countLabel.TextColor3 = Color3.new(1, 1, 1)
	countLabel.TextScaled = true
	countLabel.Font = Enum.Font.GothamBlack
	countLabel.ZIndex = 1001
	countLabel.Text = "0"
	countLabel.Parent = badge

	-- Pulse animation
	task.spawn(function()
		while badge.Parent do
			local tween1 = TweenService:Create(badge, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Size = UDim2.fromOffset(28, 28)})
			tween1:Play()
			tween1.Completed:Wait()
			local tween2 = TweenService:Create(badge, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Size = UDim2.fromOffset(24, 24)})
			tween2:Play()
			tween2.Completed:Wait()
		end
	end)

	return badge
end

local badge = createBadge()
local player = Players.LocalPlayer

local function getClaimableTimedRewardsCount()
	local sessionTime = player:GetAttribute("SessionTime") or 0
	local count = 0
	-- Use attributes like daily rewards (same pattern)
	for _, requiredMinutes in TIMED_REWARD_MINUTES do
		local requiredSeconds = requiredMinutes * 60
		local claimed = player:GetAttribute("claimed_timed_rewards_" .. requiredMinutes)
		if sessionTime >= requiredSeconds and not claimed then
			count = count + 1
		end
	end
	return count
end

local function updateBadge()
	local count = getClaimableTimedRewardsCount()
	badge.Visible = count > 0
	local countLabel = badge:FindFirstChild("Count")
	if countLabel then
		countLabel.Text = tostring(count)
	end
end

-- Update on SessionTime changes
player:GetAttributeChangedSignal("SessionTime"):Connect(updateBadge)

-- Listen for claimed attribute changes (like daily rewards)
for _, requiredMinutes in TIMED_REWARD_MINUTES do
	player:GetAttributeChangedSignal("claimed_timed_rewards_" .. requiredMinutes):Connect(updateBadge)
end

updateBadge() -- Initial update

script.Parent.Activated:Connect(function()
	local SoundService = game:GetService("SoundService")
	local s = SoundService:WaitForChild("buttonclick")
	if s then SoundService:PlayLocalSound(s) end
	script.Parent.Parent.Parent.Visible = false
	script.Parent.Parent.Parent.Parent:WaitForChild("TimerRewards").Visible = true
end)