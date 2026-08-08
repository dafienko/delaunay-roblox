--!strict

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local MinHeap = require(script.MinHeap)

local camera = game.Workspace.CurrentCamera

local ZIndexOrder = {
	Background = 0,
	Edge = 1,
	TmpEdge = 2,
	Vertex = 3,
}

local VERTEX_SIZE = 12
local EDGE_THICKNESS = 2
local BAILOUT_AFTER_ITERATIONS = 1000

local ui = Instance.new("ScreenGui")
ui.ResetOnSpawn = false
ui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

do
	local background = Instance.new("Frame")
	background.Size = UDim2.fromScale(2, 2)
	background.AnchorPoint = Vector2.new(0.5, 0.5)
	background.Position = UDim2.fromScale(0.5, 0.5)
	background.BorderSizePixel = 0
	background.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
	background.ZIndex = ZIndexOrder.Background
	background.Parent = ui
end

local edgeContainer = Instance.new("Frame")
edgeContainer.Name = "edges"
edgeContainer.ZIndex = ZIndexOrder.Edge
edgeContainer.Size = UDim2.fromScale(1, 1)
edgeContainer.BackgroundTransparency = 1
edgeContainer.Parent = ui

local tmpContainer = Instance.new("Frame")
tmpContainer.Name = "tmp"
tmpContainer.ZIndex = ZIndexOrder.Edge
tmpContainer.Size = UDim2.fromScale(1, 1)
tmpContainer.BackgroundTransparency = 1
tmpContainer.Parent = ui

local vertexContainer = Instance.new("Frame")
vertexContainer.Name = "vertices"
vertexContainer.ZIndex = ZIndexOrder.Vertex
vertexContainer.Size = UDim2.fromScale(1, 1)
vertexContainer.BackgroundTransparency = 1
vertexContainer.Parent = ui

local function drawEdge(a: Vector2, b: Vector2, c: Color3?, p: Instance?): ()
	a = Vector2.new(a.X, camera.ViewportSize.Y - a.Y)
	b = Vector2.new(b.X, camera.ViewportSize.Y - b.Y)
	local m = (a + b) * 0.5
	local v = b - a
	local frame = Instance.new("Frame")
	frame.Name = "edge"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(v.Magnitude, EDGE_THICKNESS)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = c or Color3.fromRGB(151, 24, 255)
	frame.Rotation = math.deg(math.atan2(v.Y, v.X))
	frame.Position = UDim2.fromOffset(m.X, m.Y)
	frame.Parent = p or edgeContainer
end

local function drawVertex(position: Vector2): GuiButton
	position = Vector2.new(position.X, camera.ViewportSize.Y - position.Y)
	local button = Instance.new("ImageButton")
	button.Name = "vertex"
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(VERTEX_SIZE, VERTEX_SIZE)
	button.BorderSizePixel = 0
	button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	button.Position = UDim2.fromOffset(position.X, position.Y)
	button.ImageTransparency = 1
	button.Parent = vertexContainer
	return button
end

local function det2(a: Vector2, b: Vector2): number
	return a.X * b.Y - b.X * a.Y
end

local function det3(a: Vector3, b: Vector3, c: Vector3): number
	return a.X * det2(Vector2.new(b.Y, b.Z), Vector2.new(c.Y, c.Z))
		- b.X * det2(Vector2.new(a.Y, a.Z), Vector2.new(c.Y, c.Z))
		+ c.X * det2(Vector2.new(a.Y, a.Z), Vector2.new(b.Y, b.Z))
end

local function paraboloid(v: Vector2): Vector3
	return Vector3.new(v.X, v.Y, v:Dot(v))
end

type Vertex = {
	position: Vector2,
	isBoundary: boolean,
}

type FaceEdge = {
	next: FaceEdge,
	rot: VertexEdge,
}

type VertexEdge = {
	vertex: Vertex,
	isConstraint: boolean,
	next: VertexEdge,
	rot: FaceEdge,
}

local function sym(edge: VertexEdge): VertexEdge
	return edge.rot.rot
end

