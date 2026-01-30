local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local mps = game:GetService('MarketplaceService')
local profilestore = require(rs.dependencies.ProfileStore)
local net = require(rs.network)
local auth = require('./AuthProvider')
local t = require(rs.dependencies.t)
local Promise = require(rs.dependencies["promise-types"])
local BadgeService = require(script.Parent:WaitForChild("BadgeService"))
local worldsConfig = require(rs.worlds)
local LeaderstatsService = require('./LeaderstatsService')

local PROFILE_TEMPLATE = {
	cash = 0,
	skips = 0,
	revives = 0,
	saves = 0,
	stage_skips = 0,  -- Skip to next checkpoint/stage
	spins = 0,
	trolls = 0,
	jumpscares = 0,
	speed_2x = false,  -- 2x time speed boost (permanent)
	speed_5x = false,  -- 5x time speed boost (permanent)
	current_kart = 'default',
	last_join_stamp = -1,
	current_join_stamp = os.time(),
	current_join_streak = 0,
	last_join_streak = 0,
	group_reward_claimed = false,  -- Group join reward claimed

	-- Leaderboard stats (global)
	wins = 0,
	totalTime = 0,

	-- Per-world progress
	world_progress = {
		hill_climb = { stage = 0, checkpoint_node = 0 },
	},

	-- Legacy fields (kept for backwards compatibility)
	stage = 0,
	checkpoint_node = 0,

	claimed_daily_rewards = {
		[1] = false;
		[2] = false;
		[3] = false;
		[4] = false;
		[5] = false;
		[6] = false;
		[7] = false;
	};
	gamepasses = {
		nitro = false;
		BrainRot67_kart = false;
		vip = false;
	};
	unlocked_karts = {
		default = true,
	},
	unlocked_worlds = {
		hill_climb = true,  -- Starting world is always unlocked
	},
	completed_worlds = {},  -- Tracks which worlds the player has beaten
}

local playerstore = profilestore.New("playerStore_Test1", PROFILE_TEMPLATE)
local profiles: {[Player]: typeof(playerstore:StartSessionAsync())} = {}
local kartids: {string} = table.create(20)

-- Track connections per player for cleanup
local playerConnections: {[Player]: {RBXScriptConnection}} = {}

local Provider = {}

local function convertTimestampToDate(timestamp: number): string
	local formattedDate: string = os.date("%Y-%m-%d", timestamp)
	return formattedDate
end

local function getProfileData(player: Player)
	local profile = profiles[player]
	if not profile then
		return nil
	end

	return profile.Data
end

-- Wait for profile to load (with timeout)
local function waitForProfile(player: Player, timeout: number?): boolean
	timeout = timeout or 10
	local elapsed = 0
	while not profiles[player] and elapsed < timeout do
		task.wait(0.1)
		elapsed += 0.1
		if player.Parent ~= ps then return false end
	end
	return profiles[player] ~= nil
end

-- Keys that should be skipped when replicating (nested dicts not supported as attributes)
local SKIP_REPLICATE_KEYS = {
	world_progress = true,
}

-- Replicate specific keys only (MUCH more efficient than full replication)
local function replicateKeys(player: Player, keys: {string})
	local data = getProfileData(player)
	if not data then return end

	for _, k in keys do
		if SKIP_REPLICATE_KEYS[k] then continue end

		local v = data[k]
		if v == nil then continue end

		if typeof(v) == 'table' then
			for k2, v2 in v do
				if typeof(v2) ~= 'table' then
					local attrName = k..'_'..k2
					if player:GetAttribute(attrName) ~= v2 then
						player:SetAttribute(attrName, v2)
					end
				end
			end
		else
			if player:GetAttribute(k) ~= v then
				player:SetAttribute(k, v)
			end
		end
	end
end

-- Full replication (only used on player join)
local function replicateData(player: Player)
	local data = getProfileData(player)
	if not data then return end

	task.spawn(function()
		for k, v in data do
			-- Skip keys that can't be replicated as attributes
			if SKIP_REPLICATE_KEYS[k] then
				continue
			end

			if typeof(v) == 'table' then
				for k2, v2 in v do
					-- Only set if v2 is a primitive (not a nested table)
					if typeof(v2) ~= 'table' then
						player:SetAttribute(k..'_'..k2, v2)
					end
				end
			else
				if player:GetAttribute(k) ~= v then
					player:SetAttribute(k, v)
				end
			end
		end
	end)
