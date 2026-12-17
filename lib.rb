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
    FileUtils.mkdir_p(File.join(@root, "x"))
  end

  def touch(path)
    FileUtils.mkdir_p(File.dirname(path))
    FileUtils.touch(path)
  end

  def put(id, *values)
    stack = values.map { |v| format("%03d", v) }
    touch(File.join(@root, "x", id.to_s, *stack, "xxx.t"))
  end

  def leaves
    Dir.glob(File.join(@root, "x", "**", "*")).select { |path| File.file?(path) }.sort
  end

  def active_leaves = leaves.grep(/t\z/)
  def any_active? = active_leaves.any?

  def record(leaf)
    File.dirname(leaf).delete_prefix("#{@root}/x/").split("/")
  end

  def active_ids = active_leaves.map { |leaf| record(leaf).first }

  def records
    leaves.to_h do |leaf|
      id, *stack = record(leaf)
      [id, stack.map(&:to_i)]
    end
  end

  def seed_dummies(globs)
    # chisel needs a match for every glob and at least one segment for /**/.
    globs.each do |glob|
      dummy = glob.sub("/?/", "_/").tr("?*", "0")
      touch(File.join(@root, dummy))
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
      FileUtils.touch("#{leaf}f") if leaf.end_with?("t")
      FileUtils.mv(leaf, leaf + leaf[-1])
    end
  end

  def flip
    leaves.each do |leaf|
      next unless leaf[-2] == "t"
      FileUtils.mv(leaf, leaf.chop + (leaf.end_with?("t") ? "f" : "t"))
    end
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

  def push_dir(name)
    active_leaves.each do |leaf|
      dir = File.join(File.dirname(leaf), name)
      FileUtils.mkdir_p(dir)
      FileUtils.mv(leaf, dir)
    end
  end

  def push(value) = push_dir(format("%03d", value))

  def byte_op(op, candidates = 256)
    active_leaves.each do |leaf|
      dir, file = File.split(leaf)
      candidates.times { |v| touch(File.join(dir, format("%03d", v), file)) }
      FileUtils.rm_f(leaf)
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
    active_leaves.each do |leaf|
      dir, file = File.split(leaf)
      dirs = result ? expand(dir, "0".."9") : [dir]
      files = expand(file, carries)
      dirs.each do |target|
        FileUtils.mkdir_p(target)
        files.each { |name| FileUtils.touch(File.join(target, name)) }
      end
      FileUtils.rm_f(leaf)
    end
  end

  def tidy
    leaves.each do |leaf|
      target = File.join(File.dirname(leaf), "xxx#{File.extname(leaf)}")
      File.rename(leaf, target)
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
