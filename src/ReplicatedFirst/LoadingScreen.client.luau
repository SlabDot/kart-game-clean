--[[
	LoadingScreen.client.luau

	ReplicatedFirst loading screen - runs FIRST before anything else loads.
	Creates UI with plain Instances (no React - it's not available yet).

	Features:
	- Shows immediately when player joins
	- Removes default Roblox loading screen
	- Animated spinner
	- Progress bar with smooth fill
	- Animated loading dots
	- Skip button after 3 seconds
	- Fade out when complete
]]

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Assets
local SPINNER_IMAGE = "rbxassetid://121493742335983"

-- UI Images to preload (from img.luau)
local UI_IMAGES = {
	"rbxassetid://116787931328566",  -- heart
	"rbxassetid://71246787143802",  -- reset
	"rbxassetid://133219077034741",  -- store
	"rbxassetid://119225820298785",  -- globe
	"rbxassetid://121493742335983",  -- spins
	"rbxassetid://122606892160621",  -- skips
	"rbxassetid://79093384484040",  -- point
	"rbxassetid://138591455641847", -- troll
	"rbxassetid://15402858705",  -- money
	"rbxassetid://15402944616",  -- flag
	"rbxassetid://121493742335983", -- spinner
	"rbxassetid://76877802735707", -- arrow
	"rbxassetid://118714958195610", -- shock
	"rbxassetid://133534232527108", -- trophy
	"rbxassetid://130447456852047",  -- reward
	"rbxassetid://7072718308",   -- group
	"rbxassetid://7072725342",   -- invite
	"rbxassetid://7072719338",   -- music_on
	"rbxassetid://7072719025",   -- music_off
	"rbxassetid://7072717857",   -- favourite
	"rbxassetid://7072718035",   -- eye_on
	"rbxassetid://70411001466458", -- kart_placeholder
	"rbxassetid://111697705812279", -- checkpoint
}

-- Kart thumbnails to preload (from karts.luau)
local KART_IMAGES = {
	"rbxassetid://79041071180877",  -- hotrod
	"rbxassetid://80377444905977",  -- race_car
	"rbxassetid://98096018516852",  -- SantaMobile
	"rbxassetid://120723066333562", -- BrainRot67
	"rbxassetid://83462403212127",  -- gold_Snow_Mobile
	"rbxassetid://120581265802797", -- NewYearRocket
	"rbxassetid://130814003760549", -- offroad
	"rbxassetid://92864429870238",  -- magma
	"rbxassetid://106649131344690", -- taxi
	"rbxassetid://106536642909793", -- Airplane
	"rbxassetid://131147412180810", -- lambo
	"rbxassetid://127035113912289", -- cyber
	"rbxassetid://87506485659090",  -- police
}

-- Daily reward images to preload
local REWARD_IMAGES = {
	"rbxassetid://114438300745940", -- day 1
	"rbxassetid://121440812569810",  -- day 2
	"rbxassetid://103392558498498", -- day 3
	"rbxassetid://111568011043498", -- day 4
	"rbxassetid://111568011043498", -- day 5
	"rbxassetid://111568011043498", -- day 6
	"rbxassetid://129592653420597", -- day 7
}

-- Colors (matching React version)
local COLORS = {
	background = Color3.fromRGB(15, 15, 20),
	backgroundLight = Color3.fromRGB(25, 25, 35),
	progressBg = Color3.fromRGB(40, 40, 50),
	progressFill = Color3.fromRGB(80, 200, 120),
	progressFillLight = Color3.fromRGB(100, 220, 150),
	progressFillDark = Color3.fromRGB(60, 180, 100),
	text = Color3.fromRGB(255, 255, 255),
	textMuted = Color3.fromRGB(150, 150, 160),
	buttonBg = Color3.fromRGB(60, 60, 70),
	buttonText = Color3.fromRGB(200, 200, 210),
	buttonStroke = Color3.fromRGB(100, 100, 120),
}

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
background.BackgroundColor3 = COLORS.background
background.BorderSizePixel = 0
background.Parent = screenGui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, COLORS.backgroundLight),
	ColorSequenceKeypoint.new(1, COLORS.background),
})
gradient.Rotation = 45
gradient.Parent = background

