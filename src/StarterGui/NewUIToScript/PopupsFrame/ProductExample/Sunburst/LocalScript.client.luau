local TweenService = game:GetService("TweenService")

local tweenInfo1 = TweenInfo.new(
	15,
	Enum.EasingStyle.Linear,
	Enum.EasingDirection.Out,
	-1,
	false,
	0
)

local Tween1 = TweenService:Create(script.Parent, tweenInfo1, {Rotation = 360}):Play()