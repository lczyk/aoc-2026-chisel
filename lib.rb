require "fileutils"
require "open3"
require "yaml"

module ChiselMachine
  ROOTFS1 = File.expand_path("rootfs1", __dir__)
  ROOTFS2 = File.expand_path("rootfs2", __dir__)
  SLICES_DIR = File.expand_path("slices", __dir__)
  KEY_FILE = File.expand_path(".chisel-proxy.key", __dir__)

  module_function

  def root
    @root ||= ROOTFS1
  end

  def reset
    FileUtils.rm_rf(ROOTFS1)
    FileUtils.rm_rf(ROOTFS2)
    @root = ROOTFS1
    FileUtils.mkdir_p(File.join(@root, "x"))
    FileUtils.mkdir_p(ROOTFS2)
  end

  def put(id, *values, root: self.root)
    dir = File.join(root, "x", id.to_s, *values.map { |v| format("%03d", v) })
    FileUtils.mkdir_p(dir)
    FileUtils.touch(File.join(dir, "xxx.t"))
  end

  def leaves(root = self.root)
    Dir.glob(File.join(root, "x", "**", "*")).select { |p| File.file?(p) }.sort
  end

  def active_leaves(root = self.root)
    leaves(root).select { |p| p.end_with?("t") }
  end

  def active_ids(root = self.root)
    x_dir = File.join(root, "x")
    active_leaves(root).map { |leaf| leaf.delete_prefix("#{x_dir}/").split("/").first }
  end

  def any_active?(root = self.root)
    !active_leaves(root).empty?
  end

  def records(root = self.root)
    x_dir = File.join(root, "x")
    leaves(root).to_h do |leaf|
      parts = leaf.delete_prefix("#{x_dir}/").split("/")
      [parts.first, parts[1...-1].map(&:to_i)]
    end
  end

  def branch(root = self.root)
    leaves(root).each do |leaf|
      if leaf.end_with?("t")
        FileUtils.touch("#{leaf}f")
        FileUtils.mv(leaf, "#{leaf}t")
      else
        FileUtils.mv(leaf, "#{leaf}f")
      end
    end
  end

  def flip(root = self.root)
    leaves(root).each do |leaf|
      if leaf.end_with?("tt")
        FileUtils.mv(leaf, "#{leaf[0...-1]}f")
      elsif leaf.end_with?("tf")
        FileUtils.mv(leaf, "#{leaf[0...-1]}t")
      end
    end
  end

  def join(root = self.root)
    leaves(root).each do |leaf|
      next if leaf[-2] == "."
      FileUtils.mv(leaf, leaf[0...-1])
    end
  end

  def enter(root = self.root)
    leaves(root).each do |leaf|
      FileUtils.mv(leaf, "#{leaf}#{leaf[-1]}")
    end
  end

  def narrow(root = self.root)
    leaves(root).each do |leaf|
      raise "narrow requires depth >= 2 (got #{File.basename(leaf)})" if File.extname(leaf).length < 4
      FileUtils.mv(leaf, "#{leaf[0...-2]}#{leaf[-1]}")
    end
  end

  def fill(root = self.root)
    active_leaves(root).each do |leaf|
      parent = File.dirname(leaf)
      file = File.basename(leaf)
      pbase = File.basename(parent)

      if pbase.include?("x")
        base = File.dirname(parent)
        dir_tpl = pbase
        remove = parent
      else
        base = parent
        dir_tpl = "xxx"
        remove = leaf
      end

      di = dir_tpl.rindex("x")
      fi = file.rindex("x")

      ("0".."9").each do |d|
        ndir = dir_tpl.dup
        ndir[di] = d
        dir_path = File.join(base, ndir)
        FileUtils.mkdir_p(dir_path)

        ("0".."1").each do |c|
          nfile = file.dup
          nfile[fi] = c
          FileUtils.touch(File.join(dir_path, nfile))
        end
      end

      FileUtils.rm_rf(remove)
    end
  end

  def fill_carry(values = "0".."1", root: self.root)
    active_leaves(root).each do |leaf|
      dir = File.dirname(leaf)
      file = File.basename(leaf)
      fi = file.rindex("x")

      values.each do |c|
        nfile = file.dup
        nfile[fi] = c
        FileUtils.touch(File.join(dir, nfile))
      end

      FileUtils.rm_f(leaf)
    end
  end

  def push(value, root: self.root)
    dir_name = format("%03d", value)
    active_leaves(root).each do |leaf|
      target_dir = File.join(File.dirname(leaf), dir_name)
      FileUtils.mkdir_p(target_dir)
      FileUtils.mv(leaf, File.join(target_dir, File.basename(leaf)))
    end
  end

  def collapse(count = 2, root: self.root)
    x_dir = File.join(root, "x")
    active_leaves(root).each do |leaf|
      parts = leaf.delete_prefix("#{x_dir}/").split("/")
      id = parts.first
      stack = parts[1...-1]
      kept = stack[0...-(count + 1)] + [stack.last]
      target_dir = File.join(x_dir, id, *kept)
      FileUtils.mkdir_p(target_dir)
      FileUtils.mv(leaf, File.join(target_dir, File.basename(leaf)))
      dir = File.dirname(leaf)
      while dir != x_dir && Dir.empty?(dir)
        Dir.rmdir(dir)
        dir = File.dirname(dir)
      end
    end
  end

  def tidy(root = self.root)
    leaves(root).each do |leaf|
      tag = File.extname(leaf)
      target = File.join(File.dirname(leaf), "xxx#{tag}")
      FileUtils.mv(leaf, target) unless leaf == target
    end
  end

  def cut(op, slice = nil)
    src = root
    dst = src == ROOTFS1 ? ROOTFS2 : ROOTFS1

    slice_src = File.expand_path(File.exist?(op) ? op : File.join(SLICES_DIR, "#{op}.yaml"))
    doc = YAML.safe_load_file(slice_src)
    pkg = doc["package"]
    slice_name, slice_def = if slice
      [slice.to_s, doc["slices"].fetch(slice.to_s)]
    else
      doc["slices"].first
    end
    globs = slice_def["contents"].keys

    globs.each do |glob|
      # /**/ requires >= 1 path segment in chisel
      dummy = glob.sub(%r{\A/\?/\*\*/}, "_/d/").tr("?*", "0")
      path = File.join(src, dummy)
      FileUtils.mkdir_p(File.dirname(path))
      FileUtils.touch(path)
    end

    FileUtils.rm_rf(dst)
    FileUtils.mkdir_p(dst)

    cmd = [
      "chisel-proxy", "cut",
      "--key", KEY_FILE,
      "#{pkg}=#{src}", slice_src,
      "--", "--root", dst, "#{pkg}_#{slice_name}"
    ]
    output, status = Open3.capture2e(*cmd, chdir: __dir__)
    raise "chisel-proxy cut failed:\n#{output}" unless status.success?

    FileUtils.rm_rf(File.join(dst, "_"))
    @root = dst
  end

  def add
    %w[xxd xdx dxx].each do |slice|
      fill
      cut("add", slice)
    end
    tidy
  end

  def sub
    %w[xxd xdx dxx].each do |slice|
      fill
      cut("sub", slice)
    end
    tidy
  end

  def lt
    %w[xxd xdx].each do |slice|
      fill_carry
      cut("lt", slice)
    end
    branch
    cut("lt", "dxx")
    tidy
  end

  def div3
    %w[xxd xdx].each do |slice|
      fill_carry("0".."2")
      cut("div3", slice)
    end
    branch
    cut("div3", "dxx")
    tidy
  end

  def div5
    branch
    cut("div5", "xxd")
  end
end
