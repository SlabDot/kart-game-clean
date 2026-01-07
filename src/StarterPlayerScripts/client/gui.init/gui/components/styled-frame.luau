local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local useMerge = require('../react-hooks/useMergedProps')
local useFilter = require('../react-hooks/useFilterProps')
local UIStrokeScale = require('./uistrokescale')

local function StyledFrame(props: {
	color1: Color3?,
	color2: Color3?,
	thickness: UDim?,
	cornerRadius: UDim?,
	innerScale: number?,
	innerCornerRadius: UDim?,
	lerpAlpha: number?,
	alphaColor: Color3?
	} & React.ElementProps<React.ElementType>)
	
	local color1 = props.color1 or Color3.new(1,1,1)
	local color2 = props.color2 or color1
	
	local lerpAlpha = props.lerpAlpha or .2
	local alphaColor = props.alphaColor or Color3.new(1,1,1)
	local clerpA = color1:Lerp(alphaColor, lerpAlpha)
	local clerpB = color2:Lerp(alphaColor, lerpAlpha)
	
	local thickness = props.thickness or UDim.new(.25)
	local cornerRadius = props.cornerRadius or UDim.new(.2)
	
	local outerBoxRef = React.useRef(nil) :: {current: Frame?}
	local scaleX = props.innerScale or .96
	local innerSize, setInnerSize = React.useState(UDim2.fromScale(scaleX, scaleX))
	
	React.useEffect(function()
		if not outerBoxRef.current then return end
		
		local outer = outerBoxRef.current
		
		local diff_offsetX = outer.AbsoluteSize.X - outer.AbsoluteSize.X * scaleX
		local scaleY = (outer.AbsoluteSize.Y - diff_offsetX) / outer.AbsoluteSize.Y

		setInnerSize(UDim2.fromScale(scaleX, scaleY))
	end, {})
	
	local new_props = useFilter(props, {
		'color1','color2','thickness',
		'cornerRadius','innerCornerRadius','innerScale',
		'lerpAlpha','alphaColor'
	})
	
	local merged = useMerge(new_props, {
		key = 'styled-frame',
		ref = outerBoxRef,
		BackgroundColor3 = Color3.new(1,1,1),
		Active = false, -- Don't block mouse/touch events from reaching parent button
	})
	
	local children = React.Children.toArray(props.children)
	
	return React.createElement('Frame', merged, {
		React.createElement("Frame", {
			key = 'faceplate',
			BackgroundColor3 = Color3.new(1,1,1),
			BorderColor3 = Color3.fromRGB(0, 0, 0),
			BorderSizePixel = 0,
			Position = UDim2.fromScale(.5, .5),
			Size = innerSize,
			AnchorPoint = Vector2.new(.5,.5),
			ZIndex = 10,
			Active = false, -- Don't block mouse events from reaching parent button
		}, {
			React.createElement("UICorner", {
				CornerRadius = props.innerCornerRadius or UDim.new(0.2, 0),
			}),

			React.createElement("UIGradient", {
				Color = ColorSequence.new(color1, color2),
				Rotation = -90
			}),

			table.unpack(children)
		}),
		
		React.createElement('UICorner', {
			CornerRadius = cornerRadius
		}),
		
		React.createElement(UIStrokeScale, {
			Color = Color3.new(.1,.1,.1),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = thickness
		}),

		React.createElement("UIGradient", {
			Color = ColorSequence.new(clerpA, clerpB),
			Rotation = -90
		}),
	})
end

return StyledFrame
