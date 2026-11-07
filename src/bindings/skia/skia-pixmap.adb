-- ============================================================================
-- skia-pixmap.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package body Skia.Pixmap is

  function c_create (result : access Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_pixmap_create";

  procedure c_reset (self : Handle)
  with Import, Convention => C, External_Name => "skiada_pixmap_reset";

  procedure c_destroy (self : Handle)
  with import, convention => c, external_name => "skiada_pixmap_destroy";

  function c_get_addr (self : Handle) return System.Address
  with import, convention => c, external_name => "skiada_pixmap_get_addr";

  function c_get_row_bytes (self : Handle) return Interfaces.C.size_t
  with import,
       convention => c,
       external_name => "skiada_pixmap_get_row_bytes";

  function c_get_width (self : Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_pixmap_get_width";

  function c_get_height (self : Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_pixmap_get_height";

  function create return Handle is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_create (result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkPixmap allocation failed";
      when others => raise Program_Error with "SkPixmap creation failed";
    end case;
  end create;

  procedure reset (self : Handle) is
  begin
    c_reset (self);
  end reset;

  procedure destroy (self : in out Handle) is
  begin
    if self /= NULL_HANDLE then
      c_destroy (self);
      self := NULL_HANDLE;
    end if;
  end destroy;

  function get_addr (self : Handle) return System.Address is
  begin
    return c_get_addr (self);
  end get_addr;

  function get_row_bytes (self : Handle) return Interfaces.C.size_t is
  begin
    return c_get_row_bytes (self);
  end get_row_bytes;

  function get_width (self : Handle) return Integer is
  begin
    return Integer(c_get_width (self));
  end get_width;

  function get_height (self : Handle) return Integer is
  begin
    return Integer(c_get_height (self));
  end get_height;

end Skia.Pixmap;
