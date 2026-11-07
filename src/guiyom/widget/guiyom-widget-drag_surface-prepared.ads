-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Text_Layout_Factory;

-- Internal built-in Drag_Surface composition. The Window owns factory/runtime and
-- exact boundary lifetime until this durable candidate has fully settled.
-- No direct-root Window ownership or arbitrary child dispatch is granted.
package Guiyom.Widget.Drag_Surface.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller holds the shared exact boundary and has validated both nodes' live
  -- boundary/factory admission. The optional child is its original owned Label;
  -- A permanent empty Surface is also admitted; every actual child consumes
  -- its real whole-root admission node.
  function topology_supported_locked (self : not null Drag_Surface_Access)
  return Boolean;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Drag_Surface_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False);
  procedure prepare (item : in out Candidate);
  -- Form dependency stages are once-only and use one immutable capture.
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
  -- Scalar-only readiness and publication after complete-root validation.
  -- Neither operation acquires Widget authority under mixed axis guards.
  function guarded_publication_ready (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Drag_Surface_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    hold : Guiyom.Widget.Live_Hold;
    widget : Drag_Surface_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    metrics : Guiyom.Theme.Metrics;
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
    measurement_only : Boolean := False;
    visible : Boolean := False;
    ancestor_visible : Boolean := False;
    measurement_attempted : Boolean := False;
    publication_attempted : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    settlement_started : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    publish_attempted : Boolean := False;
    label_dispose_attempted : Boolean := False;
    label_dispose_failed : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Drag_Surface.Prepared;
