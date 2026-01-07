--[[
	timerRewardsBadge.client.luau

	Sets up the Daily button badge in the TimerRewards panel to show
	how many daily rewards are claimable.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wait for the TimerRewards panel to exist (legacy UI - may not exist if using React)
local newUIToScript = playerGui:WaitForChild("NewUIToScript", 10)
if not newUIToScript then return end -- React UI is being used

local timerRewards = newUIToScript:WaitForChild("TimerRewards", 10)
if not timerRewards then return end

-- Find the DailyButton
local dailyButton = timerRewards:FindFirstChild("DailyButton", true)
if not dailyButton then
	warn("[TimerRewardsBadge] DailyButton not found in TimerRewards!")
	return
end

-- Create notification badge (parented to TimerRewards to avoid clipping/overlap issues)
local function createBadge()
	local badge = Instance.new("Frame")
	badge.Name = "NotificationBadge"
	badge.Size = UDim2.fromOffset(24, 24) -- Fixed size for visibility
	badge.Position = UDim2.fromScale(1, 0)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = Color3.new(1, 0.2, 0.2)
	badge.ZIndex = 1000
	badge.Visible = false
	badge.Parent = timerRewards -- Parent to TimerRewards panel instead of button

	-- Position badge relative to DailyButton
	local function updatePosition()
		local btnPos = dailyButton.AbsolutePosition
		local btnSize = dailyButton.AbsoluteSize
		local parentPos = timerRewards.AbsolutePosition

		-- Position at top-right corner of DailyButton
		local relX = (btnPos.X + btnSize.X - parentPos.X) / timerRewards.AbsoluteSize.X
		local relY = (btnPos.Y - parentPos.Y) / timerRewards.AbsoluteSize.Y
		badge.Position = UDim2.fromScale(relX, relY)
	end

	dailyButton:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePosition)
	dailyButton:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition)
	timerRewards:GetPropertyChangedSignal("AbsolutePosition"):Connect(updatePosition)
	timerRewards:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePosition)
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

local function getClaimableDailyRewardsCount()
	local streak = player:GetAttribute("current_join_streak") or 0
	local count = 0
	for day = 1, math.min(streak, 7) do
		local claimed = player:GetAttribute("claimed_daily_rewards_" .. day)
		if not claimed then
			count = count + 1
		end
	end
	return count
end

local function updateBadge()
	local count = getClaimableDailyRewardsCount()
	badge.Visible = count > 0
	local countLabel = badge:FindFirstChild("Count")
	if countLabel then
		countLabel.Text = tostring(count)
	end
end

-- Update on streak and claimed status changes
player:GetAttributeChangedSignal("current_join_streak"):Connect(updateBadge)
for i = 1, 7 do
	player:GetAttributeChangedSignal("claimed_daily_rewards_" .. i):Connect(updateBadge)
end

updateBadge() -- Initial update
