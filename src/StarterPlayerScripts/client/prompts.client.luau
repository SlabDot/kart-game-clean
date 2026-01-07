--[[
	prompts.client.luau

	Handles timed prompts for:
	- Favorite the game (at 3 minutes)
	- Enable notifications (at 5 minutes)
]]

local AvatarEditorService = game:GetService("AvatarEditorService")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")

-- Config
local FAVORITE_PROMPT_TIME = 3 * 60 -- 3 minutes in seconds
local NOTIFICATION_PROMPT_TIME = 5 * 60 -- 5 minutes in seconds

-- State
local hasFavoritePrompted = false
local hasNotificationPrompted = false

-- Prompt favorite (using AvatarEditorService - may only work for avatar items)
local function promptFavorite()
	if hasFavoritePrompted then return end
	hasFavoritePrompted = true

	pcall(function()
		AvatarEditorService:PromptSetFavorite(game.GameId, Enum.AvatarItemType.Asset, true)
	end)
end

-- Prompt notifications
local function promptNotifications()
	if hasNotificationPrompted then return end
	hasNotificationPrompted = true

	-- Check if we can prompt first
	local canPrompt = false
	pcall(function()
		canPrompt = ExperienceNotificationService:CanPromptOptInAsync()
	end)

	if canPrompt then
		pcall(function()
			ExperienceNotificationService:PromptOptIn()
		end)
	end
end

-- Track session time and trigger prompts
task.spawn(function()
	local sessionStart = tick()

	while true do
		task.wait(1)

		local elapsed = tick() - sessionStart

		-- Check favorite prompt (3 minutes)
		if not hasFavoritePrompted and elapsed >= FAVORITE_PROMPT_TIME then
			promptFavorite()
		end

		-- Check notification prompt (5 minutes)
		if not hasNotificationPrompted and elapsed >= NOTIFICATION_PROMPT_TIME then
			promptNotifications()
		end

		-- Stop loop if both prompts done
		if hasFavoritePrompted and hasNotificationPrompted then
			break
		end
	end
end)
