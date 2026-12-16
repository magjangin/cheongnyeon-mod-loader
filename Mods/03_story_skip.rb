#==============================================================================
# ■ 03_story_skip.rb
#   스토리 / 대화 / 컷신 연출 스킵 모드 (단축키 없음 — hwa key\config.txt 실시간 연동)
#   - hwa key\config.txt 의 story_skip = true / false 수정·저장 시 즉시 반영
#   - 선택지(102) / 숫자 입력(103) / 타이틀 맵(Map001) / 병렬 이벤트에서는 자동 정지
#==============================================================================
module StorySkip
  @skip_count = 0

  def self.allowed_scene?
    return false unless $scene && $scene.is_a?(Scene_Map)
    return false unless $game_map && $game_map.map_id != 1
    true
  end

  def self.active?
    return false unless $mod_story_skip
    allowed_scene?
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
# ● Game_Interpreter : 포그라운드(@main) 스토리 대화 및 컷신 대기 스킵
#------------------------------------------------------------------------------
class Game_Interpreter
  alias mod_skip_orig_command_101 command_101
  def command_101
    if @main && StorySkip.active? && !$game_message.busy
      scan = @index + 1
      lines = []
      while scan < @list.size && @list[scan].code == 401
        lines << @list[scan].parameters[0].to_s
        scan += 1
      end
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
# ● Window_Message : 이미 열려 있는 대화창도 story_skip=true 저장 시 즉시 넘김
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
