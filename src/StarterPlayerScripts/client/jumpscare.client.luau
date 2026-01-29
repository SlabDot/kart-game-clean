--[[
	jumpscare.client.luau

	Handles receiving jumpscare effect from server
	Shows fullscreen scary image + plays loud sound
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local rs = ReplicatedStorage:WaitForChild("shared")
local network = require(rs.network)

-- Configuration
local JUMPSCARE_IMAGE = "rbxassetid://138591455641847" -- Troll/scary image
local JUMPSCARE_DURATION = 1.5 -- seconds

-- Create jumpscare GUI (hidden by default)
local function createJumpscareGui(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "JumpscareGui"
	gui.DisplayOrder = 999 -- Show on top of everything
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.Parent = playerGui

	-- Fullscreen image
	local image = Instance.new("ImageLabel")
	image.Name = "ScaryImage"
	image.Size = UDim2.new(1, 0, 1, 0)
	image.Position = UDim2.new(0, 0, 0, 0)
	image.BackgroundColor3 = Color3.new(0, 0, 0)
	image.Image = JUMPSCARE_IMAGE
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = gui

	-- Jumpscare sound
	local sound = Instance.new("Sound")
	sound.Name = "JumpscareSound"
	sound.SoundId = "rbxassetid://71625735654148" -- Horror sting sound
	sound.Volume = 2
	sound.Parent = gui

	return gui
end

local jumpscareGui = createJumpscareGui()

-- Show jumpscare effect
local function showJumpscare(trollerName: string?)
	if jumpscareGui.Enabled then return end -- Already showing

	-- Show GUI and play sound
	jumpscareGui.Enabled = true

	local sound = jumpscareGui:FindFirstChild("JumpscareSound") :: Sound
	if sound then
		sound:Play()
	end

	-- Shake effect on the image
	local image = jumpscareGui:FindFirstChild("ScaryImage") :: ImageLabel
	if image then
		task.spawn(function()
			local startTime = tick()
			while tick() - startTime < JUMPSCARE_DURATION and jumpscareGui.Enabled do
				local shakeX = math.random(-10, 10)
				local shakeY = math.random(-10, 10)
				image.Position = UDim2.new(0, shakeX, 0, shakeY)
				task.wait(0.03)
			end
			image.Position = UDim2.new(0, 0, 0, 0)
		end)
	end

	-- Auto-hide after duration
	task.delay(JUMPSCARE_DURATION, function()
		jumpscareGui.Enabled = false
	end)
end

-- Listen for jumpscare from server
network.jumpscare_client.OnClientEvent:Connect(function(trollerName)
	showJumpscare(trollerName)
end)
