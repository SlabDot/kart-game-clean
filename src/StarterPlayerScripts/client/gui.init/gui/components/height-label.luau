local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local rs = game:GetService("ReplicatedStorage").shared
local React = require(rs.dependencies.ReactLua.React)
local worldsConfig = require(rs.worlds)

-- Get base altitude from current world config
local currentWorld = worldsConfig.getCurrentWorld()
local BASE_ALTITUDE = currentWorld and currentWorld.baseAltitude or 0

local function getY()
	local plr = Players.LocalPlayer
	local char = plr and plr.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	-- Subtract base altitude so spawn shows as 0
	return hrp and tonumber(hrp.Position.Y - BASE_ALTITUDE) or nil
end

local function HeightLabel(props)
	local y, setY = React.useState(nil)

	React.useEffect(function()
		local conns = {}
		local acc = 0

		local function update()
			setY(getY())
		end

		-- update ~10x/sec to avoid re-rendering every frame
		table.insert(conns, RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc >= 0.1 then
				acc = 0
				update()
			end
		end))

		-- keep sane when character spawns/despawns
		local plr = Players.LocalPlayer
		table.insert(conns, plr.CharacterAdded:Connect(update))
		table.insert(conns, plr.CharacterRemoving:Connect(update))

		update()

		return function()
			for _, c in ipairs(conns) do
				if c.Connected then c:Disconnect() end
			end
		end
	end, {})

	return React.createElement("TextLabel", {
		Size = props.Size or UDim2.fromOffset(220, 28),
		Position = props.Position or UDim2.new(0.5,0,0.1,0),
		BackgroundTransparency = 1,
		Text = (y and string.format("Height: %.1f", y).. " studs") or "Height: --",
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.5,
		Font = Enum.Font.GothamBold,
		TextSize = 18,
		ZIndex = props.ZIndex or 100,
	})
end

return HeightLabel
