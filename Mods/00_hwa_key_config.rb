#==============================================================================
# ■ 00_hwa_key_config.rb
#   게임 폴더 내 'hwa key' 폴더 및 txt 설정 파일을 자동 생성하고 읽어옵니다.
#==============================================================================
module HwaKeyConfig
  DIR_NAME = "hwa key"
  DEFAULT_TXT = <<-'EOF'
# 청년이여 그곳을 나와라 - hwa key 설정
# 값을 true / false (또는 on / off, 1 / 0)로 수정한 뒤 저장하고 게임을 실행하세요.

# 벽 관련 트랩 무효화 (벽, 다른벽, 또다른벽2, 좌측 벽, 우측 벽 등)
wall_trap_off = true

# 전체 트랩 무적 (모든 gameover 그림 및 타이틀 복귀 차단)
all_trap_god = false

# 이동 속도 2배
speed_boost = false

# 새 게임 시작 시 워프할 맵 ID (0=기본, 2=7층, 14=6층, 19=5층, 27=4층, 34=3층, 45=2층, 56=1층)
warp_map_id = 0
EOF

  def self.parse_bool(val, default)
    v = val.to_s.strip.downcase
    return true  if %w[true on 1 yes y].include?(v)
    return false if %w[false off 0 no n].include?(v)
    default
  end

  def self.load_all
    Dir.mkdir(DIR_NAME) unless File.directory?(DIR_NAME)
    default_path = File.join(DIR_NAME, "config.txt")
    unless File.exist?(default_path)
      File.open(default_path, "w") { |f| f.write(DEFAULT_TXT) }
    end

    $mod_wall_trap_off = true
    $mod_all_trap_god  = false
    $mod_speed_boost   = false
    $mod_warp_map_id   = 0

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
        when "wall_trap_off"
          $mod_wall_trap_off = parse_bool(v, $mod_wall_trap_off)
        when "all_trap_god"
          $mod_all_trap_god = parse_bool(v, $mod_all_trap_god)
        when "speed_boost"
          $mod_speed_boost = parse_bool(v, $mod_speed_boost)
        when "warp_map_id"
          $mod_warp_map_id = v.to_i
        end
      end
      ModLoader.log("HwaKeyConfig loaded: #{path}")
    end
    ModLoader.log("Config => wall_trap_off=#{$mod_wall_trap_off}, all_trap_god=#{$mod_all_trap_god}, speed_boost=#{$mod_speed_boost}, warp_map_id=#{$mod_warp_map_id}")
  end
end

HwaKeyConfig.load_all
