--[[
	rewards.client.luau

	Populates the Rewards UI with reward karts
	- Row 1: 2 common, 1 rare
	- Row 2: 1 rare, 2 legendary
	- Row 3: 1 epic
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local rs = ReplicatedStorage:WaitForChild("shared")
local karts = require(rs.karts)
local img = require(rs.img)
local network = require(rs.network)

-- Wait for UI to load (legacy UI - may not exist if using React)
local newUIToScript = playerGui:WaitForChild("NewUIToScript", 10)
if not newUIToScript then return end -- React UI is being used
local vehicleSelection = newUIToScript:WaitForChild("VehicleSelection", 10)
if not vehicleSelection then return end
local scrollingFrame = vehicleSelection:WaitForChild("ScrollingFrame")

-- Helper to open DailyRewards panel (fires signal to React menu system)
local function openDailyRewards()
	network.client.openDailyRewards:Fire()
end

local rewards = scrollingFrame:FindFirstChild("Rewards")
if not rewards then
	warn("[Rewards] Rewards not found in ScrollingFrame! Children: ")
	for _, child in scrollingFrame:GetChildren() do
		warn("  - " .. child.Name)
	end
	return
end

local main = rewards:FindFirstChild("Main")
if not main then
	warn("[Rewards] Main not found in Rewards!")
	return
end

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
		warn("[Rewards] Template not found for rarity: " .. rarity)
	end
end

-- Get rows
local row1 = main:FindFirstChild("1")
local row2 = main:FindFirstChild("2")
local row3 = main:FindFirstChild("3")

-- Helper: fix UITextSizeConstraint issues (MaxFontSize must be >= MinFontSize)
local function fixTextSizeConstraints(instance: Instance)
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("UITextSizeConstraint") then
			if descendant.MaxFontSize < descendant.MinFontSize then
				descendant.MaxFontSize = descendant.MinFontSize
			end
		end
	end
end

-- Helper: get template by rarity and clone with fixes
local function cloneTemplate(rarity: string): Instance
	local template = templates[rarity]
	if not template then
		warn("[Rewards] No template for rarity '" .. rarity .. "', falling back to common")
		template = templates.common
	end
	local clone = template:Clone()
	fixTextSizeConstraints(clone)
	return clone
end

-- Reward karts in order (7 total) with images and rarities
local rewardKarts = {
	-- Row 1
	{ id = "offroad", image = "rbxassetid://130814003760549", rewardType = "playtime", rarity = "common" },
	{ id = "Aqua", image = "rbxassetid://70409968444247", rewardType = "playtime", rarity = "epic" },
	{ id = "offRoad", image = "rbxassetid://110351804241564", day = 2, rarity = "rare" },
	-- Row 2
	{ id = "Airplane", image = "rbxassetid://106536642909793", day = 7, rarity = "legendary" },
	{ id = "lambo", image = "rbxassetid://131147412180810", rewardType = "wins", wins = 10, rarity = "legendary" },
	{ id = "cyber", image = "rbxassetid://127035113912289", rewardType = "wins", wins = 15, rarity = "legendary" },
	-- Row 3
	{ id = "police", image = "rbxassetid://87506485659090", rewardType = "group", rarity = "epic" },
}

-- Helper: setup vehicle holder UI
local function setupRewardHolder(holder: Instance, rewardData, dayNumber: number)
	local frame = holder:FindFirstChild("Frame")
	if not frame then return end

	local kartInfo = karts[rewardData.id]

	-- Set cart image (use reward image, not kart placeholder)
	local cartImage = frame:FindFirstChild("CartImage")
	if cartImage then
		cartImage.Image = rewardData.image
	end

	-- Find labels (by position)
	local nameLabel = nil
	local infoLabel = nil
	for _, child in frame:GetChildren() do
		if child:IsA("TextLabel") then
			local posY = child.Position.Y.Scale
			if posY < 0.2 then
				nameLabel = child
			elseif posY > 0.7 then
				infoLabel = child
			end
		end
	end

	-- Set name
	if nameLabel and kartInfo then
		nameLabel.Text = kartInfo.name or rewardData.id
	end

	-- Set info (reward type or claim status)
	if infoLabel then
		local isOwned = player:GetAttribute("unlocked_karts_" .. rewardData.id)
		if isOwned then
			infoLabel.Text = "CLAIMED"
		elseif rewardData.rewardType == "playtime" then
			infoLabel.Text = "Playtime"
		elseif rewardData.rewardType == "wins" then
			infoLabel.Text = rewardData.wins .. " Win" .. (rewardData.wins > 1 and "s" or "")
		elseif rewardData.rewardType == "group" then
			infoLabel.Text = "Join Group"
		elseif rewardData.day then
			infoLabel.Text = "Day " .. rewardData.day
		else
			infoLabel.Text = "Day " .. dayNumber
		end
	end
end

-- Populate a row with reward karts
local function populateRow(row: Instance, rewardsData, startDay: number)
	if not row then
		warn("[Rewards] Row not found!")
		return
	end

	-- Clear existing children (except UIListLayout, UIPadding, etc.)
	for _, child in row:GetChildren() do
		if child:IsA("TextButton") or child:IsA("ImageButton") or child.Name:match("Vehicle") or child.Name:match("Holder") then
			child:Destroy()
		end
	end

	-- Create new holders from rarity templates
	for i, rewardData in ipairs(rewardsData) do
		local holder = cloneTemplate(rewardData.rarity or "common")
		holder.Name = "RewardHolder_" .. rewardData.id

		setupRewardHolder(holder, rewardData, startDay + i - 1)

		-- Add click handler
		local kartId = rewardData.id
		holder.MouseButton1Click:Connect(function()
			local isOwned = player:GetAttribute("unlocked_karts_" .. kartId)
			if isOwned then
				-- Spawn the kart
				network.pick_kart:FireServer(kartId)
				network.spawn_car:FireServer()
				vehicleSelection.Visible = false
			else
				-- Open DailyRewards menu
				openDailyRewards()
			end
		end)

		holder.Parent = row
	end
end

local function populateRewards()
	-- Row 1: Days 1-3 (2 common, 1 rare)
	populateRow(row1, {rewardKarts[1], rewardKarts[2], rewardKarts[3]}, 1)

	-- Row 2: Days 4-6 (1 rare, 2 legendary)
	populateRow(row2, {rewardKarts[4], rewardKarts[5], rewardKarts[6]}, 4)

	-- Row 3: Day 7 (1 epic)
	populateRow(row3, {rewardKarts[7]}, 7)

	print("[Rewards] Populated 7 reward karts")
end

-- Populate when VehicleSelection becomes visible
vehicleSelection:GetPropertyChangedSignal("Visible"):Connect(function()
	if vehicleSelection.Visible then
		populateRewards()
	end
end)

-- Repopulate when karts are unlocked
player.AttributeChanged:Connect(function(attributeName)
	if not vehicleSelection.Visible then return end

	if attributeName:match("^unlocked_karts_") then
		populateRewards()
	end
end)

-- Initial population if already visible
if vehicleSelection.Visible then
	populateRewards()
end
