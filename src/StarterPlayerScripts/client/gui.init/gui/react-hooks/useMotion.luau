--[[
	THIS IS A CUSTOM MODULE FOR USE WITH REACT LUA
	BASED OFF THE IMPLEMENTATION IN roblox-ts https://github.com/littensy/ripple
]]
local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local Ripple = require(rs.dependencies.ripple) -- Adjust path as needed
local Runs = game:GetService('RunService')

local function useMotion<T>(initialValue: T)
	local motion = React.useMemo(function()
		return Ripple.createMotion(initialValue)
	end, {})
	
	local binding, setValue = React.useBinding(initialValue)
	
	React.useEffect(function()
		local connection = Runs.Heartbeat:Connect(function(dt)
			local value = motion:step(dt)
			
			if value ~= binding:getValue() then setValue(value) end
		end)
		
		return function() connection:Disconnect() end
	end, {})
	
	return binding, motion
end

return useMotion
