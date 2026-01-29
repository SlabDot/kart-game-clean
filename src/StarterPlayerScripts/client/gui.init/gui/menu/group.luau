--[[
	group.luau

	Group join modal - shows group link and rewards for joining
]]

local rs = game:GetService('ReplicatedStorage').shared
local ps = game:GetService('Players')
local GroupService = game:GetService('GroupService')

local React = require(rs.dependencies.ReactLua.React)
local net = require(rs.network)
local globals = require(rs.globals)
local img = require(rs.img)
local karts = require(rs.karts)

local StyledButton = require('../components/styled-button')
local StyledFrame = require('../components/styled-frame')
local StyledText = require('../components/styled-text')

-- Get police kart image
local policeKart = karts.police
local REWARD_IMAGE = policeKart and policeKart.image or img.kart_placeholder

function GroupApp(props: {onExit: () -> ()})
	local inGroup, setInGroup = React.useState(false)
	local claimed, setClaimed = React.useState(false)
	local groupId, setGroupId = React.useState(0)
	local loading, setLoading = React.useState(true)
	local claiming, setClaiming = React.useState(false)

	-- Check group status on mount
	React.useEffect(function()
		globals.editorSafe(nil, function()
			task.spawn(function()
				local result = net.check_group:InvokeServer()
				if result then
					setInGroup(result.inGroup)
					setClaimed(result.claimed)
					setGroupId(result.groupId)
				end
				setLoading(false)
			end)
		end)

		-- Editor fallback
		if globals.isEditor then
			setLoading(false)
		end
	end, {})

	-- Claim reward handler
	local function claimReward()
		if claiming or claimed or not inGroup then return end

		setClaiming(true)
		globals.editorSafe(nil, function()
			task.spawn(function()
				local result = net.claim_group_reward:InvokeServer()
				if result and result.success then
					setClaimed(true)
				end
				setClaiming(false)
			end)
		end)
	end

	-- Open group join prompt
	local function openGroupPage()
		if groupId == 0 then
			warn("[Group] Group ID not set")
			return
		end

		globals.editorSafe(nil, function()
			-- Use GroupService:PromptJoinAsync to prompt group join
			task.spawn(function()
				local success, result = pcall(function()
					return GroupService:PromptJoinAsync(groupId)
				end)

				if success then
					if result == Enum.GroupMembershipStatus.Joined then
						print("[Group] Player joined the group!")
						setInGroup(true)
					elseif result == Enum.GroupMembershipStatus.JoinRequestPending then
						print("[Group] Join request sent")
					elseif result == Enum.GroupMembershipStatus.AlreadyMember then
						print("[Group] Already a member")
						setInGroup(true)
					else
						print("[Group] Did not join or not eligible")
					end
				else
					warn("[Group] Could not prompt group join:", result)
				end

				-- Refresh group status after prompt
				task.delay(1, function()
					local serverResult = net.check_group:InvokeServer()
					if serverResult then
						setInGroup(serverResult.inGroup)
						setClaimed(serverResult.claimed)
					end
				end)
			end)
		end)
	end

	return React.createElement('Frame', {
		key = 'root',
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromScale(0.7, 0.6),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		-- Main frame
		React.createElement(StyledFrame, {
			Size = UDim2.fromScale(1, 1),
			color1 = Color3.new(0.15, 0.4, 0.7),
			color2 = Color3.new(0.1, 0.25, 0.5),
			cornerRadius = UDim.new(0.05),
			innerCornerRadius = UDim.new(0.05),
			innerScale = 0.97,
			thickness = UDim.new(0.1)
		}, {
			-- Exit button
			exit = React.createElement(StyledButton, {
				SizeConstraint = Enum.SizeConstraint.RelativeYY,
				Size = UDim2.fromScale(0.1, 0.1),
				Position = UDim2.fromScale(1, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Rotation = 45,
				onClick = props.onExit
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = Color3.new(1, 0.26, 0.26),
					color2 = Color3.new(1, 0.26, 0.26),
					thickness = UDim.new(1),
					cornerRadius = UDim.new(0.2),
					innerCornerRadius = UDim.new(0.2),
					innerScale = 0.8
				}, {
					React.createElement(StyledText, {
						Size = UDim2.fromScale(1, 1),
						Text = 'X',
						Rotation = -45,
						Thickness = UDim.new(0.7)
					})
				})
			}),

			-- Title
			title = React.createElement(StyledText, {
				Size = UDim2.fromScale(0.8, 0.12),
				Position = UDim2.fromScale(0.5, 0.08),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Text = 'JOIN OUR GROUP!',
				TextXAlignment = Enum.TextXAlignment.Center,
				Thickness = UDim.new(0.5),
			}),

			-- Subtitle
			subtitle = React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.8, 0.08),
				Position = UDim2.fromScale(0.5, 0.18),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = 'Join for a FREE reward!',
				TextColor3 = Color3.new(1, 1, 0.7),
				TextScaled = true,
				Font = Enum.Font.GothamBold,
			}),

			-- Reward display
			rewardFrame = React.createElement('Frame', {
				Size = UDim2.fromScale(0.35, 0.45),
				Position = UDim2.fromScale(0.5, 0.48),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.new(0.2, 0.2, 0.3),
				BackgroundTransparency = 0.3,
			}, {
				React.createElement('UICorner', {
					CornerRadius = UDim.new(0.1),
				}),
				React.createElement('UIStroke', {
					Thickness = 3,
					Color = Color3.new(1, 0.85, 0),
				}),

				-- Reward image
				image = React.createElement('ImageLabel', {
					Size = UDim2.fromScale(0.8, 0.65),
					Position = UDim2.fromScale(0.5, 0.4),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Image = REWARD_IMAGE,
				}),

				-- Reward label
				label = React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.9, 0.2),
					Position = UDim2.fromScale(0.5, 0.88),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = 'Police Mobile',
					TextColor3 = Color3.new(1, 0.85, 0),
					TextScaled = true,
					Font = Enum.Font.GothamBold,
				}),

				-- FREE tag
				freeTag = React.createElement('TextLabel', {
					Size = UDim2.fromScale(0.4, 0.15),
					Position = UDim2.fromScale(0.5, 0.08),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundColor3 = Color3.new(0, 0.8, 0.2),
					Text = 'FREE!',
					TextColor3 = Color3.new(1, 1, 1),
					TextScaled = true,
					Font = Enum.Font.GothamBold,
				}, {
					React.createElement('UICorner', {
						CornerRadius = UDim.new(0.3),
					}),
				}),
			}),

			-- Status / Action button
			actionButton = React.createElement(StyledButton, {
				Size = UDim2.fromScale(0.5, 0.12),
				Position = UDim2.fromScale(0.5, 0.82),
				AnchorPoint = Vector2.new(0.5, 0.5),
				onClick = if claimed then nil elseif inGroup then claimReward else openGroupPage,
			}, {
				React.createElement(StyledFrame, {
					Size = UDim2.fromScale(1, 1),
					color1 = if claimed then Color3.new(0.5, 0.5, 0.5)
						elseif inGroup then Color3.new(0.2, 0.8, 0.2)
						else Color3.new(0.2, 0.6, 1),
					color2 = if claimed then Color3.new(0.4, 0.4, 0.4)
						elseif inGroup then Color3.new(0.15, 0.6, 0.15)
						else Color3.new(0.15, 0.45, 0.8),
					cornerRadius = UDim.new(0.2),
					innerCornerRadius = UDim.new(0.15),
					innerScale = 0.9,
					thickness = UDim.new(0.25),
				}, {
					React.createElement(StyledText, {
						Size = UDim2.fromScale(0.9, 0.7),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Text = if loading then 'Loading...'
							elseif claimed then 'CLAIMED!'
							elseif claiming then 'Claiming...'
							elseif inGroup then 'CLAIM REWARD'
							else 'JOIN GROUP',
						TextXAlignment = Enum.TextXAlignment.Center,
						Thickness = UDim.new(0.4),
					})
				})
			}),

			-- Instructions
			instructions = React.createElement('TextLabel', {
				Size = UDim2.fromScale(0.8, 0.06),
				Position = UDim2.fromScale(0.5, 0.93),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = if inGroup and not claimed then 'Click to claim your free kart!'
					elseif not inGroup then 'Join our Roblox group to unlock!'
					else 'Thank you for joining!',
				TextColor3 = Color3.new(0.8, 0.8, 0.8),
				TextScaled = true,
				Font = Enum.Font.Gotham,
			}),
		})
	})
end

return GroupApp
