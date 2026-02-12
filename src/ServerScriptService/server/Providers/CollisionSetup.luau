local ps = game:GetService('Players')
local physics = game:GetService('PhysicsService')
local rs = game:GetService('ReplicatedStorage').shared
local Trove = require(rs.dependencies.Trove)

local PLAYERS_GROUP = 'players'
local KARTS_GROUP = 'karts'

-- Track player cleanup troves
local playerTroves: {[Player]: typeof(Trove.new())} = {}

local Provider = {}

-- Helper to set collision group on all BaseParts in a model
local function setCollisionGroup(instance: Instance, groupName: string)
	for _, part in instance:GetDescendants() do
		if part:IsA('BasePart') then
			part.CollisionGroup = groupName
		end
	end
	-- Also check the instance itself
	if instance:IsA('BasePart') then
		instance.CollisionGroup = groupName
	end
end

function Provider:AxisPrepare()
	-- Register collision groups
	physics:RegisterCollisionGroup(PLAYERS_GROUP)
	physics:RegisterCollisionGroup(KARTS_GROUP)

	-- Players and karts don't collide with each other
	physics:CollisionGroupSetCollidable(PLAYERS_GROUP, KARTS_GROUP, false)
	-- Players don't collide with other players
	physics:CollisionGroupSetCollidable(PLAYERS_GROUP, PLAYERS_GROUP, false)
	-- Karts don't collide with other karts
	physics:CollisionGroupSetCollidable(KARTS_GROUP, KARTS_GROUP, false)

	-- Set up player collision groups
	ps.PlayerAdded:Connect(function(player)
		task.spawn(function()
			local trove = Trove.new()
			playerTroves[player] = trove

			trove:Connect(player.CharacterAdded, function(char)
			-- Wait for character to be in game hierarchy
			if not char:IsDescendantOf(game) then
				char.AncestryChanged:Wait()
			end
			if not char:IsDescendantOf(game) then return end -- Character was destroyed

			setCollisionGroup(char, PLAYERS_GROUP)
			-- Handle parts added later (accessories, tools, etc.)
			-- Use a character-specific trove that cleans up when character is destroyed
			local charTrove = Trove.new()
			charTrove:AttachToInstance(char)
			charTrove:Connect(char.DescendantAdded, function(desc)
				if desc:IsA('BasePart') then
					desc.CollisionGroup = PLAYERS_GROUP
				end
			end)
		end)
		end)
	end)

	-- Cleanup when player leaves
	ps.PlayerRemoving:Connect(function(player)
		local trove = playerTroves[player]
		if trove then
			trove:Clean()
			playerTroves[player] = nil
		end
	end)

	-- Watch for karts spawning in workspace
	workspace.ChildAdded:Connect(function(child)
		if child.Name:match('^kart_') then
			-- Ensure child is in game hierarchy before attaching
			if not child:IsDescendantOf(game) then return end
			setCollisionGroup(child, KARTS_GROUP)
			-- Handle parts added later with auto-cleanup when kart is destroyed
			local kartTrove = Trove.new()
			kartTrove:AttachToInstance(child)
			kartTrove:Connect(child.DescendantAdded, function(desc)
				if desc:IsA('BasePart') then
					desc.CollisionGroup = KARTS_GROUP
				end
			end)
		end
	end)

	-- Apply to existing karts
	for _, child in workspace:GetChildren() do
		if child.Name:match('^kart_') then
			setCollisionGroup(child, KARTS_GROUP)
		end
	end
end

function Provider:AxisStarted()

end

return Provider
