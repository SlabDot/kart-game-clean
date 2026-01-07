local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)

local deadContext = require('../context/index').dead

local function useDead()
	return React.useContext(deadContext)
end

return useDead