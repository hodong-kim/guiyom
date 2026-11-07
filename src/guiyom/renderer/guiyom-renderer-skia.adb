-- ============================================================================
-- guiyom-renderer-skia.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Interfaces;
with Interfaces.C;
with Ada.Unchecked_Deallocation;
with Ada.Unchecked_Conversion;
with Skia.Paragraph;
with Skia.Image;
with Skia.Image_Info;
with Skia.Color_Filter;
with Skia.SVGDOM;
with Guiyom.Provider_Identity.Skia;

package body Guiyom.Renderer.Skia is

  use type Standard.Skia.Canvas.Handle;
  use type Ada.Containers.Count_Type;

  use type Standard.Skia.Surface.Handle;
  use type Standard.Skia.Paint.Handle;
  use type Standard.Skia.Pixmap.Handle;
  use type System.Address;
  use type Interfaces.Unsigned_32;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Render_Resources.Image_Color_Mode;

  -- Private language seam of this concrete Renderer implementation.
  -- No operation below is part of the vendor binding or public SDK.
  function native_triangle
    (canvas : Standard.Skia.Canvas.Handle;
     origin_x, origin_y : Interfaces.C.C_float;
     x1, y1, x2, y2, x3, y3 : Interfaces.C.C_float;
     paint : Standard.Skia.Paint.Handle) return Interfaces.C.int;
  pragma Import (C, native_triangle, "guiyom_renderer_skia_fill_triangle");

  function native_corners
    (canvas : Standard.Skia.Canvas.Handle;
     l, t, r, b : Interfaces.C.C_float;
     top_left, top_right, bottom_right, bottom_left : Interfaces.C.C_float;
     stroke_width : Interfaces.C.C_float;
     outline : Interfaces.C.int;
     paint : Standard.Skia.Paint.Handle) return Interfaces.C.int;
  pragma Import (C, native_corners, "guiyom_renderer_skia_r_rect_corners");

  function native_inset_corners
    (canvas : Standard.Skia.Canvas.Handle;
     l, t, r, b : Interfaces.C.C_float;
     top_left, top_right, bottom_right, bottom_left : Interfaces.C.C_float;
     width : Interfaces.C.C_float;
     paint : Standard.Skia.Paint.Handle) return Interfaces.C.int;
  pragma Import
    (C, native_inset_corners, "guiyom_renderer_skia_inset_r_rect_border");

  function native_dashes
    (canvas : Standard.Skia.Canvas.Handle;
     l, t, r, b, rx, ry, stroke_width : Interfaces.C.C_float;
     paint : Standard.Skia.Paint.Handle) return Interfaces.C.int;
  pragma Import
    (C, native_dashes, "guiyom_renderer_skia_draw_dashed_r_rect");

  type Selection_Rect is record
    left, top, right, bottom : Interfaces.C.C_float;
  end record with Convention => C;
  type Selection_Rect_Array is
    array (Positive range <>) of aliased Selection_Rect;

  function native_selection
    (paragraph : System.Address;
     canvas : Standard.Skia.Canvas.Handle;
     x, y : Interfaces.C.C_float;
     rectangles : System.Address;
     count : Interfaces.C.size_t;
     background, foreground : Standard.Skia.Color) return Interfaces.C.int;
  pragma Import
    (C, native_selection, "guiyom_renderer_skia_draw_selected_paragraph");

  procedure check_native_status (status : Interfaces.C.int) is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Storage_Error with "Renderer.Skia: native allocation failed";
      when others =>
        raise Program_Error with "Renderer.Skia: native drawing failed";
    end case;
  end check_native_status;

  function to_skia_color (color : Guiyom.Color_RGBA) return Standard.Skia.Color
  is
    result : Interfaces.Unsigned_32;
  begin
    result := Interfaces.Shift_Left
                (Interfaces.Unsigned_32(color.alpha), 24) or
              Interfaces.Shift_Left
                (Interfaces.Unsigned_32(color.red), 16) or
              Interfaces.Shift_Left
                (Interfaces.Unsigned_32(color.green), 8) or
              Interfaces.Unsigned_32(color.blue);
    return Standard.Skia.Color(result);
  end to_skia_color;
  pragma inline (to_skia_color);

  function create
    (width  : Integer;
     height : Integer) return Skia_Renderer_Access
  is
    procedure free_renderer is new Ada.Unchecked_Deallocation
      (Object, Skia_Renderer_Access);

    self : Skia_Renderer_Access := null;
  begin
    self   := new Object;
    self.w := width;
    self.h := height;
    self.initialize (width, height);
    Guiyom.Renderer.establish_initial_target_generation (self.all);
    return self;
  exception
    when others =>
      if self /= null then
        free_renderer (self);
      end if;

      raise;
  end create;

  overriding procedure initialize
    (self   : in out Object;
     width  : Integer;
     height : Integer) is
  begin
    self.paint    := Standard.Skia.Paint.Create;

    -- Anti-aliasing preserves smooth edges for floating-point geometry.
    Standard.Skia.Paint.Set_Anti_Alias (self.paint, True);

    self.draw_idx := 0;

    for i in Guiyom.Frame_Index loop
      self.surfaces(i) := Standard.Skia.Surface.Null_Handle;
      self.canvases(i) := Standard.Skia.Canvas.Null_Handle;
      self.pixmaps(i)  := Standard.Skia.Pixmap.Null_Handle;
    end loop;

    self.allocated_w := [others => 0];
    self.allocated_h := [others => 0];

    self.current_scales := Guiyom.DEFAULT_SCALE;
  end initialize;

  overriding procedure resize
    (self   : in out Object;
     width  : Integer;
     height : Integer) is
  begin
    if self.w = width and then self.h = height then
      return;
    end if;

    self.w := width;
    self.h := height;
  end resize;

  overriding procedure begin_frame
    (self : in out Object;
     idx  : Guiyom.Frame_Index) is
  begin
    self.draw_idx := idx;

    if self.allocated_w(idx) /= self.w or else
       self.allocated_h(idx) /= self.h or else
       self.surfaces(idx) = Standard.Skia.Surface.NULL_HANDLE or else
       self.canvases(idx) = Standard.Skia.Canvas.NULL_HANDLE or else
       self.pixmaps(idx) = Standard.Skia.Pixmap.NULL_HANDLE
    then
      Standard.Skia.Pixmap.destroy (self.pixmaps(idx));
      Standard.Skia.Surface.unref (self.surfaces(idx));
      self.canvases(idx) := Standard.Skia.Canvas.NULL_HANDLE;
      self.allocated_w(idx) := 0;
      self.allocated_h(idx) := 0;

      if self.w > 0 and then self.h > 0 then
        declare
          info : Standard.Skia.Image_Info.Handle :=
            Standard.Skia.Image_Info.make_n32_premul (self.w, self.h);
        begin
          self.pixmaps(idx) := Standard.Skia.Pixmap.create;
          self.surfaces(idx) := Standard.Skia.Surface.raster
            (info, 0, System.Null_Address);
          Standard.Skia.Image_Info.destroy (info);
        exception
          when others =>
            Standard.Skia.Image_Info.destroy (info);
            raise;
        end;

        if self.surfaces(idx) = Standard.Skia.Surface.NULL_HANDLE then
          raise Surface_Error with "Renderer.Skia: Raster returned null";
        end if;

        -- Account for actual storage before any later operation can fail.
        self.allocated_w(idx) := self.w;
        self.allocated_h(idx) := self.h;
        self.canvases(idx) := Standard.Skia.Surface.get_canvas
          (self.surfaces(idx));
        if self.canvases(idx) = Standard.Skia.Canvas.NULL_HANDLE then
          raise Program_Error with "Renderer.Skia: Surface has no Canvas";
        end if;
      end if;
    end if;
  end begin_frame;

  overriding procedure end_frame (self : in out Object) is
  begin
    -- A failed observation must not retain an earlier frame's descriptor.
    Standard.Skia.Pixmap.reset (self.pixmaps(self.draw_idx));
    if not Standard.Skia.Surface.peek_pixels
      (self.surfaces(self.draw_idx), self.pixmaps(self.draw_idx))
    then
      raise Surface_Error with "Renderer.Skia: Surface pixels unavailable";
    end if;
  end end_frame;

  overriding procedure clear
    (self  : in out Object;
     color : Guiyom.Color_RGBA) is
  begin
    Standard.Skia.Canvas.Clear
      (self.canvases(self.draw_idx), to_skia_color (color));
  end clear;

  overriding procedure save (self : in out Object) is
    prior_count : Integer;
    pragma Unreferenced (prior_count);
  begin
    prior_count := Standard.Skia.Canvas.save (self.canvases(self.draw_idx));
  end save;

  overriding procedure restore (self : in out Object) is
  begin
    Standard.Skia.Canvas.restore (self.canvases(self.draw_idx));
  end restore;

  overriding function get_save_count
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer is
  begin
    return Standard.Skia.Canvas.get_save_count (self.canvases(idx));
  end get_save_count;

  overriding procedure restore_to_count
    (self  : in out Object;
     idx   : Guiyom.Frame_Index;
     count : Integer) is
  begin
    Standard.Skia.Canvas.restore_to_count (self.canvases(idx), count);
  end restore_to_count;

  overriding procedure set_scale
    (self   : in out Object;
     scales : Guiyom.Scale_Set)
  is
    value : Float;
  begin
    Guiyom.validate (scales.display_scale);
    value :=
      Float(scales.display_scale.numerator) /
      Float(scales.display_scale.denominator);

    Standard.Skia.Canvas.scale (self.canvases(self.draw_idx), value, value);

    self.current_scales := scales;
  end set_scale;

  overriding procedure translate
    (self : in out Object;
     dx   : Guiyom.Coord;
     dy   : Guiyom.Coord) is
  begin
    Standard.Skia.Canvas.translate
      (self.canvases(self.draw_idx), Float(dx), Float(dy));
  end translate;

  overriding procedure clip_rect
    (self       : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     w : Guiyom.Coord;
     h : Guiyom.Coord) is
  begin
    Standard.Skia.Canvas.Clip_Rect
      (self => self.canvases(self.draw_idx),
       L    => Float(x),
       T    => Float(y),
       R    => Float(x + w),
       B    => Float(y + h),
       operation => Standard.Skia.Canvas.Intersect,
       antialias => True);
  end clip_rect;

  overriding procedure set_color
    (self  : in out Object;
     color : Guiyom.Color_RGBA) is
  begin
    Standard.Skia.Paint.set_argb
      (self.paint, color.alpha, color.red, color.green, color.blue);
  end set_color;

  overriding procedure fill_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord) is
  begin
    Standard.Skia.Canvas.draw_rect
      (self  => self.canvases(self.draw_idx),
       L     => Float(x),
       T     => Float(y),
       R     => Float(x + width),
       B     => Float(y + height),
       Paint => self.paint);
  end fill_rect;

  overriding procedure fill_inset_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     border_width : Guiyom.Coord)
  is
    prior_width : constant Float :=
      Standard.Skia.Paint.get_stroke_width (self.paint);

    procedure restore_paint is
    begin
      Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Fill);
      Standard.Skia.Paint.set_stroke_width (self.paint, prior_width);
    end restore_paint;
  begin
    if border_width = 0 then
      return;
    end if;
    if border_width >= rect.width or else
       border_width >= rect.height or else
       border_width >= rect.width - border_width or else
       border_width >= rect.height - border_width
    then
      self.fill_rect (rect.x, rect.y, rect.width, rect.height);
      return;
    end if;

    declare
      half : constant Float := Float(border_width) / 2.0;
    begin
      -- One closed stroke has one coverage operation. Separate edge fills
      -- create antialias seams at their joins under fractional transforms.
      Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Stroke);
      Standard.Skia.Paint.set_stroke_width (self.paint, Float(border_width));
      begin
        Standard.Skia.Canvas.draw_rect
          (self.canvases(self.draw_idx),
           Float(rect.x) + half, Float(rect.y) + half,
           Float(rect.x + rect.width) - half,
           Float(rect.y + rect.height) - half, self.paint);
      exception
        when others =>
          restore_paint;
          raise;
      end;
      restore_paint;
    end;
  end fill_inset_rect_border;

  overriding procedure fill_inset_r_rect_border
    (self         : in out Object;
     rect         : Guiyom.Rect;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     border_width : Guiyom.Coord)
  is
    use type Guiyom.Render_Commands.Corner_Radii;
  begin
    if border_width = 0 then
      return;
    elsif radii = (0.0, 0.0, 0.0, 0.0) then
      self.fill_inset_rect_border (rect, border_width);
      return;
    end if;
    check_native_status (native_inset_corners
      (self.canvases(self.draw_idx),
       Interfaces.C.C_float(rect.x), Interfaces.C.C_float(rect.y),
       Interfaces.C.C_float(rect.x + rect.width),
       Interfaces.C.C_float(rect.y + rect.height),
       Interfaces.C.C_float(radii.top_left),
       Interfaces.C.C_float(radii.top_right),
       Interfaces.C.C_float(radii.bottom_right),
       Interfaces.C.C_float(radii.bottom_left),
       Interfaces.C.C_float(border_width), self.paint));
  end fill_inset_r_rect_border;

  overriding procedure fill_rect_as_float
    (self          : in out Object;
     x : Float;
     y : Float;
     width  : Float;
     height : Float) is
  begin
    Standard.Skia.Canvas.draw_rect
      (self  => self.canvases(self.draw_idx),
       L     => x,
       T     => y,
       R     => x + width,
       B     => y + height,
       Paint => self.paint);
  end fill_rect_as_float;

  overriding procedure draw_rect
    (self         : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     stroke_width : Guiyom.Coord)
  is
    right : constant Guiyom.Coord := x + width;
    bottom : constant Guiyom.Coord := y + height;
    prior_width : constant Float :=
      Standard.Skia.Paint.get_stroke_width (self.paint);
    procedure restore_paint is
    begin
      Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Fill);
      Standard.Skia.Paint.set_stroke_width (self.paint, prior_width);
    end restore_paint;
  begin
    if width < 0 or else height < 0 or else stroke_width < 0 then
      raise Program_Error with "Guiyom.Renderer.Skia: invalid rectangle";
    end if;
    if stroke_width = 0 then
      return;
    end if;
    Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Stroke);
    Standard.Skia.Paint.set_stroke_width (self.paint, Float(stroke_width));
    begin
      Standard.Skia.Canvas.draw_rect
        (self.canvases(self.draw_idx), Float(x), Float(y),
         Float(right), Float(bottom), self.paint);
    exception
      when others =>
        restore_paint;
        raise;
    end;
    restore_paint;
  end draw_rect;

  overriding procedure fill_triangle
    (self   : in out Object;
     x, y   : Guiyom.Coord;
     points : Guiyom.Render_Commands.Triangle_Points) is
  begin
    check_native_status (native_triangle
      (self.canvases(self.draw_idx), Interfaces.C.C_float(x),
       Interfaces.C.C_float(y),
       Interfaces.C.C_float(points(1).x), Interfaces.C.C_float(points(1).y),
       Interfaces.C.C_float(points(2).x), Interfaces.C.C_float(points(2).y),
       Interfaces.C.C_float(points(3).x), Interfaces.C.C_float(points(3).y),
       self.paint));
  end fill_triangle;

  overriding procedure fill_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord) is
  begin
    Standard.Skia.Canvas.draw_round_rect
      (self  => self.canvases(self.draw_idx),
       l     => Float(x),
       t     => Float(y),
       r     => Float(x + width),
       b     => Float(y + height),
       Rx    => Float(radius),
       Ry    => Float(radius),
       Paint => self.paint);
  end fill_r_rect;

  overriding procedure draw_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord)
  is
    stroke_px : constant Float := Float'max (1.0, Float(stroke_width));
  begin
    Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Stroke);
    Standard.Skia.Paint.set_stroke_width (self.paint, stroke_px);
    Standard.Skia.Canvas.draw_round_rect
      (self  => self.canvases(self.draw_idx),
       l     => Float(x),
       t     => Float(y),
       r     => Float(x + width),
       b     => Float(y + height),
       Rx    => Float(radius),
       Ry    => Float(radius),
       Paint => self.paint);
    Standard.Skia.Paint.set_style (self.paint, Standard.Skia.Paint.Fill);
  end draw_r_rect;

  overriding procedure fill_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii)
  is
  begin
    check_native_status (native_corners
      (self.canvases(self.draw_idx),
       Interfaces.C.C_float(x), Interfaces.C.C_float(y),
       Interfaces.C.C_float(x + width),
       Interfaces.C.C_float(y + height),
       Interfaces.C.C_float(radii.top_left),
       Interfaces.C.C_float(radii.top_right),
       Interfaces.C.C_float(radii.bottom_right),
       Interfaces.C.C_float(radii.bottom_left),
       0.0, 0, self.paint));
  end fill_r_rect_corners;

  overriding procedure draw_r_rect_corners
    (self          : in out Object;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     width        : Guiyom.Coord;
     height       : Guiyom.Coord;
     radii        : Guiyom.Render_Commands.Corner_Radii;
     stroke_width : Guiyom.Coord)
  is
  begin
    check_native_status (native_corners
      (self.canvases(self.draw_idx),
       Interfaces.C.C_float(x), Interfaces.C.C_float(y),
       Interfaces.C.C_float(x + width),
       Interfaces.C.C_float(y + height),
       Interfaces.C.C_float(radii.top_left),
       Interfaces.C.C_float(radii.top_right),
       Interfaces.C.C_float(radii.bottom_right),
       Interfaces.C.C_float(radii.bottom_left),
       Interfaces.C.C_float(stroke_width), 1, self.paint));
  end draw_r_rect_corners;

  overriding procedure draw_dashed_r_rect
    (self          : in out Object;
     x : Guiyom.Coord;
     y : Guiyom.Coord;
     width  : Guiyom.Coord;
     height : Guiyom.Coord;
     radius        : Guiyom.Coord;
     stroke_width  : Guiyom.Coord)
  is
    use type Interfaces.C.C_float;
  begin
    check_native_status (native_dashes
      (self.canvases(self.draw_idx),
       Interfaces.C.C_float(x), Interfaces.C.C_float(y),
       Interfaces.C.C_float(x) + Interfaces.C.C_float(width),
       Interfaces.C.C_float(y) + Interfaces.C.C_float(height),
       Interfaces.C.C_float(radius), Interfaces.C.C_float(radius),
       Interfaces.C.C_float(stroke_width), self.paint));
  end draw_dashed_r_rect;

  overriding procedure draw_line
    (self         : in out Object;
     x1           : Guiyom.Coord;
     y1           : Guiyom.Coord;
     x2           : Guiyom.Coord;
     y2           : Guiyom.Coord;
     stroke_width : Guiyom.Coord)
  is
    stroke_px : constant Float := Float'Max (1.0, Float(stroke_width));
    prior_width : constant Float :=
      Standard.Skia.Paint.get_stroke_width (self.paint);
    prior_cap : constant Standard.Skia.Paint.Cap :=
      Standard.Skia.Paint.get_stroke_cap (self.paint);

    procedure restore_paint is
    begin
      Standard.Skia.Paint.set_stroke_width (self.paint, prior_width);
      Standard.Skia.Paint.set_stroke_cap (self.paint, prior_cap);
    end restore_paint;
  begin
    -- Guiyom line presentation policy; the binding does not alter paint.
    -- SkCanvas::drawLine ignores Style, so no style transition is needed.
    Standard.Skia.Paint.set_stroke_width (self.paint, stroke_px);
    Standard.Skia.Paint.set_stroke_cap (self.paint, Standard.Skia.Paint.Round);
    begin
      Standard.Skia.Canvas.draw_line
        (self.canvases(self.draw_idx), Float(x1), Float(y1),
         Float(x2), Float(y2), self.paint);
    exception
      when others =>
        restore_paint;
        raise;
    end;
    restore_paint;
  end draw_line;

  overriding function get_provider_identity (self : Object)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.GRAPHICS_PROVIDER_ID;
  end get_provider_identity;

  overriding function accepts_image_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = Guiyom.Provider_Identity.Skia.IMAGE_RESOURCE_FAMILY_ID;
  end accepts_image_resource_family;

  overriding function accepts_text_resource_family
    (self   : Object;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family =
      Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID;
  end accepts_text_resource_family;

  overriding procedure draw_paragraph
    (self   : in out Object;
     handle : System.Address;
     x : Guiyom.Coord;
     y : Guiyom.Coord)
  is
    function to_address is new Ada.Unchecked_Conversion
      (Source => Standard.Skia.Canvas.Handle,
       Target => System.Address);
  begin
    if handle /= System.NULL_ADDRESS then
      Standard.Skia.Paragraph.Paint
        (Standard.Skia.Paragraph.Handle(handle),
         to_address (self.canvases(self.draw_idx)),
         Float(x),
         Float(y));
    end if;
  end draw_paragraph;

  overriding procedure draw_selected_paragraph
    (self : in out Object;
     handle : System.Address;
     x, y : Guiyom.Coord;
     rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
     background, foreground : Guiyom.Color_RGBA)
  is
  begin
    if rectangles.Is_Empty or else
       rectangles.Length > Ada.Containers.Count_Type(Guiyom.Render_Commands.MAX_PARAGRAPH_SELECTION_RECTS)
    then
      raise Program_Error with "Guiyom.Renderer.Skia: invalid selection region size";
    end if;
    declare
      native_rectangles : Selection_Rect_Array (1 .. Natural(rectangles.Length));
      index : Natural := native_rectangles'First;
    begin
      for rect of rectangles loop
        if rect.width <= 0 or else rect.height <= 0 or else
           rect.x > Guiyom.Coord'Last - rect.width or else
           rect.y > Guiyom.Coord'Last - rect.height
        then
          raise Program_Error with "Guiyom.Renderer.Skia: invalid selection rectangle";
        end if;
        native_rectangles(index) :=
          (left => Interfaces.C.C_float(rect.x),
           top => Interfaces.C.C_float(rect.y),
           right => Interfaces.C.C_float(rect.x + rect.width),
           bottom => Interfaces.C.C_float(rect.y + rect.height));
        index := index + 1;
      end loop;
      check_native_status (native_selection
        (handle, self.canvases(self.draw_idx),
         Interfaces.C.C_float(x), Interfaces.C.C_float(y),
         native_rectangles(native_rectangles'First)'Address,
         Interfaces.C.size_t(native_rectangles'Length),
         to_skia_color (background), to_skia_color (foreground)));
    end;
  end draw_selected_paragraph;

  procedure configure_image_color
    (self       : in out Object;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA)
  is
  begin
    case color_mode is
      when Guiyom.Render_Resources.Original_Colors =>
        Standard.Skia.Paint.set_color_filter
          (self.paint, Standard.Skia.Color_Filter.NULL_HANDLE);
      when Guiyom.Render_Resources.Theme_Foreground =>
        declare
          filter : Standard.Skia.Color_Filter.Handle :=
            Standard.Skia.Color_Filter.blend
              (to_skia_color (foreground), Standard.Skia.Src_In);
        begin
          begin
            Standard.Skia.Paint.set_color_filter (self.paint, filter);
          exception
            when others =>
              Standard.Skia.Color_Filter.unref (filter);
              raise;
          end;
          Standard.Skia.Color_Filter.unref (filter);
        end;
    end case;
  end configure_image_color;

  overriding procedure draw_image
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA)
  is
    function to_image is new Ada.Unchecked_Conversion
      (System.Address, Standard.Skia.Image.Handle);
  begin
    if handle /= System.NULL_ADDRESS then
      configure_image_color (self, color_mode, foreground);
      begin
        Standard.Skia.Canvas.draw_image_rect
          (self.canvases(self.draw_idx),
           to_image(handle),
           x,
           y,
           x + w,
           y + h,
           Standard.Skia.Canvas.Linear,
           Standard.Skia.Canvas.Linear,
           self.paint);
      exception
        when others =>
          Standard.Skia.Paint.set_color_filter
            (self.paint, Standard.Skia.Color_Filter.NULL_HANDLE);
          raise;
      end;
      Standard.Skia.Paint.set_color_filter
        (self.paint, Standard.Skia.Color_Filter.NULL_HANDLE);
    end if;
  end draw_image;

  overriding procedure draw_svg
    (self   : in out Object;
     handle : System.Address;
     x : Float;
     y : Float;
     w : Float;
     h : Float;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     foreground : Guiyom.Color_RGBA)
  is
    function to_svg is new Ada.Unchecked_Conversion
      (System.Address, Standard.Skia.SVGDOM.Handle);
    svg_dom : constant Standard.Skia.SVGDOM.Handle := to_svg(handle);
    canvas  : constant Standard.Skia.Canvas.Handle
            := self.canvases(self.draw_idx);
    orig_w : Float;
    orig_h : Float;
    layer_saved : Boolean := False;
    prior_save_count : Integer := 0;
  begin
    if handle /= System.NULL_ADDRESS then
      Standard.Skia.SVGDOM.Get_Container_Size (svg_dom, orig_w, orig_h);
      configure_image_color (self, color_mode, foreground);
      begin
        if color_mode = Guiyom.Render_Resources.Theme_Foreground then
          prior_save_count := Standard.Skia.Canvas.save_layer
            (canvas, x, y, x + w, y + h, self.paint);
          layer_saved := True;
        else
          prior_save_count := Standard.Skia.Canvas.save (canvas);
          layer_saved := True;
        end if;
        Standard.Skia.Canvas.translate (canvas, x, y);
        if orig_w > 0.0 and orig_h > 0.0 then
          Standard.Skia.Canvas.scale (canvas, w / orig_w, h / orig_h);
        end if;
        Standard.Skia.SVGDOM.Render (svg_dom, canvas);
        Standard.Skia.Canvas.restore_to_count (canvas, prior_save_count);
        layer_saved := False;
      exception
        when others =>
          if layer_saved then
            Standard.Skia.Canvas.restore_to_count (canvas, prior_save_count);
          end if;
          Standard.Skia.Paint.set_color_filter
            (self.paint, Standard.Skia.Color_Filter.NULL_HANDLE);
          raise;
      end;
      Standard.Skia.Paint.set_color_filter
        (self.paint, Standard.Skia.Color_Filter.NULL_HANDLE);
    end if;
  end draw_svg;

  overriding function get_width (self : Object) return Integer is
  begin
    return self.w;
  end get_width;

  overriding function get_height (self : Object) return Integer is
  begin
    return self.h;
  end get_height;

  overriding function get_buffer_width
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer is
  begin
    return self.allocated_w(idx);
  end get_buffer_width;

  overriding function get_buffer_height
    (self : Object;
     idx  : Guiyom.Frame_Index) return Integer is
  begin
    return self.allocated_h(idx);
  end get_buffer_height;

  overriding function get_pixels
    (self : in out Object;
     idx  : Guiyom.Frame_Index) return System.Address is
  begin
    return Standard.Skia.Pixmap.get_addr (self.pixmaps(idx));
  end get_pixels;

  overriding procedure finalize (self : in out Object) is
  begin
    for i in Guiyom.Frame_Index loop
      if self.pixmaps(i) /= Standard.Skia.Pixmap.Null_Handle then
        Standard.Skia.Pixmap.Destroy (self.pixmaps(i));
      end if;

      if self.surfaces(i) /= Standard.Skia.Surface.Null_Handle then
        Standard.Skia.Surface.Unref (self.surfaces(i));
      end if;
    end loop;

    if self.paint /= Standard.Skia.Paint.Null_Handle then
      Standard.Skia.Paint.Destroy (self.paint);
      self.paint := Standard.Skia.Paint.Null_Handle;
    end if;
  end finalize;

end Guiyom.Renderer.Skia;
