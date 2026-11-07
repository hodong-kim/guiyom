-- ============================================================================
-- guiyom-text_input.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Clair.Unicode.UTF8;

package body Guiyom.Text_Input is

  use type Ada.Containers.Count_Type;
  use type Ada.Strings.Unbounded.Unbounded_String;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;

  function valid_utf8 (text : String) return Boolean is
  begin
    return Clair.Unicode.UTF8.validate (text) = Clair.Status.OK;
  end valid_utf8;

  function is_utf8_scalar_boundary
    (text        : String;
     byte_offset : Guiyom.Text_Input.Offset) return Boolean
  is
    byte_value : Natural;
    position   : Positive;
  begin
    if byte_offset > Guiyom.Text_Input.Offset(text'length) then
      return False;
    end if;

    if byte_offset = 0 or else
       byte_offset = Guiyom.Text_Input.Offset(text'length)
    then
      return True;
    end if;

    position   := text'first + Natural(byte_offset);
    byte_value := Character'pos (text(position));
    return not (byte_value >= 16#80# and then byte_value <= 16#BF#);
  end is_utf8_scalar_boundary;

  function valid_range
    (text   : String;
     target : Text_Range) return Boolean is
  begin
    return target.start_offset <= target.end_offset and then
      target.end_offset <= Offset(text'length) and then
      is_utf8_scalar_boundary (text, target.start_offset) and then
      is_utf8_scalar_boundary (text, target.end_offset);
  end valid_range;

  function unbounded_scalar_boundary
    (text        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Offset) return Boolean
  is
    text_length : constant Natural := Ada.Strings.Unbounded.Length (text);
    byte_value  : Natural;
  begin
    if byte_offset > Offset (text_length) then
      return False;
    end if;

    if byte_offset = 0 or else byte_offset = Offset (text_length) then
      return True;
    end if;

    byte_value := Character'Pos
      (Ada.Strings.Unbounded.Element (text, Positive (byte_offset + 1)));
    return not (byte_value >= 16#80# and then byte_value <= 16#BF#);
  end unbounded_scalar_boundary;

  function snapshot_mapping_valid (value : Snapshot) return Boolean
  is
    text_length : constant Offset :=
      Offset (Ada.Strings.Unbounded.Length (value.text));
    window_end  : Offset;
    local_focus : Offset;
  begin
    if text_length > MAX_SNAPSHOT_TEXT_BYTES or else
       value.text_start > value.document_extent or else
       text_length > value.document_extent - value.text_start or else
       value.selection.anchor_offset > value.document_extent or else
       value.selection.focus_offset > value.document_extent
    then
      return False;
    end if;

    window_end := value.text_start + text_length;
    if value.selection.focus_offset < value.text_start or else
       value.selection.focus_offset > window_end
    then
      return False;
    end if;

    local_focus := value.selection.focus_offset - value.text_start;
    if not unbounded_scalar_boundary (value.text, local_focus) then
      return False;
    end if;

    if value.selection.anchor_offset >= value.text_start and then
       value.selection.anchor_offset <= window_end and then
       not unbounded_scalar_boundary
         (value.text, value.selection.anchor_offset - value.text_start)
    then
      return False;
    end if;

    if value.composition.active then
      if value.composition.replacement_range.start_offset >
           value.composition.replacement_range.end_offset or else
         value.composition.replacement_range.end_offset >
           value.document_extent or else
         Offset (Ada.Strings.Unbounded.Length (value.composition.text)) >
           MAX_TRANSACTION_TEXT_BYTES or else
         value.composition.attributes.Length >
           Ada.Containers.Count_Type (MAX_PREEDIT_ATTRIBUTES) or else
         not unbounded_scalar_boundary
           (value.composition.text, value.composition.selection.anchor_offset) or else
         not unbounded_scalar_boundary
           (value.composition.text, value.composition.selection.focus_offset)
      then
        return False;
      end if;
    elsif value.composition.replacement_range /= (0, 0) or else
          value.composition.selection /= (0, 0) or else
          Ada.Strings.Unbounded.Length (value.composition.text) /= 0 or else
          not value.composition.attributes.Is_Empty
    then
      return False;
    end if;

    if value.caret.available and then
       (value.caret.rectangle.width <= 0 or else
        value.caret.rectangle.height <= 0)
    then
      return False;
    end if;

    return True;
  end snapshot_mapping_valid;

  function snapshot_global_offset
    (value         : Snapshot;
     local_offset  : Offset;
     global_offset : out Offset) return Boolean
  is
    text_length : constant Offset :=
      Offset (Ada.Strings.Unbounded.Length (value.text));
  begin
    global_offset := 0;
    if not snapshot_mapping_valid (value) or else
       local_offset > text_length or else
       not unbounded_scalar_boundary (value.text, local_offset)
    then
      return False;
    end if;

    global_offset := value.text_start + local_offset;
    return True;
  end snapshot_global_offset;

  function snapshot_local_offset
    (value         : Snapshot;
     global_offset : Offset;
     local_offset  : out Offset) return Boolean
  is
    text_length : constant Offset :=
      Offset (Ada.Strings.Unbounded.Length (value.text));
    window_end  : Offset;
  begin
    local_offset := 0;
    if not snapshot_mapping_valid (value) then
      return False;
    end if;

    window_end := value.text_start + text_length;
    if global_offset < value.text_start or else global_offset > window_end then
      return False;
    end if;

    local_offset := global_offset - value.text_start;
    if not unbounded_scalar_boundary (value.text, local_offset) then
      local_offset := 0;
      return False;
    end if;
    return True;
  end snapshot_local_offset;

  function add_bounded
    (current : in out Offset;
     amount  : Offset) return Boolean is
  begin
    if amount > MAX_TRANSACTION_TEXT_BYTES - current then
      return False;
    end if;

    current := current + amount;
    return True;
  end add_bounded;

  function validate_composition
    (value       : Guiyom.Text_Input.Composition;
     total_bytes : in out Guiyom.Text_Input.Offset)
  return Guiyom.Text_Input.Status
  is
    text : constant String :=
      Ada.Strings.Unbounded.to_string (value.text);
  begin
    if not value.active then
      if value.replacement_range /= (0, 0) or else
         value.selection /= (0, 0) or else
         value.text /= Ada.Strings.Unbounded.Null_Unbounded_String or else
         not value.attributes.is_empty
      then
        return Invalid_Range;
      end if;
      return Applied;
    end if;

    if value.attributes.length >
       Ada.Containers.Count_Type(MAX_PREEDIT_ATTRIBUTES)
    then
      return Limit_Exceeded;
    end if;

    if not add_bounded (total_bytes, Offset(text'length)) then
      return Limit_Exceeded;
    end if;

    if not valid_utf8 (text) then
      return Invalid_UTF8;
    end if;

    if value.replacement_range.start_offset >
       value.replacement_range.end_offset
    then
      return Invalid_Range;
    end if;

    if value.selection.anchor_offset > Offset(text'length) or else
       value.selection.focus_offset > Offset(text'length) or else
       not is_utf8_scalar_boundary
         (text, value.selection.anchor_offset) or else
       not is_utf8_scalar_boundary
         (text, value.selection.focus_offset)
    then
      return Invalid_Range;
    end if;

    for attribute_item of value.attributes loop
      if not valid_range
        (text, (attribute_item.start_offset, attribute_item.end_offset))
      then
        return Invalid_Range;
      end if;
    end loop;

    return Applied;
  end validate_composition;

  function validate_transaction_shape (value : Guiyom.Text_Input.Transaction)
  return Guiyom.Text_Input.Status
  is
    total_bytes : Guiyom.Text_Input.Offset := 0;
    result      : Guiyom.Text_Input.Status;
  begin
    if value.activation_epoch = NO_ACTIVATION then
      return Stale_Activation;
    end if;

    if value.expected_revision = NO_REVISION then
      return Stale_Revision;
    end if;

    if value.edits.length >
       Ada.Containers.Count_Type(MAX_TRANSACTION_EDITS)
    then
      return Limit_Exceeded;
    end if;

    for edit_item of value.edits loop
      declare
        replacement : constant String :=
          Ada.Strings.Unbounded.to_string (edit_item.replacement);
      begin
        if edit_item.target.start_offset > edit_item.target.end_offset then
          return Invalid_Range;
        end if;

        if not add_bounded (total_bytes, Offset(replacement'length)) then
          return Limit_Exceeded;
        end if;

        if not valid_utf8 (replacement) then
          return Invalid_UTF8;
        end if;
      end;
    end loop;

    result := validate_composition (value.composition, total_bytes);
    return result;
  end validate_transaction_shape;

end Guiyom.Text_Input;
