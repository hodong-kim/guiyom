-- ============================================================================
-- skia-image.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Skia.Data;
with System;

package Skia.Image is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  type Alpha_Type is (Unknown, Opaque, Premul, Unpremul);
  for Alpha_Type use (Unknown => 0, Opaque => 1, Premul => 2, Unpremul => 3);
  type Optional_Alpha_Type (has_value : Boolean := False) is record
    case has_value is
      when True => value : Alpha_Type;
      when False => null;
    end case;
  end record;

  -- SkImages::DeferredFromEncodedData; owns one result reference or null.
  -- Retains borrowed data for deferred decoding; null data returns null.
  -- No alpha value means native format selection; Opaque is native rejection.
  function deferred_from_encoded_data
    (data       : Skia.Data.Handle;
     alpha_type : Optional_Alpha_Type)
  return Handle;
  -- Public SkRefCntBase::unique; requires a live nonnull image.
  function unique (self : Handle) return Boolean;
  -- Consumes one reference; null accepted. The caller's cell is not cleared.
  procedure unref (self : Handle);
  function get_width (self : Handle) return Integer;
  function get_height (self : Handle) return Integer;

end Skia.Image;
