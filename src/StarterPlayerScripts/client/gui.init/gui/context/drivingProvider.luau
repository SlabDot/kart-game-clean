local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)
local globals = require(rs.globals)

local driveContext = require('./index').driving

local function verifyIsDriving(player: Player)
	local char = player.Character
	if not char or not char.Parent then return false end

	local hum = char:FindFirstChildOfClass('Humanoid')
	if not hum then return false end

	return hum:GetState() == Enum.HumanoidStateType.Seated or hum.SeatPart ~= nil
end

local function DrivingProvider(props)
	local driving, setDriving = React.useState(false)

	React.useEffect(function()
		local lifecycleMaid = {}    -- persists while component is mounted
		local characterMaid = {}    -- cleared each time the character changes

		local function give(maid, c)
			table.insert(maid, c)
			return c
		end

		local function cleanupMaid(maid)
			for _, c in ipairs(maid) do
				if typeof(c) == "RBXScriptConnection" and c.Connected then
					c:Disconnect()
				end
			end
			table.clear(maid)
		end

		local function update()
			local player = ps.LocalPlayer
			if player then
				setDriving(verifyIsDriving(player))
			end
		end

		local function wireForCharacter(char: Model)
			-- reset character-specific listeners
			cleanupMaid(characterMaid)

			update()

			local humanoid: Humanoid? = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
			if not humanoid or not humanoid.Parent then
				update()
				return
			end

			-- Listen for seat changes
			give(characterMaid, humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
				update()
			end))

			-- Also listen for state changes (Seated state)
			give(characterMaid, humanoid.StateChanged:Connect(function(_, newState)
				if newState == Enum.HumanoidStateType.Seated or newState == Enum.HumanoidStateType.Running then
					update()
				end
			end))
		end

		globals.editorSafe(nil, function()
			local player = ps.LocalPlayer
			if not player then return end

			-- persistent listeners (do NOT clear these on character change)
			give(lifecycleMaid, player.CharacterAdded:Connect(function(char)
				wireForCharacter(char)
			end))

			give(lifecycleMaid, player.CharacterRemoving:Connect(function()
				cleanupMaid(characterMaid)
				update()
			end))

			-- wire the current character if it already exists
			if player.Character then
				wireForCharacter(player.Character)
			else
				update()
			end
		end)

		-- unmount cleanup
		return function()
			cleanupMaid(characterMaid)
			cleanupMaid(lifecycleMaid)
		end
	end, {})

	return React.createElement(driveContext.Provider, {value = driving}, props.children)
end

return DrivingProvider
