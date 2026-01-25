--[[
	KartValidator.luau

	Validates kart models to ensure they have all required parts, attachments, and attributes.
	Run this to diagnose why karts might be NewYearRocketing.
]]

local ServerStorage = game:GetService("ServerStorage")

local KartValidator = {}

-- Required direct children of kart model
local REQUIRED_CHILDREN = {
	"Chassis",
	"DriverSeat",
	"Engine",
	"Inputs",
	"Steering",
	"Wheels",
	"Suspension",
	"Redress",
	"Remotes",
}

-- Optional but recommended children
local OPTIONAL_CHILDREN = {
	"AntiRoll",
	"Animations",
}

-- Required attachments on Chassis
local CHASSIS_ATTACHMENTS = {
	required = {
		"ExitLocationAttachment",
	},
	optional = {
		"InteriorCameraAttachment",  -- Only needed for interior camera mode
		"HoodCameraAttachment",       -- Only needed for fixed camera mode
		"RightNitroEmitterAttachment", -- Only needed for nitro VFX
		"LeftNitroEmitterAttachment",  -- Only needed for nitro VFX
		"DrivePromptAttachment",       -- Only needed if using proximity prompt
	},
}

-- Required wheel structure
local WHEEL_NAMES = {"WheelFR", "WheelFL", "WheelRR", "WheelRL"}

-- Required engine motors
local ENGINE_MOTORS = {"WheelFRMotor", "WheelFLMotor", "WheelRRMotor", "WheelRLMotor"}

-- Required suspension springs
local SUSPENSION_SPRINGS = {"WheelFRSuspension", "WheelFLSuspension", "WheelRRSuspension", "WheelRLSuspension"}

-- Engine attributes (from Controller.luau)
local ENGINE_ATTRIBUTES = {
	"forwardMaxSpeed", "reverseMaxSpeed", "acceleration", "deceleration", "braking",
	"engineSpeedCorrection", "minSpeedTorque", "maxSpeedTorque", "handBrakeTorque",
	"nitroTorque", "nitroTime", "nitroRechargeTime", "nitroMaxSpeed", "nitroAcceleration",
}

-- Wheel attributes (CRITICAL - affects grip and physics)
local WHEEL_ATTRIBUTES = {
	"density", "elasticity", "staticFriction", "kineticFriction", "slipThreshold"
}

-- Suspension attributes (CRITICAL for driving behavior)
local SUSPENSION_ATTRIBUTES = {
	"frontSuspensionLength", "frontSuspensionStiffness", "frontSuspensionDamping",
	"rearSuspensionLength", "rearSuspensionStiffness", "rearSuspensionDamping",
	"frontCamber", "rearCamber"
}

-- AntiRoll attributes (affects stability)
local ANTIROLL_ATTRIBUTES = {
	"frontAntiRollBarDamping", "frontAntiRollBarStiffness",
	"rearAntiRollBarStiffness", "rearAntiRollBarDamping"
}

-- Steering attributes (affects turning)
local STEERING_ATTRIBUTES = {
	"steeringRackLength", "steeringRackResponsiveness",
	"steeringRackSpeed", "steeringRackMaxForce",
	"steeringReduction",  -- From Controller.luau
}

-- Redress attributes (affects flip recovery)
local REDRESS_ATTRIBUTES = {
	"redressMaxTorque", "redressResponsiveness"
}

