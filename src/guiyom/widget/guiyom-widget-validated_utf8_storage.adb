-- ============================================================================
-- guiyom-widget-validated_utf8_storage.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Widget.Validated_UTF8_Storage is

  package UString renames Ada.Strings.Unbounded;

  function byte_value
    (data   : UString.Unbounded_String;
     offset : Natural)
  return Natural
  is
    data_length : constant Natural := UString.Length (data);
  begin
    if offset >= data_length then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: byte offset is out of range";
    end if;

    return Character'pos (UString.Element (data, Positive(offset + 1)));
  end byte_value;

  function is_continuation_byte (value : Natural) return Boolean is
  begin
    return value in 16#80# .. 16#BF#;
  end is_continuation_byte;

  function scalar_byte_count_at
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    first : Natural;
    count : Natural;
    total : constant Natural := UString.Length (data);
  begin
    if byte_offset >= total then
      return 0;
    end if;

    first := byte_value (data, byte_offset);
    count :=
      (if first <= 16#7F# then 1
       elsif first in 16#C2# .. 16#DF# then 2
       elsif first in 16#E0# .. 16#EF# then 3
       elsif first in 16#F0# .. 16#F4# then 4
       else 0);

    if count = 0 or else count > total - byte_offset then
      return 0;
    end if;

    for index in 1 .. count - 1 loop
      if not is_continuation_byte (byte_value (data, byte_offset + index)) then
        return 0;
      end if;
    end loop;

    return count;
  end scalar_byte_count_at;

  function next_offset
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    total      : constant Natural := UString.Length (data);
    byte_count : Natural;
  begin
    if byte_offset > total then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid next offset";
    elsif byte_offset = total then
      return byte_offset;
    end if;

    byte_count := scalar_byte_count_at (data, byte_offset);
    if byte_count = 0 then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid next offset";
    end if;

    return byte_offset + byte_count;
  end next_offset;

  function previous_offset
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    total              : constant Natural := UString.Length (data);
    candidate          : Natural;
    continuation_count : Natural range 0 .. 3 := 0;
    byte_count         : Natural;
  begin
    if byte_offset > total then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid previous offset";
    elsif byte_offset = 0 then
      return 0;
    end if;

    candidate := byte_offset - 1;
    while is_continuation_byte (byte_value (data, candidate)) loop
      if continuation_count = 3 or else candidate = 0 then
        raise Program_Error with
          "Guiyom.Widget.Validated_UTF8_Storage: invalid previous offset";
      end if;

      continuation_count := continuation_count + 1;
      candidate := candidate - 1;
    end loop;

    byte_count := scalar_byte_count_at (data, candidate);
    if byte_count = 0 or else byte_count /= byte_offset - candidate then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid previous offset";
    end if;

    return candidate;
  end previous_offset;

  function exact_utf16_offset
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    total          : constant Natural := UString.Length (data);
    byte_position  : Natural := 0;
    utf16_position : Natural := 0;
    byte_count     : Natural;
  begin
    if byte_offset > total then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid byte boundary";
    end if;

    while byte_position < total loop
      if byte_position = byte_offset then
        return utf16_position;
      end if;

      byte_count := scalar_byte_count_at (data, byte_position);
      if byte_count = 0 or else byte_offset < byte_position + byte_count then
        raise Program_Error with
          "Guiyom.Widget.Validated_UTF8_Storage: invalid byte boundary";
      end if;

      byte_position := byte_position + byte_count;
      utf16_position := utf16_position +
        (if byte_count = 4 then 2 else 1);
    end loop;

    if byte_position = byte_offset then
      return utf16_position;
    end if;

    raise Program_Error with
      "Guiyom.Widget.Validated_UTF8_Storage: invalid byte boundary";
  end exact_utf16_offset;

  function utf16_offset_to_byte_offsets
    (data         : UString.Unbounded_String;
     utf16_offset : Natural)
  return Offset_Mapping
  is
    total          : constant Natural := UString.Length (data);
    byte_position  : Natural := 0;
    utf16_position : Natural := 0;
    byte_count     : Natural;
    utf16_count    : Natural;
  begin
    while byte_position < total loop
      if utf16_position = utf16_offset then
        return (lower => byte_position, upper => byte_position);
      end if;

      byte_count := scalar_byte_count_at (data, byte_position);
      if byte_count = 0 then
        raise Program_Error with
          "Guiyom.Widget.Validated_UTF8_Storage: invalid UTF-16 offset";
      end if;

      utf16_count := (if byte_count = 4 then 2 else 1);
      if utf16_count = 2 and then utf16_offset = utf16_position + 1 then
        return
          (lower => byte_position,
           upper => byte_position + byte_count);
      end if;

      byte_position := byte_position + byte_count;
      utf16_position := utf16_position + utf16_count;
    end loop;

    if utf16_position = utf16_offset then
      return (lower => byte_position, upper => byte_position);
    end if;

    raise Program_Error with
      "Guiyom.Widget.Validated_UTF8_Storage: invalid UTF-16 offset";
  end utf16_offset_to_byte_offsets;

  function scalar_utf16_width_at
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    byte_count : constant Natural := scalar_byte_count_at (data, byte_offset);
  begin
    if byte_count = 0 then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid scalar boundary";
    end if;

    return (if byte_count = 4 then 2 else 1);
  end scalar_utf16_width_at;

  function previous_scalar_utf16_width
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
    previous : constant Natural := previous_offset (data, byte_offset);
  begin
    if previous >= byte_offset then
      raise Program_Error with
        "Guiyom.Widget.Validated_UTF8_Storage: invalid previous scalar";
    end if;

    return scalar_utf16_width_at (data, previous);
  end previous_scalar_utf16_width;

end Guiyom.Widget.Validated_UTF8_Storage;
