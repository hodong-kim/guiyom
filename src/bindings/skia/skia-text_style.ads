-- ============================================================================
-- skia-text_style.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with System;

package Skia.Text_Style is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- Creates a uniquely owned native value; destroy consumes it.
  function create return Handle;
  procedure destroy (self : Handle);

  procedure set_font_size
    (self : Handle;
     size : Float);

  procedure set_font_families
    (self     : Handle;
     families : Skia.String_View_Array);

  procedure set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int);

  procedure set_color
    (self  : Handle;
     color : Skia.Color);

  type Decoration is mod 2 ** 3;
  NO_DECORATION : constant Decoration := 0;
  UNDERLINE     : constant Decoration := 1;
  OVERLINE      : constant Decoration := 2;
  LINE_THROUGH  : constant Decoration := 4;

  procedure set_decoration
    (self  : Handle;
     value : Decoration);

private

  function c_create (result : access Handle) return Interfaces.C.int;
  pragma import (c, c_create, "skiada_text_style_create");
  pragma import (c, destroy, "skiada_text_style_destroy");

  procedure c_set_font_size
    (self : Handle;
     size : Interfaces.C.C_float);
  pragma import (c, c_set_font_size, "skiada_text_style_set_font_size");

  function c_set_font_families
    (self   : Handle;
     values : System.Address;
     count  : Interfaces.C.size_t) return Interfaces.C.int;
  pragma import
    (c, c_set_font_families, "skiada_text_style_set_font_families");

  procedure c_set_font_style
    (self   : Handle;
     weight : Interfaces.C.int;
     width  : Interfaces.C.int;
     slant  : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_text_style_set_font_style";

  procedure c_set_color
    (self  : Handle;
     color : Skia.Color)
  with import,
       convention => c,
       external_name => "skiada_text_style_set_color";

  procedure c_set_decoration
    (self  : Handle;
     value : Interfaces.C.int)
  with import,
       convention => c,
       external_name => "skiada_text_style_set_decoration";

end Skia.Text_Style;
