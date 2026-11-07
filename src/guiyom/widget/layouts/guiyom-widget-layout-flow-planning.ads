-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
-- Scalar incremental Flow planning; no Widget or Provider ownership.
package Guiyom.Widget.Layout.Flow.Planning is

  type Pack_State is record
    row_width    : Guiyom.Extent := 0;
    row_height   : Guiyom.Extent := 0;
    max_width    : Guiyom.Extent := 0;
    total_height : Guiyom.Extent := 0;
    row_items    : Natural := 0;
    has_row      : Boolean := False;
  end record;

  procedure finish_row
    (state : in out Pack_State; spacing : Guiyom.Extent);
  procedure add_to_pack
    (state : in out Pack_State; size : Guiyom.Size;
     spacing : Guiyom.Extent; width_limit : Guiyom.Extent_Limit);

  -- Arithmetic failure may leave partial scalar state. Discard a failed plan;
  -- these operations promise neither rollback nor retry safety.
  type Allocation_State is private;
  type Allocation_Step is private;

  -- Call once per currently visible child, using its current preferred size and
  -- current spacing. Axes were resolved before any child callback. Wrapping is
  -- committed here; the child callback must precede advance_allocation below.
  procedure next_rectangle
    (state : in out Allocation_State;
     preferred : Guiyom.Size;
     horizontal_offset, horizontal_extent : Guiyom.Extent;
     vertical_offset, vertical_extent : Guiyom.Extent;
     spacing : Guiyom.Extent;
     step : out Allocation_Step;
     rectangle : out Guiyom.Rect);

  -- Preserve Legacy timing: update the clipped row size and check item-count
  -- overflow only AFTER the child's arrange callback succeeds. No callback or
  -- Widget state is accessed by either scalar operation.
  procedure advance_allocation
    (state : in out Allocation_State; step : Allocation_Step);

private
  type Allocation_State is record
    row_width : Guiyom.Extent := 0;
    row_height : Guiyom.Extent := 0;
    row_items : Natural := 0;
    y_offset : Guiyom.Extent := 0;
  end record;
  type Allocation_Step is record
    x_offset : Guiyom.Extent := 0;
    child_width : Guiyom.Extent := 0;
    child_height : Guiyom.Extent := 0;
  end record;
end Guiyom.Widget.Layout.Flow.Planning;
