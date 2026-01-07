local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ripple = require(rs.dependencies.ripple)
local useMotion = require('../react-hooks/useMotion')
local useMerge = require('../react-hooks/useMergedProps')
local useFilter = require('../react-hooks/useFilterProps')
local audio = require(rs.audio)

local function StyleButton(props: {Size: UDim2?, ScaleFactor: number?, onClick: (() -> ())?} & React.ElementProps<React.ElementType>)
	local Size = props.Size or UDim2.fromScale(.5, .5)
	local ScaleFactor = props.ScaleFactor or 1.1

	local size, sizeMotion = useMotion(Size)
	local upscale = UDim2.fromScale(Size.X.Scale * ScaleFactor, props.Size.Y.Scale * ScaleFactor)
	local buttonRef = React.useRef(nil)

	local new_props = useFilter(props, {'Size', 'onClick', 'ScaleFactor'})

	local merge = useMerge(new_props, {
		key = 'style-bttn',
		ref = buttonRef,
		BackgroundTransparency = 0.999, -- Nearly invisible but still captures mouse events
		Size = size,
		AnchorPoint = Vector2.new(.5, .5),
		TextTransparency = 1,
		AutoButtonColor = false,
		[React.Event.MouseButton1Down] = function(x,y)
			-- Only play sound if button is visible and on screen
			local btn = buttonRef.current
			if btn and btn.Visible and btn.AbsoluteSize.X > 0 and btn.AbsoluteSize.Y > 0 then
				audio.PlayLocalSoundRandomizePitch(audio.sfx.mouse_up, .03, 1)
			end
			sizeMotion:spring(
				UDim2.fromScale(Size.X.Scale*.89, Size.Y.Scale*.89),
				ripple.config.spring.stiff
			)
		end,
		[React.Event.MouseButton1Up] = function(x,y)
			sizeMotion:spring(upscale, ripple.config.spring.stiff)
		end,
		[React.Event.MouseEnter] = function()
			sizeMotion:spring(upscale, ripple.config.spring.wobbly)
		end,
		[React.Event.MouseLeave] = function()
			sizeMotion:spring(Size, ripple.config.spring.stiff)
		end,
		[React.Event.Activated] = function()
			if props.onClick then props.onClick() end
		end,
	})
	
	return React.createElement("TextButton", merge, props.children)
end

return StyleButton
