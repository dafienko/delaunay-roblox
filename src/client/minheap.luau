--!strict

local function siftDown<T>(heap: MinHeap<T>, i: number): ()
	local data = heap.data
	local lt = heap.lt
	local size = heap.size

	while true do
		local leftIndex = i * 2
		if leftIndex > size then
			return
		end

		local rightIndex = leftIndex + 1
		local indexOfSmallest = leftIndex
		if rightIndex <= size and lt(data[rightIndex], data[leftIndex]) then
			indexOfSmallest = rightIndex
		end

		if not lt(data[indexOfSmallest], data[i]) then
			return
		end

		data[i], data[indexOfSmallest] = data[indexOfSmallest], data[i]
		i = indexOfSmallest
	end
end

local function siftUp<T>(heap: MinHeap<T>, i: number): ()
	local data = heap.data
	local lt = heap.lt

	while i > 1 do
		local parentIndex = i // 2
		if not lt(data[i], data[parentIndex]) then
			return
		end

		data[i], data[parentIndex] = data[parentIndex], data[i]
		i = parentIndex
	end
end

local MinHeap = {}
MinHeap.__index = MinHeap

export type MinHeap<T> = typeof(setmetatable(
	{} :: {
		lt: (T, T) -> boolean,
		data: { T },
		size: number,
	},
	MinHeap
))

function MinHeap.new<T>(data: { T }, lt: (T, T) -> boolean): MinHeap<T>
	local minheap = setmetatable({
		data = data,
		lt = lt,
		size = #data,
	}, MinHeap)

	for i = minheap.size // 2, 1, -1 do
		siftDown(minheap, i)
	end

	return minheap
end

function MinHeap.pop<T>(self: MinHeap<T>): T
	local top = assert(self.data[1])
	if self.size == 1 then
		self.data[1] = nil
		self.size = 0
		return top
	end

	self.data[1] = self.data[self.size]
	self.data[self.size] = nil
	self.size -= 1

	siftDown(self, 1)

	return top
end

function MinHeap.push<T>(self: MinHeap<T>, element: T): ()
	table.insert(self.data, element)
	self.size += 1
	siftUp(self, #self.data)
end

function MinHeap.isEmpty<T>(self: MinHeap<T>): boolean
	return self.size == 0
end

return table.freeze(MinHeap)
