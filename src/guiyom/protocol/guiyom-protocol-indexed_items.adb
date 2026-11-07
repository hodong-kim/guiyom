-- ============================================================================
-- guiyom-protocol-indexed_items.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Indexed_Items is

  function is_valid (splice : Guiyom.Protocol.Indexed_Items.Splice)
  return Boolean
  is
    retained_count : Natural;
    expected_before : Natural;
  begin
    if splice.added_count > splice.after_count then
      return False;
    end if;

    retained_count := splice.after_count - splice.added_count;
    if splice.removed_count > Natural'last - retained_count then
      return False;
    end if;

    expected_before := retained_count + splice.removed_count;
    if splice.before_count /= expected_before then
      return False;
    end if;

    if splice.removed_count > 0 then
      if splice.position > splice.before_count then
        return False;
      end if;

      if splice.removed_count >
           splice.before_count - splice.position + 1
      then
        return False;
      end if;
    elsif splice.position > splice.before_count then
      if splice.before_count = Natural'last or else
         splice.position /= splice.before_count + 1
      then
        return False;
      end if;
    end if;

    return True;
  end is_valid;

  procedure validate (splice : Guiyom.Protocol.Indexed_Items.Splice) is
  begin
    if not is_valid (splice) then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Items: invalid splice";
    end if;
  end validate;

  function make_splice
    (after_count   : Natural;
     position      : Positive;
     removed_count : Natural;
     added_count   : Natural) return Splice
  is
    retained_count : Natural;
    result         : Splice;
  begin
    if added_count > after_count then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Items: added count exceeds after count";
    end if;

    retained_count := after_count - added_count;
    if removed_count > Natural'last - retained_count then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Items: before count is not representable";
    end if;

    result :=
      (position      => position,
       removed_count => removed_count,
       added_count   => added_count,
       before_count  => retained_count + removed_count,
       after_count   => after_count);

    validate (result);
    return result;
  end make_splice;

  function rebase_index
    (index  : Natural;
     splice : Guiyom.Protocol.Indexed_Items.Splice) return Rebase_Result
  is
    mapped : Natural;
  begin
    validate (splice);

    if index = 0 then
      return (index => 0, kind => Index_Unchanged);
    elsif index > splice.before_count then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Items: index exceeds before count";
    elsif index < splice.position then
      return (index => index, kind => Index_Unchanged);
    end if;

    if splice.removed_count > 0 and then
       index - splice.position < splice.removed_count
    then
      return (index => 0, kind => Index_Removed);
    end if;

    -- For every surviving index at or after the splice, preserve its distance
    -- from the end of the model.  This is equivalent to applying added-removed
    -- while avoiding signed deltas and Natural overflow.
    mapped :=
      splice.after_count - (splice.before_count - index);

    if mapped = index then
      return (index => mapped, kind => Index_Unchanged);
    end if;

    return (index => mapped, kind => Index_Shifted);
  end rebase_index;

end Guiyom.Protocol.Indexed_Items;
