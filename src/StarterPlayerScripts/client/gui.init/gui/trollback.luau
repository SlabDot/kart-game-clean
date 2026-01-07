--[[
	trollback.luau

	Shows a quick "Troll Back" button when you get trolled.
	Disappears after 5 seconds or when you die.
	Appears AFTER the jumpscare finishes with a smooth spring animation.
]]

local Players = game:GetService("Players")
local rs = game:GetService('ReplicatedStorage').shared

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)

local StyledFrame = require('./components/styled-frame')
local StyledText = require('./components/styled-text')
local useMotion = require('./react-hooks/useMotion')
local audio = require(rs.audio)

local player = Players.LocalPlayer

local TROLL_BACK_DURATION = 5 -- seconds before button disappears
local JUMPSCARE_DURATION = 1.5 -- wait for jumpscare to finish before showing button

local BUTTON_SIZE = UDim2.new(0, 320, 0, 100)

function TrollBackApp()
	-- State: who trolled us (nil = no one, hide button)
	local trollerInfo, setTrollerInfo = React.useState(nil :: {userId: number, name: string}?)
	local timeLeft, setTimeLeft = React.useState(0)
	local visible, setVisible = React.useState(false)

	-- Motion for smooth slide-in animation (starts off-screen at bottom)
	local position, positionMotion = useMotion(UDim2.fromScale(0.5, 1.3))

	-- Gentle hover scale animation
	local scale, scaleMotion = useMotion(1)

	-- Background fade animation
	local bgTransparency, bgMotion = useMotion(1)

	-- Listen for troll back notifications from server
	React.useEffect(function()
		local conn = net.troll_back_client.OnClientEvent:Connect(function(trollerUserId: number, trollerName: string)
			-- Wait for jumpscare to finish before showing the button
			task.delay(JUMPSCARE_DURATION, function()
				setTrollerInfo({userId = trollerUserId, name = trollerName})
				setTimeLeft(TROLL_BACK_DURATION)
				setVisible(true)
			end)
		end)

		return function()
			conn:Disconnect()
		end
	end, {})

	-- Countdown timer
	React.useEffect(function()
		if not trollerInfo then return end

		local running = true
		task.spawn(function()
			while running and timeLeft > 0 do
				task.wait(1)
				if running then
					setTimeLeft(function(prev)
						return math.max(0, prev - 1)
					end)
				end
			end
		end)

		return function()
			running = false
		end
	end, {trollerInfo})

	-- Hide when time runs out
	React.useEffect(function()
		if timeLeft <= 0 and trollerInfo then
			setVisible(false)
			-- Wait for animation to complete before clearing troller info
			task.delay(0.3, function()
				setTrollerInfo(nil)
			end)
		end
	end, {timeLeft})

	-- Animate position and background based on visibility
	React.useEffect(function()
		if visible then
			-- Smooth spring animation sliding in from bottom
			positionMotion:spring(UDim2.fromScale(0.5, 0.5), {
				mass = 1,
				tension = 180,
				friction = 20
			})
			-- Fade in dark background
			bgMotion:spring(0.5, {
				mass = 1,
				tension = 200,
				friction = 25
			})
		else
			-- Slide back down when hiding
			positionMotion:spring(UDim2.fromScale(0.5, 1.3), {
				mass = 1,
				tension = 200,
				friction = 25
			})
			-- Fade out background
			bgMotion:spring(1, {
				mass = 1,
				tension = 200,
				friction = 25
			})
		end
	end, {visible})

	-- Listen for death to hide the button
	React.useEffect(function()
		local connections: {RBXScriptConnection} = {}

		local function onCharacterAdded(char: Model)
			local humanoid = char:WaitForChild("Humanoid", 10) :: Humanoid?
			if humanoid then
				-- Store connection for cleanup
				local diedConn = humanoid.Died:Connect(function()
					setVisible(false)
					task.delay(0.3, function()
						setTrollerInfo(nil)
					end)
				end)
				table.insert(connections, diedConn)
			end
		end

		-- Handle current character
		if player.Character then
			onCharacterAdded(player.Character)
		end

		local charConn = player.CharacterAdded:Connect(onCharacterAdded)
		table.insert(connections, charConn)

		return function()
			for _, conn in connections do
				if conn.Connected then
					conn:Disconnect()
				end
			end
			table.clear(connections)
		end
	end, {})

	-- Don't render if no troller
	if not trollerInfo then
		return nil
	end

	local function onTrollBack()
		-- Fire troll at the person who trolled us
		net.troll_target:FireServer(trollerInfo.userId)
		-- Hide the button with animation
		setVisible(false)
		task.delay(0.3, function()
			setTrollerInfo(nil)
		end)
	end

	return React.createElement("Frame", {
		key = "trollback-container",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, {
		-- Dark semi-transparent background that fades in
		React.createElement("Frame", {
			key = "background",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = bgTransparency,
			BorderSizePixel = 0,
		}),
		React.createElement("TextButton", {
			key = "trollback-button",
			Size = BUTTON_SIZE,
			Position = position,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			[React.Event.MouseEnter] = function()
				-- Gentle scale up on hover
				scaleMotion:spring(1.05, {
					mass = 1,
					tension = 300,
					friction = 20
				})
			end,
			[React.Event.MouseLeave] = function()
				-- Scale back to normal
				scaleMotion:spring(1, {
					mass = 1,
					tension = 300,
					friction = 20
				})
			end,
			[React.Event.MouseButton1Down] = function()
				audio.PlayLocalSoundRandomizePitch(audio.sfx.mouse_up, 0.03, 1)
				scaleMotion:spring(0.95, {
					mass = 1,
					tension = 400,
					friction = 25
				})
			end,
			[React.Event.MouseButton1Up] = function()
				scaleMotion:spring(1.05, {
					mass = 1,
					tension = 300,
					friction = 20
				})
			end,
			[React.Event.Activated] = onTrollBack,
		}, {
			React.createElement("UIScale", {
				Scale = scale,
			}),
			React.createElement(StyledFrame, {
				Size = UDim2.fromScale(1, 1),
				color1 = Color3.fromRGB(255, 80, 80),
				color2 = Color3.fromRGB(255, 120, 100),
				thickness = UDim.new(0.12),
				cornerRadius = UDim.new(0.15),
				innerCornerRadius = UDim.new(0.15),
				innerScale = 0.92,
			}, {
				React.createElement(StyledText, {
					Size = UDim2.fromScale(0.9, 0.5),
					Position = UDim2.fromScale(0.5, 0.32),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Text = "TROLL BACK",
					Thickness = UDim.new(0.4),
				}),
				React.createElement(StyledText, {
					Size = UDim2.fromScale(0.9, 0.3),
					Position = UDim2.fromScale(0.5, 0.72),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Text = trollerInfo.name .. " (" .. timeLeft .. "s)",
					Thickness = UDim.new(0.3),
				}),
			}),
		}),
	})
end

return TrollBackApp
