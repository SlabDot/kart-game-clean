local ps = game:GetService('Players')
local rs = game:GetService('ReplicatedStorage').shared
local physics = game:GetService('PhysicsService')
local Component = require(rs.dependencies.Component)
local Signal = require(rs.dependencies.Signal)
local Axis = require(rs.dependencies.Axis)
local net = require(rs.network)

local isDead = require(rs.utils.isPlayerDead)

local NODE_RADIUS = 50

local collision = 'node'
physics:RegisterCollisionGroup(collision)
physics:CollisionGroupSetCollidable(collision, 'Default', false)
Axis:OnStart(function()
	physics:CollisionGroupSetCollidable(collision, 'players', true)
end)

local config = {}
function config.ShouldConstruct(component)
	return (component.Instance ~= nil and component.Instance:IsA("BasePart") :: boolean)
end

local MyComponent = Component.new{
	Tag = 'node',
	Extensions = {config}
} :: typeof(Component.new()) & {
	getNodeCFrame: (Player) -> CFrame?,
	clearNode: (Player) -> (),
	getCurrentNodeNum: (Player) -> number?,
	getNextNodeCFrame: (Player, number?) -> CFrame?,
	onNewNode: Signal.Signal<Player, number, number?>
}

MyComponent.onNewNode = Signal.new()

-- Validate player is near the reported node
local function validateNodeReport(player: Player, nodeNum: number): boolean
	local nodesFolder = workspace:FindFirstChild("nodes")
	if not nodesFolder then
		warn("[NODE]", player.Name, "| nodes folder NOT FOUND in workspace!")
		return false
	end

	local node = nodesFolder:FindFirstChild(tostring(nodeNum))
	if not node or not node:IsA("BasePart") then
		warn("[NODE]", player.Name, "| node", nodeNum, "NOT FOUND in nodes folder!")
		return false
	end

	local character = player.Character
	if not character then return false end

	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return false end

	-- Get radius from child or use default
	local radiusChild = node:FindFirstChild("radius")
	local radius = NODE_RADIUS
	if radiusChild and radiusChild:IsA("BasePart") then
		radius = radiusChild.Size.X / 2
	end

	-- Add tolerance for network latency (1.5x radius)
	local dist = (node.Position - root.Position).Magnitude
	if dist > radius * 1.5 then
		warn("[NODE]", player.Name, "| node", nodeNum, "TOO FAR: dist=", math.floor(dist), "max=", math.floor(radius * 1.5))
		return false
	end
	return true
end

-- Handle client-reported node detection
task.spawn(function()
	Axis:AwaitStart()

	net.game.report_node.OnServerEvent:Connect(function(player: Player, nodeNum: number)
		if typeof(nodeNum) ~= "number" then
			warn("[NODE]", player.Name, "| REJECTED: invalid nodeNum type:", typeof(nodeNum))
			return
		end
		if isDead(player) then
			return -- Don't log, player just died
		end

		-- Validate the report (validateNodeReport logs the specific reason)
		if not validateNodeReport(player, nodeNum) then
			return
		end

		-- Get current node from attribute (single source of truth)
		local currentNode = player:GetAttribute('node') :: number?

		-- Prevent going backwards
		if currentNode and nodeNum <= currentNode then
			return -- Don't log, this is normal (client may report same node twice)
		end

		-- Update attribute
		print("[NODE]", player.Name, "| node:", currentNode, "->", nodeNum)
		player:SetAttribute('node', nodeNum)
		MyComponent.onNewNode:Fire(player, nodeNum, currentNode)
	end)
end)

-- Get node CFrame from attribute
function MyComponent.getNodeCFrame(player: Player): CFrame?
	local nodeNum = player:GetAttribute('node') :: number?
	if not nodeNum then return nil end

	local nodesFolder = workspace:FindFirstChild("nodes")
	if not nodesFolder then
		warn("[NODE]", player.Name, "| getNodeCFrame: nodes folder NOT FOUND!")
		return nil
	end

	local node = nodesFolder:FindFirstChild(tostring(nodeNum))
	if node and node:IsA("BasePart") then
		return node.CFrame
	end
	warn("[NODE]", player.Name, "| getNodeCFrame: node", nodeNum, "NOT FOUND in nodes folder!")
	return nil
end

-- Clear node (only used on world reset)
function MyComponent.clearNode(player: Player)
	local currentNode = player:GetAttribute('node')
	print("[NODE]", player.Name, "| CLEARED (was:", currentNode, ")")
	player:SetAttribute('node', nil)
end

-- Get current node number
function MyComponent.getCurrentNodeNum(player: Player): number?
	return player:GetAttribute('node') :: number?
end

-- Get next node CFrame
function MyComponent.getNextNodeCFrame(player: Player, add: number?): CFrame?
	add = add or 1
	local currentNum = player:GetAttribute('node') :: number?
	if not currentNum then return nil end

	local nodesFolder = workspace:FindFirstChild("nodes")
	if not nodesFolder then
		warn("[NODE]", player.Name, "| getNextNodeCFrame: nodes folder NOT FOUND!")
		return nil
	end

	local nextNodeNum = currentNum + add
	local nextNode = nodesFolder:FindFirstChild(tostring(nextNodeNum))
	if nextNode and nextNode:IsA("BasePart") then
		return nextNode.CFrame
	end
	warn("[NODE]", player.Name, "| getNextNodeCFrame: node", nextNodeNum, "NOT FOUND!")
	return nil
end

function MyComponent:Construct()
	local c = self.Instance :: BasePart
	c.Anchored = true
	c.CanCollide = false
	c.CollisionGroup = collision
	c.CanTouch = false
	c.CanQuery = false
	c.Transparency = .5

	-- Hide radius child if it exists
	local radius = c:FindFirstChild('radius')
	if radius and radius:IsA("BasePart") then
		radius.Transparency = 1
	end
end

function MyComponent:Start()
end

function MyComponent:Stop()
end

return MyComponent
