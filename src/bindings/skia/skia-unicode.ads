-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with System;

package Skia.Unicode is
  type Handle is new System.Address;
  NULL_HANDLE : constant Handle := Handle(System.NULL_ADDRESS);

  -- SkUnicodes::ICU::Make: returns an owned reference, or null.
  function make_icu return Handle;
  -- Releases one reference; null is accepted.
  procedure unref (self : Handle)
  with import, convention => c, external_name => "skiada_unicode_unref";
end Skia.Unicode;
