require_relative "lib"

n = $stdin.gets.to_i

ChiselMachine.reset
(1..n).each { |i| ChiselMachine.put(format("r%03d", i), i) }

ChiselMachine.div3
fizz = ChiselMachine.active_ids
ChiselMachine.join

ChiselMachine.div5
buzz = ChiselMachine.active_ids
ChiselMachine.join

ChiselMachine.records.each do |id, vals|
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
