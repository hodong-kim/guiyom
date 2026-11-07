-- ============================================================================
-- skia-color_filter.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Color_Filter is

  function c_blend
    (color  : Skia.Color;
     mode   : Interfaces.C.int;
     result : access Handle)
  return Interfaces.C.int
  with import, convention => c,
       external_name => "skiada_color_filter_blend";

  procedure c_unref (self : Handle)
  with import, convention => c,
       external_name => "skiada_color_filter_unref";

  function blend
    (color : Skia.Color;
     mode  : Skia.Blend_Mode)
  return Handle
  is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int :=
      c_blend (color, Interfaces.C.int(Skia.Blend_Mode'Pos (mode)),
               result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 =>
        raise Storage_Error with "SkColorFilters::Blend allocation failed";
      when others => raise Program_Error with "SkColorFilters::Blend failed";
    end case;
  end blend;

  procedure unref (self : in out Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
      self := NULL_HANDLE;
    end if;
  end unref;

end Skia.Color_Filter;
