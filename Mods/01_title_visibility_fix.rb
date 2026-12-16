#==============================================================================
# ■ 01_title_visibility_fix.rb
#   1) Section097 (OW_MAP_TITLE)에서 세이브 파일 없을 때 이어하기 누르면 크래시나는 버그 방지
#   2) 타이틀 맵(Map001)에서 hwa key 상태 HUD 표시 (설정 저장 시 실시간 갱신)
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

  def refresh_mod_badge
    return unless @mod_badge && @mod_badge.bitmap
    bmp = @mod_badge.bitmap
    bmp.clear
    bmp.font.size = 14
    bmp.font.color = Color.new(120, 255, 160)
    dll_cnt = (defined?(ModLoader) && ModLoader.respond_to?(:loaded_dlls)) ? ModLoader.loaded_dlls.size : 0
    res_txt = $mod_window_borderless ? "전체화면" : "#{$mod_window_width}x#{$mod_window_height}"
    status = "hwa key | #{res_txt}  스킵:#{$mod_story_skip ? 'ON' : 'OFF'}  벽무효:#{$mod_wall_trap_off ? 'ON' : 'OFF'}  무적:#{$mod_all_trap_god ? 'ON' : 'OFF'}  DLL:#{dll_cnt}"
    bmp.draw_text(4, 2, 526, 18, status)
    bmp.font.color = Color.new(140, 225, 255)
    bmp.draw_text(4, 21, 526, 18, "hwa key\\config.txt 수정 후 저장하면 창크기·스킵·옵션 실시간 반영")
    bmp.font.color = Color.new(255, 240, 150)
    bmp.draw_text(4, 40, 526, 18, "타이틀 맵: 방향키로 이동 후 [새 게임 / 이어하기 / 끝내기] 앞에서 Enter")
  end

  alias mod_orig_map_start start
  def start
    mod_orig_map_start
    if $game_map && $game_map.map_id == 1
      @mod_badge = Sprite.new
      @mod_badge.bitmap = Bitmap.new(534, 62)
      @mod_badge.x = 6
      @mod_badge.y = 6
      @mod_badge.z = 250
      refresh_mod_badge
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

if defined?(HwaKeyConfig)
  HwaKeyConfig.on_reload do |_changed|
    if $scene && $scene.is_a?(Scene_Map) && $scene.respond_to?(:refresh_mod_badge)
      $scene.refresh_mod_badge
    end
  end
end
