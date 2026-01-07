--[[
	LoadingScreen.client.luau

	Racing-themed loading screen for Drive Up
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

ReplicatedFirst:RemoveDefaultLoadingScreen()

-- ============================================================================
-- CREATE UI
-- ============================================================================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "LoadingScreen"
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 100
screenGui.Parent = playerGui

-- Background
local background = Instance.new("Frame")
background.Name = "Background"
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(15, 25, 45)
background.BorderSizePixel = 0
background.Parent = screenGui

-- Racing stripes (diagonal)
for i = 1, 8 do
	local stripe = Instance.new("Frame")
	stripe.Name = "Stripe" .. i
	stripe.Size = UDim2.new(0, 60, 3, 0)
	stripe.Position = UDim2.fromScale(-0.1 + (i * 0.15), 0.5)
	stripe.AnchorPoint = Vector2.new(0.5, 0.5)
	stripe.Rotation = -35
	stripe.BackgroundColor3 = Color3.fromRGB(30, 50, 80)
	stripe.BackgroundTransparency = 0.7
	stripe.BorderSizePixel = 0
	stripe.ZIndex = 0
	stripe.Parent = background
end

-- Speed lines container (left side)
local speedLinesLeft = Instance.new("Frame")
speedLinesLeft.Name = "SpeedLinesLeft"
speedLinesLeft.Size = UDim2.fromScale(0.3, 1)
speedLinesLeft.Position = UDim2.fromScale(0, 0)
speedLinesLeft.BackgroundTransparency = 1
speedLinesLeft.ClipsDescendants = true
speedLinesLeft.Parent = background

-- Speed lines container (right side)
local speedLinesRight = Instance.new("Frame")
speedLinesRight.Name = "SpeedLinesRight"
speedLinesRight.Size = UDim2.fromScale(0.3, 1)
speedLinesRight.Position = UDim2.fromScale(0.7, 0)
speedLinesRight.BackgroundTransparency = 1
speedLinesRight.ClipsDescendants = true
speedLinesRight.Parent = background

-- Create speed lines
local speedLines = {}
for side = 1, 2 do
	local container = side == 1 and speedLinesLeft or speedLinesRight
	for i = 1, 6 do
		local line = Instance.new("Frame")
		line.Name = "SpeedLine" .. i
		line.Size = UDim2.new(1.5, 0, 0, 2 + math.random(1, 3))
		line.Position = UDim2.fromScale(side == 1 and 1 or -0.5, 0.1 + (i * 0.13))
		line.BackgroundColor3 = Color3.fromRGB(80, 150, 255)
		line.BackgroundTransparency = 0.5 + math.random() * 0.3
		line.BorderSizePixel = 0
		line.Parent = container
		table.insert(speedLines, {line = line, side = side, speed = 0.8 + math.random() * 0.5})
	end
end

-- Content container
local content = Instance.new("CanvasGroup")
content.Name = "Content"
content.Size = UDim2.fromScale(1, 1)
content.BackgroundTransparency = 1
content.Parent = background

-- Checkered flag strip (top)
local checkerTop = Instance.new("Frame")
checkerTop.Name = "CheckerTop"
checkerTop.Size = UDim2.new(1, 0, 0, 25)
checkerTop.Position = UDim2.fromScale(0, 0)
checkerTop.BackgroundColor3 = Color3.new(0, 0, 0)
checkerTop.BorderSizePixel = 0
checkerTop.Parent = content

for i = 0, 30 do
	local square = Instance.new("Frame")
	square.Size = UDim2.new(0, 25, 0.5, 0)
	square.Position = UDim2.new(0, i * 25, (i % 2 == 0) and 0 or 0.5, 0)
	square.BackgroundColor3 = Color3.new(1, 1, 1)
	square.BorderSizePixel = 0
	square.Parent = checkerTop
end

-- Checkered flag strip (bottom)
local checkerBottom = Instance.new("Frame")
checkerBottom.Name = "CheckerBottom"
checkerBottom.Size = UDim2.new(1, 0, 0, 25)
checkerBottom.Position = UDim2.fromScale(0, 1)
checkerBottom.AnchorPoint = Vector2.new(0, 1)
checkerBottom.BackgroundColor3 = Color3.new(0, 0, 0)
checkerBottom.BorderSizePixel = 0
checkerBottom.Parent = content

for i = 0, 30 do
	local square = Instance.new("Frame")
	square.Size = UDim2.new(0, 25, 0.5, 0)
	square.Position = UDim2.new(0, i * 25, (i % 2 == 0) and 0 or 0.5, 0)
	square.BackgroundColor3 = Color3.new(1, 1, 1)
	square.BorderSizePixel = 0
	square.Parent = checkerBottom
end

-- Center container
local center = Instance.new("Frame")
center.Name = "Center"
center.Size = UDim2.fromScale(0.8, 0.6)
center.Position = UDim2.fromScale(0.5, 0.5)
center.AnchorPoint = Vector2.new(0.5, 0.5)
center.BackgroundTransparency = 1
center.Parent = content

-- Kart emoji/icon
local kartIcon = Instance.new("TextLabel")
kartIcon.Name = "KartIcon"
kartIcon.Size = UDim2.new(0, 80, 0, 80)
kartIcon.Position = UDim2.fromScale(0.5, 0.18)
kartIcon.AnchorPoint = Vector2.new(0.5, 0.5)
kartIcon.BackgroundTransparency = 1
kartIcon.Text = "🏎️"
kartIcon.TextScaled = true
kartIcon.Parent = center

-- Main title "DRIVE UP"
local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(0.9, 0, 0, 70)
title.Position = UDim2.fromScale(0.5, 0.38)
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.BackgroundTransparency = 1
title.Text = "DRIVE UP"
title.TextColor3 = Color3.new(1, 1, 1)
title.TextScaled = true
title.Font = Enum.Font.GothamBlack
title.Parent = center

local titleStroke = Instance.new("UIStroke")
titleStroke.Color = Color3.fromRGB(255, 150, 0)
titleStroke.Thickness = 4
titleStroke.Parent = title

local titleGradient = Instance.new("UIGradient")
titleGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 50)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 200, 50)),
})
titleGradient.Parent = title

