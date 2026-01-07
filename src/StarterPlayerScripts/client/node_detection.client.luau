--[[
	node_detection.client.luau

	Client-side node detection for better performance.
	Server does expensive spatial queries every 1s for all nodes/players.
	Client does lightweight local detection and reports to server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local running = true

-- Stop loop when player leaves
player.AncestryChanged:Connect(function()
	if not player:IsDescendantOf(game) then
		running = false
	end
end)

local rs = ReplicatedStorage:WaitForChild("shared")
local net = require(rs:WaitForChild("network"))
local isDead = require(rs.utils:WaitForChild("isPlayerDead"))

local NODE_RADIUS = 50
local DETECTION_INTERVAL = 0.5 -- Check twice per second instead of once
local nodesFolder: Folder? = nil
local currentNode: BasePart? = nil
local currentNodeNum: number? = nil

-- Store current node in attribute so other scripts can access it
local function updateNodeAttribute()
	player:SetAttribute("clientNode", currentNodeNum)
end

-- Reset node tracking (called when player uses respawn/restart)
net.respawn_from_start.OnClientEvent:Connect(function()
	print("[NODE-CLIENT] Reset node tracking (was:", currentNodeNum, ")")
	currentNode = nil
	currentNodeNum = nil
	updateNodeAttribute()
end)

-- Wait for nodes folder AND for nodes to stream in
local function waitForNodes(): boolean
	-- Wait for the folder itself
	nodesFolder = workspace:WaitForChild("nodes", 10) :: Folder?
	if not nodesFolder then
		return false
	end

	-- Wait for at least one node to stream in (max 10 seconds)
	local attempts = 0
	while running and #nodesFolder:GetChildren() == 0 do
		task.wait(0.5)
		attempts += 1
		if attempts > 20 then
			return false
		end
	end

	return true
end

-- Get the closest node to a position
local function getClosestNode(position: Vector3): (BasePart?, number?)
	if not nodesFolder then return nil, nil end

	local closestNode: BasePart? = nil
	local closestDist = math.huge
	local closestNum: number? = nil

	for _, node in nodesFolder:GetChildren() do
		if not node:IsA("BasePart") then continue end

		-- Get radius from child or use default
		local radiusChild = node:FindFirstChild("radius")
		local radius = NODE_RADIUS
		if radiusChild and radiusChild:IsA("BasePart") then
			radius = radiusChild.Size.X / 2
		end

		local dist = (node.Position - position).Magnitude
		if dist <= radius and dist < closestDist then
			closestDist = dist
			closestNode = node
			closestNum = tonumber(node.Name)
		end
	end

	return closestNode, closestNum
end

-- Main detection loop
local function runDetection()
	if not waitForNodes() then
		warn("[NodeDetection] Nodes folder not found")
		return
	end

	while running do
		task.wait(DETECTION_INTERVAL)
		if not running then break end

		-- Skip if dead
		if isDead(player) then continue end

		-- Get character root
		local character = player.Character
		if not character then continue end

		local root = character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then continue end

		-- Find closest node
		local node, nodeNum = getClosestNode(root.Position)

		-- Only report if node changed and is a higher number (can't go backwards)
		if node and nodeNum then
			local shouldUpdate = false

			if not currentNode then
				shouldUpdate = true
			elseif node ~= currentNode then
				-- Only update if new node is higher (prevents going backwards)
				if currentNodeNum and nodeNum > currentNodeNum then
					shouldUpdate = true
				elseif not currentNodeNum then
					shouldUpdate = true
				end
			end

			if shouldUpdate then
				print("[NODE-CLIENT] Detected node:", nodeNum, "| prev:", currentNodeNum)
				currentNode = node
				currentNodeNum = nodeNum
				updateNodeAttribute()
				-- Report to server for validation
				net.game.report_node:FireServer(nodeNum)
			end
		end
	end
end

task.spawn(runDetection)