function KartValidator.validate(kart: Model): {errors: {string}, warnings: {string}}
	local errors = {}
	local warnings = {}

	local function addError(msg)
		table.insert(errors, msg)
	end

	local function addWarning(msg)
		table.insert(warnings, msg)
	end

	-- Check required children
	for _, childName in REQUIRED_CHILDREN do
		if not kart:FindFirstChild(childName) then
			addError("Missing required child: " .. childName)
		end
	end

	-- Check optional children
	for _, childName in OPTIONAL_CHILDREN do
		if not kart:FindFirstChild(childName) then
			addWarning("Missing optional child: " .. childName)
		end
	end

	-- Check Chassis attachments
	local chassis = kart:FindFirstChild("Chassis")
	if chassis then
		for _, attachName in CHASSIS_ATTACHMENTS.required do
			if not chassis:FindFirstChild(attachName) then
				addError("Chassis missing required attachment: " .. attachName)
			end
		end
		for _, attachName in CHASSIS_ATTACHMENTS.optional do
			if not chassis:FindFirstChild(attachName) then
				addWarning("Chassis missing optional attachment: " .. attachName)
			end
		end

		-- Check for Audio folder
		local audio = chassis:FindFirstChild("Audio")
		if not audio then
			addWarning("Chassis missing Audio folder (no sounds)")
		end
	end

	-- Check Wheels structure and attributes
	local wheels = kart:FindFirstChild("Wheels")
	if wheels then
		for _, wheelName in WHEEL_NAMES do
			local wheelFolder = wheels:FindFirstChild(wheelName)
			if not wheelFolder then
				addError("Wheels missing: " .. wheelName)
			else
				local wheelPart = wheelFolder:FindFirstChild("Wheel")
				if not wheelPart then
					addError(wheelName .. " missing 'Wheel' part inside")
				end
			end
		end
		-- Check wheel physics attributes (CRITICAL for grip!)
		for _, attrName in WHEEL_ATTRIBUTES do
			if wheels:GetAttribute(attrName) == nil then
				addError("Wheels missing PHYSICS attribute: " .. attrName .. " (causes weird grip/sliding!)")
			end
		end
	end

	-- Check Engine motors
	local engine = kart:FindFirstChild("Engine")
	if engine then
		for _, motorName in ENGINE_MOTORS do
			if not engine:FindFirstChild(motorName) then
				addError("Engine missing motor: " .. motorName)
			end
		end

		-- Check engine attributes (CRITICAL for driving!)
		for _, attrName in ENGINE_ATTRIBUTES do
			if engine:GetAttribute(attrName) == nil then
				addError("Engine missing PHYSICS attribute: " .. attrName .. " (causes weird driving!)")
			end
		end
	end

	-- Check Suspension springs and attributes
	local suspension = kart:FindFirstChild("Suspension")
	if suspension then
		for _, springName in SUSPENSION_SPRINGS do
			if not suspension:FindFirstChild(springName) then
				addError("Suspension missing: " .. springName)
			end
		end
		-- Check suspension physics attributes (CRITICAL)
		for _, attrName in SUSPENSION_ATTRIBUTES do
			if suspension:GetAttribute(attrName) == nil then
				addError("Suspension missing PHYSICS attribute: " .. attrName .. " (causes weird driving!)")
			end
		end
	end

	-- Check Steering and attributes
	local steering = kart:FindFirstChild("Steering")
	if steering then
		if not steering:FindFirstChild("SteeringRack") then
			addError("Steering missing: SteeringRack")
		end
		-- Check steering physics attributes
		for _, attrName in STEERING_ATTRIBUTES do
			if steering:GetAttribute(attrName) == nil then
				addError("Steering missing PHYSICS attribute: " .. attrName .. " (causes weird turning!)")
			end
		end
	end

	-- Check Redress and attributes
	local redress = kart:FindFirstChild("Redress")
	if redress then
		if not redress:FindFirstChild("RedressOrientation") then
			addError("Redress missing: RedressOrientation")
		end
		-- Check redress physics attributes
		for _, attrName in REDRESS_ATTRIBUTES do
			if redress:GetAttribute(attrName) == nil then
				addError("Redress missing PHYSICS attribute: " .. attrName)
			end
		end
	end

	-- Check Remotes
	local remotes = kart:FindFirstChild("Remotes")
	if remotes then
		if not remotes:FindFirstChild("SetNitroEnabled") then
			addWarning("Remotes missing: SetNitroEnabled (nitro won't replicate)")
		end
	end

	-- Check Inputs attributes
	local inputs = kart:FindFirstChild("Inputs")
	if inputs then
		local inputAttrs = {"keyboardExitKeyCode", "gamepadExitKeyCode"}
		for _, attrName in inputAttrs do
			if inputs:GetAttribute(attrName) == nil then
				addWarning("Inputs missing attribute: " .. attrName)
			end
		end
	end

	-- Check DriverSeat
	local driverSeat = kart:FindFirstChild("DriverSeat")
	if driverSeat then
		if not driverSeat:IsA("VehicleSeat") and not driverSeat:IsA("Seat") then
			addError("DriverSeat is not a Seat or VehicleSeat")
		end
	end

	-- Check Animations (optional)
	local animations = kart:FindFirstChild("Animations")
	if animations then
		if not animations:FindFirstChild("DriveAnimation") then
			addWarning("Animations folder exists but missing DriveAnimation")
		end
	end

	-- Check AntiRoll attributes (if AntiRoll exists)
	local antiRoll = kart:FindFirstChild("AntiRoll")
	if antiRoll then
		-- Check for required constraints
		local antiRollConstraints = {"AntiRollBarFR", "AntiRollBarFL", "AntiRollBarRR", "AntiRollBarRL"}
		for _, constraintName in antiRollConstraints do
			if not antiRoll:FindFirstChild(constraintName) then
				addError("AntiRoll missing constraint: " .. constraintName)
			end
		end
		-- Check physics attributes
		for _, attrName in ANTIROLL_ATTRIBUTES do
			if antiRoll:GetAttribute(attrName) == nil then
				addError("AntiRoll missing PHYSICS attribute: " .. attrName .. " (causes instability!)")
			end
		end
	end

	return {errors = errors, warnings = warnings}
end

function KartValidator.validateAll()
	print("\n" .. string.rep("=", 60))
	print("KART VALIDATOR - Checking all kart models...")
	print(string.rep("=", 60))

	-- Check ServerStorage.Karts
	local kartsFolder = ServerStorage:FindFirstChild("Karts")
	if not kartsFolder then
		warn("No 'Karts' folder found in ServerStorage!")
		return
	end

	local totalErrors = 0
	local totalWarnings = 0

	for _, kart in kartsFolder:GetChildren() do
		if kart:IsA("Model") then
			local result = KartValidator.validate(kart)
			local hasIssues = #result.errors > 0 or #result.warnings > 0

			if hasIssues then
				print("\n[" .. kart.Name .. "]")

				if #result.errors > 0 then
					print("  ERRORS (" .. #result.errors .. "):")
					for _, err in result.errors do
						print("    X " .. err)
					end
					totalErrors += #result.errors
				end

				if #result.warnings > 0 then
					print("  WARNINGS (" .. #result.warnings .. "):")
					for _, warn in result.warnings do
						print("    ! " .. warn)
					end
					totalWarnings += #result.warnings
				end
			else
				print("\n[" .. kart.Name .. "] - OK!")
			end
		end
	end

	print("\n" .. string.rep("=", 60))
	print("SUMMARY: " .. totalErrors .. " errors, " .. totalWarnings .. " warnings")
	if totalErrors > 0 then
		print("Fix ERRORS first - these will cause karts to break!")
	end
	print(string.rep("=", 60) .. "\n")
end

return KartValidator
