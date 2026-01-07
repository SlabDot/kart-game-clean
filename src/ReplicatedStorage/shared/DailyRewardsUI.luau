local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local MarketplaceService = game:GetService("MarketplaceService")

local shared = RS:WaitForChild("shared")
local net = require(shared:WaitForChild("network"))
local ShopConfig = require(shared:WaitForChild("shopConfig"))
local rewards = require(shared:WaitForChild("rewards"))

local M = {}

-- Timed reward times in minutes (for attribute lookup)
local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Track active claim animations per button
local claimAnimations = {}

-- Start pulsing "Claim" animation on a button's DayCounter or Claim label
local function startClaimAnimation(btn: Instance)
	if claimAnimations[btn] then return end

	local target = btn:FindFirstChild("DayCounter", true) or btn:FindFirstChild("Claim", true)
	if not target or not target:IsA("TextLabel") then return end

	claimAnimations[btn] = true
	local originalColor = target.TextColor3

	task.spawn(function()
		local glowColor = Color3.new(0, 1, 0) -- Green glow for "Claim"

		while claimAnimations[btn] and target.Parent do
			-- Color and scale pulse
			TweenService:Create(target, TweenInfo.new(0.35, Enum.EasingStyle.Sine), {
				TextColor3 = glowColor
			}):Play()

			task.wait(0.35)

			TweenService:Create(target, TweenInfo.new(0.35, Enum.EasingStyle.Sine), {
				TextColor3 = Color3.new(1, 1, 1)
			}):Play()

			task.wait(0.35)
		end

		-- Reset to original when done
		if target.Parent then
			target.TextColor3 = originalColor
		end
	end)
end

-- Stop claim animation
local function stopClaimAnimation(btn: Instance)
	claimAnimations[btn] = nil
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

-- Get claimable timed rewards count (uses attributes like daily rewards)
local function getClaimableTimedRewardsCount(player: Player): number
	local sessionTime = player:GetAttribute("SessionTime") or 0
	local count = 0
	for _, requiredMinutes in TIMED_REWARD_MINUTES do
		local requiredSeconds = requiredMinutes * 60
		local claimed = player:GetAttribute("claimed_timed_rewards_" .. requiredMinutes)
		if sessionTime >= requiredSeconds and not claimed then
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

local function secondsToHMS(s)
	if s < 0 then s = 0 end
	local h = math.floor(s / 3600)
	local m = math.floor((s % 3600) / 60)
	local sec = s % 60
	return string.format("%02d:%02d:%02d", h, m, sec)
end

local function secondsUntilMidnight()
	local now = os.time()
	local nextMidnight = (math.floor(now / 86400) + 1) * 86400
	return nextMidnight - now
end

