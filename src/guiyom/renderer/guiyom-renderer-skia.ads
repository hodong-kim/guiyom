-- ============================================================================
-- guiyom-renderer-skia.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Resources;
with Skia.Surface;
with Skia.Canvas;
with Skia.Paint;
with Skia.Pixmap;
with System;

package Guiyom.Renderer.Skia is

  -- A native Surface creation/observation failure; no frame is published.
  -- Internal ownership violations still raise Program_Error.
  Surface_Error : exception;

  -- Concrete implementation of the rendering engine using the Skia library.
  type Object is new Guiyom.Renderer.Object with private;
  type Skia_Renderer_Access is access all Object;

  function create
    (width  : Integer;
     height : Integer) return Skia_Renderer_Access;

  overriding procedure initialize
    (self   : in out Object;
     width  : Integer;
     height : Integer);

  overriding procedure resize
    (self   : in out Object;
     width  : Integer;
     height : Integer);

  overriding procedure begin_frame
    (self : in out Object;
     idx  : Guiyom.Frame_Index);

  overriding procedure end_frame (self : in out Object);

  -- Corrected to use Guiyom.Color_RGBA as defined in the root package.
  overriding procedure clear
    (self  : in out Object;
     color : Guiyom.Color_RGBA);

  overriding procedure save    (self : in out Object);
  overriding procedure restore (self : in out Object);

  overriding function get_save_count
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding procedure restore_to_count
    (self  : in out Object;
     idx   : Guiyom.Frame_Index;
     count : Integer);

  overriding procedure set_scale
    (self   : in out Object;
     scales : Guiyom.Scale_Set);

  overriding procedure translate
    (self : in out Object;
     dx   : Guiyom.Coord;
     dy   : Guiyom.Coord);
  overriding procedure clip_rect
    (self : in out Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord;
     w    : Guiyom.Coord;
     h    : Guiyom.Coord);

  -- Corrected to ensure type conformance with the parent abstract subprogram.
  overriding procedure set_color
    (self  : in out Object;
     color : Guiyom.Color_RGBA);

  overriding procedure fill_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord);

  overriding procedure fill_inset_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     border_width : Guiyom.Coord);

  overriding procedure fill_inset_r_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     border_width : Guiyom.Coord);

  overriding procedure draw_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     stroke_width : Guiyom.Coord);

  overriding procedure fill_rect_as_float
    (self          : in out Object;
     x : Float;
     y : Float;
     width  : Float;
     height : Float);

  overriding procedure fill_triangle
    (self   : in out Object;
     x, y   : Guiyom.Coord;
     points : Guiyom.Render_Commands.Triangle_Points);

  overriding procedure fill_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord);

  overriding procedure draw_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord);

  overriding procedure fill_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii);

  overriding procedure draw_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     stroke_width : Guiyom.Coord);

  overriding procedure draw_dashed_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord);

  overriding procedure draw_line
    (self         : in out Object;
     x1           : Guiyom.Coord;
     y1           : Guiyom.Coord;
     x2           : Guiyom.Coord;
     y2           : Guiyom.Coord;
     stroke_width : Guiyom.Coord);

  overriding function get_provider_identity (self : Object)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function accepts_image_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function accepts_text_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding procedure draw_paragraph
    (self  : in out Object;
     handle : System.Address;
     x : Guiyom.Coord;
     y : Guiyom.Coord);

  overriding procedure draw_selected_paragraph
    (self : in out Object;
     handle : System.Address;
     x, y : Guiyom.Coord;
     rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA);

  overriding procedure draw_image
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA);

  overriding procedure draw_svg
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA);

  overriding function get_width  (self : Object) return Integer;
  overriding function get_height (self : Object) return Integer;

  overriding function get_buffer_width
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding function get_buffer_height
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer;

  overriding function get_pixels
    (self : in out Object;
     idx  : Guiyom.Frame_Index) return System.Address;

private

  overriding procedure finalize (self : in out Object);

  type Surface_Array is array (Guiyom.Frame_Index)
    of Standard.Skia.Surface.Handle;
  type Canvas_Array is array (Guiyom.Frame_Index)
    of Standard.Skia.Canvas.Handle;
  type Pixmap_Array is array (Guiyom.Frame_Index)
    of Standard.Skia.Pixmap.Handle;

  type Dimension_Array is array (Guiyom.Frame_Index) of Integer;

  -- Internal state encapsulating Skia-specific rendering resources.
  type Object is new Guiyom.Renderer.Object with record
    surfaces : Surface_Array :=
      [others => Standard.Skia.Surface.Null_Handle];
    canvases : Canvas_Array :=
      [others => Standard.Skia.Canvas.Null_Handle];
    pixmaps  : Pixmap_Array :=
      [others => Standard.Skia.Pixmap.Null_Handle];

    allocated_w : Dimension_Array := [others => 0];
    allocated_h : Dimension_Array := [others => 0];

    paint        : Standard.Skia.Paint.Handle
                 := Standard.Skia.Paint.Null_Handle;
    draw_idx     : Guiyom.Frame_Index := 0;

    w : Integer := 0;
    h : Integer := 0;

    current_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
  end record;

end Guiyom.Renderer.Skia;
