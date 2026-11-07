-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Check_Radio_Prepared;

-- Internal built-in Switch composition. The Window owns factory/runtime and
-- exact boundary lifetime until this durable candidate has fully settled.
-- Checked and input state remain live: publication never replays them.
package Guiyom.Widget.Switch.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Caller holds the shared exact boundary and has validated both nodes' live
  -- boundary/factory admission. The sole child is the existing owned Label;
  -- Switch and Label each consume one whole-root admission node.
  function topology_supported_locked (self : not null Switch_Access)
  return Boolean;

  -- Intrinsic participation is supplied by the enclosing owner, not local
  -- visibility. An inactive parent slot must still omit this candidate.
  -- The caller keeps the original root LCBS throughout child qualification.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Switch_Access;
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
    (self : not null Switch_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean;

  -- All settlement runs after the last enclosing root LCBS frame has returned.
  -- A fully settled repeat is a no-op; uncertain cleanup rejects every retry
  -- before touching a child or Provider resource.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  package Engine is new Guiyom.Widget.Check_Radio_Prepared
    (Control_Object => Object,
     Control_Access => Switch_Access,
     owned_label => prepared_owned_label,
     read_cache => read_prepared_cache,
     write_cache => write_prepared_cache,
     resolve_parameters => resolve_layout_parameters);
  type Candidate is limited record
    value : Engine.Candidate;
  end record;
end Guiyom.Widget.Switch.Prepared;
