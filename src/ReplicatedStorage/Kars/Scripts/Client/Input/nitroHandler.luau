local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Constants = require(script.Parent.Parent.Parent.Constants)
local CurrentCar = require(script.Parent.Parent.CurrentCar)

local NITRO_GAMEPASS_ID = 1539370233
local player = Players.LocalPlayer
local ownsNitro = false
local lastPromptTime = 0
local PROMPT_COOLDOWN = 60 -- 1 minute cooldown between purchase prompts

-- Helper to check all sources of nitro ownership
local function checkOwnership(): boolean
	-- Check player attributes first (from our DataStore)
	if player:GetAttribute("gamepasses_nitro") == true then
		return true
	end
	if player:GetAttribute("has_nitro") == true then
		return true
	end
	-- Fallback to cached value (from MarketplaceService check)
	return ownsNitro
end

-- Check MarketplaceService ownership on load (async)
task.spawn(function()
	local success, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, NITRO_GAMEPASS_ID)
	end)
	if success and result then
		ownsNitro = true
	end
end)

-- Listen for attribute changes (when DataStore loads)
player:GetAttributeChangedSignal("gamepasses_nitro"):Connect(function()
	if player:GetAttribute("gamepasses_nitro") == true then
		ownsNitro = true
	end
end)

-- Listen for purchases to update ownership
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(purchasingPlayer, gamePassId, wasPurchased)
	if purchasingPlayer == player and gamePassId == NITRO_GAMEPASS_ID and wasPurchased then
		ownsNitro = true
	end
end)

local function nitroHandler(_, inputState: Enum.UserInputState)
	local inputs = CurrentCar.inputs
	if not inputs then return end

	local hasNitro = checkOwnership()

	-- Only handle Begin state for purchase prompt
	if inputState == Enum.UserInputState.Begin then
		-- If player doesn't own nitro, prompt purchase (with cooldown)
		if not hasNitro then
			local now = tick()
			if now - lastPromptTime >= PROMPT_COOLDOWN then
				lastPromptTime = now
				MarketplaceService:PromptGamePassPurchase(player, NITRO_GAMEPASS_ID)
			end
			return
		end
		inputs:SetAttribute(Constants.NITRO_INPUT_ATTRIBUTE, true)
	else
		-- Only set to false if player owns nitro (otherwise it was never set to true)
		if hasNitro then
			inputs:SetAttribute(Constants.NITRO_INPUT_ATTRIBUTE, false)
		end
	end
end

return nitroHandler
