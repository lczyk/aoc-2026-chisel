require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("r0", 20, 50)
ChiselMachine.put("r1", 50, 20)
ChiselMachine.put("r2", 50, 50)
ChiselMachine.put("r3", 199, 200)
ChiselMachine.put("r4", 200, 199)

ChiselMachine.lt

ChiselMachine.add
ChiselMachine.flip
ChiselMachine.sub
ChiselMachine.join

ChiselMachine.records.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
