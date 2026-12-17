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

ChiselMachine.reset
ChiselMachine.put("bf", 0, 0, 0, 0)
$stdout.binmode.sync = true

# the last four values form the tape, with the current cell on the right.
pc = 0
while (op = program[pc])
  case op
  when ">" then ChiselMachine.copy4
  when "<", "+", "-", ","
    3.times { ChiselMachine.copy4 }
    case op
    when "+" then ChiselMachine.inc4
    when "-" then ChiselMachine.dec4
    when "," then ChiselMachine.push($stdin.getbyte || 0)
    end
  when "." then $stdout.putc(ChiselMachine.records["bf"].last)
  when "["
    ChiselMachine.branch
    ChiselMachine.cut("nonzero")
    pc = jumps[pc] unless ChiselMachine.any_active?
    ChiselMachine.join
  when "]"
    pc = jumps[pc]
    next
  end
  pc += 1
end