-- Content container (for fading)
local content = Instance.new("CanvasGroup")
content.Name = "Content"
content.Size = UDim2.fromScale(1, 1)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.Parent = background

-- Title: "KART RACING"
local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(0.6, 0, 0, 60)
title.Position = UDim2.fromScale(0.5, 0.25)
title.AnchorPoint = Vector2.new(0.5, 0.5)
title.BackgroundTransparency = 1
title.Text = "KART RACING"
title.TextColor3 = COLORS.text
title.TextScaled = true
title.Font = Enum.Font.GothamBlack
title.Parent = content

local titleStroke = Instance.new("UIStroke")
titleStroke.Color = Color3.fromRGB(0, 0, 0)
titleStroke.Thickness = 3
titleStroke.Parent = title

-- Spinner
local spinner = Instance.new("ImageLabel")
spinner.Name = "Spinner"
spinner.Size = UDim2.fromScale(0.15, 0.15)
spinner.SizeConstraint = Enum.SizeConstraint.RelativeYY
spinner.Position = UDim2.fromScale(0.5, 0.4)
spinner.AnchorPoint = Vector2.new(0.5, 0.5)
spinner.BackgroundTransparency = 1
spinner.Image = SPINNER_IMAGE
spinner.ImageColor3 = Color3.new(1, 1, 1)
spinner.Parent = content

-- Progress bar background
local progressBg = Instance.new("Frame")
progressBg.Name = "ProgressBar"
progressBg.Size = UDim2.new(0.4, 0, 0, 8)
progressBg.Position = UDim2.fromScale(0.5, 0.55)
progressBg.AnchorPoint = Vector2.new(0.5, 0.5)
progressBg.BackgroundColor3 = COLORS.progressBg
progressBg.BorderSizePixel = 0
progressBg.Parent = content

local progressCorner = Instance.new("UICorner")
progressCorner.CornerRadius = UDim.new(0.5, 0)
progressCorner.Parent = progressBg

-- Progress bar fill
local progressFill = Instance.new("Frame")
progressFill.Name = "Fill"
progressFill.Size = UDim2.new(0, 0, 1, 0)
progressFill.BackgroundColor3 = COLORS.progressFill
progressFill.BorderSizePixel = 0
progressFill.Parent = progressBg

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0.5, 0)
fillCorner.Parent = progressFill

local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, COLORS.progressFillLight),
	ColorSequenceKeypoint.new(1, COLORS.progressFillDark),
})
fillGradient.Parent = progressFill

-- Percentage text
local percentText = Instance.new("TextLabel")
percentText.Name = "Percent"
percentText.Size = UDim2.new(0.1, 0, 0, 20)
percentText.Position = UDim2.fromScale(0.5, 0.58)
percentText.AnchorPoint = Vector2.new(0.5, 0)
percentText.BackgroundTransparency = 1
percentText.Text = "0%"
percentText.TextColor3 = COLORS.textMuted
percentText.TextScaled = true
percentText.Font = Enum.Font.GothamMedium
percentText.Parent = content

-- Loading text
local loadingText = Instance.new("TextLabel")
loadingText.Name = "LoadingText"
loadingText.Size = UDim2.new(0.5, 0, 0, 30)
loadingText.Position = UDim2.fromScale(0.5, 0.62)
loadingText.AnchorPoint = Vector2.new(0.5, 0.5)
loadingText.BackgroundTransparency = 1
loadingText.Text = "Loading..."
loadingText.TextColor3 = COLORS.text
loadingText.TextScaled = true
loadingText.Font = Enum.Font.GothamBold
loadingText.Parent = content

local loadingStroke = Instance.new("UIStroke")
loadingStroke.Color = Color3.fromRGB(0, 0, 0)
loadingStroke.Thickness = 2
loadingStroke.Parent = loadingText

