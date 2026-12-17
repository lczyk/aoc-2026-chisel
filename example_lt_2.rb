require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("l00", 20, 50)
ChiselMachine.put("l01", 50, 20)
ChiselMachine.put("l02", 50, 50)
ChiselMachine.put("l03", 199, 200)
ChiselMachine.put("l04", 200, 199)

ChiselMachine.lt

ChiselMachine.add
ChiselMachine.flip
ChiselMachine.sub
ChiselMachine.join

ChiselMachine.lanes.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
