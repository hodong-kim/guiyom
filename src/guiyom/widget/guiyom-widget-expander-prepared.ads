-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Text_Layout_Factory;
private with Guiyom.Boundary_Lifetime;
private with Interfaces;

-- Scalar ownership handoff for a collapsed or expanded, settled Expander.
-- Its enclosing Box owns the content Column Prepared candidate, so no
-- Expander -> Box.Prepared dependency or second publication authority exists.
package Guiyom.Widget.Expander.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- The caller proves the complete original tree under its Window LCBS,
  -- retains that root, and uniquely owns any participating content candidate.
  -- Only that authority may admit exact [title Label, content
  -- Column] children. A running animation is intentionally unsupported:
  -- Expander.on_measure advances it, so a frozen value cannot imitate it.
  function topology_supported_locked (self : not null Expander_Access)
    return Boolean;
  procedure capture_locked
    (item : in out Candidate;
     self : not null Expander_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False);
  -- Captured participation, never a new tree or state permission. The caller
  -- owns the content Column only when True; intrinsic content is not allocated.
  function content_participates (item : Candidate) return Boolean;
  -- Ordinary inactive work is metadata-only. Intrinsic forces measurement but
  -- never grants Geometry/header event-state or draw authority. The title must
  -- remain locally visible; caller participation does not override its shape.
  procedure prepare_title (item : in out Candidate);
  function content_constraints (item : Candidate)
    return Guiyom.Measure_Constraints;
  -- When content_participates is False, supply exactly the empty result;
  -- collapsed composition excludes all content padding/extents.
  procedure supply_content_measure
    (item : in out Candidate;
     measured : Guiyom.Measure_Result);
  function prepared_measurement (item : Candidate)
    return Guiyom.Measure_Result;
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);
  function content_allocation (item : Candidate) return Guiyom.Rect;
  function is_current_locked (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  function cache_current_locked
    (self : not null Expander_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False)
    return Boolean;
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Candidate is limited record
    widget : Expander_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision, title_revision, content_revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    constraints : Guiyom.Measure_Constraints;
    allocation : Guiyom.Rect := (others => 0);
    title_inset, title_origin, content_inset, vertical_padding :
      Guiyom.Extent := 0;
    base_header_height, header_padding_total, indicator_extent :
      Guiyom.Extent := 0;
    header_height : Guiyom.Extent := 0;
    title : Guiyom.Widget.Label.Label_Access := null;
    content : Guiyom.Widget.Widget_Access := null;
    title_candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    title_result : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    content_rect : Guiyom.Rect := (others => 0);
    ancestor_visible : Boolean := True;
    visible, expanded, measurement_only : Boolean := False;
    capture_attempted, title_attempted, content_attempted,
      allocation_attempted, publication_attempted : Boolean := False;
    captured, title_prepared, prepared, allocation_ready :
      Boolean := False;
    settlement_started, release_attempted, release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Expander.Prepared;
