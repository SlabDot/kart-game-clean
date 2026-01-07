local runs = game:GetService('RunService')
local sns = game:GetService('SoundService')

local isClient = runs:IsClient()

local module = {
	music = {},
	sfx = {
		-- mouse_down = 'rbxassetid://6976440355', -- TODO: enable later, asset broken
		mouse_up = 'rbxassetid://6976441148',
		pop = 'rbxassetid://8755541422',
		collect = 'rbxassetid://7772692875'
	},
}

local cache: {[string]: Sound} = {}

local function getSound(id: string)
	local inst = cache[id]
	
	if not inst then
		inst = Instance.new('Sound', sns)
		inst.SoundId = id
		cache[id] = inst
		inst.Name = id
	end
	
	return inst
end

function module.PlayLocalSound(id: string, volume: number?)
	volume = volume or 1
	assert(isClient, 'err: this is a client function')
	local inst = getSound(id)

	inst.Volume = volume
	sns:PlayLocalSound(inst)
end

function module.PlayLocalSoundRandomizePitch(id: string, epsilon: number?, volume: number?)
	local inst = getSound(id)
	local pitch = inst:FindFirstChildOfClass('PitchShiftSoundEffect')
	
	if not pitch then
		pitch = Instance.new('PitchShiftSoundEffect', inst)
	end
	
	epsilon = math.clamp(epsilon or 0.1, 0, 1)
	
	local ran: number
	do
		local min = 1 - epsilon
		local max = 1 + epsilon
		
		ran = math.random() * (max - min) + min
	end
	
	pitch.Octave = ran
	module.PlayLocalSound(id, volume)
end


return module
