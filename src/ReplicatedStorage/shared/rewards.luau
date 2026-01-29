local function calc_percent<T>(t: T & {})
	local new: typeof(t) = {}

	local f_total = 0
	for _, n in t do f_total += n end

	for k, w in t do
		new[k] = math.round((w/f_total) * 100)
	end

	return new
end

--[[
	═══════════════════════════════════════════════════════════════
	TIMED REWARDS CONFIG - Change these values to adjust timing
	═══════════════════════════════════════════════════════════════
	Times are in MINUTES
]]
local TIMED_REWARDS_CONFIG = {
	times = {1, 5, 7, 15, 25, 35, 50, 60, 70, 80, 90, 100},  -- Time required for each reward (in minutes)
}

local spin_weights = {--frequency
	spin		= 60,
	revive		= 40,
	none		= 60,
	savepoint 	= 15,
}

local dailyRewards = {
	[1] = {
		["Cash"] = 500;
	};
	[2] = {
		["Car"] = "offRoad";
	};
	[3] = {
		["Spin"] = 2;
	};
	[4] = {
		["Troll"] = 1;
	};
	[5] = {
		["Revive"] = 2;
	};
	[6] = {
		["Cash"] = 5000;
		["Skip"] = 3;
	};
	[7] = {
		["Car"] = "Airplane";
	};
}

-- Timed rewards use times from TIMED_REWARDS_CONFIG above
local timedRewards = {
	[1] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[1];
		["Cash"] = 500;
	};
	[2] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[2];
		["Spin"] = 1;
	};
	[3] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[3];
		["Skip"] = 1;
	};
	[4] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[4];
		["Cash"] = 1000;
	};
	[5] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[5];
		["Revive"] = 1;
	};
	[6] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[6];
		["Troll"] = 1;  -- Fling Troll
	};
	[7] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[7];
		["Car"] = "offroad";  -- Off-Road kart
	};
	[8] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[8];
		["Cash"] = 2500;
	};
	[9] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[9];
		["Jumpscare"] = 1;  -- JumpScare Troll
	};
	[10] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[10];
		["Revive"] = 2;
	};
	[11] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[11];
		["Cash"] = 10000;
	};
	[12] = {
		["Time"] = TIMED_REWARDS_CONFIG.times[12];
		["Car"] = "Aqua";  -- Aqua kart (final reward)
	};
}

return {
	spins = {
		weights = spin_weights,
		rarities = calc_percent(spin_weights)
	};
	dailyRewards = dailyRewards;
	timedRewards = timedRewards;
	timedRewardsConfig = TIMED_REWARDS_CONFIG;  -- Export config for easy access
}