end

function Provider.getData(player: Player)
	local data = getProfileData(player)
	if not data then return nil end
	return table.clone(data)
end

function Provider.asyncGetData(player: Player)
	return Promise.new(function(resolve, reject, onCancel)
		local cancel = false
		if onCancel(function() cancel = true end) then return end
		
		while not cancel and profiles[player] == nil do
			task.wait()
		end
		
		if profiles[player] then
			resolve(Provider.getData(player))
			return
		end
		
		reject('no profile')
	end)
end

function Provider.addRevive(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.revives += amount
	replicateKeys(player, {"revives"})
	return true
end

function Provider.consumeRevive(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.revives <= 0 then return false end
	data.revives -= 1

	replicateKeys(player, {"revives"})
	return true
end

function Provider.addSkip(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.skips += amount
	replicateKeys(player, {"skips"})
	return true
end

function Provider.consumeSkip(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.skips <= 0 then return false end
	data.skips -= 1

	replicateKeys(player, {"skips"})
	return true
end

function Provider.addSavepoint(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.saves += amount
	replicateKeys(player, {"saves"})
	return true
end

function Provider.consumeSavepoint(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.saves <= 0 then return false end
	data.saves -= 1

	replicateKeys(player, {"saves"})
	return true
end

function Provider.addStageSkip(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.stage_skips += amount
	replicateKeys(player, {"stage_skips"})
	return true
end

function Provider.consumeStageSkip(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.stage_skips <= 0 then return false end
	data.stage_skips -= 1

	replicateKeys(player, {"stage_skips"})
	return true
end

-- Helper to sync cash across all 3 storage locations
local function syncCash(player: Player, data: any, newCash: number)
	data.cash = newCash

	-- Update leaderstats via LeaderstatsService
	LeaderstatsService.setCash(player, newCash)

	-- Update attribute (for client reads)
	player:SetAttribute("cash", newCash)
end

function Provider.addCash(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then
		warn("[DataService] addCash: profile not loaded for", player.Name)
		return false
	end
	syncCash(player, data, data.cash + amount)
	return true
end

function Provider.spendCash(player: Player, amount: number): boolean
	amount = math.floor(math.abs(amount or 0))
	local data = getProfileData(player)
	if not data then
		warn("[DataService] spendCash: profile not loaded for", player.Name)
		return false
	end

	if data.cash < amount then
		return false
	end

	syncCash(player, data, data.cash - amount)
	return true
end

function Provider.getCash(player: Player): number
	local data = getProfileData(player)
	if not data then return 0 end
	return data.cash or 0
end

function Provider.addSpin(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.spins += amount
	replicateKeys(player, {"spins"})
	return true
end

function Provider.consumeSpin(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.spins <= 0 then return false end
	data.spins -= 1

	replicateKeys(player, {"spins"})
	return true
end

function Provider.addTroll(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.trolls += amount
	replicateKeys(player, {"trolls"})
	return true
end

function Provider.addJumpscare(player: Player, amount: number?)
	amount = math.floor(math.abs(amount or 1))
	local data = getProfileData(player)
	if not data then return false end

	data.jumpscares += amount
	replicateKeys(player, {"jumpscares"})
	return true
end

function Provider.consumeJumpscare(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.jumpscares <= 0 then return false end
	data.jumpscares -= 1

	replicateKeys(player, {"jumpscares"})
	return true
end

function Provider.consumeTroll(player: Player)
	local data = getProfileData(player)
	if not data then return false end

	if data.trolls <= 0 then return false end
	data.trolls -= 1

	replicateKeys(player, {"trolls"})
	return true
end

function Provider.setSpeed2x(player: Player, value: boolean)
	local data = getProfileData(player)
	if not data then return end
	data.speed_2x = value
	player:SetAttribute("speed_2x", value)
end

function Provider.setSpeed5x(player: Player, value: boolean)
	local data = getProfileData(player)
	if not data then return end
	data.speed_5x = value
	player:SetAttribute("speed_5x", value)
end

function Provider.setKart(player: Player, id: string)
	if not t.string(id) then return false end
	if not table.find(kartids, id) then return false end

	local data = getProfileData(player)
	if not data then return false end

	if not data.unlocked_karts[id] then return false end

	data.current_kart = id

	replicateKeys(player, {"current_kart"})
	return true
end

function Provider.unlockKart(player : Player, kartId : string)
	local data = getProfileData(player)
	if not data then return false end

	if data.unlocked_karts[kartId] then return false end

	data.unlocked_karts[kartId] = true
	data.current_kart = kartId

	-- Sync attribute so client knows (already set directly)
	player:SetAttribute("unlocked_karts_" .. kartId, true)
	replicateKeys(player, {"unlocked_karts", "current_kart"})

	return true
end

function Provider.hasKart(player : Player, kartId : string): boolean
	local data = getProfileData(player)
	if not data then return false end
	return data.unlocked_karts[kartId] == true
end

function Provider.hasClaimedGroupReward(player : Player): boolean
	local data = getProfileData(player)
	if not data then return false end
	return data.group_reward_claimed == true
end

function Provider.claimGroupReward(player : Player)
	local data = getProfileData(player)
	if not data then return false end
	data.group_reward_claimed = true
	player:SetAttribute("group_reward_claimed", true)
	return true
end

function Provider.claimDailyReward(player : Player, day : number)
	local data = getProfileData(player)
	if not data then return false end

	data.claimed_daily_rewards[day] = true

	replicateKeys(player, {"claimed_daily_rewards"})
	return true
end

function Provider.resetDailyRewards(player : Player)
	local data = getProfileData(player)
	if not data then return false end

	data.claimed_daily_rewards = {
		[1] = false;
		[2] = false;
		[3] = false;
		[4] = false;
		[5] = false;
		[6] = false;
		[7] = false;
	}
	data.current_join_streak = 0

	replicateKeys(player, {"claimed_daily_rewards", "current_join_streak"})
	return true
end

function Provider.addDay(player : Player)
	local data = getProfileData(player)
	if not data then return false end

	data.current_join_streak = math.min((data.current_join_streak or 0) + 1, 7)

	replicateKeys(player, {"current_join_streak"})
	return true
end

function Provider.addSessionTime(player : Player, seconds : number)
	local currentTime = player:GetAttribute("SessionTime") or 0
	player:SetAttribute("SessionTime", currentTime + seconds)
	return true
end

function Provider.resetKarts(player : Player)
	local data = getProfileData(player)
	if not data then return false end

	-- Clear all kart attributes first
	for kartId, _ in pairs(data.unlocked_karts) do
		player:SetAttribute("unlocked_karts_" .. kartId, nil)
	end

	-- Reset to only default kart
	data.unlocked_karts = {
		default = true,
	}
	data.current_kart = "default"

	replicateKeys(player, {"unlocked_karts", "current_kart"})
	return true
end

function Provider.unlockAllKarts(player : Player)
	local data = getProfileData(player)
	if not data then return false end
	local karts = require(rs.karts)

	-- Unlock all karts (already setting attributes directly)
	for kartId, _ in pairs(karts) do
		data.unlocked_karts[kartId] = true
		player:SetAttribute("unlocked_karts_" .. kartId, true)
	end

	return true
end

function Provider.resetPasses(player : Player)
	local data = getProfileData(player)
	if not data then return false end

	-- Reset all gamepasses
	data.gamepasses = {
		nitro = false,
		BrainRot67_kart = false,
		vip = false,
	}

	-- Clear pass attributes (already set directly)
	player:SetAttribute("gamepasses_nitro", nil)
	player:SetAttribute("gamepasses_vip", nil)
	player:SetAttribute("gamepasses_BrainRot67_kart", nil)
	player:SetAttribute("has_nitro", nil)

	return true
end

function Provider.resetMultipliers(player : Player)
	-- Clear multiplier attributes
	player:SetAttribute("multiplier_cash", nil)
	player:SetAttribute("multiplier_wins", nil)

	return true
end

function Provider.setGamepass(player : Player, passName : string, owned : boolean)
	local data = getProfileData(player)
	if not data then return false end

	if not data.gamepasses then
		data.gamepasses = {}
	end

	data.gamepasses[passName] = owned

	-- Set attributes (already set directly)
	player:SetAttribute("gamepasses_" .. passName, owned)
	if passName == "nitro" then
		player:SetAttribute("has_nitro", owned)
	end

	return true
end

-- Get current world ID based on PlaceId
function Provider.getCurrentWorldId(): string
	local currentWorld = worldsConfig.getCurrentWorld()
	if currentWorld then
		return currentWorld.id
	end
	-- Fallback to spiral (current codebase default)
	return "spiral"
end

-- Get world progress for a specific world
function Provider.getWorldProgress(player: Player, worldId: string?): {stage: number, checkpoint_node: number}?
	local data = getProfileData(player)
	if not data then return nil end
	worldId = worldId or Provider.getCurrentWorldId()

	-- Ensure world_progress exists
	if not data.world_progress then
		data.world_progress = {}
	end

	-- Ensure this world's progress exists
	if not data.world_progress[worldId] then
		data.world_progress[worldId] = { stage = 0, checkpoint_node = 0 }
	end

	return data.world_progress[worldId]
end

-- Set stage for current world
function Provider.setWorldStage(player: Player, stage: number, worldId: string?)
	local data = getProfileData(player)
	if not data then return end
	worldId = worldId or Provider.getCurrentWorldId()

	local progress = Provider.getWorldProgress(player, worldId)
	if not progress then return end
	progress.stage = stage

	-- Also update legacy field and leaderstats for current world
	if worldId == Provider.getCurrentWorldId() then
		data.stage = stage
		LeaderstatsService.setStage(player, stage)
	end

	player:SetAttribute("stage", stage)
end

-- Set checkpoint node for current world
function Provider.setWorldCheckpointNode(player: Player, node: number, worldId: string?)
	local data = getProfileData(player)
	if not data then return end
	worldId = worldId or Provider.getCurrentWorldId()

	local progress = Provider.getWorldProgress(player, worldId)
	if not progress then return end
	progress.checkpoint_node = node

	-- Also update legacy field for current world
	if worldId == Provider.getCurrentWorldId() then
		data.checkpoint_node = node
	end

	player:SetAttribute("checkpoint_node", node)
end

-- Check if a world is unlocked for the player
function Provider.isWorldUnlocked(player: Player, worldId: string): boolean
	local data = getProfileData(player)
	if not data then return false end
	if not data.unlocked_worlds then
		data.unlocked_worlds = { hill_climb = true }
	end
	return data.unlocked_worlds[worldId] == true
end

-- Unlock a world for the player
function Provider.unlockWorld(player: Player, worldId: string): boolean
	local data = getProfileData(player)
	if not data then return false end
	if not data.unlocked_worlds then
		data.unlocked_worlds = { hill_climb = true }
	end

	if data.unlocked_worlds[worldId] then
		return false -- Already unlocked
	end

	data.unlocked_worlds[worldId] = true
	player:SetAttribute("unlocked_worlds_" .. worldId, true)
	-- Set flag for "new world unlocked" notification
	player:SetAttribute("new_world_unlocked", worldId)
	return true
end

-- Check if player has completed a world
function Provider.isWorldCompleted(player: Player, worldId: string): boolean
	local data = getProfileData(player)
	if not data then return false end
	if not data.completed_worlds then
		data.completed_worlds = {}
	end
	return data.completed_worlds[worldId] == true
end

-- Mark a world as completed
function Provider.markWorldCompleted(player: Player, worldId: string): boolean
	local data = getProfileData(player)
	if not data then return false end
	if not data.completed_worlds then
		data.completed_worlds = {}
	end

	if data.completed_worlds[worldId] then
		return false -- Already completed
	end

	data.completed_worlds[worldId] = true
	player:SetAttribute("completed_worlds_" .. worldId, true)
	return true
end

-- Reset world completed status (used when manually teleporting to a world)
function Provider.resetWorldCompleted(player: Player, worldId: string)
	local data = getProfileData(player)
	if not data then return end
	if not data.completed_worlds then
		data.completed_worlds = {}
	end

	data.completed_worlds[worldId] = false
	player:SetAttribute("completed_worlds_" .. worldId, false)
end

-- Get the next world after the current one (by order)
function Provider.getNextWorld(): typeof(worldsConfig.getWorld(""))
	local currentWorld = worldsConfig.getCurrentWorld()
	if not currentWorld then return nil end

	local worldsList = worldsConfig.getWorldsList()
	for i, world in worldsList do
		if world.id == currentWorld.id then
			-- Return the next world if it exists
			if worldsList[i + 1] then
				return worldsList[i + 1]
			end
		end
	end
	return nil -- No next world (last world)
end

-- Reset unlocked worlds to just hill_climb (debug)
function Provider.resetWorlds(player: Player)
	local data = getProfileData(player)
	if not data then return end
	data.unlocked_worlds = { hill_climb = true }
	data.completed_worlds = {}

	-- Clear all world unlock/complete attributes
	for _, world in worldsConfig.getWorldsList() do
		if world.id ~= "hill_climb" then
			player:SetAttribute("unlocked_worlds_" .. world.id, nil)
		end
		player:SetAttribute("completed_worlds_" .. world.id, nil)
	end
	player:SetAttribute("unlocked_worlds_hill_climb", true)
	player:SetAttribute("new_world_unlocked", nil)
end

-- Unlock all worlds (debug)
function Provider.unlockAllWorlds(player: Player)
	local data = getProfileData(player)
	if not data then return end
	if not data.unlocked_worlds then
		data.unlocked_worlds = {}
	end

	-- Unlock all worlds
	for _, world in worldsConfig.getWorldsList() do
		data.unlocked_worlds[world.id] = true
		player:SetAttribute("unlocked_worlds_" .. world.id, true)
	end
end

-- Prepare player for teleport (saves data and ends session)
function Provider.prepareForTeleport(player: Player): boolean
	local profile = profiles[player]
	if not profile then return false end

	-- Clean up connections
	if playerConnections[player] then
		for _, connection in playerConnections[player] do
			if connection.Connected then
				connection:Disconnect()
			end
		end
		playerConnections[player] = nil
	end

	-- Save timestamp
	profile.Data.last_join_stamp = profile.Data.current_join_stamp

	-- End session to release lock (data will be saved)
	profile:EndSession()
	profiles[player] = nil

	return true
end

-- Check if player has profile loaded (useful for teleport checks)
function Provider.hasProfile(player: Player): boolean
	return profiles[player] ~= nil
end

local function playerAdded(player: Player)
	local join_t = os.time()

	task.spawn(function()
		for k, v in PROFILE_TEMPLATE do
			-- Skip keys that can't be set as attributes
			if SKIP_REPLICATE_KEYS[k] then
				continue
			end

			if typeof(v) == 'table' then
				for k2, v2 in v do
					-- Only set if v2 is a primitive (not a nested table)
					if typeof(v2) ~= 'table' then
						player:SetAttribute(k..'_'..k2, v2)
					end
				end
			else
				player:SetAttribute(k, v)
			end
		end
	end)

	-- Create leaderstats immediately with placeholder values (fixes visibility in PlayerList)
	-- Values will be updated after profile loads
	LeaderstatsService.create(player, {
		stage = 0,
		wins = 0,
		cash = 0,
		totalTime = 0,
	})

	local profile = playerstore:StartSessionAsync(`{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= ps
		end,
	})

	if profile ~= nil then
		profile:AddUserId(player.UserId) --GDPR compliance
		profile:Reconcile()

		profile.OnSessionEnd:Connect(function()
			profiles[player] = nil
			player:Kick('session ended, please rejoin')
		end)

		if player.Parent == ps then
			profiles[player] = profile
			profiles[player].Data.current_join_stamp = join_t

			-- Get current world's progress
			local currentWorldId = Provider.getCurrentWorldId()
			local worldProgress = Provider.getWorldProgress(player, currentWorldId)

			-- Sync legacy stage field with current world progress
			profile.Data.stage = worldProgress.stage
			profile.Data.checkpoint_node = worldProgress.checkpoint_node

			-- Update leaderstats with actual profile data (already created with placeholders above)
			LeaderstatsService.setStage(player, worldProgress.stage)
			LeaderstatsService.setWins(player, profile.Data.wins or 0)
			LeaderstatsService.setCash(player, profile.Data.cash or 0)

			-- Set stage attribute for CharacterLoader to spawn at correct checkpoint
			player:SetAttribute("stage", worldProgress.stage)

			-- Sync leaderstats changes back to profile
			LeaderstatsService.setupSync(player,
				function(newVal) -- onStageChanged
					profile.Data.stage = newVal
					worldProgress.stage = newVal
				end,
				function(newVal) -- onCashChanged
					profile.Data.cash = newVal
				end,
				function(newVal) -- onWinsChanged
					profile.Data.wins = newVal
				end
			)

			do -- handle join streak
				local lastJoin = profile.Data.last_join_stamp
				local lastJoinDay = os.date("%j", lastJoin)  -- Day of year (1-366)
				local todayDay = os.date("%j", join_t)
				local lastJoinYear = os.date("%Y", lastJoin)
				local todayYear = os.date("%Y", join_t)

				-- Calculate days since last join
				local daysSinceLastJoin = 0
				if lastJoin > 0 then
					-- Different year or different day of year = different day
					if lastJoinYear ~= todayYear or lastJoinDay ~= todayDay then
						daysSinceLastJoin = math.floor((join_t - lastJoin) / 86400)
						if daysSinceLastJoin < 1 then daysSinceLastJoin = 1 end  -- At least 1 day if different calendar day
					end
				else
					-- First time joining (last_join_stamp = -1)
					daysSinceLastJoin = 1
				end

				if daysSinceLastJoin == 0 then
					-- Same calendar day, no streak change
				elseif daysSinceLastJoin == 1 then
					-- Consecutive day, increment streak
					profiles[player].Data.current_join_streak += 1
				else
					-- Missed days, reset streak to 1
					profile.Data.last_join_streak = profile.Data.current_join_streak
					profile.Data.current_join_streak = 1
					Provider.resetDailyRewards(player)
				end

				-- Cap streak at 7
				if profile.Data.current_join_streak > 7 then
					profile.Data.last_join_streak = profile.Data.current_join_streak
					profile.Data.current_join_streak = 1
					Provider.resetDailyRewards(player)
				end
			end

			-- handle total time tracking
			-- SessionTime is now tracked client-side for responsiveness
			-- Server updates totalTime every 30 seconds for persistence (not displayed in leaderstats)
			task.spawn(function()
				while player.Parent == ps do
					task.wait(30)
					if player.Parent ~= ps then break end

					-- Update total time in profile only (not in leaderstats)
					profile.Data.totalTime = (profile.Data.totalTime or 0) + 30
				end
			end)
			
			for k, v in profile.Data do
				-- Skip keys that can't be set as attributes
				if SKIP_REPLICATE_KEYS[k] then
					continue
				end

				if typeof(v) == 'table' then
					for k2, v2 in v do
						-- Only set if v2 is a primitive (not a nested table)
						if typeof(v2) ~= 'table' then
							player:SetAttribute(k..'_'..k2, v2)
						end
					end
				else
					player:SetAttribute(k, v)
				end
			end

			-- Explicitly restore has_nitro for client-side checks
			if profile.Data.gamepasses and profile.Data.gamepasses.nitro then
				player:SetAttribute("has_nitro", true)
			end

			-- Verify VIP ownership via Roblox API (backup check)
			task.spawn(function()
				local VIP_GAMEPASS_ID = 1688473853
				print("[DataService] Checking VIP ownership for", player.Name, "UserId:", player.UserId)
				local success, result = pcall(function()
					return mps:UserOwnsGamePassAsync(player.UserId, VIP_GAMEPASS_ID)
				end)
				print("[DataService] VIP check result - success:", success, "ownsVIP:", result)
				if success and result then
					print("[DataService] Player owns VIP! Setting attributes...")
					profile.Data.gamepasses = profile.Data.gamepasses or {}
					profile.Data.gamepasses.vip = true
					player:SetAttribute("gamepasses_vip", true)
					-- Also unlock gold_Snow_Mobile for VIP
					profile.Data.unlocked_karts = profile.Data.unlocked_karts or {}
					profile.Data.unlocked_karts["gold_Snow_Mobile"] = true
					player:SetAttribute("unlocked_karts_gold_Snow_Mobile", true)
					print("[DataService] VIP attributes set!")
				elseif not success then
					warn("[DataService] VIP check failed:", result)
				end
			end)

			-- Initialize SessionTime for timed rewards (client increments this)
			player:SetAttribute("SessionTime", 0)

			-- Signal that data is fully loaded (CharacterLoader waits for this)
			player:SetAttribute("data_loaded", true)

		

			-- Award badges on load
			task.defer(function()
				BadgeService.awardWelcomeBadge(player)
				local wins = profile.Data.wins or 0
				if wins > 0 then
					BadgeService.awardWinMilestoneBadges(player, wins)
				end

				-- Unlock win-based karts if player has enough wins
				if wins >= 10 and not profile.Data.unlocked_karts["lambo"] then
					Provider.unlockKart(player, "lambo")
				end
				if wins >= 15 and not profile.Data.unlocked_karts["cyber"] then
					Provider.unlockKart(player, "cyber")
				end
			end)

			-- On rejoin: if current world is completed, auto-teleport to next world
			task.defer(function()
				task.wait(1) -- Wait for data to be ready
				local currentWorld = worldsConfig.getCurrentWorld()
				local nextWorld = Provider.getNextWorld()

				if currentWorld and Provider.isWorldCompleted(player, currentWorld.id) and nextWorld then
					-- Teleport to next world
					local TeleportService = game:GetService("TeleportService")
					local RunService = game:GetService("RunService")

					if not RunService:IsStudio() then
						pcall(function()
							TeleportService:TeleportAsync(nextWorld.placeId, {player})
						end)
					end
				end
				-- Otherwise: spawn normally at current checkpoint (do nothing)
			end)
		end

	else
		player:SetAttribute('DATA_ERROR', true)
		error(`[data]: Failure to load {player.Name} data`)
	end
end

function Provider:AxisPrepare()
	ps.PlayerAdded:Connect(playerAdded)
	ps.PlayerRemoving:Connect(function(player)
		-- Clean up player connections
		if playerConnections[player] then
			for _, connection in playerConnections[player] do
				if connection.Connected then
					connection:Disconnect()
				end
			end
			playerConnections[player] = nil
		end

		local profile = profiles[player]
		if not profile then return end

		-- Save the actual join time (not modified)
		profile.Data.last_join_stamp = profile.Data.current_join_stamp
		profile:EndSession()
	end)
	
	for _, player in ps:GetPlayers() do
		if profiles[player] then continue end
		task.spawn(playerAdded, player)
	end
	
	local karts = require(rs.karts)
	for k:string, _ in pairs(karts) do
		kartids[#kartids+1] = k
	end
end

function Provider:AxisStarted()
	net.debug.addRevive.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addRevive(player)
	end)
	
	net.debug.addSkip.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addSkip(player)
	end)
	
	net.debug.addSave.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addSavepoint(player)
	end)

	net.debug.addSpin.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addSpin(player)
	end)

	net.debug.resetKarts.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.resetKarts(player)
	end)

	net.debug.unlockAllKarts.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.unlockAllKarts(player)
	end)

	net.debug.resetPasses.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.resetPasses(player)
	end)

	net.debug.resetMultipliers.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.resetMultipliers(player)
	end)

	net.debug.addCash.OnServerEvent:Connect(function(player, amount)
		if not auth.canDebug(player) then return end
		amount = tonumber(amount) or 1000
		Provider.addCash(player, amount)
	end)

	net.debug.resetDailyRewards.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.resetDailyRewards(player)
	end)

	net.debug.addDay.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addDay(player)
	end)

	net.debug.addHour.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.addSessionTime(player, 3600)
	end)

	net.debug.resetTimedRewards.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		player:SetAttribute("SessionTime", 0)
	end)

	net.debug.setSpeed2x.OnServerEvent:Connect(function(player, enabled)
		if not auth.canDebug(player) then return end
		Provider.setSpeed2x(player, enabled ~= false)  -- Default to true if not specified
	end)

	net.debug.setSpeed5x.OnServerEvent:Connect(function(player, enabled)
		if not auth.canDebug(player) then return end
		Provider.setSpeed5x(player, enabled ~= false)  -- Default to true if not specified
	end)

	net.debug.resetWorlds.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.resetWorlds(player)
	end)

	net.debug.unlockAllWorlds.OnServerEvent:Connect(function(player)
		if not auth.canDebug(player) then return end
		Provider.unlockAllWorlds(player)
	end)

	-- Session time is now tracked client-side and sent to server via net.update_session_time
	-- This removes the per-player server loop for better performance
	net.game.update_session_time.OnServerEvent:Connect(function(player: Player, sessionTime: number)
		if typeof(sessionTime) ~= "number" then return end
		if sessionTime < 0 or sessionTime > 86400 then return end -- Max 24 hours sanity check

		player:SetAttribute("SessionTime", sessionTime)
	end)
end

return Provider
