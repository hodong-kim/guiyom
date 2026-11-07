-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Text_Layout_Factory;

-- Internal bounded Frame composition. The Window owns factory/runtime and
-- exact boundary lifetime until this durable candidate has fully settled.
package Guiyom.Widget.Frame.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller holds the exact Window LCBS and shared node budget. Ordinary
  -- Frame owns zero/one Label; an immediately Window-owned Box may instead
  -- compose Frame -> visible Row/Column using the scalar-only witness below.
  -- The Box owner alone owns the nested Box candidate and resources.
  function topology_supported_locked
    (self : not null Frame_Access; allow_box_child : Boolean := False)
  return Boolean;

  -- Explicit intrinsic participation measures the Frame even when hidden,
  -- but locally hidden content remains unconsumed, matching Legacy measure.
  -- Publication preserves both Geometries; no allocation may be supplied.
  -- The external Box remains separately owned by the enclosing composition.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Frame_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     allow_box_child : Boolean := False;
     measurement_only : Boolean := False);
  procedure prepare (item : in out Candidate);
  -- A directly Window-owned Box may stage an exact Frame -> Row/Column.
  -- The Frame owns only its scalar border and child witness; its parent
  -- Box retains the nested Box candidate and passes an immutable measure.
  function box_child_constraints
    (item : Candidate; constraints : Guiyom.Measure_Constraints)
     return Guiyom.Measure_Constraints;
  procedure prepare_box_child
    (item : in out Candidate;
     child_measurement : Guiyom.Measure_Result;
     constraints : Guiyom.Measure_Constraints);
  function allocated_box_child (item : Candidate) return Guiyom.Rect;
  -- Optional Form dependency stages follow prepare in this order, once each,
  -- using the same immutable capture and Label candidate. A failed stage is
  -- terminal; complete Label constraint matches reuse a successful resource.
  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  -- Visible candidates receive final allocation once, after all stages.
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  -- Fresh whole-root admission precedes validation under the same root LCBS,
  -- including hidden nodes. Publication contains no provider or virtual work.
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Frame_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     allow_box_child : Boolean := False;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  -- Fully settled repeats are no-ops; uncertain cleanup refuses every retry
  -- before touching child candidates or providers and remains undisposable.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    widget : Frame_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    parameters : Layout_Parameters;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    label : Guiyom.Widget.Label.Label_Access := null;
    label_candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    label_revision : Interfaces.Unsigned_64 := 0;
    label_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    box_child : Guiyom.Widget.Widget_Access := null;
    box_revision : Interfaces.Unsigned_64 := 0;
    box_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    visible : Boolean := False;
    measurement_only : Boolean := False;
    measurement_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    settlement_started : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    published : Boolean := False;
    label_release_attempted : Boolean := False;
    label_release_failed : Boolean := False;
    box_release_attempted : Boolean := False;
    box_release_failed : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Frame.Prepared;
