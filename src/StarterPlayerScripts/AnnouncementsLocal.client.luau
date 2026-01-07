local Players = game:GetService('Players')

local announcements = {
	"Like 👍 the game + join the group for a FREE CAR! ",
	"Come back daily for a REWARDS"
}

local player = Players.LocalPlayer
local running = true

-- Stop the loop when player leaves (game closing)
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		running = false
	end
end)

while running do
	task.wait(100) -- time between messages
	if not running then break end
	local message = announcements[math.random(1,#announcements)]
	game.TextChatService.TextChannels.RBXSystem:DisplaySystemMessage("<font color=\"rgb(30, 255, 129)\">"..message.."</font> ")
end