local function tor(edge: VertexEdge): FaceEdge
	return edge.rot.rot.rot
end

local function dest(edge: VertexEdge): Vertex
	return edge.rot.rot.vertex
end

local function prev(edge: VertexEdge): VertexEdge
	return edge.rot.next.rot
end

local function lnext(edge: VertexEdge): VertexEdge
	return edge.rot.rot.rot.next.rot
end

local function makeEdge(a: Vertex, b: Vertex): VertexEdge
	local leftRight = {}
	local rightLeft = {}

	local startEnd = {
		vertex = a,
		rot = leftRight,
	}
	startEnd.next = startEnd

	local endStart = {
		vertex = b,
		rot = rightLeft,
	}
	endStart.next = endStart

	leftRight.rot = endStart
	leftRight.next = rightLeft

	rightLeft.rot = startEnd
	rightLeft.next = leftRight

	return startEnd :: any
end

local function splice(a: VertexEdge, b: VertexEdge): ()
	a.next.rot.next, b.next.rot.next = b.next.rot.next, a.next.rot.next
	a.next, b.next = b.next, a.next
end

local function split(a: FaceEdge): ()
	while a.next ~= a do
		local e = a
		a = a.next
		e.next = e
	end
end

function connect(a: VertexEdge, b: VertexEdge): VertexEdge
	local newEdge = makeEdge(dest(a), b.vertex)
	splice(newEdge, lnext(a))
	splice(sym(newEdge), b)
	return newEdge
end

function sever(edge: VertexEdge): ()
	splice(edge, prev(edge))
	local s = sym(edge)
	splice(s, prev(s))
end

local function isPointInsideCircumcircle(edge: VertexEdge, p: Vector2): boolean
	local p3 = paraboloid(p)
	local a = edge.vertex.position
	local edge2 = lnext(edge)
	local b = edge2.vertex.position
	local c = dest(edge2).position
	return det3(p3 - paraboloid(a), p3 - paraboloid(b), p3 - paraboloid(c)) < 0
end

function insertVertex(polygonEdge: VertexEdge, vertex: Vertex): VertexEdge
	local firstSpoke = makeEdge(polygonEdge.vertex, vertex)
	splice(firstSpoke, polygonEdge)

	local spoke = firstSpoke
	repeat
		spoke = connect(polygonEdge, sym(spoke))
		polygonEdge = prev(spoke)
	until lnext(polygonEdge) == firstSpoke

	return firstSpoke
end

function flip(edge: VertexEdge)
	const a = prev(edge)
	const b = prev(sym(edge))
	splice(edge, a)
	splice(sym(edge), b)
	splice(edge, lnext(a))
	splice(sym(edge), lnext(b))
	edge.vertex = dest(a)
	sym(edge).vertex = dest(b)
end

local function orient(a: Vector2, b: Vector2, c: Vector2): number
	return det2(b - a, c - a)
end

local function orientEdge(edge: VertexEdge, point: Vector2): number
	local from = edge.vertex.position
	local to = sym(edge).vertex.position
	return det2(to - from, point - from)
end

local function doSegmentsIntersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2)
	local o1 = orient(a, b, c)
	local o2 = orient(a, b, d)
	local o3 = orient(c, d, a)
	local o4 = orient(c, d, b)

	return o1 * o2 < 0 and o3 * o4 < 0
end

local function findEnclosingTriangle(start: VertexEdge, p: Vector2): (VertexEdge?, boolean?)
	local tri = start
	while true do
		if p == tri.vertex.position then
			return nil, nil
		end

		local cross = orientEdge(tri, p)
		if cross == 0 then
			return tri, true
		elseif cross < 0 then
			tri = sym(tri)
			continue
		end

		tri = sym(tri.next)
		if p == tri.vertex.position then
			return nil, nil
		end

		cross = orientEdge(tri, p)
		if cross == 0 then
			return tri, true
		elseif cross < 0 then
			tri = sym(tri)
			continue
		end

		tri = sym(tri.next)
		if p == tri.vertex.position then
			return nil, nil
		end

		cross = orientEdge(tri, p)
		if cross == 0 then
			return tri, true
		elseif cross < 0 then
			tri = sym(tri)
			continue
		end

		return tri, false
	end

	assert(false)
