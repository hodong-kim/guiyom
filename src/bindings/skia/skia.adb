-- ============================================================================
-- skia.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
package body Skia is

  function make_color
    (a : Interfaces.Unsigned_8;
     r : Interfaces.Unsigned_8;
     g : Interfaces.Unsigned_8;
     b : Interfaces.Unsigned_8)
  return Color
  is
    use Interfaces;
  begin
    return Color(Shift_Left(Unsigned_32(a), 24) or
                 Shift_Left(Unsigned_32(r), 16) or
                 Shift_Left(Unsigned_32(g), 8) or
                 Unsigned_32(b));
  end make_color;

end Skia;
