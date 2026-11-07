-- ============================================================================
-- guiyom-widget-layout-grid-planning.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

-- Internal shared Grid arithmetic over an explicitly owned definition set.
-- A future candidate may copy those definitions under LCBS, then use these
-- operations without acquiring, reading or calling a live Widget.
package Guiyom.Widget.Layout.Grid.Planning is

  -- Value-only types; the Grid's private vectors and cached endpoint
  -- allocation are never exposed or borrowed by an off-LCBS caller.
  subtype Wide_Weight is Interfaces.Unsigned_64;
  type Track_Weights is array (Positive range <>) of Natural;
  type Endpoints is array (Natural range <>) of Guiyom.Coord;

  -- The caller already owns this Grid's effective LCBS. A fresh copy is
  -- independent of later mutations and may be consumed after LCBS release.
  function capture_weights_locked
    (self : Object; max_index : Positive; is_row : Boolean)
     return Track_Weights;

  procedure fill_weight_prefix
    (weights   : Track_Weights;
     prefix    : in out Endpoints;
     total     : out Wide_Weight);

  -- Cell-local scalar prefix lookup avoids copying a large endpoint array
  -- once for every child in high-track-count Grids.
  function prefix_span_weight
    (preceding : Guiyom.Coord;
     last      : Guiyom.Coord) return Wide_Weight;

  function content_track_extent
    (required : Guiyom.Extent;
     gap      : Guiyom.Extent;
     span     : Positive) return Guiyom.Extent;

  function required_axis_track_space
    (required_track_extent : Guiyom.Extent;
     total_weight          : Wide_Weight;
     span_weight           : Wide_Weight;
     track_count           : Positive;
     span_count            : Positive) return Guiyom.Extent;

  -- Accumulate one already-measured visible cell into scalar track-space
  -- requirements. Shared by legacy Grid callbacks and prepared candidates;
  -- the owner controls measurement order and visibility.
  procedure include_measurement
    (requirements     : in out Guiyom.Measure_Result;
     child            : Guiyom.Measure_Result;
     row_count        : Positive;
     col_count        : Positive;
     row_span         : Positive;
     col_span         : Positive;
     row_total_weight : Wide_Weight;
     col_total_weight : Wide_Weight;
     row_span_weight  : Wide_Weight;
     col_span_weight  : Wide_Weight;
     gap              : Guiyom.Extent);

  function finish_measurement
    (requirements : Guiyom.Measure_Result;
     row_count    : Positive;
     col_count    : Positive;
     gap          : Guiyom.Extent;
     padding      : Insets) return Guiyom.Measure_Result;

  -- Operates only on captured definitions. Cumulative integer endpoints
  -- follow exactly the same rule for ordinary Grid and future preparation.
  procedure distribute_axis
    (weights         : Track_Weights;
     total_available : Guiyom.Extent;
     gap             : Guiyom.Extent;
     ends            : in out Endpoints);

  -- Whole-Grid loose constraints become cell-local only on a finite horizontal
  -- axis. Endpoints come from distribute_axis using that same loose width;
  -- vertical demand and the unbounded intrinsic path remain unchanged.
  function cell_measure_constraints
    (whole : Guiyom.Measure_Constraints;
     prior_column, final_column : Guiyom.Coord;
     first_column : Boolean;
     gap : Guiyom.Extent) return Guiyom.Measure_Constraints;

  -- Four scalar endpoints avoid copying the entire track array per cell.
  -- The owning caller validates cell spans and index bounds first.
  function cell_rectangle
    (prior_row   : Guiyom.Coord;
     final_row   : Guiyom.Coord;
     prior_col   : Guiyom.Coord;
     final_col   : Guiyom.Coord;
     first_row   : Boolean;
     first_col   : Boolean;
     allocation  : Guiyom.Rect;
     padding     : Insets;
     gap         : Guiyom.Extent) return Guiyom.Rect;

end Guiyom.Widget.Layout.Grid.Planning;
