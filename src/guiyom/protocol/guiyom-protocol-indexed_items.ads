-- ============================================================================
-- guiyom-protocol-indexed_items.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Protocol.Indexed_Items is

  -- One validated contiguous change to a 1-based indexed model.
  --
  -- position and removed_count refer to the pre-splice model.  added_count and
  -- after_count refer to the post-splice model.  before_count is derived by
  -- make_splice and retained here so later index rebasing does not repeat
  -- overflow-prone count reconstruction.
  type Splice is record
    position      : Positive := 1;
    removed_count : Natural := 0;
    added_count   : Natural := 0;
    before_count  : Natural := 0;
    after_count   : Natural := 0;
  end record;

  function is_valid (splice : Guiyom.Protocol.Indexed_Items.Splice)
  return Boolean;
  procedure validate (splice : Guiyom.Protocol.Indexed_Items.Splice);

  function make_splice
    (after_count   : Natural;
     position      : Positive;
     removed_count : Natural;
     added_count   : Natural) return Splice;

  type Rebase_Kind is
    (Index_Unchanged,
     Index_Shifted,
     Index_Removed);

  type Rebase_Result is record
    index : Natural := 0;
    kind  : Rebase_Kind := Index_Unchanged;
  end record;

  -- Rebases one optional 1-based index through splice.  Zero means no index and
  -- remains zero.  A nonzero input must belong to the pre-splice model.
  function rebase_index
    (index  : Natural;
     splice : Guiyom.Protocol.Indexed_Items.Splice) return Rebase_Result;

end Guiyom.Protocol.Indexed_Items;
