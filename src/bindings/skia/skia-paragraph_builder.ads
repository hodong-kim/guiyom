-- ============================================================================
-- skia-paragraph_builder.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with System;
with Skia.Font_Collection;
with Skia.Paragraph;
with Skia.Paragraph_Style;
with Skia.Unicode;

package Skia.Paragraph_Builder is

  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- Returns a uniquely owned builder or null. Copies style and retains
  -- borrowed collection/Unicode references. Caller releases its own refs.
  function make
    (style           : Skia.Paragraph_Style.Handle;
     font_collection : Skia.Font_Collection.Handle;
     unicode         : Skia.Unicode.Handle)
  return Handle;

  procedure destroy (self : Handle);

  -- Adds borrowed UTF-8 bytes synchronously without allocating an Ada copy.
  procedure add_text
    (self : Handle;
     text : String);

  -- Transfers a uniquely owned paragraph, independent of builder lifetime.
  function build (self : Handle) return Skia.Paragraph.Handle;

private

  function c_make
    (style           : Skia.Paragraph_Style.Handle;
     font_collection : Skia.Font_Collection.Handle;
     unicode         : Skia.Unicode.Handle;
     result          : access Handle) return Interfaces.C.int;
  pragma import (c, c_make, "skiada_paragraph_builder_make");
  pragma import (c, destroy, "skiada_paragraph_builder_destroy");
  function c_build
    (self   : Handle;
     result : access Skia.Paragraph.Handle) return Interfaces.C.int;
  pragma import (c, c_build, "skiada_paragraph_builder_build");

  function c_add_text
    (self : Handle;
     text : System.Address;
     len  : Interfaces.C.size_t) return Interfaces.C.int;
  pragma import (c, c_add_text, "skiada_paragraph_builder_add_text");

end Skia.Paragraph_Builder;
