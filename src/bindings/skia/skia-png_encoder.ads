-- ============================================================================
-- skia-png_encoder.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with System;
with Skia.Pixmap;
with Skia.Stream;

package Skia.Png_Encoder is

  type Options is private;
  NULL_OPTIONS : constant Options;

  -- Owns an opaque, default-constructed public SkPngEncoder::Options value.
  function create_options return Options;
  procedure destroy_options (self : in out Options);

  -- SkPngEncoder::Encode(SkWStream*, const SkPixmap&, const Options&).
  -- Borrows live nonnull inputs. WStream is the concrete SkFILEWStream above.
  -- False is native failure and may leave partial output, not an exception.
  function encode
    (stream : Skia.Stream.WStream;
     pixmap : Skia.Pixmap.Handle;
     config : Options)
  return Boolean;

private
  type Options is new System.Address;
  NULL_OPTIONS : constant Options := Options(System.Null_Address);
end Skia.Png_Encoder;
