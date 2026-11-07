-- ============================================================================
-- guiyom-text_layout.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Finalization;
with Ada.Strings.Unbounded;
with Guiyom.Fonts;
with Guiyom.Render_Resources;

package Guiyom.Text_Layout is

  -- None disables soft wrapping while preserving explicit line breaks.
  -- Word applies provider line breaking under a finite logical width.
  type Wrap_Mode is (None, Word);
  type Text_Direction is (Left_To_Right, Right_To_Left);

  type Text_Affinity is (Upstream, Downstream);

  type Text_Hit is record
    position : Natural := 0;
    affinity : Text_Affinity := Downstream;
  end record;

  type Rect_Height_Mode is
    (Tight,
     Max,
     Include_Line_Spacing);

  type Rect_Width_Mode is (Tight, Max);

  type Extents is record
    width  : Guiyom.Coord := 0;
    height : Guiyom.Coord := 0;
  end record;

  type Text_Box is record
    bounds    : Guiyom.Rect := (others => 0);
    direction : Text_Direction := Left_To_Right;
  end record;

  type Text_Box_Array is array (Positive range <>) of Text_Box;

  -- Limited control is a fallback cleanup boundary for layout-owned native
  -- text handles. It must not start backend tasks or hide startup failures.
  type Object is abstract new Ada.Finalization.Limited_Controlled with private;
  type Layout_Access is access all Object'class;

  -- The supplied text is one complete, self-contained shaping paragraph.
  -- Layout does not infer omitted document prefix/suffix context. A caller
  -- presenting a bounded part of larger logical text must therefore choose a
  -- stable shaping boundary rather than moving that boundary with the viewport.
  procedure set_text
    (self : in out Object'class;
     text : String);

  procedure set_font_description
    (self : in out Object'class;
     desc : Guiyom.Fonts.Description);

  -- A negative width is unconstrained. A nonnegative width constrains soft
  -- wrapping only while Wrap_Mode.Word is active.
  procedure set_max_width
    (self  : in out Object'class;
     width : Guiyom.Coord);

  -- None disables soft wrapping but preserves explicit line breaks. Word uses
  -- provider line breaking under a finite logical width.
  procedure set_wrap_mode
    (self : in out Object'class;
     wrap : Wrap_Mode);

  procedure set_text_color
    (self  : in out Object'class;
     color : Guiyom.Color_RGBA);

  procedure set_underline
    (self  : in out Object'class;
     state : Boolean);

  function get_extents (self : in out Object'class) return Extents;

  function get_line_count (self : in out Object'class) return Natural;

  --! summary: Returns backend-neutral geometry for one laid-out text range.
  --! contract: Range indices are UTF-16 code-unit offsets relative to the
  --! current Layout text, and `start_idx` must not exceed `end_idx`.
  function get_rects_for_range
    (self        : in out Object'class;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Rect_Height_Mode;
     width_mode  : Rect_Width_Mode)
  return Text_Box_Array;

  function get_rects_for_range_impl
    (self        : in out Object;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Rect_Height_Mode;
     width_mode  : Rect_Width_Mode)
  return Text_Box_Array is abstract;

  --! summary: Maps one Layout-local logical coordinate to a text position.
  --! contract: The returned position is a UTF-16 code-unit offset relative to
  --! the current Layout text. Affinity preserves the provider's boundary-side
  --! result for ambiguous visual positions.
  function get_text_position_at_coordinate
    (self : in out Object'class;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Text_Hit;

  function get_text_position_at_coordinate_impl
    (self : in out Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Text_Hit is abstract;

  --! summary: Retains the current renderer-visible paragraph resource.
  --! ownership: `reference` must be empty and is owned by the caller on return.
  procedure retain_paragraph_resource
    (self      : in out Object'class;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);

  procedure compute_layout (self : in out Object) is abstract;

  procedure acquire_current_paragraph_reference
    (self      : in out Object;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference)
  is abstract;

  function get_text (self : Object'class) return String;

  function get_font_description (self : Object'class)
  return Guiyom.Fonts.Description;

  function get_max_width (self : Object'class) return Guiyom.Coord;

  function get_wrap_mode (self : Object'class) return Wrap_Mode;

  function get_text_color (self : Object'class) return Guiyom.Color_RGBA;

  function get_underline (self : Object'class) return Boolean;

  procedure set_computed_result
    (self       : in out Object'class;
     extents    : Guiyom.Text_Layout.Extents;
     line_count : Natural);

private

  overriding procedure finalize (self : in out Object) is null;

  type Object is abstract new Ada.Finalization.Limited_Controlled with record
    is_dirty       : Boolean := True;
    -- Opt-in internal numeric evidence, owned by this exact completed Layout.
    -- -1 denotes unavailable; no global inspection cost for ordinary layouts.
    numeric_evidence_required : Boolean := False;
    native_operand_bound : Guiyom.Coord := -1;
    cached_extents : Extents := (width => 0, height => 0);
    cached_lines   : Natural := 0;
    req_text       : Ada.Strings.Unbounded.Unbounded_String;
    req_desc       : Guiyom.Fonts.Description;
    -- A negative value indicates unconstrained width.
    req_max_width  : Guiyom.Coord := -1;
    req_wrap       : Wrap_Mode := Word;
    req_color      : Guiyom.Color_RGBA := Guiyom.COLOR_BLACK;
    req_underline  : Boolean := False;
  end record;

end Guiyom.Text_Layout;
