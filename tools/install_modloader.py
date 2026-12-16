import struct, zlib, os
from parse_vx_traps import MarshalReader, decode_str, BASE

def encode_fixnum(n):
    if n == 0:
        return b'\x00'
    if 0 < n < 123:
        return bytes([n + 5])
    if -123 <= n < 0:
        return bytes([256 + (n - 5)])
    if n > 0:
        b = n.to_bytes((n.bit_length() + 7) // 8, 'little')
        return bytes([len(b)]) + b
    raise ValueError(f"Unsupported negative fixnum: {n}")

def dump_scripts_rvdata(scripts):
    # scripts: list of (int_id, str_name, bytes_compressed)
    out = bytearray(b'\x04\x08[')
    out += encode_fixnum(len(scripts))
    sym_E_defined = False
    for sid, name, comp in scripts:
        out += b'[' + encode_fixnum(3)
        out += b'i' + encode_fixnum(sid)
        name_bytes = name.encode('utf-8') if isinstance(name, str) else name
        out += b'I"' + encode_fixnum(len(name_bytes)) + name_bytes
        out += encode_fixnum(1)
        if not sym_E_defined:
            out += b':' + encode_fixnum(1) + b'E'
            sym_E_defined = True
        else:
            out += b';' + encode_fixnum(0)
        out += b'T'
        out += b'"' + encode_fixnum(len(comp)) + comp
    return bytes(out)

scripts_path = os.path.join(BASE, 'scripts.rvdata')
orig_scripts = MarshalReader(open(scripts_path, 'rb').read()).read()

# Convert to clean tuples and remove any previous ModLoader
clean_scripts = []
for item in orig_scripts:
    sid = item[0]
    name = decode_str(item[1])
    comp = item[2] if isinstance(item[2], (bytes, bytearray)) else bytes(item[2])
    if name == 'ModLoader':
        continue
    clean_scripts.append((sid, name, bytes(comp)))

MODLOADER_RUBY = r'''#==============================================================================
# ■ ModLoader v2.0.0 (RGSS2 / RPG Maker VX - MelonLoader Style)
#   - 전용 컬러 콘솔 창 (AllocConsole + WriteConsoleW UTF-16LE 한글 완벽 지원)
#   - Ruby 모드 로더 (Mods/*.rb, Mods/*/init.rb)
#   - Native x86 DLL 로더 (Mods/*.dll, Mods/*/*.dll + 라이프사이클 콜백)
#==============================================================================
module ModLoader
  VERSION          = "2.1.0"
  MODS_DIR         = "Mods"
  CORE_DLL         = "CheongnyeonCore.dll"
  LOG_DIR          = "log"
  LOG_ARCHIVE_DIR  = "log/log-hwa"
  LOG_PATH         = "log/latest.log"
  MAX_ARCHIVE_LOGS = 10

  @loaded_rb       = []
  @loaded_dll      = []
  @core_active     = false
  @dll_on_update   = []
  @dll_on_map_load = []
  @dll_on_unload   = []

  #--------------------------------------------------------------------------
  # ● Win32API & Console 서브모듈
  #--------------------------------------------------------------------------
  module Console
    STD_OUTPUT_HANDLE = -11
    CP_UTF8           = 65001

    COLOR_GRAY    = 0x08
    COLOR_WHITE   = 0x07
    COLOR_CYAN    = 0x0B
    COLOR_GREEN   = 0x0A
    COLOR_MAGENTA = 0x0D
    COLOR_YELLOW  = 0x0E
    COLOR_RED     = 0x0C
    COLOR_TEAL    = 0x03

    @active  = false
    @h_out   = 0

    def self.active?
      @active
    end

    def self.init_apis
      return if @apis_ready
      @alloc_console       = Win32API.new('kernel32', 'AllocConsole', [], 'i')
      @get_std_handle      = Win32API.new('kernel32', 'GetStdHandle', ['l'], 'l')
      @set_console_title_w = Win32API.new('kernel32', 'SetConsoleTitleW', ['p'], 'i')
      @set_console_out_cp  = Win32API.new('kernel32', 'SetConsoleOutputCP', ['i'], 'i')
      @set_console_attr    = Win32API.new('kernel32', 'SetConsoleTextAttribute', ['l', 'i'], 'i')
      @write_console_w     = Win32API.new('kernel32', 'WriteConsoleW', ['l', 'p', 'l', 'p', 'p'], 'i')
      @mb_to_wc            = Win32API.new('kernel32', 'MultiByteToWideChar', ['i', 'l', 'p', 'l', 'p', 'l'], 'i')
      @find_window_a       = Win32API.new('user32',   'FindWindowA', ['p', 'p'], 'l')
      @set_foreground      = Win32API.new('user32',   'SetForegroundWindow', ['l'], 'i')
      @apis_ready = true
    end

    def self.utf8_to_utf16(str)
      init_apis
      s = str.to_s
      return "\0\0" if s.empty?
      wlen = @mb_to_wc.call(CP_UTF8, 0, s, -1, nil, 0)
      return "\0\0" if wlen <= 0
      buf = "\0" * (wlen * 2)
      @mb_to_wc.call(CP_UTF8, 0, s, -1, buf, wlen)
      buf
    end

    def self.open(title)
      return if @active
      init_apis
      @alloc_console.call
      @set_console_out_cp.call(CP_UTF8)
      @h_out = @get_std_handle.call(STD_OUTPUT_HANDLE)
      @set_console_title_w.call(utf8_to_utf16(title))
      @active = (@h_out != 0 && @h_out != -1)
    rescue Exception
      @active = false
    end

    def self.write_raw(text, color = COLOR_WHITE)
      return unless @active
      @set_console_attr.call(@h_out, color)
      wbuf = utf8_to_utf16(text)
      chars = (wbuf.size / 2) - 1
      return if chars <= 0
      written = "\0\0\0\0"
      @write_console_w.call(@h_out, wbuf, chars, written, nil)
      @set_console_attr.call(@h_out, COLOR_WHITE)
    rescue Exception
    end

    def self.focus_game_window
      return unless @apis_ready
      hwnd = @find_window_a.call("RGSS Player", nil)
      @set_foreground.call(hwnd) if hwnd && hwnd != 0
    rescue Exception
    end

    def self.banner
      return unless @active
      line = "=" * 62 + "\r\n"
      write_raw(line, COLOR_CYAN)
      write_raw("  Cheongnyeon ModLoader v#{ModLoader::VERSION}  (MelonLoader Style)\r\n", COLOR_GREEN)
      write_raw("  Engine : RPG Maker VX (RGSS202E.dll / Ruby 1.8.1 / x86)\r\n", COLOR_WHITE)
      write_raw("  Target : 청년이여 그곳을 나와라 v2.0.2\r\n", COLOR_WHITE)
      write_raw("  Loader : Mods\\*.rb  &  Mods\\*.dll (Native x86)\r\n", COLOR_MAGENTA)
      write_raw(line, COLOR_CYAN)
    end
  end

  #--------------------------------------------------------------------------
  # ● 사전 설정 확인 (콘솔창 활성화 여부)
  #--------------------------------------------------------------------------
  def self.console_enabled_in_config?
    enabled = true
    return enabled unless File.directory?("hwa key")
    Dir.glob("hwa key/*.txt").sort.each do |path|
      next unless File.file?(path)
      File.readlines(path).each do |line|
        line = line.sub(/\A\xEF\xBB\xBF/, "").strip
        next if line.empty? || line =~ /\A(?:#|;|\/\/)/
        next unless line.include?("=")
        k, v = line.split("=", 2)
        if k.strip.downcase == "console"
          val = v.strip.downcase
          enabled = !(%w[false off 0 no n].include?(val))
        end
      end
    end
    enabled
  rescue Exception
    true
  end

  #--------------------------------------------------------------------------
  # ● 통합 로깅 (콘솔 컬러 출력 + Mods/modloader.log 동시 기록)
  #--------------------------------------------------------------------------
  def self.timestamp
    t = Time.now
    sprintf("%02d:%02d:%02d.%03d", t.hour, t.min, t.sec, (t.usec / 1000) % 1000)
  end

  def self.log_tag(tag, msg, tag_color = Console::COLOR_CYAN, msg_color = Console::COLOR_WHITE)
    ts = timestamp
    if Console.active?
      Console.write_raw("[#{ts}] ", Console::COLOR_GRAY)
      Console.write_raw("[#{tag}] ", tag_color)
      Console.write_raw("#{msg}\r\n", msg_color)
    end
    Dir.mkdir(LOG_DIR) unless File.directory?(LOG_DIR)
    File.open(LOG_PATH, "a") { |f| f.puts("[#{ts}] [#{tag}] #{msg}") }
  rescue Exception
  end

  def self.log(msg)
    log_tag("ModLoader", msg, Console::COLOR_CYAN, Console::COLOR_WHITE)
  end

  def self.info(msg)
    log_tag("INFO", msg, Console::COLOR_GREEN, Console::COLOR_WHITE)
  end

  def self.warn(msg)
    log_tag("WARN", msg, Console::COLOR_YELLOW, Console::COLOR_YELLOW)
  end

  def self.error(msg)
    log_tag("ERROR", msg, Console::COLOR_RED, Console::COLOR_RED)
  end

  def self.dll_log(msg)
    log_tag("DLL", msg, Console::COLOR_MAGENTA, Console::COLOR_WHITE)
  end

  def self.skip_log(msg)
    log_tag("SKIP", msg, Console::COLOR_TEAL, Console::COLOR_WHITE)
  end

  def self.loaded_mods
    @loaded_rb
  end

  def self.loaded_dlls
    @loaded_dll
  end

  #--------------------------------------------------------------------------
  # ● PE 헤더 사전 검사 (x86 vs x64 / .NET 판별)
  #--------------------------------------------------------------------------
  def self.inspect_pe(path)
    File.open(path, "rb") do |f|
      dos = f.read(64)
      return [:invalid, "Too small"] if dos.nil? || dos.size < 64 || dos[0, 2] != "MZ"
      pe_off = dos[60, 4].unpack("V")[0]
      f.seek(pe_off)
      pe_hdr = f.read(24)
      return [:invalid, "Missing PE signature"] if pe_hdr.nil? || pe_hdr.size < 24 || pe_hdr[0, 4] != "PE\0\0"
      machine = pe_hdr[4, 2].unpack("v")[0]
      opt_size = pe_hdr[20, 2].unpack("v")[0]
      opt = opt_size >= 224 ? f.read(opt_size) : ""
      is_clr = false
      if machine == 0x014C && opt.size >= 216
        # PE32 DataDirectory[14] = CLR Runtime Header (offset 96 + 14*8 = 208)
        clr_rva, clr_sz = opt[208, 8].unpack("VV")
        is_clr = (clr_rva != 0 && clr_sz != 0)
      end
      return [:x86, is_clr ? "x86/.NET" : "x86"] if machine == 0x014C
      return [:x64, "x64"] if machine == 0x8664
      return [:other, sprintf("machine=0x%04X", machine)]
    end
  rescue Exception => e
    [:error, e.message]
  end

  #--------------------------------------------------------------------------
  # ● Native x86 Core & DLL 로더 (CheongnyeonCore.dll SEH 격리 + 폴백 지원)
  #--------------------------------------------------------------------------
  def self.init_native_core
    return false unless File.exist?(CORE_DLL)
    @core_init           = Win32API.new(CORE_DLL, 'Core_Init', [], 'i')
    @core_load_mod_w     = Win32API.new(CORE_DLL, 'Core_LoadModW', ['p', 'p'], 'i')
    @core_get_summary    = Win32API.new(CORE_DLL, 'Core_GetLastSummary', [], 'l')
    @core_dispatch_upd   = Win32API.new(CORE_DLL, 'Core_DispatchUpdate', [], 'v')
    @core_dispatch_map   = Win32API.new(CORE_DLL, 'Core_DispatchMapLoad', ['i'], 'v')
    @core_dispatch_unld  = Win32API.new(CORE_DLL, 'Core_DispatchUnload', [], 'v')
    abi = @core_init.call
    @core_active = (abi > 0)
    dll_log("Native Core active: #{CORE_DLL} (HostAPI ABI v#{abi}, SEH crash isolation ON)") if @core_active
    @core_active
  rescue Exception => e
    warn("Native Core init failed (#{e.message}), falling back to direct LoadLibraryW")
    @core_active = false
  end

  def self.read_c_string(ptr, max_len = 512)
    return nil unless ptr && ptr != 0
    len = @lstrlen_a.call(ptr)
    len = max_len if len > max_len
    return nil if len <= 0
    buf = "\0" * len
    @rtl_move_memory.call(buf, ptr, len)
    buf
  end

  def self.load_dlls
    @load_library_w  ||= Win32API.new('kernel32', 'LoadLibraryW', ['p'], 'l')
    @get_proc_addr   ||= Win32API.new('kernel32', 'GetProcAddress', ['l', 'p'], 'l')
    @get_last_error  ||= Win32API.new('kernel32', 'GetLastError', [], 'l')
    @lstrlen_a       ||= Win32API.new('kernel32', 'lstrlenA', ['l'], 'i')
    @rtl_move_memory ||= Win32API.new('kernel32', 'RtlMoveMemory', ['p', 'l', 'l'], 'v')

    init_native_core

    dll_files = (Dir.glob("#{MODS_DIR}/*.dll") + Dir.glob("#{MODS_DIR}/*/*.dll")).uniq.sort
    dll_files.each do |rel_path|
      next if rel_path =~ /(?:^|\/)disabled\//i
      arch, desc = inspect_pe(rel_path)
      if arch == :x64
        warn("Skipping x64 DLL (RGSS2 is 32-bit x86): #{rel_path}")
        next
      elsif arch != :x86
        error("Invalid DLL (#{desc}): #{rel_path}")
        next
      end

      full_path = File.expand_path(rel_path).gsub("/", "\\")
      if @core_active
        res = @core_load_mod_w.call(Console.utf8_to_utf16(full_path), rel_path)
        if res < 0
          err_code = (res <= -1000) ? -(res + 1000) : res
          error("Core_LoadModW failed (code=#{err_code}): #{rel_path}")
          next
        end
        summary = read_c_string(@core_get_summary.call) || rel_path
        @loaded_dll << { :path => rel_path, :slot => res, :summary => summary }
        dll_log("Loaded [#{desc}] #{summary}")
        next
      end

      win_rel = rel_path.gsub("/", "\\")
      hmod = @load_library_w.call(Console.utf8_to_utf16(full_path))
      if hmod == 0
        err = @get_last_error.call
        error("LoadLibraryW failed (code=#{err}): #{rel_path}")
        next
      end

      info_str = nil
      if @get_proc_addr.call(hmod, "Mod_GetInfo") != 0
        begin
          ptr = Win32API.new(win_rel, "Mod_GetInfo", [], 'l').call
          info_str = read_c_string(ptr, 256)
        rescue Exception => e
          warn("Mod_GetInfo error in #{rel_path}: #{e.message}")
        end
      end

      hooks = []
      %w[Mod_OnLoad OnModLoad Initialize].each do |sym|
        if @get_proc_addr.call(hmod, sym) != 0
          begin
            Win32API.new(win_rel, sym, [], 'v').call
            hooks << sym
          rescue Exception => e
            error("#{sym} error in #{rel_path}: #{e.message}")
          end
          break
        end
      end
      %w[Mod_OnUpdate OnUpdate].each do |sym|
        if @get_proc_addr.call(hmod, sym) != 0
          @dll_on_update << [rel_path, Win32API.new(win_rel, sym, [], 'v')]
          hooks << sym
          break
        end
      end
      %w[Mod_OnMapLoad OnMapLoad].each do |sym|
        if @get_proc_addr.call(hmod, sym) != 0
          @dll_on_map_load << [rel_path, Win32API.new(win_rel, sym, ['i'], 'v')]
          hooks << sym
          break
        end
      end
      %w[Mod_OnUnload OnModUnload].each do |sym|
        if @get_proc_addr.call(hmod, sym) != 0
          @dll_on_unload << [rel_path, Win32API.new(win_rel, sym, [], 'v')]
          hooks << sym
          break
        end
      end

      @loaded_dll << { :path => rel_path, :handle => hmod, :info => info_str, :hooks => hooks }
      label = info_str ? "#{rel_path} -> #{info_str}" : rel_path
      hook_txt = hooks.empty? ? "DllMain only" : hooks.join(", ")
      dll_log("Loaded [#{desc}] #{label} (#{hook_txt})")
    end
  end

  def self.dispatch_dll_update
    if @core_active
      @core_dispatch_upd.call
      return
    end
    return if @dll_on_update.empty?
    @dll_on_update.each { |pair| pair[1].call }
  rescue Exception => e
    error("DLL OnUpdate error: #{e.message}")
  end

  def self.dispatch_dll_map_load(map_id)
    if @core_active
      @core_dispatch_map.call(map_id.to_i)
      return
    end
    return if @dll_on_map_load.empty?
    @dll_on_map_load.each { |pair| pair[1].call(map_id.to_i) }
  rescue Exception => e
    error("DLL OnMapLoad error: #{e.message}")
  end

  def self.dispatch_dll_unload
    if @core_active
      @core_dispatch_unld.call rescue nil
      return
    end
    return if @dll_on_unload.empty?
    @dll_on_unload.each { |pair| pair[1].call rescue nil }
  end

  #--------------------------------------------------------------------------
  # ● 메인 로드 진입점
  #--------------------------------------------------------------------------
  def self.archive_previous_log
    return unless File.exist?(LOG_PATH)
    Dir.mkdir(LOG_ARCHIVE_DIR) unless File.directory?(LOG_ARCHIVE_DIR)
    prev_ts = File.mtime(LOG_PATH).strftime("%Y%m%d_%H%M%S") rescue Time.now.strftime("%Y%m%d_%H%M%S")
    dest = "#{LOG_ARCHIVE_DIR}/modloader_#{prev_ts}.log"
    idx = 1
    while File.exist?(dest)
      dest = "#{LOG_ARCHIVE_DIR}/modloader_#{prev_ts}_#{idx}.log"
      idx += 1
    end
    File.rename(LOG_PATH, dest) rescue nil

    # 최대 MAX_ARCHIVE_LOGS(10)개까지만 보관 (오래된 로그 자동 삭제)
    archives = Dir.glob("#{LOG_ARCHIVE_DIR}/*.log").sort_by { |p| File.mtime(p).to_f rescue 0.0 }
    while archives.size > MAX_ARCHIVE_LOGS
      old = archives.shift
      File.delete(old) rescue nil
    end
  rescue Exception
  end

  def self.load_all
    Dir.mkdir(MODS_DIR) unless File.directory?(MODS_DIR)
    Dir.mkdir(LOG_DIR)  unless File.directory?(LOG_DIR)
    archive_previous_log
    File.open(LOG_PATH, "w") { |f| f.puts("=== Cheongnyeon ModLoader v#{VERSION} Start ===") } rescue nil

    if console_enabled_in_config?
      Console.open("청년이여 그곳을 나와라 - ModLoader v#{VERSION} Console")
      Console.banner
    end

    log("Scanning '#{MODS_DIR}' for Ruby (*.rb) and Native DLL (*.dll) mods...")

    # 1. Ruby mods
    rb_files = (Dir.glob("#{MODS_DIR}/*.rb") + Dir.glob("#{MODS_DIR}/*/init.rb")).uniq.sort
    rb_files.each do |path|
      next if path =~ /(?:^|\/)disabled\//i
      begin
        code = File.read(path)
        code.sub!(/\A\xEF\xBB\xBF/, "")
        eval(code, TOPLEVEL_BINDING, path, 1)
        @loaded_rb << path
        log_tag("RubyMod", "Loaded: #{path}", Console::COLOR_GREEN, Console::COLOR_WHITE)
      rescue Exception => e
        error("ERROR in #{path}: #{e.class}: #{e.message}\n  #{e.backtrace.first(5).join("\n  ")}")
      end
    end

    # 2. Native x86 DLL mods
    load_dlls

    info("Ready! Loaded #{@loaded_rb.size} Ruby mod(s), #{@loaded_dll.size} Native DLL mod(s).")
    Console.focus_game_window
  end
end

#--------------------------------------------------------------------------
# ● DLL 라이프사이클 훅 (Scene_Base#update / Game_Map#setup / at_exit)
#--------------------------------------------------------------------------
if defined?(Scene_Base) && Scene_Base.method_defined?(:update)
  class Scene_Base
    alias modloader_orig_scene_update update
    def update
      modloader_orig_scene_update
      ModLoader.dispatch_dll_update
    end
  end
end

if defined?(Game_Map) && Game_Map.method_defined?(:setup)
  class Game_Map
    alias modloader_orig_map_setup setup
    def setup(map_id)
      modloader_orig_map_setup(map_id)
      ModLoader.dispatch_dll_map_load(map_id)
    end
  end
end

at_exit { ModLoader.dispatch_dll_unload }

ModLoader.load_all
'''

modloader_comp = zlib.compress(MODLOADER_RUBY.encode('utf-8'))
# Insert right before Main (index of 'Main')
main_idx = next((i for i, x in enumerate(clean_scripts) if x[1] == 'Main'), len(clean_scripts))
clean_scripts.insert(main_idx, (99990001, 'ModLoader', modloader_comp))

new_bytes = dump_scripts_rvdata(clean_scripts)
# Verify round-trip parse
verify = MarshalReader(new_bytes).read()
assert len(verify) == len(clean_scripts)
assert decode_str(verify[main_idx][1]) == 'ModLoader'
with open(scripts_path, 'wb') as f:
    f.write(new_bytes)
print(f"Injected ModLoader v2.0 into scripts.rvdata ({len(clean_scripts)} scripts, {len(new_bytes)} bytes)")
