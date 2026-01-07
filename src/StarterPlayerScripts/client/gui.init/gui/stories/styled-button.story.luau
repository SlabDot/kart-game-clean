local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(StyledButton, {
			Size = UDim2.fromScale(.5,.15),
			AnchorPoint = Vector2.new(.5,.5),
			Position = UDim2.fromScale(.5,.5),
			onClick = function() print('clicky') end,
		}, {
			React.createElement(StyledFrame, {
				Size = UDim2.fromScale(1, 1),
				color1 = Color3.new(.7),
				color2 = Color3.new(1)
			}, {
				React.createElement(StyledText, {
					Text = 'REVIVE!',
					Size = UDim2.fromScale(1,.9)
				})
			})
		})
	end,
}

return story
