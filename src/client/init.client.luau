--!strict

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ZIndexOrder = {
	Background = 0,
	Edge = 1,
	Vertex = 2,
}

local VERTEX_SIZE = 12
local EDGE_THICKNESS = 2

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

local vertexContainer = Instance.new("Frame")
vertexContainer.Name = "vertices"
vertexContainer.ZIndex = ZIndexOrder.Vertex
vertexContainer.Size = UDim2.fromScale(1, 1)
vertexContainer.BackgroundTransparency = 1
vertexContainer.Parent = ui

local function drawEdge(a: Vector2, b: Vector2): ()
	local m = (a + b) * 0.5
	local v = b - a
	local frame = Instance.new("Frame")
	frame.Name = "edge"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(v.Magnitude, EDGE_THICKNESS)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.fromRGB(151, 24, 255)
	frame.Rotation = math.deg(math.atan2(v.Y, v.X))
	frame.Position = UDim2.fromOffset(m.X, m.Y)
	frame.Parent = edgeContainer
end

local function drawVertex(position: Vector2): GuiButton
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

type Vertex = {
	position: Vector2,
	isBoundary: boolean,
}

type QuarterEdge = {
	vertex: Vertex?,
	next: QuarterEdge,
	rot: QuarterEdge,
}

local function sym(edge: QuarterEdge): QuarterEdge
	return edge.rot.rot
end

local function tor(edge: QuarterEdge): QuarterEdge
	return edge.rot.rot.rot
end

local function dest(edge: QuarterEdge): Vertex?
	return edge.rot.rot.vertex
end

local function prev(edge: QuarterEdge): QuarterEdge
	return edge.rot.next.rot
end

local function lnext(edge: QuarterEdge): QuarterEdge
	return edge.rot.rot.rot.next.rot
end

local function makeEdge(a: Vertex?, b: Vertex?): QuarterEdge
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

local function swapNexts(a: QuarterEdge, b, QuarterEdge): ()
	a.next, b.next = b.next, a.next
end

local function splice(a: QuarterEdge, b: QuarterEdge): ()
	swapNexts(a.next.rot, b.next.rot)
	swapNexts(a, b)
end

function makeTriangle(a: Vertex?, b: Vertex?, c: Vertex?): QuarterEdge
	local ab = makeEdge(a, b)
	local bc = makeEdge(b, c)
	local ca = makeEdge(c, a)

	splice(sym(ab), bc)
	splice(sym(bc), ca)
	splice(sym(ca), ab)

	return ab
end

function connect(a: QuarterEdge, b: QuarterEdge)
	local newEdge = makeEdge(dest(a), b.vertex)
	splice(newEdge, lnext(a))
	splice(sym(newEdge), b)
	return newEdge
end

function sever(edge: QuarterEdge)
	splice(edge, prev(edge))
	local s = sym(edge)
	splice(s, prev(s))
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

local function isPointInsideCircumcircle(edge: QuarterEdge, p: Vector2): boolean
	local p3 = paraboloid(p)
	local a = assert(edge.vertex).position
	local edge2 = lnext(edge)
	local b = assert(edge2.vertex).position
	local c = assert(dest(edge2)).position
	return det3(p3 - paraboloid(a), p3 - paraboloid(b), p3 - paraboloid(c)) < 0
end

local function cross2(a: Vector2, b: Vector2): number
	return a.X * b.Y - a.Y * b.X
end

function insertVertex(polygonEdge: QuarterEdge, vertex: Vertex): QuarterEdge
	local firstSpoke = makeEdge(polygonEdge.vertex, vertex)
	splice(firstSpoke, polygonEdge)

	local spoke = firstSpoke
	repeat
		spoke = connect(polygonEdge, sym(spoke))
		spoke.rot.vertex = nil
		tor(spoke).vertex = nil
		polygonEdge = prev(spoke)
	until lnext(polygonEdge) == firstSpoke

	return firstSpoke
end

function flip(edge: QuarterEdge)
	const a = prev(edge)
	const b = prev(sym(edge))
	splice(edge, a)
	splice(sym(edge), b)
	splice(edge, lnext(a))
	splice(sym(edge), lnext(b))
	edge.vertex = dest(a)
	sym(edge).vertex = dest(b)
end

local function crossEdge(edge: QuarterEdge, point: Vector2): number
	local from = assert(edge.vertex).position
	local to = assert(sym(edge).vertex).position
	return cross2(to - from, point - from)
end

local function findEnclosingTriangle(start: QuarterEdge, p: Vector2): (QuarterEdge?, boolean?)
	local tri = start
	while true do
		if p == assert(tri.vertex).position then
			return nil, nil
		end

		local cross = crossEdge(tri, p)
		if cross == 0 then
			return tri, true
		elseif cross < 0 then
			tri = sym(tri)
			continue
		end

		tri = sym(tri.next)
		if p == assert(tri.vertex).position then
			return nil, nil
		end

		cross = crossEdge(tri, p)
		if cross == 0 then
			return tri, true
		elseif cross < 0 then
			tri = sym(tri)
			continue
		end

		tri = sym(tri.next)
		if p == assert(tri.vertex).position then
			return nil, nil
		end

		cross = crossEdge(tri, p)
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

local function legalizeRing(spoke: QuarterEdge)
	local centerPosition = assert(spoke.vertex).position
	local firstValidSpoke
	repeat
		local edgeToFlip = lnext(spoke)
		local symEdgeToFlip = sym(edgeToFlip)
		local v1 = assert(edgeToFlip.vertex)
		local v2 = assert(symEdgeToFlip.vertex)

		if not (v1.isBoundary or v2.isBoundary) then
			local oppositeVertex = assert(dest(symEdgeToFlip.next))
			if not oppositeVertex.isBoundary then
				if isPointInsideCircumcircle(symEdgeToFlip, centerPosition) then
					flip(symEdgeToFlip)
					continue
				end
			end
		elseif v1.isBoundary ~= v2.isBoundary then
			local oppositeVertex = assert(dest(symEdgeToFlip.next))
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

local function addVertex(root: QuarterEdge, position: Vector2): Vertex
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

local function makeRootTriangle(bounds: Rect): QuarterEdge
	local delta = bounds.Max - bounds.Min
	local l = delta.X + delta.Y
	return makeTriangle(
		{ position = bounds.Min, isBoundary = true },
		{ position = bounds.Min + Vector2.new(l, 0), isBoundary = true },
		{ position = bounds.Min + Vector2.new(0, l), isBoundary = true }
	)
end

local bounds = Rect.new(-Vector2.one * 100, Vector2.one * 5000)
local root: QuarterEdge = makeRootTriangle(bounds)
local constraints: { Vertex } = {}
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
				if not (assert(n.vertex).isBoundary or assert(s.vertex).isBoundary) then
					drawEdge(assert(e.vertex).position, assert(s.vertex).position)
				end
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
		table.insert(constraints, firstVertex)
		table.insert(constraints, vertex)
		firstVertex = nil
		redrawGraph()
	end
end

UserInputService.InputEnded:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		assert(pos.X > bounds.Min.X and pos.X < bounds.Max.X and pos.Y > bounds.Min.Y and pos.Y < bounds.Max.Y)
		local vertexButton = drawVertex(pos)
		local vertex = addVertex(root, pos)
		vertexButton.Activated:Connect(function()
			onVertexSelected(vertex)
		end)

		redrawGraph()
	end
end)
