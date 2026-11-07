-- ============================================================================
-- guiyom-theme.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Theme.Guiyom;

package body Guiyom.Theme is

  type Size_Scale_Array is array (Standard.Guiyom.Fonts.Semantic_Size)
    of Standard.Guiyom.Rational_Scale;

  SIZE_SCALES : constant Size_Scale_Array :=
    [Standard.Guiyom.Fonts.XX_Small => (3, 5),
     Standard.Guiyom.Fonts.X_Small  => (3, 4),
     Standard.Guiyom.Fonts.Small    => (7, 8),
     Standard.Guiyom.Fonts.Medium   => (1, 1),
     Standard.Guiyom.Fonts.Large    => (5, 4),
     Standard.Guiyom.Fonts.X_Large  => (3, 2),
     Standard.Guiyom.Fonts.XX_Large => (2, 1)];

  function resolve_item_colors
    (value : Palette; state : Visual_State; selected : Boolean := False)
  return Item_Colors is
  begin
    if selected then
      return (value.selection_bg, value.selection_fg);
    end if;
    return
      ((if state in Normal | Disabled then Standard.Guiyom.COLOR_TRANSPARENT
        else value.item_bg(state)), value.item_fg(state));
  end resolve_item_colors;

  function default_definition return Definition is
  begin
    return Guiyom.Light;
  end default_definition;

  function is_valid (value : Typography) return Boolean is
  begin
    return Standard.Guiyom.Fonts.is_valid (value.default_font) and then
      value.default_font.size <= Standard.Guiyom.Coord'last / 2;
  end is_valid;

  procedure validate (value : Typography) is
  begin
    if not is_valid (value) then
      raise Constraint_Error with "Guiyom.Theme: invalid typography";
    end if;
  end validate;

  function is_valid (value : Metrics) return Boolean is
  begin
    return
      value.control_padding_horizontal'valid and then
      value.control_padding_vertical'valid and then
      value.check_radio_padding_vertical'valid and then
      value.image_button_padding'valid and then
      value.image_button_minimum_diameter'valid and then
      value.expander_header_minimum_height'valid and then
      value.expander_header_padding_vertical'valid and then
      value.control_spacing'valid and then
      value.control_border_width'valid and then
      value.control_relief_extent'valid and then
      value.control_corner_radius'valid and then
      value.drag_surface_minimum_width'valid and then
      value.drag_surface_minimum_height'valid and then
      value.drag_surface_preferred_width'valid and then
      value.drag_surface_preferred_height'valid and then
      value.drag_surface_padding_horizontal'valid and then
      value.drag_surface_padding_vertical'valid and then
      value.drag_surface_corner_radius'valid and then
      value.drag_surface_border_width'valid and then
      value.drag_surface_drag_over_border_width'valid and then
      value.drag_surface_preferred_width >= value.drag_surface_minimum_width and then
      value.drag_surface_preferred_height >= value.drag_surface_minimum_height and then
      value.item_inset_horizontal'valid and then
      value.item_inset_vertical'valid and then
      value.list_row_padding_vertical'valid and then
      value.focus_ring_width'valid and then
      value.focus_ring_offset'valid and then
      value.indicator_extent'valid and then
      value.scroll_bar_extent'valid and then
      value.scroll_bar_minimum_thumb_extent'valid;
  end is_valid;

  function is_valid (value : Definition) return Boolean is
  begin
    return is_valid (value.typography) and then is_valid (value.metrics);
  end is_valid;

  procedure validate (value : Definition) is
  begin
    if not is_valid (value) then
      raise Constraint_Error with "Guiyom.Theme: invalid definition";
    end if;
  end validate;

  function resolve_font_size
    (value   : Typography;
     request : Standard.Guiyom.Fonts.Size_Request)
  return Standard.Guiyom.Coord is
  begin
    validate (value);
    Standard.Guiyom.Fonts.validate (request);

    case request.mode is
      when Standard.Guiyom.Fonts.Theme_Default =>
        return value.default_font.size;
      when Standard.Guiyom.Fonts.Named =>
        return Standard.Guiyom.Fonts.scale_size
          (value.default_font.size, SIZE_SCALES(request.name));
      when Standard.Guiyom.Fonts.Numeric =>
        return request.size;
    end case;
  end resolve_font_size;

  function next_revision (current : Revision) return Revision is
  begin
    if current = Revision'last then
      raise Constraint_Error with "Guiyom.Theme: revision exhausted";
    end if;

    return Revision'succ (current);
  end next_revision;

end Guiyom.Theme;
