#==============================================================================
# ■ 01_title_visibility_fix.rb
#   1) Section097 (OW_MAP_TITLE)에서 세이브 파일 없을 때 이어하기 누르면 크래시나는 버그 방지
#   2) 타이틀 맵(Map001)에서 hwa key 상태 및 조작 안내 표시
#==============================================================================
class Scene_Map
  if method_defined?(:do_load_game)
    alias mod_orig_do_load_game do_load_game
    def do_load_game(file_id)
      unless FileTest.exist?("Save#{file_id}.rvdata")
        Sound.play_buzzer
        return
      end
      mod_orig_do_load_game(file_id)
    end
  end

  if method_defined?(:do_new_game)
    alias mod_orig_do_new_game do_new_game
    def do_new_game
      mod_orig_do_new_game
      if $mod_warp_map_id && $mod_warp_map_id > 0 && $game_player
        $game_player.reserve_transfer($mod_warp_map_id, 8, 12, 2)
      end
    end
  end

  alias mod_orig_map_start start
  def start
    mod_orig_map_start
    if $game_map && $game_map.map_id == 1
      @mod_badge = Sprite.new
      @mod_badge.bitmap = Bitmap.new(530, 44)
      @mod_badge.bitmap.font.size = 15
      @mod_badge.bitmap.font.color = Color.new(120, 255, 160)
      status = "hwa key | 벽트랩무효:#{$mod_wall_trap_off ? 'ON' : 'OFF'}  무적:#{$mod_all_trap_god ? 'ON' : 'OFF'}  2배속:#{$mod_speed_boost ? 'ON' : 'OFF'}"
      @mod_badge.bitmap.draw_text(4, 2, 522, 20, status)
      @mod_badge.bitmap.font.color = Color.new(255, 240, 150)
      @mod_badge.bitmap.draw_text(4, 22, 522, 20, "타이틀 맵: 방향키로 이동 후 [새 게임 / 이어하기 / 끝내기] 앞에서 Enter")
      @mod_badge.x = 6
      @mod_badge.y = 6
      @mod_badge.z = 250
    end
  end

  alias mod_orig_map_terminate terminate
  def terminate
    if @mod_badge
      @mod_badge.bitmap.dispose if @mod_badge.bitmap
      @mod_badge.dispose
      @mod_badge = nil
    end
    mod_orig_map_terminate
  end
end
