local RS = game:GetService("ReplicatedStorage")

local UIEffects = require(RS:WaitForChild("Modules"):WaitForChild("UIEffects"))
UIEffects.ApplyButtonHoverScaling(script.Parent)

-- No badge needed - this is the Daily tab button when already viewing DailyRewards
-- The badge for Daily rewards is shown on the TimerRewards panel's DailyButton instead
