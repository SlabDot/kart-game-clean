--[[
	shopConfig.luau

	Central configuration for all shop items.
	This module is in ReplicatedStorage so both client and server can access it.

	═══════════════════════════════════════════════════════════════════════════════
	HOW TO ADD NEW PRODUCTS:
	═══════════════════════════════════════════════════════════════════════════════

	STEP 1: Go to Roblox Creator Dashboard
	        https://create.roblox.com/dashboard/creations

	STEP 2: Select your game

	STEP 3: For GAMEPASSES (permanent items like karts, VIP, multipliers):
	        - Go to: Monetization → Passes → Create a Pass
	        - Set the name, icon (512x512), and PRICE
	        - After creating, copy the Pass ID from the URL

	STEP 4: For DEV PRODUCTS (consumables like cash packs):
	        - Go to: Monetization → Developer Products → Create
	        - Set the name, icon, and PRICE
	        - After creating, copy the Product ID

	STEP 5: Paste the ID below where it says "productId = 0"
	        Example: productId = 123456789,

	═══════════════════════════════════════════════════════════════════════════════
	TODO LIST - Create these and replace "productId = 0" with the real ID:
	═══════════════════════════════════════════════════════════════════════════════

	GAMEPASSES:
	[x] vip           - 1688473853 (399 Robux)
	[x] BrainRot67_kart - 1688323863 (19 Robux)
	[x] nitro         - 1688167949 (39 Robux)
	[x] NewYearRocket_kart   - 1634687847 (299 Robux)
	[x] double_cash   - 1634287874 (39 Robux)
	[x] double_wins   - 1634475831 (99 Robux)
	[x] revive        - 3225594363
	[x] skip          - 3287941045
	[x] savepoint     - 3287941289
	[x] cash_1000     - 3523489391 (9 Robux)
	[x] cash_2500     - 3523489758 (15 Robux)
	[x] cash_5000     - 3523490092 (39 Robux)
	[x] cash_15000    - 3523490843 (89 Robux)
	[x] cash_30000    - 3523491411 (159 Robux)
	[x] skip_day      - 3523491685 (49 Robux)
	[x] skip_all      - 3523476793 (149 Robux)
	[x] skip_all_time - 3523492909 (299 Robux)
	[x] speed_2x      - 3523492130 (9 Robux)
	[x] speed_5x      - 3523492373 (39 Robux)
	[x] push          - 3523486413 (1 Robux)
	[x] spin_1x       - 3483553416 (9 Robux)
	[ ] jumpscare     - TODO: Create dev product in Roblox

	═══════════════════════════════════════════════════════════════════════════════
]]

export type ProductType = "gamepass" | "devproduct"

export type ShopItem = {
	id: string,
	displayName: string,
	productId: number,
	productType: ProductType,
	price: number,  -- Display price (Robux)
	originalPrice: number?,  -- For showing discounts
	rewards: {
		type: "cash" | "kart" | "multiplier" | "pass" | "troll" | "jumpscare" | "skip_day" | "skip_all" | "skip_all_time" | "speed_boost" | "revive" | "skip" | "savepoint" | "spin",
		value: any,  -- cash amount, kart id, multiplier value, or pass name
	},
	guiPath: string,  -- Path from ScrollingFrame to the item's frame
}

-- ═══════════════════════════════════════════════════════════════
-- SHOP CONFIGURATION
-- To update prices: change the 'price' field
-- To update product IDs: change the 'productId' field
-- ═══════════════════════════════════════════════════════════════

