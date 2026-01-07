--[[
	BadgeService.luau

	Handles awarding badges to players for checkpoints, wins, and milestones.
	Uses the Roblox BadgeService to award badges.
]]

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("shared")
local badges = require(shared:WaitForChild("badges"))
local worldsConfig = require(shared:WaitForChild("worlds"))

local Provider = {}

-- Cache for which badges players already own (to avoid repeated API calls)
local playerBadgeCache: {[number]: {[number]: boolean}} = {}

-- Safe wrapper to award a badge (handles errors and checks if already owned)
-- Runs in separate thread to avoid blocking gameplay
local function awardBadge(player: Player, badgeId: number)
	if not badgeId then return end

	local userId = player.UserId

	-- Check cache first (synchronous, fast)
	if playerBadgeCache[userId] and playerBadgeCache[userId][badgeId] then
		return
	end

	-- Run badge API calls in separate thread to avoid lag
	task.spawn(function()
		-- Check if player already owns the badge
		local success, hasBadge = pcall(function()
			return BadgeService:UserHasBadgeAsync(userId, badgeId)
		end)

		if not success then
			warn("[Badge] Check failed:", badges.getName(badgeId), "-", hasBadge)
			return
		end

		if hasBadge then
			playerBadgeCache[userId] = playerBadgeCache[userId] or {}
			playerBadgeCache[userId][badgeId] = true
			return
		end

		-- Award the badge
		local awardSuccess, awardError = pcall(function()
			BadgeService:AwardBadge(userId, badgeId)
		end)

		if awardSuccess then
			playerBadgeCache[userId] = playerBadgeCache[userId] or {}
			playerBadgeCache[userId][badgeId] = true
		else
			warn("[Badge] Award failed:", badges.getName(badgeId), "-", awardError)
		end
	end)
end

-- Award the welcome badge
function Provider.awardWelcomeBadge(player: Player)
	awardBadge(player, badges.welcome)
end

-- Award a checkpoint badge (per-world)
function Provider.awardCheckpointBadge(player: Player, checkpointNum: number)
	-- Get current world
	local currentWorld = worldsConfig.getCurrentWorld()
	local worldId = currentWorld and currentWorld.id or "hill_climb"

	-- Get world-specific checkpoint badges
	local worldBadges = badges.checkpoints[worldId]
	if worldBadges then
		local badgeId = worldBadges[checkpointNum]
		if badgeId then
			awardBadge(player, badgeId)
		end
	end
end

-- Award World 1 (Hill Climb) winner badge
function Provider.awardWorld1WinnerBadge(player: Player)
	awardBadge(player, badges.world1_winner)
end

-- Award the winner badge (for world 2+)
function Provider.awardWinnerBadge(player: Player)
	awardBadge(player, badges.winner)
end

-- Award win milestone badges based on total wins
function Provider.awardWinMilestoneBadges(player: Player, totalWins: number)
	for milestone, badgeId in pairs(badges.wins) do
		if totalWins >= milestone then
			awardBadge(player, badgeId)
		end
	end
end

-- Check and award all applicable win badges (call this when wins change)
function Provider.checkWinBadges(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then return end

	local wins = leaderstats:FindFirstChild("Wins")
	if not wins then return end

	Provider.awardWinMilestoneBadges(player, wins.Value)
end

function Provider:AxisPrepare()
end

function Provider:AxisStarted()
	-- Badge awarding on player join is handled by DataService

	-- Cleanup cache on player leave
	Players.PlayerRemoving:Connect(function(player)
		playerBadgeCache[player.UserId] = nil
	end)
end

return Provider
