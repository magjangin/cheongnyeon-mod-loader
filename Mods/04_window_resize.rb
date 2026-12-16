#==============================================================================
# ■ 04_window_resize.rb
#   창 크기 자유 조절 / 해상도 프리셋 (1280x720 등) / 테두리 없는 전체화면
#   - hwa key\config.txt : window_width, window_height, window_resizable
#   - F7 : 해상도 프리셋 순환 (544x416 -> 816x624 -> 1088x832 -> 1280x720 -> 1600x900 -> 1920x1080)
#   - F11 : 테두리 없는 전체화면(Borderless) 토글
#   - 마우스 창 테두리 드래그 및 최대화 버튼 지원
#==============================================================================
module WindowResize
  GWL_STYLE       = -16
  GWL_EXSTYLE     = -20
  WS_CAPTION      = 0x00C00000
  WS_THICKFRAME   = 0x00040000
  WS_MINIMIZEBOX  = 0x00020000
  WS_MAXIMIZEBOX  = 0x00010000
  WS_SYSMENU      = 0x00080000
  WS_POPUP        = 0x80000000

  SWP_NOZORDER    = 0x0004
  SWP_FRAMECHANGED = 0x0020
  SWP_SHOWWINDOW  = 0x0040

  SM_CXSCREEN     = 0
  SM_CYSCREEN     = 1

  VK_F7           = 0x76
  VK_F11          = 0x7A

  PRESETS = [
    [544,  416],
    [816,  624],
    [1088, 832],
    [1280, 720],
    [1600, 900],
    [1920, 1080]
  ]

  @find_window_a       = Win32API.new('user32', 'FindWindowA', ['p', 'p'], 'l')
  @get_window_long_a   = Win32API.new('user32', 'GetWindowLongA', ['l', 'i'], 'l')
  @set_window_long_a   = Win32API.new('user32', 'SetWindowLongA', ['l', 'i', 'l'], 'l')
  @adjust_window_rect  = Win32API.new('user32', 'AdjustWindowRectEx', ['p', 'l', 'i', 'l'], 'i')
  @set_window_pos      = Win32API.new('user32', 'SetWindowPos', ['l', 'l', 'i', 'i', 'i', 'i', 'i'], 'i')
  @get_system_metrics  = Win32API.new('user32', 'GetSystemMetrics', ['i'], 'i')
  @get_client_rect     = Win32API.new('user32', 'GetClientRect', ['l', 'p'], 'i')
  @get_async_key_state = Win32API.new('user32', 'GetAsyncKeyState', ['i'], 'i')

  @hwnd         = 0
  @initialized  = false
  @borderless   = false
  @saved_style  = 0
  @saved_w      = 1280
  @saved_h      = 720
  @preset_idx   = 3 # default 1280x720
  @f7_prev      = false
  @f11_prev     = false

  def self.hwnd
    if @hwnd == 0
      @hwnd = @find_window_a.call("RGSS Player", nil)
    end
    @hwnd
  end

  def self.key_down?(vk)
    (@get_async_key_state.call(vk) & 0x8000) != 0
  rescue Exception
    false
  end

  def self.log(msg)
    if defined?(ModLoader) && ModLoader.respond_to?(:log_tag)
      ModLoader.log_tag("Window", msg, ModLoader::Console::COLOR_CYAN, ModLoader::Console::COLOR_WHITE)
    end
  end

  def self.current_client_size
    h = hwnd
    return [544, 416] if h == 0
    rect = [0, 0, 0, 0].pack('l4')
    @get_client_rect.call(h, rect)
    l, t, r, b = rect.unpack('l4')
    [r - l, b - t]
  end

  def self.enable_resizable
    h = hwnd
    return if h == 0
    style = @get_window_long_a.call(h, GWL_STYLE)
    if $mod_window_resizable
      style |= (WS_THICKFRAME | WS_MAXIMIZEBOX)
    else
      style &= ~(WS_THICKFRAME | WS_MAXIMIZEBOX)
    end
    @set_window_long_a.call(h, GWL_STYLE, style)
    @saved_style = style
  end

  def self.resize_client(w, h_px, center = true)
    h = hwnd
    return if h == 0
    w = 320 if w < 320
    h_px = 240 if h_px < 240

    @borderless = false
    enable_resizable

    style   = @get_window_long_a.call(h, GWL_STYLE)
    exstyle = @get_window_long_a.call(h, GWL_EXSTYLE)
    rect = [0, 0, w, h_px].pack('l4')
    @adjust_window_rect.call(rect, style, 0, exstyle)
    rl, rt, rr, rb = rect.unpack('l4')
    win_w = rr - rl
    win_h = rb - rt

    sw = @get_system_metrics.call(SM_CXSCREEN)
    sh = @get_system_metrics.call(SM_CYSCREEN)
    x = center ? [(sw - win_w) / 2, 0].max : 0
    y = center ? [(sh - win_h) / 2, 0].max : 0

    @set_window_pos.call(h, 0, x, y, win_w, win_h, SWP_NOZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW)
    @saved_w = w
    @saved_h = h_px
    log("Client resized -> #{w}x#{h_px} (window #{win_w}x#{win_h}, resizable=#{$mod_window_resizable})")
  end

  def self.toggle_borderless
    h = hwnd
    return if h == 0
    if !@borderless
      cw, ch = current_client_size
      @saved_w = cw if cw > 0
      @saved_h = ch if ch > 0
      @saved_style = @get_window_long_a.call(h, GWL_STYLE)
      sw = @get_system_metrics.call(SM_CXSCREEN)
      sh = @get_system_metrics.call(SM_CYSCREEN)
      @set_window_long_a.call(h, GWL_STYLE, WS_POPUP)
      @set_window_pos.call(h, 0, 0, 0, sw, sh, SWP_NOZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW)
      @borderless = true
      log("Borderless Fullscreen ON (#{sw}x#{sh})")
    else
      restore_style = (@saved_style != 0) ? @saved_style : (WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX | WS_THICKFRAME | WS_MAXIMIZEBOX)
      @set_window_long_a.call(h, GWL_STYLE, restore_style)
      resize_client(@saved_w, @saved_h, true)
      log("Borderless Fullscreen OFF -> #{@saved_w}x#{@saved_h}")
    end
  end

  def self.apply_initial
    return if @initialized
    return if hwnd == 0
    @initialized = true

    enable_resizable
    w = ($mod_window_width || 0).to_i
    h_px = ($mod_window_height || 0).to_i
    if w > 0 && h_px > 0
      resize_client(w, h_px, true)
      PRESETS.each_with_index do |pair, idx|
        @preset_idx = idx if pair[0] == w && pair[1] == h_px
      end
    else
      log("Resizable window enabled (default 544x416, press F7 to cycle presets)")
    end
  end

  def self.poll_hotkeys
    apply_initial unless @initialized

    f7_now = key_down?(VK_F7)
    if f7_now && !@f7_prev
      @preset_idx = (@preset_idx + 1) % PRESETS.size
      w, h_px = PRESETS[@preset_idx]
      resize_client(w, h_px, true)
      Sound.play_cursor rescue nil
    end
    @f7_prev = f7_now

    f11_now = key_down?(VK_F11)
    if f11_now && !@f11_prev
      toggle_borderless
      Sound.play_decision rescue nil
    end
    @f11_prev = f11_now
  end
end

module Graphics
  class << self
    alias mod_winresize_orig_update update
    def update
      mod_winresize_orig_update
      begin
        WindowResize.poll_hotkeys
      rescue Exception => e
        ModLoader.error("WindowResize error: #{e.class}: #{e.message}") if defined?(ModLoader)
      end
    end
  end
end