local function attachHoverGrow(btn: GuiButton, scaleUp)
	btn.AutoButtonColor = false
	local infoIn = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local infoOut = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local target: GuiObject = btn:FindFirstChildWhichIsA("GuiObject") or btn
	local base = target.Size
	local grow = UDim2.fromScale(base.X.Scale * scaleUp, base.Y.Scale * scaleUp)

	btn.MouseEnter:Connect(function()
		TweenService:Create(target, infoIn, {Size = grow, AnchorPoint = Vector2.new(0.5, 0.5)}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(target, infoOut, {Size = base, AnchorPoint = target.AnchorPoint}):Play()
	end)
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

-- Simple hover effect for misc buttons (skip, close, etc.)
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

local function findTimerLabel(root: Instance): TextLabel?
	local lbl = root:FindFirstChild("NextTimer", true)
	if typeof(lbl) == "Instance" and lbl:IsA("TextLabel") then
		return lbl
	end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("TextLabel") then
			local t = (d.Text or ""):lower()
			if t:find("next rewards") then
				return d
			end
		end
	end
	return nil
end

local function setDayVisual(btn: Instance, day: number, isClaimed: boolean, ready: boolean)
	local claim = btn:FindFirstChild("Claim", true)
	local claimed = btn:FindFirstChild("Claimed", true)
	local counter = btn:FindFirstChild("DayCounter", true)

	local canClaim = ready and not isClaimed

	-- Update hover scale based on claimable state
	if btn:IsA("GuiButton") then
		setClaimableHoverScale(btn, canClaim)
	end

	-- Make claimed buttons gray
	if btn:IsA("GuiButton") then
		if isClaimed then
			btn.BackgroundColor3 = Color3.fromRGB(80, 80, 80) -- Gray
		else
			btn.BackgroundColor3 = Color3.fromRGB(255, 255, 255) -- Default/white
		end
	end

	-- If there's a DayCounter, use it for text
	if counter and counter:IsA("TextLabel") then
		if isClaimed then
			counter.Text = "Claimed"
			stopClaimAnimation(btn)
		elseif ready then
			counter.Text = "Claim"
			startClaimAnimation(btn)
		else
			counter.Text = ("Day %d"):format(day)
			stopClaimAnimation(btn)
		end
	end

	-- For buttons WITHOUT DayCounter (Day6/Day7), toggle between Claim and Claimed
	if not counter then
		-- Show Claim button when can claim, otherwise show Claimed
		if claim and claim:IsA("GuiObject") then
			claim.Visible = canClaim
			if canClaim then
				startClaimAnimation(btn)
			else
				stopClaimAnimation(btn)
			end
		end
		if claimed and claimed:IsA("GuiObject") then
			claimed.Visible = not canClaim
			-- Update Claimed text based on state
			if claimed:IsA("TextLabel") then
				if isClaimed then
					claimed.Text = "CLAIMED"
				else
					claimed.Text = ("Day %d"):format(day)
				end
			end
		end
		return
	end

	-- Original logic for buttons WITH DayCounter
	if claim and claim:IsA("GuiObject") then claim.Visible = canClaim end
	if claimed and claimed:IsA("GuiObject") then claimed.Visible = isClaimed end

	local tile = btn:FindFirstChildWhichIsA("Frame")
	if tile then
		tile.BackgroundTransparency = isClaimed and 0.2 or 0
	end
end

local function getAttrBool(p, name)
	local v = p:GetAttribute(name)
	return v == true
end

function M.init(rootFrame: Instance)
	local player = Players.LocalPlayer
	if not player then
		warn("[DailyRewardsUI] ERROR: No LocalPlayer!")
		return
	end

	local dayButtons = {}
	for _, d in ipairs(rootFrame:GetDescendants()) do
		if d:IsA("GuiButton") then
			local n = tonumber(d.Name:match("^Day(%d+)$"))
			if n and n >= 1 and n <= 7 then
				dayButtons[n] = d
			end
		end
	end

	for day, btn in pairs(dayButtons) do
		attachClaimableHoverGrow(btn)
		btn.MouseButton1Click:Connect(function()
			local streak = player:GetAttribute("current_join_streak") or 0
			local claimed = getAttrBool(player, ("claimed_daily_rewards_%d"):format(day))
			if (not claimed) and streak >= day then
				playClick()
				net.claim_daily_reward:FireServer(day)
			else
				playClick() -- still give feedback, just don't fire if not eligible
			end
		end)
	end

	local function refreshAll()
		local streak = player:GetAttribute("current_join_streak") or 0
		for day, btn in pairs(dayButtons) do
			local claimed = getAttrBool(player, ("claimed_daily_rewards_%d"):format(day))
			local ready = streak >= day
			setDayVisual(btn, day, claimed, ready)
		end
	end

	player:GetAttributeChangedSignal("current_join_streak"):Connect(refreshAll)
	for day = 1, 7 do
		player:GetAttributeChangedSignal(("claimed_daily_rewards_%d"):format(day)):Connect(refreshAll)
	end
	refreshAll()

	-- Find main Claim and Claimed buttons - search anywhere in rootFrame
	local mainClaimBtn = nil
	local mainClaimedBtn = nil

	for _, d in ipairs(rootFrame:GetDescendants()) do
		if d:IsA("GuiButton") then
			-- Skip day buttons
			if not d.Name:match("^Day%d+$") then
				if d.Name == "Claim" and not mainClaimBtn then
					mainClaimBtn = d
				elseif d.Name == "Claimed" and not mainClaimedBtn then
					mainClaimedBtn = d
				end
			end
		end
	end

	if not mainClaimBtn then
		warn("[DailyRewardsUI] WARNING: Claim button not found!")
	end
	if not mainClaimedBtn then
		warn("[DailyRewardsUI] WARNING: Claimed button not found!")
	end

	local function allRewardsClaimed()
		for day = 1, 7 do
			if not getAttrBool(player, ("claimed_daily_rewards_%d"):format(day)) then
				return false
			end
		end
		return true
	end

	local function hasRewardsToClaim()
		local streak = player:GetAttribute("current_join_streak") or 0
		for day = 1, 7 do
			local claimed = getAttrBool(player, ("claimed_daily_rewards_%d"):format(day))
			if not claimed and streak >= day then
				return true
			end
		end
		return false
	end

	-- Update main buttons visibility
	local function updateMainButtons()
		local canClaim = hasRewardsToClaim()
		print("[DailyRewardsUI] Refresh: canClaim =", canClaim)
		if mainClaimBtn then
			mainClaimBtn.Visible = canClaim
		end
		if mainClaimedBtn then
			mainClaimedBtn.Visible = not canClaim
		end
	end

	-- Connect main button updates to attribute changes
	player:GetAttributeChangedSignal("current_join_streak"):Connect(updateMainButtons)
	for day = 1, 7 do
		player:GetAttributeChangedSignal(("claimed_daily_rewards_%d"):format(day)):Connect(updateMainButtons)
	end
	updateMainButtons() -- Initial update

	-- Main Claim button claims all available rewards
	if mainClaimBtn and mainClaimBtn:IsA("GuiButton") then
		mainClaimBtn.MouseButton1Click:Connect(function()
			playClick()
			local streak = player:GetAttribute("current_join_streak") or 0
			for day = 1, 7 do
				local claimed = getAttrBool(player, ("claimed_daily_rewards_%d"):format(day))
				if not claimed and streak >= day then
					net.claim_daily_reward:FireServer(day)
				end
			end
		end)
	end

	-- Find Skip buttons in Left frame
	local skipDayBtn = nil
	local skipAllBtn = nil

	for _, d in ipairs(rootFrame:GetDescendants()) do
		if d:IsA("GuiButton") then
			if d.Name == "SkipDay" and not skipDayBtn then
				skipDayBtn = d
			elseif d.Name == "SkipAll" and not skipAllBtn then
				skipAllBtn = d
			end
		end
	end

	if not skipDayBtn then
		warn("[DailyRewardsUI] WARNING: SkipDay button not found!")
	else
		attachSimpleHover(skipDayBtn, 1.1)
	end
	if not skipAllBtn then
		warn("[DailyRewardsUI] WARNING: SkipAll button not found!")
	else
		attachSimpleHover(skipAllBtn, 1.1)
	end

	-- Close button hover effects are handled by menuApp/init.luau setupCloseButtonHover

	-- Check if there are days left to unlock (streak < 7)
	local function hasDaysLeftToSkip()
		local streak = player:GetAttribute("current_join_streak") or 0
		return streak < 7
	end

	-- Update skip buttons visibility
	local function updateSkipButtons()
		local canSkip = hasDaysLeftToSkip()
		if skipDayBtn then
			skipDayBtn.Visible = canSkip
		end
		if skipAllBtn then
			skipAllBtn.Visible = canSkip
		end
	end

	-- Connect skip button updates to streak changes
	player:GetAttributeChangedSignal("current_join_streak"):Connect(updateSkipButtons)
	updateSkipButtons() -- Initial update

	-- Skip Day button - prompts purchase to skip 1 day
	if skipDayBtn and skipDayBtn:IsA("GuiButton") then
		skipDayBtn.MouseButton1Click:Connect(function()
			playClick()
			if not hasDaysLeftToSkip() then return end

			local skipDayProduct = ShopConfig.getItem("skip_day")
			if skipDayProduct and skipDayProduct.productId > 0 then
				MarketplaceService:PromptProductPurchase(player, skipDayProduct.productId)
			else
				warn("[DailyRewardsUI] skip_day product not configured! Skipping for free...")
				net.debug.addDay:FireServer()
			end
		end)
	end

	-- Skip All button - prompts purchase to skip all remaining days
	if skipAllBtn and skipAllBtn:IsA("GuiButton") then
		skipAllBtn.MouseButton1Click:Connect(function()
			playClick()
			if not hasDaysLeftToSkip() then return end

			local skipAllProduct = ShopConfig.getItem("skip_all")
			if skipAllProduct and skipAllProduct.productId > 0 then
				MarketplaceService:PromptProductPurchase(player, skipAllProduct.productId)
			else
				warn("[DailyRewardsUI] skip_all product not configured! Skipping all for free...")
				local streak = player:GetAttribute("current_join_streak") or 0
				for _ = streak + 1, 7 do
					net.debug.addDay:FireServer()
				end
			end
		end)
	end

	-- TimeButton badge is handled by TimeButton/LocalScript.client.luau

end

return M
