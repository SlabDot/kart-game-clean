local rs = game:GetService('ReplicatedStorage').shared

local nodeUtils = require('.././utils/nodeUtils')

local Provider = {}

function Provider:AxisPrepare()
	local size = nodeUtils.validateNodes()

	if size <= 0 then
		nodeUtils.enumerateNodes()
	end

	local fnode = nodeUtils.getFinalNode()
	if not fnode:GetAttribute('checkpoint') then
		fnode:SetAttribute('checkpoint', true)
	end
end

function Provider:AxisStarted()
	-- Node validation and setup complete
end

return Provider
