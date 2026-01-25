--[[
	vehicle_selection.client.luau

	Populates the VehicleSelection UI with owned, cash, and robux karts
	- Owned section: karts the player owns (can spawn)
	- Cash section: karts purchasable with coins (cashPrice > 0)
	- Paid section: karts purchasable with robux (robuxPrice > 0)
	- Uses different templates based on rarity
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local rs = ReplicatedStorage:WaitForChild("shared")
local network = require(rs.network)
local karts = require(rs.karts)
local img = require(rs.img)
local shopConfig = require(rs.shopConfig)

-- Cash pack product IDs (hardcoded for reliability)
local CASH_PACKS = {
	{ threshold = 1000, productId = 3481202987 },   -- $1,000
	{ threshold = 2500, productId = 3481203184 },   -- $2,500
	{ threshold = 5000, productId = 3481203367 },   -- $5,000
	{ threshold = 15000, productId = 3481203576 },  -- $15,000
	{ threshold = 30000, productId = 3481203729 },  -- $30,000
}

-- Get appropriate cash pack based on how much more cash is needed
local function getCashPackForAmount(needed: number): number
	for _, pack in ipairs(CASH_PACKS) do
		if needed <= pack.threshold then
			return pack.productId
		end
	end
	-- Default to largest pack
	return CASH_PACKS[#CASH_PACKS].productId
end

-- Wait for UI to load (legacy UI - may not exist if using React)
local newUIToScript = playerGui:WaitForChild("NewUIToScript", 10)
if not newUIToScript then return end -- React UI is being used
local vehicleSelection = newUIToScript:WaitForChild("VehicleSelection", 10)
if not vehicleSelection then return end
local scrollingFrame = vehicleSelection:WaitForChild("ScrollingFrame")

-- Helper to open Shop panel (fires signal to React menu system)
local function openShop()
	network.client.openShop:Fire()
end

-- Owned section
local ownedSection = scrollingFrame:WaitForChild("Owned")
local ownedMain = ownedSection:WaitForChild("Main")
local ownedScrollingFrame = ownedMain:WaitForChild("ScrollingFrame")

-- Cash section (rows go inside Main)
local cashSection = scrollingFrame:WaitForChild("Cash")
local cashMain = cashSection:WaitForChild("Main")

-- Paid section (Robux)
local paidSection = scrollingFrame:WaitForChild("Paid")
local paidMain = paidSection:WaitForChild("Main")
local paidContainer = paidMain:FindFirstChild("1") or paidMain:FindFirstChildWhichIsA("Frame")

-- Get templates from ReplicatedStorage.Assets (different rarities)
local assets = ReplicatedStorage:WaitForChild("Assets", 30)

-- Wait for all templates to load
local templates = {
	common = assets:WaitForChild("VehicleHolder", 30),
	rare = assets:WaitForChild("VehicleHolderRare", 30),
	epic = assets:WaitForChild("VehicleHolderEpic", 30),
	legendary = assets:WaitForChild("VehicleHolderLegendary", 30),
	rainbow = assets:WaitForChild("VehicleHolderRainbow", 30),
}

-- Verify templates loaded
for rarity, template in pairs(templates) do
	if not template then
		warn("[VehicleSelection] Template not found for rarity: " .. rarity)
	end
end

local vehicleMenuRowTemplate = assets:WaitForChild("VehicleMenuRow", 30)

if not vehicleMenuRowTemplate then
	warn("[VehicleSelection] VehicleMenuRow template not found in Assets! Rows will not work.")
end

local MAX_VEHICLES_PER_ROW = 3

-- Track created holders/rows for cleanup
local createdOwnedRows: {Instance} = {}
local createdCashRows: {Instance} = {}
local createdPaidHolders: {Instance} = {}

-- Helper: get template by rarity
local function getTemplateByRarity(rarity: string): Instance
	return templates[rarity] or templates.common
end

-- Helper: clear container children
local function clearContainer(container: Instance, trackedList: {Instance})
	if container then
		for _, child in container:GetChildren() do
			if child:IsA("TextButton") or child.Name:match("Vehicle") or child.Name:match("Kart") then
				child:Destroy()
			end
		end
	end

	for _, holder in trackedList do
		if holder and holder.Parent then
			holder:Destroy()
		end
	end
	table.clear(trackedList)
end

-- Helper: setup holder UI (image, name, status)
local function setupHolderUI(holder: Instance, kartInfo, isOwned: boolean, isEquipped: boolean)
	local frame = holder:FindFirstChild("Frame")
	if not frame then return end

	-- Set cart image
	local cartImage = frame:FindFirstChild("CartImage")
	if cartImage then
		cartImage.Image = kartInfo.image or img.kart_placeholder
	end

	-- Find labels by position or name
	local nameLabel = frame:FindFirstChild("Name")
	local optionLabel = frame:FindFirstChild("Option")

	-- Fallback: find by position
	if not nameLabel or not optionLabel then
		for _, child in frame:GetChildren() do
			if child:IsA("TextLabel") and child.Name ~= "CartImage" then
				local posY = child.Position.Y.Scale
				if posY < 0.3 then
					nameLabel = nameLabel or child
				elseif posY > 0.7 then
					optionLabel = optionLabel or child
				end
			end
		end
	end

	-- Set name
	if nameLabel then
		nameLabel.Text = kartInfo.name or kartInfo.id
	end

	-- Set status text
	if optionLabel then
		if isOwned then
			optionLabel.Text = isEquipped and "EQUIPPED" or "SPAWN"
		else
			optionLabel.Text = "BUY"
		end
	end
end

-- Populate Owned section - vehicles directly in scrolling frame (no rows)
local function populateOwnedKarts()
	-- Clear ALL existing holders
	for _, child in ownedScrollingFrame:GetChildren() do
		if child:IsA("TextButton") or child.Name:match("Vehicle") or child.Name:match("Kart") then
			child:Destroy()
		end
	end

	for _, holder in createdOwnedRows do
		if holder and holder.Parent then
			holder:Destroy()
		end
	end
	table.clear(createdOwnedRows)

	local currentKart = player:GetAttribute("current_kart") or "default"

	local count = 0
	for kartId, kartInfo in pairs(karts) do
		local isOwned = player:GetAttribute("unlocked_karts_" .. kartId)
		if not isOwned then continue end

		-- Get template by rarity
		local template = getTemplateByRarity(kartInfo.rarity)
		local holder = template:Clone()
		holder.Name = "Kart_" .. kartId
		-- Full height of scrolling frame, 1/3 width (same as other sections)
		holder.Size = UDim2.new(0.32, 0, 1, 0)

		-- Setup UI with Name and Price
		local frame = holder:FindFirstChild("Frame")
		if frame then
			local cartImage = frame:FindFirstChild("CartImage")
			if cartImage then
				cartImage.Image = kartInfo.image or img.kart_placeholder
			end

			-- Find Name and Price labels
			local nameLabel = frame:FindFirstChild("Name")
			local priceLabel = frame:FindFirstChild("Price") or frame:FindFirstChild("Option")

			-- Fallback: find by position
			if not nameLabel or not priceLabel then
				for _, child in frame:GetChildren() do
					if child:IsA("TextLabel") and child.Name ~= "CartImage" then
						local posY = child.Position.Y.Scale
						if posY < 0.3 then
							nameLabel = nameLabel or child
						elseif posY > 0.7 then
							priceLabel = priceLabel or child
						end
					end
				end
			end

			if nameLabel then
				nameLabel.Text = kartInfo.name or kartId
			end

			if priceLabel then
				priceLabel.Text = "OWNED"
			end
		end

		-- Handle click - spawn kart
		holder.MouseButton1Click:Connect(function()
			network.pick_kart:FireServer(kartId)
			network.spawn_car:FireServer()
			vehicleSelection.Visible = false
			network.client.closeVehicleSelection:Fire()
		end)

		holder.Parent = ownedScrollingFrame
		table.insert(createdOwnedRows, holder)
		count = count + 1
	end
end

-- Populate Cash section (coins) - uses rows with max 3 vehicles each
local function populateCashKarts()
	-- Clear ALL existing rows and holders in cashMain
	for _, child in cashMain:GetChildren() do
		if child:IsA("Frame") or child.Name:match("Row") or child.Name:match("Vehicle") then
			child:Destroy()
		end
	end

	for _, row in createdCashRows do
		if row and row.Parent then
			row:Destroy()
		end
	end
	table.clear(createdCashRows)

	-- Collect all cash karts
	local cashKarts = {}
	for kartId, kartInfo in pairs(karts) do
		if kartInfo.cashPrice and kartInfo.cashPrice > 0 then
			table.insert(cashKarts, {id = kartId, info = kartInfo})
		end
	end

	-- Create rows with up to 3 vehicles each
	local rowIndex = 1
	local vehicleIndex = 0
	local currentRow = nil

	for _, kartData in ipairs(cashKarts) do
		local kartId = kartData.id
		local kartInfo = kartData.info

		-- Create new row if needed
		if vehicleIndex == 0 or vehicleIndex >= MAX_VEHICLES_PER_ROW then
			currentRow = vehicleMenuRowTemplate:Clone()
			currentRow.Name = "Row_" .. rowIndex
			currentRow.Parent = cashMain
			table.insert(createdCashRows, currentRow)
			rowIndex = rowIndex + 1
			vehicleIndex = 0
		end

		local isOwned = player:GetAttribute("unlocked_karts_" .. kartId)

		-- Get template by rarity
		local template = getTemplateByRarity(kartInfo.rarity)
		local holder = template:Clone()
		holder.Name = "CashKart_" .. kartId

		setupHolderUI(holder, kartInfo, isOwned, false)

		local frame = holder:FindFirstChild("Frame")
		if frame then
			-- Handle Buy button
			local buyButton = frame:FindFirstChild("Buy")

			-- Find status label
			local statusLabel = nil
			for _, child in frame:GetChildren() do
				if child:IsA("TextLabel") and child.Position.Y.Scale > 0.7 then
					statusLabel = child
					break
				end
			end

			-- Always show price or OWNED in status label
			if statusLabel then
				if isOwned then
					statusLabel.Text = "OWNED"
				else
					statusLabel.Text = "$" .. kartInfo.cashPrice
				end
				statusLabel.Visible = true
			end

			if buyButton then
				if isOwned then
					buyButton.Visible = false
				else
					buyButton.Visible = true
					local priceLabel = buyButton:FindFirstChild("Price")
					if priceLabel then
						priceLabel.Text = "$" .. tostring(kartInfo.cashPrice)
					end

					buyButton.MouseButton1Click:Connect(function()
						local playerCash = player:GetAttribute("cash") or 0
						if playerCash >= kartInfo.cashPrice then
							network.buy_kart:FireServer(kartId)
							task.wait(0.2)
							populateAll()
						else
							-- Not enough cash - prompt appropriate cash pack purchase
							local needed = kartInfo.cashPrice - playerCash
							local productId = getCashPackForAmount(needed)
							MarketplaceService:PromptProductPurchase(player, productId)
						end
					end)
				end
			end
		end

		-- If owned, clicking spawns (on holder or frame)
		if isOwned then
			local function spawnKart()
				network.pick_kart:FireServer(kartId)
				network.spawn_car:FireServer()
				vehicleSelection.Visible = false
				network.client.closeVehicleSelection:Fire()
			end

			holder.MouseButton1Click:Connect(spawnKart)
			-- Also connect to frame in case it intercepts clicks
			if frame and frame:IsA("GuiButton") then
				frame.MouseButton1Click:Connect(spawnKart)
			end
		else
			-- If not owned and no buy button, clicking tries to buy
			local buyButton2 = frame and frame:FindFirstChild("Buy")
			if not buyButton2 then
				local function tryBuy()
					local playerCash = player:GetAttribute("cash") or 0
					if playerCash >= kartInfo.cashPrice then
						network.buy_kart:FireServer(kartId)
						task.wait(0.2)
						populateAll()
					else
						-- Not enough cash - prompt appropriate cash pack purchase
						local needed = kartInfo.cashPrice - playerCash
						local productId = getCashPackForAmount(needed)
						MarketplaceService:PromptProductPurchase(player, productId)
					end
				end

				holder.MouseButton1Click:Connect(tryBuy)
				if frame and frame:IsA("GuiButton") then
					frame.MouseButton1Click:Connect(tryBuy)
				end
			end
		end

		holder.Parent = currentRow
		vehicleIndex = vehicleIndex + 1
	end
end

-- Paid karts in specific order
local paidKartOrder = { "BrainRot67", "gold_Snow_Mobile", "NewYearRocket" }

-- Populate Paid section (Robux)
local function populatePaidKarts()
	if not paidContainer then
		return
	end

	-- Clear ALL existing children (except layout elements)
	for _, child in paidContainer:GetChildren() do
		if child:IsA("TextButton") or child:IsA("ImageButton") or child.Name:match("Vehicle") or child.Name:match("Holder") or child.Name:match("Kart") then
			child:Destroy()
		end
	end
	table.clear(createdPaidHolders)

	for _, kartId in ipairs(paidKartOrder) do
		local kartInfo = karts[kartId]
		if not kartInfo or kartInfo.robuxPrice <= 0 then continue end

		local isOwned = player:GetAttribute("unlocked_karts_" .. kartId)

		-- Use rarity-based template
		local template = getTemplateByRarity(kartInfo.rarity)
		local holder = template:Clone()
		holder.Name = "PaidKart_" .. kartId
		-- Let the template/UIAspectRatioConstraint handle sizing

		local frame = holder:FindFirstChild("Frame")
		if frame then
			local cartImage = frame:FindFirstChild("CartImage")
			if cartImage then
				cartImage.Image = kartInfo.image or img.kart_placeholder
			end

			-- Find labels
			local nameLabel = nil
			local statusLabel = nil
			for _, child in frame:GetChildren() do
				if child:IsA("TextLabel") and child.Name ~= "CartImage" then
					local posY = child.Position.Y.Scale
					if posY < 0.3 then
						nameLabel = child
					elseif posY > 0.7 then
						statusLabel = child
					end
				end
			end

			if nameLabel then
				nameLabel.Text = kartInfo.name or kartId
			end

			-- Show price or OWNED
			if statusLabel then
				if isOwned then
					statusLabel.Text = "OWNED"
				else
					statusLabel.Text = kartInfo.robuxPrice .. " R$"
				end
				statusLabel.Visible = true
			end
		end

		-- Click handler
		if isOwned then
			-- If owned, spawn the kart
			local function spawnKart()
				network.pick_kart:FireServer(kartId)
				network.spawn_car:FireServer()
				vehicleSelection.Visible = false
				network.client.closeVehicleSelection:Fire()
			end

			holder.MouseButton1Click:Connect(spawnKart)
			if frame and frame:IsA("GuiButton") then
				frame.MouseButton1Click:Connect(spawnKart)
			end
		else
			-- If not owned, open Shop
			holder.MouseButton1Click:Connect(openShop)
			if frame and frame:IsA("GuiButton") then
				frame.MouseButton1Click:Connect(openShop)
			end
		end

		holder.Parent = paidContainer
		table.insert(createdPaidHolders, holder)
	end
end

function populateAll()
	populateOwnedKarts()
	populateCashKarts()
	populatePaidKarts()
end

-- Populate when menu becomes visible
vehicleSelection:GetPropertyChangedSignal("Visible"):Connect(function()
	if vehicleSelection.Visible then
		populateAll()
	end
end)

-- Repopulate when karts are unlocked or cash changes
player.AttributeChanged:Connect(function(attributeName)
	if not vehicleSelection.Visible then return end

	if attributeName:match("^unlocked_karts_") or attributeName == "cash" then
		populateAll()
	end
end)

-- Initial population if already visible
if vehicleSelection.Visible then
	populateAll()
end
