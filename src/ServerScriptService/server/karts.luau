--!strict
local rs = game:GetService('ReplicatedStorage')
local ss = game:GetService('ServerStorage')
local karts = require(rs.shared.karts)
local folder = ss.karts

export type ServerKartInfo = karts.SharedKartInfo & {model: Model}

local t: {[string]: ServerKartInfo} = {}

for k, v in pairs(karts) do
	local modelName = 'kart_'..v.id
	local model = folder:FindFirstChild(modelName)

	if model then
		local info = v :: ServerKartInfo
		info.model = model
		t[k] = v
	else
		-- Skip karts without models (reward karts may not have models yet)
		warn("[Karts] Model not found: " .. modelName .. " - skipping")
	end
end

return t