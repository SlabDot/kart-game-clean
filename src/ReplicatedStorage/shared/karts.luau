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
	default = kart('default', 'Starter', 0, 0, "common", nil, 30, 40),

	-- Cash purchase karts ($)
	hotrod = kart('hotrod', 'Hotrod', 2500, 0, "common", "rbxassetid://79041071180877", 32, 44),
	race_car = kart('race_car', 'Race Car', 7500, 0, "common", "rbxassetid://80377444905977", 35, 48),
	ice_lambo = kart('ice_lambo', 'Ice Lambo', 75000, 0, "rainbow", "rbxassetid://98096018516852", 65, 85),

	-- Paid karts (robux)
	brainrot = kart('brainrot', 'BRAINROT', 0, 19, "rare", "rbxassetid://120723066333562", 38, 52),
	gold_race_car = kart('gold_race_car', 'Gold Race Car', 0, 100, "legendary", "rbxassetid://83462403212127", 55, 72),
	glitch = kart('glitch', 'Glitch', 0, 299, "legendary", "rbxassetid://120581265802797", 58, 75),

	-- Reward karts (no price - earned through rewards)
	offroad = kart('offroad', 'Off-Road', 0, 0, "common", "rbxassetid://130814003760549", 28, 38),
	magma = kart('magma', 'Magma', 0, 0, "epic", "rbxassetid://92864429870238", 45, 60),
	taxi = kart('taxi', 'Taxi', 0, 0, "rare", "rbxassetid://106649131344690", 36, 50),
	jet = kart('jet', 'Jet', 0, 0, "legendary", "rbxassetid://106536642909793", 52, 70),
	lambo = kart('lambo', 'Lambo', 0, 0, "legendary", "rbxassetid://131147412180810", 56, 73),
	cyber = kart('cyber', 'CYBER-TRUCK', 0, 0, "legendary", "rbxassetid://127035113912289", 48, 65),
	police = kart('police', 'Police', 0, 0, "epic", "rbxassetid://87506485659090", 50, 68),
}
