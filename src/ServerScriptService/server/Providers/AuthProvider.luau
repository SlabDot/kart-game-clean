local Provider = {}

local rs = game:GetService('ReplicatedStorage').shared
local globals = require(rs.globals)
local net = require(rs.network)

function Provider.authenticate(player: Player)
	return true
end

function Provider.canDebug(player: Player)
	local result = globals.isDebug and globals.isStudio and Provider.authenticate(player)
	return result
end

function Provider:AxisPrepare()
	
end

function Provider:AxisStarted()

	local config = script.Parent.Parent:FindFirstChild("@debug_config")
	net.debug.editConfig.OnServerEvent:Connect(function(player: Player, attribute: string, value: any)
		if not Provider.canDebug(player) then return end
		if not config then return end
		config:SetAttribute(attribute, value)
	end)
end

return Provider
