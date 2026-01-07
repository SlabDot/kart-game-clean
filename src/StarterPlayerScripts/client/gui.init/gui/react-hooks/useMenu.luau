local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)

local menuContext = require('../context/index').menu

local function useMenu()
	local context = React.useContext(menuContext)
	
	return context.menu, context.setMenu
end

return useMenu