end

local function legalizeRing(spoke: VertexEdge)
	local centerPosition = spoke.vertex.position
	local firstValidSpoke
	repeat
		local edgeToFlip = lnext(spoke)
		local symEdgeToFlip = sym(edgeToFlip)
		local v1 = edgeToFlip.vertex
		local v2 = symEdgeToFlip.vertex

		if not (v1.isBoundary or v2.isBoundary) then
			local oppositeVertex = dest(symEdgeToFlip.next)
			if not oppositeVertex.isBoundary then
				if isPointInsideCircumcircle(symEdgeToFlip, centerPosition) then
					flip(symEdgeToFlip)
					continue
				end
			end
		elseif v1.isBoundary ~= v2.isBoundary then
			local oppositeVertex = dest(symEdgeToFlip.next)
			local a = det2(oppositeVertex.position - v1.position, centerPosition - v1.position)
			local b = det2(centerPosition - v2.position, oppositeVertex.position - v2.position)
			if a > 0 and b > 0 then
				flip(edgeToFlip)
				continue
			end
		end

		if not firstValidSpoke then
			firstValidSpoke = spoke
		end
		spoke = spoke.next
	until spoke == firstValidSpoke
end

local function addVertex(root: VertexEdge, position: Vector2): Vertex
	local edge, isOnEdge = findEnclosingTriangle(root, position)
	assert(edge)

	if isOnEdge then
		local anotherEdge = sym(edge.next)
		sever(edge)
		edge = anotherEdge
	end

	local vertex = { position = position, isBoundary = false }
	local spoke = insertVertex(edge, vertex)
	legalizeRing(sym(spoke), position)
	return vertex
end

local function findVertexEdge(start: VertexEdge, lookingForVertex: Vertex): VertexEdge
	if start.vertex == lookingForVertex then
		return start
	end

	type QueueItem = {
		edge: VertexEdge,
		distance: number,
		heuristic: number,
	}

	local queue = MinHeap.new({
		{
			edge = start,
			distance = 0,
			heuristic = (start.vertex.position - lookingForVertex.position).Magnitude,
		},
	}, function(a: QueueItem, b: QueueItem)
		return a.distance + a.heuristic < b.distance + b.heuristic
	end)
	local visited: { [Vertex]: true } = {}

	local n = 0
	while not queue:isEmpty() do
		local item = queue:pop()
		if visited[item.edge.vertex] then
			continue
		end
		visited[item.edge.vertex] = true
		n += 1

		local firstEdge = item.edge.next
		local edge = firstEdge
		repeat
			if edge.vertex == lookingForVertex then
				return edge
			end

			local symEdge = sym(edge)
			if not visited[symEdge.vertex] then
				queue:push({
					edge = symEdge,
					distance = item.distance + (symEdge.vertex.position - item.edge.vertex.position).Magnitude,
					heuristic = (symEdge.vertex.position - lookingForVertex.position).Magnitude,
				})
			end
			edge = edge.next
		until edge == firstEdge
	end

	assert(false)
end

