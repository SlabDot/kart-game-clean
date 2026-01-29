--[[
	Progress Bar - Inserted directly into TopbarPlus Center holder

	This creates a progress bar that sits in the center of the topbar,
	between the left Roblox buttons and right custom buttons.
]]

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local GuiService = game:GetService('GuiService')

local React = require(rs.dependencies.ReactLua.React)
local globals = require(rs.globals)
local img = require(rs.img)
local worldsConfig = require(rs.worlds)

-- World configuration
local currentWorld = worldsConfig.getCurrentWorld()
local BASE_ALTITUDE = currentWorld and currentWorld.baseAltitude or 0
local MAX_ALTITUDE = currentWorld and currentWorld.maxAltitude or 4025
local HEIGHT_RANGE = MAX_ALTITUDE - BASE_ALTITUDE

-- Checkpoint positions per world
local CHECKPOINT_POSITIONS_BY_WORLD = {
	hill_climb = {
		[1] = 0.83, [2] = 0.78, [3] = 0.6, [4] = 0.42,
		[5] = 0.3, [6] = 0.17, [7] = 0.1,
	},
	spiral = {
		[1] = 0.115, [2] = 0.207, [3] = 0.260, [4] = 0.275,
		[5] = 0.419, [6] = 0.496, [7] = 0.627, [8] = 0.758,
	},
}

local currentWorldId = currentWorld and currentWorld.id or "spiral"
local CHECKPOINT_POSITIONS = CHECKPOINT_POSITIONS_BY_WORLD[currentWorldId] or CHECKPOINT_POSITIONS_BY_WORLD.spiral

-- ============================================================================
-- UTILITY FUNCTIONS
-- ============================================================================

local function formatNumber(num: number): string
	local formatted = tostring(num)
	local k
	while true do
		formatted, k = string.gsub(formatted, "^(-?%d+)(%d%d%d)", "%1,%2")
		if k == 0 then break end
	end
	return formatted
end

local function getPlayerHeight(player: Player): number?
	local char = player.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	return hrp.Position.Y
end

local function calcRatio(height: number): number
	local adjustedHeight = height - BASE_ALTITUDE
	return math.clamp(adjustedHeight / HEIGHT_RANGE, 0, 1)
end

local function getDisplayHeight(rawHeight: number): number
	return math.max(0, rawHeight - BASE_ALTITUDE)
end

-- ============================================================================
-- CREATE PROGRESS BAR IN TOPBAR CENTER
-- ============================================================================

local progressBarFrame = nil
local fillBar = nil
local playerIcons = {}
local checkpointMarkers = {}

local function getAvailableWidth()
	local playerGui = ps.LocalPlayer:FindFirstChild("PlayerGui")
	if not playerGui then return 400 end

	local topbarCentered = playerGui:FindFirstChild("TopbarCentered")
	if not topbarCentered then return 400 end

	local screenWidth = topbarCentered.AbsoluteSize.X
	if screenWidth == 0 then return 400 end

	local topbarStandard = playerGui:FindFirstChild("TopbarStandard")
	if not topbarStandard then return 400 end

	local holders = topbarStandard:FindFirstChild("Holders")
	if not holders then return 400 end

	local leftHolder = holders:FindFirstChild("Left")
	local rightHolder = holders:FindFirstChild("Right")
	if not leftHolder or not rightHolder then return 400 end

	-- Where left holder starts
	local holdersStart = leftHolder.AbsolutePosition.X

	-- Find GroupIcon size in Left holder
	local groupIcon = leftHolder:FindFirstChild("GroupIcon")
	local groupIconSize = groupIcon and groupIcon.AbsoluteSize.X or 0

	-- Find SettingsMenu size in Right holder
	local settingsMenu = rightHolder:FindFirstChild("SettingsMenu")
	local settingsMenuSize = settingsMenu and settingsMenu.AbsoluteSize.X or 0

	-- Available = screen - holdersStart - groupIcon - settingsMenu - padding
	local padding = math.min(screenWidth * 0.3, 150) -- 15% of screen, max 200px
	local availableWidth = screenWidth - holdersStart - groupIconSize - settingsMenuSize - padding

	print("[ProgressBar] holdersStart:", holdersStart, "groupIcon:", groupIconSize, "settingsMenu:", settingsMenuSize, "available:", availableWidth, "screeinzie",screenWidth)

	return math.clamp(availableWidth, 0, 900)
end

