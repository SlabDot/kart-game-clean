local rs = game:GetService('ReplicatedStorage').shared
local uis = game:GetService('UserInputService')
local RunService = game:GetService('RunService')
local Stats = game:GetService('Stats')
local Players = game:GetService('Players')
local globals = require(rs.globals)
if not globals.isStudio or not globals.isDebug then return end

local Iris = require(rs.dependencies.Iris).Init()
local network = require(rs.network)

-- Performance tracking state (using actual Stats service properties)
local perfStats = {
	lastUpdate = 0,
	instanceCount = 0,
}

-- Update stats on Heartbeat
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - perfStats.lastUpdate > 0.25 then
		perfStats.lastUpdate = now

		-- Instance count in PlayerGui
		local player = Players.LocalPlayer
		if player and player.PlayerGui then
			local count = 0
			for _ in player.PlayerGui:GetDescendants() do
				count = count + 1
			end
			perfStats.instanceCount = count
		end
	end
end)

-- Q key to skip to next checkpoint
print("[Debug] Q keybind registered")
uis.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Q then
		print("[Debug] Q pressed - firing nextCheckpoint")
		network.debug.nextCheckpoint:FireServer()
	end
end)

Iris:Connect(function()
	-- Performance Monitor Window
	Iris.Window({'Performance Monitor', [Iris.Args.Window.NoClose] = true})
	do
		-- FPS from FrameTime property (Stats service)
		local frameTime = Stats.FrameTime
		local fps = frameTime > 0 and math.floor(1 / frameTime) or 0
		Iris.Text({string.format("FPS: %d (%.2fms)", fps, frameTime * 1000)})
		Iris.Text({string.format("Memory: %.2f MB", Stats:GetTotalMemoryUsageMb())})
		Iris.Text({string.format("GUI Instances: %d", perfStats.instanceCount)})

		Iris.Separator()

		-- Frame time breakdown (Stats service properties)
		Iris.Text({"Frame Time Breakdown:"})
		Iris.Text({string.format("  Render CPU: %.2fms", Stats.RenderCPUFrameTime * 1000)})
		local gpu = Stats.RenderGPUFrameTime * 1000
		Iris.Text({string.format("  Render GPU: %s", gpu == gpu and string.format("%.2fms", gpu) or "N/A")})
		Iris.Text({string.format("  Physics: %.2fms", Stats.PhysicsStepTime * 1000)})
		Iris.Text({string.format("  Heartbeat: %.2fms", Stats.HeartbeatTime * 1000)})

		Iris.Separator()

		-- Rendering stats
		Iris.Text({"Rendering:"})
		Iris.Text({string.format("  Draw Calls: %d", Stats.SceneDrawcallCount)})
		Iris.Text({string.format("  Triangles: %d", Stats.SceneTriangleCount)})
		Iris.Text({string.format("  Primitives: %d", Stats.PrimitivesCount)})

		Iris.Separator()

		-- Memory breakdown
		Iris.Text({"Memory (>1MB):"})
		if Stats.MemoryTrackingEnabled then
			for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
				local mem = Stats:GetMemoryUsageMbForTag(tag)
				if mem > 1 then
					Iris.Text({string.format("  %s: %.1f MB", tag.Name, mem)})
				end
			end
		else
			Iris.Text({"  (tracking disabled)"})
		end

		Iris.Separator()

		-- Actions
		if Iris.Button({'Log All Stats'}).clicked() then
			print("=== Performance Stats ===")
			print(string.format("FPS: %d (%.2fms)", fps, frameTime * 1000))
			print(string.format("Memory: %.2f MB", Stats:GetTotalMemoryUsageMb()))
			print(string.format("GUI Instances: %d", perfStats.instanceCount))
			print("--- Frame Time ---")
			print(string.format("  Render CPU: %.2fms", Stats.RenderCPUFrameTime * 1000))
			print(string.format("  Render GPU: %.2fms", Stats.RenderGPUFrameTime * 1000))
			print(string.format("  Physics: %.2fms", Stats.PhysicsStepTime * 1000))
			print(string.format("  Heartbeat: %.2fms", Stats.HeartbeatTime * 1000))
			print("--- Rendering ---")
			print(string.format("  Draw Calls: %d", Stats.SceneDrawcallCount))
			print(string.format("  Triangles: %d", Stats.SceneTriangleCount))
			print("========================")
		end
	end
	Iris.End()

	Iris.Window({'debug menu'})
	do
		if Iris.Button({'Reset'}).clicked() then
			network.respawn_from_start:FireServer()
		end
		
		if Iris.Button({'Respawn from Save'}).clicked() then
			network.respawn_from_save:FireServer()
		end
		
		Iris.SameLine()
		do
			if Iris.Button({'UseRevive'}).clicked() then
				network.respawn_from_node:FireServer()
			end
			if Iris.Button({'UseSkip'}).clicked() then
				network.skip_current_node:FireServer()
			end
			if Iris.Button({'UseSave'}).clicked() then
				network.set_savepoint:FireServer()
			end
			if Iris.Button({'UseSpin'}).clicked() then
				task.spawn(function()
					print(network.request_spin:InvokeServer())
				end)
			end
		end
		Iris.End()
		
		Iris.SameLine()
		do
			if Iris.Button({'AddRevive'}).clicked() then
				network.debug.addRevive:FireServer()
			end
			if Iris.Button({'AddSkip'}).clicked() then
				network.debug.addSkip:FireServer()
			end
			if Iris.Button({'AddSave'}).clicked() then
				network.debug.addSave:FireServer()
			end
			if Iris.Button({'AddSpin'}).clicked() then
				network.debug.addSpin:FireServer()
			end
		end
		Iris.End()

		Iris.SeparatorText({'checkpoints'})
		Iris.SameLine()
		do
			if Iris.Button({'Next Checkpoint (Q)'}).clicked() then
				network.debug.nextCheckpoint:FireServer()
			end
			if Iris.Button({'Reset Stage'}).clicked() then
				network.debug.resetStage:FireServer()
			end
		end
		Iris.End()

		Iris.SeparatorText({'karts'})
		Iris.SameLine()
		do
			if Iris.Button({'Reset Karts'}).clicked() then
				network.debug.resetKarts:FireServer()
			end
			if Iris.Button({'Unlock All Karts'}).clicked() then
				network.debug.unlockAllKarts:FireServer()
			end
		end
		Iris.End()

		Iris.SeparatorText({'shop / passes'})
		Iris.SameLine()
		do
			if Iris.Button({'Reset Passes (VIP, Nitro)'}).clicked() then
				network.debug.resetPasses:FireServer()
			end
			if Iris.Button({'Reset Multipliers (2x)'}).clicked() then
				network.debug.resetMultipliers:FireServer()
			end
		end
		Iris.End()

		Iris.SameLine()
		do
			if Iris.Button({'+1000 Cash'}).clicked() then
				network.debug.addCash:FireServer(1000)
			end
			if Iris.Button({'+10000 Cash'}).clicked() then
				network.debug.addCash:FireServer(10000)
			end
		end
		Iris.End()

		Iris.SeparatorText({'rewards'})
		Iris.SameLine()
		do
			if Iris.Button({'Reset Daily'}).clicked() then
				network.debug.resetDailyRewards:FireServer()
			end
			if Iris.Button({'+1 Day (Streak)'}).clicked() then
				network.debug.addDay:FireServer()
			end
		end
		Iris.End()

		Iris.SameLine()
		do
			if Iris.Button({'Reset Timed'}).clicked() then
				network.debug.resetTimedRewards:FireServer()
			end
			if Iris.Button({'+1 Hour (Session)'}).clicked() then
				network.debug.addHour:FireServer()
			end
		end
		Iris.End()

		Iris.SeparatorText({'worlds'})
		Iris.SameLine()
		do
			if Iris.Button({'Reset Worlds'}).clicked() then
				network.debug.resetWorlds:FireServer()
			end
			if Iris.Button({'Unlock All Worlds'}).clicked() then
				network.debug.unlockAllWorlds:FireServer()
			end
		end
		Iris.End()

		Iris.SeparatorText({'configurables'})
		do
			local num = Iris.InputNum({'set_nodes_per_skip', 1, 1, math.huge})
			if Iris.Button('update').clicked() then
				network.debug.editConfig:FireServer('nodes_per_skip', num.state.number:get())
			end
		end
	end
	Iris.End()
end)
