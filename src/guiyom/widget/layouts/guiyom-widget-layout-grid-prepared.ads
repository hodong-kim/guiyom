-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Button.Prepared;
private with Guiyom.Text_Layout_Factory;

-- Bounded 2x3 Button Grid candidate owned by a direct Window, exact Scroll,
-- or immediately Window-owned Box stage. The Window admits the entire root
-- before callback-free publication; the Grid exclusively retains and settles
-- its own Button/Label resources and lifetime holds.
package Guiyom.Widget.Layout.Grid.Prepared is
  MAX_DIRECT_CELLS : constant Positive := 6;

  type Cell_Value is record
    row, col, row_span, col_span : Positive := 1;
    visible : Boolean := False;
  end record;
  type Cell_Values is array (Positive range 1 .. MAX_DIRECT_CELLS)
    of Cell_Value;
  type Row_Weights is array (Positive range 1 .. 2) of Natural;
  type Col_Weights is array (Positive range 1 .. 3) of Natural;

  type Frozen_Inputs is record
    rows : Row_Weights := [others => 1];
    columns : Col_Weights := [others => 1];
    cells : Cell_Values;
    spacing : Guiyom.Extent := 0;
    padding : Insets := ZERO_INSETS;
    visible : Boolean := False;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => (kind => Guiyom.Unbounded)),
       vertical => (minimum => 0, maximum => (kind => Guiyom.Unbounded)));
  end record;

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller has proved the complete current Grid/Button/Label tree on the
  -- original root, before any axis guard. Only six Buttons, one in each
  -- unspanned 2x3 position, with a live owned Label per Button, are admitted.
  function topology_supported_locked (self : not null Grid_Access)
    return Boolean;

  -- The caller holds a live root Window call lease for the entire candidate.
  -- All grabs and inherited revisions are captured in one effective LCBS.
  -- A failed capture may still own holds: always settle before disposal.
  -- Grid retains itself and its child owners, not the original root/parent.
  -- The caller preserves original-root lifetime through off-root work/cleanup;
  -- parent identity and constraint epoch remain enclosing-owner obligations.
  -- Explicit intrinsic mode forces only this root, visible or hidden; locally
  -- hidden cells remain inactive. This does not admit an enclosing inactive slot.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Grid_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False);
  -- The same candidate beneath a retained Scroll Column or direct Window
  -- Box. Position/count are bounded exact-parent witnesses, not ownership.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Grid_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     position : Positive := 1;
     sibling_count : Positive := 1;
     measurement_only : Boolean := False);

  -- Ordinary-only scalar allocation; intrinsic refusal precedes state changes.
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  -- Pure scalar inputs; valid after LCBS release and after subsequent Grid
  -- changes. Never returns borrowed Widget, factory or Provider pointers.
  function frozen (item : Candidate) return Frozen_Inputs;

  -- First once-only off-LCBS stage. Each captured Button/Label is
  -- measured through its existing staged prepared path. No Grid geometry is
  -- published; a failed stage cannot be attempted again.
  procedure prepare_child_measurements (item : in out Candidate);
  type Child_Measurements is array (Positive range 1 .. MAX_DIRECT_CELLS)
    of Guiyom.Measure_Result;
  function measured_children (item : Candidate) return Child_Measurements;

  -- Pure aggregation of the six immutable child measurements using the
  -- same Planning arithmetic as legacy Grid. The returned result has the
  -- frozen Grid policy/constraints applied; neither stage publishes geometry.
  -- In intrinsic mode these two stages suffice: nested measurement-stage
  -- resources are published without cell allocations or a new constraint pass.
  procedure prepare_grid_measurement (item : in out Candidate);
  function measured_grid (item : Candidate) return Guiyom.Measure_Result;

  type Cell_Allocations is array (Positive range 1 .. MAX_DIRECT_CELLS)
    of Guiyom.Rect;
  -- Same child constraints as legacy Grid: it never remeasures in arrange.
  -- Both publication staging and final child allocation are once-only.
  procedure prepare_cell_allocations (item : in out Candidate);
  function allocated_cells (item : Candidate) return Cell_Allocations;

  -- Capture witness may be checked before staged preparation completes.
  -- After whole-root admission under the same LCBS, the Window additionally
  -- checks nested Button/Label readiness before callback-free publication.
  function is_current_locked (item : Candidate) return Boolean;
  function is_publishable_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Called only after complete current-tree authority, before axis guards.
  -- The unique enclosing owner fences the constraint epoch; this is not a
  -- promise against arbitrary independent descendant Prepared publishers.
  function cache_current_locked
    (self : not null Grid_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False) return Boolean;
  function cache_current_locked
    (self : not null Grid_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     position : Positive := 1;
     sibling_count : Positive := 1;
     measurement_only : Boolean := False)
     return Boolean;

  -- Retains are once-only release obligations. A failed release is preserved,
  -- not retried, and makes dispose fail rather than discarding ownership.
  -- Successful repeated settlement is a no-op; uncertain repeated entry is
  -- rejected before touching children. First entry still settles siblings.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);

private
  type Child_Stamp is record
    widget : Guiyom.Widget.Widget_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    label : Guiyom.Widget.Widget_Access := null;
    label_revision : Interfaces.Unsigned_64 := 0;
    cell : Cell_Value;
    prepared_button : Guiyom.Widget.Button.Prepared.Candidate_Access := null;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
  type Child_Stamps is array (Positive range 1 .. MAX_DIRECT_CELLS)
    of Child_Stamp;

  type Candidate is limited record
    widget : Grid_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    parent_revision : Interfaces.Unsigned_64 := 0;
    parent_visible : Boolean := False;
    position : Positive := 1;
    sibling_count : Positive := 1;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    boundary_revision : Interfaces.Unsigned_64 := 0;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    values : Frozen_Inputs;
    children : Child_Stamps;
    measurements : Child_Measurements :=
      [others => (minimum => (0, 0), preferred => (0, 0))];
    measurement_attempted : Boolean := False;
    measurement_complete : Boolean := False;
    grid_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    grid_measurement_attempted : Boolean := False;
    grid_measurement_complete : Boolean := False;
    allocations : Cell_Allocations := [others => (others => 0)];
    allocation_attempted : Boolean := False;
    allocation_complete : Boolean := False;
    published : Boolean := False;
    captured : Boolean := False;
    measurement_only : Boolean := False;
    settlement_started : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Grid.Prepared;
