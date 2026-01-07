local rs = game:GetService('ReplicatedStorage').shared

local net = require(rs.network)
local rewards = require(rs.rewards)

local data = require('./DataService')

type FetchResult = {
	success: boolean,
	reward: string?
}

local function roll(t, _a, _b, _c)
	return not t and (tonumber(_c) and _c>_b and _a or _c)
		or (
			not _c and _a and math.random(_a)
			or roll(nil, _b, _a, roll(t, _a and _a + _c or 0, next(t, _b)))
		)
end

local Provider = {}

function Provider.generate()
	return roll(rewards.spins.weights) :: string
end

function Provider.grantReward(player: Player, reward: string): boolean
	if not rewards.spins.weights[reward] then return false end
	
	if reward == 'spin' then
		data.addSpin(player)
		return true
	elseif reward == 'revive' then
		data.addRevive(player)
		return true
	elseif reward == 'savepoint' then
		data.addSavepoint(player)
		return true
	elseif reward == 'none' then
		return true
	end
	
	warn(`unimplemented reward: {reward}`)
	return false
end

function Provider:AxisPrepare()
	
end

function Provider:AxisStarted()
	
	local debounce: {[Player]: boolean} = {}
	net.request_spin.OnServerInvoke = function(player): FetchResult
		if debounce[player] then return {success = false} end
		debounce[player] = true
		task.delay(1, function()
			debounce[player] = false
		end)
		
		
		local reward: string?
		local success = data.consumeSpin(player)
		
		if success then
			reward = Provider.generate()
			if not Provider.grantReward(player, reward) then
				data.addSpin(player)
				success = false
			end
		end
		
		return {
			success = success,
			reward = reward
		}
	end
end

return Provider
