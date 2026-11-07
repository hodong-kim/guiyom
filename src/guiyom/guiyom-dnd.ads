-- ============================================================================
-- guiyom-dnd.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.DnD is
  pragma preelaborate;

  -- DND-01 deliberately supports one bounded internal format only.  A broader
  -- format/MIME surface is admitted only when a concrete consumer requires it.
  MAX_INLINE_UTF8_BYTES : constant Positive := 256;

  type Offer is private;

  EMPTY_OFFER : constant Offer;

  function make_text_offer (text : String) return Offer;

  function is_present (value : Offer) return Boolean;
  function is_valid (value : Offer) return Boolean;
  function text (value : Offer) return String;

  type Terminal_Result is (Cancelled, Rejected, Dropped);

private
  subtype Inline_Length is Natural range 0 .. MAX_INLINE_UTF8_BYTES;
  subtype Inline_Buffer is String (1 .. MAX_INLINE_UTF8_BYTES);

  type Offer is record
    present : Boolean := False;
    length  : Inline_Length := 0;
    data    : Inline_Buffer := [others => Character'Val (0)];
  end record;

  EMPTY_OFFER : constant Offer :=
    (present => False,
     length  => 0,
     data    => [others => Character'Val (0)]);
end Guiyom.DnD;
