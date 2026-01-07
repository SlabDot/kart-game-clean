local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ripple = require(rs.dependencies.ripple)
local useMotion = require('../react-hooks/useMotion')

local function FadingFrame(
	props: {
		StartPos: UDim2,
		EndPos: UDim2,
		Delay: number?,
		Duration: number?,
		onComplete: (() -> ())?
	} & React.ElementProps<React.ElementType>
)
	
	local transp, transpMotion = useMotion(0)
	local pos, posMotion = useMotion(props.StartPos)
	
	React.useEffect(function()
		local cleanups: {() -> ()} = {}
		
		local onComplete = function()
			if props.onComplete then props.onComplete() end
		end
		
		local i = #cleanups+1
		cleanups[i] = onComplete
		
		local thread = task.delay(props.Delay or 1, function()
			posMotion:tween(props.EndPos, {
				time = props.Duration or 2,
				style = Enum.EasingStyle.Sine,
				direction = Enum.EasingDirection.Out
			})
			transpMotion:linear(1, 1/(props.Duration or 2))
			
			task.wait(props.Duration or 2)
			cleanups[i] = nil
			onComplete()
			
		end)
		
		table.insert(cleanups, function() task.cancel(thread) end)
		
		return function()
			for _, f in cleanups do
				f()
			end
			table.clear(cleanups)
		end
	end, {})
	
	return React.cloneElement(props.children, {
		Position = pos,
		GroupTransparency = transp
	})	
end

return FadingFrame