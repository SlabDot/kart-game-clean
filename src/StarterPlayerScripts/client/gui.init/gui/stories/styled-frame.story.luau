local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)
local StyledFrame = require('../components/styled-frame')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(StyledFrame, {
			Size = UDim2.fromOffset(200,100),
			color1 = Color3.new(.7),
			color2 = Color3.new(1)
		})
	end,
}

return story
