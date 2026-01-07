local player = game:GetService('Players').LocalPlayer

local speed_val = Instance.new('NumberValue', player)
speed_val.Name = 'speed'

local char = player.Character
player.CharacterAdded:Connect(function(charnew)
	char = charnew
end)

game:GetService('RunService'):BindToRenderStep(
	'velocityTracking',
	Enum.RenderPriority.Last.Value+1,
	function()
		if not char or not char.Parent then speed_val.Value = 0 return end
		
		local root = char:FindFirstChild('HumanoidRootPart') :: Part
		if not root then speed_val.Value = 0 return end
		
		speed_val.Value = root.AssemblyLinearVelocity.Magnitude
	end
)