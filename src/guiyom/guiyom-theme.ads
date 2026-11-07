-- ============================================================================
-- guiyom-theme.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Interfaces;

package Guiyom.Theme is
  pragma preelaborate;

  type Visual_State is (Normal, Hovered, Pressed, Disabled);

  type State_Colors is array (Visual_State) of Guiyom.Color_RGBA;

  type Palette is record
    background      : Guiyom.Color_RGBA;
    view_background : Guiyom.Color_RGBA;
    surface         : Guiyom.Color_RGBA;
    text         : Guiyom.Color_RGBA;
    text_muted   : Guiyom.Color_RGBA;
    border       : Guiyom.Color_RGBA;
    divider      : Guiyom.Color_RGBA;
    control_bg       : State_Colors;
    control_fg       : State_Colors;
    scroll_bar_track : State_Colors;
    scroll_bar_thumb : State_Colors;
    primary_bg       : State_Colors;
    primary_fg       : State_Colors;
    link_fg      : State_Colors;
    focus_ring   : Guiyom.Color_RGBA;
    item_bg      : State_Colors;
    item_fg      : State_Colors;
    selection_bg : Guiyom.Color_RGBA;
    selection_fg : Guiyom.Color_RGBA;
  end record;

  type Item_Colors is record
    background : Guiyom.Color_RGBA;
    foreground : Guiyom.Color_RGBA;
  end record;

  -- Selection remains recognizable when disabled; transient state never
  -- replaces selection. Normal/disabled unselected items have no state fill;
  -- their item_bg entries are unused, as for inert Scroll_Bar track states.
  function resolve_item_colors
    (value : Palette; state : Visual_State; selected : Boolean := False)
  return Item_Colors;

  type Typography is record
    default_font : Guiyom.Fonts.Description;
  end record;

  type Metrics is record
    control_padding_horizontal      : Guiyom.Extent := 0;
    control_padding_vertical        : Guiyom.Extent := 0;
    check_radio_padding_vertical    : Guiyom.Extent := 0;
    image_button_padding            : Guiyom.Extent := 0;
    image_button_minimum_diameter   : Guiyom.Extent := 0;
    expander_header_minimum_height   : Guiyom.Extent := 0;
    expander_header_padding_vertical : Guiyom.Extent := 0;
    control_spacing                 : Guiyom.Extent := 0;
    control_border_width            : Guiyom.Extent := 0;
    control_relief_extent           : Guiyom.Extent := 0;
    control_corner_radius           : Guiyom.Extent := 0;
    -- Logical Drag_Surface metrics; preferred floors must cover minimum floors.
    drag_surface_minimum_width                : Guiyom.Extent := 0;
    drag_surface_minimum_height               : Guiyom.Extent := 0;
    drag_surface_preferred_width              : Guiyom.Extent := 0;
    drag_surface_preferred_height             : Guiyom.Extent := 0;
    drag_surface_padding_horizontal           : Guiyom.Extent := 0;
    drag_surface_padding_vertical             : Guiyom.Extent := 0;
    drag_surface_corner_radius                : Guiyom.Extent := 0;
    drag_surface_border_width                 : Guiyom.Extent := 0;
    drag_surface_drag_over_border_width       : Guiyom.Extent := 0;
    item_inset_horizontal           : Guiyom.Extent := 0;
    item_inset_vertical             : Guiyom.Extent := 0;
    list_row_padding_vertical       : Guiyom.Extent := 0;
    focus_ring_width                : Guiyom.Extent := 0;
    focus_ring_offset               : Guiyom.Extent := 0;
    indicator_extent                : Guiyom.Extent := 0;
    scroll_bar_extent               : Guiyom.Extent := 0;
    scroll_bar_minimum_thumb_extent : Guiyom.Extent := 0;
  end record;

  type Definition is record
    palette    : Guiyom.Theme.Palette;
    typography : Guiyom.Theme.Typography;
    metrics    : Guiyom.Theme.Metrics;
  end record;

  type Revision is new Interfaces.Unsigned_64;
  INITIAL_REVISION : constant Revision := 0;

  function default_definition return Definition;

  function is_valid (value : Typography) return Boolean;
  procedure validate (value : Typography);

  function is_valid (value : Definition) return Boolean;
  procedure validate (value : Definition);

  --! summary: Resolves retained size intent before Surface text scaling.
  --! contract: Typography must be valid. Its Medium baseline is in
  --! 1 .. Coord'Last / 2, so every named size is positive and representable.
  --! notes: Named ratios are 3/5, 3/4, 7/8, 1, 5/4, 3/2 and 2 in order.
  --! Nearest/ties-up rounding may make adjacent sizes equal.
  function resolve_font_size
    (value   : Typography;
     request : Guiyom.Fonts.Size_Request)
  return Guiyom.Coord;

  function next_revision (current : Revision) return Revision;

end Guiyom.Theme;
