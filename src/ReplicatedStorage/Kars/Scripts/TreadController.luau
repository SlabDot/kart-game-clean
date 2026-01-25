--[[
	TreadController.luau

	Hybrid tread system with:
	- Scrolling texture on top section
	- Physical ground-conforming segments on bottom
	- Rotating wrap meshes around drive/idler wheels
]]

local RunService = game:GetService("RunService")

local GROUND_RAY_DISTANCE = 3
local SEGMENT_SMOOTH_SPEED = 15 -- How fast segments lerp to ground angle

export type TreadController = {
	track: Model,
	update: (self: TreadController, deltaTime: number, wheelAngularVelocity: number) -> (),
	destroy: (self: TreadController) -> (),
}

local TreadController = {}
TreadController.__index = TreadController

function TreadController.new(track: Model): TreadController
	local self = setmetatable({}, TreadController)

	self.track = track

	-- Get wheel references
	self.driveWheel = track:FindFirstChild("DriveWheel")
	self.idlerWheel = track:FindFirstChild("IdlerWheel")
	self.roadWheel = track:FindFirstChild("RoadWheel")

	-- Get top tread (scrolling texture)
	self.topTread = track:FindFirstChild("TopTread")
	self.topTreadTexture = self.topTread and self.topTread:FindFirstChildOfClass("Texture")

	-- Get bottom segments (ground conforming)
	self.bottomSegments = {}
	local segmentsFolder = track:FindFirstChild("BottomSegments")
	if segmentsFolder then
		for _, segment in segmentsFolder:GetChildren() do
			if segment:IsA("BasePart") then
				table.insert(self.bottomSegments, {
					part = segment,
					baseY = segment.Position.Y,
					baseCFrame = segment.CFrame,
					targetAngle = 0,
					currentAngle = 0,
				})
			end
		end
		-- Sort by Z position (front to back)
		table.sort(self.bottomSegments, function(a, b)
			return a.part.Position.Z > b.part.Position.Z
		end)
	end

	-- Get wheel wraps (rotate with wheels)
	self.driveWrap = track:FindFirstChild("WheelWraps") and track.WheelWraps:FindFirstChild("DriveWrap")
	self.idlerWrap = track:FindFirstChild("WheelWraps") and track.WheelWraps:FindFirstChild("IdlerWrap")

	-- Accumulated rotation for texture scrolling
	self.textureOffset = 0

	-- Raycast params (exclude the vehicle)
	self.rayParams = RaycastParams.new()
	self.rayParams.FilterDescendantsInstances = {track.Parent} -- Exclude whole vehicle
	self.rayParams.FilterType = Enum.RaycastFilterType.Exclude

	return self
end

-- Update the scrolling texture on top tread
function TreadController:_updateTopTread(wheelAngularVelocity: number, deltaTime: number)
	if not self.topTreadTexture then return end

	-- Calculate how much to scroll based on wheel rotation
	-- Adjust the multiplier to match your texture scale
	local scrollSpeed = wheelAngularVelocity * 0.05
	self.textureOffset = self.textureOffset + scrollSpeed * deltaTime

	-- Apply to texture (use OffsetStudsV for vertical scroll, or U for horizontal)
	self.topTreadTexture.OffsetStudsV = self.textureOffset
end

-- Update bottom segments to conform to ground
function TreadController:_updateBottomSegments(deltaTime: number)
	for _, segmentData in self.bottomSegments do
		local part = segmentData.part
		local origin = part.Position + Vector3.new(0, 1, 0) -- Start raycast above the part
		local direction = Vector3.new(0, -GROUND_RAY_DISTANCE, 0)

		local result = workspace:Raycast(origin, direction, self.rayParams)

		if result then
			-- Calculate angle to match ground slope
			local groundNormal = result.Normal
			local forwardDir = part.CFrame.LookVector

			-- Project forward onto ground plane
			local rightDir = forwardDir:Cross(groundNormal).Unit
			local adjustedForward = groundNormal:Cross(rightDir).Unit

			-- Calculate pitch angle from ground normal
			local pitchAngle = math.asin(groundNormal:Dot(forwardDir))
			segmentData.targetAngle = pitchAngle

			-- Smooth interpolation
			segmentData.currentAngle = segmentData.currentAngle +
				(segmentData.targetAngle - segmentData.currentAngle) *
				math.min(deltaTime * SEGMENT_SMOOTH_SPEED, 1)

			-- Apply rotation while keeping position
			local baseCF = segmentData.baseCFrame
			local rotatedCF = baseCF * CFrame.Angles(segmentData.currentAngle, 0, 0)

			-- Also adjust Y position to follow ground
			local yOffset = (result.Position.Y + 0.5) - segmentData.baseY -- 0.5 = half segment height
			rotatedCF = rotatedCF + Vector3.new(0, yOffset * 0.5, 0) -- Dampen Y movement

			part.CFrame = rotatedCF
		else
			-- No ground, return to base position
			segmentData.currentAngle = segmentData.currentAngle +
				(0 - segmentData.currentAngle) *
				math.min(deltaTime * SEGMENT_SMOOTH_SPEED, 1)

			local baseCF = segmentData.baseCFrame
			part.CFrame = baseCF * CFrame.Angles(segmentData.currentAngle, 0, 0)
		end
	end
end

-- Rotate the wrap meshes around drive/idler wheels
function TreadController:_updateWheelWraps(wheelAngularVelocity: number, deltaTime: number)
	local rotationDelta = CFrame.Angles(wheelAngularVelocity * deltaTime, 0, 0)

	if self.driveWrap and self.driveWheel then
		-- Rotate around the drive wheel's axis
		local wheelCenter = self.driveWheel.Position
		local currentCF = self.driveWrap.CFrame
		local offset = currentCF.Position - wheelCenter
		local rotatedOffset = rotationDelta:VectorToWorldSpace(offset)
		self.driveWrap.CFrame = CFrame.new(wheelCenter + rotatedOffset) * (currentCF - currentCF.Position) * rotationDelta
	end

	if self.idlerWrap and self.idlerWheel then
		local wheelCenter = self.idlerWheel.Position
		local currentCF = self.idlerWrap.CFrame
		local offset = currentCF.Position - wheelCenter
		local rotatedOffset = rotationDelta:VectorToWorldSpace(offset)
		self.idlerWrap.CFrame = CFrame.new(wheelCenter + rotatedOffset) * (currentCF - currentCF.Position) * rotationDelta
	end
end

function TreadController:update(deltaTime: number, wheelAngularVelocity: number)
	self:_updateTopTread(wheelAngularVelocity, deltaTime)
	self:_updateBottomSegments(deltaTime)
	self:_updateWheelWraps(wheelAngularVelocity, deltaTime)
end

function TreadController:destroy()
	-- Cleanup if needed
	self.rayParams = nil
end

return TreadController
