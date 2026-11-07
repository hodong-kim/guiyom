-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

-- Internal built-in Image composition. The Window owns runtime and
-- exact boundary lifetime until this durable candidate has fully settled.
package Guiyom.Widget.Image.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller holds the exact boundary; only exact childless instances qualify.
  -- The node consumes one admission slot, including while hidden.
  function topology_supported_locked (self : not null Image_Access)
  return Boolean;

  -- Intrinsic-only capture measures this explicitly participating owner, even
  -- when locally hidden. Enclosing callers skip inactive slots themselves.
  -- Intrinsic publication preserves Geometry; allocation is not permitted.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Image_Access;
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
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Image_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  -- Fully settled repeats are no-ops; attempted releases are never retried.
  -- Uncertain release ownership remains quarantined and cannot be disposed.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    widget : Image_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    binding_revision : Interfaces.Unsigned_64 := 0;
    resource_revision : Interfaces.Unsigned_64 := 0;
    orig_w : Float := 0.0;
    orig_h : Float := 0.0;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints;
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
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
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Image.Prepared;
