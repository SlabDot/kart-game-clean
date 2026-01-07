--[[
	badges.luau

	Badge IDs for the game. Used by CheckpointProvider and DataService
	to award badges for checkpoints, wins, and milestones.
]]

local badges = {
	-- Welcome badge (awarded on first join)
	welcome = 2436968055223764,

	-- World 1 (Hill Climb) winner badge - awarded when completing first world
	world1_winner = 3243431999810044,

	-- Per-world checkpoint badges
	checkpoints = {
		-- World 1 (Hill Climb) - uses existing checkpoint badges
		hill_climb = {
			[1] = 4172944857889596,
			[2] = 3660605278363891,
			[3] = 1690714410983564,
			[4] = 1776945917010617,
		},
		-- World 2 (Spiral) - new checkpoint badges
		spiral = {
			[1] = 1021043548614383,
			[2] = 1216365592711429,
			[3] = 4168364101754661,
			[4] = 4091085027337530,
			[5] = 1296954890452373,
			[6] = 3600590656630144,
			[7] = 2888251267819269,
			[8] = 2765703063547560,
		},
	},

	-- Winner badge (awarded on completing a race in world 2+)
	winner = 56803422161957,

	-- Win milestone badges
	wins = {
		[2] = 2095960857162009,
		[5] = 4350741268562356,
		[10] = 253311133261424,
		[20] = 1529916573203269,
		[100] = 1945752388011967,
	},
}

-- Name lookup by badge ID (for logging)
badges.names = {
	[2436968055223764] = "Welcome",
	-- World 1 checkpoints
	[4172944857889596] = "Hill Climb Checkpoint 1",
	[3660605278363891] = "Hill Climb Checkpoint 2",
	[1690714410983564] = "Hill Climb Checkpoint 3",
	[1776945917010617] = "Hill Climb Checkpoint 4",
	-- World 1 winner
	[3243431999810044] = "Hill Climb Winner",
	-- World 2 checkpoints
	[1021043548614383] = "Spiral Checkpoint 1",
	[1216365592711429] = "Spiral Checkpoint 2",
	[4168364101754661] = "Spiral Checkpoint 3",
	[4091085027337530] = "Spiral Checkpoint 4",
	[1296954890452373] = "Spiral Checkpoint 5",
	[3600590656630144] = "Spiral Checkpoint 6",
	[2888251267819269] = "Spiral Checkpoint 7",
	[2765703063547560] = "Spiral Checkpoint 8",
	-- Winner & milestones
	[56803422161957] = "Winner",
	[2095960857162009] = "2 Wins",
	[4350741268562356] = "5 Wins",
	[253311133261424] = "10 Wins",
	[1529916573203269] = "20 Wins",
	[1945752388011967] = "100 Wins",
}

-- Helper to get badge name
function badges.getName(badgeId: number): string
	return badges.names[badgeId] or tostring(badgeId)
end

return badges
