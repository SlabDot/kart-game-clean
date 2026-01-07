local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local useMerge = require('../react-hooks/useMergedProps')
local useFilter = require('../react-hooks/useFilterProps')
local UIStrokeScale = require('./uistrokescale')

local function StyledText(props: {Thickness: UDim} & React.ElementProps<React.ElementType>)
	
	local new_props = useFilter(props, {'Thickness'})
	
	local merge = useMerge(new_props, {
		key = 'styled-text',
		FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json"),
		TextColor3 = Color3.new(1,1,1),
		TextScaled = true,
		TextStrokeTransparency = 0,
		TextWrapped = true,
		AutoLocalize = true,
		BackgroundTransparency = 1,
	})
	
	return React.createElement("TextLabel", merge, {
		React.createElement(UIStrokeScale, {Color = Color3.new(.1,.1,.1), Thickness = props.Thickness or UDim.new(.3)})
	})
end

return StyledText