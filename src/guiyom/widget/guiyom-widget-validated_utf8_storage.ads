-- ============================================================================
-- guiyom-widget-validated_utf8_storage.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Ada.Strings.Unbounded;
with Clair.Unicode.UTF8;

package Guiyom.Widget.Validated_UTF8_Storage is

  subtype Offset_Mapping is Clair.Unicode.UTF8.Offset_Mapping;

  --  These operations are implementation-only storage adapters. Callers must
  --  establish well-formed UTF-8 at ingress through Clair.Unicode.UTF8. The
  --  helpers preserve byte/UTF-16 boundary semantics without materializing an
  --  Unbounded_String as a complete String on cursor/layout hot paths.

  function next_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural;

  function previous_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural;

  function exact_utf16_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural;

  function utf16_offset_to_byte_offsets
    (data         : Ada.Strings.Unbounded.Unbounded_String;
     utf16_offset : Natural)
  return Offset_Mapping;

  function scalar_utf16_width_at
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural;

  function previous_scalar_utf16_width
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural;

end Guiyom.Widget.Validated_UTF8_Storage;
