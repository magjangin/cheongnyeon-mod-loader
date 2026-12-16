#==============================================================================
# ■ 00_hwa_key_config.rb
#   게임 폴더 내 'hwa key' 폴더의 *.txt 설정을 로드하고,
#   게임 실행 중 파일을 수정·저장하면 자동으로 감지해 실시간 반영(Hot-Reload)합니다.
#==============================================================================
module HwaKeyConfig
  DIR_NAME = "hwa key"
  DEFAULT_TXT = <<-'EOF'
# 청년이여 그곳을 나와라 - hwa key 설정 (게임 실행 중 수정 후 저장하면 실시간 반영!)
# 값을 true / false (또는 on / off, 1 / 0)로 수정한 뒤 저장하세요.

# MelonLoader 스타일 콘솔 창 표시 여부 (true / false)
console = true

# 창 크기 설정 (0이면 기본 544x416, 예: 1280 x 720, 1280 x 729 등 자유 입력)
window_width = 1280
window_height = 720
window_resizable = true
window_borderless = false

# 스토리/대화/컷신 자동 스킵 (선택지에서는 자동 정지)
story_skip = false

# 벽 관련 트랩 무효화 (벽, 다른벽, 또다른벽2, 좌측 벽, 우측 벽 등)
wall_trap_off = true

# 전체 트랩 무적 (모든 gameover 그림 및 타이틀 복귀 차단)
all_trap_god = false

# 이동 속도 2배
speed_boost = false

# 새 게임 시작 시 워프할 맵 ID (0=기본, 2=7층, 14=6층, 19=5층, 27=4층, 34=3층, 45=2층, 56=1층)
warp_map_id = 0

