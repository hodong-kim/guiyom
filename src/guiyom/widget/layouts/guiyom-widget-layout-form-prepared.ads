-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Ada.Containers.Vectors;
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Widget.Hyperlink.Prepared;
private with Guiyom.Widget.Image_Button.Prepared;
private with Guiyom.Widget.Image.Prepared;
private with Guiyom.Widget.Scroll_Bar.Prepared;
private with Guiyom.Widget.Progress_Bar.Prepared;
private with Guiyom.Widget.Switch.Prepared;
private with Guiyom.Widget.Button.Prepared;
private with Guiyom.Widget.Frame.Prepared;
private with Guiyom.Widget.Check_Box.Prepared;
private with Guiyom.Widget.Radio_Button.Prepared;
private with Guiyom.Widget.Combo_Box.Prepared;
private with Guiyom.Widget.Text_Field.Prepared;
private with Guiyom.Widget.Layout.Box.Prepared;
private with Guiyom.Widget.Layout.Form.Planning;

-- Internal, bounded Form cells: Label/Button/Combo/Field controls or
-- exact Frame zero/one Label, or Row/Column groups of the controls. The Window owns the runtime and exact boundary until
-- every candidate resource and Widget hold has settled.
package Guiyom.Widget.Layout.Form.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;
  -- Whole-root admission bound, including sparse empty row slots.
  -- Complete current root-tree proof precedes this topology-only query.
  -- Intrinsic capability is flat exact Label/Combo/Field cells only.
  function topology_supported_locked
    (self : not null Form_Access; measurement_only : Boolean := False)
     return Boolean;
  procedure capture_locked
    (item : in out Candidate;
     self : not null Form_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False);
  -- Existing direct-Window Form uses the same two stages in sequence.
  -- For one Window-owned Box sibling, Window uniquely owns the Form while
  -- the Box only receives a value measurement and supplies final allocation.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Form_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False);
  -- Complete-root scope requires current whole-tree proof and original-root
  -- lifetime; only direct Field cells receive it, never Box-cell descendants.
  -- Cache requests must match the captured/published scope. Defaults remain
  -- narrow. Intrinsic capture requires effective invisibility under that root;
  -- locally hidden cells remain inactive.
  -- Intrinsic prepare stops after Measurement, never final allocation.
  procedure prepare (item : in out Candidate);
  procedure prepare_measurement (item : in out Candidate);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  -- Before either current check, the Window must revalidate whole-tree exact
  -- tags, parentage, factory, Alive/reclaim state and boundary generations under
  -- this same root LCBS, including every hidden node. Local stamps supplement
  -- that fresh admission; they are not standalone traversal authority.
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- A non-null revision is a synchronous geometry-seed proof from the qualified
  -- Window for this exact boundary and prior published transaction. It grants
  -- no render, input, candidate, or publication authority and is never retained.
  -- Null preserves ordinary strict validation.
  function cache_current_locked
    (self : not null Form_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
     return Boolean;
  function cache_current_locked
    (self : not null Form_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
     return Boolean;
  -- After whole-root publication, outside every root LCBS frame.
  procedure complete_publication (item : in out Candidate);
  -- Caller retains the original root/runtime through all off-root phases.
  -- Candidates retain Form/children, not expected_parent or original root.
  -- Unique child ownership and enclosing constraint epoch are caller premises.
  -- Certain repeated settlement is a no-op; uncertain entry never retries.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Child_Slot is record
    widget : Guiyom.Widget.Widget_Access := null;
    candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    field_candidate : Guiyom.Widget.Text_Field.Prepared.Candidate_Access := null;
    hyperlink_candidate :
      Guiyom.Widget.Hyperlink.Prepared.Candidate_Access := null;
    image_button_candidate : Guiyom.Widget.Image_Button.Prepared.Candidate_Access := null;
    image_candidate : Guiyom.Widget.Image.Prepared.Candidate_Access := null;
    scroll_bar_candidate : Guiyom.Widget.Scroll_Bar.Prepared.Candidate_Access := null;
    progress_bar_candidate : Guiyom.Widget.Progress_Bar.Prepared.Candidate_Access := null;
    switch_candidate : Guiyom.Widget.Switch.Prepared.Candidate_Access := null;
    button_candidate : Guiyom.Widget.Button.Prepared.Candidate_Access := null;
    frame_candidate : Guiyom.Widget.Frame.Prepared.Candidate_Access := null;
    check_box_candidate : Guiyom.Widget.Check_Box.Prepared.Candidate_Access := null;
    radio_button_candidate : Guiyom.Widget.Radio_Button.Prepared.Candidate_Access := null;
    combo_candidate : Guiyom.Widget.Combo_Box.Prepared.Candidate_Access := null;
    box_candidate : Guiyom.Widget.Layout.Box.Prepared.Candidate_Access := null;
    revision : Interfaces.Unsigned_64 := 0;
    visible : Boolean := False;
    row : Positive := 1;
    role : Cell_Role := Label_Cell;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
  -- Actual-arity storage, bounded by the unchanged Form admission limits.
  -- Size both default-null buffers before acquiring any child ownership;
  -- never resize a buffer containing owned candidate pointers.
  package Child_Slot_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Child_Slot);
  type Row_Indices is array (Cell_Role) of Natural;
  type Row_Slot is record
    indices : Row_Indices := [others => 0];
  end record;
  package Row_Slot_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Row_Slot);
  type Candidate is limited record
    widget : Form_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    spacing : Guiyom.Extent := 0;
    padding : Insets := ZERO_INSETS;
    rows : Row_Slot_Vectors.Vector;
    row_count : Natural := 0;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    natural_columns : Planning.Columns;
    measurement_ready : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    children : Child_Slot_Vectors.Vector;
    count : Natural := 0;
    visible : Boolean := False;
    local_visible : Boolean := False;
    measurement_only : Boolean := False;
    complete_root_qualified : Boolean := False;
    settlement_started : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    published : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Form.Prepared;
