--[[
	LeaderstatsService.luau

	Handles leaderstats creation and management.
	Separated for easier modification and debugging.
]]

local Players = game:GetService("Players")

local LeaderstatsService = {}

-- Store references to player values for external access
local playerValues: {[Player]: {
	stage: IntValue,
	wins: IntValue,
	cash: IntValue,
}} = {}

-- Store connections for cleanup
local playerConnections: {[Player]: {RBXScriptConnection}} = {}

export type LeaderstatsData = {
	stage: number,
	wins: number,
	cash: number,
	totalTime: number,
}

--[[
	Creates leaderstats folder and values for a player.
	Returns the IntValue references for syncing.
]]
function LeaderstatsService.create(player: Player, data: LeaderstatsData): ()
	-- Create folder
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"

	-- Create values
	local stageValue = Instance.new("IntValue")
	stageValue.Name = "Stage"
	stageValue.Value = data.stage or 0
	stageValue.Parent = leaderstats

	local winsValue = Instance.new("IntValue")
	winsValue.Name = "Wins"
	winsValue.Value = data.wins or 0
	winsValue.Parent = leaderstats

	local cashValue = Instance.new("IntValue")
	cashValue.Name = "Cash"
	cashValue.Value = data.cash or 0
	cashValue.Parent = leaderstats

	-- Parent to player (do this last so all values exist when leaderstats appears)
	leaderstats.Parent = player

	-- Store references (time is tracked in profile but not displayed)
	playerValues[player] = {
		stage = stageValue,
		wins = winsValue,
		cash = cashValue,
	}
end

--[[
	Sets up Changed connections to sync leaderstats back to profile data.
	Takes callback functions for each value change.
]]
function LeaderstatsService.setupSync(
	player: Player,
	onStageChanged: ((number) -> ())?,
	onCashChanged: ((number) -> ())?,
	onWinsChanged: ((number) -> ())?
): ()
	local values = playerValues[player]
	if not values then
		warn("[LeaderstatsService] Cannot setup sync - no values for", player.Name)
		return
	end

	playerConnections[player] = playerConnections[player] or {}

	if onStageChanged then
		table.insert(playerConnections[player], values.stage.Changed:Connect(function(newVal)
			onStageChanged(newVal)
		end))
	end

	if onCashChanged then
		table.insert(playerConnections[player], values.cash.Changed:Connect(function(newVal)
			onCashChanged(newVal)
		end))
	end

	if onWinsChanged then
		table.insert(playerConnections[player], values.wins.Changed:Connect(function(newVal)
			onWinsChanged(newVal)
		end))
	end
end

--[[
	Gets the IntValue references for a player.
]]
function LeaderstatsService.getValues(player: Player)
	return playerValues[player]
end

--[[
	Updates a specific stat value.
	Also sets the player attribute (single source of truth).
]]
function LeaderstatsService.setStage(player: Player, value: number)
	-- Set attribute first (source of truth)
	player:SetAttribute("stage", value)

	-- Update leaderboard display
	local values = playerValues[player]
	if values and values.stage then
		values.stage.Value = value
	end
end

function LeaderstatsService.setCash(player: Player, value: number)
	-- Set attribute first (source of truth)
	player:SetAttribute("cash", value)

	-- Update leaderboard display
	local values = playerValues[player]
	if values and values.cash then
		values.cash.Value = value
	end
end

function LeaderstatsService.setWins(player: Player, value: number)
	-- Set attribute first (source of truth)
	player:SetAttribute("wins", value)

	-- Update leaderboard display
	local values = playerValues[player]
	if values and values.wins then
		values.wins.Value = value
	end
end

function LeaderstatsService.addCash(player: Player, amount: number)
	local currentCash = player:GetAttribute("cash") or 0
	LeaderstatsService.setCash(player, currentCash + amount)
end

function LeaderstatsService.addWins(player: Player, amount: number)
	local currentWins = player:GetAttribute("wins") or 0
	LeaderstatsService.setWins(player, currentWins + (amount or 1))
end

--[[
	Cleans up connections and references for a player.
]]
function LeaderstatsService.cleanup(player: Player)
	-- Disconnect all connections
	if playerConnections[player] then
		for _, connection in playerConnections[player] do
			if connection.Connected then
				connection:Disconnect()
			end
		end
		playerConnections[player] = nil
	end

	-- Clear value references
	playerValues[player] = nil
end

-- Auto-cleanup on player leave
Players.PlayerRemoving:Connect(function(player)
	LeaderstatsService.cleanup(player)
end)

-- Axis provider lifecycle (required since this is in Providers folder)
function LeaderstatsService:AxisPrepare()
end

function LeaderstatsService:AxisStarted()
end

return LeaderstatsService
