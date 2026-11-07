-- ============================================================================
-- skia-stream.adb
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- ============================================================================
with Interfaces.C;

package body Skia.Stream is

  use Interfaces.C;

  function c_create
    (path : char_array; result : access WStream) return int
  with import,
       convention => c,
       external_name => "skiada_filewstream_create";

  function c_is_valid (stream : System.Address) return int
  with import,
       convention => c,
       external_name => "skiada_filewstream_is_valid";

  procedure c_destroy (stream : System.Address)
  with import,
       convention => c,
       external_name => "skiada_filewstream_destroy";

  function c_create_read
    (path : char_array; result : access RStream) return int
  with import,
       convention => c,
       external_name => "skiada_filestream_create";

  function c_is_valid_read (stream : System.Address) return int
  with import,
       convention => c,
       external_name => "skiada_filestream_is_valid";

  procedure c_destroy_read (stream : System.Address)
  with import,
       convention => c,
       external_name => "skiada_filestream_destroy";

  function create_file (path : String) return WStream
  is
    c_path : constant char_array := to_c (path);
    result : aliased WStream := NULL_STREAM;
    status : constant int := c_create (c_path, result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkFILEWStream allocation failed";
      when others => raise Program_Error with "SkFILEWStream creation failed";
    end case;
  end create_file;

  function is_valid (self : WStream) return Boolean is
  begin
    if self = NULL_STREAM then
      raise Program_Error with "SkFILEWStream::isValid requires a live stream";
    end if;

    return c_is_valid (System.Address(self)) /= 0;
  end is_valid;

  procedure destroy (self : in out WStream) is
  begin
    if self /= NULL_STREAM then
      c_destroy (System.Address(self));
      self := NULL_STREAM;
    end if;
  end destroy;

  function create_file_read (path : String) return RStream
  is
    c_path : constant char_array := to_c (path);
    result : aliased RStream := NULL_RSTREAM;
    status : constant int := c_create_read (c_path, result'Access);
  begin
    case status is
      when 0 => return result;
      when 1 => raise Storage_Error with "SkFILEStream allocation failed";
      when others => raise Program_Error with "SkFILEStream creation failed";
    end case;
  end create_file_read;

  function is_valid (self : RStream) return Boolean is
  begin
    if self = NULL_RSTREAM then
      raise Program_Error with "SkFILEStream::isValid requires a live stream";
    end if;

    return c_is_valid_read (System.Address(self)) /= 0;
  end is_valid;

  procedure destroy (self : in out RStream) is
  begin
    if self /= NULL_RSTREAM then
      c_destroy_read (System.Address(self));
      self := NULL_RSTREAM;
    end if;
  end destroy;

end Skia.Stream;
