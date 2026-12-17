require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("r0", 50, 20)
ChiselMachine.put("r1", 150, 120)

ChiselMachine.branch
ChiselMachine.cut("lt-100")

ChiselMachine.add
ChiselMachine.flip
ChiselMachine.sub
ChiselMachine.join

ChiselMachine.records.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
