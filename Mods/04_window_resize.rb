#==============================================================================
# ■ 04_window_resize.rb
#   hwa key\config.txt 실시간 연동 창 크기 조절 / 테두리 없는 전체화면
#   - 단축키 없이 hwa key\config.txt 의 아래 값을 수정·저장하면 즉시 반영됩니다:
#       window_width = 1280       (0이면 기본 544x416)
#       window_height = 720
#       window_resizable = true   (마우스 테두리 드래그 + 최대화 버튼)
#       window_borderless = false (true면 테두리 없는 전체화면)
#==============================================================================
module WindowResize
  GWL_STYLE        = -16
  GWL_EXSTYLE      = -20
  WS_CAPTION       = 0x00C00000
  WS_THICKFRAME    = 0x00040000
  WS_MINIMIZEBOX   = 0x00020000
  WS_MAXIMIZEBOX   = 0x00010000
  WS_SYSMENU       = 0x00080000
  WS_POPUP         = 0x80000000

  SWP_NOZORDER     = 0x0004
  SWP_FRAMECHANGED = 0x0020
  SWP_SHOWWINDOW   = 0x0040

  SM_CXSCREEN      = 0
  SM_CYSCREEN      = 1

  @find_window_a      = Win32API.new('user32', 'FindWindowA', ['p', 'p'], 'l')
  @get_window_long_a  = Win32API.new('user32', 'GetWindowLongA', ['l', 'i'], 'l')
  @set_window_long_a  = Win32API.new('user32', 'SetWindowLongA', ['l', 'i', 'l'], 'l')
  @adjust_window_rect = Win32API.new('user32', 'AdjustWindowRectEx', ['p', 'l', 'i', 'l'], 'i')
  @set_window_pos     = Win32API.new('user32', 'SetWindowPos', ['l', 'l', 'i', 'i', 'i', 'i', 'i'], 'i')
  @get_system_metrics = Win32API.new('user32', 'GetSystemMetrics', ['i'], 'i')

  @hwnd        = 0
  @initialized = false
  @base_style  = 0

  def self.hwnd
    @hwnd = @find_window_a.call("RGSS Player", nil) if @hwnd == 0
    @hwnd
  end

  def self.log(msg)
    if defined?(ModLoader) && ModLoader.respond_to?(:log_tag)
      ModLoader.log_tag("Window", msg, ModLoader::Console::COLOR_CYAN, ModLoader::Console::COLOR_WHITE)
    end
  end

  def self.apply_from_config
    h = hwnd
    return if h == 0
    @base_style = @get_window_long_a.call(h, GWL_STYLE) if @base_style == 0

    if $mod_window_borderless
      sw = @get_system_metrics.call(SM_CXSCREEN)
      sh = @get_system_metrics.call(SM_CYSCREEN)
      @set_window_long_a.call(h, GWL_STYLE, WS_POPUP)
      @set_window_pos.call(h, 0, 0, 0, sw, sh, SWP_NOZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW)
      log("Borderless Fullscreen ON (#{sw}x#{sh})")
      return
    end

    style = (@base_style != 0) ? @base_style : (WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX)
    style &= ~WS_POPUP
    style |= (WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX)
    if $mod_window_resizable
      style |= (WS_THICKFRAME | WS_MAXIMIZEBOX)
    else
      style &= ~(WS_THICKFRAME | WS_MAXIMIZEBOX)
    end
    @set_window_long_a.call(h, GWL_STYLE, style)

    w = ($mod_window_width || 0).to_i
    h_px = ($mod_window_height || 0).to_i
    if w <= 0 || h_px <= 0
      w = 544
      h_px = 416
    end
    w = 320 if w < 320
    h_px = 240 if h_px < 240

    exstyle = @get_window_long_a.call(h, GWL_EXSTYLE)
    rect = [0, 0, w, h_px].pack('l4')
    @adjust_window_rect.call(rect, style, 0, exstyle)
    rl, rt, rr, rb = rect.unpack('l4')
    win_w = rr - rl
    win_h = rb - rt

    sw = @get_system_metrics.call(SM_CXSCREEN)
    sh = @get_system_metrics.call(SM_CYSCREEN)
    x = [(sw - win_w) / 2, 0].max
    y = [(sh - win_h) / 2, 0].max

    @set_window_pos.call(h, 0, x, y, win_w, win_h, SWP_NOZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW)
    log("Client resized -> #{w}x#{h_px} (window #{win_w}x#{win_h}, resizable=#{$mod_window_resizable})")
  end

  def self.ensure_initial
    return if @initialized
    return if hwnd == 0
    @initialized = true
    apply_from_config
  end
end

module Graphics
  class << self
    alias mod_winresize_orig_update update
    def update
      mod_winresize_orig_update
      WindowResize.ensure_initial
    end
  end
end

if defined?(HwaKeyConfig)
  HwaKeyConfig.on_reload do |changed|
    if changed.key?(:window_width) || changed.key?(:window_height) ||
       changed.key?(:window_resizable) || changed.key?(:window_borderless)
      WindowResize.apply_from_config
    end
  end
end
