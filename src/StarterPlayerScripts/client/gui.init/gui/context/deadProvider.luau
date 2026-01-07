--local ps = game:GetService('Players')
--local rs = game:GetService('ReplicatedStorage').shared

--local React = require(rs.dependencies.ReactLua.React)
--local globals = require(rs.globals)

--local deadContext = require('./index').dead

--local function verifyIsDead(player: Player)
--	local char = player.Character
--	if not char or not char.Parent then return true end

--	local hum = char:WaitForChild('Humanoid', 1)
--	if not hum then return true end
--	return hum:GetState() == Enum.HumanoidStateType.Dead or hum.Health <= 0
--end

--local function DeadProvider(props)
--	local dead, setDead = React.useState(false)
--	React.useEffect(function()
--		globals.editorSafe(nil, function()
--			local player = ps.LocalPlayer
--			local update = function()
--				setDead(verifyIsDead(player))
--			end

--			player.CharacterAdded:Connect(function(char)
--				update()

--				local humanoid: Humanoid? = char:WaitForChild('Humanoid', 5)
--				if not humanoid then update() return end
--				humanoid.Died:Once(function()
--					print'test2'
--					update()
--				end)
--			end)
--		end)
--	end, {})
	
--	return React.createElement(deadContext.Provider, {value = dead}, props.children)
--end

--return DeadProvider

local ps = game:GetService("Players")
local rs = game:GetService("ReplicatedStorage").shared

local React = require(rs.dependencies.ReactLua.React)
local globals = require(rs.globals)

local deadContext = require("./index").dead

local function verifyIsDead(player: Player)
	local char = player.Character
	if not char or not char.Parent then
		return false -- don't call "no character" dead
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false
	end
	return hum:GetState() == Enum.HumanoidStateType.Dead or hum.Health <= 0
end

local function DeadProvider(props)
	local dead, setDead = React.useState(false)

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
				setDead(verifyIsDead(player))
			end
		end

		local function wireForCharacter(char: Model)
			-- reset character-specific listeners
			cleanupMaid(characterMaid)

			update()

			local humanoid: Humanoid? = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid")
			if not humanoid or not humanoid.Parent then
				update()
				return
			end

			-- fire when dead
			give(characterMaid, humanoid.Died:Connect(function()
				update()
			end))

			-- also handle edge cases where Health hits 0 without Died firing yet
			give(characterMaid, humanoid:GetPropertyChangedSignal("Health"):Connect(function()
				if humanoid.Health <= 0 then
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

			-- wire the current character if it already exists (covers the first spawn)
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

	return React.createElement(deadContext.Provider, { value = dead }, props.children)
end

return DeadProvider

