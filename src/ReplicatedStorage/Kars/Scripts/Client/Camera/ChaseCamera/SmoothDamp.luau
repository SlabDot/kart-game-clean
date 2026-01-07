--[[
	SmoothDamp - Critically Damped Spring Smoothing

	Industry-standard smoothing used by Unity, Mario Kart, GTA, etc.
	- Frame-rate independent
	- No overshoot (critically damped)
	- Tracks velocity for smooth acceleration/deceleration

	Based on Game Programming Gems 4: "Critically Damped Ease-In/Ease-Out Smoothing"
]]

local SmoothDamp = {}

--[[
	Smooth a number value toward a target.

	@param current: Current value
	@param target: Target value
	@param velocityRef: Table with .value field (modified in place)
	@param smoothTime: Approximate time to reach target (seconds)
	@param deltaTime: Frame delta time
	@param maxSpeed: Optional maximum speed (default: math.huge)
	@return New smoothed value
]]
function SmoothDamp.number(
	current: number,
	target: number,
	velocityRef: { value: number },
	smoothTime: number,
	deltaTime: number,
	maxSpeed: number?
): number
	maxSpeed = maxSpeed or math.huge
	smoothTime = math.max(0.0001, smoothTime)

	local omega = 2.0 / smoothTime
	local x = omega * deltaTime
	local exp = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)

	local change = current - target
	local originalTo = target

	-- Clamp maximum speed
	local maxChange = maxSpeed * smoothTime
	change = math.clamp(change, -maxChange, maxChange)
	target = current - change

	local temp = (velocityRef.value + omega * change) * deltaTime
	velocityRef.value = (velocityRef.value - omega * temp) * exp
	local output = target + (change + temp) * exp

	-- Prevent overshooting
	if (originalTo - current) * (output - originalTo) > 0 then
		output = originalTo
		velocityRef.value = (output - originalTo) / deltaTime
	end

	return output
end

--[[
	Smooth an angle value toward a target (handles wrap-around).

	@param current: Current angle in radians
	@param target: Target angle in radians
	@param velocityRef: Table with .value field (modified in place)
	@param smoothTime: Approximate time to reach target (seconds)
	@param deltaTime: Frame delta time
	@return New smoothed angle
]]
function SmoothDamp.angle(
	current: number,
	target: number,
	velocityRef: { value: number },
	smoothTime: number,
	deltaTime: number
): number
	-- Find shortest path around the circle
	local diff = target - current

	-- Wrap to -pi..pi
	while diff > math.pi do
		diff = diff - math.pi * 2
	end
	while diff < -math.pi do
		diff = diff + math.pi * 2
	end

	-- Smooth toward current + wrapped difference
	return SmoothDamp.number(current, current + diff, velocityRef, smoothTime, deltaTime)
end

--[[
	Smooth a Vector3 value toward a target.

	@param current: Current Vector3
	@param target: Target Vector3
	@param velocityRef: Table with .x, .y, .z fields (each has .value)
	@param smoothTime: Approximate time to reach target (seconds)
	@param deltaTime: Frame delta time
	@return New smoothed Vector3
]]
function SmoothDamp.vector3(
	current: Vector3,
	target: Vector3,
	velocityRef: { x: { value: number }, y: { value: number }, z: { value: number } },
	smoothTime: number,
	deltaTime: number
): Vector3
	return Vector3.new(
		SmoothDamp.number(current.X, target.X, velocityRef.x, smoothTime, deltaTime),
		SmoothDamp.number(current.Y, target.Y, velocityRef.y, smoothTime, deltaTime),
		SmoothDamp.number(current.Z, target.Z, velocityRef.z, smoothTime, deltaTime)
	)
end

--[[
	Create a velocity reference for a number.
]]
function SmoothDamp.newNumberVelocity(): { value: number }
	return { value = 0 }
end

--[[
	Create a velocity reference for a Vector3.
]]
function SmoothDamp.newVector3Velocity(): { x: { value: number }, y: { value: number }, z: { value: number } }
	return {
		x = { value = 0 },
		y = { value = 0 },
		z = { value = 0 },
	}
end

return SmoothDamp
