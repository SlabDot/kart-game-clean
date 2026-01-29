--[[
	ProductProvider/functions.luau

	Handles all purchase completions for both Developer Products and Game Passes.
	Uses shopConfig for a centralized, modular approach.
]]

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService("Players")
local net = require(rs.network)
local shopConfig = require(rs.shopConfig)
local dataService = require('../DataService')
local charLoader = require('../CharacterLoader')
local troller = require('../TrollProvider')

local f: {[number]: ((player: Player) -> boolean)} = {}

-- ═══════════════════════════════════════════════════════════════
-- LEGACY PRODUCTS (not yet in shopConfig)
-- ═══════════════════════════════════════════════════════════════

-- Spin is now handled via shopConfig (spin_1x)

-- Troll (Developer Product)
f[3523486137] = function(player)
	if not troller.explode(player) then
		dataService.addTroll(player)
	end
	return true
end

-- Push Player (Developer Product)
f[3523486413] = function(player)
	local targetName = player:GetAttribute("PushTarget")
	if targetName then
		local target = ps:FindFirstChild(targetName)
		if target then
			net.push_target:FireClient(target)
		end
	end
	return true
end

-- ═══════════════════════════════════════════════════════════════
-- SHOP ITEMS (from shopConfig)
-- ═══════════════════════════════════════════════════════════════

-- Helper function to process a shop item purchase
local function processShopPurchase(player: Player, item: shopConfig.ShopItem): boolean
	local rewards = item.rewards

	if rewards.type == "cash" then
		-- Cash pack: add cash to player
		dataService.addCash(player, rewards.value)
		return true

	elseif rewards.type == "kart" then
		-- Kart unlock: unlock the kart
		dataService.unlockKart(player, rewards.value)
		player:SetAttribute("unlocked_karts_" .. rewards.value, true)
		return true

	elseif rewards.type == "pass" then
		-- Game pass: save to profile and set attributes
		dataService.setGamepass(player, rewards.value, true)

		-- VIP special handling: also unlock gold_Snow_Mobile
		if rewards.value == "vip" then
			dataService.unlockKart(player, "gold_Snow_Mobile")
			player:SetAttribute("unlocked_karts_gold_Snow_Mobile", true)
		end
		return true

	elseif rewards.type == "multiplier" then
		-- Multiplier: set the multiplier attribute
		local stat = rewards.value.stat
		local mult = rewards.value.multiplier
		player:SetAttribute("multiplier_" .. stat, mult)
		return true

	elseif rewards.type == "skip_day" then
		-- Skip 1 day: increment streak by 1
		dataService.addDay(player)
		return true

	elseif rewards.type == "skip_all" then
		-- Skip all: set streak to 7
		local currentStreak = player:GetAttribute("current_join_streak") or 0
		local daysToSkip = 7 - currentStreak
		for _ = 1, daysToSkip do
			dataService.addDay(player)
		end
		return true

	elseif rewards.type == "speed_boost" then
		-- Speed boost: set permanent speed multiplier
		if rewards.value == "2x" then
			dataService.setSpeed2x(player, true)
		elseif rewards.value == "5x" then
			dataService.setSpeed5x(player, true)
		end
		return true

	elseif rewards.type == "skip_all_time" then
		-- Skip all time: add enough session time to claim all timed rewards
		local maxTimeMinutes = rewards.value or 110  -- Default to 110 minutes
		local maxTimeSeconds = maxTimeMinutes * 60
		local currentTime = player:GetAttribute("SessionTime") or 0
		local timeToAdd = math.max(0, maxTimeSeconds - currentTime)
		if timeToAdd > 0 then
			dataService.addSessionTime(player, timeToAdd)
		end
		return true

	elseif rewards.type == "revive" then
		-- Revive: try to use immediately, or add to inventory
		if not charLoader.nodeRespawn(player) then
			dataService.addRevive(player)
		end
		return true

	elseif rewards.type == "skip" then
		-- Skip: try to skip to next checkpoint immediately, or add to inventory
		if not charLoader.stageSkip(player) then
			dataService.addSkip(player)
		end
		return true

	elseif rewards.type == "savepoint" then
		-- Savepoint: try to use immediately, or add to inventory
		if not charLoader.setSavepoint(player) then
			dataService.addSavepoint(player)
		end
		return true

	elseif rewards.type == "troll" then
		-- Troll (Fling): try to use immediately, or add to inventory
		if not troller.explode(player) then
			dataService.addTroll(player)
		end
		return true

	elseif rewards.type == "jumpscare" then
		-- Jumpscare: add to inventory
		dataService.addJumpscare(player)
		return true

	elseif rewards.type == "spin" then
		-- Spin: add spins to player
		for _ = 1, rewards.value do
			dataService.addSpin(player)
		end
		return true
	end

	return false
end

-- Register all shop items from config
for itemId, item in pairs(shopConfig.getAll()) do
	if item.productId > 0 then
		f[item.productId] = function(player)
			return processShopPurchase(player, item)
		end
	end
end

-- ═══════════════════════════════════════════════════════════════
-- FALLBACK: Direct product IDs for existing gamepasses
-- (These override the shopConfig registration to ensure compatibility)
-- ═══════════════════════════════════════════════════════════════

-- VIP Gamepass (1688473853)
f[1688473853] = function(player)
	dataService.unlockKart(player, "gold_Snow_Mobile")
	player:SetAttribute("unlocked_karts_gold_Snow_Mobile", true)
	dataService.setGamepass(player, "vip", true)
	return true
end

-- BrainRot67 Kart Gamepass (1688323863)
f[1688323863] = function(player)
	dataService.unlockKart(player, "BrainRot67")
	player:SetAttribute("unlocked_karts_BrainRot67", true)
	return true
end

-- Nitro Gamepass (1688167949)
f[1688167949] = function(player)
	dataService.setGamepass(player, "nitro", true)
	return true
end

return f
