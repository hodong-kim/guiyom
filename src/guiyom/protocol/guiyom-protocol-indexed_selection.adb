-- ============================================================================
-- guiyom-protocol-indexed_selection.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Indexed_Selection is

  function is_valid
    (selection  : Natural;
     item_count : Natural) return Boolean is
  begin
    return selection <= item_count;
  end is_valid;

  procedure validate
    (selection  : Natural;
     item_count : Natural) is
  begin
    if not is_valid (selection, item_count) then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Selection: invalid selection";
    end if;
  end validate;

  procedure commit_request_locked
    (selection  : in out Natural;
     item_count : Natural;
     requested  : Natural;
     change     : out Change_Kind) is
  begin
    validate (selection, item_count);

    if requested > item_count then
      raise Program_Error with
        "Guiyom.Protocol.Indexed_Selection: request exceeds item count";
    end if;

    if requested = selection then
      change := No_Change;
      return;
    end if;

    selection := requested;
    change    := Semantic_Change;
  end commit_request_locked;

  procedure commit_revalidate_locked
    (selection  : in out Natural;
     item_count : Natural;
     change     : out Change_Kind) is
  begin
    if selection <= item_count then
      change := No_Change;
      return;
    end if;

    selection := 0;
    change    := Semantic_Change;
  end commit_revalidate_locked;

  procedure commit_splice_locked
    (selection : in out Natural;
     splice    : Guiyom.Protocol.Indexed_Items.Splice;
     change    : out Change_Kind)
  is
    result : constant Guiyom.Protocol.Indexed_Items.Rebase_Result :=
      Guiyom.Protocol.Indexed_Items.rebase_index (selection, splice);
  begin
    case result.kind is
      when Guiyom.Protocol.Indexed_Items.Index_Unchanged =>
        change := No_Change;

      when Guiyom.Protocol.Indexed_Items.Index_Shifted =>
        selection := result.index;
        change    := Ordinal_Only;

      when Guiyom.Protocol.Indexed_Items.Index_Removed =>
        selection := 0;
        change    := Semantic_Change;
    end case;
  end commit_splice_locked;

end Guiyom.Protocol.Indexed_Selection;
