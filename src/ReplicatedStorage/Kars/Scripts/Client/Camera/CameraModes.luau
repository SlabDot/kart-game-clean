local CurrentCar = require(script.Parent.Parent.CurrentCar)

-- CameraModes returns parameters that are evaluated at runtime using CurrentCar
-- Some parameters reference attachments on the chassis, which need to be accessed dynamically
local CameraModes = {
	-- Default: close chase camera (follows the car nicely)
	{
		module = "ChaseCamera",
		parameters = {
			height = 10,
			distance = 16,
		},
	},
	-- Far chase camera
	{
		module = "ChaseCamera",
		parameters = {
			height = 9,
			distance = 22,
		},
	},
	{
		module = "InteriorCamera",
		getParameters = function()
			local chassis = CurrentCar.chassis
			return {
				attachment = chassis and chassis:FindFirstChild("InteriorCameraAttachment"),
				forwardHeadTurnAngle = math.rad(20),
				reverseHeadTurnAngle = -math.rad(140),
			}
		end,
	},
	{
		module = "FixedCamera",
		getParameters = function()
			local chassis = CurrentCar.chassis
			return {
				attachment = chassis and chassis:FindFirstChild("HoodCameraAttachment"),
			}
		end,
	},
}

return CameraModes
