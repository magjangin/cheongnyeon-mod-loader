#==============================================================================
# ■ 02_wall_trap_disabler.rb
#   벽 관련 트랩 무효화 / 전체 트랩 무적 / 이동 속도 적용 (hwa key txt 설정 기반)
#==============================================================================
class Game_Player
  def move_speed
    base = super
    $mod_speed_boost ? [base + 1, 6].min : base
  end
end

class Game_Interpreter
  alias mod_orig_command_231 command_231
  def command_231
    if $mod_all_trap_god && @params && @params[1].is_a?(String) && @params[1].downcase.include?("gameover")
      return true
    end
    mod_orig_command_231
  end

  alias mod_orig_command_354 command_354
  def command_354
    return true if $mod_all_trap_god
    mod_orig_command_354
  end
end

class Game_Map
  alias mod_orig_setup setup
  def setup(map_id)
    mod_orig_setup(map_id)
    return unless $mod_wall_trap_off
    @events.each_value do |ev|
      next unless ev && ev.instance_variable_get(:@event)
      raw_ev = ev.instance_variable_get(:@event)
      next unless raw_ev.name && raw_ev.name.include?("벽")
      raw_ev.pages.each do |pg|
        has_go = pg.list.any? { |c| c.code == 231 && c.parameters[1].is_a?(String) && c.parameters[1].downcase.include?("gameover") }
        if has_go
          pg.trigger = 0
          pg.list = [RPG::EventCommand.new(0, 0, [])]
        end
      end
      ev.refresh
    end
  end
end
