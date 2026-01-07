local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ripple = require(rs.dependencies.ripple)
local useMotion = require('../react-hooks/useMotion')
local audio = require(rs.audio)
local UIStrokeScale = require('./uistrokescale')

local function StyleButton(props: {
	color1: Color3?,
	color2: Color3?,
	udim: UDim2?,
	size: UDim2?,
	anchor: Vector2?,
	bg_child: React.ReactElement?,
	plate_child: React.ReactElement?,
	onClick: (() -> ())?,
	})
	props.color1 = props.color1 or Color3.new(1,1,1)
	props.color2 = props.color2 or props.color1
	local size, sizeMotion = useMotion(props.size or UDim2.fromScale(.5,.5))
	local clerpA = props.color1:Lerp(Color3.new(1,1,1), .4)
	local clerpB = props.color2:Lerp(Color3.new(1,1,1), .4)
	local outerBoxRef = React.useRef(nil) :: {current: Frame?}
	
	local scaleX = .96
	local innerSize, setInnerSize = React.useState(UDim2.fromScale(scaleX, scaleX))
	
	React.useEffect(function()
		if not outerBoxRef.current then return end
		
		local outer = outerBoxRef.current
		
		local diff_offsetX = outer.AbsoluteSize.X - outer.AbsoluteSize.X * scaleX
		local scaleY = (outer.AbsoluteSize.Y - diff_offsetX) / outer.AbsoluteSize.Y
		
		setInnerSize(UDim2.fromScale(scaleX, scaleY))
	end, {})
	
	local upscale = UDim2.fromScale(props.size.X.Scale * 1.1, props.size.Y.Scale * 1.1)
	
	return React.createElement("TextButton", {
		key = 'style-bttn',
		ref = outerBoxRef,
		BackgroundColor3 = Color3.new(1,1,1),
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BorderSizePixel = 0,
		FontFace = Font.new("rbxasset://fonts/families/SourceSansPro.json"),
		Position = props.udim or UDim2.fromScale(.5, .5),
		Size = size,
		AnchorPoint = props.anchor or Vector2.new(.5, .5),
		TextTransparency = 1,
		AutoButtonColor = false,
		[React.Event.MouseButton1Down] = function(x,y)
			--consider implementing a color fill in x,y
			audio.PlayLocalSoundRandomizePitch(audio.sfx.mouse_up, .1, 1)
			sizeMotion:spring(
				UDim2.fromScale(props.size.X.Scale*.89, props.size.Y.Scale*.89),
				ripple.config.spring.stiff
			)
		end,
		[React.Event.MouseButton1Up] = function(x,y)
			sizeMotion:spring(upscale, ripple.config.spring.stiff)
		end,
		[React.Event.Activated] = function()
			if props.onClick then props.onClick() end
		end,
		[React.Event.MouseEnter] = function()
			sizeMotion:spring(upscale, ripple.config.spring.wobbly)
		end,
		[React.Event.MouseLeave] = function()
			sizeMotion:spring(props.size, ripple.config.spring.stiff)
		end,
	}, {
		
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
				CornerRadius = UDim.new(0.2, 0),
			}),
			
			React.createElement("UIGradient", {
				Color = ColorSequence.new(props.color1, props.color2),
				Rotation = -90
			}),
			
			plate = props.plate_child
		}),
		
		React.createElement("UICorner", {
			CornerRadius = UDim.new(0.2, 0),
		}),
		
		React.createElement(UIStrokeScale, {
			Color = Color3.new(.1,.1,.1),
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Thickness = UDim.new(.25, 0)
		}),
		
		React.createElement("UIGradient", {
			Color = ColorSequence.new(clerpA, clerpB),
			Rotation = -90
		}),
		
		background = props.bg_child
	})
end

return StyleButton
