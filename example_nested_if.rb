require_relative "lib"

ChiselMachine.reset
ChiselMachine.put("r0", 10, 60)
ChiselMachine.put("r1", 10, 50)
ChiselMachine.put("r2", 10, 52)
ChiselMachine.put("r3", 10, 150)
ChiselMachine.put("r4", 90, 60)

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

ChiselMachine.records.each do |id, log|
  puts "#{id}: #{log.join(" -> ")}"
end
