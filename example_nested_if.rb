require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("l00", 10, 60)
ChiselMachine.put("l01", 10, 50)
ChiselMachine.put("l02", 10, 52)
ChiselMachine.put("l03", 10, 150)
ChiselMachine.put("l04", 90, 60)

ChiselMachine.lt
  ChiselMachine.branch
  ChiselMachine.cut("lt-100")
    ChiselMachine.div5
      ChiselMachine.div3
        ChiselMachine.add
      ChiselMachine.flip
        ChiselMachine.push(10)
        ChiselMachine.add
      ChiselMachine.join
    ChiselMachine.flip
      ChiselMachine.push(100)
      ChiselMachine.add
    ChiselMachine.join
  ChiselMachine.flip
    ChiselMachine.push(200)
    ChiselMachine.add
  ChiselMachine.join
ChiselMachine.flip
  ChiselMachine.sub
ChiselMachine.join

ChiselMachine.lanes.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
