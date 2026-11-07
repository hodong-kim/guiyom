-- ============================================================================
-- guiyom-c-drm_callbacks.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Interfaces.C;
with System;

package Guiyom.C.DRM_Callbacks is

  procedure on_mouse_motion
    (context   : System.Address;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_on_mouse_motion";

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
     timestamp       : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_on_mouse_button";

  procedure on_mouse_wheel
    (context   : System.Address;
     delta_x   : Interfaces.C.int;
     delta_y   : Interfaces.C.int;
     x         : Interfaces.C.int;
     y         : Interfaces.C.int;
     timestamp : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_on_mouse_wheel";

  procedure on_key
    (context         : System.Address;
     pressed         : Interfaces.C.int;
     code            : Interfaces.C.int;
     keyval          : Interfaces.Unsigned_32;
     standard_known  : Interfaces.Unsigned_32;
     standard_active : Interfaces.Unsigned_32;
     model_known     : Interfaces.Unsigned_64;
     model_active    : Interfaces.Unsigned_64;
     timestamp       : Interfaces.Unsigned_64)
  with export, convention => c,
       external_name => "guiyom_on_key";


  function on_raster_reserve_available
    (context        : System.Address;
     buffer_index   : Interfaces.C.int;
     minimum_amount : Interfaces.Unsigned_64) return Interfaces.C.int
  with export, convention => c,
       external_name => "guiyom_on_drm_raster_reserve_available";

  function on_raster_commit_exact
    (context      : System.Address;
     buffer_index : Interfaces.C.int;
     exact_amount : Interfaces.Unsigned_64) return Interfaces.C.int
  with export, convention => c,
       external_name => "guiyom_on_drm_raster_commit_exact";

end Guiyom.C.DRM_Callbacks;
