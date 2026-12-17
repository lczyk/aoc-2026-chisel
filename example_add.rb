require_relative "lib"

a = (ARGV[0] || 58).to_i
b = (ARGV[1] || 76).to_i

ChiselMachine.reset
ChiselMachine.put("l00", a, b)
ChiselMachine.add

log = ChiselMachine.lanes["l00"]
puts "#{log[0]} + #{log[1]} = #{log[2]}"
