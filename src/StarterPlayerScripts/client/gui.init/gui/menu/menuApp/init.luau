print("[MenuApp] Loading menuApp module...")

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local startergui = game:GetService('StarterGui')
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local RunService = game:GetService("RunService")
local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local rewards = require(rs.rewards)
local karts = require(rs.karts)
local shopConfig = require(rs.shopConfig)

local useMotion = require('../react-hooks/useMotion')
local useDead = require('../react-hooks/useDead')
local useMenu = require('../react-hooks/useMenu')

local Panels = require(script:WaitForChild("startergui_panels"))

local UIStrokeScale = require('../components/uistrokescale')
local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')
local FadingLabel = require('../components/fading-label')

local WorldsApp = require('./worlds')
local SpinsApp = require('./spins')
local TrollsApp = require('./trolls')
local ProgressApp = require('./progress')
local KartSelectApp = require('./kartselect')
-- DailyRewardsApp is now combined into TimeRewardsApp
local TimeRewardsApp = require('./rewards/timerewards')
local GroupApp = require('./group')

-- Wrap shop in pcall to catch errors
local shopSuccess, ShopApp = pcall(function()
	return require('./shop')
end)
if not shopSuccess then
	warn("[MenuApp] Failed to load ShopApp:", ShopApp)
	ShopApp = function() return nil end -- Fallback empty component
end

local PANEL_FOR = {
	SHOP    = "ShopFrame",
	--WORLDS  = "DailyRewards",
	--SPINS   = "GamepassAdvertise",
	REWARDS = "DailyRewards",
	TIME    = "TimerRewards",
	VEHICLE = "VehicleSelection",
}

local PANEL_OPEN_SENTINEL = 99

-- Hook close buttons at module load (outside React)
local function setupCloseButtonHover(frameName: string)
	task.spawn(function()
		local player = ps.LocalPlayer
		local pg = player:WaitForChild("PlayerGui")
		local container = pg:WaitForChild("NewUIToScript", 10) -- 10 second timeout for legacy UI
		if not container then return end -- React UI is being used
		local frame = container:WaitForChild(frameName, 10)
		if not frame then return end
		local closeBtn = frame:FindFirstChild("Close", true)

		if closeBtn and closeBtn:IsA("GuiButton") then
			-- Check if already hooked
			if closeBtn:FindFirstChild("CloseHoverScale") then
				return
			end

			-- Click to close
			closeBtn.MouseButton1Click:Connect(function()
				local s = game:GetService("SoundService"):FindFirstChild("buttonclick")
				if s then game:GetService("SoundService"):PlayLocalSound(s) end
				Panels.closeAll()
				net.client.closePanel:Fire()
			end)

			closeBtn.AutoButtonColor = false
			local originalColor = closeBtn.BackgroundColor3
			local hoverColor = Color3.fromRGB(180, 180, 180)

			-- Disable Active and Interactable on ALL descendants so mouse/touch events go to the button
			for _, descendant in closeBtn:GetDescendants() do
				if descendant:IsA("GuiObject") and not descendant:IsA("GuiButton") then
					descendant.Active = false
					-- Also disable Interactable for touch events (if property exists)
					pcall(function()
						descendant.Interactable = false
					end)
				end
			end

			-- Make sure the button itself is interactable and has a good touch target
			closeBtn.Active = true

			-- Find styled-frame and faceplate for hover effects
			local closeImage: ImageLabel? = nil
			local closeFaceplate: Frame? = nil
			local styledFrame = closeBtn:FindFirstChild("styled-frame")
			if styledFrame then
				for _, child in styledFrame:GetChildren() do
					if child:IsA("ImageLabel") then
						closeImage = child
					end
				end
				closeFaceplate = styledFrame:FindFirstChild("faceplate")
			end
			if not closeImage then
				closeImage = closeBtn:FindFirstChildWhichIsA("ImageLabel")
			end

			-- Scale on hover - add to faceplate if it exists, otherwise styled-frame, otherwise button
			local scaleTarget = closeFaceplate or styledFrame or closeBtn
			local closeScale = Instance.new("UIScale")
			closeScale.Name = "CloseHoverScale"
			closeScale.Scale = 1
			closeScale.Parent = scaleTarget

			-- Also add marker to button so we know it's hooked
			if scaleTarget ~= closeBtn then
				local marker = Instance.new("BoolValue")
				marker.Name = "CloseHoverScale"
				marker.Parent = closeBtn
			end

			local originalFaceplateColor = closeFaceplate and closeFaceplate.BackgroundColor3 or nil

			closeBtn.MouseEnter:Connect(function()
				TweenService:Create(closeBtn, TweenInfo.new(0.1), {BackgroundColor3 = hoverColor}):Play()
				TweenService:Create(closeScale, TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1.15}):Play()
				if closeImage then
					TweenService:Create(closeImage, TweenInfo.new(0.1), {ImageColor3 = Color3.fromRGB(150, 150, 150)}):Play()
				end
				if closeFaceplate then
					TweenService:Create(closeFaceplate, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(180, 180, 180)}):Play()
				end
			end)
			closeBtn.MouseLeave:Connect(function()
				TweenService:Create(closeBtn, TweenInfo.new(0.1), {BackgroundColor3 = originalColor}):Play()
				TweenService:Create(closeScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Scale = 1}):Play()
				if closeImage then
					TweenService:Create(closeImage, TweenInfo.new(0.1), {ImageColor3 = Color3.new(1, 1, 1)}):Play()
				end
				if closeFaceplate and originalFaceplateColor then
					TweenService:Create(closeFaceplate, TweenInfo.new(0.1), {BackgroundColor3 = originalFaceplateColor}):Play()
				end
			end)
		end
	end)
end

-- Setup all close buttons at game start
setupCloseButtonHover(PANEL_FOR.SHOP)
setupCloseButtonHover(PANEL_FOR.REWARDS)
setupCloseButtonHover("TimerRewards")
setupCloseButtonHover(PANEL_FOR.VEHICLE)


