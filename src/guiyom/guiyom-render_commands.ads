-- ============================================================================
-- guiyom-render_commands.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Guiyom.Render_Resources;

package Guiyom.Render_Commands is

  subtype Coord is Guiyom.Coord;
  type Action is
    (None,
     Save,
     Restore,
     Scale,
     Translate,
     Clip_Rect,
     Clear,
     Rect,
     Inset_Rect_Border,
     Round_Rect,
     Inset_Round_Rect,
     Round_Rect_Corners,
     Inset_Round_Rect_Corners,
     Dashed_Round_Rect,
     Line,
     Filled_Triangle,
     Draw_Paragraph,
     Draw_Selected_Paragraph,
     Rect_As_Float,
     Draw_Image,
     Draw_SVG);

  -- Circular radii in the command's coordinate space, transformed with its
  -- rectangle. Round_Rect_Corners requires positive width/height, nonnegative
  -- border width, finite nonnegative radii, and adjacent radius sums no larger
  -- than their edge. Renderer preflight rejects violations before native draw;
  -- backends must not silently normalize malformed command geometry.
  -- Inset variants preserve the outer silhouette and paint borders inward.
  -- Scalar zero extents are empty; corner variants require positive extents.
  -- Exhausted inner axes paint the outer shape. Inner radii contract and
  -- normalize to the inset extents; no centered-stroke semantics are changed.
  type Corner_Radii is record
    top_left     : Float := 0.0;
    top_right    : Float := 0.0;
    bottom_right : Float := 0.0;
    bottom_left  : Float := 0.0;
  end record;

  type Local_Point is record
    x, y : Float;
  end record;
  type Triangle_Points is array (1 .. 3) of Local_Point;
  type Direction is (Up, Right, Down, Left);

  -- A triangle is one filled contour, with no outline. Its finite, noncollinear
  -- points are logical offsets from an integer origin, not pixel indices.
  -- Keeping the origin separate preserves small local geometry at large logical
  -- positions. Renderer applies the complete transform once, without snapping
  -- individual vertices. Invalid geometry fails preflight before native entry.

  -- A selection region is a union of positive paragraph-local rectangles.
  -- Owned values cross the snapshot boundary; no Layout or borrowed pointer is
  -- retained. Rendering paints the paragraph at most twice, independent of the
  -- rectangle count. The foreground override tints all glyph pixels, including
  -- color glyphs, without changing glyph coverage or shaping. Foreground alpha
  -- multiplies that coverage; an opaque override preserves the original mask.
  MAX_PARAGRAPH_SELECTION_RECTS : constant Positive := 4_096;
  package Rectangle_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Guiyom.Rect);

  type Command (action : Guiyom.Render_Commands.Action := None) is record
    case action is
      when None | Save | Restore =>
        null;
      when Scale =>
        scales : Guiyom.Scale_Set;
      when Translate =>
        tx : Coord;
        ty : Coord;
      when Clip_Rect =>
        cx : Coord;
        cy : Coord;
        cw : Coord;
        ch : Coord;
      when Clear =>
        clear_color : Guiyom.Color_RGBA;
      when Rect =>
        rx : Coord;
        ry : Coord;
        rw : Coord;
        rh : Coord;
        r_fill_color   : Guiyom.Color_RGBA;
        r_border_color : Guiyom.Color_RGBA;
        r_border_width : Coord;
      when Inset_Rect_Border =>
        -- One closed contour, wholly inside the outer rectangle. Positive
        -- extents and checked endpoints; width zero is empty decoration.
        border_rect : Guiyom.Rect;
        border_width : Coord;
        border_color : Guiyom.Color_RGBA;
      when Rect_As_Float =>
        rx_f : Float;
        ry_f : Float;
        rw_f : Float;
        rh_f : Float;
        rf_fill_color : Guiyom.Color_RGBA;
      when Round_Rect | Inset_Round_Rect =>
        rrx : Coord;
        rry : Coord;
        rrw : Coord;
        rrh : Coord;
        rr_radius       : Coord;
        rr_fill_color   : Guiyom.Color_RGBA;
        rr_border_color : Guiyom.Color_RGBA;
        rr_border_width : Coord;
      when Round_Rect_Corners | Inset_Round_Rect_Corners =>
        rrcx : Coord;
        rrcy : Coord;
        rrcw : Coord;
        rrch : Coord;
        rrc_radii        : Corner_Radii;
        rrc_fill_color   : Guiyom.Color_RGBA;
        rrc_border_color : Guiyom.Color_RGBA;
        rrc_border_width : Coord;
      when Dashed_Round_Rect =>
        drrx : Coord;
        drry : Coord;
        drrw : Coord;
        drrh : Coord;
        drr_radius       : Coord;
        drr_border_color : Guiyom.Color_RGBA;
        drr_border_width : Coord;
      when Line =>
        line_x1    : Coord;
        line_y1    : Coord;
        line_x2    : Coord;
        line_y2    : Coord;
        line_color : Guiyom.Color_RGBA;
        line_width : Coord;
      when Filled_Triangle =>
        triangle_x, triangle_y : Coord;
        triangle_points : Guiyom.Render_Commands.Triangle_Points;
        triangle_color : Guiyom.Color_RGBA;
      when Draw_Paragraph =>
        paragraph_resource_index : Natural := 0;
        para_x : Coord := 0;
        para_y : Coord := 0;
      when Draw_Selected_Paragraph =>
        selected_paragraph_resource_index : Natural := 0;
        selected_para_x : Coord := 0;
        selected_para_y : Coord := 0;
        selection_rectangles : Rectangle_Vectors.Vector;
        selection_background : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
        selection_foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
      when Draw_Image =>
        image_resource_index : Natural := 0;
        img_x : Float;
        img_y : Float;
        img_w : Float;
        img_h : Float;
        img_foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
      when Draw_SVG =>
        svg_resource_index : Natural := 0;
        svg_x : Float;
        svg_y : Float;
        svg_w : Float;
        svg_h : Float;
        svg_foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    end case;
  end record;

  package Command_Vectors is new Ada.Containers.Vectors
    (index_type => Positive, element_type => Command);

  -- Immutable renderer-facing snapshot. Resource-bearing commands index the
  -- limited side lists so ownership crosses the execution boundary explicitly.
  type Batch is limited record
    commands            : Command_Vectors.Vector;
    paragraph_resources : Guiyom.Render_Resources.Paragraph_Reference_List;
    image_resources     : Guiyom.Render_Resources.Image_Reference_List;
  end record;

  -- Center a square-bounded isosceles triangle in bounds. Point 1 is the tip,
  -- points 2 and 3 the base. Zero available extent emits nothing; negative
  -- dimensions or overflowing origin arithmetic are contract errors.
  procedure append_direction_triangle
    (batch          : in out Guiyom.Render_Commands.Batch;
     bounds         : Guiyom.Rect;
     maximum_extent : Guiyom.Extent;
     facing         : Direction;
     color          : Guiyom.Color_RGBA);

  procedure append_draw_paragraph
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Paragraph_Reference;
     x : Coord;
     y : Coord);

  -- Requires 1..MAX_PARAGRAPH_SELECTION_RECTS positive, nonoverflowing
  -- rectangles. Background fills their union once; normal text is excluded
  -- from that union before the selected foreground is painted. Native layers
  -- must be bounded by the active viewport clip, never raw region extents.
  procedure append_draw_selected_paragraph
    (batch : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Paragraph_Reference;
     x, y : Coord;
     rectangles : Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA);

  procedure append_draw_image
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT);

  procedure append_draw_svg
    (batch    : in out Guiyom.Render_Commands.Batch;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     foreground : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT);

  -- Releases every known renderer-visible resource, preserving the first
  -- cleanup failure while continuing independent known cleanup.
  procedure clear (item : in out Batch);

  -- O(1) bidirectional ownership rotation for command/resource containers.
  procedure swap
    (target : in out Batch;
     source : in out Batch);

end Guiyom.Render_Commands;
