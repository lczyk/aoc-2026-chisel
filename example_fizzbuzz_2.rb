require_relative "lib"

n = $stdin.gets.to_i

ChiselMachine.reset
(1..n).each { |i| ChiselMachine.put(format("l%03d", i), i) }

ChiselMachine.div3
fizz = ChiselMachine.active_lane_ids
ChiselMachine.join

ChiselMachine.div5
buzz = ChiselMachine.active_lane_ids
ChiselMachine.join

ChiselMachine.lanes.each do |id, vals|
  if fizz.include?(id) && buzz.include?(id)
    puts "fizzbuzz"
  elsif fizz.include?(id)
    puts "fizz"
  elsif buzz.include?(id)
    puts "buzz"
  else
    puts vals.last
  end
end