function SideBarButton(
	props: {
		color1: Color3,
		color2: Color3,
		image: string,
		title: string,
		size: UDim2?,
		onClick: (() -> ())?,
		alpha: number?
	} & React.ElementProps<React.ElementType>
)
	local size = props.size or UDim2.fromScale(1, .2)

	local children = React.Children.toArray(props.children)

	-- Hover animation states
	local iconRotation, iconRotationMotion = useMotion(0)
	local bgTransparency, bgTransparencyMotion = useMotion(1)
	local buttonScale, buttonScaleMotion = useMotion(1)

	return React.createElement('Frame', {
		AnchorPoint = Vector2.new(0, .5),
		Size = size,
		BackgroundTransparency = 1,
	}, {
		React.createElement('UIAspectRatioConstraint', {
			DominantAxis = Enum.DominantAxis.Width
		}),

		-- Hover background overlay (snow theme)
		hoverBg = React.createElement('Frame', {
			AnchorPoint = Vector2.new(.5, .5),
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(.5, .5),
			BackgroundColor3 = Color3.fromRGB(220, 240, 255),
			BackgroundTransparency = bgTransparency,
			ZIndex = 0,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(0.15),
			}),
		}),

		React.createElement(StyledButton, {
			AnchorPoint = Vector2.new(.5, .5),
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(.5, .5),
			ScaleFactor = 1, -- Disable StyledButton's own scale, we handle it
			onClick = props.onClick,
			[React.Event.MouseEnter] = function()
				iconRotationMotion:spring(-12, { tension = 300, friction = 10 })
				bgTransparencyMotion:spring(0.85, { tension = 200, friction = 15 })
				buttonScaleMotion:spring(1.15, { tension = 250, friction = 12 })
			end,
			[React.Event.MouseLeave] = function()
				iconRotationMotion:spring(0, { tension = 200, friction = 12 })
				bgTransparencyMotion:spring(1, { tension = 200, friction = 15 })
				buttonScaleMotion:spring(1, { tension = 200, friction = 12 })
			end,
		}, {
			React.createElement('UIScale', {
				Scale = buttonScale,
			}),
			React.createElement(StyledFrame, {
				AnchorPoint = Vector2.new(.5, .5),
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(.5,.5),
				color1 = props.color1,
				color2 = props.color2,
				thickness = UDim.new(.45),
				innerScale = .9,
				lerpAlpha = props.alpha
			}, {
				React.createElement(StyledText, {
					AnchorPoint = Vector2.new(.5, .5),
					Size = UDim2.fromScale(.95, .3),
					Position = UDim2.fromScale(.5, 1),
					Text = props.title,
					Thickness = UDim.new(.63)
				}),

				React.createElement('ImageLabel', {
					BackgroundTransparency = 1,
					AnchorPoint = Vector2.new(.5, .5),
					Size = UDim2.fromScale(.8, .8),
					Position = UDim2.fromScale(.5, .45),
					Image = props.image,
					Rotation = iconRotation,
					--ScaleType = Enum.ScaleType.Fit
				}),

				table.unpack(children)
			})
		})
	})
end

-- Pulsing notification indicator for buttons
-- count: number of rewards (0 = hidden, 1+ = shown with count)
-- text: optional custom text (e.g., "NEW") - if provided, shows text instead of count
function NotificationBadge(props: {count: number?, text: string?})
	local count = props.count or 0
	local customText = props.text
	local scale, scaleMotion = useMotion(1)
	local rotation, rotationMotion = useMotion(0)

	-- Determine if we should show the badge
	local shouldShow = count > 0 or (customText and #customText > 0)
	-- What text to display
	local displayText = customText or tostring(count)
	-- Use wider badge for text like "NEW"
	local isWide = customText and #customText > 2

	React.useEffect(function()
		local running = true
		local threads: {thread} = {}

		-- Pulsing animation loop (with proper thread tracking)
		local scaleThread = task.spawn(function()
			while running do
				scaleMotion:tween(1.3, { time = 0.4, style = Enum.EasingStyle.Sine })
				task.wait(0.4)
				scaleMotion:tween(1, { time = 0.4, style = Enum.EasingStyle.Sine })
				task.wait(0.4)
			end
		end)
		table.insert(threads, scaleThread)

		-- Wobble animation (with proper thread tracking)
		local rotationThread = task.spawn(function()
			while running do
				rotationMotion:tween(10, { time = 0.15, style = Enum.EasingStyle.Sine })
				task.wait(0.15)
				rotationMotion:tween(-10, { time = 0.15, style = Enum.EasingStyle.Sine })
				task.wait(0.15)
				rotationMotion:tween(0, { time = 0.1, style = Enum.EasingStyle.Sine })
				task.wait(0.6)
			end
		end)
		table.insert(threads, rotationThread)

		return function()
			running = false
			for _, thread in threads do
				task.cancel(thread)
			end
		end
	end, {})

	if not shouldShow then return nil end

	return React.createElement('Frame', {
		Size = isWide and UDim2.fromScale(0.7, 0.35) or UDim2.fromScale(0.4, 0.4),
		Position = UDim2.fromScale(0.95, 0.05),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Rotation = rotation,
	}, {
		React.createElement('UIScale', {
			Scale = scale,
		}),
		-- Badge background (pill shape for wide, circle for count)
		badge = React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = customText and Color3.fromRGB(255, 180, 0) or Color3.new(1, 0.2, 0.2),
			ZIndex = 10,
		}, {
			React.createElement('UICorner', {
				CornerRadius = isWide and UDim.new(0.5, 0) or UDim.new(1, 0),
			}),
			React.createElement('UIStroke', {
				Thickness = 2,
				Color = Color3.new(1, 1, 1),
			}),
			-- Text display
			React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.9, 0.85),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = displayText,
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				ZIndex = 11,
			}),
		}),
	})
end

-- Pumping badge for the rewards bar (rectangular bar style)
function RewardsBarBadge(props: {count: number})
	local count = props.count
	local scale, scaleMotion = useMotion(1)

	React.useEffect(function()
		local running = true

		local thread = task.spawn(function()
			while running do
				scaleMotion:tween(1.08, { time = 0.8, style = Enum.EasingStyle.Sine })
				task.wait(0.8)
				scaleMotion:tween(1, { time = 0.8, style = Enum.EasingStyle.Sine })
				task.wait(0.8)
			end
		end)

		return function()
			running = false
			task.cancel(thread)
		end
	end, {})

	return React.createElement('Frame', {
		Size = UDim2.fromScale(0.18, 0.8),
		Position = UDim2.fromScale(0.92, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, {
		React.createElement('UIScale', {
			Scale = scale,
		}),
		React.createElement('UIAspectRatioConstraint', {
			AspectRatio = 1,
		}),
		React.createElement('Frame', {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 0.2, 0.2),
			ZIndex = 10,
		}, {
			React.createElement('UICorner', {
				CornerRadius = UDim.new(1, 0),
			}),
			React.createElement('UIStroke', {
				Thickness = 2,
				Color = Color3.new(1, 1, 1),
			}),
			React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.8, 0.8),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(count),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = Enum.Font.GothamBlack,
				ZIndex = 11,
			}),
		}),
	})
end

-- Get timed reward minutes from seconds (for attribute lookup)
local TIMED_REWARD_MINUTES = rewards.timedRewardsConfig.times

-- Get count of claimable daily rewards
function useClaimableDailyRewardsCount()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function checkRewards()
			globals.editorSafe(nil, function()
				local player = ps.LocalPlayer
				local streak = player:GetAttribute('current_join_streak') or 0

				-- Count claimable rewards: streak >= day AND not claimed yet
				local claimableCount = 0
				for day = 1, math.min(streak, 7) do
					local claimed = player:GetAttribute('claimed_daily_rewards_' .. day)
					if not claimed then
						claimableCount = claimableCount + 1
					end
				end
				setCount(claimableCount)
			end)
		end

		checkRewards()

		-- Listen for changes to streak and claimed status
		local connections = {}
		globals.editorSafe(nil, function()
			local streakCnc = ps.LocalPlayer:GetAttributeChangedSignal('current_join_streak'):Connect(checkRewards)
			table.insert(connections, streakCnc)

			for i = 1, 7 do
				local cnc = ps.LocalPlayer:GetAttributeChangedSignal('claimed_daily_rewards_' .. i):Connect(checkRewards)
				table.insert(connections, cnc)
			end
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
		end
	end, {})

	return count