-- Racing flags decorations
local flagLeft = Instance.new("TextLabel")
flagLeft.Size = UDim2.new(0, 40, 0, 40)
flagLeft.Position = UDim2.fromScale(0.15, 0.38)
flagLeft.AnchorPoint = Vector2.new(0.5, 0.5)
flagLeft.BackgroundTransparency = 1
flagLeft.Text = "🏁"
flagLeft.TextScaled = true
flagLeft.Rotation = -15
flagLeft.Parent = center

local flagRight = Instance.new("TextLabel")
flagRight.Size = UDim2.new(0, 40, 0, 40)
flagRight.Position = UDim2.fromScale(0.85, 0.38)
flagRight.AnchorPoint = Vector2.new(0.5, 0.5)
flagRight.BackgroundTransparency = 1
flagRight.Text = "🏁"
flagRight.TextScaled = true
flagRight.Rotation = 15
flagRight.Parent = center

-- Subtitle with racing theme
local subtitle = Instance.new("TextLabel")
subtitle.Name = "Subtitle"
subtitle.Size = UDim2.new(0.6, 0, 0, 22)
subtitle.Position = UDim2.fromScale(0.5, 0.50)
subtitle.AnchorPoint = Vector2.new(0.5, 0.5)
subtitle.BackgroundTransparency = 1
subtitle.Text = "🔥 START YOUR ENGINES! 🔥"
subtitle.TextColor3 = Color3.fromRGB(255, 180, 80)
subtitle.TextScaled = true
subtitle.Font = Enum.Font.GothamBold
subtitle.Parent = center

-- Progress bar background (racing style)
local barBg = Instance.new("Frame")
barBg.Name = "BarBackground"
barBg.Size = UDim2.new(0.6, 0, 0, 20)
barBg.Position = UDim2.fromScale(0.5, 0.65)
barBg.AnchorPoint = Vector2.new(0.5, 0.5)
barBg.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
barBg.BorderSizePixel = 0
barBg.Parent = center

