require_relative "lib"

OPS = "><+-.,[]"
LIMIT = 16

def compile(source)
  code = source.chars.select { |c| OPS.include?(c) }
  raise "program exceeds #{LIMIT} instructions" if code.size > LIMIT

  loops = []
  targets = Array.new(code.size, 0)
  code.each_with_index do |op, pc|
    case op
    when "[" then loops << pc
    when "]"
      start = loops.pop or raise "unmatched ]"
      targets[start] = pc + 1
      targets[pc] = start + 1
    end
  end
  raise "unmatched [" unless loops.empty?

  # addresses above 255 cannot match a byte in the execution history.
  words = code.each_with_index.flat_map { |op, pc| [300 + pc, OPS.index(op) + 1, targets[pc]] }
  words + [300 + code.size, 0, 0]
end

def select_lanes(test)
  ChiselMachine.branch
  ChiselMachine.cut("bf", test)
end

def step
  m = ChiselMachine
  m.byte_op("bf-fetch", 9)
  select_lanes("running")
  m.narrow

  select_lanes("output")
  m.active_leaves.each { |leaf| $stdout.putc(m.lane(leaf)[-2].to_i) }
  m.join

  select_lanes("jump")
  m.byte_op("bf-target", LIMIT + 1)
  m.flip
  m.byte_op("bf-next", LIMIT + 1)
  m.join

  # pc/a/b/c/d/op/next-pc becomes .../next-pc/b/c/d/a or .../next-pc/d/a/b/c.
  select_lanes("right")
  3.times { m.byte_op("copy5") }
  m.byte_op("copy9")
  m.flip
  select_lanes("left")
  m.byte_op("copy3")
  3.times { m.byte_op("copy7") }
  m.flip
  3.times { m.byte_op("copy6") }
  select_lanes("input")
  m.push_dir { format("%03d", $stdin.getbyte || 0) }
  m.flip
  m.byte_op("bf-write")
  3.times { m.join }
end

programs = ARGV.empty? ? [",[+.,]"] : ARGV
ChiselMachine.reset
programs.each_with_index do |source, i|
  # the first /**/ after the program needs a segment even before the first step.
  ChiselMachine.put(format("l%03d", i), *compile(source), 0, 0, 0, 0, 0, 0)
end
$stdout.binmode.sync = true
ChiselMachine.enter
step while ChiselMachine.any_active?
