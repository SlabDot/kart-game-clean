--[[
	TimerRewardsUI.luau

	Module for controlling the StarterGui TimerRewards panel.
	Handles timed rewards based on session time.
]]

local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local MarketplaceService = game:GetService("MarketplaceService")

local shared = RS:WaitForChild("shared")
local net = require(shared:WaitForChild("network"))
local rewards = require(shared:WaitForChild("rewards"))
local ShopConfig = require(shared:WaitForChild("shopConfig"))

local M = {}

-- Track claimed rewards locally (also tracked on server via attributes)
local claimedRewards = {}

-- Track active claim animations per button
local claimAnimations = {}

-- Start pulsing "Claim" animation on a button
local function startClaimAnimation(btn: GuiButton)
	if claimAnimations[btn] then return end -- Already animating

	local claimLabel = btn:FindFirstChild("Claim")
	if not claimLabel then return end

	claimAnimations[btn] = true

	task.spawn(function()
		local originalColor = claimLabel:IsA("TextLabel") and claimLabel.TextColor3 or Color3.new(0, 1, 0)
		local glowColor = Color3.new(1, 1, 0) -- Yellow glow

		while claimAnimations[btn] and claimLabel.Parent do
			-- Pulse scale
			local tween1 = TweenService:Create(claimLabel, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
				Size = UDim2.new(claimLabel.Size.X.Scale * 1.15, 0, claimLabel.Size.Y.Scale * 1.15, 0)
			})
			tween1:Play()

			-- Color pulse if it's a TextLabel
			if claimLabel:IsA("TextLabel") then
				TweenService:Create(claimLabel, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
					TextColor3 = glowColor
				}):Play()
			end

			tween1.Completed:Wait()

			local tween2 = TweenService:Create(claimLabel, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
				Size = UDim2.new(claimLabel.Size.X.Scale / 1.15, 0, claimLabel.Size.Y.Scale / 1.15, 0)
			})
			tween2:Play()

			if claimLabel:IsA("TextLabel") then
				TweenService:Create(claimLabel, TweenInfo.new(0.3, Enum.EasingStyle.Sine), {
					TextColor3 = originalColor
				}):Play()
			end

			tween2.Completed:Wait()
			task.wait(0.2)
		end
	end)
end

-- Stop claim animation
local function stopClaimAnimation(btn: GuiButton)
	claimAnimations[btn] = nil
end

-- Track hover scale per button (changes based on claimable state)
local hoverScales = {}

-- Attach dynamic hover grow that gets bigger when claimable (scales the button itself)
local function attachClaimableHoverGrow(btn: GuiButton)
	btn.AutoButtonColor = false
	local infoIn = TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local infoOut = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- Add UIScale to the button for scaling
	local uiScale = Instance.new("UIScale")
	uiScale.Name = "HoverScale"
	uiScale.Parent = btn

	hoverScales[btn] = 1.05 -- Default scale

	btn.MouseEnter:Connect(function()
		local scale = hoverScales[btn] or 1.05
		TweenService:Create(uiScale, infoIn, {Scale = scale}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, infoOut, {Scale = 1}):Play()
	end)
end

-- Update hover scale based on claimable state
local function setClaimableHoverScale(btn: GuiButton, canClaim: boolean)
	hoverScales[btn] = canClaim and 1.2 or 1.05
end

-- Simple hover effect for misc buttons (skip, close, speed, etc.)
local function attachSimpleHover(btn: GuiButton, scale: number?)
	if not btn then return end
	btn.AutoButtonColor = false
	local targetScale = scale or 1.1
	local infoIn = TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local infoOut = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	-- Remove existing UIScale if any
	local existingScale = btn:FindFirstChild("HoverScale")
	if existingScale then existingScale:Destroy() end

	local uiScale = Instance.new("UIScale")
	uiScale.Name = "HoverScale"
	uiScale.Scale = 1
	uiScale.Parent = btn

	btn.MouseEnter:Connect(function()
		TweenService:Create(uiScale, infoIn, {Scale = targetScale}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(uiScale, infoOut, {Scale = 1}):Play()
	end)
end

-- Add hover color effect (makes button background gray on hover)
local function addHoverColor(btn: GuiButton)
	if not btn then return end

	local originalColor = btn.BackgroundColor3
	local hoverColor = Color3.fromRGB(180, 180, 180) -- Gray

	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.1), {BackgroundColor3 = hoverColor}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.1), {BackgroundColor3 = originalColor}):Play()
	end)
end

