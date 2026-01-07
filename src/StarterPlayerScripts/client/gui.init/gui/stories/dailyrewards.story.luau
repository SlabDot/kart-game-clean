local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)
local App = require('../menu/rewards/dailyrewards')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(App)
	end,
}

return story