end

-- Get count of claimable timed rewards (uses attributes like daily rewards)
function useClaimableTimedRewardsCount()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function checkRewards()
			globals.editorSafe(nil, function()
				local player = ps.LocalPlayer
				local sessionTime = player:GetAttribute('SessionTime') or 0

				-- Count claimable timed rewards using attributes (same pattern as daily rewards)
				local claimableCount = 0
				for _, requiredMinutes in TIMED_REWARD_MINUTES do
					local requiredSeconds = requiredMinutes * 60
					local claimed = player:GetAttribute('claimed_timed_rewards_' .. requiredMinutes)
					if sessionTime >= requiredSeconds and not claimed then
						claimableCount = claimableCount + 1
					end
				end
				setCount(claimableCount)
			end)
		end

		checkRewards()

		-- Listen for changes to SessionTime and claimed status
		local connections = {}
		globals.editorSafe(nil, function()
			local sessionCnc = ps.LocalPlayer:GetAttributeChangedSignal('SessionTime'):Connect(checkRewards)
			table.insert(connections, sessionCnc)

			-- Listen to each timed reward claimed attribute
			for _, requiredMinutes in TIMED_REWARD_MINUTES do
				local cnc = ps.LocalPlayer:GetAttributeChangedSignal('claimed_timed_rewards_' .. requiredMinutes):Connect(checkRewards)
				table.insert(connections, cnc)
			end
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
		end
	end, {})

	return count
end

-- Get spins count
function useSpinsCount()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function updateSpins()
			globals.editorSafe(nil, function()
				local spins = ps.LocalPlayer:GetAttribute('spins') or 0
				setCount(spins)
			end)
		end

		updateSpins()

		local connection
		globals.editorSafe(nil, function()
			connection = ps.LocalPlayer:GetAttributeChangedSignal('spins'):Connect(updateSpins)
		end)

		return function()
			if connection then connection:Disconnect() end
		end
	end, {})

	return count
end

-- Get new world unlocked count (shows badge when there's a newly unlocked world)
function useNewWorldUnlocked()
	local count, setCount = React.useState(0)

	React.useEffect(function()
		local function checkNewWorld()
			globals.editorSafe(nil, function()
				local newWorld = ps.LocalPlayer:GetAttribute('new_world_unlocked')
				setCount(newWorld and 1 or 0)
			end)
		end

		checkNewWorld()

		local connection
		globals.editorSafe(nil, function()
			connection = ps.LocalPlayer:GetAttributeChangedSignal('new_world_unlocked'):Connect(checkNewWorld)
		end)

		return function()
			if connection then connection:Disconnect() end
		end
	end, {})

	return count
end

-- Popup promotions config
local POPUP_PROMOTIONS = {
	{
		name = "BrainRot67",
		price = "67",
		image = karts.BrainRot67.image,
		actionType = "gamepass",
		productId = shopConfig.getItem("BrainRot67").productId,
		ownedAttribute = "unlocked_karts_BrainRot67",
	},
	{
		name = "VIP",
		price = "499",
		image = karts.gold_Snow_Mobile.image,
		actionType = "gamepass",
		productId = shopConfig.getItem("vip").productId,
		ownedAttribute = "gamepasses_vip",
	},
	{
		name = "NewYearRocket",
		price = "299",
		image = karts.NewYearRocket.image,
		actionType = "gamepass",
		productId = shopConfig.getItem("NewYearRocket").productId,
		ownedAttribute = "unlocked_karts_NewYearRocket",
	},
	{
		name = "GROUP KART",
		price = "FREE",
		image = karts.police.image,
		actionType = "group",
		ownedAttribute = "group_reward_claimed",
	},
}

local POPUP_CYCLE_TIME = {min = 10, max = 20}

-- Promotional popup button in top-left area (cycles through promotions)
function PopupButton(props: {
	openGroupMenu: (() -> ())?
})
	local promoIndex, setPromoIndex = React.useState(1)
	local timerProgress, setTimerProgress = React.useState(1) -- 1 = full, 0 = empty
	local buttonScale, buttonScaleMotion = useMotion(1)
	local bgRotation, setBgRotation = React.useState(0)
	local availablePromos, setAvailablePromos = React.useState({})

	-- Filter promotions based on ownership
	React.useEffect(function()
		local function updateAvailablePromos()
			local filtered = {}
			globals.editorSafe(nil, function()
				local player = ps.LocalPlayer
				for _, promo in POPUP_PROMOTIONS do
					local owned = player:GetAttribute(promo.ownedAttribute) == true
					if not owned then
						table.insert(filtered, promo)
					end
				end
			end)
			setAvailablePromos(filtered)
		end

		updateAvailablePromos()

		-- Listen for ownership changes
		local connections = {}
		globals.editorSafe(nil, function()
			for _, promo in POPUP_PROMOTIONS do
				local cnc = ps.LocalPlayer:GetAttributeChangedSignal(promo.ownedAttribute):Connect(updateAvailablePromos)
				table.insert(connections, cnc)
			end
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
		end
	end, {})

	-- Rotate background continuously
	React.useEffect(function()
		local running = true
		local thread = task.spawn(function()
			while running do
				setBgRotation(function(r)
					return (r + 1) % 360
				end)
				task.wait(0.03)
			end
		end)
		return function()
			running = false
			task.cancel(thread)
		end
	end, {})

	-- Cycle through promotions with timer bar
	React.useEffect(function()
		if #availablePromos == 0 then return end

		local running = true

		local thread = task.spawn(function()
			while running do
				local duration = math.random(POPUP_CYCLE_TIME.min, POPUP_CYCLE_TIME.max)
				local startTime = tick()

				-- Update progress bar
				while running and (tick() - startTime) < duration do
					local elapsed = tick() - startTime
					local progress = 1 - (elapsed / duration)
					setTimerProgress(math.max(0, progress))
					task.wait(0.05)
				end

				if running then
					setTimerProgress(1)
					setPromoIndex(function(current)
						return (current % #availablePromos) + 1
					end)
				end
			end
		end)

		return function()
			running = false
			task.cancel(thread)
		end
	end, {availablePromos})

	-- Don't render if no promotions available
	if #availablePromos == 0 then
		return nil
	end

	-- Ensure index is within bounds
	local safeIndex = ((promoIndex - 1) % #availablePromos) + 1
	local currentPromo = availablePromos[safeIndex]

	if not currentPromo then
		return nil
	end

	local function handleClick()
		if currentPromo.actionType == "gamepass" then
			globals.editorSafe(nil, function()
				MarketplaceService:PromptGamePassPurchase(ps.LocalPlayer, currentPromo.productId)
			end)
		elseif currentPromo.actionType == "group" then
			if props.openGroupMenu then
				props.openGroupMenu()
			end
		end
	end

	-- Format price with Robux symbol
	local priceText = currentPromo.price
	if currentPromo.actionType == "gamepass" then
		priceText = "R$ " .. currentPromo.price
	end

	return React.createElement('Frame', {
		Size = UDim2.new(0.2, 0, 1, 0),
		Position = UDim2.new(0, 0, 0.20, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
	}, {
		React.createElement('UIAspectRatioConstraint', {
			AspectRatio = 0.82,
		}),

		React.createElement(StyledButton, {
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			AnchorPoint = Vector2.new(0, 0),
			onClick = handleClick,
			[React.Event.MouseEnter] = function()
				buttonScaleMotion:spring(1.12, { tension = 250, friction = 12 })
			end,
			[React.Event.MouseLeave] = function()
				buttonScaleMotion:spring(1, { tension = 200, friction = 12 })
			end,
		}, {
			React.createElement('UIScale', {
				Scale = buttonScale,
			}),

			-- Rotating icy sunburst background (snow theme)
			React.createElement('ImageLabel', {
				Size = UDim2.fromScale(1.05, 1.05),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = -1,
				Image = "rbxassetid://14032704998",
				ImageTransparency = 0.3,
				Rotation = bgRotation,
			}, {
				React.createElement('UIGradient', {
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(200, 230, 255)),
						ColorSequenceKeypoint.new(0.2, Color3.fromRGB(150, 200, 240)),
						ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(0.6, Color3.fromRGB(180, 220, 255)),
						ColorSequenceKeypoint.new(0.8, Color3.fromRGB(100, 180, 230)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 240, 255)),
					}),
					Rotation = 45,
				}),
			}),

			-- Glow/shadow behind
			React.createElement('ImageLabel', {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0, 0),
				AnchorPoint = Vector2.new(0, 0),
				BackgroundTransparency = 1,
				ZIndex = 0,
				Image = "rbxassetid://14032704998",
				ImageTransparency = 0.38,
				ScaleType = Enum.ScaleType.Fit,
			}),

			-- Main popup image
			React.createElement('ImageLabel', {
				Size = UDim2.fromScale(1, 1),
				Position = UDim2.fromScale(0, 0),
				AnchorPoint = Vector2.new(0, 0),
				BackgroundTransparency = 1,
				Image = currentPromo.image,
				ZIndex = 1,
				ScaleType = Enum.ScaleType.Fit,
			}, {
				-- Price label (rotated banner style) - GREEN with Robux
				React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.7, 0.18),
					Position = UDim2.new(0.9, 0, 0.6, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					ZIndex = 50,
					Rotation = 15,
					Text = priceText,
					TextColor3 = Color3.fromRGB(100, 255, 100),
					TextScaled = true,
					Font = Enum.Font.GothamBlack,
					TextWrapped = true,
				}, {
					React.createElement('UIStroke', {
						Color = Color3.new(0, 0, 0),
						Thickness = 2,
					}),
				}),

				-- Name label at bottom - BOLDER stroke
				React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.874, 0.325),
					Position = UDim2.fromScale(0.498, 0.616),
					AnchorPoint = Vector2.new(0.5, 0),
					BackgroundTransparency = 1,
					ZIndex = 41,
					Text = currentPromo.name,
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBlack,
					TextWrapped = true,
				}, {
					React.createElement('UIStroke', {
						Color = Color3.new(0, 0, 0),
						Thickness = 5,
					}),
				}),

				-- Rainbow timer bar at bottom
				React.createElement('Frame', {
					Size = UDim2.fromScale(0.8, 0.06),
					Position = UDim2.fromScale(0.5, 0.96),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Color3.fromRGB(40, 40, 40),
					ZIndex = 42,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(1, 0),
					}),
					-- Progress fill (snow theme - icy gradient)
					React.createElement('Frame', {
						Size = UDim2.fromScale(timerProgress, 1),
						Position = UDim2.fromScale(0, 0),
						BackgroundColor3 = Color3.new(1, 1, 1),
						ZIndex = 43,
					}, {
						React.createElement('UICorner', {
							CornerRadius = UDim.new(1, 0),
						}),
						React.createElement('UIGradient', {
							Color = ColorSequence.new({
								ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 200, 255)),
								ColorSequenceKeypoint.new(0.25, Color3.fromRGB(200, 230, 255)),
								ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
								ColorSequenceKeypoint.new(0.75, Color3.fromRGB(180, 220, 250)),
								ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 180, 230)),
							}),
						}),
					}),
				}),
			}),
		}),
	})
