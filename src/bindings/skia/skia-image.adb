-- ============================================================================
-- skia-image.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Image is

  function c_make
    (data : Skia.Data.Handle;
     has_alpha, alpha : Interfaces.C.int;
     result : access Handle)
  return Interfaces.C.int
  with import,
       convention => c,
       external_name => "skiada_image_deferred_from_encoded_data";

  procedure c_unref (self : Handle)
  with import, convention => c, external_name => "skiada_image_unref";

  function c_width (self : Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_image_get_width";

  function c_height (self : Handle) return Interfaces.C.int
  with import, convention => c, external_name => "skiada_image_get_height";

  function c_unique (self : Handle) return Interfaces.C.int
  with Import, Convention => C, External_Name => "skiada_image_unique";

  function unique (self : Handle) return Boolean is
    use type Interfaces.C.int;
  begin
    return c_unique (self) /= 0;
  end unique;

  function deferred_from_encoded_data
    (data       : Skia.Data.Handle;
     alpha_type : Optional_Alpha_Type)
  return Handle
  is
    result : aliased Handle := NULL_HANDLE;
    status : constant Interfaces.C.int := c_make
      (data, Boolean'Pos (alpha_type.has_value),
       (if alpha_type.has_value
        then Skia.Image.Alpha_Type'Pos (alpha_type.value) else 0),
       result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "Deferred image allocation failed";
      when others => raise Program_Error with "Deferred image creation failed";
    end case;
  end deferred_from_encoded_data;

  procedure unref (self : Handle) is
  begin
    if self /= NULL_HANDLE then
      c_unref (self);
    end if;
  end unref;

  function get_width (self : Handle) return Integer is
    (Integer(c_width (self)));

  function get_height (self : Handle) return Integer is
    (Integer(c_height (self)));

end Skia.Image;
