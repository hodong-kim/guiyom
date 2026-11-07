-- ============================================================================
-- skia-paragraph_style.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with System;
with Skia.Text_Style;
with Skia.Strut_Style;

package Skia.Paragraph_Style is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- Uniquely owned value; setters copy the supplied borrowed value.
  function create return Handle;
  procedure destroy (self : Handle);

  procedure set_text_style
    (self       : Handle;
     text_style : Skia.Text_Style.Handle);

  procedure set_strut_style
    (self        : Handle;
     strut_style : Skia.Strut_Style.Handle);

private

  function c_create (result : access Handle) return Interfaces.C.int;
  pragma import (c, c_create, "skiada_paragraph_style_create");
  pragma import (c, destroy, "skiada_paragraph_style_destroy");
  function c_set_text_style
    (self       : Handle;
     text_style : Skia.Text_Style.Handle) return Interfaces.C.int;
  pragma import
    (c, c_set_text_style, "skiada_paragraph_style_set_text_style");
  function c_set_strut_style
    (self        : Handle;
     strut_style : Skia.Strut_Style.Handle) return Interfaces.C.int;
  pragma import
    (c, c_set_strut_style, "skiada_paragraph_style_set_strut_style");

end Skia.Paragraph_Style;
