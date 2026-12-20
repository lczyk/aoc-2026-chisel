require_relative "lib"

ids = $stdin.each_line.map(&:to_i)
threshold = ids.size
candidates = threshold + 1

ChiselMachine.reset
ids.each { |id| ChiselMachine.put(format("l%02d", id), id, 0) }

ids.each do |id|
  ChiselMachine.push(id)
  ChiselMachine.branch
  ChiselMachine.cut("equal-ends")
  ChiselMachine.byte_op("inc2", candidates)
  ChiselMachine.flip
  ChiselMachine.byte_op("copy2", candidates)
  ChiselMachine.join
end

# after each comparison the stack ends in counter/threshold.
winners = []
threshold.times do
  ChiselMachine.push(threshold)
  ChiselMachine.lt
  ChiselMachine.flip
  if ChiselMachine.any_active?
    winners.concat(ChiselMachine.active_lane_ids)
    break if winners.size >= 3
    ChiselMachine.flip
  else
    ChiselMachine.join
  end
  ChiselMachine.byte_op("inc2", candidates)
end

lanes = ChiselMachine.lanes
winners.first(3).each { |id| puts lanes.fetch(id).first }
