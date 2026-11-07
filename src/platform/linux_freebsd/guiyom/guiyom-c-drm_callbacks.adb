-- ============================================================================
-- guiyom-c-drm_callbacks.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.DRM;

package body Guiyom.C.DRM_Callbacks is

  procedure on_mouse_motion
    (context   : System.Address;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64) is
  begin
    Guiyom.Display.DRM.handle_native_mouse_motion
      (context, x, y, timestamp);
  end on_mouse_motion;

  procedure on_mouse_button
    (context         : System.Address;
     pressed         : Interfaces.C.int;
     button          : Interfaces.C.int;
     x               : Interfaces.C.int;
     y               : Interfaces.C.int;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_64) is
  begin
    Guiyom.Display.DRM.handle_native_mouse_button
      (context, pressed, button, x, y, standard_known, standard_active,
       model_known, model_active, timestamp);
  end on_mouse_button;

  procedure on_mouse_wheel
    (context   : System.Address;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64) is
  begin
    Guiyom.Display.DRM.handle_native_mouse_wheel
      (context, delta_x, delta_y, x, y, timestamp);
  end on_mouse_wheel;

  procedure on_key
    (context         : System.Address;
     pressed         : Interfaces.C.int;
     code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_64) is
  begin
    Guiyom.Display.DRM.handle_native_key
      (context, pressed, code, keyval, standard_known, standard_active,
       model_known, model_active, timestamp);
  end on_key;

  function on_raster_reserve_available
    (context        : System.Address;
     buffer_index   : Interfaces.C.int;
     minimum_amount : Interfaces.Unsigned_64) return Interfaces.C.int is
  begin
    return Guiyom.Display.DRM.handle_native_raster_reserve_available
      (context, buffer_index, minimum_amount);
  end on_raster_reserve_available;

  function on_raster_commit_exact
    (context      : System.Address;
     buffer_index : Interfaces.C.int;
     exact_amount : Interfaces.Unsigned_64) return Interfaces.C.int is
  begin
    return Guiyom.Display.DRM.handle_native_raster_commit_exact
      (context, buffer_index, exact_amount);
  end on_raster_commit_exact;

end Guiyom.C.DRM_Callbacks;
