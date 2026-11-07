-- ============================================================================
-- skia-png_encoder.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Png_Encoder is

  use type Interfaces.C.int;

  function c_create_options (result : access Options)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "skiada_pngencoder_options_create";

  procedure c_destroy_options (self : Options)
  with Import, Convention => C,
       External_Name => "skiada_pngencoder_options_destroy";

  function create_options return Options is
    result : aliased Options := NULL_OPTIONS;
    status : constant Interfaces.C.int := c_create_options (result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "PNG Options allocation failed";
      when others => raise Program_Error with "PNG Options creation failed";
    end case;
  end create_options;

  procedure destroy_options (self : in out Options) is
  begin
    c_destroy_options (self);
    self := NULL_OPTIONS;
  end destroy_options;

  function c_encode
    (stream  : Skia.Stream.WStream;
     pixmap  : Skia.Pixmap.Handle;
     config  : Options;
     encoded : access Interfaces.C.int)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "skiada_pngencoder_encode";

  function encode
    (stream : Skia.Stream.WStream;
     pixmap : Skia.Pixmap.Handle;
     config : Options)
  return Boolean
  is
    encoded : aliased Interfaces.C.int := 0;
    status : Interfaces.C.int;
  begin
    status := c_encode (stream, pixmap, config, encoded'Access);
    case status is
      when 0 => return encoded /= 0;
      when 1 => raise Storage_Error with "PNG encoding allocation failed";
      when others => raise Program_Error with "PNG encoding failed";
    end case;
  end encode;

end Skia.Png_Encoder;
