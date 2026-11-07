-- ============================================================================
-- skia-svgdom.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Skia.Canvas;
with Skia.Stream;
with System;

package Skia.SVGDOM is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- SkSVGDOM::MakeFromStream borrows a live SkFILEStream for synchronous
  -- parsing. The owned result (or native null) never retains that stream.
  function make_from_stream (stream : Skia.Stream.RStream) return Handle;
  -- Public SkRefCntBase::unique; requires a live nonnull DOM.
  function unique (self : Handle) return Boolean;
  -- Consumes one reference; null accepted. The caller's cell is not cleared.
  procedure unref (self : Handle);

  procedure set_container_size
    (self   : Handle;
     width  : Float;
     height : Float);

  procedure get_container_size
    (self   : Handle;
     width  : out Float;
     height : out Float);

  procedure render
    (self   : Handle;
     canvas : Skia.Canvas.Handle);

end Skia.SVGDOM;
