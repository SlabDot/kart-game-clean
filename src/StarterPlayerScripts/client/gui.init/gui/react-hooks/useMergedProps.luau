local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)

type ReactProps = React.ElementProps<React.ElementType>

--Sets default values for props
local function useMergedProps<T>(props: ReactProps, default: T & ReactProps)
	return React.useMemo(function()
		local merged = {}
		
		for k, v in default do merged[k] = v end
		for k, v in props do merged[k] = v end
		
		return merged :: typeof(default)
	end, {props, default})
end

return useMergedProps