local function addConstraint(root: VertexEdge, a: Vertex, b: Vertex): ()
	local edge = findVertexEdge(root, a)
	local firstEdge = edge
	local aEdge
	repeat
		if not (edge.vertex.isBoundary or edge.next.vertex.isBoundary) then
			if sym(edge).vertex == b then
				return
			end

			if orientEdge(edge, b.position) > 0 and orientEdge(edge.next, b.position) < 0 then
				aEdge = edge
				break
			end
		end

		edge = edge.next
	until edge == firstEdge

	assert(aEdge)

	local bEdge
	local edgesToDelete = {}
	for i = 1, BAILOUT_AFTER_ITERATIONS do
		edge = lnext(edge)
		local s = sym(edge)
		if s.vertex == b then
			bEdge = lnext(edge)
			break
		end

		if doSegmentsIntersect(a.position, b.position, edge.vertex.position, sym(edge).vertex.position) then
			table.insert(edgesToDelete, edge)
			edge = s
			continue
		end
	end

	assert(bEdge)

	for _, v in edgesToDelete do
		sever(v)
	end

	split(tor(aEdge))
	split(tor(bEdge))

	local stack = { aEdge.next, sym(aEdge.next).next }
	for i = 1, BAILOUT_AFTER_ITERATIONS do
		assert(#stack > 0)
		if #stack < 2 then
			if sym(assert(stack[1])) == bEdge then
				break
			end

			table.insert(stack, sym(stack[#stack]).next)
			continue
		end

		local edge1 = stack[#stack - 1]
		local edge2 = stack[#stack]
		if orientEdge(edge2, edge1.vertex.position) > 0 then
			table.insert(stack, sym(edge2).next)
			continue
		end

		local newEdge = makeEdge(edge1.vertex, sym(edge2).vertex)
		splice(edge1, newEdge)
		splice(sym(edge2), sym(newEdge))
		split(tor(newEdge))

		stack[#stack] = nil
		stack[#stack] = newEdge
	end
end

function makeTriangle(a: Vertex, b: Vertex, c: Vertex): VertexEdge
	local ab = makeEdge(a, b)
	local bc = makeEdge(b, c)
	local ca = makeEdge(c, a)

	splice(sym(ab), bc)
	splice(sym(bc), ca)
	splice(sym(ca), ab)

	return ab
end

local function makeRootTriangle(bounds: Rect): VertexEdge
	local delta = bounds.Max - bounds.Min
	local l = delta.X + delta.Y
	return makeTriangle(
		{ position = bounds.Min, isBoundary = true },
		{ position = bounds.Min + Vector2.new(l, 0), isBoundary = true },
		{ position = bounds.Min + Vector2.new(0, l), isBoundary = true }
	)
end

local bounds = Rect.new(-Vector2.one * 300, Vector2.one * 5000)
local root: VertexEdge = makeRootTriangle(bounds)
local cursor: VertexEdge?
local function redrawGraph()
	edgeContainer:ClearAllChildren()

	local visited = { [root] = true }
	local q = { root }
	while #q > 0 do
		local e = assert(table.remove(q, 1))

		local n = e.next
		repeat
			local s = sym(n)
			if not (visited[n] or visited[s]) then
				visited[s] = true
				-- if not (n.vertex.isBoundary or s.vertex.isBoundary) then
				local color
				if cursor == n or sym(n) == cursor then
					color = Color3.fromRGB(255, 251, 2)
				end
				drawEdge(e.vertex.position, s.vertex.position, color)
				-- end
				table.insert(q, s)
			end
			n = n.next
		until n == e.next
	end
end

local firstVertex: Vertex?
local function onVertexSelected(vertex: Vertex)
	if not firstVertex then
		firstVertex = vertex
	elseif vertex == firstVertex then
		firstVertex = nil
	else
		addConstraint(root, firstVertex, vertex)
		firstVertex = nil
		redrawGraph()
	end
end

UserInputService.InputEnded:Connect(function(input: InputObject, gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if gameProcessed then
			return
		end

		local pos = Vector2.new(input.Position.X, camera.ViewportSize.Y - input.Position.Y)
		assert(pos.X > bounds.Min.X and pos.X < bounds.Max.X and pos.Y > bounds.Min.Y and pos.Y < bounds.Max.Y)
		local vertexButton = drawVertex(pos)
		local vertex = addVertex(root, pos)
		cursor = findVertexEdge(root, vertex)

		vertexButton.Activated:Connect(function()
			onVertexSelected(vertex)
		end)

		redrawGraph()
	elseif input.KeyCode == Enum.KeyCode.Left then
		if cursor then
			cursor = cursor.next
			redrawGraph()
		end
	elseif input.KeyCode == Enum.KeyCode.Right then
		if cursor then
			cursor = prev(cursor)
			redrawGraph()
		end
	elseif input.KeyCode == Enum.KeyCode.Down then
		if cursor then
			cursor = sym(cursor)
			redrawGraph()
		end
	end
end)
