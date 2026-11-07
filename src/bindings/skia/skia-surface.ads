-- ============================================================================
-- skia-surface.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;
with Skia.Image_Info;
with Skia.Canvas;
with Skia.Pixmap;
with System;

package Skia.Surface is

  type Handle is private;
  NULL_HANDLE : constant Handle;

  -- SkSurfaces::Raster(info, rowBytes, surfaceProps). Borrows info/props;
  -- returns one owned reference, or null for invalid info/allocation failure.
  -- surface_props is a borrowed SkSurfaceProps pointer, or Null_Address.
  function raster
    (info          : Skia.Image_Info.Handle;
     row_bytes     : Interfaces.C.size_t;
     surface_props : System.Address)
  return Handle;

  -- Consumes one reference and clears this cell; null is accepted.
  procedure unref (self : in out Handle);
  -- Borrows a Canvas owned by the live nonnull Surface.
  function get_canvas (self : Handle) return Skia.Canvas.Handle;

  -- Borrows pixels until any subsequent Surface change or destruction.
  -- NULL_HANDLE pixmap queries availability only. False leaves a supplied
  -- caller-owned descriptor unchanged.
  function peek_pixels
    (self   : Handle;
     pixmap : Skia.Pixmap.Handle)
  return Boolean;

private

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

end Skia.Surface;
