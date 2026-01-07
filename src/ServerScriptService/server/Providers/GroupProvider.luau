--[[
	GroupProvider.luau

	Handles group membership checks and rewards.
	Players who join the group get the Police kart for free!
]]

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")

local rs = game:GetService("ReplicatedStorage").shared
local net = require(rs.network)
local dataService = require('./DataService')

local Provider = {}

local GROUP_ID = 34720562  -- ChiefGroup

-- The reward for joining the group
local GROUP_REWARD_KART = "police"

-- Check if a player is in the group
local function isInGroup(player: Player): boolean
	if GROUP_ID == 0 then
		warn("[GroupProvider] GROUP_ID is not set! Please set your group ID.")
		return false
	end

	local success, result = pcall(function()
		return player:IsInGroup(GROUP_ID)
	end)

	if success then
		return result
	else
		warn("[GroupProvider] Failed to check group membership:", result)
		return false
	end
end

-- Check if player already claimed the reward (from saved data)
local function hasClaimedReward(player: Player): boolean
	return dataService.hasClaimedGroupReward(player)
end

-- Check if player has the police kart unlocked
local function hasPoliceKart(player: Player): boolean
	return dataService.hasKart(player, GROUP_REWARD_KART)
end

-- Give the group reward to the player
local function giveReward(player: Player): boolean
	-- Unlock the police kart (saves to profile)
	local unlocked = dataService.unlockKart(player, GROUP_REWARD_KART)

	-- Only mark as claimed if kart was actually unlocked (or already owned)
	if unlocked or hasPoliceKart(player) then
		dataService.claimGroupReward(player)
		return true
	end

	return false
end

function Provider:AxisPrepare()
	-- Check group status
	net.check_group.OnServerInvoke = function(player)
		local inGroup = isInGroup(player)
		local claimed = hasClaimedReward(player)

		return {
			inGroup = inGroup,
			claimed = claimed,
			groupId = GROUP_ID,
			reward = GROUP_REWARD_KART,
		}
	end

	-- Claim group reward
	net.claim_group_reward.OnServerInvoke = function(player)
		-- Check if already claimed
		if hasClaimedReward(player) then
			return { success = false, reason = "already_claimed" }
		end

		-- Check if in group
		if not isInGroup(player) then
			return { success = false, reason = "not_in_group" }
		end

		-- Give the reward
		giveReward(player)

		return { success = true, reward = GROUP_REWARD_KART }
	end
end

function Provider:AxisStarted()
	-- Auto-check and give reward to players who join and are in the group
	Players.PlayerAdded:Connect(function(player)
		-- Wait a bit for data to load
		task.wait(3)

		-- Make sure player is still in game
		if not player:IsDescendantOf(Players) then return end

		-- Run in separate thread to avoid blocking
		task.spawn(function()
			-- Give reward if in group AND (not claimed OR missing the kart)
			if isInGroup(player) and (not hasClaimedReward(player) or not hasPoliceKart(player)) then
				giveReward(player)
			end
		end)
	end)

	-- Also check existing players
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			if not player:IsDescendantOf(Players) then return end
			-- Give reward if in group AND (not claimed OR missing the kart)
			if isInGroup(player) and (not hasClaimedReward(player) or not hasPoliceKart(player)) then
				giveReward(player)
			end
		end)
	end
end

return Provider