-- Create a notification badge on a button
local function createNotificationBadge(parent: GuiObject): Frame
	local badge = Instance.new("Frame")
	badge.Name = "NotificationBadge"
	badge.Size = UDim2.fromScale(0.35, 0.7)
	badge.Position = UDim2.fromScale(1, 0)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = Color3.new(1, 0.2, 0.2)
	badge.ZIndex = 10
	badge.Visible = false
	badge.Parent = parent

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
	countLabel.ZIndex = 11
	countLabel.Text = "0"
	countLabel.Parent = badge

	-- Pulse animation
	task.spawn(function()
		while badge.Parent do
			local tween1 = TweenService:Create(badge, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Size = UDim2.fromScale(0.45, 0.9)})
			tween1:Play()
			tween1.Completed:Wait()
			local tween2 = TweenService:Create(badge, TweenInfo.new(0.4, Enum.EasingStyle.Sine), {Size = UDim2.fromScale(0.35, 0.7)})
			tween2:Play()
			tween2.Completed:Wait()
		end
	end)

	return badge
end

-- Update badge count and visibility
local function updateBadge(badge: Frame, count: number)
	if not badge then return end
	badge.Visible = count > 0
	local countLabel = badge:FindFirstChild("Count")
	if countLabel then
		countLabel.Text = tostring(count)
	end
end

-- Get claimable daily rewards count
local function getClaimableDailyRewardsCount(player: Player): number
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

local function playClick()
	local s = SoundService:FindFirstChild("buttonclick")
	if s and s:IsA("Sound") then
		SoundService:PlayLocalSound(s)
	end
end

local function formatTime(seconds: number): string
	if seconds <= 0 then return "00:00" end
	local mins = math.floor(seconds / 60)
	local secs = seconds % 60
	return string.format("%02d:%02d", mins, secs)  -- Always 2 digits for uniform size
end

local function getAttrBool(p, name)
	local v = p:GetAttribute(name)
	return v == true
end

-- Get the RAW time from config (in MINUTES) - used for server communication
local function getRewardTimeRaw(index: number): number
	local reward = rewards.timedRewards[index]
	if reward then
		return reward.Time or 0
	end
	return 0
end

-- Get the time required for a specific timed reward index (in SECONDS)
-- Config times are in MINUTES, SessionTime attribute is in SECONDS
local function getRewardTime(index: number): number
	return getRewardTimeRaw(index) * 60  -- Convert minutes to seconds
end

-- Get total time for all rewards in SECONDS
local function getTotalTime(): number
	local maxTime = 0
	for _, reward in pairs(rewards.timedRewards) do
		if reward.Time and reward.Time > maxTime then
			maxTime = reward.Time
		end
	end
	return maxTime * 60  -- Convert minutes to seconds
end

