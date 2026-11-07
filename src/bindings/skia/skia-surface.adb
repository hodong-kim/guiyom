-- ============================================================================
-- skia-surface.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================

package body Skia.Surface is

  use type Interfaces.C.int;

  function c_raster
    (info          : Skia.Image_Info.Handle;
     row_bytes     : Interfaces.C.size_t;
     surface_props : System.Address;
     result        : access Handle)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "skiada_surface_raster";

  procedure c_unref (self : Handle)
  with import, convention => c, external_name => "skiada_surface_unref";

  function c_get_canvas
    (self : Handle; result : access System.Address) return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_surface_get_canvas";

  function c_peek_pixels
    (surface : Handle;
     pixmap  : Skia.Pixmap.Handle;
     observed : access Interfaces.C.int)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_surface_peek_pixels";

  function raster
    (info          : Skia.Image_Info.Handle;
     row_bytes     : Interfaces.C.size_t;
     surface_props : System.Address)
  return Handle
  is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int :=
      c_raster (info, row_bytes, surface_props, result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkSurfaces::Raster allocation failed";
      when others => raise Program_Error with "SkSurfaces::Raster failed";
    end case;
  end raster;

  procedure unref (self : in out Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
      self := NULL_HANDLE;
    end if;
  end unref;

  function get_canvas (self : Handle) return Skia.Canvas.Handle
  is
    address : aliased System.Address := System.Null_Address;
    status : constant Interfaces.C.int :=
      c_get_canvas (self, address'Access);
  begin
    case status is
      when 0 => return Skia.Canvas.from_address (address);
      when 1 => raise Storage_Error with "SkSurface::getCanvas allocation";
      when others => raise Program_Error with "SkSurface::getCanvas failed";
    end case;
  end get_canvas;

  function peek_pixels
    (self   : Handle;
     pixmap : Skia.Pixmap.Handle)
  return Boolean
  is
    observed : aliased Interfaces.C.int := 0;
    status : constant Interfaces.C.int :=
      c_peek_pixels (self, pixmap, observed'Access);
  begin
    case status is
      when 0 => return observed /= 0;
      when 1 => raise Storage_Error with "SkSurface::peekPixels allocation";
      when others => raise Program_Error with "SkSurface::peekPixels failed";
    end case;
  end peek_pixels;

end Skia.Surface;
