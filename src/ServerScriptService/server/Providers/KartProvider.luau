local rs = game:GetService('ReplicatedStorage').shared
local net = require(rs.network)
local stg = game:GetService('ServerStorage')

local DataService = require('./DataService')
local karts = require('../karts')
local t = require(rs.dependencies.t)

local Provider = {}

local function clearKart(player: Player)
	local findKart = workspace:FindFirstChild(`kart_{player.Name}`)
	if findKart then findKart:Destroy() end
	
	return findKart ~= nil
end

local function findMatchingKart(id: string)
	return (karts[id] or karts['default']).model
end

local function loadPlayerKart(player: Player)
	clearKart(player)
	
	local model = findMatchingKart(player:GetAttribute('current_kart'))
	
	local kart = model:Clone()
	kart.Name = `kart_{player.Name}`
	return kart
end

function Provider.loadKart(player: Player)
	local char = player.Character
	if not char then return end

	local kart = loadPlayerKart(player)
	kart:SetAttribute('owner', player.UserId)

	kart:PivotTo(char:GetPivot() + Vector3.yAxis*5)
	kart.Parent = workspace

	task.delay(.1, function()
		local hum = char:FindFirstChildOfClass('Humanoid')
		if not hum or hum.Health <= 0 then
			kart:Destroy()
			return
		end

		local driverSeat = kart:FindFirstChild("DriverSeat")
		if not driverSeat then return end
		if driverSeat.Occupant then return end
		driverSeat:Sit(hum)
	end)
end

function Provider:AxisPrepare()
	local Players = game:GetService('Players')

	Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			player.CharacterAdded:Connect(function(char)
				-- Clear any existing kart when character spawns
				clearKart(player)

				-- Also clear kart when character dies
				local humanoid = char:WaitForChild("Humanoid", 5)
				if humanoid then
					humanoid.Died:Connect(function()
						clearKart(player)
					end)
				end
			end)
		end)
	end)

	-- Destroy kart when player leaves the game
	Players.PlayerRemoving:Connect(function(player)
		clearKart(player)
	end)
end

function Provider:AxisStarted()
	net.spawn_car.OnServerEvent:Connect(function(player)
		Provider.loadKart(player)
	end)

	net.pick_kart.OnServerEvent:Connect(function(player, kartId: string)
		if not t.string(kartId) then return end
		if player:GetAttribute('current_kart') == kartId then return end

		DataService.setKart(player, kartId)
	end)

	net.buy_kart.OnServerEvent:Connect(function(player, kartId: string)
		if not t.string(kartId) then return end

		-- Check if kart exists
		local kartInfo = karts[kartId]
		if not kartInfo then
			return
		end

		-- Check if already owned
		if player:GetAttribute("unlocked_karts_" .. kartId) then
			return
		end

		-- Check cash price
		local cashPrice = kartInfo.cashPrice or 0
		if cashPrice <= 0 then
			return
		end

		-- Deduct cash (spendCash checks if player has enough)
		if not DataService.spendCash(player, cashPrice) then
			return
		end

		-- Unlock the kart
		DataService.unlockKart(player, kartId)
		player:SetAttribute("unlocked_karts_" .. kartId, true)
	end)
end

return Provider
