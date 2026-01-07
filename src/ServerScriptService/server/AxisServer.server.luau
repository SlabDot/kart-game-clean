local ReplicatedStorage = game:GetService('ReplicatedStorage').shared
local src = script.Parent

local Axis = require(ReplicatedStorage.dependencies.Axis)
local Providers = src.Providers

local Components = src.Components
for _,module in src.Components:GetChildren() do
	task.spawn(require, module)
end
print('components started')

for _,module in ipairs(src.Providers:GetChildren()) do
	local provider = require(module)
	provider.AxisName = module.Name
	Axis:AddProvider(provider)
end

Axis:Start()
print('axis started')