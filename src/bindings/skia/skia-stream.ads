-- ============================================================================
-- skia-stream.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with System;

package Skia.Stream is

  -- Owned concrete SkFILEWStream/SkFILEStream objects, not arbitrary
  -- SkWStream/SkStream base addresses. Native consumers perform the base cast.
  -- Constructor paths end at the first NUL; no path storage is retained.
  -- Open failure leaves a live object whose is_valid result is False.
  -- is_valid requires a nonnull object; destroy accepts/clears null.
  type WStream is private;
  NULL_STREAM : constant WStream;

  type RStream is private;
  NULL_RSTREAM : constant RStream;

  -- SkFILEWStream(path) creates/truncates the file.
  function create_file (path : String) return WStream;
  function is_valid (self : WStream) return Boolean;
  procedure destroy (self : in out WStream);

  function create_file_read (path : String) return RStream;
  function is_valid (self : RStream) return Boolean;
  procedure destroy (self : in out RStream);

private

  type WStream is new System.Address;
  NULL_STREAM : constant WStream := WStream(System.NULL_ADDRESS);

  type RStream is new System.Address;
  NULL_RSTREAM : constant RStream := RStream(System.NULL_ADDRESS);

end Skia.Stream;
