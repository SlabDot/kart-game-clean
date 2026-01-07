local cls = game:GetService('CollectionService')

local function findNode(t: {BasePart}, num: number): {BasePart}
	local matches: {BasePart} = {}
	for _, node in t do
		if node.Name == `{num}` then
			matches[#matches+1] = node
		end
	end
	
	return matches
end

local function findNearestNode(t: {BasePart}, pos: Vector3)
	assert(#t >= 1, 'err: empty list on find nearest node')
	if #t == 1 then return t[1] end
	
	local nearest_dist = math.huge
	local nearest_node = t[1]
	
	for _, node in t do
		local dist = (node.Position - pos).Magnitude
		
		if dist < nearest_dist then
			nearest_node = node
			nearest_dist = dist
		end
	end
	
	return nearest_node
end

local function logBuild()
	local log = 'log:'
	
	return function(s: string)
		log ..= `\n{s}`
	end, function()
		return log
	end
end

function enumerateNodes()
	local printf, getlog = logBuild()
	
	local nodes = cls:GetTagged('node')
	
	local previous_node: BasePart = workspace.nodes['0']
	for i=1, #nodes do
		local matches = findNode(nodes, i)
		
		printf(`{#matches} matches for {i}`)
		
		if #matches <= 0 then
			matches = findNode(nodes, i+1)
			
			if matches <= 0 then
				printf(`no matches after {i}+1`)
				continue
			else
				local nearest = findNearestNode(matches, previous_node.Position)
				nearest.Name = `{i}`
				previous_node = nearest
				printf(`moved nearest {i+1}`)
			end
			
			continue
		end
			
		if #matches == 1 then
			previous_node = matches[1]
			continue
		end
		
		--add +1 to repeats that are not nearest
		local nearest = findNearestNode(matches, previous_node.Position)
		previous_node = nearest
		
		for _, n in matches do
			if n == nearest then continue end
			n.Name = `{i+1}`
		end
		
		printf('kept nearest match')
		
	end
	
	printf('finish')
	
	print(getlog())
end

function validateNodes(): number
	local nodes = cls:GetTagged('node')
	
	for i=1, #nodes do
		if not findNode(nodes, i) then
			return -1
		end
	end
	
	return #nodes
end

function getFinalNode()
	local nodes = cls:GetTagged('node')
	
	return findNode(nodes, #nodes)[1]
end

function sumDistance(nodes: {BasePart})
	table.sort(nodes, function(n1, n2)
		return tonumber(n1.Name) < tonumber(n2.Name)
	end)
	
	local sum = 0
	for i=1, #nodes-1 do
		local n1, n2 = nodes[i], nodes[i+1]
		sum += (n2.Position - n1.Position).Magnitude
	end
	return sum
end

return {
	enumerateNodes = enumerateNodes,
	validateNodes = validateNodes,
	getFinalNode = getFinalNode,
	sumDistance = sumDistance,
}