-- ============================================================================
-- guiyom-protocol-indexed_selection.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Indexed_Items;

package Guiyom.Protocol.Indexed_Selection is

  -- Zero is the canonical no-selection value.  A nonzero selection is valid
  -- only when it is in 1 .. item_count.
  function is_valid
    (selection  : Natural;
     item_count : Natural) return Boolean;

  procedure validate
    (selection  : Natural;
     item_count : Natural);

  type Change_Kind is
    (No_Change,
     Ordinal_Only,
     Semantic_Change);

  -- These operations own no synchronization.  When selection is authoritative
  -- Widget state, the caller must hold that owner's effective LCBS boundary.

  -- A direct API/user request is invalid when requested exceeds item_count.
  -- Rejection occurs before selection is mutated.
  procedure commit_request_locked
    (selection  : in out Natural;
     item_count : Natural;
     requested  : Natural;
     change     : out Change_Kind);

  -- Revalidation is distinct from an invalid direct request.  If model shrink
  -- makes the current selection invalid, selection is conservatively cleared
  -- because no surviving semantic identity can be inferred from count alone.
  procedure commit_revalidate_locked
    (selection  : in out Natural;
     item_count : Natural;
     change     : out Change_Kind);

  -- A surviving item whose ordinal moves remains semantically selected.
  -- Removing/replacing the selected pre-splice item clears the selection.
  procedure commit_splice_locked
    (selection : in out Natural;
     splice    : Guiyom.Protocol.Indexed_Items.Splice;
     change    : out Change_Kind);

end Guiyom.Protocol.Indexed_Selection;