local barBgCorner = Instance.new("UICorner")
barBgCorner.CornerRadius = UDim.new(0, 6)
barBgCorner.Parent = barBg

local barBgStroke = Instance.new("UIStroke")
barBgStroke.Color = Color3.fromRGB(80, 80, 90)
barBgStroke.Thickness = 2
barBgStroke.Parent = barBg

-- Progress bar fill
local barFill = Instance.new("Frame")
barFill.Name = "Fill"
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
barFill.BorderSizePixel = 0
barFill.Parent = barBg

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0, 6)
fillCorner.Parent = barFill

local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 100, 0)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 200, 0)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 150, 0)),
})
fillGradient.Parent = barFill

-- Racing stripes on progress bar
for i = 1, 15 do
	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 3, 1, 0)
	stripe.Position = UDim2.new(0, i * 25, 0, 0)
	stripe.BackgroundColor3 = Color3.new(1, 1, 1)
	stripe.BackgroundTransparency = 0.7
	stripe.BorderSizePixel = 0
	stripe.Parent = barFill
end

-- Status text
local statusText = Instance.new("TextLabel")
statusText.Name = "Status"
statusText.Size = UDim2.new(0.5, 0, 0, 20)
statusText.Position = UDim2.fromScale(0.5, 0.75)
statusText.AnchorPoint = Vector2.new(0.5, 0.5)
statusText.BackgroundTransparency = 1
statusText.Text = "Warming up..."
statusText.TextColor3 = Color3.fromRGB(180, 180, 190)
statusText.TextScaled = true
statusText.Font = Enum.Font.GothamMedium
statusText.Parent = center

-- Percentage
local percentText = Instance.new("TextLabel")
percentText.Name = "Percent"
percentText.Size = UDim2.new(0, 50, 0, 20)
percentText.Position = UDim2.fromScale(0.5, 0.65)
percentText.AnchorPoint = Vector2.new(0.5, 0.5)
percentText.BackgroundTransparency = 1
percentText.Text = "0%"
percentText.TextColor3 = Color3.new(1, 1, 1)
percentText.TextScaled = true
percentText.Font = Enum.Font.GothamBlack
percentText.ZIndex = 5
percentText.Parent = center

local percentStroke = Instance.new("UIStroke")
percentStroke.Color = Color3.fromRGB(0, 0, 0)
percentStroke.Thickness = 2
percentStroke.Parent = percentText

-- Tips at bottom
local tips = {
	"💨 Tip: Use NITRO for a speed boost!",
	"🏆 Tip: Reach checkpoints to save progress!",
	"🎮 Tip: Works with keyboard, gamepad & touch!",
	"⚡ Tip: Drift around corners for style!",
	"🚗 Tip: Unlock new karts in the shop!",
}

