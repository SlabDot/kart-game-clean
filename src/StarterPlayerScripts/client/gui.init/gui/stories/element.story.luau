local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)

local StyledText = require('../components/styled-text')
local FadingFrame = require('../components/fading-label')

local story = {
	react = React,
	reactRoblox = ReactRoblox,
	story = function()
		return React.createElement(FadingFrame, {
			StartPos = UDim2.fromScale(),
			EndPos = UDim2.fromScale(0, .3)
		}, React.createElement('CanvasGroup', {
			Size = UDim2.fromScale(.1, .1),
			BackgroundTransparency = 0
		}, {
			React.createElement(StyledText, {
				Text = 'hi',
				Size = UDim2.fromScale(1, 1)
			})
		}))
	end,
}



return story
