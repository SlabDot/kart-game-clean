--[[
	session_time.client.luau

	Tracks session time locally and sends to server every 10 seconds.
	This is more efficient than server-side per-player loops.

	Also listens for server-side time additions (e.g., Skip All purchase)
	and syncs local counter to prevent overwriting.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("shared")
local net = require(shared:WaitForChild("network"))

local SERVER_UPDATE_INTERVAL = 10 -- Send to server every 10 seconds
local sessionTime = 0

-- Listen for external changes to SessionTime (from server purchases like Skip All)
player:GetAttributeChangedSignal("SessionTime"):Connect(function()
	local serverTime = player:GetAttribute("SessionTime") or 0
	-- If server time is significantly higher than our local time,
	-- it means the server added time (e.g., Skip All purchase)
	-- Sync our local counter to match
	if serverTime > sessionTime + 1 then
		sessionTime = serverTime
	end
end)

-- Track time locally
while true do
	task.wait(1)

	-- Get multipliers from player attributes
	local multiplier = 1
	if player:GetAttribute("speed_2x") then multiplier += 2 end
	if player:GetAttribute("speed_5x") then multiplier += 5 end

	sessionTime += multiplier

	-- Update local attribute for UI to observe
	player:SetAttribute("SessionTime", sessionTime)

	-- Send to server less frequently
	if sessionTime % SERVER_UPDATE_INTERVAL == 0 then
		net.game.update_session_time:FireServer(sessionTime)
	end
end
