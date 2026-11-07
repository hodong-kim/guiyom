-- ============================================================================
-- skia-svgdom.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.SVGDOM is

  function c_make
    (stream : Skia.Stream.RStream; result : access Handle)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_svgdom_make_from_stream";

  procedure c_unref (self : Handle)
  with import, convention => c, external_name => "skiada_svgdom_unref";

  procedure c_set_size
    (self   : Handle;
     width  : Interfaces.C.C_float;
     height : Interfaces.C.C_float)
  with import,
       convention => c,
       external_name => "skiada_svgdom_set_container_size";

  procedure c_get_size
    (self   : Handle;
     width  : access Interfaces.C.C_float;
     height : access Interfaces.C.C_float)
  with import,
       convention => c,
       external_name => "skiada_svgdom_get_container_size";

  function c_render
    (self   : Handle;
     canvas : Skia.Canvas.Handle)
  return Interfaces.C.int
  with import, convention => c, external_name => "skiada_svgdom_render";

  function make_from_stream (stream : Skia.Stream.RStream) return Handle is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_make (stream, result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkSVGDOM allocation failed";
      when others => raise Program_Error with "SkSVGDOM parsing failed";
    end case;
  end make_from_stream;

  function c_unique (self : Handle) return Interfaces.C.int
  with Import, Convention => C, External_Name => "skiada_svgdom_unique";

  function unique (self : Handle) return Boolean is
    use type Interfaces.C.int;
  begin
    return c_unique (self) /= 0;
  end unique;

  procedure unref (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
    end if;
  end unref;

  procedure set_container_size
    (self   : Handle;
     width  : Float;
     height : Float) is
  begin
    c_set_size
      (self, Interfaces.C.C_float(width), Interfaces.C.C_float(height));
  end set_container_size;

  procedure get_container_size
    (self   : Handle;
     width  : out Float;
     height : out Float)
  is
    c_width  : aliased Interfaces.C.C_float;
    c_height : aliased Interfaces.C.C_float;
  begin
    c_get_size (self, c_width'access, c_height'access);
    width  := Float(c_width);
    height := Float(c_height);
  end get_container_size;

  procedure render
    (self   : Handle;
     canvas : Skia.Canvas.Handle)
  is
    status : constant Interfaces.C.int := c_render (self, canvas);
  begin
    case status is
      when 0 => null;
      when 1 => raise Storage_Error with "SkSVGDOM render allocation failed";
      when others => raise Program_Error with "SkSVGDOM render failed";
    end case;
  end render;

end Skia.SVGDOM;
