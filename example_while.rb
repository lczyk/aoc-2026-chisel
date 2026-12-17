require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("r0", 10, 15)
ChiselMachine.put("r1", 30, 40)

ChiselMachine.enter
loop do
  ChiselMachine.branch
  ChiselMachine.cut("lt-100")
  ChiselMachine.narrow
  break unless ChiselMachine.any_active?

  ChiselMachine.add
end
ChiselMachine.join

ChiselMachine.records.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
