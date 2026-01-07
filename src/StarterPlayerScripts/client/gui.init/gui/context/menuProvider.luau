local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)
local globals = require(rs.globals)

local menuContext = require('./index').menu

local function MenuProvider(props)
	local menu, setMenu = React.useState(0)

	React.useEffect(function()
		local connections = {}

		local function give(c)
			table.insert(connections, c)
			return c
		end

		local function cleanup()
			for _, c in ipairs(connections) do
				if typeof(c) == "RBXScriptConnection" and c.Connected then
					c:Disconnect()
				end
			end
			table.clear(connections)
		end

		globals.editorSafe(nil, function()
			local player = ps.LocalPlayer
			if not player then return end

			-- Close menu when character is added (respawn)
			give(player.CharacterAdded:Connect(function(char)
				setMenu(0)
			end))

			-- Also close menu when character is removed
			give(player.CharacterRemoving:Connect(function()
				setMenu(0)
			end))
		end)

		-- unmount cleanup
		return cleanup
	end, {})

	-- Memoize context value to prevent unnecessary re-renders of consumers
	local contextValue = React.useMemo(function()
		return {menu = menu, setMenu = setMenu}
	end, {menu} :: {any})

	return React.createElement(menuContext.Provider, {value = contextValue}, props.children)
end

return MenuProvider
