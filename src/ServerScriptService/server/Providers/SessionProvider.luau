local ps = game:GetService('Players')

local dataService = require('./DataService')

local Provider = {}

function Provider.toDays(unix: number)
	return math.floor(unix/60/60/24)
end

function Provider.daysToUnix(days: number)
	return days*24*60*60
end

local function playerAdded(player: Player)
	dataService.asyncGetData(player):timeout(9, nil):andThen(function(data)

	end)

end

function Provider:AxisPrepare()
	ps.PlayerAdded:Connect(playerAdded)
end

function Provider:AxisStarted()
	
end

return Provider
