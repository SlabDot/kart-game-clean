local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)

local kartselectapp = require('../menu/kartselect')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(kartselectapp)
	end,
}



return story
