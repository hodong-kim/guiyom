-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

-- Internal scalar layout integration, not document viewport preparation.
-- The enclosing owner durably owns each candidate before capture and keeps the
-- original root/runtime alive through settlement. Existing Editor staging alone
-- owns Document, Paragraph, Provider and deferred input/presentation resources.
package Guiyom.Widget.Text_Editor.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Complete original-root metadata/parent proof precedes private topology.
  function topology_supported_locked (self : not null Text_Editor_Access)
    return Boolean;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Text_Editor_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False);
  -- Each stage composes the same captured scalar with its actual constraints.
  -- No document I/O, shaping, paragraph work or virtual Widget calls occur.
  procedure prepare (item : in out Candidate);
  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);

  -- Caller re-proves the complete original root and ancestor participation /
  -- constraint epoch. This candidate proves its retained leaf and freshly
  -- consumed scalar: Editor presentation can change without Widget revision.
  function is_current_locked (item : Candidate) return Boolean;
  -- Scalar readiness only, never a substitute for is_current_locked.
  function guarded_publication_ready (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  procedure publish_measurement_locked (item : in out Candidate);

  -- A scalar postcondition, NOT standalone Prepared publication authority.
  -- Caller must first prove its own published Box mode/cache stamps and the
  -- complete current original root, parent membership and participation.
  -- Initial zero values do not establish that authority. Intrinsic mode never
  -- promises arranged viewport/caret state. No Editor mode bit is introduced.
  function layout_postcondition_current_locked
    (self : not null Text_Editor_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False) return Boolean;

  -- Off all root LCBS frames. One Widget release attempt; uncertainty retains
  -- this candidate and the supplying root/runtime lifetime, without retry.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    widget : Text_Editor_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    intrinsic : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    constraints : Guiyom.Measure_Constraints;
    allocation : Guiyom.Rect := (others => 0);
    local_visible, visible, measurement_only : Boolean := False;
    captured, attempted, prepared : Boolean := False;
    measurement_attempted, publication_stage_attempted : Boolean := False;
    allocation_attempted, allocation_ready : Boolean := False;
    publication_attempted, settlement_started : Boolean := False;
    release_attempted, release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Text_Editor.Prepared;
