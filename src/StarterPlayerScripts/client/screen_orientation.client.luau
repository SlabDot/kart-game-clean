-- Lock screen orientation to portrait (vertical) mode on mobile
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeRight
