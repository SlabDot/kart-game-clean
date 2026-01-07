--[[
	shop.client.luau

	Connects the ShopFrame GUI to the shopConfig module.
	- Sets up all Buy buttons to prompt the correct purchases
	- Updates prices from config
	- Shows "OWNED" for already-purchased gamepasses/karts
	- Shows "SOON" for items with missing product IDs (placeholder)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local rs = ReplicatedStorage:WaitForChild("shared")
local shopConfig = require(rs.shopConfig)
local network = require(rs.network)

-- Wait for the shop UI to load (legacy UI - may not exist if using React)
local newUIToScript = playerGui:WaitForChild("NewUIToScript", 10)
if not newUIToScript then
	return -- React UI is being used, this legacy script is not needed
end
local shopFrame = newUIToScript:WaitForChild("ShopFrame", 10)
if not shopFrame then
	return
end
local scrollingFrame = shopFrame:WaitForChild("ScrollingFrame")

-- Wait for shop item frames to load (prevents "background only" bug)
scrollingFrame:WaitForChild("V1", 10)
scrollingFrame:WaitForChild("V2", 10)
scrollingFrame:WaitForChild("V3", 10)
scrollingFrame:WaitForChild("V4", 10)
scrollingFrame:WaitForChild("V5", 10)

-- Track connected buttons to avoid duplicate connections
local connectedButtons = {}

-- ═══════════════════════════════════════════════════════════════
-- GUI PATH MAPPING
-- Maps shopConfig item IDs to their GUI elements
-- ═══════════════════════════════════════════════════════════════

local guiMapping = {
	-- V1: VIP Pass
	vip = { frame = "V1", buyPath = "Buy", pricePath = "Buy.Price" },

	-- V2: Karts (Left = BRAINROT, Right = SUPER Glitch)
	brainrot = { frame = "V2.Left", buyPath = "Buy", pricePath = "Buy.Price" },
	glitch = { frame = "V2.Right", buyPath = "Buy", pricePath = "Buy.Price" },

	-- V3: Game Passes (2xCash, 2xWins, Nitro)
	double_cash = { frame = "V3.2xCash", buyPath = "Buy", pricePath = "Buy.Price" },
	double_wins = { frame = "V3.2xWins", buyPath = "Buy", pricePath = "Buy.Price" },
	nitro = { frame = "V3.Nitro", buyPath = "Buy", pricePath = "Buy.Price" },

	-- V4: Cash Packs (Tier1=$1k, Tier2=$2.5k, Tier3=$5k)
	cash_1000 = { frame = "V4.Tier1", buyPath = "Buy", pricePath = "Buy.Price", cashPath = "Cash" },
	cash_2500 = { frame = "V4.Tier2", buyPath = "Buy", pricePath = "Buy.Price", cashPath = "Cash" },
	cash_5000 = { frame = "V4.Tier3", buyPath = "Buy", pricePath = "Buy.Price", cashPath = "Cash" },

	-- V5: Cash Packs (Tier4=$15k, Tier5=$30k)
	cash_15000 = { frame = "V5.Tier4", buyPath = "Buy", pricePath = "Buy.Price", cashPath = "Cash" },
	cash_30000 = { frame = "V5.Tier5", buyPath = "Buy", pricePath = "Buy.Price", cashPath = "Cash" },
}

-- ═══════════════════════════════════════════════════════════════
-- HELPER FUNCTIONS
-- ═══════════════════════════════════════════════════════════════

-- Navigate to a GUI element using dot-separated path
local function getGuiElement(parent: Instance, path: string): Instance?
	local current = parent
	for part in path:gmatch("[^.]+") do
		current = current:FindFirstChild(part)
		if not current then
			return nil
		end
	end
	return current
end

-- Get the main frame for an item
local function getItemFrame(mapping): Instance?
	if mapping.frame then
		return getGuiElement(scrollingFrame, mapping.frame)
	end
	return nil
end

-- Check if player owns a gamepass (with caching to avoid API spam)
local gamepassCache = {}
local function ownsGamepass(passId: number): boolean
	if passId == 0 then return false end

	if gamepassCache[passId] ~= nil then
		return gamepassCache[passId]
	end

	local success, owns = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
	end)

	if success then
		gamepassCache[passId] = owns
		return owns
	end
	return false
end

-- Check if an item is owned by the player
local function isItemOwned(item): boolean
	-- Check gamepass ownership via MarketplaceService
	if item.productType == "gamepass" and item.productId > 0 then
		if ownsGamepass(item.productId) then
			return true
		end
	end

	-- Check kart ownership via player attributes
	if item.rewards.type == "kart" then
		local kartId = item.rewards.value
		if player:GetAttribute("unlocked_karts_" .. kartId) == true then
			return true
		end
	end

	-- Check pass ownership via player attributes
	if item.rewards.type == "pass" then
		local passName = item.rewards.value
		if player:GetAttribute("gamepasses_" .. passName) == true then
			return true
		end
	end

	-- Check multiplier ownership
	if item.rewards.type == "multiplier" then
		local stat = item.rewards.value.stat
		if player:GetAttribute("multiplier_" .. stat) then
			return true
		end
	end

	return false
end

-- Play button click sound
local function playClickSound()
	local sound = SoundService:FindFirstChild("buttonclick")
	if sound then
		SoundService:PlayLocalSound(sound)
	end
end

-- Open the VehicleSelection panel (closes shop automatically via Panels.closeAll())
local function openKartSelectMenu()
	-- Fire the signal - menuApp will handle closing shop and opening VehicleSelection
	network.client.openVehicleSelection:Fire()
end

-- Prompt a purchase based on product type
local function promptPurchase(item)
	if item.productId == 0 then
		warn("[Shop] Product ID not set for: " .. item.id .. " - coming soon!")
		return false
	end

	playClickSound()

	if item.productType == "gamepass" then
		MarketplaceService:PromptGamePassPurchase(player, item.productId)
	else
		MarketplaceService:PromptProductPurchase(player, item.productId)
	end

	return true
end

-- ═══════════════════════════════════════════════════════════════
-- SETUP FUNCTIONS
-- ═══════════════════════════════════════════════════════════════

local function setupShopItem(itemId: string, mapping)
	local item = shopConfig.getItem(itemId)
	if not item then
		return
	end

	-- Get the frame for this item
	local frame = getItemFrame(mapping)
	if not frame then return end

	-- Get the Buy button
	local buyButton = getGuiElement(frame, mapping.buyPath)
	if not buyButton or not buyButton:IsA("GuiButton") then
		return
	end

	-- Get the Price label
	local priceLabel = getGuiElement(frame, mapping.pricePath)

	-- Update cash amount display (for cash packs)
	if mapping.cashPath then
		local cashLabel = getGuiElement(frame, mapping.cashPath)
		if cashLabel and cashLabel:IsA("TextLabel") then
			cashLabel.Text = item.displayName
		end
	end

	-- Determine the state of this item
	local isOwned = isItemOwned(item)
	local isMissingProduct = (item.productId == 0)

	-- Update price label and button state
	if priceLabel and priceLabel:IsA("TextLabel") then
		if isOwned then
			-- Item is owned
			priceLabel.Text = "OWNED"
			priceLabel.TextColor3 = Color3.fromRGB(100, 255, 100)  -- Green
			-- Keep button active for karts so player can click to open kart select
			buyButton.Active = (item.rewards.type == "kart")
		elseif isMissingProduct then
			-- Product ID not set yet (placeholder)
			priceLabel.Text = "SOON"
			priceLabel.TextColor3 = Color3.fromRGB(255, 200, 100)  -- Orange
			buyButton.Active = false
		else
			-- Available for purchase
			priceLabel.Text = tostring(item.price)
			priceLabel.TextColor3 = Color3.fromRGB(255, 255, 255)  -- White
			buyButton.Active = true
		end
	end

	-- Connect buy button (only once)
	if not connectedButtons[buyButton] then
		connectedButtons[buyButton] = true
		buyButton.MouseButton1Click:Connect(function()
			playClickSound()

			-- If it's a kart and already owned, open kart select menu
			if item.rewards.type == "kart" then
				if isItemOwned(item) then
					openKartSelectMenu()
					return
				end
			end

			-- Otherwise try to purchase
			if not isItemOwned(item) then
				promptPurchase(item)
			end
		end)
	end
end

local function setupAllItems()
	for itemId, mapping in pairs(guiMapping) do
		setupShopItem(itemId, mapping)
	end
end

-- ═══════════════════════════════════════════════════════════════
-- PURCHASE HANDLERS
-- ═══════════════════════════════════════════════════════════════

-- Refresh shop when a gamepass purchase completes
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(_, passId, wasPurchased)
	if wasPurchased then
		-- Clear cache for this pass
		gamepassCache[passId] = true
		-- Refresh after a short delay to allow server to process
		task.wait(0.5)
		setupAllItems()

		-- Check if this was a kart purchase - if so, open kart select
		local item = shopConfig.getByProductId(passId)
		if item and item.rewards.type == "kart" then
			task.wait(0.3)
			openKartSelectMenu()
		end
	end
end)

-- Refresh shop when a dev product purchase completes
MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, productId, wasPurchased)
	if wasPurchased then
		-- Dev products don't need UI refresh, but could add effects here
	end
end)

-- Refresh when player attributes change (kart unlocks, pass ownership)
player.AttributeChanged:Connect(function(attributeName)
	if attributeName:match("^unlocked_karts_") or
	   attributeName:match("^gamepasses_") or
	   attributeName:match("^multiplier_") then
		if shopFrame.Visible then
			setupAllItems()
		end
	end
end)

-- Setup when shop becomes visible
shopFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if shopFrame.Visible then
		setupAllItems()
	end
end)

-- ═══════════════════════════════════════════════════════════════
-- INITIALIZATION
-- ═══════════════════════════════════════════════════════════════

-- Initial setup
setupAllItems()
