require_relative "lib"

program = ARGV.fetch(0, ",[+.,]")
loops = []
jumps = {}
program.each_char.with_index do |op, i|
  case op
  when "[" then loops << i
  when "]"
    start = loops.pop
    jumps[start] = i
    jumps[i] = start
  end
end

# each cell's last two values are its byte and distance from the head.
ChiselMachine.reset
4.times { |i| ChiselMachine.put(format("l%02d", i), 0, i) }
$stdout.binmode.sync = true

pc = 0
while (op = program[pc])
  case op
  when ">", "<"
    ChiselMachine.copy2
    op == ">" ? ChiselMachine.dec2_mod4 : ChiselMachine.inc2_mod4
  when "+", "-", ",", "."
    ChiselMachine.branch
    ChiselMachine.cut("is-zero")
    case op
    when "+" then ChiselMachine.inc2
    when "-" then ChiselMachine.dec2
    when "," then ChiselMachine.push($stdin.getbyte || 0)
    when "." then $stdout.putc(ChiselMachine.lanes[ChiselMachine.active_lane_ids.first][-2])
    end
    ChiselMachine.copy2 unless op == "."
    ChiselMachine.join
  when "["
    ChiselMachine.branch
    ChiselMachine.cut("nonzero-and-zero")
    pc = jumps[pc] unless ChiselMachine.any_active?
    ChiselMachine.join
  when "]"
    pc = jumps[pc]
    next
  end
  pc += 1
end
