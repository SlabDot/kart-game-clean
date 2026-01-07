local Camera = require(script.Parent.Parent.Camera)

local function cycleCameraModeHandler(_, inputState: Enum.UserInputState)
	if inputState == Enum.UserInputState.Begin then
		Camera.cycleCameraModeEvent:Fire()
	end
end

return cycleCameraModeHandler