local function createProgressBar(parent: Frame)
	-- Main container - sized dynamically to fit between buttons
	local container = Instance.new("Frame")
	container.Name = "ProgressBarContainer"
	container.BackgroundTransparency = 1
	container.Size = UDim2.new(0, getAvailableWidth(), 0, 44) -- 44px height like other buttons
	container.Position = UDim2.fromScale(0.55, 0.35) -- 5% more to the right, moved up
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.Parent = parent

	-- Update width when screen size changes
	task.spawn(function()
		while container and container.Parent do
			container.Size = UDim2.new(0, getAvailableWidth(), 0, 44)
			task.wait(1)
		end
	end)

	-- Background bar
	local background = Instance.new("Frame")
	background.Name = "Background"
	background.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
	background.BorderSizePixel = 0
	background.Size = UDim2.fromScale(1, 1)
	background.Parent = container

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(70, 130, 170)
	stroke.Parent = background

	-- Fill bar (right to left - inverted)
	fillBar = Instance.new("Frame")
	fillBar.Name = "Fill"
	fillBar.BackgroundColor3 = Color3.fromRGB(0, 180, 240)
	fillBar.BorderSizePixel = 0
	fillBar.AnchorPoint = Vector2.new(1, 0)
	fillBar.Position = UDim2.fromScale(1, 0)
	fillBar.Size = UDim2.fromScale(1, 1)
	fillBar.ZIndex = 2
	fillBar.Parent = background

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.new(0.85, 0.85, 0.85)),
		ColorSequenceKeypoint.new(1, Color3.new(0.45, 0.45, 0.45)),
	})
	gradient.Rotation = 90
	gradient.Parent = fillBar

	-- Create checkpoint markers
	for i, pos in CHECKPOINT_POSITIONS do
		local marker = Instance.new("ImageLabel")
		marker.Name = "Checkpoint" .. i
		marker.SizeConstraint = Enum.SizeConstraint.RelativeYY
		marker.Size = UDim2.fromScale(0.9, 0.9)
		marker.AnchorPoint = Vector2.new(0.5, 0.5)
		marker.Position = UDim2.fromScale(pos, 0.5)
		marker.BackgroundTransparency = 1
		marker.Image = img.checkpoint
		marker.ZIndex = 5
		marker.Parent = background
		checkpointMarkers[i] = marker
	end

	-- Trophy at far left (start)
	local trophy = Instance.new("ImageLabel")
	trophy.Name = "Trophy"
	trophy.SizeConstraint = Enum.SizeConstraint.RelativeYY
	trophy.Size = UDim2.fromScale(1.1, 1.1)
	trophy.AnchorPoint = Vector2.new(0.5, 0.5)
	trophy.Position = UDim2.new(0, -8, 0.5, 0)
	trophy.BackgroundTransparency = 1
	trophy.Image = img.trophy
	trophy.ZIndex = 10
	trophy.Parent = container

	-- Trophy animation: scale up → wobble → scale down (repeating)
	local TweenService = game:GetService('TweenService')
	task.spawn(function()
		while trophy and trophy.Parent do
			-- Scale up
			local scaleUp = TweenService:Create(trophy, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
				Size = UDim2.fromScale(1.3, 1.3)
			})
			scaleUp:Play()
			scaleUp.Completed:Wait()

			-- Wobble
			local wobbleTime = 1.5
			local startTime = tick()
			while (tick() - startTime) < wobbleTime and trophy and trophy.Parent do
				local elapsed = tick() - startTime
				local intensity = math.max(0, 12 - elapsed * 6)
				trophy.Rotation = math.sin(elapsed * 12) * intensity
				task.wait()
			end
			trophy.Rotation = 0

			-- Scale down
			local scaleDown = TweenService:Create(trophy, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = UDim2.fromScale(1.1, 1.1)
			})
			scaleDown:Play()
			scaleDown.Completed:Wait()

			-- Wait before repeating
			task.wait(2)
		end
	end)

	progressBarFrame = container
	return container
end

