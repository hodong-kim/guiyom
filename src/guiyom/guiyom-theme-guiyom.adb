-- ============================================================================
-- guiyom-theme-guiyom.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;

package body Guiyom.Theme.Guiyom is

  subtype Theme_Color is Standard.Guiyom.Color_RGBA;

  RETRO_GREEN  : constant Theme_Color := (229, 241, 205, 255);
  RETRO_WHITE  : constant Theme_Color := (254, 254, 254, 255);
  RETRO_GRAY   : constant Theme_Color := (234, 234, 234, 255);
  RETRO_BLACK  : constant Theme_Color := (0, 0, 0, 255);
  CSS_GRAY     : constant Theme_Color := (128, 128, 128, 255);

  LIGHT_BACKGROUND     : constant Theme_Color := (243, 243, 243, 255);
  LIGHT_VIEW_BACKGROUND : constant Theme_Color := (255, 255, 255, 255);
  LIGHT_SURFACE        : constant Theme_Color := (250, 250, 250, 255);
  LIGHT_TEXT_MUTED     : constant Theme_Color := (88, 88, 88, 255);
  LIGHT_DIVIDER        : constant Theme_Color := (190, 190, 190, 255);
  LIGHT_CONTROL_NORMAL  : constant Theme_Color := (242, 242, 242, 255);
  LIGHT_CONTROL_PRESSED : constant Theme_Color := (222, 222, 222, 255);
  LIGHT_GREEN_HOVERED  : constant Theme_Color := (241, 248, 229, 255);
  LIGHT_GREEN_PRESSED  : constant Theme_Color := (199, 218, 170, 255);
  FOCUS_SAGE_GREEN     : constant Theme_Color := (106, 128, 102, 255);
  LIGHT_DISABLED_FG    : constant Theme_Color := (128, 128, 128, 255);
  LIGHT_SCROLL_TRACK_NORMAL   : constant Theme_Color := (236, 236, 236, 255);
  LIGHT_SCROLL_TRACK_DISABLED : constant Theme_Color := (230, 230, 230, 255);
  LIGHT_SCROLL_THUMB_NORMAL  : constant Theme_Color := (128, 128, 128, 255);
  LIGHT_SCROLL_THUMB_HOVERED : constant Theme_Color := (112, 112, 112, 255);
  LIGHT_SCROLL_THUMB_PRESSED : constant Theme_Color := (96, 96, 96, 255);
  LIGHT_LINK_NORMAL    : constant Theme_Color := (0, 0, 238, 255);
  LIGHT_LINK_HOVERED   : constant Theme_Color := (0, 112, 128, 255);
  LIGHT_LINK_PRESSED   : constant Theme_Color := (192, 0, 0, 255);
  LIGHT_LINK_DISABLED  : constant Theme_Color := (94, 111, 128, 255);

  DARK_BACKGROUND      : constant Theme_Color := (36, 36, 36, 255);
  DARK_VIEW_BACKGROUND : constant Theme_Color := (27, 27, 27, 255);
  DARK_SURFACE         : constant Theme_Color := (35, 35, 35, 255);
  DARK_TEXT_MUTED      : constant Theme_Color := (175, 175, 175, 255);
  DARK_DIVIDER         : constant Theme_Color := (82, 82, 82, 255);
  DARK_CONTROL_NORMAL  : constant Theme_Color := (44, 44, 44, 255);
  DARK_CONTROL_HOVERED : constant Theme_Color := (58, 58, 58, 255);
  DARK_CONTROL_PRESSED : constant Theme_Color := (70, 70, 70, 255);
  DARK_CONTROL_DISABLED : constant Theme_Color := (52, 52, 52, 255);
  DARK_DISABLED_FG     : constant Theme_Color := (135, 135, 135, 255);
  DARK_SCROLL_TRACK_NORMAL   : constant Theme_Color := (50, 50, 50, 255);
  DARK_SCROLL_TRACK_DISABLED : constant Theme_Color := (56, 56, 56, 255);
  DARK_SCROLL_THUMB_NORMAL  : constant Theme_Color := (128, 128, 128, 255);
  DARK_SCROLL_THUMB_HOVERED : constant Theme_Color := (144, 144, 144, 255);
  DARK_SCROLL_THUMB_PRESSED : constant Theme_Color := (160, 160, 160, 255);
  DARK_PRIMARY_DISABLED : constant Theme_Color := (76, 76, 76, 255);
  DARK_LINK_NORMAL     : constant Theme_Color := (119, 178, 255, 255);
  DARK_LINK_HOVERED    : constant Theme_Color := (0, 255, 255, 255);
  DARK_LINK_PRESSED    : constant Theme_Color := (255, 102, 102, 255);
  DARK_LINK_DISABLED   : constant Theme_Color := (128, 145, 164, 255);

  function canonical_typography return Typography is
  begin
    return
      (default_font =>
         (Family =>
            Ada.Strings.Unbounded.To_Unbounded_String ("sans-serif"),
          Size => 14,
          others => <>));
  end canonical_typography;

  function canonical_metrics return Metrics is
  begin
    return
      (control_padding_horizontal      => 12,
       control_padding_vertical        =>  6,
       check_radio_padding_vertical    =>  4,
       image_button_padding            =>  8,
       image_button_minimum_diameter   => 32,
       expander_header_minimum_height   => 24,
       expander_header_padding_vertical =>  2,
       control_spacing                 =>  6,
       control_border_width            =>  1,
       control_relief_extent           =>  2,
       control_corner_radius           =>  8,
       drag_surface_minimum_width                =>  80,
       drag_surface_minimum_height               =>  32,
       drag_surface_preferred_width              => 160,
       drag_surface_preferred_height             =>  48,
       drag_surface_padding_horizontal           =>  12,
       drag_surface_padding_vertical             =>   8,
       drag_surface_corner_radius                =>   6,
       drag_surface_border_width                 =>   1,
       drag_surface_drag_over_border_width       =>   3,
       item_inset_horizontal           =>  4,
       item_inset_vertical             =>  2,
       list_row_padding_vertical       =>  2,
       focus_ring_width                =>  2,
       focus_ring_offset               =>  2,
       indicator_extent                => 16,
       scroll_bar_extent               => 16,
       scroll_bar_minimum_thumb_extent => 24);
  end canonical_metrics;

  function light return Definition is
  begin
    return
      (palette =>
         (background      => LIGHT_BACKGROUND,
          view_background => LIGHT_VIEW_BACKGROUND,
          surface         => LIGHT_SURFACE,
          text       => RETRO_BLACK,
          text_muted => LIGHT_TEXT_MUTED,
          border     => CSS_GRAY,
          divider    => LIGHT_DIVIDER,

          control_bg => [Normal   => LIGHT_CONTROL_NORMAL,
                         Hovered  => RETRO_WHITE,
                         Pressed  => LIGHT_CONTROL_PRESSED,
                         Disabled => RETRO_GRAY],

          control_fg => [Normal   => RETRO_BLACK,
                         Hovered  => RETRO_BLACK,
                         Pressed  => RETRO_BLACK,
                         Disabled => LIGHT_DISABLED_FG],

          scroll_bar_track =>
            [Normal   => LIGHT_SCROLL_TRACK_NORMAL,
             Hovered  => LIGHT_SCROLL_TRACK_NORMAL,
             Pressed  => LIGHT_SCROLL_TRACK_NORMAL,
             Disabled => LIGHT_SCROLL_TRACK_DISABLED],

          scroll_bar_thumb =>
            [Normal   => LIGHT_SCROLL_THUMB_NORMAL,
             Hovered  => LIGHT_SCROLL_THUMB_HOVERED,
             Pressed  => LIGHT_SCROLL_THUMB_PRESSED,
             Disabled => LIGHT_DISABLED_FG],

          primary_bg => [Normal   => RETRO_GREEN,
                         Hovered  => LIGHT_GREEN_HOVERED,
                         Pressed  => LIGHT_GREEN_PRESSED,
                         Disabled => RETRO_GRAY],

          primary_fg => [Normal   => RETRO_BLACK,
                         Hovered  => RETRO_BLACK,
                         Pressed  => RETRO_BLACK,
                         Disabled => LIGHT_DISABLED_FG],

          link_fg => [Normal   => LIGHT_LINK_NORMAL,
                      Hovered  => LIGHT_LINK_HOVERED,
                      Pressed  => LIGHT_LINK_PRESSED,
                      Disabled => LIGHT_LINK_DISABLED],
          focus_ring   => FOCUS_SAGE_GREEN,
          item_bg => [Normal => Standard.Guiyom.COLOR_TRANSPARENT,
                      Hovered => (232, 232, 232, 255),
                      Pressed => LIGHT_CONTROL_PRESSED,
                      Disabled => Standard.Guiyom.COLOR_TRANSPARENT],
          item_fg => [Normal => RETRO_BLACK, Hovered => RETRO_BLACK,
                      Pressed => RETRO_BLACK, Disabled => LIGHT_DISABLED_FG],
          selection_bg => RETRO_GREEN,
          selection_fg => RETRO_BLACK),
       typography => canonical_typography,
       metrics    => canonical_metrics);
  end light;

  function dark return Definition is
  begin
    return
      (palette =>
         (background      => DARK_BACKGROUND,
          view_background => DARK_VIEW_BACKGROUND,
          surface         => DARK_SURFACE,
          text       => RETRO_WHITE,
          text_muted => DARK_TEXT_MUTED,
          border     => CSS_GRAY,
          divider    => DARK_DIVIDER,

          control_bg => [Normal   => DARK_CONTROL_NORMAL,
                         Hovered  => DARK_CONTROL_HOVERED,
                         Pressed  => DARK_CONTROL_PRESSED,
                         Disabled => DARK_CONTROL_DISABLED],

          control_fg => [Normal   => RETRO_WHITE,
                         Hovered  => RETRO_WHITE,
                         Pressed  => RETRO_WHITE,
                         Disabled => DARK_DISABLED_FG],

          scroll_bar_track =>
            [Normal   => DARK_SCROLL_TRACK_NORMAL,
             Hovered  => DARK_SCROLL_TRACK_NORMAL,
             Pressed  => DARK_SCROLL_TRACK_NORMAL,
             Disabled => DARK_SCROLL_TRACK_DISABLED],

          scroll_bar_thumb =>
            [Normal   => DARK_SCROLL_THUMB_NORMAL,
             Hovered  => DARK_SCROLL_THUMB_HOVERED,
             Pressed  => DARK_SCROLL_THUMB_PRESSED,
             Disabled => DARK_DISABLED_FG],

          primary_bg => [Normal   => RETRO_GREEN,
                         Hovered  => LIGHT_GREEN_HOVERED,
                         Pressed  => LIGHT_GREEN_PRESSED,
                         Disabled => DARK_PRIMARY_DISABLED],

          primary_fg => [Normal   => RETRO_BLACK,
                         Hovered  => RETRO_BLACK,
                         Pressed  => RETRO_BLACK,
                         Disabled => DARK_DISABLED_FG],

          link_fg => [Normal   => DARK_LINK_NORMAL,
                      Hovered  => DARK_LINK_HOVERED,
                      Pressed  => DARK_LINK_PRESSED,
                      Disabled => DARK_LINK_DISABLED],
          focus_ring   => FOCUS_SAGE_GREEN,
          item_bg => [Normal => Standard.Guiyom.COLOR_TRANSPARENT,
                      -- Contained menu focus must contrast with both fills.
                      Hovered => (44, 44, 44, 255),
                      Pressed => (48, 48, 48, 255),
                      Disabled => Standard.Guiyom.COLOR_TRANSPARENT],
          item_fg => [Normal => RETRO_WHITE, Hovered => RETRO_WHITE,
                      Pressed => RETRO_WHITE, Disabled => DARK_DISABLED_FG],
          selection_bg => RETRO_GREEN,
          selection_fg => RETRO_BLACK),
       typography => canonical_typography,
       metrics    => canonical_metrics);
  end dark;

end Guiyom.Theme.Guiyom;
