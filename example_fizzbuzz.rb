require_relative "lib"

$stdout.sync = true
n = $stdin.gets.to_i

ChiselMachine.reset
ChiselMachine.put("fb", n, 1)



loop do
  ChiselMachine.lt
  break if ChiselMachine.any_active?
  ChiselMachine.join

  ChiselMachine.div3
  fizz = ChiselMachine.any_active?
  ChiselMachine.join

  ChiselMachine.div5
  buzz = ChiselMachine.any_active?
  ChiselMachine.join

  if fizz && buzz
    puts "fizzbuzz"
  elsif fizz
    puts "fizz"
  elsif buzz
    puts "buzz"
  else
    puts ChiselMachine.records["fb"].last
  end

  ChiselMachine.push(1)
  ChiselMachine.add
  ChiselMachine.collapse(2)
end
