--[[
	music.client.luau

	Background music player with shuffle/cycle through playlist.
	Respects the mute toggle from the topbar.
]]

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Music track IDs
local MUSIC_TRACKS = {
	"rbxassetid://73721603843391",
	"rbxassetid://74189412399190",
	"rbxassetid://138725254567030",
	"rbxassetid://89847896977352",
}

local MUSIC_VOLUME = 0.15

-- Create a folder for music in SoundService
local musicFolder = Instance.new("Folder")
musicFolder.Name = "Music"
musicFolder.Parent = SoundService

-- Create the music sound instance
local musicSound = Instance.new("Sound")
musicSound.Name = "BackgroundMusic"
musicSound.Volume = MUSIC_VOLUME
musicSound.Looped = false -- We'll manually cycle tracks
musicSound.Parent = musicFolder

-- Shuffle the playlist
local function shufflePlaylist()
	local shuffled = table.clone(MUSIC_TRACKS)
	for i = #shuffled, 2, -1 do
		local j = math.random(1, i)
		shuffled[i], shuffled[j] = shuffled[j], shuffled[i]
	end
	return shuffled
end

-- Current playlist state
local currentPlaylist = shufflePlaylist()
local currentIndex = 0
local isMuted = false

-- Play next track in playlist
local function playNextTrack()
	currentIndex = currentIndex + 1

	-- If we've played all tracks, reshuffle and start over
	if currentIndex > #currentPlaylist then
		currentPlaylist = shufflePlaylist()
		currentIndex = 1
	end

	local trackId = currentPlaylist[currentIndex]
	musicSound.SoundId = trackId
	musicSound.Volume = isMuted and 0 or MUSIC_VOLUME

	-- Wait for sound to load, skip if it fails (OutOfMemory on low-end devices)
	if not musicSound.IsLoaded then
		local success = pcall(function()
			musicSound.Loaded:Wait()
		end)
		if not success or not musicSound.IsLoaded then
			warn("[Music] Failed to load track, skipping:", trackId)
			task.defer(playNextTrack) -- Try next track
			return
		end
	end

	musicSound:Play()
end

-- When a track ends, play the next one
musicSound.Ended:Connect(function()
	playNextTrack()
end)

-- Export mute control for topbar to use
local MusicPlayer = {}

function MusicPlayer.setMuted(muted: boolean)
	isMuted = muted
	musicSound.Volume = muted and 0 or MUSIC_VOLUME
end

function MusicPlayer.isMuted(): boolean
	return isMuted
end

function MusicPlayer.getSound(): Sound
	return musicSound
end

-- Store in ReplicatedStorage for other scripts to access
local musicModule = Instance.new("BindableEvent")
musicModule.Name = "MusicPlayerControl"
musicModule.Parent = ReplicatedStorage

-- Listen for mute toggle events from topbar
musicModule.Event:Connect(function(action: string, value: any)
	if action == "setMuted" then
		MusicPlayer.setMuted(value)
	end
end)

-- Also set an attribute on the sound for easy checking
musicSound:SetAttribute("Muted", false)
musicSound:GetAttributeChangedSignal("Muted"):Connect(function()
	MusicPlayer.setMuted(musicSound:GetAttribute("Muted"))
end)

-- Start playing!
playNextTrack()
