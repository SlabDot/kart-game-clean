--[[
	FX.luau

	Handles visual and audio effects for the kart.
	Refactored to be a module that accepts a car reference.

	IMPORTANT: All sounds are cloned to SoundService to prevent network ownership
	from replicating sound state to other clients/server.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

-- script = FX folder, script.Parent = Client, script.Parent.Parent = Scripts
local Scripts = script.Parent.Parent
local Constants = require(Scripts.Constants)

local localPlayer = Players.LocalPlayer

local FX = {}

-- Helper to clone a sound to SoundService for local-only playback
local function cloneToSoundService(sound: Sound, folder: Folder): Sound?
	if not sound then return nil end
	local clone = sound:Clone()
	clone.Parent = folder
	return clone
end

function FX.init(car: Model)
	local driverSeat = car.DriverSeat
	local engine = car.Engine
	local chassis = car.Chassis

	-- Store connections for cleanup
	local connections = {}

	-- Create a folder in SoundService for this kart's sounds (local-only, no network replication)
	local soundFolder = Instance.new("Folder")
	soundFolder.Name = "FX_" .. car.Name
	soundFolder.Parent = SoundService

	-- Audio setup - find original sounds and clone to SoundService
	local audioPlayers = chassis:FindFirstChild("Audio") and chassis.Audio:FindFirstChild("Players")
	local engineStartup, engineShutdown, engineLoop
	local tiresLoop, tiresSlidingLoop
	local nitroStart, nitroStop, nitroLoop

	if audioPlayers then
		local engineAudio = audioPlayers:FindFirstChild("Engine")
		if engineAudio then
			engineStartup = cloneToSoundService(engineAudio:FindFirstChild("EngineStartupPlayer"), soundFolder)
			engineShutdown = cloneToSoundService(engineAudio:FindFirstChild("EngineShutdownPlayer"), soundFolder)
			engineLoop = cloneToSoundService(engineAudio:FindFirstChild("EngineLoopPlayer"), soundFolder)
		end

		local tiresAudio = audioPlayers:FindFirstChild("Tires")
		if tiresAudio then
			tiresLoop = cloneToSoundService(tiresAudio:FindFirstChild("TiresLoopPlayer"), soundFolder)
			tiresSlidingLoop = cloneToSoundService(tiresAudio:FindFirstChild("TiresSlidingLoopPlayer"), soundFolder)
		end

		local nitroAudio = audioPlayers:FindFirstChild("Nitro")
		if nitroAudio then
			nitroStart = cloneToSoundService(nitroAudio:FindFirstChild("NitroStartPlayer"), soundFolder)
			nitroStop = cloneToSoundService(nitroAudio:FindFirstChild("NitroStopPlayer"), soundFolder)
			nitroLoop = cloneToSoundService(nitroAudio:FindFirstChild("NitroLoopPlayer"), soundFolder)
		end
	end

	-- Particle setup (particles stay on the kart - they're visual for everyone)
	local rightNitroEmitter = chassis:FindFirstChild("RightNitroEmitterAttachment")
	local leftNitroEmitter = chassis:FindFirstChild("LeftNitroEmitterAttachment")

	-- Constants for audio
	local ENGINE_VOLUME = engineLoop and engineLoop.Volume or 1
	local ENGINE_VOLUME_STARTUP_TWEEN_TIME = 0.3
	local ENGINE_PLAYBACK_SPEED = engineLoop and engineLoop.PlaybackSpeed or 1
	local ENGINE_PLAYBACK_SPEED_FACTOR = 1 / 80
	local TIRES_VOLUME = tiresLoop and tiresLoop.Volume or 0.5
	local TIRES_VOLUME_FACTOR = 1 / 100
	local TIRES_SLIDING_VOLUME = tiresSlidingLoop and tiresSlidingLoop.Volume or 0.5
	local TIRES_SLIDING_VOLUME_FACTOR = 1 / 80

	-- Mobile optimization: Only update audio every N frames (humans can't perceive 60fps audio changes)
	local AUDIO_UPDATE_INTERVAL = 4 -- ~15fps for audio updates is plenty
	local audioUpdateFrame = 0

	local engineRunning = false
	local nitroEnabled = false

	-- Audio functions
	local function startNitro()
		if nitroEnabled then return end
		nitroEnabled = true

		if nitroStart then nitroStart:Play() end
		if nitroLoop then nitroLoop:Play() end

		-- Enable particle emitters (only for local player's kart visually)
		if rightNitroEmitter then
			for _, emitter in rightNitroEmitter:GetChildren() do
				emitter.Enabled = true
			end
		end
		if leftNitroEmitter then
			for _, emitter in leftNitroEmitter:GetChildren() do
				emitter.Enabled = true
			end
		end
	end

	local function stopNitro()
		if not nitroEnabled then return end
		nitroEnabled = false

		if nitroStop then nitroStop:Play() end
		if nitroLoop then nitroLoop:Stop() end

		-- Disable particle emitters
		if rightNitroEmitter then
			for _, emitter in rightNitroEmitter:GetChildren() do
				emitter.Enabled = false
			end
		end
		if leftNitroEmitter then
			for _, emitter in leftNitroEmitter:GetChildren() do
				emitter.Enabled = false
			end
		end
	end

	local function startupEngine()
		if engineRunning then return end
		engineRunning = true

		if engineStartup then engineStartup:Play() end

		if engineLoop then
			engineLoop.Volume = 0
			engineLoop:Play()

			local tweenInfo = TweenInfo.new(ENGINE_VOLUME_STARTUP_TWEEN_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			local tween = TweenService:Create(engineLoop, tweenInfo, { Volume = ENGINE_VOLUME })
			tween:Play()
		end
	end

	local function shutdownEngine()
		if not engineRunning then return end
		engineRunning = false

		if engineShutdown then engineShutdown:Play() end
		if engineLoop then engineLoop:Stop() end
	end

	-- Event handlers
	local function onOccupantChanged()
		-- Only play sounds for the LOCAL player's kart
		local occupant = driverSeat.Occupant
		if occupant then
			local character = occupant.Parent
			local player = Players:GetPlayerFromCharacter(character)
			if player == localPlayer then
				startupEngine()
			end
		else
			shutdownEngine()
		end
	end

	local function onNitroEnabledChanged()
		local isNitroEnabled = engine:GetAttribute(Constants.NITRO_ENABLED_ATTRIBUTE)
		if isNitroEnabled then
			startNitro()
		else
			stopNitro()
		end
	end

	-- Heartbeat update for audio (throttled for mobile performance)
	local function onHeartbeat(_deltaTime: number)
		if not engineLoop or not tiresLoop or not tiresSlidingLoop then return end

		-- Only update audio every N frames (mobile optimization)
		audioUpdateFrame = audioUpdateFrame + 1
		if audioUpdateFrame < AUDIO_UPDATE_INTERVAL then return end
		audioUpdateFrame = 0

		local chassisVelocity = chassis.AssemblyLinearVelocity
		local localChassisVelocity = chassis.CFrame:VectorToObjectSpace(chassisVelocity)
		local forwardSpeed = math.abs(localChassisVelocity.Z)
		local actualEngineSpeed = engine:GetAttribute(Constants.ENGINE_SPEED_ATTRIBUTE) or 0

		local engineSpeed = math.max(forwardSpeed, actualEngineSpeed)
		local enginePlaybackSpeed = ENGINE_PLAYBACK_SPEED + engineSpeed * ENGINE_PLAYBACK_SPEED_FACTOR
		engineLoop.PlaybackSpeed = enginePlaybackSpeed

		local tiresVolume = TIRES_VOLUME * forwardSpeed * TIRES_VOLUME_FACTOR
		tiresLoop.Volume = tiresVolume

		-- Simple sliding volume based on lateral velocity
		local lateralSpeed = math.abs(localChassisVelocity.X)
		local tiresSlidingVolume = TIRES_SLIDING_VOLUME * lateralSpeed * TIRES_SLIDING_VOLUME_FACTOR
		tiresSlidingLoop.Volume = tiresSlidingVolume
	end

	-- Initialize tire sounds (always playing at volume 0, volume adjusted by speed)
	if tiresLoop then
		tiresLoop.Volume = 0
		tiresLoop:Play()
	end
	if tiresSlidingLoop then
		tiresSlidingLoop.Volume = 0
		tiresSlidingLoop:Play()
	end

	-- Connect events
	table.insert(connections, driverSeat:GetPropertyChangedSignal("Occupant"):Connect(onOccupantChanged))
	table.insert(connections, engine:GetAttributeChangedSignal(Constants.NITRO_ENABLED_ATTRIBUTE):Connect(onNitroEnabledChanged))
	table.insert(connections, RunService.Heartbeat:Connect(onHeartbeat))

	-- Initial state
	onOccupantChanged()
	onNitroEnabledChanged()

	-- Return destroy function for cleanup
	return function()
		-- Disconnect all connections first
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)

		-- Force shutdown engine and nitro (in case occupant change didn't fire)
		shutdownEngine()
		stopNitro()

		-- Stop ALL sounds
		if engineLoop then engineLoop:Stop() end
		if engineStartup then engineStartup:Stop() end
		if engineShutdown then engineShutdown:Stop() end
		if tiresLoop then tiresLoop:Stop() end
		if tiresSlidingLoop then tiresSlidingLoop:Stop() end
		if nitroLoop then nitroLoop:Stop() end
		if nitroStart then nitroStart:Stop() end
		if nitroStop then nitroStop:Stop() end

		-- Destroy the sound folder (removes all cloned sounds)
		if soundFolder then
			soundFolder:Destroy()
		end
	end
end

return FX