end

function LSideBar(
	props: {
		worlds_func: () -> (),
		spins_func: () -> (),
		rewards_func: () -> (),
	}
)
	local dailyRewardsCount = useClaimableDailyRewardsCount()
	local timedRewardsCount = useClaimableTimedRewardsCount()
	local spinsCount = useSpinsCount()
	local newWorldCount = useNewWorldUnlocked()

	-- Total claimable rewards count (daily + timed)
	local totalRewardsCount = dailyRewardsCount + timedRewardsCount

	-- Wrap worlds_func to clear the notification when opening worlds menu
	local function onWorldsClick()
		-- Clear the new world notification when player opens worlds menu
		globals.editorSafe(nil, function()
			ps.LocalPlayer:SetAttribute('new_world_unlocked', nil)
		end)
		props.worlds_func()
	end

	return React.createElement('Frame', {
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Size = UDim2.fromScale(.15, .5),
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.fromScale(0, .32),
		BackgroundTransparency = 1
	}, {
		React.createElement('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(.07)
		}),

		React.createElement(SideBarButton, {
			color1 = Color3.fromRGB(100, 180, 220),
			color2 = Color3.fromRGB(180, 220, 245),
			image = img.store,
			title = 'SHOP',
			onClick = openShop,
		}, {
			-- NEW badge (snow theme - icy blue)
			React.createElement('Frame', {
				Size = UDim2.fromScale(0.5, 0.22),
				Position = UDim2.fromScale(1, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(100, 180, 255),
				ZIndex = 10,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.3),
				}),
				React.createElement('UIStroke', {
					Thickness = 1.5,
					Color = Color3.fromRGB(60, 130, 200),
				}),
				React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.9, 0.9),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = 'NEW',
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBlack,
					ZIndex = 11,
				}),
			}),
		}),

		React.createElement(SideBarButton, {
			color1 = Color3.fromRGB(70, 140, 200),
			color2 = Color3.fromRGB(150, 200, 235),
			image = img.globe,
			title = 'WORLDS',
			onClick = onWorldsClick
		}, {
			-- Notification badge for newly unlocked world (shows "NEW" text)
			React.createElement(NotificationBadge, {
				text = newWorldCount > 0 and "NEW" or nil
			})
		}),

		React.createElement(SideBarButton, {
			color1 = Color3.fromRGB(200, 230, 255),
			color2 = Color3.fromRGB(240, 248, 255),
			image = img.spins,
			title = 'SPINS',
			onClick = props.spins_func
		}, {
			-- Notification badge showing available spins count
			React.createElement(NotificationBadge, {
				count = spinsCount
			})
		}),

	})