local tipText = Instance.new("TextLabel")
tipText.Name = "Tip"
tipText.Size = UDim2.new(0.8, 0, 0, 18)
tipText.Position = UDim2.fromScale(0.5, 0.88)
tipText.AnchorPoint = Vector2.new(0.5, 0.5)
tipText.BackgroundTransparency = 1
tipText.Text = tips[math.random(1, #tips)]
tipText.TextColor3 = Color3.fromRGB(120, 180, 255)
tipText.TextScaled = true
tipText.Font = Enum.Font.Gotham
tipText.Parent = center

-- ============================================================================
-- ANIMATIONS
-- ============================================================================

-- Speed lines animation
task.spawn(function()
	while speedLinesLeft.Parent do
		for _, data in ipairs(speedLines) do
			local line = data.line
			local side = data.side
			local speed = data.speed

			if side == 1 then
				line.Position = UDim2.new(line.Position.X.Scale - speed * 0.05, 0, line.Position.Y.Scale, 0)
				if line.Position.X.Scale < -0.5 then
					line.Position = UDim2.fromScale(1, 0.1 + math.random() * 0.8)
					line.BackgroundTransparency = 0.5 + math.random() * 0.3
				end
			else
				line.Position = UDim2.new(line.Position.X.Scale + speed * 0.05, 0, line.Position.Y.Scale, 0)
				if line.Position.X.Scale > 1 then
					line.Position = UDim2.fromScale(-0.5, 0.1 + math.random() * 0.8)
					line.BackgroundTransparency = 0.5 + math.random() * 0.3
				end
			end
		end
		task.wait(0.03)
	end
end)

-- Kart bounce animation
task.spawn(function()
	local baseY = 0.18
	local time = 0
	while kartIcon.Parent do
		time = time + 0.1
		local bounce = math.sin(time * 3) * 0.02
		local tilt = math.sin(time * 2) * 5
		kartIcon.Position = UDim2.fromScale(0.5, baseY + bounce)
		kartIcon.Rotation = tilt
		task.wait(0.03)
	end
end)

-- Checkered flag scroll
task.spawn(function()
	local offset = 0
	while checkerTop.Parent do
		offset = (offset + 1) % 50
		for i, child in ipairs(checkerTop:GetChildren()) do
			if child:IsA("Frame") then
				child.Position = UDim2.new(0, (i-1) * 25 - offset, child.Position.Y.Scale, 0)
			end
		end
		for i, child in ipairs(checkerBottom:GetChildren()) do
			if child:IsA("Frame") then
				child.Position = UDim2.new(0, (i-1) * 25 + offset, child.Position.Y.Scale, 0)
			end
		end
		task.wait(0.05)
	end
end)

-- Title shimmer
task.spawn(function()
	local offset = 0
	while title.Parent do
		offset = (offset + 0.02) % 1
		titleGradient.Offset = Vector2.new(offset - 0.5, 0)
		task.wait(0.03)
	end
end)

-- Flag wave
task.spawn(function()
	local time = 0
	while flagLeft.Parent do
		time = time + 0.15
		flagLeft.Rotation = -15 + math.sin(time) * 10
		flagRight.Rotation = 15 + math.sin(time + 1) * 10
		task.wait(0.03)
	end
end)

-- Cycle tips
task.spawn(function()
	while tipText.Parent do
		task.wait(4)
		TweenService:Create(tipText, TweenInfo.new(0.3), {TextTransparency = 1}):Play()
		task.wait(0.3)
		tipText.Text = tips[math.random(1, #tips)]
		TweenService:Create(tipText, TweenInfo.new(0.3), {TextTransparency = 0}):Play()
	end
end)

-- ============================================================================
-- PROGRESS
-- ============================================================================

local function setProgress(progress: number, text: string?)
	progress = math.clamp(progress, 0, 1)

	TweenService:Create(barFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(progress, 1)
	}):Play()

	percentText.Text = math.floor(progress * 100) .. "%"

	if text then
		statusText.Text = text
	end
end

local function fadeOut()
	local tween = TweenService:Create(content, TweenInfo.new(0.5), {GroupTransparency = 1})
	tween:Play()
	TweenService:Create(background, TweenInfo.new(0.5), {BackgroundTransparency = 1}):Play()
	tween.Completed:Wait()
	screenGui:Destroy()
end

-- ============================================================================
-- LOADING
-- ============================================================================

task.spawn(function()
	local startTime = os.clock()

	setProgress(0.1, "Revving engines...")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end

	setProgress(0.3, "Loading the track...")
	local assets = {}
	local rs = game:GetService("ReplicatedStorage")
	for _, desc in rs:GetDescendants() do
		if desc:IsA("ImageLabel") or desc:IsA("ImageButton") or desc:IsA("Decal") then
			table.insert(assets, desc)
		end
	end

	if #assets > 0 then
		local loaded = 0
		ContentProvider:PreloadAsync(assets, function()
			loaded += 1
			setProgress(0.3 + (loaded / #assets) * 0.3, "Loading assets...")
		end)
	end

	setProgress(0.65, "Preparing your kart...")
	if not player.Character then
		player.CharacterAdded:Wait()
	end

	setProgress(0.85, "Final checks...")
	player:WaitForChild("PlayerGui"):WaitForChild("NewUIToScript", 10)

	setProgress(1, "GO GO GO!")

	-- Minimum loading time (3.5 seconds total)
	local elapsed = os.clock() - startTime
	if elapsed < 3.5 then
		task.wait(3.5 - elapsed)
	end

	task.wait(0.5)
	fadeOut()
end)
