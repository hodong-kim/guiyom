-- ============================================================================
-- skia-canvas.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
--
-- Provides an interface for dispatching drawing commands to a Skia surface.
-- Instances remain valid for the lifetime of the associated surface,
-- requiring no explicit destruction.
-- ============================================================================
with System;
with Skia.Paint;
with Skia.Image;

package Skia.Canvas is

  type Handle is private;
  NULL_HANDLE : constant Handle;

  type Filter_Mode is (Nearest, Linear) with convention => c;
  type Mipmap_Mode is (None, Nearest, Linear) with convention => c;

  type Clip_Op is (Difference, Intersect);
  for Clip_Op use (Difference => 0, Intersect => 1);

  function from_address (addr : System.Address) return Handle;

  procedure clear
    (self  : Handle;
     color : Skia.Color);

  -- Public SkCanvas stack counts are returned unchanged for restore_to_count.
  function save (self : Handle) return Integer;
  -- The public reference-bounds overload; bounds is a hint, not a clip.
  -- Paint may be NULL_HANDLE. The Canvas borrows it for this call.
  function save_layer
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     paint : Skia.Paint.Handle)
  return Integer;
  procedure restore (self : Handle);
  function get_save_count (self : Handle) return Integer;
  procedure restore_to_count
    (self  : Handle;
     count : Integer);

  procedure scale
    (self : Handle;
     sx   : Float;
     sy   : Float);
  procedure translate
    (self : Handle;
     dx   : Float;
     dy   : Float);

  -- SkCanvas::clipRect: both operation and edge antialiasing are explicit.
  procedure clip_rect
    (self      : Handle;
     l         : Float;
     t         : Float;
     r         : Float;
     b         : Float;
     operation : Clip_Op;
     antialias : Boolean);

  procedure draw_rect
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     paint : Skia.Paint.Handle);

  procedure draw_image_rect
    (self   : Handle;
     image  : Skia.Image.Handle;
     l      : Float;
     t      : Float;
     r      : Float;
     b      : Float;
     filter : Filter_Mode;
     mipmap : Mipmap_Mode;
     paint  : Skia.Paint.Handle);

  procedure draw_rect
    (self  : Handle;
     rect  : Skia.Rect;
     paint : Skia.Paint.Handle);

  procedure draw_round_rect
    (self  : Handle;
     l     : Float;
     t     : Float;
     r     : Float;
     b     : Float;
     rx    : Float;
     ry    : Float;
     paint : Skia.Paint.Handle);

  -- SkCanvas::drawLine: width and cap come from paint; style is ignored.
  procedure draw_line
    (self  : Handle;
     x1    : Float;
     y1    : Float;
     x2    : Float;
     y2    : Float;
     paint : Skia.Paint.Handle);


private

  use System;

  type Handle is new System.Address;

  NULL_HANDLE : constant Handle
              := Handle(System.NULL_ADDRESS);

end Skia.Canvas;
