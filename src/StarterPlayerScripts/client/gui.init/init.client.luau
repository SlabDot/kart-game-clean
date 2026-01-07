local Players = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared
local React = require(rs.dependencies.ReactLua.React)
local ReactRoblox = require(rs.dependencies.ReactLua.ReactRoblox)

local player = Players.LocalPlayer

local handle = Instance.new('ScreenGui', player.PlayerGui)
do
	handle.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	handle.ResetOnSpawn = false
	handle.Name = 'app'
	handle.IgnoreGuiInset = true
	handle.DisplayOrder = 1 -- Base layer for React UI
end

local root = ReactRoblox.createRoot(handle)

-- Wrap app require in pcall to catch module errors
local appSuccess, app = pcall(function()
	return require('./gui.init/gui/app')
end)

if not appSuccess then
	warn("[React UI] Failed to load app module:")
	warn(app) -- app contains the error message

	-- Show error on screen
	local errorLabel = Instance.new("TextLabel")
	errorLabel.Size = UDim2.new(1, 0, 0, 100)
	errorLabel.Position = UDim2.new(0, 0, 0.5, -50)
	errorLabel.BackgroundColor3 = Color3.new(0.5, 0, 0)
	errorLabel.TextColor3 = Color3.new(1, 1, 1)
	errorLabel.Text = "[React Error] " .. tostring(app)
	errorLabel.TextWrapped = true
	errorLabel.Font = Enum.Font.Code
	errorLabel.TextSize = 14
	errorLabel.Parent = handle
	return
end

-- Wrap render in pcall to catch render errors
local renderSuccess, renderError = pcall(function()
	root:render(React.createElement(app, {}, {}))
end)

if not renderSuccess then
	warn("[React UI] Failed to render app:")
	warn(renderError)

	-- Show error on screen
	local errorLabel = Instance.new("TextLabel")
	errorLabel.Size = UDim2.new(1, 0, 0, 100)
	errorLabel.Position = UDim2.new(0, 0, 0.5, -50)
	errorLabel.BackgroundColor3 = Color3.new(0.5, 0, 0)
	errorLabel.TextColor3 = Color3.new(1, 1, 1)
	errorLabel.Text = "[React Render Error] " .. tostring(renderError)
	errorLabel.TextWrapped = true
	errorLabel.Font = Enum.Font.Code
	errorLabel.TextSize = 14
	errorLabel.Parent = handle
	return
end

print("[React UI] App loaded successfully")

-- Unmount React root when player leaves (prevents shutdown deadline errors)
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		root:unmount()
	end
end)
