--[[
	ConstraintUpdater.luau

	Updates physics constraints from kart attributes.
	No defaults - reads everything from the kart.
]]

local ConstraintUpdater = {}

function ConstraintUpdater.init(car: Model)
	local engine = car:FindFirstChild("Engine")
	local steering = car:FindFirstChild("Steering")
	local suspension = car:FindFirstChild("Suspension")
	local antiRoll = car:FindFirstChild("AntiRoll")
	local redress = car:FindFirstChild("Redress")

	local function updateSuspension()
		if not suspension or not engine then return end

		local frontLength = suspension:GetAttribute("frontSuspensionLength")
		local frontStiffness = suspension:GetAttribute("frontSuspensionStiffness")
		local frontDamping = suspension:GetAttribute("frontSuspensionDamping")
		local rearLength = suspension:GetAttribute("rearSuspensionLength")
		local rearStiffness = suspension:GetAttribute("rearSuspensionStiffness")
		local rearDamping = suspension:GetAttribute("rearSuspensionDamping")
		local frontCamber = suspension:GetAttribute("frontCamber") or 0
		local rearCamber = suspension:GetAttribute("rearCamber") or 0

		local frSusp = suspension:FindFirstChild("WheelFRSuspension")
		local flSusp = suspension:FindFirstChild("WheelFLSuspension")
		local rrSusp = suspension:FindFirstChild("WheelRRSuspension")
		local rlSusp = suspension:FindFirstChild("WheelRLSuspension")

		if frSusp and frontLength then
			frSusp.FreeLength = frontLength
			frSusp.Stiffness = frontStiffness
			frSusp.Damping = frontDamping
		end
		if flSusp and frontLength then
			flSusp.FreeLength = frontLength
			flSusp.Stiffness = frontStiffness
			flSusp.Damping = frontDamping
		end
		if rrSusp and rearLength then
			rrSusp.FreeLength = rearLength
			rrSusp.Stiffness = rearStiffness
			rrSusp.Damping = rearDamping
		end
		if rlSusp and rearLength then
			rlSusp.FreeLength = rearLength
			rlSusp.Stiffness = rearStiffness
			rlSusp.Damping = rearDamping
		end

		-- Camber
		local frMotor = engine:FindFirstChild("WheelFRMotor")
		local flMotor = engine:FindFirstChild("WheelFLMotor")
		local rrMotor = engine:FindFirstChild("WheelRRMotor")
		local rlMotor = engine:FindFirstChild("WheelRLMotor")

		if frMotor then frMotor.InclinationAngle = 90 + frontCamber end
		if flMotor then flMotor.InclinationAngle = 90 + frontCamber end
		if rrMotor then rrMotor.InclinationAngle = 90 + rearCamber end
		if rlMotor then rlMotor.InclinationAngle = 90 + rearCamber end
	end

	local function updateAntiRoll()
		if not antiRoll then return end

		local frontStiffness = antiRoll:GetAttribute("frontAntiRollBarStiffness")
		local frontDamping = antiRoll:GetAttribute("frontAntiRollBarDamping")
		local rearStiffness = antiRoll:GetAttribute("rearAntiRollBarStiffness")
		local rearDamping = antiRoll:GetAttribute("rearAntiRollBarDamping")

		local frBar = antiRoll:FindFirstChild("AntiRollBarFR")
		local flBar = antiRoll:FindFirstChild("AntiRollBarFL")
		local rrBar = antiRoll:FindFirstChild("AntiRollBarRR")
		local rlBar = antiRoll:FindFirstChild("AntiRollBarRL")

		if frBar and frontStiffness then
			frBar.Stiffness = frontStiffness
			frBar.Damping = frontDamping
		end
		if flBar and frontStiffness then
			flBar.Stiffness = frontStiffness
			flBar.Damping = frontDamping
		end
		if rrBar and rearStiffness then
			rrBar.Stiffness = rearStiffness
			rrBar.Damping = rearDamping
		end
		if rlBar and rearStiffness then
			rlBar.Stiffness = rearStiffness
			rlBar.Damping = rearDamping
		end
	end

	local function updateSteering()
		if not steering then return end

		local length = steering:GetAttribute("steeringRackLength")
		local responsiveness = steering:GetAttribute("steeringRackResponsiveness")
		local speed = steering:GetAttribute("steeringRackSpeed")
		local maxForce = steering:GetAttribute("steeringRackMaxForce")

		local rack = steering:FindFirstChild("SteeringRack")
		if rack and length then
			rack.UpperLimit = length
			rack.LowerLimit = -length
			rack.LinearResponsiveness = responsiveness
			rack.Speed = speed
			rack.ServoMaxForce = maxForce
		end
	end

	local function updateRedress()
		if not redress then return end

		local maxTorque = redress:GetAttribute("redressMaxTorque")
		local responsiveness = redress:GetAttribute("redressResponsiveness")

		local orientation = redress:FindFirstChild("RedressOrientation")
		if orientation and maxTorque then
			orientation.MaxTorque = maxTorque
			orientation.Responsiveness = responsiveness
		end
	end

	-- Connect attribute changes
	if suspension then suspension.AttributeChanged:Connect(updateSuspension) end
	if antiRoll then antiRoll.AttributeChanged:Connect(updateAntiRoll) end
	if steering then steering.AttributeChanged:Connect(updateSteering) end
	if redress then redress.AttributeChanged:Connect(updateRedress) end

	-- Initial update
	updateSuspension()
	updateAntiRoll()
	updateSteering()
	updateRedress()
end

return ConstraintUpdater
