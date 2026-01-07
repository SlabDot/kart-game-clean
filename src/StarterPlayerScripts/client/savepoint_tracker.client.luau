local player = game:GetService('Players').LocalPlayer

-- Create VFX waypoint if it doesn't exist
local vfx = script:FindFirstChild('vfx_waypoint')
if not vfx then
	vfx = Instance.new('Part')
	vfx.Name = 'vfx_waypoint'
	vfx.Size = Vector3.new(2, 0.5, 2)
	vfx.Anchored = true
	vfx.CanCollide = false
	vfx.Material = Enum.Material.Neon
	vfx.Color = Color3.fromRGB(0, 255, 127) -- Green glow
	vfx.Transparency = 0.3
	vfx.Parent = script
end

player:GetAttributeChangedSignal('savepoint'):Connect(function()
	local cf = player:GetAttribute('savepoint') :: CFrame?

	if not cf then vfx.Parent = script return end

	vfx.CFrame = cf
	vfx.Parent = workspace
end)
