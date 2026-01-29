--!strict
local img = require('./img')

-- Rarity types: "common", "rare", "epic", "legendary", "rainbow"
export type Rarity = "common" | "rare" | "epic" | "legendary" | "rainbow"

export type SharedKartInfo = {
	id: string,
	name: string,
	cashPrice: number,      -- Price in cash (coins) - 0 means not for cash sale
	robuxPrice: number,     -- Price in robux - 0 means not for robux sale
	image: string,
	rarity: Rarity,
	speed: number,          -- Top speed in MPH
	nitroSpeed: number,     -- Nitro top speed in MPH
}

local function kart(
	id: string,
	name: string,
	cashPrice: number?,
	robuxPrice: number?,
	rarity: Rarity?,
	image: string?,
	speed: number?,
	nitroSpeed: number?
): SharedKartInfo
	-- Default speeds based on rarity
	local defaultSpeed = 30
	local defaultNitro = 40
	local r = rarity or "common"

	if r == "common" then
		defaultSpeed, defaultNitro = 30, 40
	elseif r == "rare" then
		defaultSpeed, defaultNitro = 35, 48
	elseif r == "epic" then
		defaultSpeed, defaultNitro = 42, 55
	elseif r == "legendary" then
		defaultSpeed, defaultNitro = 50, 65
	elseif r == "rainbow" then
		defaultSpeed, defaultNitro = 60, 80
	end

	return {
		id = id,
		name = name,
		cashPrice = cashPrice or 0,
		robuxPrice = robuxPrice or 0,
		image = image or img.kart_placeholder,
		rarity = rarity or "common",
		speed = speed or defaultSpeed,
		nitroSpeed = nitroSpeed or defaultNitro,
	}
end

-- Format: kart(id, name, cashPrice, robuxPrice, rarity, image, speed, nitroSpeed)
-- Rarity: "common", "rare", "epic", "legendary", "rainbow"
return {
	-- Free/Starter karts (owned by default)
	default = kart('default', 'Starter', 0, 0, "common", "rbxassetid://75162124082180", 30, 40),

	-- Cash purchase karts ($)
	HotRoad = kart('HotRoad', 'Hotrod', 2500, 0, "common", "rbxassetid://94073059526513", 32, 44),
	race_mobile = kart('race_mobile', 'Race Car', 7500, 0, "common", "rbxassetid://124366120760472", 35, 48),
	SantaMobile = kart('SantaMobile', 'Santa Mobile', 75000, 799, "rainbow", "rbxassetid://102234011808404", 65, 85),
	-- Paid karts (robux)
	BrainRot67 = kart('BrainRot67', '6 7', 0, 67, "rare", "rbxassetid://75664974856674", 38, 52),
	gold_Snow_Mobile= kart('gold_Snow_Mobile', 'VIP Gold Snow Mobile', 0, 499, "legendary", "rbxassetid://92801173476544", 55, 72),
	NewYearRocket = kart('NewYearRocket', 'NewYearRocket', 0, 299, "legendary", "rbxassetid://89425340047594", 58, 75),

	-- Reward karts (no price - earned through rewards)
	offRoad = kart('offRoad', 'Off-Road', 0, 0, "common", "rbxassetid://110351804241564", 28, 38),
	Aqua = kart('Aqua', 'Aqua', 0, 0, "epic", "rbxassetid://70409968444247", 45, 60),

	Airplane = kart('Airplane', 'Airplane', 0, 0, "legendary", "rbxassetid://88247360504590", 52, 70),
	Lambo = kart('Lambo', 'Lambo', 0, 0, "legendary", "rbxassetid://98021680354045", 56, 73),
	Tesla = kart('Tesla', 'Tesla Mobile', 0, 0, "legendary", "rbxassetid://117065797796349", 48, 65),
	police = kart('police', 'Police', 0, 0, "epic", "rbxassetid://113046270134666", 50, 68),
}