local shopItems: {[string]: ShopItem} = {
	-- ═══════════════════════════════════════════════════════════
	-- V1: VIP PASS
	-- ═══════════════════════════════════════════════════════════
	vip = {
		id = "vip",
		displayName = "VIP",
		productId = 1688473853,  -- Your VIP gamepass ID
		productType = "gamepass",
		price = 499,
		originalPrice = 999,  -- Shows "75% SALE" strikethrough
		rewards = {
			type = "pass",
			value = "vip",  -- Unlocks VIP benefits + gold_Snow_Mobile kart
		},
		guiPath = "V1",
	},

	-- ═══════════════════════════════════════════════════════════
	-- V2: KARTS (Left = BrainRot67, Right = SUPER NewYearRocket)
	-- ═══════════════════════════════════════════════════════════
	BrainRot67 = {
		id = "BrainRot67",
		displayName = "BrainRot67",
		productId = 1688323863,  -- BrainRot67 gamepass ID
		productType = "gamepass",
		price = 67,
		rewards = {
			type = "kart",
			value = "BrainRot67",
		},
		guiPath = "V2.Left",
	},

	NewYearRocket = {
		id = "NewYearRocket",
		displayName = "SUPER NewYearRocket",
		productId = 1692398835,
		productType = "gamepass",
		price = 299,
		rewards = {
			type = "kart",
			value = "NewYearRocket",
		},
		guiPath = "V2.Right",
	},

	-- ═══════════════════════════════════════════════════════════
	-- V3: GAME PASSES (2xCash, 2xWins, Nitro)
	-- ═══════════════════════════════════════════════════════════
	double_cash = {
		id = "double_cash",
		displayName = "2x Cash",
		productId = 1691619058,
		productType = "gamepass",
		price = 39,
		rewards = {
			type = "multiplier",
			value = { stat = "cash", multiplier = 2 },
		},
		guiPath = "V3.2xCash",
	},

	double_wins = {
		id = "double_wins",
		displayName = "2x Wins",
		productId = 1690551339,
		productType = "gamepass",
		price = 99,
		rewards = {
			type = "multiplier",
			value = { stat = "wins", multiplier = 2 },
		},
		guiPath = "V3.2xWins",
	},

	nitro = {
		id = "nitro",
		displayName = "NITRO",
		productId = 1688167949,  -- Your Nitro gamepass ID
		productType = "gamepass",
		price = 39,
		rewards = {
			type = "pass",
			value = "nitro",
		},
		guiPath = "V3.Nitro",
	},

	-- ═══════════════════════════════════════════════════════════
	-- V4: CASH PACKS (Tier1=$1k, Tier2=$2.5k, Tier3=$5k)
	-- ═══════════════════════════════════════════════════════════
	cash_1000 = {
		id = "cash_1000",
		displayName = "$1,000",
		productId = 3523489391,
		productType = "devproduct",
		price = 19,
		rewards = {
			type = "cash",
			value = 1000,
		},
		guiPath = "V4.Tier1",
	},

	cash_2500 = {
		id = "cash_2500",
		displayName = "$2,500",
		productId = 3523489758,
		productType = "devproduct",
		price = 35,
		rewards = {
			type = "cash",
			value = 2500,
		},
		guiPath = "V4.Tier2",
	},

	cash_5000 = {
		id = "cash_5000",
		displayName = "$5,000",
		productId = 3523490092,
		productType = "devproduct",
		price = 65,
		rewards = {
			type = "cash",
			value = 5000,
		},
		guiPath = "V4.Tier3",
	},

	-- ═══════════════════════════════════════════════════════════
	-- V5: CASH PACKS (Tier4=$15k, Tier5=$30k)
	-- ═══════════════════════════════════════════════════════════
	cash_15000 = {
		id = "cash_15000",
		displayName = "$15,000",
		productId = 3523490843,
		productType = "devproduct",
		price = 199,
		rewards = {
			type = "cash",
			value = 15000,
		},
		guiPath = "V6.Tier4",
	},

	cash_30000 = {
		id = "cash_30000",
		displayName = "$30,000",
		productId = 3523491411,
		productType = "devproduct",
		price = 299,
		rewards = {
			type = "cash",
			value = 30000,
		},
		guiPath = "V6.Tier5",
	},
	cash_100000 = {
		id = "cash_100000",
		displayName = "$100,000",
		productId = 3523936530,
		productType = "devproduct",
		price = 499,
		rewards = {
			type = "cash",
			value = 100000,
		},
		guiPath = "V5",
	},

	-- ═══════════════════════════════════════════════════════════
	-- DAILY REWARDS: SKIP BUTTONS
	-- ═══════════════════════════════════════════════════════════
	skip_day = {
		id = "skip_day",
		displayName = "Skip 1 Day",
		productId = 3523491685,
		productType = "devproduct",
		price = 49,
		rewards = {
			type = "skip_day",
			value = 1,
		},
		guiPath = "DailyRewards.Left.SkipDay",
	},

	skip_all = {
		id = "skip_all",
		displayName = "Skip All Days",
		productId = 3523491893,
		productType = "devproduct",
		price = 199,
		rewards = {
			type = "skip_all",
			value = 7,
		},
		guiPath = "DailyRewards.Left.SkipAll",
	},

	-- ═══════════════════════════════════════════════════════════
	-- TIMED REWARDS: SPEED BOOSTS (Permanent, stack additively 2+5=7)
	-- ═══════════════════════════════════════════════════════════
	speed_2x = {
		id = "speed_2x",
		displayName = "2x Time Speed",
		productId = 3523492130,
		productType = "devproduct",
		price = 9,
		rewards = {
			type = "speed_boost",
			value = "2x",
		},
		guiPath = "TimerRewards.Left.2xSpeed",
	},

	speed_5x = {
		id = "speed_5x",
		displayName = "5x Time Speed",
		productId = 3523492373,
		productType = "devproduct",
		price = 39,
		rewards = {
			type = "speed_boost",
			value = "5x",
		},
		guiPath = "TimerRewards.Left.5xSpeed",
	},

	-- ═══════════════════════════════════════════════════════════
	-- TIMED REWARDS: SKIP ALL TIME
	-- ═══════════════════════════════════════════════════════════
	skip_all_time = {
		id = "skip_all_time",
		displayName = "Skip All Time",
		productId = 3523492909,
		productType = "devproduct",
		price = 249,
		rewards = {
			type = "skip_all_time",
			value = 110,  -- Max time in minutes (matches rewards.luau)
		},
		guiPath = "TimerRewards.Bottom.SkipAll",
	},

	-- ═══════════════════════════════════════════════════════════
	-- CONSUMABLES: Revive, Skip, Savepoint
	-- ═══════════════════════════════════════════════════════════
	revive = {
		id = "revive",
		displayName = "Revive",
		productId = 3523480893,
		productType = "devproduct",
		price = 19,
		rewards = {
			type = "revive",
			value = 1,
		},
		guiPath = "DeathScreen.Revive",
	},

	skip = {
		id = "skip",
		displayName = "Skip Stage",
		productId = 3523476793,
		productType = "devproduct",
		price = 149,
		rewards = {
			type = "skip",
			value = 1,
		},
		guiPath = "HUD.Skip",
	},

	savepoint = {
		id = "savepoint",
		displayName = "Savepoint",
		productId = 3523485113,
		productType = "devproduct",
		price = 39,
		rewards = {
			type = "savepoint",
			value = 1,
		},
		guiPath = "HUD.Savepoint",
	},

	-- ═══════════════════════════════════════════════════════════
	-- TROLLS: Fling, Push, and Jumpscare
	-- ═══════════════════════════════════════════════════════════
	troll = {
		id = "troll",
		displayName = "Fling/Push Troll",
		productId = 3523486413,
		productType = "devproduct",
		price = 79,
		rewards = {
			type = "troll",
			value = 1,
		},
		guiPath = "Trolls.Fling",
	},

	push = {
		id = "push",
		displayName = "Push Troll",
		productId = 3523486413,
		productType = "devproduct",
		price = 79,
		rewards = {
			type = "troll",
			value = "push",
		},
		guiPath = "Trolls.Push",
	},

	jumpscare = {
		id = "jumpscare",
		displayName = "Jumpscare Troll",
		productId = 3523486137,
		productType = "devproduct",
		price = 79,
		rewards = {
			type = "jumpscare",
			value = 1,
		},
		guiPath = "Trolls.Jumpscare",
	},

	-- ═══════════════════════════════════════════════════════════════
	-- SPINS: Spin Wheel Purchases
	-- ═══════════════════════════════════════════════════════════════
	spin_1x = {
		id = "spin_1x",
		displayName = "1x Spin",
		productId = 3523485333,
		productType = "devproduct",
		price = 9,
		rewards = {
			type = "spin",
			value = 1,
		},
		guiPath = "Spins.1x",
	},
}

