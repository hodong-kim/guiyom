-- ============================================================================
-- skia-canvas.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Canvas is

  use Interfaces.C;

  function c_clear
    (ptr   : Handle;
     color : Skia.Color) return int;
  pragma import (c, c_clear, "skiada_canvas_clear");

  function c_save (ptr : Handle) return int;
  pragma import (c, c_save, "skiada_canvas_save");

  function c_save_layer
    (ptr   : Handle;
     l     : C_float;
     t     : C_float;
     r     : C_float;
     b     : C_float;
     paint : Skia.Paint.Handle;
     count : access int)
  return int;
  pragma import (c, c_save_layer, "skiada_canvas_save_layer");

  function c_restore (ptr : Handle) return int;
  pragma import (c, c_restore, "skiada_canvas_restore");

  function c_get_save_count (ptr : Handle) return int;
  pragma import (c, c_get_save_count, "skiada_canvas_get_save_count");

  function c_restore_to_count
    (ptr   : Handle;
     count : int) return int;
  pragma import (c, c_restore_to_count, "skiada_canvas_restore_to_count");

  function c_scale
    (ptr : Handle;
     sx  : C_float;
     sy  : C_float) return int;
  pragma import (c, c_scale, "skiada_canvas_scale");

  function c_translate
    (ptr : Handle;
     dx  : C_float;
     dy  : C_float) return int;
  pragma import (c, c_translate, "skiada_canvas_translate");

  function c_clip_rect
    (ptr       : Handle;
     l         : C_float;
     t         : C_float;
     r         : C_float;
     b         : C_float;
     operation : int;
     antialias : int) return int;
  pragma import (c, c_clip_rect, "skiada_canvas_clip_rect");

  function c_draw_rect
    (ptr   : Handle;
     l     : C_float;
     t     : C_float;
     r     : C_float;
     b     : C_float;
     paint : Skia.Paint.Handle) return int;
  pragma import (c, c_draw_rect, "skiada_canvas_draw_rect");

  function c_draw_image_rect
    (ptr         : Handle;
     image       : Skia.Image.Handle;
     l           : C_float;
     t           : C_float;
     r           : C_float;
     b           : C_float;
     filter_mode : int;
     mipmap_mode : int;
     paint       : Skia.Paint.Handle) return int;
  pragma import (c, c_draw_image_rect, "skiada_canvas_draw_image_rect");

  function c_draw_round_rect
    (ptr   : Handle;
     l     : C_float;
     t     : C_float;
     r     : C_float;
     b     : C_float;
     rx    : C_float;
     ry    : C_float;
     paint : Skia.Paint.Handle) return int;
  pragma import (c, c_draw_round_rect, "skiada_canvas_draw_round_rect");

  function c_draw_line
    (ptr   : Handle;
     x1    : C_float;
     y1    : C_float;
     x2    : C_float;
     y2    : C_float;
     paint : Skia.Paint.Handle) return int;
  pragma import (c, c_draw_line, "skiada_canvas_draw_line");


  procedure check_status (status : int) is
  begin
    case status is
      when 0 => null;
      when 1 => raise Storage_Error with "SkCanvas allocation failed";
      when others => raise Program_Error with "SkCanvas operation failed";
    end case;
  end check_status;

  function from_address (addr : System.Address) return Handle is
  begin
    return Handle(addr);
  end from_address;

  procedure clear
    (self  : Handle;
     color : Skia.Color) is
  begin
    check_status (c_clear (self, color));
  end clear;

  function save (self : Handle) return Integer is
  begin
    return Integer(c_save (self));
  end save;

  function save_layer
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     paint : Skia.Paint.Handle)
  return Integer
  is
    count : aliased int := 0;
  begin
    check_status (c_save_layer
      (self, C_float(l), C_float(t), C_float(r), C_float(b), paint,
       count'Access));
    return Integer(count);
  end save_layer;

  procedure restore (self : Handle) is
  begin
    check_status (c_restore (self));
  end restore;

  function get_save_count (self : Handle) return Integer is
  begin
    return Integer(c_get_save_count (self));
  end get_save_count;

  procedure restore_to_count
    (self  : Handle;
     count : Integer) is
  begin
    check_status (c_restore_to_count (self, int(count)));
  end restore_to_count;

  procedure scale
    (self : Handle;
     sx   : Float;
     sy   : Float) is
  begin
    check_status (c_scale (self, C_float(sx), C_float(sy)));
  end scale;

  procedure translate
    (self : Handle;
     dx   : Float;
     dy   : Float) is
  begin
    check_status (c_translate (self, C_float(dx), C_float(dy)));
  end translate;

  procedure clip_rect
    (self      : Handle;
     l         : Float;
     t         : Float;
     r         : Float;
     b         : Float;
     operation : Clip_Op;
     antialias : Boolean) is
  begin
    check_status (c_clip_rect
      (self, C_float(l), C_float(t), C_float(r), C_float(b),
       int(Clip_Op'Pos (operation)), int(Boolean'Pos (antialias))));
  end clip_rect;

  procedure draw_rect
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     paint : Skia.Paint.Handle) is
  begin
    check_status (c_draw_rect
      (self, C_float(l), C_float(t), C_float(r), C_float(b), paint));
  end draw_rect;

  procedure draw_image_rect
    (self        : Handle;
     image       : Skia.Image.Handle;
     l           : Float;
     t           : Float;
     r           : Float;
     b           : Float;
     filter      : Filter_Mode;
     mipmap      : Mipmap_Mode;
     paint       : Skia.Paint.Handle) is
  begin
    check_status (c_draw_image_rect
      (self,
       image,
       C_float(l),
       C_float(t),
       C_float(r),
       C_float(b),
       int(Filter_Mode'pos (filter)),
       int(Mipmap_Mode'pos (mipmap)),
       paint));
  end draw_image_rect;

  procedure draw_rect
    (self  : Handle;
     rect  : Skia.Rect;
     paint : Skia.Paint.Handle) is
  begin
    check_status (c_draw_rect
      (self, rect.left, rect.top, rect.right, rect.bottom, paint));
  end draw_rect;

  procedure draw_round_rect
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     rx    : Float;
     ry    : Float;
     paint : Skia.Paint.Handle) is
  begin
    check_status (c_draw_round_rect
      (self, C_float(l), C_float(t), C_float(r), C_float(b), C_float(rx),
       C_float(ry), paint));
  end draw_round_rect;

  procedure draw_line
    (self  : Handle;
     x1    : Float;
     y1    : Float;
     x2    : Float;
     y2    : Float;
     paint : Skia.Paint.Handle)
  is
    status : constant int := c_draw_line
      (self, C_float(x1), C_float(y1), C_float(x2), C_float(y2), paint);
  begin
    case status is
      when 0 => null;
      when 1 => raise Storage_Error with "SkCanvas::drawLine allocation failed";
      when others => raise Program_Error with "SkCanvas::drawLine failed";
    end case;
  end draw_line;


end Skia.Canvas;
