local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)
local App = require('../app')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return App()
	end,
}

return story
