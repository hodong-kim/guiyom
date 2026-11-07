-- ============================================================================
-- skia-strut_style.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with System;

package Skia.Strut_Style is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- Creates a uniquely owned native value; destroy consumes it.
  function create return Handle;
  procedure destroy (self : Handle);

  procedure set_font_families
    (self     : Handle;
     families : Skia.String_View_Array);

  procedure set_font_size
    (self : Handle;
     size : Float);

  procedure set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int);

  procedure set_strut_enabled
    (self    : Handle;
     enabled : Boolean);

  procedure set_force_strut_height
    (self  : Handle;
     force : Boolean);

end Skia.Strut_Style;
