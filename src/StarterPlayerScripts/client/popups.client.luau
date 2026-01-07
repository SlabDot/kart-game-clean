local Players = game:GetService("Players")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local container = pg:WaitForChild("NewUIToScript", 10)
if not container then return end -- React UI is being used
local popupsFrame = container:WaitForChild("PopupsFrame", 10)
if not popupsFrame then return end

-- Position between Roblox exit button (top-left) and left sidebar buttons
popupsFrame.Position = UDim2.fromScale(0.01, 0.12)
popupsFrame.AnchorPoint = Vector2.new(0, 0)
