require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("l00", 50, 20)
ChiselMachine.put("l01", 150, 120)

ChiselMachine.branch
ChiselMachine.cut("lt-100")

ChiselMachine.add
ChiselMachine.flip
ChiselMachine.sub
ChiselMachine.join

ChiselMachine.lanes.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
