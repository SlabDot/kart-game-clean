--[[
	vip_chat.client.luau

	Adds chat tags for special players:
	- [ADMIN] in red for admins
	- [VIP] in gold for VIP gamepass owners
]]

local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local globals = require(ReplicatedStorage.shared.globals)


-- Check if player is an admin
local function isAdmin(player: Player): boolean
	return table.find(globals.admins, player.UserId) ~= nil
end

-- Set up chat tag callback
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local properties = Instance.new("TextChatMessageProperties")

	-- Check if the message has a text source (player)
	if message.TextSource then
		local player = Players:GetPlayerByUserId(message.TextSource.UserId)
		if player then
			local prefix = message.PrefixText

			-- Add [ADMIN] tag (red)
			if isAdmin(player) then
				prefix = '<font color="#FF4444">[ADMIN]</font> ' .. prefix
			end

			-- Add [VIP] tag (gold)
			if player:GetAttribute("gamepasses_vip") == true then
				prefix = '<font color="#FFD700">[VIP]</font> ' .. prefix
			end

			properties.PrefixText = prefix
		end
	end

	return properties
end