# 후킹 레퍼런스 덤프 생성 (true로 저장 시 게임 폴더 내 HookDump\에 클래스/메서드/스크립트/스위치 전체 추출)
dump_hooks = false
EOF

  @listeners  = []
  @last_stamp = nil
  @tick       = 0

  def self.on_reload(&block)
    @listeners << block if block
  end

  def self.parse_bool(val, default)
    v = val.to_s.strip.downcase
    return true  if %w[true on 1 yes y].include?(v)
    return false if %w[false off 0 no n].include?(v)
    default
  end

  def self.ensure_missing_keys(path)
    content = File.read(path)
    additions = []
    unless content =~ /^\s*console\s*=/i
      additions << "\n# MelonLoader 스타일 콘솔 창 표시 여부 (true / false)\nconsole = true\n"
    end
    unless content =~ /^\s*window_width\s*=/i
      additions << "\n# 창 크기 설정 (0이면 기본 544x416, 예: 1280 x 720)\nwindow_width = 1280\nwindow_height = 720\nwindow_resizable = true\nwindow_borderless = false\n"
    end
    unless content =~ /^\s*window_borderless\s*=/i
      additions << "window_borderless = false\n"
    end
    unless content =~ /^\s*story_skip\s*=/i
      additions << "\n# 스토리/대화/컷신 자동 스킵 (선택지에서는 자동 정지)\nstory_skip = false\n"
    end
    unless content =~ /^\s*dump_hooks\s*=/i
      additions << "\n# 후킹 레퍼런스 덤프 생성 (true로 저장 시 게임 폴더 내 HookDump\\에 클래스/메서드/스크립트/스위치 전체 추출)\ndump_hooks = false\n"
    end
    unless additions.empty?
      File.open(path, "a") { |f| f.write(additions.join) }
      ModLoader.info("Updated config with new keys: #{path}")
    end
  rescue Exception
  end

  def self.compute_stamp
    return [] unless File.directory?(DIR_NAME)
    Dir.glob(File.join(DIR_NAME, "*.txt")).sort.map do |p|
      st = File.stat(p) rescue nil
      st ? [p, st.mtime.to_i, st.size] : [p, 0, 0]
    end
  end

  def self.snapshot
    {
      :console           => $mod_console,
      :window_width      => $mod_window_width,
      :window_height     => $mod_window_height,
      :window_resizable  => $mod_window_resizable,
      :window_borderless => $mod_window_borderless,
      :story_skip        => $mod_story_skip,
      :wall_trap_off     => $mod_wall_trap_off,
      :all_trap_god      => $mod_all_trap_god,
      :speed_boost       => $mod_speed_boost,
      :warp_map_id       => $mod_warp_map_id,
      :dump_hooks        => $mod_dump_hooks
    }
  end

  def self.load_all(is_reload = false)
    Dir.mkdir(DIR_NAME) unless File.directory?(DIR_NAME)
    default_path = File.join(DIR_NAME, "config.txt")
    if File.exist?(default_path)
      ensure_missing_keys(default_path) unless is_reload
    else
      File.open(default_path, "w") { |f| f.write(DEFAULT_TXT) }
    end

    prev = is_reload ? snapshot : nil

    $mod_console           = true
    $mod_window_width      = 1280
    $mod_window_height     = 720
    $mod_window_resizable  = true
    $mod_window_borderless = false
    $mod_story_skip        = false
    $mod_wall_trap_off     = true
    $mod_all_trap_god      = false
    $mod_speed_boost       = false
    $mod_warp_map_id       = 0
    $mod_dump_hooks        = false

    Dir.glob(File.join(DIR_NAME, "*.txt")).sort.each do |path|
      next unless File.file?(path)
      File.readlines(path).each do |line|
        line = line.sub(/\A\xEF\xBB\xBF/, "").strip
        next if line.empty? || line =~ /\A(?:#|;|\/\/)/
        next unless line.include?("=")
        k, v = line.split("=", 2)
        k = k.strip.downcase
        v = v.strip
        case k
        when "console"
          $mod_console = parse_bool(v, $mod_console)
        when "window_width"
          $mod_window_width = v.to_i
        when "window_height"
          $mod_window_height = v.to_i
        when "window_resizable"
          $mod_window_resizable = parse_bool(v, $mod_window_resizable)
        when "window_borderless"
          $mod_window_borderless = parse_bool(v, $mod_window_borderless)
        when "story_skip"
          $mod_story_skip = parse_bool(v, $mod_story_skip)
        when "wall_trap_off"
          $mod_wall_trap_off = parse_bool(v, $mod_wall_trap_off)
        when "all_trap_god"
          $mod_all_trap_god = parse_bool(v, $mod_all_trap_god)
        when "speed_boost"
          $mod_speed_boost = parse_bool(v, $mod_speed_boost)
        when "warp_map_id"
          $mod_warp_map_id = v.to_i
        when "dump_hooks"
          $mod_dump_hooks = parse_bool(v, $mod_dump_hooks)
        end
      end
      ModLoader.log("HwaKeyConfig loaded: #{path}") unless is_reload
    end

    @last_stamp = compute_stamp

    if is_reload
      curr = snapshot
      changed = {}
      curr.each { |k, v| changed[k] = v if prev[k] != v }
      unless changed.empty?
        summary = changed.map { |k, v| "#{k}=#{v}" }.join(", ")
        ModLoader.info("Hot-reloaded hwa key => #{summary}")
        apply_console_visibility if changed.key?(:console)
        @listeners.each do |cb|
          begin
            cb.call(changed)
          rescue Exception => e
            ModLoader.error("Config listener error: #{e.message}")
          end
        end
      end
    else
      ModLoader.log(
        "Config => console=#{$mod_console}, window=#{$mod_window_width}x#{$mod_window_height}" +
        "(resize=#{$mod_window_resizable}, borderless=#{$mod_window_borderless}), " +
        "story_skip=#{$mod_story_skip}, wall_trap_off=#{$mod_wall_trap_off}, " +
        "all_trap_god=#{$mod_all_trap_god}, speed_boost=#{$mod_speed_boost}, " +
        "warp_map_id=#{$mod_warp_map_id}, dump_hooks=#{$mod_dump_hooks}"
      )
    end
  end

  def self.apply_console_visibility
    @get_console_window ||= Win32API.new('kernel32', 'GetConsoleWindow', [], 'l')
    @show_window        ||= Win32API.new('user32',   'ShowWindow', ['l', 'i'], 'i')
    hwnd = @get_console_window.call
    if hwnd && hwnd != 0
      @show_window.call(hwnd, $mod_console ? 5 : 0) # SW_SHOW=5, SW_HIDE=0
    elsif $mod_console && defined?(ModLoader::Console)
      ModLoader::Console.open("청년이여 그곳을 나와라 - ModLoader v#{ModLoader::VERSION} Console")
      ModLoader::Console.banner
    end
  rescue Exception
  end

  def self.poll_hot_reload
    @tick += 1
    return if (@tick % 20) != 0
    stamp = compute_stamp
    if stamp != @last_stamp
      load_all(true)
    end
  rescue Exception
  end
end

module Graphics
  class << self
    alias mod_hwakey_orig_update update
    def update
      mod_hwakey_orig_update
      HwaKeyConfig.poll_hot_reload
    end
  end
end

HwaKeyConfig.load_all(false)
