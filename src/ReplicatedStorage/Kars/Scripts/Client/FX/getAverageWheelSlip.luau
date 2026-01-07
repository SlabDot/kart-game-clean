local car = script.Parent.Parent.Parent.Parent
local chassis = car.Chassis
local wheelsFolder = car.Wheels

local wheels = {
	wheelsFolder.WheelFR.Wheel,
	wheelsFolder.WheelFL.Wheel,
	wheelsFolder.WheelRR.Wheel,
	wheelsFolder.WheelRL.Wheel,
}

-- Use custom wheelRadius attribute if set, otherwise calculate from first wheel
local customRadius = wheelsFolder:GetAttribute("wheelRadius")
local defaultWheelRadius = if customRadius and customRadius > 0 then customRadius else wheels[1].Size.Y / 2

-- Calculate the average amount of slippage of the car's wheels. This will be used to adjust
-- the volume of tire skidding sounds as the car drives.
local function getAverageWheelSlip(): number
	local totalWheelSlip = 0

	local upVector = chassis.CFrame.UpVector

	for _, wheel in wheels do
		local angularVelocity = wheel.AssemblyAngularVelocity
		local linearVelocity = wheel.AssemblyLinearVelocity

		if angularVelocity.Magnitude == 0 then
			local slipAmount = linearVelocity.Magnitude
			totalWheelSlip += slipAmount
			continue
		end

		-- Calculate the target forward velocity based on the wheel's angular velocity
		local targetSpeed = defaultWheelRadius * angularVelocity.Magnitude
		local forward = angularVelocity.Unit:Cross(upVector)
		local targetVelocity = forward * targetSpeed
		-- The slip amount is the difference between the target velocity and the wheel's actual linear velocity
		local slipAmount = (targetVelocity - linearVelocity).Magnitude

		totalWheelSlip += slipAmount
	end

	return totalWheelSlip / #wheels
end

return getAverageWheelSlip
