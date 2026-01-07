local mps = game:GetService('MarketplaceService')
local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local net = require(rs.network)
local devproducts = require(rs.devproducts)

local auth = require('./AuthProvider')
local data = require('./DataService')

local t = require(rs.dependencies.t)

--sender userid -> receiver userid
local player_targets: {[number]: number} = {}

local Provider = {}

-- Fling only the target player (not everyone nearby)
local function flingPlayer(character: Model)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end

	local humanoid = character:FindFirstChild("Humanoid")

	-- Random fling direction (strong upward + random horizontal)
	local flingDirection = Vector3.new(
		math.random(-100, 100),
		math.random(150, 250),
		math.random(-100, 100)
	)

	-- Temporarily ragdoll/disable humanoid state for better fling
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end

	-- Use BodyVelocity for more reliable fling
	local bodyVelocity = Instance.new("BodyVelocity")
	bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	bodyVelocity.Velocity = flingDirection
	bodyVelocity.Parent = hrp

	-- Also add angular velocity for spin effect
	local bodyAngular = Instance.new("BodyAngularVelocity")
	bodyAngular.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	bodyAngular.AngularVelocity = Vector3.new(
		math.random(-20, 20),
		math.random(-20, 20),
		math.random(-20, 20)
	)
	bodyAngular.Parent = hrp

	-- Remove body movers after a short time to let physics take over
	task.delay(0.2, function()
		if bodyVelocity and bodyVelocity.Parent then
			bodyVelocity:Destroy()
		end
		if bodyAngular and bodyAngular.Parent then
			bodyAngular:Destroy()
		end
	end)

	-- Reset humanoid state after fling
	task.delay(1.5, function()
		if humanoid and humanoid.Parent then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)

	-- Create a visual explosion effect (but with no blast pressure)
	local exp = Instance.new('Explosion')
	exp.ExplosionType = Enum.ExplosionType.NoCraters
	exp.DestroyJointRadiusPercent = 0
	exp.BlastPressure = 0 -- No pressure = doesn't affect other players
	exp.BlastRadius = 8
	exp.Position = hrp.Position
	exp.Parent = workspace

	-- Clean up explosion after effect
	task.delay(2, function()
		if exp and exp.Parent then
			exp:Destroy()
		end
	end)

	return true
end

function Provider.explode(PlayerWithTarget: Player): boolean
	local targetId = player_targets[PlayerWithTarget.UserId]
	if not t.number(targetId) then return false end

	local player = ps:GetPlayerByUserId(targetId)
	if not player then return false end

	local char = player.Character
	if not char or not char.Parent then return false end

	local success, err = pcall(function()
		flingPlayer(char)
	end)

	if success then
		-- Notify victim for troll back option
		net.troll_back_client:FireClient(player, PlayerWithTarget.UserId, PlayerWithTarget.Name)
	end

	return success
end

function Provider.pickTarget(player: Player, targetId: number)
	player_targets[player.UserId] = targetId
end

function Provider:AxisPrepare()
	ps.PlayerRemoving:Connect(function(player)
		if player_targets[player.UserId] then
			player_targets[player.UserId] = nil
		end
	end)
end

function Provider:AxisStarted()
	local debouncer: {[Player]: boolean} = {}
	local jumpscareDebouncer: {[Player]: boolean} = {}

	-- Fling/Explosion troll handler
	net.troll_target.OnServerEvent:Connect(function(player, id)
		if not t.number(id) then return end
		if debouncer[player] then return end
		debouncer[player] = true
		task.delay(1, function() debouncer[player] = nil end)

		Provider.pickTarget(player, id)

		local playerData = data.getData(player)
		if playerData and playerData.trolls > 0 and Provider.explode(player) then
			return data.consumeTroll(player)
		end

		mps:PromptProductPurchase(player, devproducts.troll)
	end)

	-- Jumpscare troll handler
	net.jumpscare_target.OnServerEvent:Connect(function(player, targetId)
		if not t.number(targetId) then return end
		if jumpscareDebouncer[player] then return end
		jumpscareDebouncer[player] = true
		task.delay(1, function() jumpscareDebouncer[player] = nil end)

		-- Check if player has jumpscares
		local playerData = data.getData(player)
		if not playerData or playerData.jumpscares <= 0 then
			mps:PromptProductPurchase(player, devproducts.jumpscare)
			return
		end

		-- Find target player
		local targetPlayer = ps:GetPlayerByUserId(targetId)
		if not targetPlayer then return end

		-- Consume jumpscare and send effect to target
		if data.consumeJumpscare(player) then
			net.jumpscare_client:FireClient(targetPlayer, player.Name)
			-- Notify victim for troll back option
			net.troll_back_client:FireClient(targetPlayer, player.UserId, player.Name)
		end
	end)
end

return Provider
