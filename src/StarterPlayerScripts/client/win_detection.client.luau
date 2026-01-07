--[[
	win_detection.client.luau

	Win detection is now handled by the checkpoint system.
	When player reaches the final checkpoint, the server triggers the win automatically.

	This script just resets the client state on world restart.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local rs = ReplicatedStorage:WaitForChild("shared")
local net = require(rs:WaitForChild("network"))

-- Reset any client-side win state on respawn_from_start (world restart)
net.respawn_from_start.OnClientEvent:Connect(function()
	-- Reserved for future use if needed
end)
