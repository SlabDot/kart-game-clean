--!strict
-- VIP Door System (Client)
-- Non-VIP players get a purchase prompt, VIP players can pass through (local collision off)

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local VIP_GAMEPASS_ID = 1688473853

print("[VIPDoors] Client script starting...")

-- Debounce for purchase prompts
local lastPromptTime = 0
local PROMPT_COOLDOWN = 3

local function isVIP(): boolean
	local vipStatus = player:GetAttribute("gamepasses_vip")
	print("[VIPDoors] isVIP check - gamepasses_vip =", vipStatus)
	return vipStatus == true
end

local function promptVIPPurchase()
	local now = tick()
	if (now - lastPromptTime) < PROMPT_COOLDOWN then
		print("[VIPDoors] Prompt on cooldown")
		return
	end
	lastPromptTime = now
	print("[VIPDoors] Prompting VIP purchase")
	MarketplaceService:PromptGamePassPurchase(player, VIP_GAMEPASS_ID)
end

-- Disable collision on a door locally
local function setDoorCollision(door: BasePart, canCollide: boolean)
	door.CanCollide = canCollide
	print("[VIPDoors] Set", door:GetFullName(), "CanCollide =", canCollide)
end

-- Set up a VIP door
local function setupVIPDoor(door: BasePart)
	print("[VIPDoors] Setting up door:", door:GetFullName())

	-- If VIP, disable collision locally
	if isVIP() then
		setDoorCollision(door, false)
	end

	-- Touch event for non-VIP to prompt purchase
	door.Touched:Connect(function(hit)
		if not hit:IsDescendantOf(player.Character) then return end

		print("[VIPDoors] Player touched door")

		if not isVIP() then
			promptVIPPurchase()
		end
	end)
end

-- Update all doors when VIP status changes
local function updateAllDoors()
	local vipFolder = workspace:FindFirstChild("VIP")
	if not vipFolder then return end

	local vip = isVIP()
	for _, child in vipFolder:GetDescendants() do
		if child:IsA("BasePart") and (child.Name:find("Door") or child.Name:find("Vip") or child.Name:find("Unlock")) then
			setDoorCollision(child, not vip)
		end
	end
end

-- Find and set up all VIP doors
local function initializeVIPDoors()
	print("[VIPDoors] Initializing...")

	local vipFolder = workspace:FindFirstChild("VIP")
	if not vipFolder then
		warn("[VIPDoors] No VIP folder found in Workspace!")
		-- List workspace children for debugging
		for _, child in workspace:GetChildren() do
			print("  -", child.Name)
		end
		return
	end

	print("[VIPDoors] Found VIP folder, contents:")
	for _, child in vipFolder:GetDescendants() do
		print("  -", child.Name, child.ClassName)
	end

	-- Set up all doors
	local doorCount = 0
	for _, child in vipFolder:GetDescendants() do
		if child:IsA("BasePart") and (child.Name:find("Door") or child.Name:find("Vip") or child.Name:find("Unlock")) then
			setupVIPDoor(child)
			doorCount += 1
		end
	end

	print("[VIPDoors] Set up", doorCount, "doors")

	-- Watch for new doors
	vipFolder.DescendantAdded:Connect(function(child)
		if child:IsA("BasePart") and (child.Name:find("Door") or child.Name:find("Vip") or child.Name:find("Unlock")) then
			setupVIPDoor(child)
		end
	end)
end

-- Watch for VIP status changes (if they buy while playing)
player:GetAttributeChangedSignal("gamepasses_vip"):Connect(function()
	print("[VIPDoors] VIP status changed to:", player:GetAttribute("gamepasses_vip"))
	updateAllDoors()
end)

-- Initialize
initializeVIPDoors()

-- Update doors once data is fully loaded
if player:GetAttribute("data_loaded") then
	updateAllDoors()
else
	player:GetAttributeChangedSignal("data_loaded"):Once(function()
		print("[VIPDoors] Data loaded, updating doors...")
		updateAllDoors()
	end)
end

print("[VIPDoors] Client script initialized")
