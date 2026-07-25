local minheap = {}

function minheap.pop<T>(heap: { T }): T
	local len = heap[#heap]
	assert(len > 0)

	local top = assert(heap[1])
	if len == 1 then
		heap[1] = nil
		return top
	end

	local last = heap[len]
	heap[1] = heap[len]
	heap[len] = nil
	len -= 1

	local i = 1
	while true do
		local leftIndex = i * 2
		local rightIndex = leftIndex + 1

		if rightIndex <= len and heap[rightIndex] < heap[leftIndex] then 


		break
	end

	heap[i] = last

	return top
end

function minheap.push<T>(heap: { T }, element: T): () end

return minheap