local function updateProgressBar()
	if not progressBarFrame or not fillBar then return end

	local localPlayer = ps.LocalPlayer
	local height = getPlayerHeight(localPlayer)
	if not height then return end

	local ratio = calcRatio(height)
	local displayH = math.round(getDisplayHeight(height))

	-- Update fill bar (inverted: full at 0, empty at max)
	local inverted = 1 - ratio
	fillBar.Size = UDim2.fromScale(math.max(0.01, inverted), 1)

	-- Update checkpoint markers
	for i, marker in checkpointMarkers do
		local pos = CHECKPOINT_POSITIONS[i]
		local passed = ratio >= pos
		marker.ImageColor3 = if passed then Color3.fromRGB(180, 180, 180) else Color3.fromRGB(255, 255, 255)
		marker.ImageTransparency = if passed then 0.4 else 0
	end

	-- Update player icons
	for _, player in ps:GetPlayers() do
		local playerHeight = getPlayerHeight(player)
		if playerHeight then
			local playerRatio = calcRatio(playerHeight)
			local icon = playerIcons[player.UserId]

			if not icon then
				-- Create new icon
				icon = Instance.new("ImageLabel")
				icon.Name = "Player_" .. player.UserId
				icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
				icon.Size = UDim2.fromScale(if player == localPlayer then 1 else 0.85, if player == localPlayer then 1 else 0.85)
				icon.AnchorPoint = Vector2.new(0.5, 0.5)
				icon.BackgroundTransparency = 1
				icon.ZIndex = if player == localPlayer then 10 else 8
				icon.Parent = progressBarFrame:FindFirstChild("Background")

				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(1, 0)
				corner.Parent = icon

				local iconStroke = Instance.new("UIStroke")
				iconStroke.Thickness = 2
				iconStroke.Color = Color3.new(1, 1, 1)
				iconStroke.Parent = icon

				-- Load thumbnail
				task.spawn(function()
					local success, result = pcall(function()
						return ps:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
					end)
					if success and icon then
						icon.Image = result
					end
				end)

				playerIcons[player.UserId] = icon
			end

			icon.Position = UDim2.fromScale(playerRatio, 0.5)
		end
	end

	-- Clean up icons for players who left
	for odUserId, icon in playerIcons do
		local found = false
		for _, player in ps:GetPlayers() do
			if player.UserId == odUserId then
				found = true
				break
			end
		end
		if not found then
			icon:Destroy()
			playerIcons[odUserId] = nil
		end
	end
end

-- ============================================================================
-- INITIALIZATION - Find TopbarCentered and insert progress bar
-- ============================================================================

local initialized = false

local function initProgressBar()
	if initialized or globals.isEditor then return end

	local localPlayer = ps.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	-- Wait for TopbarCentered to be created by TopbarPlus
	local topbarCentered = nil
	for _ = 1, 50 do -- Try for 5 seconds
		topbarCentered = playerGui:FindFirstChild("TopbarCentered")
		if topbarCentered then break end
		task.wait(0.1)
	end

	if not topbarCentered then
		warn("[ProgressBar] TopbarCentered not found")
		return
	end

	local holders = topbarCentered:WaitForChild("Holders", 5)
	if not holders then
		warn("[ProgressBar] Holders not found")
		return
	end

	local center = holders:WaitForChild("Center", 5)
	if not center then
		warn("[ProgressBar] Center holder not found")
		return
	end

	-- Create the progress bar in the center holder
	createProgressBar(center)
	initialized = true

	-- Start update loop
	task.spawn(function()
		while progressBarFrame and progressBarFrame.Parent do
			updateProgressBar()
			task.wait(0.15)
		end
	end)
end

-- Start initialization
task.spawn(initProgressBar)

-- ============================================================================
-- REACT COMPONENT - Studs text display for main menu
-- ============================================================================

local RunService = game:GetService('RunService')
local Trove = require(rs.dependencies.Trove)
local StyledText = require('../components/styled-text')

local function ProgressApp()
	local localPlayer = ps.LocalPlayer

	-- Track height for display
	local displayHeight, setDisplayHeight = React.useState(0)

	-- Update height periodically
	React.useEffect(function()
		if globals.isEditor then return end

		local maid = Trove.new()

		maid:Add(RunService.Heartbeat:Connect(function()
			local height = getPlayerHeight(localPlayer)
			if height then
				local newHeight = math.round(getDisplayHeight(height))
				setDisplayHeight(newHeight)
			end
		end))

		return function()
			maid:Destroy()
		end
	end, {})

	-- Studs text display for main menu (no background, just text)
	return React.createElement('TextLabel', {
		Name = "StudsDisplay",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 80),
		Size = UDim2.new(0.18, 0, 0.05, 0), -- 18% width, 5% height - bigger
		BackgroundTransparency = 1,
		Text = formatNumber(displayHeight) .. " STUDS",
		TextColor3 = Color3.fromRGB(0, 210, 255),
		TextScaled = true,
		Font = Enum.Font.GothamBlack,
	}, {
		React.createElement('UIStroke', {
			Color = Color3.fromRGB(0, 40, 80),
			Thickness = 2,
		}),
	})
end

-- Functions to show/hide progress bar
local function hideProgressBar()
	if progressBarFrame then
		progressBarFrame.Visible = false
	end
end

local function showProgressBar()
	if progressBarFrame then
		-- Recalculate size before showing
		progressBarFrame.Size = UDim2.new(0, getAvailableWidth(), 0, 44)
		progressBarFrame.Visible = true
	end
end

-- Export module with component and control functions
return {
	App = ProgressApp,
	hide = hideProgressBar,
	show = showProgressBar,
}
