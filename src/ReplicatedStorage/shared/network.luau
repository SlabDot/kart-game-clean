if not game["Run Service"]:IsRunning() then return {} end

local rs = game:GetService('ReplicatedStorage').shared
local net = require(rs.dependencies.Net)
local Signal = require(rs.dependencies.Signal)

return {
	game = {
		report_node = net:RemoteEvent('report_node'), -- Client reports node detection to server
		report_checkpoint = net:RemoteEvent('report_checkpoint'), -- Client reports checkpoint touch to server
		report_win = net:RemoteEvent('report_win'), -- Client reports win zone touch to server
		update_session_time = net:RemoteEvent('update_session_time'), -- Client sends session time to server
	},

	respawn_from_start = net:RemoteEvent('respawn'),
	respawn_from_node = net:RemoteEvent('nodeRespawn'),
	skip_current_node = net:RemoteEvent('nodeSkip'),
	respawn_from_save = net:RemoteEvent('saveRespawn'),

	spawn_car = net:RemoteEvent('spawnCar'),
	set_savepoint = net:RemoteEvent('setSavepoint'),
	
	request_spin = net:RemoteFunction('request_spin'),
	
	prompt_donation = net:RemoteEvent("prompt_donation"),
	
	claim_daily_reward = net:RemoteEvent("claim_daily_reward"),
	claim_timed_reward = net:RemoteEvent("claim_timed_reward"),
	timed_reward_claimed_client = net:RemoteEvent("timed_reward_claimed_client"), -- Server fires this after successful claim
	reset_timed_rewards_client = net:RemoteEvent("reset_timed_rewards_client"),

	troll_target = net:RemoteEvent('trollTarget'),
	push_target = net:RemoteEvent('push_target'),
	jumpscare_target = net:RemoteEvent('jumpscareTarget'),
	jumpscare_client = net:RemoteEvent('jumpscareClient'), -- Server to client for showing jumpscare
	troll_back_client = net:RemoteEvent('trollBackClient'), -- Server to client for troll back option
	
	pick_kart = net:RemoteEvent('pick_kart'),
	buy_kart = net:RemoteEvent('buy_kart'),
	
	world_teleport = net:RemoteEvent('world_teleport'),
	open_worlds_menu = net:RemoteEvent('open_worlds_menu'), -- Server tells client to open worlds menu
	restart_world_confirm = net:RemoteEvent('restart_world_confirm'), -- Server asks client to confirm restart
	do_restart_world = net:RemoteEvent('do_restart_world'), -- Client confirms restart to server

	-- Group
	check_group = net:RemoteFunction('check_group'),
	claim_group_reward = net:RemoteFunction('claim_group_reward'),

	client = {
		kart_zone_enter = Signal.new(),
		openShop = Signal.new(),
		openDailyRewards = Signal.new(),
		openTimedRewards = Signal.new(),
		openVehicleSelection = Signal.new(),
		closeVehicleSelection = Signal.new(),
		closePanel = Signal.new(), -- Fired when any panel close button is clicked
		openGroupModal = Signal.new(),
		timedRewardClaimed = Signal.new(), -- Fired when a timed reward is claimed (requiredTimeSeconds)
	},
	
	-- Win events
	player_won = net:RemoteEvent('playerWon'),
	play_again = net:RemoteEvent('playAgain'),
	go_to_next_world = net:RemoteEvent('goToNextWorld'),

	debug = {
		addRevive = net:RemoteEvent('@debug_addRevive'),
		addSkip = net:RemoteEvent('@debug_addSkip'),
		editConfig = net:RemoteEvent('@debug_config'),
		addSave = net:RemoteEvent('@debug_addSave'),
		addSpin = net:RemoteEvent('@debug_addSpin'),
		nextCheckpoint = net:RemoteEvent('@debug_nextCheckpoint'),
		resetStage = net:RemoteEvent('@debug_resetStage'),
		resetKarts = net:RemoteEvent('@debug_resetKarts'),
		unlockAllKarts = net:RemoteEvent('@debug_unlockAllKarts'),
		-- Shop/pass resets
		resetPasses = net:RemoteEvent('@debug_resetPasses'),
		resetMultipliers = net:RemoteEvent('@debug_resetMultipliers'),
		addCash = net:RemoteEvent('@debug_addCash'),
		-- Reward testing
		resetDailyRewards = net:RemoteEvent('@debug_resetDailyRewards'),
		addDay = net:RemoteEvent('@debug_addDay'),
		addHour = net:RemoteEvent('@debug_addHour'),
		resetTimedRewards = net:RemoteEvent('@debug_resetTimedRewards'),
		setSpeed2x = net:RemoteEvent('@debug_setSpeed2x'),
		setSpeed5x = net:RemoteEvent('@debug_setSpeed5x'),
		-- World testing
		resetWorlds = net:RemoteEvent('@debug_resetWorlds'),
		unlockAllWorlds = net:RemoteEvent('@debug_unlockAllWorlds'),
	}
}
