-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Label;
with Guiyom.Widget.Check_Radio_Layout;
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Text_Layout_Factory;

-- Internal built-in indicator/Label composition. The Window owns factory/runtime and
-- exact boundary lifetime until this durable candidate has fully settled.
private generic
  type Control_Object is new Guiyom.Widget.Object with private;
  type Control_Access is access all Control_Object'class;
  with function owned_label (self : not null Control_Access)
    return Guiyom.Widget.Label.Label_Access;
  with function read_cache (self : not null Control_Access)
    return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
  with procedure write_cache
    (self : not null Control_Access;
     value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp);
  -- Static, scalar-only resolver. Existing check/radio instances retain their
  -- default; Switch supplies its legacy track and vertical-padding arithmetic.
  with function resolve_parameters
    (definition : Guiyom.Theme.Definition; scales : Guiyom.Scale_Set)
    return Guiyom.Widget.Check_Radio_Layout.Layout_Parameters
    is Guiyom.Widget.Check_Radio_Layout.resolve_layout_parameters;
package Guiyom.Widget.Check_Radio_Prepared is
  type Candidate is limited private;

  -- Caller holds the shared exact boundary and has validated both nodes' live
  -- boundary/factory admission. The sole child is the existing owned Label;
  -- indicator control and Label each consume one whole-root admission node.
  function topology_supported_locked (self : not null Control_Access)
  return Boolean;

  -- Intrinsic participation is supplied by the enclosing owner, not local
  -- visibility. An inactive parent slot must still omit this candidate.
  -- The caller keeps the original root LCBS throughout child qualification.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Control_Access;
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
  -- Ordinary visible candidates receive final allocation once, after all
  -- stages. Intrinsic candidates reject allocation before changing state.
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);

  -- Fresh whole-root admission precedes validation under the same root LCBS,
  -- including hidden nodes. Publication contains no provider or virtual work.
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Control_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  -- A fully settled repeat is a no-op; uncertain cleanup rejects every retry
  -- before touching a child or Provider resource.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
private
  type Candidate is limited record
    widget : Control_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    parameters : Guiyom.Widget.Check_Radio_Layout.Layout_Parameters;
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
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Check_Radio_Prepared;
