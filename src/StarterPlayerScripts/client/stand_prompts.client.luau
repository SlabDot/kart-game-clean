--[[
	stand_prompts.client.luau

	Handles prompt spaces in Workspace > Stands > <StandName> > Promptspace
	When player enters a Promptspace, opens the shop UI
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local rs = game:GetService("ReplicatedStorage").shared
local net = require(rs.network)

local player = Players.LocalPlayer

-- Debounce per stand to prevent spam (1 minute cooldown per stand)
local debounces = {}
local DEBOUNCE_TIME = 60

-- Wait for Stands folder
local standsFolder = Workspace:WaitForChild("Stands", 10)
if not standsFolder then
	warn("[StandPrompts] No Stands folder found in Workspace!")
	return
end

-- Function to setup touch detection for a Promptspace
local function setupPromptSpace(stand: Instance, promptPart: BasePart)
	local standName = stand.Name

	promptPart.Touched:Connect(function(hit)
		if debounces[standName] then return end

		-- Check if it's the local player
		local character = player.Character
		if not character then return end

		-- Check if the hit part belongs to the player's character
		if not hit:IsDescendantOf(character) then return end

		debounces[standName] = true

		-- Check if this is the Police Kart stand - open group menu instead
		if standName:lower():find("police") then
			net.client.openGroupModal:Fire()
		else
			-- Open the shop
			net.client.openShop:Fire()
		end

		task.delay(DEBOUNCE_TIME, function()
			debounces[standName] = false
		end)
	end)
end

-- Setup a stand
local function setupStand(stand: Instance)
	-- Try exact match first
	local promptSpace = stand:FindFirstChild("Promptspace")

	-- If not found, search case-insensitive
	if not promptSpace then
		for _, child in ipairs(stand:GetDescendants()) do
			if child.Name:lower() == "promptspace" then
				promptSpace = child
				break
			end
		end
	end

	if promptSpace then
		if promptSpace:IsA("BasePart") then
			setupPromptSpace(stand, promptSpace)
		end
	end
end

-- Scan all stands
for _, stand in ipairs(standsFolder:GetChildren()) do
	setupStand(stand)
end

-- Watch for new stands being added
standsFolder.ChildAdded:Connect(function(stand)
	task.wait() -- Wait a frame
	setupStand(stand)
end)

-- Also watch for descendants (in case Promptspace is added later)
standsFolder.DescendantAdded:Connect(function(desc)
	if desc.Name:lower() == "promptspace" and desc:IsA("BasePart") then
		local stand = desc.Parent
		if stand and stand.Parent == standsFolder then
			setupPromptSpace(stand, desc)
		end
	end
end)
