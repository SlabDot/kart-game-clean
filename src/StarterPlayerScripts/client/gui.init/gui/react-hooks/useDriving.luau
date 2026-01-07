local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)

local drivingContext = require('../context/index').driving

local function useDriving()
	return React.useContext(drivingContext)
end

return useDriving