-- ═══════════════════════════════════════════════════════════════
-- HELPER FUNCTIONS
-- ═══════════════════════════════════════════════════════════════

local ShopConfig = {}

-- Get all shop items
function ShopConfig.getAll(): {[string]: ShopItem}
	return shopItems
end

-- Get a specific item by ID
function ShopConfig.getItem(id: string): ShopItem?
	return shopItems[id]
end

-- Get item by product ID (for receipt processing)
function ShopConfig.getByProductId(productId: number): ShopItem?
	for _, item in pairs(shopItems) do
		if item.productId == productId then
			return item
		end
	end
	return nil
end

-- Get all items of a specific type
function ShopConfig.getByType(productType: ProductType): {ShopItem}
	local result = {}
	for _, item in pairs(shopItems) do
		if item.productType == productType then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all kart items
function ShopConfig.getKartItems(): {ShopItem}
	local result = {}
	for _, item in pairs(shopItems) do
		if item.rewards.type == "kart" then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all cash pack items
function ShopConfig.getCashItems(): {ShopItem}
	local result = {}
	for _, item in pairs(shopItems) do
		if item.rewards.type == "cash" then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all troll items
function ShopConfig.getTrollItems(): {ShopItem}
	local result = {}
	for _, item in pairs(shopItems) do
		if item.rewards.type == "troll" or item.rewards.type == "jumpscare" then
			table.insert(result, item)
		end
	end
	return result
end

-- Get all spin items
function ShopConfig.getSpinItems(): {ShopItem}
	local result = {}
	for _, item in pairs(shopItems) do
		if item.rewards.type == "spin" then
			table.insert(result, item)
		end
	end
	return result
end

return ShopConfig
