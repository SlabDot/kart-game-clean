local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("shared")
local net = require(shared.network) 

local UIEffects = require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("UIEffects"))
UIEffects.ApplyButtonHoverScaling(script.Parent)

local _claiming = false
function ClaimAllAvailableDailyRewards(timeoutPerClaimSeconds)
	if _claiming then return 0 end
	_claiming = true

	local click = SoundService:FindFirstChild("buttonclick")
	if click then SoundService:PlayLocalSound(click) end

	local streak = player:GetAttribute("current_join_streak") or 0
	local claimedCount = 0
	local perClaimTimeout = tonumber(timeoutPerClaimSeconds) or 1.5

	for day = 1, 7 do
		if day <= streak then
			local attr = "claimed_daily_rewards_" .. day
			local already = player:GetAttribute(attr) == true
			if not already then
				pcall(function()
					net.claim_daily_reward:FireServer(day)
				end)

				local deadline = os.clock() + perClaimTimeout
				repeat
					local sig = player:GetAttributeChangedSignal(attr)
					local remaining = deadline - os.clock()
					if remaining <= 0 then break end
					sig:Wait()
				until player:GetAttribute(attr) == true

				if player:GetAttribute(attr) == true then
					claimedCount += 1
				end
			end
		end
	end

	_claiming = false
	return claimedCount
end

local claimButton = script.Parent

claimButton.Activated:Connect(function()
	claimButton.AutoButtonColor = false
	claimButton.Active = false
	
	print'test'

	local claimed = ClaimAllAvailableDailyRewards(1.5)

	claimButton.Active = true
	claimButton.AutoButtonColor = true
end)
