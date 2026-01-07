local runs = game:GetService('RunService')

local module = {
	isEditor = not runs:IsRunning(),
	isStudio = runs:IsStudio(),
	isDebug = false,

	-- Admin UserIds for [ADMIN] chat tag
	admins = {
		7425117907,
		1611088659,  -- owner
		265810671,   -- owner
		158174020,   -- helper
	},
}

function module.editorSafe<T>(editorValue: T, callback: () -> T)
	if module.isEditor then return editorValue end
	
	return callback()
end

return module
