--[[
	proximity_troll.client.luau

	Adds ProximityPrompt to nearby players for quick trolling
	Press E near a player to fling them (or buy if no trolls available)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local rs = ReplicatedStorage:WaitForChild("shared")
local network = require(rs.network)

-- Configuration
local PROMPT_DISTANCE = 15 -- How close to show the prompt
local PROMPT_HOLD_TIME = 0.3 -- Quick press

-- Track prompts we've created
local playerPrompts: {[Player]: ProximityPrompt} = {}

-- Create a ProximityPrompt for a player's character
local function createPromptForPlayer(targetPlayer: Player)
	if targetPlayer == player then return end -- Don't create for self

	local character = targetPlayer.Character
	if not character then return end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	-- Check if prompt already exists
	if hrp:FindFirstChild("TrollPrompt") then return end

	-- Create the prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TrollPrompt"
	prompt.ActionText = "Fling"
	prompt.ObjectText = targetPlayer.DisplayName
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = PROMPT_HOLD_TIME
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = hrp

	-- Store reference
	playerPrompts[targetPlayer] = prompt

	-- Handle trigger
	prompt.Triggered:Connect(function(playerWhoTriggered)
		if playerWhoTriggered ~= player then return end

		-- Fire fling troll at this player
		network.troll_target:FireServer(targetPlayer.UserId)
	end)
end

-- Remove prompt when player leaves or character is removed
local function removePromptForPlayer(targetPlayer: Player)
	if playerPrompts[targetPlayer] then
		playerPrompts[targetPlayer]:Destroy()
		playerPrompts[targetPlayer] = nil
	end
end

-- Setup prompts for a player
local function setupPlayer(targetPlayer: Player)
	if targetPlayer == player then return end

	-- Create prompt when they have a character
	if targetPlayer.Character then
		createPromptForPlayer(targetPlayer)
	end

	-- Listen for character changes
	targetPlayer.CharacterAdded:Connect(function()
		task.wait(0.5) -- Wait for character to load
		createPromptForPlayer(targetPlayer)
	end)

	targetPlayer.CharacterRemoving:Connect(function()
		removePromptForPlayer(targetPlayer)
	end)
end

-- Initialize for all current players
for _, targetPlayer in Players:GetPlayers() do
	setupPlayer(targetPlayer)
end

-- Setup for new players
Players.PlayerAdded:Connect(function(targetPlayer)
	setupPlayer(targetPlayer)
end)

-- Cleanup when players leave
Players.PlayerRemoving:Connect(function(targetPlayer)
	removePromptForPlayer(targetPlayer)
end)

-- Update prompt text based on troll count
local function updatePromptText()
	local trollCount = player:GetAttribute("trolls") or 0
	local actionText = trollCount > 0 and ("Fling (" .. trollCount .. ")") or "Fling (Buy)"

	for _, prompt in playerPrompts do
		if prompt and prompt.Parent then
			prompt.ActionText = actionText
		end
	end
end

-- Listen for troll count changes
player:GetAttributeChangedSignal("trolls"):Connect(updatePromptText)

-- Initial update
task.delay(1, updatePromptText)
