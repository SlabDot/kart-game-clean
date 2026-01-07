local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)

type ReactProps = React.ElementProps<React.ElementType>

--Filters the keys from the prop table
local function useFilterProps(props: ReactProps, keys: {string})
	return React.useMemo(function()
		local new_props: ReactProps = {}
		for k, v in props do
			if table.find(keys, k) then continue end
			new_props[k] = v
		end

		return new_props
	end, {props, keys})
end

return useFilterProps
