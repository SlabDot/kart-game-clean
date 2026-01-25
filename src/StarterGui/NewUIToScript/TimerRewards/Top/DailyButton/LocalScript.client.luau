local UIEffects = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("UIEffects"))
UIEffects.ApplyButtonHoverScaling(script.Parent)

script.Parent.Activated:Connect(function()
	local SoundService = game:GetService("SoundService")
	local s = SoundService:WaitForChild("buttonclick")
	if s then SoundService:PlayLocalSound(s) end
	script.Parent.Parent.Parent.Visible = false
	script.Parent.Parent.Parent.Parent:WaitForChild("DailyRewards").Visible = true
end)