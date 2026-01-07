local ps = game:GetService('Players')
local rs = game:GetService("ReplicatedStorage").shared
local data = require('./DataService')

local nodes = require('../Components/node')
local nodeUtils = require('.././utils/nodeUtils')
local net = require(rs.network)
local rewards = require(rs.rewards)

local Provider = {}

local winMap: {[number]: boolean} = {}
local claimed_timed_rewards: {[string]: {[number]: boolean}} = {}

function Provider:AxisPrepare()
	ps.PlayerAdded:Connect(function(player)
		claimed_timed_rewards[player.Name] = {}
	end)
	
	ps.PlayerRemoving:Connect(function(player)
		if winMap[player.UserId] then
			winMap[player.UserId] = nil
		end
		claimed_timed_rewards[player.Name] = nil
	end)
end

function Provider:AxisStarted()
	local finalnode = nodeUtils.getFinalNode()
	local finalNodeNum = finalnode and tonumber(finalnode.Name)
	local nodesFolder = workspace:FindFirstChild("nodes")

	nodes.onNewNode:Connect(function(player, currentNodeNum, lastNodeNum)
		-- Skip if profile not loaded yet (prevents race condition errors)
		if not data.hasProfile(player) then return end

		local add = 100

		-- Get node Instances to calculate distance
		if lastNodeNum and nodesFolder then
			local currentNode = nodesFolder:FindFirstChild(tostring(currentNodeNum))
			local lastNode = nodesFolder:FindFirstChild(tostring(lastNodeNum))
			if currentNode and lastNode and currentNode:IsA("BasePart") and lastNode:IsA("BasePart") then
				local distance = (currentNode.Position - lastNode.Position).Magnitude
				add = math.floor(distance/4)
			end
		end

		data.addCash(player, add)

		if finalNodeNum and currentNodeNum == finalNodeNum and not winMap[player.UserId] then
			winMap[player.UserId] = true

			data.addCash(player, 5000)
		end
	end)
	
	net.claim_daily_reward.OnServerEvent:Connect(function(player, day)
		local playerData = data.getData(player)
		if not playerData then return end -- Profile not loaded yet

		if playerData.current_join_streak < day or playerData.claimed_daily_rewards[day] then
			return
		end

		for rewardType, rewardValue in rewards.dailyRewards[day] do
			if rewardType == "Car" then
				data.unlockKart(player, rewardValue)
				player:SetAttribute("unlocked_karts_" .. rewardValue, true)
			else
				data["add"..rewardType](player, rewardValue)
			end
		end

		data.claimDailyReward(player, day)
	end)

	net.claim_timed_reward.OnServerEvent:Connect(function(player, requiredMinutes)
		if not data.hasProfile(player) then return end

		-- Convert minutes to seconds for comparison (SessionTime is in seconds)
		local requiredSeconds = requiredMinutes * 60
		local sessionTime = player:GetAttribute("SessionTime") or 0

		if sessionTime < requiredSeconds then return end
		if claimed_timed_rewards[player.Name] and claimed_timed_rewards[player.Name][requiredMinutes] then return end

		local rewardData
		for i, v in rewards.timedRewards do
			if v.Time == requiredMinutes then
				rewardData = v
				break
			end
		end

		if not rewardData then return end

		for rewardType, rewardValue in rewardData do
			if rewardType == "Time" then continue end

			if rewardType == "Car" then
				data.unlockKart(player, rewardValue)
				player:SetAttribute("unlocked_karts_" .. rewardValue, true)
			else
				data["add"..rewardType](player, rewardValue)
			end
		end

		if not claimed_timed_rewards[player.Name] then
			claimed_timed_rewards[player.Name] = {}
		end
		claimed_timed_rewards[player.Name][requiredMinutes] = true

		-- Set attribute so client knows this reward was claimed
		player:SetAttribute("claimed_timed_rewards_" .. requiredMinutes, true)
	end)

	net.debug.resetTimedRewards.OnServerEvent:Connect(function(player)
		if claimed_timed_rewards[player.Name] then
			claimed_timed_rewards[player.Name] = {}
			-- Clear timed reward attributes (same pattern as daily rewards)
			for _, minutes in rewards.timedRewardsConfig.times do
				player:SetAttribute("claimed_timed_rewards_" .. minutes, nil)
			end
		end
	end)
end

return Provider