function M.init(rootFrame: Instance)
	local player = Players.LocalPlayer
	if not player then
		warn("[TimerRewardsUI] No LocalPlayer!")
		return
	end

	-- Find all Template buttons in Top, Middle, Bottom frames inside InnerFrame
	local innerFrame = rootFrame:FindFirstChild("InnerFrame")
	if not innerFrame then
		-- Try to find it recursively
		innerFrame = rootFrame:FindFirstChild("InnerFrame", true)
		if not innerFrame then
			warn("[TimerRewardsUI] InnerFrame not found!")
			return
		end
	end

	local rewardButtons = {}

	-- Find Reward1 through Reward12 buttons
	-- Layout: Top (1-4), Middle (5-8), Bottom (9-12)
	for i = 1, 12 do
		local btnName = "Reward" .. i
		local btn = innerFrame:FindFirstChild(btnName, true)
		if btn and btn:IsA("GuiButton") then
			rewardButtons[i] = btn
			attachClaimableHoverGrow(btn)
		else
			warn("[TimerRewardsUI] Button not found:", btnName)
		end
	end

	-- Find progress bar (in the other Bottom frame at root level)
	local bottomFrame = rootFrame:FindFirstChild("Bottom")
	local progressBar = nil
	local progressBarInner = nil
	local progressBarText = nil
	local progressTitle = nil
	local skipAllBtn = nil

	if bottomFrame then
		progressTitle = bottomFrame:FindFirstChild("Title")

		local barInner = bottomFrame:FindFirstChild("InnerFrame")
		if barInner then
			local bar = barInner:FindFirstChild("Bar")
			if bar then
				progressBar = bar
				progressBarInner = bar:FindFirstChild("Loading")
				progressBarText = bar:FindFirstChild("Title")
			else
				warn("[TimerRewardsUI] Bar not found in Bottom > InnerFrame")
			end
			skipAllBtn = barInner:FindFirstChild("SkipAll")
			if not skipAllBtn then
				warn("[TimerRewardsUI] SkipAll not found")
			end
		else
			warn("[TimerRewardsUI] InnerFrame not found in Bottom")
		end
	else
		warn("[TimerRewardsUI] Bottom frame not found at root level")
	end

	-- Count total rewards
	local totalRewards = #rewards.timedRewards

	-- Count claimed rewards
	local function getClaimedCount()
		local count = 0
		for i = 1, totalRewards do
			local requiredTimeRaw = getRewardTimeRaw(i)  -- Use raw time (minutes) as key
			if claimedRewards[requiredTimeRaw] then
				count = count + 1
			end
		end
		return count
	end

	-- Check if all rewards are claimed
	local function allRewardsClaimed()
		return getClaimedCount() >= totalRewards
	end

	-- Find speed buttons
	local leftFrame = rootFrame:FindFirstChild("Left")
	local speed2xBtn = nil
	local speed5xBtn = nil

	if leftFrame then
		speed2xBtn = leftFrame:FindFirstChild("2xSpeed")
		speed5xBtn = leftFrame:FindFirstChild("5xSpeed")
		if speed2xBtn then
			attachSimpleHover(speed2xBtn, 1.1)
		else
			warn("[TimerRewardsUI] 2xSpeed not found")
		end
		if speed5xBtn then
			attachSimpleHover(speed5xBtn, 1.1)
		else
			warn("[TimerRewardsUI] 5xSpeed not found")
		end
	else
		warn("[TimerRewardsUI] Left frame not found")
	end

	-- Setup SkipAll button hover
	if skipAllBtn then
		attachSimpleHover(skipAllBtn, 1.1)
	end

	-- Close button hover effects are handled by menuApp/init.luau setupCloseButtonHover

	-- Update a single reward button's visuals
	local function updateRewardButton(index: number, btn: GuiButton)
		local sessionTime = player:GetAttribute("SessionTime") or 0
		local requiredTimeSeconds = getRewardTime(index)  -- in seconds for comparison
		local requiredTimeRaw = getRewardTimeRaw(index)   -- in minutes for tracking
		local isClaimed = claimedRewards[requiredTimeRaw]
		local isReady = sessionTime >= requiredTimeSeconds
		local canClaim = isReady and not isClaimed

		-- Update hover scale based on claimable state
		setClaimableHoverScale(btn, canClaim)

		-- Make claimed buttons gray
		if isClaimed then
			btn.BackgroundColor3 = Color3.fromRGB(80, 80, 80) -- Gray
		else
			btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255) -- Default/white
		end

		local timerLabel = btn:FindFirstChild("Timer")
		local claimLabel = btn:FindFirstChild("Claim")
		local claimedLabel = btn:FindFirstChild("Claimed")

		-- Update timer text
		if timerLabel and timerLabel:IsA("TextLabel") then
			if isClaimed then
				timerLabel.Text = ""
			elseif isReady then
				timerLabel.Text = ""
			else
				local remaining = requiredTimeSeconds - sessionTime
				timerLabel.Text = formatTime(math.max(0, remaining))
			end
		end

		-- Toggle Claim/Claimed labels and animations
		if claimLabel and claimLabel:IsA("GuiObject") then
			local shouldShow = canClaim
			claimLabel.Visible = shouldShow
			if shouldShow then
				startClaimAnimation(btn)
			else
				stopClaimAnimation(btn)
			end
		end
		if claimedLabel and claimedLabel:IsA("GuiObject") then
			claimedLabel.Visible = isClaimed
		end
	end

	-- Update all reward buttons
	local function refreshAll()
		for index, btn in pairs(rewardButtons) do
			updateRewardButton(index, btn)
		end

		local claimedCount = getClaimedCount()
		local progress = claimedCount / totalRewards

		-- Update progress bar fill
		if progressBarInner then
			progressBarInner.Size = UDim2.new(progress, 0, 1, 0)
		end

		-- Update progress bar text (on the bar)
		if progressBarText and progressBarText:IsA("TextLabel") then
			progressBarText.Text = string.format("%d/%d", claimedCount, totalRewards)
		end

		-- Update progress title (above the bar)
		if progressTitle and progressTitle:IsA("TextLabel") then
			if allRewardsClaimed() then
				progressTitle.Text = "All rewards claimed!"
			else
				progressTitle.Text = string.format("%d/%d Rewards", claimedCount, totalRewards)
			end
		end

		-- Hide SkipAll button if all rewards claimed
		if skipAllBtn then
			skipAllBtn.Visible = not allRewardsClaimed()
		end
	end

	-- Connect click handlers for reward buttons
	for index, btn in pairs(rewardButtons) do
		btn.MouseButton1Click:Connect(function()
			local sessionTime = player:GetAttribute("SessionTime") or 0
			local requiredTimeSeconds = getRewardTime(index)  -- in seconds for comparison
			local requiredTimeRaw = getRewardTimeRaw(index)   -- in minutes for server
			local isClaimed = claimedRewards[requiredTimeRaw]
			local isReady = sessionTime >= requiredTimeSeconds

			if isReady and not isClaimed then
				playClick()
				claimedRewards[requiredTimeRaw] = true  -- Track by raw time (minutes)
				-- Server expects the raw time in minutes
				net.claim_timed_reward:FireServer(requiredTimeRaw)
				-- Notify other systems (e.g., notification badge)
				net.client.timedRewardClaimed:Fire(requiredTimeSeconds)
				refreshAll()
			else
				playClick() -- Still give feedback
			end
		end)
	end

	-- Connect to SessionTime attribute changes
	player:GetAttributeChangedSignal("SessionTime"):Connect(refreshAll)

	-- SkipAll button - skip all time (purchase or free if not configured)
	if skipAllBtn and skipAllBtn:IsA("GuiButton") then
		skipAllBtn.MouseButton1Click:Connect(function()
			playClick()

			if allRewardsClaimed() then return end

			local item = ShopConfig.getItem("skip_all_time")
			if item and item.productId > 0 then
				-- Prompt purchase
				if item.productType == "gamepass" then
					MarketplaceService:PromptGamePassPurchase(player, item.productId)
				else
					MarketplaceService:PromptProductPurchase(player, item.productId)
				end
			else
				-- Not configured - give for free (debug mode)
				local totalTime = getTotalTime()  -- in seconds
				local sessionTime = player:GetAttribute("SessionTime") or 0
				local remaining = totalTime - sessionTime

				if remaining > 0 then
					warn("[TimerRewardsUI] SkipAll - Adding", remaining, "seconds for free (product not configured)")
					-- Add enough time to claim all rewards
					local hoursNeeded = math.ceil(remaining / 3600)
					for _ = 1, hoursNeeded do
						net.debug.addHour:FireServer()
					end
				end
			end
		end)
	end

	-- Helper to update speed button visuals
	local function updateSpeedButton(btn: GuiButton, attrName: string)
		if not btn then return end
		local owned = getAttrBool(player, attrName)
		local ownedLabel = btn:FindFirstChild("Owned")
		local priceLabel = btn:FindFirstChild("Price")

		if ownedLabel and ownedLabel:IsA("GuiObject") then
			ownedLabel.Visible = owned
		end
		if priceLabel and priceLabel:IsA("GuiObject") then
			priceLabel.Visible = not owned
		end
	end

	local function updateSpeedButtons()
		updateSpeedButton(speed2xBtn, "speed_2x")
		updateSpeedButton(speed5xBtn, "speed_5x")
	end

	-- Speed buttons (2x and 5x) - purchasable speed boosts
	if speed2xBtn and speed2xBtn:IsA("GuiButton") then
		speed2xBtn.MouseButton1Click:Connect(function()
			playClick()

			-- Check if already owned
			if getAttrBool(player, "speed_2x") then
				return
			end

			local item = ShopConfig.getItem("speed_2x")
			if item and item.productId > 0 then
				-- Prompt purchase
				if item.productType == "gamepass" then
					MarketplaceService:PromptGamePassPurchase(player, item.productId)
				else
					MarketplaceService:PromptProductPurchase(player, item.productId)
				end
			else
				-- Not configured - give for free (debug mode)
				warn("[TimerRewardsUI] 2xSpeed product not configured - giving for free!")
				net.debug.setSpeed2x:FireServer(true)
			end
		end)
	end

	if speed5xBtn and speed5xBtn:IsA("GuiButton") then
		speed5xBtn.MouseButton1Click:Connect(function()
			playClick()

			-- Check if already owned
			if getAttrBool(player, "speed_5x") then
				return
			end

			local item = ShopConfig.getItem("speed_5x")
			if item and item.productId > 0 then
				-- Prompt purchase
				if item.productType == "gamepass" then
					MarketplaceService:PromptGamePassPurchase(player, item.productId)
				else
					MarketplaceService:PromptProductPurchase(player, item.productId)
				end
			else
				-- Not configured - give for free (debug mode)
				warn("[TimerRewardsUI] 5xSpeed product not configured - giving for free!")
				net.debug.setSpeed5x:FireServer(true)
			end
		end)
	end

	-- Connect to speed attributes for visual updates
	player:GetAttributeChangedSignal("speed_2x"):Connect(updateSpeedButtons)
	player:GetAttributeChangedSignal("speed_5x"):Connect(updateSpeedButtons)
	updateSpeedButtons()  -- Initial update

	-- Listen for server reset of timed rewards
	net.reset_timed_rewards_client.OnClientEvent:Connect(function()
		-- Clear all claimed rewards
		for k in pairs(claimedRewards) do
			claimedRewards[k] = nil
		end
		refreshAll()
	end)

	-- Initial refresh
	refreshAll()

	-- Timer loop to update countdown every second
	task.spawn(function()
		while rootFrame.Parent do
			refreshAll()
			task.wait(1)
		end
	end)
end

return M
