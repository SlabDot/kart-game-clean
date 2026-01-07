--[[
	nitro.client.luau

	Handles the Nitro boost paywall:
	- Hold Shift while driving to activate nitro (uses kart's built-in nitro system)
	- If player doesn't own Nitro gamepass, prompts purchase instead
	- If player owns Nitro, enables the kart's nitro input
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer

local rs = ReplicatedStorage:WaitForChild("shared")
local shopConfig = require(rs.shopConfig)

-- Get Nitro product ID from config
local nitroItem = shopConfig.getItem("nitro")
local NITRO_PASS_ID = nitroItem and nitroItem.productId or 1539370233

-- The kart's nitro input attribute name (from the kart's Constants module)
local NITRO_INPUT_ATTRIBUTE = "nitroInput"  -- Must match Constants.NITRO_INPUT_ATTRIBUTE

-- State
local isHoldingShift = false
local lastPromptTime = 0
local PROMPT_COOLDOWN = 60 -- 1 minute cooldown between purchase prompts

-- Helper: Check if player owns Nitro gamepass
local function ownsNitro(): boolean
	-- Check player attribute first (faster)
	if player:GetAttribute("gamepasses_nitro") == true then
		return true
	end
	if player:GetAttribute("has_nitro") == true then
		return true
	end

	-- Fallback: Check MarketplaceService
	if NITRO_PASS_ID and NITRO_PASS_ID > 0 then
		local success, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, NITRO_PASS_ID)
		end)
		if success and owns then
			return true
		end
	end

	return false
end

-- Helper: Get the current kart the player is driving
local function getCurrentKart(): Model?
	local char = player.Character
	if not char then return nil end

	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return nil end

	local seatPart = hum.SeatPart
	if not seatPart then return nil end

	-- The seat is inside the kart model
	local kart = seatPart:FindFirstAncestorOfClass("Model")
	if kart and kart.Name:match("^kart_") then
		return kart
	end

	return nil
end

-- Helper: Get the kart's Inputs folder
local function getKartInputs(): Instance?
	local kart = getCurrentKart()
	if not kart then return nil end
	return kart:FindFirstChild("Inputs")
end

-- Helper: Check if player is currently driving
local function isDriving(): boolean
	return getCurrentKart() ~= nil
end

-- Prompt purchase of Nitro gamepass (with cooldown)
local function promptNitroPurchase()
	-- Check cooldown to avoid spamming prompts
	local now = tick()
	if now - lastPromptTime < PROMPT_COOLDOWN then
		return -- Still on cooldown
	end

	if NITRO_PASS_ID and NITRO_PASS_ID > 0 then
		lastPromptTime = now
		MarketplaceService:PromptGamePassPurchase(player, NITRO_PASS_ID)
	else
		warn("[Nitro] Nitro gamepass ID not configured!")
	end
end

-- Set nitro input on the kart
local function setNitroInput(enabled: boolean)
	local inputs = getKartInputs()
	if inputs then
		inputs:SetAttribute(NITRO_INPUT_ATTRIBUTE, enabled)
	end
end

-- Handle Shift key press
local function onInputBegan(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end

	-- Check for Shift key
	if input.KeyCode ~= Enum.KeyCode.LeftShift and input.KeyCode ~= Enum.KeyCode.RightShift then
		return
	end

	isHoldingShift = true

	-- Must be driving
	if not isDriving() then
		return
	end

	-- Check if player owns Nitro
	if not ownsNitro() then
		-- Prompt purchase
		promptNitroPurchase()
		return
	end

	-- Enable nitro on the kart
	setNitroInput(true)
end

-- Handle Shift key release
local function onInputEnded(input: InputObject, gameProcessed: boolean)
	-- Check for Shift key
	if input.KeyCode ~= Enum.KeyCode.LeftShift and input.KeyCode ~= Enum.KeyCode.RightShift then
		return
	end

	isHoldingShift = false

	-- Disable nitro on the kart
	setNitroInput(false)
end

-- Connect input handlers
UserInputService.InputBegan:Connect(onInputBegan)
UserInputService.InputEnded:Connect(onInputEnded)

-- Update ownership when gamepass is purchased
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(_, passId, wasPurchased)
	if passId == NITRO_PASS_ID and wasPurchased then
		-- If still holding shift, enable nitro
		if isHoldingShift and isDriving() then
			setNitroInput(true)
		end
	end
end)