-- Skip button (hidden initially)
local skipButton = Instance.new("TextButton")
skipButton.Name = "SkipButton"
skipButton.Size = UDim2.new(0, 120, 0, 35)
skipButton.Position = UDim2.fromScale(0.5, 0.75)
skipButton.AnchorPoint = Vector2.new(0.5, 0.5)
skipButton.BackgroundColor3 = COLORS.buttonBg
skipButton.Text = "Skip"
skipButton.TextColor3 = COLORS.buttonText
skipButton.TextScaled = true
skipButton.Font = Enum.Font.GothamBold
skipButton.Visible = false
skipButton.Parent = content

local skipCorner = Instance.new("UICorner")
skipCorner.CornerRadius = UDim.new(0, 8)
skipCorner.Parent = skipButton

local skipStroke = Instance.new("UIStroke")
skipStroke.Color = COLORS.buttonStroke
skipStroke.Thickness = 1
skipStroke.Parent = skipButton

-- ============================================================================
-- ANIMATIONS
-- ============================================================================

-- Spinner rotation
local spinnerConnection
spinnerConnection = RunService.RenderStepped:Connect(function(dt)
	spinner.Rotation = (spinner.Rotation + dt * 180) % 360
end)

-- Loading dots animation
local dotsText = "Loading"
local dotCount = 0
local dotsConnection
dotsConnection = task.spawn(function()
	while true do
		task.wait(0.4)
		dotCount = (dotCount % 3) + 1
		loadingText.Text = dotsText .. string.rep(".", dotCount)
	end
end)

-- ============================================================================
-- PROGRESS HELPERS
-- ============================================================================

local function setProgress(progress: number, text: string?)
	progress = math.clamp(progress, 0, 1)

	-- Tween progress bar
	TweenService:Create(progressFill, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
		Size = UDim2.new(progress, 0, 1, 0)
	}):Play()

	-- Update percentage
	percentText.Text = string.format("%d%%", math.floor(progress * 100))

	-- Update loading text
	if text then
		dotsText = text
	end
end

local function fadeOut(callback: () -> ())
	-- Stop animations
	if spinnerConnection then
		spinnerConnection:Disconnect()
	end
	if dotsConnection then
		task.cancel(dotsConnection)
	end

	-- Fade out
	local tween = TweenService:Create(content, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
		GroupTransparency = 1
	})
	tween:Play()

	TweenService:Create(background, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 1
	}):Play()

	tween.Completed:Connect(function()
		screenGui:Destroy()
		if callback then
			callback()
		end
	end)
end

-- ============================================================================
-- LOADING LOGIC
-- ============================================================================

-- Configuration
local MIN_LOADING_TIME = 2.5 -- Minimum seconds to show loading screen

-- Remove default Roblox loading screen
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Track if loading was skipped
local loadingComplete = false
local skipRequested = false
local startTime = os.clock()

-- Show skip button after 5 seconds (longer than min time)
task.delay(5, function()
	if not loadingComplete then
		skipButton.Visible = true
	end
end)

-- Skip button handler
skipButton.MouseButton1Click:Connect(function()
	if not loadingComplete then
		skipRequested = true
		loadingComplete = true
		fadeOut(function() end)
	end
end)

