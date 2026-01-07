local TweenService = game:GetService("TweenService")

local UIEffects = {}

function UIEffects.ApplyButtonHoverScaling(button: GuiButton, expandScale: number?)
	expandScale = expandScale or 0.05  -- how much the button grows

	-- Ensure scaling is centered
	if button.AnchorPoint == Vector2.new(0,0) then
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.new(
			button.Position.X.Scale,
			button.Position.X.Offset + (button.Size.X.Offset/2),
			button.Position.Y.Scale,
			button.Position.Y.Offset + (button.Size.Y.Offset/2)
		)
	end

	local originalSize = button.Size
	local hoverSize = originalSize + UDim2.fromScale(expandScale, expandScale)

	local hoverTween = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local clickTween = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	button.MouseEnter:Connect(function()
		TweenService:Create(button, hoverTween, {Size = hoverSize}):Play()
	end)

	button.MouseLeave:Connect(function()
		TweenService:Create(button, hoverTween, {Size = originalSize}):Play()
	end)

	button.MouseButton1Down:Connect(function()
		TweenService:Create(button, clickTween, {Size = originalSize}):Play()
	end)

	button.MouseButton1Up:Connect(function()
		local mouse = game.Players.LocalPlayer:GetMouse()
		local x, y = mouse.X, mouse.Y
		local pos, size = button.AbsolutePosition, button.AbsoluteSize

		local hovering = (x >= pos.X and x <= pos.X + size.X and y >= pos.Y and y <= pos.Y + size.Y)

		TweenService:Create(button, hoverTween, {Size = hovering and hoverSize or originalSize}):Play()
	end)
end

return UIEffects