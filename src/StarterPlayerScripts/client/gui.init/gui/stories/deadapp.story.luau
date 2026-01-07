local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)
local deadApp = require('../dead/deadApp2')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(deadApp, {deadcontext = function() return true end})
	end,
}

return story