-- Main loading sequence
task.spawn(function()
	local totalSteps = 5
	local currentStep = 0

	-- Log helper: prints time with color (warn if slow, print if fast)
	local function logStep(name: string, elapsed: number, threshold: number?)
		threshold = threshold or 1.0
		local timeStr = string.format("%.2fs", elapsed)
		if elapsed > threshold then
			warn("[Loading]", name, "-", timeStr, "(slow)")
		else
			print("[Loading]", name, "-", timeStr)
		end
	end

	local function nextStep(text: string)
		currentStep += 1
		setProgress(currentStep / totalSteps, text)
	end

	print("[Loading] Started")

	-- Step 1: Wait for game to load
	local stepStart = os.clock()
	nextStep("Loading world")
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	logStep("World", os.clock() - stepStart, 8)

	if skipRequested then return end

	-- Step 2: Preload ALL assets in parallel (workspace + UI images combined)
	stepStart = os.clock()
	nextStep("Loading assets")

	-- Collect all assets into a single list for parallel preloading
	local allAssetsToPreload = {}

	-- Workspace assets (StartingArea, Track)
	local startingArea = workspace:FindFirstChild("StartingArea")
		or workspace:FindFirstChild("Spawn")
		or workspace:FindFirstChild("SpawnArea")

	if startingArea then
		for _, obj in startingArea:GetDescendants() do
			if obj:IsA("MeshPart") or obj:IsA("Texture") or obj:IsA("Decal") then
				table.insert(allAssetsToPreload, obj)
			end
		end
	end

	local track = workspace:FindFirstChild("Track")
		or workspace:FindFirstChild("Road")
		or workspace:FindFirstChild("Map")

	if track then
		for _, obj in track:GetDescendants() do
			if obj:IsA("MeshPart") or obj:IsA("Texture") or obj:IsA("Decal") then
				table.insert(allAssetsToPreload, obj)
			end
		end
	end

	-- UI images (all preloaded together)
	for _, imageId in UI_IMAGES do
		table.insert(allAssetsToPreload, imageId)
	end
	for _, imageId in KART_IMAGES do
		table.insert(allAssetsToPreload, imageId)
	end
	for _, imageId in REWARD_IMAGES do
		table.insert(allAssetsToPreload, imageId)
	end

	-- Preload all assets in a single call (parallel loading)
	if #allAssetsToPreload > 0 then
		local loaded = 0
		ContentProvider:PreloadAsync(allAssetsToPreload, function()
			loaded += 1
			local stepProgress = (currentStep - 1 + loaded / #allAssetsToPreload) / totalSteps
			setProgress(stepProgress, "Loading assets")
		end)
	end

	if skipRequested then return end
	logStep("Assets", os.clock() - stepStart, 8)

	if skipRequested then return end

	-- Step 3: Wait for player data
	stepStart = os.clock()
	nextStep("Loading player data")
	local leaderstats = player:WaitForChild("leaderstats", 30)
	if leaderstats then
		leaderstats:WaitForChild("Cash", 10)
	else
		warn("[Loading] Player data timeout!")
	end
	logStep("Player data", os.clock() - stepStart, 8)

	if skipRequested then return end

	-- Step 4: Wait for character
	stepStart = os.clock()
	nextStep("Loading character")
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	local character = player.Character
	character:WaitForChild("Humanoid", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	logStep("Character", os.clock() - stepStart, 8)

	if skipRequested then return end

	-- Step 5: Wait for UI to load
	stepStart = os.clock()
	nextStep("Loading UI")
	local playerGui = player:WaitForChild("PlayerGui", 10)
	if playerGui then
		playerGui:WaitForChild("NewUIToScript", 10)
	end
	logStep("UI", os.clock() - stepStart, 8)

	-- Ensure minimum loading time
	local elapsed = os.clock() - startTime
	if elapsed < MIN_LOADING_TIME then
		local remaining = MIN_LOADING_TIME - elapsed
		-- Wait in larger chunks (0.1s) to reduce overhead, but allow skip detection
		while remaining > 0 and not skipRequested do
			local waitTime = math.min(remaining, 0.1)
			task.wait(waitTime)
			remaining = remaining - waitTime
		end
		if skipRequested then return end
	end

	-- Complete!
	local totalTime = os.clock() - startTime
	if totalTime > 8.0 then
		warn("[Loading] Done -", string.format("%.2fs", totalTime), "(slow)")
	else
		print("[Loading] Done -", string.format("%.2fs", totalTime))
	end

	if not skipRequested then
		loadingComplete = true
		setProgress(1, "Ready!")
		task.wait(0.3)
		fadeOut(function() end)
	end
end)
