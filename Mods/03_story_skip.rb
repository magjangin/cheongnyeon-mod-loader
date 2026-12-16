#==============================================================================
# ■ 03_story_skip.rb
#   스토리 / 대화 / 컷신 연출 스킵 모드
#   - hwa key\config.txt 의 story_skip = true/false 연동
#   - 인게임에서 Ctrl 키 홀드 시 즉시 스킵, F6 키로 상시 스킵 ON/OFF 토글
#   - 선택지(102) / 숫자 입력(103) / 타이틀 맵(Map001)에서는 자동 정지 (안전 가드)
#==============================================================================
module StorySkip
  VK_CONTROL = 0x11
  VK_F6      = 0x75

  @get_async_key_state = Win32API.new('user32', 'GetAsyncKeyState', ['i'], 'i')
  @f6_prev = false
  @skip_count = 0

  def self.key_down?(vk)
    (@get_async_key_state.call(vk) & 0x8000) != 0
  rescue Exception
    false
  end

  def self.poll_hotkeys
    f6_now = key_down?(VK_F6)
    if f6_now && !@f6_prev
      $mod_story_skip = !$mod_story_skip
      if defined?(Sound)
        $mod_story_skip ? (Sound.play_decision rescue nil) : (Sound.play_cancel rescue nil)
      end
      if defined?(ModLoader) && ModLoader.respond_to?(:skip_log)
        ModLoader.skip_log("Story Skip toggled -> #{$mod_story_skip ? 'ON' : 'OFF'} (F6)")
      end
    end
    @f6_prev = f6_now
  end

  def self.allowed_scene?
    return false unless $scene && $scene.is_a?(Scene_Map)
    return false unless $game_map && $game_map.map_id != 1
    true
  end

  def self.active?
    return false unless allowed_scene?
    return true if $mod_story_skip
    key_down?(VK_CONTROL)
  end

  def self.record_skip(text)
    @skip_count += 1
    clean = text.to_s.gsub(/\\[A-Za-z]+\[\d+\]/, "").gsub(/[\r\n]+/, " ").strip
    return if clean.empty?
    if defined?(ModLoader) && ModLoader.respond_to?(:skip_log)
      ModLoader.skip_log("##{@skip_count} #{clean}")
    end
  end
end

#------------------------------------------------------------------------------
# ● Scene_Base#update : F6 핫키 폴링
#------------------------------------------------------------------------------
class Scene_Base
  alias mod_skip_orig_update update
  def update
    StorySkip.poll_hotkeys
    mod_skip_orig_update
  end
end

#------------------------------------------------------------------------------
# ● Game_Interpreter : 포그라운드(@main) 스토리 대화 및 컷신 대기 스킵
#------------------------------------------------------------------------------
class Game_Interpreter
  alias mod_skip_orig_command_101 command_101
  def command_101
    if @main && StorySkip.active? && !$game_message.busy
      # 401 텍스트 라인 스캔
      scan = @index + 1
      lines = []
      while scan < @list.size && @list[scan].code == 401
        lines << @list[scan].parameters[0].to_s
        scan += 1
      end
      # 바로 다음 명령이 선택지(102) 또는 숫자 입력(103)이면 스킵하지 않고 표시
      next_code = (scan < @list.size) ? @list[scan].code : 0
      if next_code != 102 && next_code != 103
        StorySkip.record_skip(lines.join(" / "))
        @index = scan - 1
        return true
      end
    end
    mod_skip_orig_command_101
  end

  # Wait (230)
  alias mod_skip_orig_command_230 command_230
  def command_230
    if @main && StorySkip.active?
      @wait_count = 1
      return true
    end
    mod_skip_orig_command_230
  end

  # Fadeout Screen (221)
  alias mod_skip_orig_command_221 command_221
  def command_221
    if @main && StorySkip.active?
      Graphics.fadeout(1)
      @wait_count = 1
      return true
    end
    mod_skip_orig_command_221
  end

  # Fadein Screen (222)
  alias mod_skip_orig_command_222 command_222
  def command_222
    if @main && StorySkip.active?
      Graphics.fadein(1)
      @wait_count = 1
      return true
    end
    mod_skip_orig_command_222
  end

  # Tint Screen (223)
  alias mod_skip_orig_command_223 command_223
  def command_223
    if @main && StorySkip.active? && @params
      $game_map.screen.start_tone_change(@params[0], 1)
      @wait_count = 1 if @params[2]
      return true
    end
    mod_skip_orig_command_223
  end

  # Flash Screen (224)
  alias mod_skip_orig_command_224 command_224
  def command_224
    if @main && StorySkip.active? && @params
      $game_map.screen.start_flash(@params[0], 1)
      @wait_count = 1 if @params[2]
      return true
    end
    mod_skip_orig_command_224
  end

  # Shake Screen (225)
  alias mod_skip_orig_command_225 command_225
  def command_225
    if @main && StorySkip.active? && @params
      $game_map.screen.start_shake(@params[0], @params[1], 1)
      @wait_count = 1 if @params[3]
      return true
    end
    mod_skip_orig_command_225
  end
end

#------------------------------------------------------------------------------
# ● Window_Message : 이미 열려 있는 대화창도 Ctrl / F6 누르면 즉시 넘김
#------------------------------------------------------------------------------
class Window_Message
  alias mod_skip_orig_update update
  def update
    if StorySkip.active? && $game_message && $game_message.choice_max == 0 && $game_message.num_input_variable_id == 0
      @show_fast = true
      @wait_count = 0
      if @pause
        @pause = false
        terminate_message
        return
      end
    end
    mod_skip_orig_update
  end
end
