#==============================================================================
# ■ 05_hook_dumper.rb
#   Unity의 Assembly-CSharp / dump.cs 처럼 이 게임에서 후킹 가능한 모든 게임 클래스,
#   실제 파라미터 시그니처, 원본 RGSS2 스크립트, 스위치/변수/맵/커먼이벤트를
#   게임 폴더 내 'HookDump\' (Mods 폴더 옆)에 자동 생성합니다.
#   - hwa key\config.txt 에서 dump_hooks = true 로 저장하면 실시간으로 즉시 생성!
#==============================================================================
module HookDumper
  OUT_DIR     = "HookDump"
  SCRIPTS_DIR = "HookDump/Scripts_Source"

  RUBY_STDLIB_NAMES = %w[
    Array Bignum Binding Class Comparable Continuation Data Dir Enumerable
    Exception FalseClass File FileTest Fixnum Float GC Hash IO Integer Kernel
    Marshal MatchData Math Method Module NilClass Numeric Object ObjectSpace
    Precision Proc Process Range Regexp Signal String Struct Symbol Thread
    ThreadGroup Time TrueClass UnboundMethod Win32API Zlib Interrupt SystemExit
    SignalException Fatal
  ]

  @dumped_this_toggle = false

  def self.log(msg)
    if defined?(ModLoader) && ModLoader.respond_to?(:log_tag)
      ModLoader.log_tag("Dump", msg, ModLoader::Console::COLOR_YELLOW, ModLoader::Console::COLOR_WHITE)
    end
  end

  def self.format_args(arity)
    if arity == 0
      ""
    elsif arity > 0
      "(" + (1..arity).map { |i| "arg#{i}" }.join(", ") + ")"
    else
      req = (-arity) - 1
      args = (1..req).map { |i| "arg#{i}" }
      args << "*args"
      "(" + args.join(", ") + ")"
    end
  end

  def self.safe_filename(name)
    s = name.to_s.gsub(/[\\\/:\*\?"<>\|]/, "_").strip
    s = "unnamed" if s.empty?
    s
  end

  def self.ruby_stdlib_module?(m)
    n = m.name.to_s
    return true if n.empty?
    return true if n =~ /\A(?:Errno|File|IO|Zlib|Struct|Process|Signal|GC|Marshal|Math|ObjectSpace|Thread)::/
    return true if RUBY_STDLIB_NAMES.include?(n)
    return true if m.is_a?(Class) && (m <= Exception) && n != "RGSSError" && n != "Reset" rescue false
    false
  end

  def self.category_of(name)
    return [1, "Game Logic (Game_*)"]       if name =~ /\AGame_/
    return [2, "Scenes (Scene_*)"]          if name =~ /\AScene_/
    return [3, "UI & Sprites (Window_*, Sprite*)"] if name =~ /\A(?:Window_|Sprite)/
    return [4, "RGSS Engine & RPG Data"]    if name =~ /\A(?:RPG|Graphics|Input|Audio|Bitmap|Color|Font|Plane|Rect|Sprite|Table|Tilemap|Tone|Viewport|Window|Vocab|Sound|Cache|RGSSError)\b/
    return [5, "ModLoader & Loaded Mods"]   if name =~ /\A(?:ModLoader|HwaKeyConfig|StorySkip|WindowResize|HookDumper)\b/
    [0, "Custom Game Scripts (이 게임 고유 모듈/클래스)"]
  end

  #--------------------------------------------------------------------------
  # 1) Scripts_Source/*.rb 추출 + 실제 파라미터 시그니처 파싱 (0바이트/구분선 제외)
  #--------------------------------------------------------------------------
  def self.dump_scripts_and_parse_sigs
    Dir.mkdir(SCRIPTS_DIR) unless File.directory?(SCRIPTS_DIR)
    # 이전 덤프의 0바이트/잔여 파일 정리
    Dir.glob(File.join(SCRIPTS_DIR, "*.rb")).each { |p| File.delete(p) rescue nil }

    scripts = nil
    ["Data/scripts.rvdata", "Data/Scripts.rvdata"].each do |p|
      begin
        scripts = load_data(p)
        break if scripts
      rescue Exception
      end
    end
    return [0, {}, []] unless scripts.is_a?(Array)

    sigs = {}
    custom_scripts = []
    index_lines = ["# Scripts_Source Index (non-empty scripts only)\n"]
    count = 0
    in_custom_zone = false

    scripts.each_with_index do |entry, idx|
      _sid, name, comp = entry[0], entry[1].to_s, entry[2]
      in_custom_zone = true  if name.include?("소재")
      in_custom_zone = false if name.include?("메인") || name == "ModLoader" || name == "Main"

      code = ""
      begin
        code = Zlib::Inflate.inflate(comp) if comp && !comp.empty?
      rescue Exception => e
        code = "# Inflate error: #{e.message}\n"
      end
      next if code.strip.empty?

      fname = sprintf("%03d_%s.rb", idx, safe_filename(name))
      File.open(File.join(SCRIPTS_DIR, fname), "wb") { |f| f.write(code) }
      index_lines << sprintf("[%03d] %-32s (%6d bytes) -> %s\n", idx, name, code.size, fname)
      count += 1

      # Parse class/module + def real parameter names
      cur_ctx = nil
      defined_types = []
      code.each_line do |line|
        if line =~ /^\s*(?:class|module)\s+([A-Z][A-Za-z0-9_:]*)/
          cur_ctx = $1
          defined_types << cur_ctx unless defined_types.include?(cur_ctx)
        elsif cur_ctx && line =~ /^\s*def\s+(self\.)?([a-zA-Z0-9_?!=\[\]\+\-\*\/]+)\s*(\([^)]*\))?/
          is_self = !$1.nil?
          mname = $2
          params = $3 ? $3.strip : ""
          key = is_self ? "#{cur_ctx}.#{mname}" : "#{cur_ctx}##{mname}"
          sigs[key] = params
        end
      end

      if in_custom_zone
        custom_scripts << {
          :idx => idx,
          :name => name,
          :fname => fname,
          :size => code.size,
          :types => defined_types
        }
      end
    end

    File.open(File.join(OUT_DIR, "Scripts_Index.txt"), "w") { |f| f.write(index_lines.join) }
    [count, sigs, custom_scripts]
  end

  #--------------------------------------------------------------------------
  # 2) RGSS_Reference.rb : 게임·엔진·커스텀 클래스만 깔끔하게 분류 & 실제 파라미터 표기
  #--------------------------------------------------------------------------
  def self.dump_rgss_reference(sigs)
    path = File.join(OUT_DIR, "RGSS_Reference.rb")
    mods = []
    ObjectSpace.each_object(Module) do |m|
      next if ruby_stdlib_module?(m)
      mods << m
    end
    mods.sort! do |a, b|
      ca = category_of(a.name)[0]
      cb = category_of(b.name)[0]
      (ca == cb) ? (a.name <=> b.name) : (ca <=> cb)
    end

    File.open(path, "w") do |f|
      f.puts "#=============================================================================="
      f.puts "# RGSS_Reference.rb (Auto-generated by Cheongnyeon ModLoader v#{ModLoader::VERSION})"
      f.puts "# Generated at: #{Time.now}"
      f.puts "# Filtered Game / RGSS / Custom classes & modules: #{mods.size}"
      f.puts "# (Ruby built-in stdlib & Exception noise excluded)"
      f.puts "#------------------------------------------------------------------------------"
      f.puts "# [후킹 예시 - Ruby alias 방식 (Harmony Prefix/Postfix 대응)]"
      f.puts "#   class Game_Player"
      f.puts "#     alias mymod_orig_move_speed move_speed"
      f.puts "#     def move_speed"
      f.puts "#       base = mymod_orig_move_speed"
      f.puts "#       base + 1"
      f.puts "#     end"
      f.puts "#   end"
      f.puts "#=============================================================================="
      f.puts ""

      last_cat = nil
      mods.each do |m|
        cat_id, cat_label = category_of(m.name)
        if cat_id != last_cat
          f.puts "#=============================================================================="
          f.puts "# ■ #{cat_label}"
          f.puts "#=============================================================================="
          f.puts ""
          last_cat = cat_id
        end

        kind = m.is_a?(Class) ? "class" : "module"
        sup = (m.is_a?(Class) && m.superclass && m.superclass != Object) ? " < #{m.superclass.name}" : ""
        f.puts "#{kind} #{m.name}#{sup}"

        consts = m.constants.sort rescue []
        unless consts.empty?
          preview = consts.first(12).join(", ")
          preview += ", ... (#{consts.size} total)" if consts.size > 12
          f.puts "  # Constants: #{preview}"
        end

        s_methods = m.methods(false).sort rescue []
        s_methods.each do |mn|
          ar = m.method(mn).arity rescue 0
          p_str = sigs["#{m.name}.#{mn}"] || format_args(ar)
          f.puts "  def self.#{mn}#{p_str}; end"
        end

        pub_m  = m.public_instance_methods(false).sort rescue []
        prot_m = m.protected_instance_methods(false).sort rescue []
        priv_m = m.private_instance_methods(false).sort rescue []

        pub_m.each do |mn|
          ar = m.instance_method(mn).arity rescue 0
          p_str = sigs["#{m.name}##{mn}"] || format_args(ar)
          f.puts "  def #{mn}#{p_str}; end"
        end
        unless prot_m.empty?
          f.puts "  protected"
          prot_m.each do |mn|
            ar = m.instance_method(mn).arity rescue 0
            p_str = sigs["#{m.name}##{mn}"] || format_args(ar)
            f.puts "  def #{mn}#{p_str}; end"
          end
        end
        unless priv_m.empty?
          f.puts "  private"
          priv_m.each do |mn|
            ar = m.instance_method(mn).arity rescue 0
            p_str = sigs["#{m.name}##{mn}"] || format_args(ar)
            f.puts "  def #{mn}#{p_str}; end"
          end
        end

        f.puts "end"
        f.puts ""
      end
    end
    mods.size
  end

  #--------------------------------------------------------------------------
  # 3) Maps_And_CommonEvents.txt : 맵 / 커먼이벤트 / 스위치 / 변수 ID-이름표
  #--------------------------------------------------------------------------
  def self.dump_game_data_tables
    path = File.join(OUT_DIR, "Maps_And_CommonEvents.txt")
    File.open(path, "w") do |f|
      f.puts "=== MAPS (Data/MapInfos.rvdata) ==="
      begin
        infos = load_data("Data/MapInfos.rvdata")
        infos.keys.sort.each do |id|
          f.puts sprintf("  Map%03d : %s", id, infos[id].name.to_s)
        end
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end

      f.puts ""
      f.puts "=== COMMON EVENTS (Data/CommonEvents.rvdata) ==="
      begin
        ces = load_data("Data/CommonEvents.rvdata")
        ces.each_with_index do |ce, idx|
          next unless ce
          trig = %w[None Autorun Parallel][ce.trigger] || ce.trigger.to_s
          f.puts sprintf("  CE%03d : %-24s (trigger=%s, switch_id=%d, cmds=%d)", idx, ce.name.to_s, trig, ce.switch_id, ce.list ? ce.list.size : 0)
        end
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end

      f.puts ""
      f.puts "=== SWITCHES & VARIABLES (Data/System.rvdata) ==="
      begin
        sys = load_data("Data/System.rvdata")
        f.puts "--- Switches ---"
        sys.switches.each_with_index do |name, idx|
          next if idx == 0 || name.nil? || name.to_s.strip.empty?
          f.puts sprintf("  $game_switches[%03d] = %s", idx, name.to_s)
        end
        f.puts "--- Variables ---"
        sys.variables.each_with_index do |name, idx|
          next if idx == 0 || name.nil? || name.to_s.strip.empty?
          f.puts sprintf("  $game_variables[%03d] = %s", idx, name.to_s)
        end
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end
    end
  end

  #--------------------------------------------------------------------------
  # 4) Audio_And_BGM.txt : Audio/BGM·BGS·ME·SE 파일 목록 + 맵/이벤트별 BGM 사용 매핑
  #--------------------------------------------------------------------------
  def self.dump_audio_and_bgm
    path = File.join(OUT_DIR, "Audio_And_BGM.txt")
    bgm_files = []

    File.open(path, "w") do |f|
      f.puts "=============================================================================="
      f.puts " Audio_And_BGM.txt (Auto-generated by Cheongnyeon ModLoader v#{ModLoader::VERSION})"
      f.puts " Generated at: #{Time.now}"
      f.puts "=============================================================================="
      f.puts ""

      %w[BGM BGS ME SE].each do |sub|
        dir = File.join("Audio", sub)
        files = File.directory?(dir) ? Dir.glob(File.join(dir, "*")).select { |p| File.file?(p) }.sort : []
        bgm_files = files if sub == "BGM"
        f.puts "=== AUDIO/#{sub} (#{files.size} files) ==="
        files.each do |fp|
          sz_kb = (File.size(fp) / 1024.0) rescue 0.0
          f.puts sprintf("  %-52s (%7.1f KB)", File.basename(fp), sz_kb)
        end
        f.puts ""
      end

      f.puts "=== SYSTEM DEFAULT BGM / ME (Data/System.rvdata) ==="
      begin
        sys = load_data("Data/System.rvdata")
        [
          ["Title BGM",    sys.title_bgm],
          ["Battle BGM",   sys.battle_bgm],
          ["Battle End",   sys.battle_end_me],
          ["Gameover ME",  sys.gameover_me]
        ].each do |label, af|
          next unless af && af.respond_to?(:name)
          nm = af.name.to_s
          f.puts sprintf("  %-14s : %s (vol=%d, pitch=%d)", label, nm.empty? ? "(none)" : nm, af.volume, af.pitch)
        end
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end
      f.puts ""

      f.puts "=== BGM USAGE BY MAP (Autoplay & Event code 241) ==="
      begin
        infos = load_data("Data/MapInfos.rvdata")
        infos.keys.sort.each do |map_id|
          map_name = infos[map_id].name.to_s
          map_path = sprintf("Data/Map%03d.rvdata", map_id)
          map = load_data(map_path) rescue nil
          next unless map

          entries = []
          if map.autoplay_bgm && map.bgm && !map.bgm.name.to_s.empty?
            entries << sprintf("Autoplay: %s (vol=%d, pitch=%d)", map.bgm.name.to_s, map.bgm.volume, map.bgm.pitch)
          end

          if map.events
            map.events.keys.sort.each do |ev_id|
              ev = map.events[ev_id]
              next unless ev && ev.pages
              ev.pages.each_with_index do |pg, pi|
                next unless pg && pg.list
                pg.list.each do |cmd|
                  if cmd.code == 241 && cmd.parameters && cmd.parameters[0]
                    af = cmd.parameters[0]
                    nm = af.respond_to?(:name) ? af.name.to_s : af.to_s
                    nm = "(stop/empty)" if nm.empty?
                    vol = af.respond_to?(:volume) ? af.volume : 0
                    pit = af.respond_to?(:pitch) ? af.pitch : 0
                    entries << sprintf("EV%03d '%s' P%d: %s (vol=%d, pitch=%d)", ev_id, ev.name.to_s, pi + 1, nm, vol, pit)
                  end
                end
              end
            end
          end

          unless entries.empty?
            f.puts sprintf("[Map%03d] %s", map_id, map_name)
            entries.uniq.each { |e| f.puts "  - #{e}" }
          end
        end
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end

      f.puts ""
      f.puts "=== BGM USAGE IN COMMON EVENTS ==="
      begin
        ces = load_data("Data/CommonEvents.rvdata")
        found_ce = false
        ces.each_with_index do |ce, idx|
          next unless ce && ce.list
          ce.list.each do |cmd|
            if cmd.code == 241 && cmd.parameters && cmd.parameters[0]
              af = cmd.parameters[0]
              nm = af.respond_to?(:name) ? af.name.to_s : af.to_s
              f.puts sprintf("  CE%03d '%s': %s", idx, ce.name.to_s, nm.empty? ? "(stop/empty)" : nm)
              found_ce = true
            end
          end
        end
        f.puts "  (none)" unless found_ce
      rescue Exception => e
        f.puts "  (Error: #{e.message})"
      end
    end

    bgm_files.size
  end

  #--------------------------------------------------------------------------
  # 5) Hookable_Summary.md : 모더용 핵심 후킹 포인트 + 이 게임 고유 커스텀 스크립트 표
  #--------------------------------------------------------------------------
  def self.dump_summary(class_count, script_count, custom_scripts, bgm_count)
    path = File.join(OUT_DIR, "Hookable_Summary.md")
    File.open(path, "w") do |f|
      f.puts "# 청년이여 그곳을 나와라 — Hookable Reference Summary"
      f.puts ""
      f.puts "- **생성 시각:** #{Time.now}"
      f.puts "- **덤프된 게임/RGSS 클래스·모듈:** #{class_count}개 → `RGSS_Reference.rb` (Ruby 기본 노이즈 제외 + 실제 파라미터명 추출)"
      f.puts "- **추출된 게임 스크립트:** #{script_count}개 → `Scripts_Source/` (0바이트 빈 섹션 제외)"
      f.puts "- **맵/커먼이벤트/스위치/변수 표:** `Maps_And_CommonEvents.txt`"
      f.puts "- **BGM/BGS/ME/SE 목록 및 맵별 BGM 매핑:** `Audio_And_BGM.txt` (BGM #{bgm_count}곡)"
      f.puts ""
      f.puts "## 이 게임 고유 커스텀 스크립트 (`Scripts_Source/`)"
      f.puts "| 섹션 | 스크립트 이름 | 정의된 클래스/모듈 | 파일 |"
      f.puts "|---|---|---|---|"
      custom_scripts.each do |cs|
        types_str = cs[:types].empty? ? "-" : cs[:types].first(5).map { |t| "`#{t}`" }.join(", ")
        f.puts "| #{sprintf('%03d', cs[:idx])} | #{cs[:name]} | #{types_str} | `Scripts_Source/#{cs[:fname]}` |"
      end
      f.puts ""
      f.puts "## 주요 후킹 포인트 (Ruby Mod: `Mods/*.rb`)"
      f.puts "| 대상 클래스 | 대표 메서드 | 활용 예시 |"
      f.puts "|---|---|---|"
      f.puts "| `Game_Player` | `move_speed`, `passable?`, `update`, `reserve_transfer` | 이동 속도, 벽 통과, 워프 |"
      f.puts "| `Game_Map` | `setup(map_id)`, `update`, `events` | 맵 로드 시 이벤트 수정/함정 무효화 |"
      f.puts "| `Game_Interpreter` | `command_101`(대사), `command_102`(선택지), `command_230`(대기), `command_231`(픽처), `command_354`(타이틀복귀) | 스토리 스킵, 게임오버 차단, 이벤트 가로채기 |"
      f.puts "| `Window_Message` | `update`, `start_message`, `terminate_message` | 대화창 연출·속도 제어 |"
      f.puts "| `Scene_Map` | `start`, `update`, `terminate`, `do_new_game`, `do_load_game` | HUD 오버레이, 타이틀/세이브 훅 |"
      f.puts "| `Graphics` | `update`, `wait`, `fadeout`, `fadein` | 프레임 루프 훅, 창 크기·FPS 제어 |"
      f.puts "| `Input` | `trigger?`, `press?`, `repeat?` | 키 입력 리매핑·자동 입력 |"
      f.puts "| `Audio` | `bgm_play`, `se_play` | BGM/SE 교체·음소거 |"
      f.puts ""
      f.puts "## Native x86 DLL 콜백 (`Mods/*.dll`)"
      f.puts "- `const char* __stdcall Mod_GetInfo(void)`"
      f.puts "- `void __stdcall Mod_OnLoad(void)`"
      f.puts "- `void __stdcall Mod_OnUpdate(void)`"
      f.puts "- `void __stdcall Mod_OnMapLoad(int map_id)`"
      f.puts "- `void __stdcall Mod_OnUnload(void)`"
    end
  end

  def self.run_dump!
    Dir.mkdir(OUT_DIR) unless File.directory?(OUT_DIR)
    log("Generating clean hookable reference dump into '#{OUT_DIR}'...")
    t0 = Time.now
    scr_cnt, sigs, custom_scripts = dump_scripts_and_parse_sigs
    cls_cnt = dump_rgss_reference(sigs)
    dump_game_data_tables
    bgm_cnt = dump_audio_and_bgm
    dump_summary(cls_cnt, scr_cnt, custom_scripts, bgm_cnt)
    dt = sprintf("%.2fs", Time.now - t0)
    log("Done (#{dt})! #{cls_cnt} game classes, #{scr_cnt} scripts, #{bgm_cnt} BGMs -> '#{OUT_DIR}'")
  rescue Exception => e
    ModLoader.error("HookDumper failed: #{e.class}: #{e.message}") if defined?(ModLoader)
  end

  def self.check_trigger
    if $mod_dump_hooks
      unless @dumped_this_toggle
        @dumped_this_toggle = true
        run_dump!
      end
    else
      @dumped_this_toggle = false
    end
  end
end

if defined?(HwaKeyConfig)
  HwaKeyConfig.on_reload do |changed|
    HookDumper.check_trigger if changed.key?(:dump_hooks)
  end
end

HookDumper.check_trigger