end

-- TopbarPlus for topbar buttons
local Icon = require(game:GetService("ReplicatedStorage").TopbarPlus.Icon)
local SocialService = game:GetService("SocialService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local MarketplaceService = game:GetService("MarketplaceService")
local AvatarEditorService = game:GetService("AvatarEditorService")
local Signal = require(rs.dependencies.Signal)

local groupIcon = nil
local inviteIcon = nil
local musicIcon = nil
local favouriteIcon = nil
local toggleUIIcon = nil

local musicMuted = false
local uiHidden = false

-- Signal for sidebar visibility (Toggle UI button)
local sidebarVisible = Signal.new()

local function createTopbarGroupButton(onClick: () -> ())
	if groupIcon then return end

	groupIcon = Icon.new()
		:setName("GroupIcon")
		:setImage(101946688691988)
		:setImageScale(1)
		:setCaption("Join Group")

	-- Make the image circular (clip to circle)
	task.defer(function()
		local iconImage = groupIcon:getInstance("IconImage")
		if iconImage then
			-- Make image fill the spot
			iconImage.Size = UDim2.fromScale(1, 1)
			iconImage.Position = UDim2.fromScale(0.5, 0.5)
			iconImage.AnchorPoint = Vector2.new(0.5, 0.5)
			iconImage.ScaleType = Enum.ScaleType.Crop

			-- Add circular corner to clip the image
			local corner = iconImage:FindFirstChild("IconImageCorner")
			if corner then
				corner.CornerRadius = UDim.new(1, 0) -- Full circle
			end
		end
	end)

	groupIcon.selected:Connect(function()
		onClick()
		groupIcon:deselect()
	end)
end

local settingsMenuIcon = nil

local function createTopbarButtons()
	-- Create a parent icon that holds the menu (frozen/always open) on the RIGHT
	if not settingsMenuIcon then
		settingsMenuIcon = Icon.new()
			:setName("SettingsMenu")
			:setRight()
			:setOrder(100)

		-- Create child icons for the frozen menu
		local iconBgColor = Color3.fromRGB(200, 200, 200)

		inviteIcon = Icon.new()
			:setName("InviteIcon")
			:setImage(87184601047729)
			:setCaption("Invite Friends")
			:oneClick(true)
			:modifyTheme({"IconButton", "BackgroundColor3", iconBgColor})
			:modifyTheme({"IconButton", "BackgroundTransparency", 0})

		inviteIcon.selected:Connect(function()
			pcall(function()
				SocialService:PromptGameInvite(ps.LocalPlayer)
			end)
		end)

		musicIcon = Icon.new()
			:setName("MusicIcon")
			:setImage(139284092144117) -- sound on
			:setCaption("Toggle Music")
			:oneClick(true)
			:modifyTheme({"IconButton", "BackgroundColor3", iconBgColor})
			:modifyTheme({"IconButton", "BackgroundTransparency", 0})

		musicIcon.selected:Connect(function()
			musicMuted = not musicMuted

			-- Find and mute/unmute all music sounds (including the new music player)
			for _, sound in SoundService:GetDescendants() do
				if sound:IsA("Sound") and (sound.Name:lower():find("music") or sound.Name == "BackgroundMusic") then
					sound.Volume = musicMuted and 0 or 0.15
					-- Also set the Muted attribute for the music player to detect
					if sound:GetAttribute("Muted") ~= nil then
						sound:SetAttribute("Muted", musicMuted)
					end
				end
			end

			-- Update icon (mute = 135145314919112, sound on = 139284092144117)
			musicIcon:setImage(musicMuted and 135145314919112 or 139284092144117)
			musicIcon:setCaption(musicMuted and "Unmute Music" or "Mute Music")
		end)

		favouriteIcon = Icon.new()
			:setName("FavouriteIcon")
			:setImage(77141408568530)
			:setCaption("Favourite Game")
			:oneClick(true)
			:modifyTheme({"IconButton", "BackgroundColor3", iconBgColor})
			:modifyTheme({"IconButton", "BackgroundTransparency", 0})

		favouriteIcon.selected:Connect(function()
			-- Use AvatarEditorService to prompt favorite
			local placeId = game.PlaceId

			pcall(function()
				-- PromptSetFavorite prompts the user to favorite the game
				AvatarEditorService:PromptSetFavorite(placeId, Enum.AvatarItemType.Asset, true)
			end)
		end)

		toggleUIIcon = Icon.new()
			:setName("ToggleUIIcon")
			:setImage(95665517404067) -- menu close (UI visible)
			:setCaption("Hide UI")
			:oneClick(true)
			:modifyTheme({"IconButton", "BackgroundColor3", iconBgColor})
			:modifyTheme({"IconButton", "BackgroundTransparency", 0})

		toggleUIIcon.selected:Connect(function()
			uiHidden = not uiHidden

			-- Fire signal to toggle sidebar visibility (LSideBar, RSideBar, MoneyBar)
			sidebarVisible:Fire(not uiHidden)

			-- Update icon (play = 134159148388912, menu close = 95665517404067)
			toggleUIIcon:setImage(uiHidden and 134159148388912 or 95665517404067)
			toggleUIIcon:setCaption(uiHidden and "Show UI" or "Hide UI")
		end)

		-- Use setFrozenMenu - always visible, no toggle button, grouped with background
		settingsMenuIcon:setFrozenMenu({inviteIcon, musicIcon, favouriteIcon, toggleUIIcon})
	end
end

function RSideBar(props: {trolls_func: () -> (), rewards_func: () -> ()})
	local skips, setSkips = React.useState(0)
	local saves, setSaves = React.useState(0)
	local restartConfirm, setRestartConfirm = React.useState(false)

	local dailyRewardsCount = useClaimableDailyRewardsCount()
	local timedRewardsCount = useClaimableTimedRewardsCount()
	local totalRewardsCount = dailyRewardsCount + timedRewardsCount

	React.useEffect(function()
		local connections: {RBXScriptConnection} = {}

		globals.editorSafe(nil, function()
			local function updtSkips()
				setSkips(ps.LocalPlayer:GetAttribute('skips') or 0)
			end
			local function updtSaves()
				setSaves(ps.LocalPlayer:GetAttribute('saves') or 0)
			end

			table.insert(connections, ps.LocalPlayer:GetAttributeChangedSignal('skips'):Connect(updtSkips))
			table.insert(connections, ps.LocalPlayer:GetAttributeChangedSignal('saves'):Connect(updtSaves))

			updtSkips()
			updtSaves()
		end)

		return function()
			for _, cnc in connections do
				cnc:Disconnect()
			end
			table.clear(connections)
		end
	end, {})

	-- Reset confirm state after 3 seconds
	React.useEffect(function()
		if not restartConfirm then return end

		local thread = task.delay(3, function()
			setRestartConfirm(false)
		end)

		return function()
			task.cancel(thread)
		end
	end, {restartConfirm})
	
	
	return React.createElement('Frame', {
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Size = UDim2.fromScale(.30, .5),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, .20),
		BackgroundTransparency = 1
	}, {
		React.createElement('UIListLayout', {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Top,
			Padding = UDim.new(.03)
		}),

		React.createElement('Frame', {
			Size = UDim2.fromScale(1, .5),
			BackgroundTransparency = 1
		}, {
			React.createElement('UIListLayout', {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Top,
				Padding = UDim.new(.06),
				Wraps = true
			}),

			React.createElement(SideBarButton, {
				color1 = Color3.fromRGB(100, 150, 200),
				color2 = Color3.fromRGB(180, 210, 240),
				image = img.troll,
				title = 'Trolls',
				size = UDim2.fromScale(1, .4),
				onClick = props.trolls_func
			}),

			React.createElement(SideBarButton, {
				color1 = if restartConfirm then Color3.fromRGB(200, 100, 100) else Color3.fromRGB(160, 200, 230),
				color2 = if restartConfirm then Color3.fromRGB(255, 130, 130) else Color3.fromRGB(200, 225, 245),
				image = img.reset,
				title = if restartConfirm then 'Are you sure?' else 'RESTART',
				size = UDim2.fromScale(1, .4),
				onClick = function()
					if not restartConfirm then
						setRestartConfirm(true)
						return
					end
					setRestartConfirm(false)
					globals.editorSafe(nil, function()
						local char = ps.LocalPlayer.Character

						local noChar = not char or not char.Parent
						local humDead = char and char:FindFirstChildOfClass('Humanoid') and char.Humanoid.Health <= 10

						if noChar or humDead then
							net.respawn_from_start:FireServer()
							return
						end

						local hum = char:FindFirstChildOfClass('Humanoid')
						if hum then hum.Health = 0 end
					end)
				end,
			}),
			
			React.createElement(SideBarButton, {
				color1 = Color3.fromRGB(140, 190, 230),
				color2 = Color3.fromRGB(190, 220, 250),
				image = img.point,
				title = 'SAVEPOINT',
				size = UDim2.fromScale(1, .4),
				onClick = function()
					globals.editorSafe(nil, function()
						net.set_savepoint:FireServer()
					end)
				end,
			}, {
				if saves > 0 then React.createElement(StyledText, {
					key = 'save num',
					AnchorPoint = Vector2.new(.5, .5),
					Position = UDim2.fromScale(.93, .05),
					Size = UDim2.fromScale(.38, .38),
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Text = `({saves})`,
					Rotation = 12,
					Thickness = UDim.new(.6),
				}) else nil
			}),
			
			React.createElement(SideBarButton, {
				color1 = Color3.fromRGB(120, 175, 220),
				color2 = Color3.fromRGB(180, 215, 245),
				image = img.skips,
				title = 'SKIP',
				size = UDim2.fromScale(1, .4),
				onClick = function()
					globals.editorSafe(nil, function()
						net.skip_current_node:FireServer()
					end)
				end,
			}, {
				if skips > 0 then React.createElement(StyledText, {
					key = 'skip num',
					AnchorPoint = Vector2.new(.5, .5),
					Position = UDim2.fromScale(.93, .05),
					Size = UDim2.fromScale(.38, .38),
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Text = `({skips})`,
					Rotation = 12,
					Thickness = UDim.new(.6),
				}) else nil
			}),
		}),

		-- Money bar at bottom of sidebar
		React.createElement(MoneyBar),

		-- Rewards bar below money
		React.createElement(StyledButton, {
			Size = UDim2.fromScale(.84, .14),
			onClick = props.rewards_func,
		}, {
			React.createElement(StyledFrame, {
				color1 = Color3.fromRGB(130, 180, 220),
				color2 = Color3.fromRGB(190, 220, 250),
				Size = UDim2.fromScale(1, 1),
				innerScale = .94,
				lerpAlpha = .1,
			}, {
				React.createElement('ImageLabel', {
					Image = img.reward,
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					Size = UDim2.fromScale(0.75, 0.75),
					SizeConstraint = Enum.SizeConstraint.RelativeYY,
					Position = UDim2.fromScale(0.03, .5),
					AnchorPoint = Vector2.new(0, .5)
				}),

				React.createElement(StyledText, {
					key = 'rewards-label',
					AnchorPoint = Vector2.new(0, .5),
					Size = UDim2.fromScale(.6, .75),
					Position = UDim2.fromScale(.22, .5),
					Text = 'REWARDS',
					Thickness = UDim.new(.3),
					TextXAlignment = Enum.TextXAlignment.Left,
				}),

				-- Notification badge (with aspect ratio constraint and pump animation)
				if totalRewardsCount > 0 then React.createElement(RewardsBarBadge, {
					count = totalRewardsCount
				}) else nil
			})
		}),
	})
