require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("l00", 10, 15)
ChiselMachine.put("l01", 30, 40)

ChiselMachine.enter
loop do
  ChiselMachine.branch
  ChiselMachine.cut("lt-100")
  ChiselMachine.narrow
  break unless ChiselMachine.any_active?

  ChiselMachine.add
end
ChiselMachine.join

ChiselMachine.lanes.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
