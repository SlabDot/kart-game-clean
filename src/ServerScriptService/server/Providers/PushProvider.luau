local mps = game:GetService('MarketplaceService')
local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local net = require(rs.network)
local devproducts = require(rs.devproducts)

local Provider = {}

function Provider:AxisPrepare()
	
end

function Provider:AxisStarted()
	net.push_target.OnServerEvent:Connect(function(player, target)
		player:SetAttribute("PushTarget", target)
		mps:PromptProductPurchase(player, devproducts.push_player)
	end)
end

return Provider