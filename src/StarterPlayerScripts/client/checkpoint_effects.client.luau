--[[
	checkpoint_effects.client.luau

	Client-side effects when reaching a checkpoint:
	- Screen flash
	- UI notification popup
	- Sound effect (local, more responsive)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ============================================================================
-- CONFIGURATION (Snow themed)
-- ============================================================================
local CONFIG = {
	NOTIFICATION_DURATION = 2.5,
	FLASH_COLOR = Color3.fromRGB(120, 200, 255), -- Icy blue light
	ACCENT_COLOR = Color3.fromRGB(100, 200, 190), -- Icy teal
	BACKGROUND_COLOR = Color3.fromRGB(30, 55, 90), -- Midnight dark
	SOUND_ID = "rbxassetid://5153734236",
	PARTICLE_COUNT = 30, -- Reduced from 100 for mobile performance
	CHECKPOINTS_FOLDER = "Checkpoints", -- Folder name in workspace
}

-- Pre-create reusable sound (avoids Instance.new each checkpoint)
local checkpointSound = Instance.new("Sound")
checkpointSound.SoundId = CONFIG.SOUND_ID
checkpointSound.Volume = 0.8
checkpointSound.Parent = SoundService

-- ============================================================================
-- CREATE NOTIFICATION GUI
-- ============================================================================
local function createNotificationGui()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CheckpointNotification"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.DisplayOrder = 100
	screenGui.Parent = playerGui

	-- Screen flash overlay
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = CONFIG.FLASH_COLOR
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 1
	flash.Parent = screenGui

	-- Notification container (snow themed - midnight blue)
	local container = Instance.new("Frame")
	container.Name = "Container"
	container.Size = UDim2.new(0, 300, 0, 80)
	container.Position = UDim2.new(0.5, 0, 0.2, 0)
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.BackgroundColor3 = CONFIG.BACKGROUND_COLOR
	container.BackgroundTransparency = 0.15
	container.BorderSizePixel = 0
	container.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = container

	-- Icy teal stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = CONFIG.ACCENT_COLOR
	stroke.Thickness = 2
	stroke.Transparency = 0
	stroke.Parent = container

	-- Title text
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.Position = UDim2.new(0, 0, 0, 0)
	title.BackgroundTransparency = 1
	title.Text = "CHECKPOINT"
	title.TextColor3 = CONFIG.FLASH_COLOR
	title.Font = Enum.Font.GothamBold
	title.TextSize = 24
	title.TextScaled = false
	title.Parent = container

	-- Stage text
	local stageText = Instance.new("TextLabel")
	stageText.Name = "StageText"
	stageText.Size = UDim2.new(1, 0, 0.5, 0)
	stageText.Position = UDim2.new(0, 0, 0.5, 0)
	stageText.BackgroundTransparency = 1
	stageText.Text = "Stage 1"
	stageText.TextColor3 = Color3.fromRGB(255, 255, 255)
	stageText.Font = Enum.Font.GothamMedium
	stageText.TextSize = 18
	stageText.TextScaled = false
	stageText.Parent = container

	-- Start hidden
	container.Position = UDim2.new(0.5, 0, -0.2, 0)
	container.BackgroundTransparency = 1
	title.TextTransparency = 1
	stageText.TextTransparency = 1
	stroke.Transparency = 1

	return screenGui, container, flash, title, stageText, stroke
end

local screenGui, container, flash, title, stageText, stroke = createNotificationGui()

-- ============================================================================
-- EMIT PARTICLES FROM CHECKPOINT (CLIENT-SIDE)
-- Disabled for mobile performance
-- ============================================================================
--[[
local function emitCheckpointParticles(checkpointNum: number)
	local checkpointsFolder = workspace:FindFirstChild(CONFIG.CHECKPOINTS_FOLDER)
	if not checkpointsFolder then return end

	-- Find checkpoint by number (handles names like "Checkpoint1", "1", etc.)
	local checkpoint = nil
	for _, child in checkpointsFolder:GetChildren() do
		local num = tonumber(child.Name:match("%d+"))
		if num == checkpointNum then
			checkpoint = child
			break
		end
	end

	if not checkpoint then return end

	-- Find particle emitters and emit
	local particleSpawner = checkpoint:FindFirstChild("ParticleSpawner", true)
	local particles = checkpoint:FindFirstChild("CheckpointParticles", true)

	if particleSpawner then
		local emitter = particleSpawner:IsA("ParticleEmitter") and particleSpawner
			or particleSpawner:FindFirstChildWhichIsA("ParticleEmitter")
		if emitter then
			emitter:Emit(CONFIG.PARTICLE_COUNT)
		else
			for _, child in particleSpawner:GetDescendants() do
				if child:IsA("ParticleEmitter") then
					child:Emit(CONFIG.PARTICLE_COUNT)
				end
			end
		end
	elseif particles then
		particles:Emit(CONFIG.PARTICLE_COUNT)
	end
end
--]]

-- ============================================================================
-- PLAY CHECKPOINT EFFECT
-- ============================================================================
local function playCheckpointEffect(checkpointNum: number)
	-- Emit particles from checkpoint (disabled for mobile performance)
	-- emitCheckpointParticles(checkpointNum)

	-- Update text
	stageText.Text = "Stage " .. checkpointNum

	-- Screen flash
	flash.BackgroundTransparency = 0.7
	local flashTween = TweenService:Create(flash, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1
	})
	flashTween:Play()

	-- Slide in notification
	container.Position = UDim2.new(0.5, 0, -0.2, 0)
	container.BackgroundTransparency = 1
	title.TextTransparency = 1
	stageText.TextTransparency = 1
	stroke.Transparency = 1

	local slideInInfo = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local fadeInInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	TweenService:Create(container, slideInInfo, {Position = UDim2.new(0.5, 0, 0.15, 0)}):Play()
	TweenService:Create(container, fadeInInfo, {BackgroundTransparency = 0.2}):Play()
	TweenService:Create(title, fadeInInfo, {TextTransparency = 0}):Play()
	TweenService:Create(stageText, fadeInInfo, {TextTransparency = 0}):Play()
	TweenService:Create(stroke, fadeInInfo, {Transparency = 0}):Play()

	-- Play reusable sound
	checkpointSound:Play()

	-- Wait and slide out
	task.delay(CONFIG.NOTIFICATION_DURATION, function()
		local slideOutInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

		TweenService:Create(container, slideOutInfo, {Position = UDim2.new(0.5, 0, -0.2, 0)}):Play()
		TweenService:Create(container, slideOutInfo, {BackgroundTransparency = 1}):Play()
		TweenService:Create(title, slideOutInfo, {TextTransparency = 1}):Play()
		TweenService:Create(stageText, slideOutInfo, {TextTransparency = 1}):Play()
		TweenService:Create(stroke, slideOutInfo, {Transparency = 1}):Play()
	end)
end

-- ============================================================================
-- LISTEN FOR CHECKPOINT EVENTS
-- ============================================================================
local checkpointReachedEvent = ReplicatedStorage:WaitForChild("CheckpointReached", 30)

if checkpointReachedEvent then
	checkpointReachedEvent.OnClientEvent:Connect(function(checkpointNum)
		playCheckpointEffect(checkpointNum)
	end)
end
