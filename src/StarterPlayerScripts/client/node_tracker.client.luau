local audio = require(game:GetService('ReplicatedStorage').shared.audio)

local player = game:GetService('Players').LocalPlayer

local lastnode = 0

player:GetAttributeChangedSignal('node'):Connect(function()
	local node = player:GetAttribute('node') :: number?
	if not node then return end
	
	local prev = lastnode
	lastnode = node
	
	if node <= prev then return end
	
	audio.PlayLocalSoundRandomizePitch(audio.sfx.collect, .05, 1)
end)