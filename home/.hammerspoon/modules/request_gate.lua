local RequestGate = {}
RequestGate.__index = RequestGate

function RequestGate.new(onNext)
  return setmetatable({generation = 0, onNext = onNext}, RequestGate)
end

function RequestGate:next()
  self.generation = self.generation + 1
  if self.onNext then self.onNext() end
  return self.generation
end

function RequestGate:current()
  return self.generation
end

function RequestGate:isCurrent(generation)
  return generation == self.generation
end

return RequestGate
