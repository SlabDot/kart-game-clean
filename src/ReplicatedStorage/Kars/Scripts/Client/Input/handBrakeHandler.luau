local Constants = require(script.Parent.Parent.Parent.Constants)
local CurrentCar = require(script.Parent.Parent.CurrentCar)

local function handBrakeHandler(_, inputState: Enum.UserInputState)
	local inputs = CurrentCar.inputs
	if not inputs then return end

	if inputState == Enum.UserInputState.Begin then
		inputs:SetAttribute(Constants.HAND_BRAKE_INPUT_ATTRIBUTE, true)
	else
		inputs:SetAttribute(Constants.HAND_BRAKE_INPUT_ATTRIBUTE, false)
	end
end

return handBrakeHandler
