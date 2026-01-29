--[[
	LeaderboardProvider.luau

	Manages global leaderboards using OrderedDataStore
	Updates physical leaderboard displays in workspace.Leaderboards
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("shared")
local globals = require(shared:WaitForChild("globals"))

local Provider = {}

-- OrderedDataStores for each leaderboard
local winsStore = DataStoreService:GetOrderedDataStore("Leaderboard_Wins_v1")
local timeStore = DataStoreService:GetOrderedDataStore("Leaderboard_Time_v1")
local cashStore = DataStoreService:GetOrderedDataStore("Leaderboard_Cash_v1")

-- Configuration
local CONFIG = {
	UPDATE_INTERVAL = 3600,  -- Update leaderboards every 1 hour
	MAX_ENTRIES = 20,       -- Show top 20 players
}

-- Cache for player names (avoid repeated GetNameFromUserIdAsync calls)
local nameCache: {[number]: string} = {}

local function getCachedName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end

	local success, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)

	if success and name then
		nameCache[userId] = name
		return name
	end
	return "Player_" .. userId
end

-- ============================================================================
-- CREATE LEADERBOARD ROW
-- ============================================================================
local function createRow(rank: number, playerName: string, value: number, statType: string): Frame
	local row = Instance.new("Frame")
	row.Name = "Row_" .. rank
	row.Size = UDim2.new(1, 0, 0, 40)
	row.BackgroundTransparency = 0.3
	row.BorderSizePixel = 0

	-- Alternate row colors
	if rank % 2 == 0 then
		row.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	else
		row.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	end

	-- Top 3 special colors
	if rank == 1 then
		row.BackgroundColor3 = Color3.fromRGB(255, 215, 0) -- Gold
		row.BackgroundTransparency = 0.5
	elseif rank == 2 then
		row.BackgroundColor3 = Color3.fromRGB(192, 192, 192) -- Silver
		row.BackgroundTransparency = 0.5
	elseif rank == 3 then
		row.BackgroundColor3 = Color3.fromRGB(205, 127, 50) -- Bronze
		row.BackgroundTransparency = 0.5
	end

	-- Rank label
	local rankLabel = Instance.new("TextLabel")
	rankLabel.Name = "Rank"
	rankLabel.Size = UDim2.new(0.15, 0, 1, 0)
	rankLabel.Position = UDim2.new(0, 0, 0, 0)
	rankLabel.BackgroundTransparency = 1
	rankLabel.Text = "#" .. rank
	rankLabel.TextColor3 = Color3.new(1, 1, 1)
	rankLabel.TextScaled = true
	rankLabel.Font = Enum.Font.GothamBold
	rankLabel.Parent = row

	-- Player name label
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "PlayerName"
	nameLabel.Size = UDim2.new(0.55, 0, 1, 0)
	nameLabel.Position = UDim2.new(0.15, 0, 0, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = playerName
	nameLabel.TextColor3 = Color3.new(1, 1, 1)
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.GothamMedium
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.Parent = row

	-- Value label
	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.Size = UDim2.new(0.3, 0, 1, 0)
	valueLabel.Position = UDim2.new(0.7, 0, 0, 0)
	valueLabel.BackgroundTransparency = 1
	valueLabel.TextColor3 = Color3.new(1, 1, 1)
	valueLabel.TextScaled = true
	valueLabel.Font = Enum.Font.GothamBold
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right

	-- Format value based on stat type
	if statType == "time" then
		-- Convert seconds to hours:minutes format
		local hours = math.floor(value / 3600)
		local minutes = math.floor((value % 3600) / 60)
		valueLabel.Text = string.format("%dh %dm", hours, minutes)
	elseif statType == "cash" then
		-- Format cash with K/M suffix
		if value >= 1000000 then
			valueLabel.Text = string.format("$%.1fM", value / 1000000)
		elseif value >= 1000 then
			valueLabel.Text = string.format("$%.1fK", value / 1000)
		else
			valueLabel.Text = "$" .. value
		end
	else
		valueLabel.Text = tostring(value)
	end

	valueLabel.Parent = row

	-- Add padding
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = row

	return row
end

-- ============================================================================
-- UPDATE LEADERBOARD DISPLAY
-- ============================================================================
local function updateLeaderboardDisplay(leaderboardModel: Model, store: OrderedDataStore, statType: string)
	local display = leaderboardModel:FindFirstChild("Display")
	if not display then
		warn("[LeaderboardProvider] No Display part found in", leaderboardModel.Name)
		return
	end

	local surfaceGui = display:FindFirstChild("SurfaceGui")
	if not surfaceGui then
		warn("[LeaderboardProvider] No SurfaceGui found in Display")
		return
	end

	local holder = surfaceGui:FindFirstChild("Holder")
	if not holder then
		warn("[LeaderboardProvider] No Holder found in SurfaceGui")
		return
	end

	local scrollingFrame = holder:FindFirstChild("ScrollingFrame")
	if not scrollingFrame then
		warn("[LeaderboardProvider] No ScrollingFrame found in Holder")
		return
	end

	-- Clear existing entries
	for _, child in scrollingFrame:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	-- Get data from OrderedDataStore
	local success, pages = pcall(function()
		return store:GetSortedAsync(false, CONFIG.MAX_ENTRIES)
	end)

	if not success then
		warn("[LeaderboardProvider] Failed to get data for " .. statType .. ":", pages)
		return
	end

	if not pages then
		warn("[LeaderboardProvider] No pages returned for " .. statType)
		return
	end

	local data = pages:GetCurrentPage()

	local rank = 0

	for _, entry in ipairs(data) do
		rank += 1
		local userId = entry.key
		local value = entry.value

		-- Get player name (cached)
		local playerName = getCachedName(tonumber(userId))

		-- Create and add row
		local row = createRow(rank, playerName, value, statType)
		row.LayoutOrder = rank
		row.Parent = scrollingFrame
	end

	-- Update canvas size for scrolling
	local listLayout = scrollingFrame:FindFirstChild("UIListLayout")
	if listLayout then
		scrollingFrame.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y)
	end
end

-- ============================================================================
-- SAVE PLAYER DATA TO DATASTORES
-- ============================================================================
-- Cache last saved values to avoid redundant saves
local lastSavedValues: {[number]: {wins: number, cash: number}} = {}

local function savePlayerData(player: Player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		return
	end

	local wins = leaderstats:FindFirstChild("Wins")
	local cash = leaderstats:FindFirstChild("Cash")

	local userId = player.UserId
	local userIdStr = tostring(userId)

	-- Get current values
	local currentWins = wins and wins.Value or 0
	local currentCash = cash and cash.Value or 0

	-- Get last saved values
	local lastSaved = lastSavedValues[userId] or {wins = 0, cash = 0}

	-- Only save if values actually changed
	local winsChanged = currentWins > lastSaved.wins
	local cashChanged = currentCash > lastSaved.cash

	if not winsChanged and not cashChanged then
		return -- Nothing to save
	end

	-- Update cache
	lastSavedValues[userId] = {wins = currentWins, cash = currentCash}

	-- Save in background (non-blocking)
	task.spawn(function()
		-- Save wins (only if changed)
		if winsChanged and currentWins > 0 then
			local success, err = pcall(function()
				winsStore:UpdateAsync(userIdStr, function(oldValue)
					oldValue = oldValue or 0
					return math.max(oldValue, currentWins)
				end)
			end)
			if not success then
				warn("[LeaderboardProvider] Failed to save wins:", err)
			end
		end

		-- Save cash (only if changed)
		if cashChanged and currentCash > 0 then
			local success, err = pcall(function()
				cashStore:UpdateAsync(userIdStr, function(oldValue)
					oldValue = oldValue or 0
					return math.max(oldValue, currentCash)
				end)
			end)
			if not success then
				warn("[LeaderboardProvider] Failed to save cash:", err)
			end
		end
	end)
end

-- ============================================================================
-- UPDATE ALL LEADERBOARDS
-- ============================================================================
local leaderboardsFolder: Folder? = nil
local leaderboardsReady = false

local function waitForLeaderboards(timeout: number?): boolean
	local maxWait = timeout or 30

	if leaderboardsReady and leaderboardsFolder then
		return true
	end

	-- Try to find or wait for the Leaderboards folder
	leaderboardsFolder = workspace:FindFirstChild("Leaderboards")
	if not leaderboardsFolder then
		leaderboardsFolder = workspace:WaitForChild("Leaderboards", maxWait)
	end
       warn("AAAALEADERBOARDS3")
	if not leaderboardsFolder then
		warn("[LeaderboardProvider] Leaderboards folder not found after", maxWait, "seconds")
		return false
	end

	-- Wait for expected child models with timeout
	local expectedModels = {"Wins", "Playtime", "Cash"}
	for _, modelName in expectedModels do
		local model = leaderboardsFolder:FindFirstChild(modelName)
		if not model then
			model = leaderboardsFolder:WaitForChild(modelName, 10)
		end
		if model then
			-- Wait for Display part
			local display = model:FindFirstChild("Display")
			if not display then
				display = model:WaitForChild("Display", 5)
			end
		end
	end

	leaderboardsReady = true
	return true
end

local function updateAllLeaderboards()
	if not leaderboardsReady then
		if not waitForLeaderboards(30) then
			warn("[LeaderboardProvider] Cannot update leaderboards - folder not ready")
			return false
		end
	end

	if not leaderboardsFolder then
		warn("[LeaderboardProvider] No Leaderboards folder found in workspace!")
		return false
	end

	local success = true

	-- Update Wins leaderboard
	local winsModel = leaderboardsFolder:FindFirstChild("Wins")
	if winsModel then
		local ok, err = pcall(function()
			updateLeaderboardDisplay(winsModel, winsStore, "wins")
		end)
		if not ok then
			warn("[LeaderboardProvider] Failed to update Wins:", err)
			success = false
		end
	end

	-- Update Time/Playtime leaderboard
	local timeModel = leaderboardsFolder:FindFirstChild("Playtime")
	if timeModel then
		local ok, err = pcall(function()
			updateLeaderboardDisplay(timeModel, timeStore, "time")
		end)
		if not ok then
			warn("[LeaderboardProvider] Failed to update Playtime:", err)
			success = false
		end
	end

	-- Update Cash leaderboard
	local cashModel = leaderboardsFolder:FindFirstChild("Cash")
	if cashModel then
		local ok, err = pcall(function()
			updateLeaderboardDisplay(cashModel, cashStore, "cash")
		end)
		if not ok then
			warn("[LeaderboardProvider] Failed to update Cash:", err)
			success = false
		end
	end

	return success
end

-- ============================================================================
-- PROVIDER LIFECYCLE
-- ============================================================================
local updateLoopRunning = false

function Provider:AxisPrepare()
	-- Wait for leaderboards folder during prepare phase
	waitForLeaderboards(30)
end

function Provider:AxisStarted()
	-- Initial update with retry logic
	task.spawn(function()
		local maxRetries = 3
		local retryDelay = 5

		for attempt = 1, maxRetries do
			local success = updateAllLeaderboards()
			if success then
				break
			else
				if attempt < maxRetries then
					warn("[LeaderboardProvider] Initial update failed, retrying in", retryDelay, "seconds...")
					task.wait(retryDelay)
					retryDelay = retryDelay * 2 -- Exponential backoff
				else
					warn("[LeaderboardProvider] Initial update failed after", maxRetries, "attempts")
				end
			end
		end
	end)

	-- Periodic leaderboard update with proper loop control
	if not updateLoopRunning then
		updateLoopRunning = true
		task.spawn(function()
			while updateLoopRunning do
				task.wait(CONFIG.UPDATE_INTERVAL)
				local success = updateAllLeaderboards()
				if not success then
					warn("[LeaderboardProvider] Periodic update failed, will retry next interval")
				end
			end
		end)
	end

	-- Save player data to leaderboard when they leave
	Players.PlayerRemoving:Connect(function(player)
		savePlayerData(player)
		-- Clean up cache after a delay (gives time for save to complete)
		task.delay(5, function()
			lastSavedValues[player.UserId] = nil
		end)
	end)
end

-- Cleanup function for graceful shutdown
function Provider:AxisStopping()
	updateLoopRunning = false
end

return Provider
