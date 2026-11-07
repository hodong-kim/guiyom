-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Interfaces.C;

package body Skia.Image_Info is
  function c_make_n32_premul
    (width  : Interfaces.C.int;
     height : Interfaces.C.int;
     result : access Handle)
  return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "skiada_image_info_make_n32_premul";

  procedure c_destroy (self : Handle)
  with Import, Convention => C,
       External_Name => "skiada_image_info_destroy";

  function make_n32_premul
    (width  : Integer;
     height : Integer)
  return Handle
  is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_make_n32_premul
      (Interfaces.C.int(width), Interfaces.C.int(height), result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkImageInfo allocation failed";
      when others => raise Program_Error with "SkImageInfo creation failed";
    end case;
  end make_n32_premul;

  procedure destroy (self : in out Handle) is
  begin
    c_destroy (self);
    self := NULL_HANDLE;
  end destroy;
end Skia.Image_Info;
