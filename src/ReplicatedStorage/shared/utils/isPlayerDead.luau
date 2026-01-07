local function verifyIsDead(player: Player)
	local char = player.Character
	if not char or not char.Parent then return true end

	local hum = char:FindFirstChildOfClass('Humanoid')
	if not hum then return true end

	return hum:GetState() == Enum.HumanoidStateType.Dead or hum.Health <= 0
end

return verifyIsDead