end

local function formatCash(n: number): string
	if n >= 1000000 then
		return string.format("%.1fM", n / 1000000):gsub("%.0M", "M")
	elseif n >= 1000 then
		return string.format("%.1fK", n / 1000):gsub("%.0K", "K")
	end
	
	return `{n}`
end

local function MoneyLabels()
	local cash, setCash = React.useBinding(0)
	local labels, setlabels = React.useState({} :: {number})

	local function removeLabel()
		setlabels(function(old)
			local new = table.clone(old)
			table.remove(new, 1)
			return new
		end)
	end

	local function addLabel(add: number)
		setlabels(function(old)
			local new = table.clone(old)
			new[#new+1] = add
			return new
		end)
	end

	local function map(t: typeof(labels))
		local r = {}

		for i, n in t do
			r[i] = React.createElement(FadingLabel, {
				StartPos = UDim2.fromScale(0, -0.1),
				EndPos = UDim2.fromScale(0, -1.2),
				onComplete = function() removeLabel() end
			}, React.createElement('CanvasGroup', {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 100,
			}, {
				React.createElement(StyledText, {
					Text = `+{n}`,
					Size = UDim2.fromScale(1, 1),
					TextColor3 = Color3.new(.5,1,.5),
					ZIndex = 100,
				})
			}))
		end

		return r
	end

	React.useEffect(function()
		globals.editorSafe(nil, function()
			local cnc = ps.LocalPlayer:GetAttributeChangedSignal('cash'):Connect(function()
				local current = ps.LocalPlayer:GetAttribute('cash') :: number

				local old = cash:getValue()

				if old < current then
					addLabel(current - old)
				end

				setCash(current)
			end)
		end)

	end, {})


	return React.createElement('Frame', {
		Size = UDim2.fromScale(.5,.8),
		AnchorPoint = Vector2.new(.5,1),
		Position = UDim2.fromScale(.5, 0),
		BackgroundTransparency = 1,
		ZIndex = 100,
	}, map(labels))
end

function MoneyBar()
	local moneytxt, setMoneytxt = React.useBinding('900')

	React.useEffect(function()
		local cnc: RBXScriptConnection?

		globals.editorSafe(nil, function()
			local function update()
				setMoneytxt(formatCash(ps.LocalPlayer:GetAttribute('cash') or 0))
			end

			cnc = ps.LocalPlayer:GetAttributeChangedSignal('cash'):Connect(update)
			update()
		end)

		return function()
			if cnc then cnc:Disconnect() end
		end
	end, {})

	return React.createElement(StyledFrame, {
		color1 = Color3.fromRGB(100, 160, 210),
		color2 = Color3.fromRGB(170, 210, 245),
		Size = UDim2.fromScale(.84, .14),
		Position = UDim2.fromScale(0.5, -0.05),
		AnchorPoint = Vector2.new(0.5, 0),
		innerScale = .94,
		lerpAlpha = .1,
	}, {
		React.createElement('ImageLabel', {
			Image = img.money,
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Size = UDim2.fromScale(0.75, 0.75),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.fromScale(0.03, .5),
			AnchorPoint = Vector2.new(0, .5)
		}),

		React.createElement(StyledText, {
			key = 'money',
			AnchorPoint = Vector2.new(0, .5),
			Size = UDim2.fromScale(.45, .75),
			Position = UDim2.fromScale(.22, .5),
			Text = moneytxt,
			Thickness = UDim.new(.3),
			TextXAlignment = Enum.TextXAlignment.Left,
		}),

		React.createElement(StyledButton, {
			AnchorPoint = Vector2.new(1, .5),
			Size = UDim2.fromScale(.85, .85),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.fromScale(.98, .5),
			onClick = function()
				net.client.openShop:Fire()
			end,
		}, {
			React.createElement(StyledText, {
				key = 'plus',
				AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromScale(.5, .45),
				Size = UDim2.fromScale(1, 1),
				Text = '+',
				Thickness = UDim.new(.5),
				TextXAlignment = Enum.TextXAlignment.Center,
			})
		}),
	})
end

function menuApp()
	print("[MenuApp] menuApp component rendering...")

	local dead = useDead()
	local openMenu, setOpenMenu = useMenu()
	local showSidebars, setShowSidebars = React.useState(true)
	local restartConfirm, setRestartConfirm = React.useState(false)

	local fov, fovMotion = useMotion(70)
	local opacity, opacityMotion = useMotion(0)

	print("[MenuApp] State - dead:", dead, "openMenu:", openMenu, "showSidebars:", showSidebars)

	-- Listen to sidebar visibility signal (from Toggle UI button)
	React.useEffect(function()
		local connection = sidebarVisible:Connect(function(visible)
			setShowSidebars(visible)
		end)
		return function()
			connection:Disconnect()
		end
	end, {})

	--//worlds->1 spin->2 shop->3
	local function toggleMenu(m: number)
		return function()
			setOpenMenu(function(i)
				return if i == m then 0 else m
			end)
		end
	end
	
	PANEL_SENTINEL = 100

	function openShop()
		-- Use StarterGui shop panel
		Panels.closeAll()
		Panels.show(PANEL_FOR.SHOP)
		setOpenMenu(PANEL_OPEN_SENTINEL)
	end

	function openRewards()
		setOpenMenu(5) -- Use React DailyRewards
	end

	function openTimedRewards()
		setOpenMenu(6) -- Use React TimeRewards
	end

	function openVehicleSelection()
		setOpenMenu(4) -- Use React KartSelectApp
	end

	-- when switching away from the sentinel (or closing), auto-close the StarterGui panels
	React.useEffect(function()
		if openMenu ~= PANEL_SENTINEL then
			local shopVisible = Panels.isVisible(PANEL_FOR.SHOP)
			local rewardsVisible = Panels.isVisible(PANEL_FOR.REWARDS)
			print("[MenuApp] Panel check - shopVisible:", shopVisible, "rewardsVisible:", rewardsVisible)
			if shopVisible or rewardsVisible then
				print("[MenuApp] A panel is visible! Setting openMenu to PANEL_SENTINEL (100)")
				setOpenMenu(PANEL_SENTINEL)
			else
				Panels.closeAll()
			end
		end
	end, {openMenu})

	-- helper that shows/hides a StarterGui panel by name via Panels
	local function toggleStarterPanel(name: string)
		return function()
			if Panels.isVisible(name) then
				Panels.closeAll()
				setOpenMenu(0)
			else
				Panels.closeAll()
				Panels.show(name)
				setOpenMenu(PANEL_OPEN_SENTINEL)
			end
		end
	end
	
	React.useEffect(function()
		local blur = globals.editorSafe({Destroy = function()end} :: typeof(Instance :: BlurEffect), function()
			return Instance.new('BlurEffect', game:GetService('Lighting'))
		end)
		blur.Size = 0
		
		local cam = globals.editorSafe({} :: Camera, function() return workspace.CurrentCamera end)
		local unbind: () -> ()
		
		globals.editorSafe(nil, function()
			unbind = fovMotion:onStep(function(val, dt)
				cam.FieldOfView = val
			end)
		end)
		
		if openMenu <= 0 then
			blur.Size = 0
			fovMotion:linear(70, 280)
			opacityMotion:linear(1, 6)
			
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
		else
			blur.Size = 12
			fovMotion:spring(40, {tension = 170, friction = 26})
			opacityMotion:linear(.3, 4)
			
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, false)
			end)
		end
		
		
		return function()
			blur:Destroy()
			blur = nil
			pcall(globals.editorSafe, nil, function()
				startergui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, true)
			end)
			cam = nil
			if unbind then unbind() end
		end
		
		
	end, {openMenu})
	
	React.useEffect(function()
		if globals.isEditor then return end
		local bind = net.client.kart_zone_enter:Connect(function()
			openVehicleSelection()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for openShop signal from other scripts (no isEditor check - UI signals should work everywhere)
	React.useEffect(function()
		local bind = net.client.openShop:Connect(function()
			openShop()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for openDailyRewards signal from other scripts (no isEditor check - UI signals should work everywhere)
	React.useEffect(function()
		local bind = net.client.openDailyRewards:Connect(function()
			openRewards()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for openTimedRewards signal from other scripts (e.g., kart select playtime rewards)
	React.useEffect(function()
		local bind = net.client.openTimedRewards:Connect(function()
			openTimedRewards()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for openVehicleSelection signal from other scripts (e.g., shop after buying a kart)
	React.useEffect(function()
		local bind = net.client.openVehicleSelection:Connect(function()
			openVehicleSelection()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for closeVehicleSelection signal (when player spawns a car)
	React.useEffect(function()
		local bind = net.client.closeVehicleSelection:Connect(function()
			setOpenMenu(0)
			Panels.closeAll()
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for closePanel signal (when any panel close button is clicked)
	React.useEffect(function()
		local bind = net.client.closePanel:Connect(function()
			setOpenMenu(0)
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for openGroupModal signal
	React.useEffect(function()
		local bind = net.client.openGroupModal:Connect(function()
			setOpenMenu(7)
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for server request to open worlds menu (from New World teleporter)
	React.useEffect(function()
		if globals.isEditor then return end
		local bind = net.open_worlds_menu.OnClientEvent:Connect(function()
			-- Clear the new world notification
			ps.LocalPlayer:SetAttribute('new_world_unlocked', nil)
			setOpenMenu(1)
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Listen for restart world confirmation request from server
	React.useEffect(function()
		if globals.isEditor then return end
		local bind = net.restart_world_confirm.OnClientEvent:Connect(function(show: boolean)
			setRestartConfirm(show)
		end)

		return function()
			bind:Disconnect()
		end
	end, {})

	-- Create topbar group button
	React.useEffect(function()
		globals.editorSafe(nil, function()
			createTopbarGroupButton(function()
				setOpenMenu(function(i)
					return if i == 7 then 0 else 7
				end)
			end)
			-- Create other topbar buttons (invite, music, favourite, toggle UI)
			createTopbarButtons()
		end)
	end, {})

	-- Prompt favorite after 3 minutes of playing (only if not already favorited)
	React.useEffect(function()
		local thread = task.delay(180, function()
			globals.editorSafe(nil, function()
				pcall(function()
					-- Check if already favorited
					local alreadyFavorited = AvatarEditorService:GetFavoriteAsync(game.PlaceId, Enum.AvatarItemType.Asset)
					if not alreadyFavorited then
						AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
					end
				end)
			end)
		end)

		return function()
			task.cancel(thread)
		end
	end, {})

	if dead then
		print("[MenuApp] Player is dead, not rendering menu")
		return
	end

	print("[MenuApp] Rendering menu frame, openMenu =", openMenu)

	return React.createElement('Frame', {
		key = 'menu',
		Size = UDim2.fromScale(1,1),
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = opacity,
		BorderColor3 = Color3.fromRGB(0, 0, 0),
		BorderSizePixel = 0,
		ZIndex = 0, -- Always behind panels
	}, {
		-- Popup button (absolute positioned, above left sidebar)
		(openMenu <= 0 and showSidebars) and
			React.createElement(PopupButton, {
				openGroupMenu = toggleMenu(7),
			}),
		(openMenu <= 0 and showSidebars) and
			React.createElement(LSideBar, {
				worlds_func = toggleMenu(1),
				spins_func = toggleMenu(2),
				rewards_func = toggleMenu(5)
			}),
		(openMenu <= 0 and showSidebars) and
			React.createElement(RSideBar, {
				trolls_func = toggleMenu(3),
				rewards_func = toggleMenu(5)
			}),
		-- Money labels overlay (rendered at root level with high ZIndex to appear above everything)
		(openMenu <= 0 and showSidebars) and
			React.createElement('Frame', {
				key = 'moneyLabelsOverlay',
				Size = UDim2.fromScale(0.15, 0.1),
				Position = UDim2.fromScale(0.88, 0.52),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ZIndex = 999,
			}, {
				React.createElement(MoneyLabels),
			}),
		openMenu <= 0 and
			React.createElement(ProgressApp),

		-- Restart world confirmation panel (30% of screen, centered, mobile-friendly)
		restartConfirm and React.createElement('Frame', {
			key = 'restartConfirm',
			Size = UDim2.fromScale(0.5, 0.3),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 1000,
		}, {
			React.createElement('UISizeConstraint', {
				MaxSize = Vector2.new(500, 250),
				MinSize = Vector2.new(200, 100),
			}),
			React.createElement('UIAspectRatioConstraint', {
				AspectRatio = 2,
				DominantAxis = Enum.DominantAxis.Width,
			}),
			React.createElement(StyledFrame, {
				Size = UDim2.fromScale(1, 1),
				color1 = Color3.fromRGB(50, 50, 55),
				color2 = Color3.fromRGB(35, 35, 40),
				cornerRadius = UDim.new(0.1),
				innerCornerRadius = UDim.new(0.08),
				innerScale = 0.94,
				thickness = UDim.new(0.12),
			}, {
				-- Title
				title = React.createElement(StyledText, {
					Text = 'Restart World?',
					Size = UDim2.fromScale(0.9, 0.35),
					Position = UDim2.fromScale(0.5, 0.25),
					AnchorPoint = Vector2.new(0.5, 0.5),
					TextXAlignment = Enum.TextXAlignment.Center,
					Thickness = UDim.new(0.3),
				}),
				-- Yes button
				yesBtn = React.createElement(StyledButton, {
					Size = UDim2.fromScale(0.35, 0.45),
					Position = UDim2.fromScale(0.28, 0.7),
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = 1001,
					onClick = function()
						setRestartConfirm(false)
						net.do_restart_world:FireServer()
					end,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Color3.fromRGB(80, 200, 80),
						color2 = Color3.fromRGB(50, 170, 50),
						cornerRadius = UDim.new(0.2),
						innerCornerRadius = UDim.new(0.15),
						innerScale = 0.9,
						thickness = UDim.new(0.25),
					}, {
						React.createElement(StyledText, {
							Text = 'YES',
							Size = UDim2.fromScale(0.9, 0.7),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.4),
						}),
					}),
				}),
				-- No button
				noBtn = React.createElement(StyledButton, {
					Size = UDim2.fromScale(0.35, 0.45),
					Position = UDim2.fromScale(0.72, 0.7),
					AnchorPoint = Vector2.new(0.5, 0.5),
					ZIndex = 1001,
					onClick = function()
						setRestartConfirm(false)
					end,
				}, {
					React.createElement(StyledFrame, {
						Size = UDim2.fromScale(1, 1),
						color1 = Color3.fromRGB(200, 80, 80),
						color2 = Color3.fromRGB(170, 50, 50),
						cornerRadius = UDim.new(0.2),
						innerCornerRadius = UDim.new(0.15),
						innerScale = 0.9,
						thickness = UDim.new(0.25),
					}, {
						React.createElement(StyledText, {
							Text = 'NO',
							Size = UDim2.fromScale(0.9, 0.7),
							Position = UDim2.fromScale(0.5, 0.5),
							AnchorPoint = Vector2.new(0.5, 0.5),
							TextXAlignment = Enum.TextXAlignment.Center,
							Thickness = UDim.new(0.4),
						}),
					}),
				}),
			}),
		}),

		if openMenu == 1 then
			React.createElement(WorldsApp, {onExit = toggleMenu(1)})
		elseif openMenu == 2 then
			React.createElement(SpinsApp, {onExit = toggleMenu(2)})
		elseif openMenu == 3 then
			React.createElement(TrollsApp, {onExit = toggleMenu(3)})
		elseif openMenu == 4 then
			React.createElement(KartSelectApp, {onExit = toggleMenu(4)})
		elseif openMenu == 7 then
			React.createElement(GroupApp, {onExit = toggleMenu(7)})
		elseif openMenu == 5 or openMenu == 6 then
			-- Combined rewards panel (both daily and playtime in one)
			React.createElement(TimeRewardsApp, {onExit = toggleMenu(openMenu)})
		elseif openMenu == 8 then
			React.createElement(ShopApp, {onExit = toggleMenu(8)})
		else nil
	})
end

print("[MenuApp] Module loaded successfully!")
return menuApp
