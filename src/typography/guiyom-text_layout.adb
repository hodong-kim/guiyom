-- ============================================================================
-- guiyom-text_layout.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Text_Layout is

  use type Ada.Strings.Unbounded.Unbounded_String;
  use type Guiyom.Fonts.Description;

  procedure set_text
    (self : in out Object'class;
     text : String) is
  begin
    if self.req_text /= text then
      self.req_text := Ada.Strings.Unbounded.to_unbounded_string (text);
      self.is_dirty := True;
    end if;
  end set_text;

  procedure set_font_description
    (self : in out Object'class;
     desc : Guiyom.Fonts.Description) is
  begin
    if self.req_desc /= desc then
      self.req_desc := desc;
      self.is_dirty := True;
    end if;
  end set_font_description;

  procedure set_max_width
    (self  : in out Object'class;
     width : Guiyom.Coord) is
  begin
    if self.req_max_width /= width then
      self.req_max_width := width;
      self.is_dirty      := True;
    end if;
  end set_max_width;

  procedure set_wrap_mode
    (self : in out Object'class;
     wrap : Wrap_Mode) is
  begin
    if self.req_wrap /= wrap then
      self.req_wrap := wrap;
      self.is_dirty := True;
    end if;
  end set_wrap_mode;

  procedure set_text_color
    (self  : in out Object'class;
     color : Guiyom.Color_RGBA) is
  begin
    if self.req_color /= color then
      self.req_color := color;
      self.is_dirty  := True;
    end if;
  end set_text_color;

  procedure set_underline
    (self  : in out Object'class;
     state : Boolean) is
  begin
    if self.req_underline /= state then
      self.req_underline := state;
      self.is_dirty      := True;
    end if;
  end set_underline;

  procedure trigger_compute_if_dirty (self : in out Object'class) is
  begin
    if self.is_dirty then
      self.native_operand_bound := -1;
      self.compute_layout;
      self.is_dirty := False;
    end if;
  end trigger_compute_if_dirty;

  function get_extents (self : in out Object'class)
  return Extents is
  begin
    self.trigger_compute_if_dirty;
    return self.cached_extents;
  end get_extents;

  function get_line_count (self : in out Object'class) return Natural is
  begin
    self.trigger_compute_if_dirty;
    return self.cached_lines;
  end get_line_count;

  procedure retain_paragraph_resource
    (self      : in out Object'class;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    self.trigger_compute_if_dirty;
    self.acquire_current_paragraph_reference (reference);
  end retain_paragraph_resource;

  function get_rects_for_range
    (self        : in out Object'class;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Rect_Height_Mode;
     width_mode  : Rect_Width_Mode)
  return Text_Box_Array is
  begin
    if start_idx > end_idx then
      raise Program_Error with
        "Guiyom.Text_Layout: invalid text range";
    end if;

    declare
      ignored : constant Extents := self.get_extents;
      pragma unreferenced (ignored);
    begin
      return self.get_rects_for_range_impl
        (start_idx, end_idx, height_mode, width_mode);
    end;
  end get_rects_for_range;

  function get_text_position_at_coordinate
    (self : in out Object'class;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Text_Hit is
  begin
    self.trigger_compute_if_dirty;
    return self.get_text_position_at_coordinate_impl (x, y);
  end get_text_position_at_coordinate;

  function get_text (self : Object'class) return String is
  begin
    return Ada.Strings.Unbounded.to_string (self.req_text);
  end get_text;

  function get_font_description (self : Object'class)
  return Guiyom.Fonts.Description is
  begin
    return self.req_desc;
  end get_font_description;

  function get_max_width (self : Object'class) return Guiyom.Coord is
  begin
    return self.req_max_width;
  end get_max_width;

  function get_wrap_mode (self : Object'class)
  return Wrap_Mode is
  begin
    return self.req_wrap;
  end get_wrap_mode;

  function get_text_color (self : Object'class) return Guiyom.Color_RGBA is
  begin
    return self.req_color;
  end get_text_color;

  function get_underline (self : Object'class) return Boolean is
  begin
    return self.req_underline;
  end get_underline;

  procedure set_computed_result
    (self       : in out Object'class;
     extents    : Guiyom.Text_Layout.Extents;
     line_count : Natural) is
  begin
    self.native_operand_bound := -1;
    self.cached_extents := extents;
    self.cached_lines   := line_count;
  end set_computed_result;

end Guiyom.Text_Layout;
