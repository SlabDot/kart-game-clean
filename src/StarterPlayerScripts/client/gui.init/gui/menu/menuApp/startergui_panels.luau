local Players = game:GetService("Players")

local M = {}

-- Cache the container (or nil if using React UI)
local containerCache = nil
local containerChecked = false

local function getContainer()
	if containerChecked then
		return containerCache
	end
	containerChecked = true
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	containerCache = pg:WaitForChild("NewUIToScript", 10) -- 10 second timeout
	return containerCache
end

function M.closeAll()
	local container = getContainer()
	if not container then return end
	for _, gui in container:GetChildren() do
		if gui:IsA("GuiObject") then
			gui.Visible = false
		end
	end
end

function M.anyVisible()
	local container = getContainer()
	if not container then return false end
	for _, gui in container:GetChildren() do
		if gui:IsA("GuiObject") and gui.Visible then
			return true
		end
	end
	return false
end

function M.show(name: string)
	local container = getContainer()
	if not container then return end
	for _, gui in container:GetChildren() do
		if gui:IsA("GuiObject") then
			gui.Visible = (gui.Name == name)
		end
	end
end

function M.isVisible(name: string): boolean
	local container = getContainer()
	if not container then return false end
	local gui = container:FindFirstChild(name)
	return gui and gui:IsA("GuiObject") and gui.Visible or false
end

return M