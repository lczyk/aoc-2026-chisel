require "fileutils"
require "open3"
require "yaml"

module ChiselMachine
  ROOTFS1 = File.join(__dir__, "rootfs1")
  ROOTFS2 = File.join(__dir__, "rootfs2")
  KEY_FILE = File.join(__dir__, ".chisel-proxy.key")
  @root = ROOTFS1

  module_function

  def reset
    FileUtils.rm_rf([ROOTFS1, ROOTFS2])
    @root = ROOTFS1
    FileUtils.mkdir_p(@root)
  end

  def put(id, *values)
    stack = values.map { |v| format("%03d", v) }
    FileUtils.mkdir_p(File.join(@root, id.to_s, *stack, "xxx", "t"))
  end

  def leaves
    Dir.glob(File.join(@root, "*", "**", "[tf]*")).sort
  end

  def active_leaves = leaves.grep(/t\z/)
  def any_active? = active_leaves.any?

  def lane(leaf)
    File.dirname(leaf, 2).delete_prefix("#{@root}/").split("/")
  end

  def active_lane_ids = active_leaves.map { |leaf| lane(leaf).first }

  def lanes
    leaves.to_h do |leaf|
      id, *stack = lane(leaf)
      [id, stack.map(&:to_i)]
    end
  end

  def seed_dummies(globs)
    # chisel needs a match for every glob and at least one segment for /**/.
    globs.each do |glob|
      dummy = glob.split("/", 3).last.tr("?*", "0")
      FileUtils.mkdir_p(File.join(@root, "_", dummy))
    end
  end

  def cut(op, slice = nil)
    path = File.join(__dir__, "slices", "#{op}.yaml")
    doc = YAML.safe_load_file(path)
    pkg = doc.fetch("package")
    slices = doc.fetch("slices")
    name = slice ? slice.to_s : slices.keys.first
    seed_dummies(slices.fetch(name).fetch("contents").keys)

    dst = @root == ROOTFS1 ? ROOTFS2 : ROOTFS1
    FileUtils.rm_rf(dst)
    FileUtils.mkdir_p(dst)
    output, status = Open3.capture2e(
      "chisel-proxy", "cut", "--key", KEY_FILE, "#{pkg}=#{@root}", path,
      "--", "--root", dst, "#{pkg}_#{name}", chdir: __dir__
    )
    raise "chisel-proxy cut failed:\n#{output}" unless status.success?

    FileUtils.rm_rf(File.join(dst, "_"))
    @root = dst
  end

  def branch
    leaves.each do |leaf|
      Dir.mkdir("#{leaf}f")
      FileUtils.mv(leaf, "#{leaf}t")
    end
  end

  def flip
    branch
    cut("flip")
    narrow
  end

  def join
    leaves.each { |leaf| FileUtils.mv(leaf, leaf.chop) }
  end

  def enter
    leaves.each { |leaf| FileUtils.mv(leaf, leaf + leaf[-1]) }
  end

  def narrow
    leaves.each { |leaf| FileUtils.mv(leaf, leaf[0...-2] + leaf[-1]) }
  end

  def replace_active_leaves
    active_leaves.each do |leaf|
      scratch = File.dirname(leaf)
      Dir.rmdir(leaf)
      Dir.rmdir(scratch)
      yield File.dirname(scratch), File.basename(scratch), File.basename(leaf)
    end
  end

  def push_dir(name = nil)
    replace_active_leaves do |dir, scratch, tag|
      FileUtils.mkdir_p(File.join(dir, name || yield, scratch, tag))
    end
  end

  def push(value) = push_dir(format("%03d", value))

  def byte_op(op, candidates = 256)
    replace_active_leaves do |dir, scratch, tag|
      candidates.times { |v| FileUtils.mkdir_p(File.join(dir, format("%03d", v), scratch, tag)) }
    end
    cut(op)
  end

  def copy2 = byte_op("copy2")
  def inc2 = byte_op("inc2")
  def dec2 = byte_op("dec2")
  def inc2_mod4 = byte_op("inc2-mod4", 4)
  def dec2_mod4 = byte_op("dec2-mod4", 4)

  def copy4 = byte_op("copy4")
  def inc4 = byte_op("inc4")
  def dec4 = byte_op("dec4")

  def expand(template, values)
    slot = template.rindex("x")
    values.map do |v|
      candidate = template.dup
      candidate[slot] = v
      candidate
    end
  end

  def fill(carries, result: false)
    replace_active_leaves do |dir, scratch, tag|
      dirs = result ? expand(dir, "0".."9") : [dir]
      rows = expand(scratch, carries)
      dirs.each do |target|
        rows.each { |row| FileUtils.mkdir_p(File.join(target, row, tag)) }
      end
    end
  end

  def tidy
    leaves.each do |leaf|
      scratch = File.dirname(leaf)
      File.rename(scratch, File.join(File.dirname(scratch), "xxx"))
    end
  end

  def arithmetic(op)
    push_dir("xxx")
    %w[xxd xdx dxx].each do |slice|
      fill("0".."1", result: true)
      cut(op, slice)
    end
    tidy
  end

  def add = arithmetic("add")
  def sub = arithmetic("sub")

  def predicate(op, carries)
    %w[xxd xdx].each do |slice|
      fill(carries)
      cut(op, slice)
    end
    branch
    cut(op, "dxx")
    tidy
  end

  def lt = predicate("lt", "0".."1")
  def lt_ends = predicate("lt-ends", "0".."1")
  def div3 = predicate("div3", "0".."2")

  def div5
    branch
    cut("div5", "xxd")
  end
end
