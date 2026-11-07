-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Guiyom.Widget.Scroll.Prepared;
private with Guiyom.Widget.Layout.Column;
private with Guiyom.Widget.Layout.Grid;
private with Guiyom.Widget.Layout.Grid.Prepared;
private with Guiyom.Widget.Label;
private with Guiyom.Widget.Label.Prepared;
private with Guiyom.Widget.Layout.Box.Planning;
private with Guiyom.Widget.Layout.Box.Prepared;
private with Guiyom.Widget.Layout.Form.Prepared;
private with Guiyom.Widget.Layout.Form;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
private with Guiyom.Text_Layout_Factory;

-- Bounded Window admission for Scroll/Column/2x3 Button Grid (optional title),
-- the exact eleven-sibling Layouts Column, or the actual Basics log's sole
-- Label under a bilateral Scrollable Viewport. The original Grid/Label stages
-- or the new Column Box plus separately owned Form stage exclusively retain
-- descendants; Scroll owns only the Viewport and the publication axis guard.
package Guiyom.Widget.Scroll_Viewport.Prepared is
  -- One-time private construction after exact sole content adoption, before
  -- connection to a Root_Endpoint. No child identity is stored by this policy.
  -- Content must draw in viewport coordinates, applying its own Coord offset.
  procedure configure_content_projection
    (self : in out Object'Class; content : not null Guiyom.Widget.Widget_Access);
  -- Caller holds the exact current viewport root and separately qualifies
  -- content lifetime/boundary before use. This query reads only policy/slot.
  function content_projection_current_locked
    (self : Object'Class; content : not null Guiyom.Widget.Widget_Access)
    return Boolean;

  -- Private construction only, caller holds the detached Area's exact LCBS.
  -- One-time static callback binding on its exact direct built-in child.
  procedure configure_manual_commit_locked
    (self : in out Object'Class;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     callback : not null Guiyom.Widget.Scroll.Prepared.Manual_Commit_Callback);

  type Frozen_Inputs is record
    horizontal, vertical : Axis_Policy := Scrollable;
    allocation : Guiyom.Rect := (others => 0);
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    horizontal_scroll : Guiyom.Widget.Scroll.Snapshot;
    vertical_scroll : Guiyom.Widget.Scroll.Snapshot;
    horizontal_revision, vertical_revision : Interfaces.Unsigned_64 := 0;
  end record;

  type Projection is record
    content : Guiyom.Rect := (others => 0);
    clip : Guiyom.Rect := (others => 0);
    horizontal_scroll : Guiyom.Widget.Scroll.Snapshot;
    vertical_scroll : Guiyom.Widget.Scroll.Snapshot;
  end record;

  -- Initial bounded Window admission is intentionally asymmetric and exact.
  -- Other axis policies continue through legacy layout.
  function policy_supported_locked
    (self : not null Scroll_Viewport_Access;
     allow_generic_content : Boolean := False)
    return Boolean;
  -- Closed root generic Column capability, including at most one flat Form.
  -- Caller first proves the complete current tree on the original boundary.
  -- The existing View uniquely owns any participating Form; nested Boxes and
  -- Stack-owned Column pages do not acquire this external-owner permission.
  function generic_content_topology_supported_locked
    (column, boundary : not null Guiyom.Widget.Widget_Access) return Boolean;
  -- Additional exact sibling sequence in the Demo Layouts page, excluding
  -- deeper user-defined topologies. Whole-root eligibility still validates
  -- every descendant (including hidden nodes) before any candidate capture.
  function layouts_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean;
  -- Exact 1-6 expanded navigation groups plus a final action Button.
  -- The full twelve-page Demo remains excluded.
  function navigation_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean;

  -- Selected Progress content only; does not admit hidden measurement.
  function flat_labels_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean;

  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- The caller owns a Window/root call lease and holds its exact LCBS.
  -- Before borrowed topology reads it proves every current descendant,
  -- including private owned children, on this boundary; cache calls owe the
  -- same fresh proof. This owner API does not authorize Window admission.
  -- Partial capture retains obligations and MUST be settled off LCBS.
  procedure capture_locked
    (item : in out Candidate;
     self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     -- Null preserves the sole direct Window-Viewport contract. A nonnull
     -- actual Box parent captures a *candidate only*: the enclosing Window
     -- must later supply an owner-complete, axis-guarded publication.
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     measurement_only : Boolean := False;
     -- Owner-only generic Column lane: actual parent/ordinal, including a
     -- locally hidden View in intrinsic mode. No Window/Stack admission grant.
     allow_generic_content : Boolean := False);

  -- These functions return values only: no borrowed Widget/Scroll pointers.
  function frozen (item : Candidate) return Frozen_Inputs;
  function project
    (values : Frozen_Inputs; measured_content : Guiyom.Size)
    return Projection;

  -- One nested Label?/Grid/Column scalar preparation; no Widget geometry, Scroll
  -- state, or cache is changed. All Provider work finishes off root LCBS.
  procedure prepare_nested (item : in out Candidate);
  function nested_ready_locked (item : Candidate) return Boolean;
  function measured_column (item : Candidate) return Guiyom.Measure_Result;
  -- Pure original Viewport on_measure scalar composition from the frozen
  -- content envelope; suitable for a borrowed Box child measure slot.
  function measured_viewport (item : Candidate) return Guiyom.Measure_Result;
  -- A measured candidate cannot be silently reused after Box assigns a
  -- different final child rectangle. Re-capture and remeasure off LCBS.
  function matches_allocation
    (item : Candidate; allocation : Guiyom.Rect) return Boolean;
  function nested_grid_allocation (item : Candidate) return Guiyom.Rect;
  function prepared_projection (item : Candidate) return Projection;
  -- The caller must own the exact Window LCBS and Pair_Guard. No observer,
  -- callback, Provider or cleanup is permitted until after both are released.
  -- Once-only publication consumes only fully prepared immutable values.
  function expected_axes (item : Candidate)
    return Guiyom.Widget.Scroll.Prepared.Pair_Observation;
  -- Read only after the Window has validated the published Viewport cache
  -- under its original LCBS. The final two-root cache gate then compares
  -- both value/revision witnesses under one all-axis Multi_Guard.
  function cached_axes_locked (self : not null Scroll_Viewport_Access)
    return Guiyom.Widget.Scroll.Prepared.Pair_Observation;
  function can_publish_pair
    (item : Candidate; guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard)
     return Boolean;
  procedure publish_locked
    (item : in out Candidate;
     guard : in out Guiyom.Widget.Scroll.Prepared.Pair_Guard);
  -- Window-only exact nested Scroll/Bar Row. The caller owns a root LCBS,
  -- validated Box/Bar candidates and the sole Multi_Guard over this pair.
  -- The multi guard never nests a separate Pair_Guard.
  function can_publish_nested
    (item : Candidate; guard : Guiyom.Widget.Scroll.Prepared.Multi_Guard)
    return Boolean;
  procedure publish_nested_locked
    (item : in out Candidate;
     guard : in out Guiyom.Widget.Scroll.Prepared.Multi_Guard);
  -- For two distinct Window-owned Rows, the Window first revalidates every
  -- candidate under LCBS, then matches and preflights *all* axis pairs under
  -- its one Multi_Guard, then calls set_geometries once before any Widget
  -- publication. Neither function acquires locks or writes Context state.
  function batch_nested_ready (item : Candidate) return Boolean;
  procedure publish_nested_after_axes_locked
    (item : in out Candidate;
     observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation);
  -- Intrinsic content: no axis update, Geometry commit or ordinary cache.
  -- Caller preflights all current descendants and every participating axis
  -- before this callback-free scalar publication under the original root.
  procedure publish_measurement_locked (item : in out Candidate);
  -- Caller freshly proves the complete current subtree and enclosing input
  -- constraint epoch on the original root, before acquiring any axis guard.
  -- Window geometry-only preflight, after its positive published geometry
  -- proof under the original LCBS. The immutable stamp is never retained.
  -- Ordinary cache/currentness and publication remain strict. Window still
  -- owes the final ordered all-axis non-offset witness before seeding.
  function geometry_measurement_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary, expected_parent : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean;

  function measurement_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary, expected_parent : not null Guiyom.Widget.Widget_Access;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean;
  -- Called by Window only after LCBS and the paired Scroll guard are released.
  procedure complete_publication (item : in out Candidate);
  -- Window geometry-only preflight, after its positive published geometry
  -- proof under the original LCBS. The immutable stamp is never retained.
  -- Ordinary cache/currentness and publication remain strict. Window still
  -- owes the final ordered all-axis non-offset witness before seeding.
  function geometry_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean;

  function cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean;

  -- Capture freshness is only a witness, never standalone commit authority.
  -- Window publication also retains its original LCBS and paired Scroll guard.
  function is_current_locked (item : Candidate) return Boolean;

  -- Off root/axes: successful repeats are no-ops; uncertain repeats refuse
  -- before revisiting a child or Provider. Preserve unresolved ownership.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);

private
  type Candidate is limited record
    viewport : Scroll_Viewport_Access := null;
    column : Guiyom.Widget.Layout.Column.Column_Access := null;
    grid : Guiyom.Widget.Layout.Grid.Grid_Access := null;
    title : Guiyom.Widget.Label.Label_Access := null;
    log_label : Guiyom.Widget.Label.Label_Access := null;
    prepared_log_label : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    log_label_revision : Interfaces.Unsigned_64 := 0;
    log_label_mode : Boolean := False;
    measurement_only : Boolean := False;
    layouts_mode : Boolean := False;
    navigation_mode : Boolean := False;
    flat_labels_mode : Boolean := False;
    generic_content_mode : Boolean := False;
    -- Derived measurement dependency; no duplicate raw arrangement history.
    child_constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    -- Explicit classification, not inferred from a null active owner pointer.
    form_position : Natural := 0;
    form_active : Boolean := False;
    layouts_form : Guiyom.Widget.Layout.Form.Form_Access := null;
    prepared_box : Guiyom.Widget.Layout.Box.Prepared.Candidate_Access := null;
    prepared_form : Guiyom.Widget.Layout.Form.Prepared.Candidate_Access := null;
    boundary : Guiyom.Widget.Widget_Access := null;
    parent : Guiyom.Widget.Widget_Access := null;
    parent_position : Positive := 1;
    parent_revision : Interfaces.Unsigned_64 := 0;
    nested_parent : Boolean := False;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    boundary_revision, viewport_revision, column_revision, grid_revision :
      Interfaces.Unsigned_64 := 0;
    viewport_visible, column_visible, grid_visible : Boolean := False;
    viewport_policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    title_revision : Interfaces.Unsigned_64 := 0;
    title_grow : Natural := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    inputs : Frozen_Inputs;
    column_parameters : Guiyom.Widget.Layout.Box.Planning.Parameters;
    column_policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    grid_grow : Natural := 0;
    prepared_grid : Guiyom.Widget.Layout.Grid.Prepared.Candidate_Access := null;
    prepared_title : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    title_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    title_allocation : Guiyom.Rect := (others => 0);
    nested_attempted, nested_complete, published : Boolean := False;
    column_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    grid_allocation : Guiyom.Rect := (others => 0);
    projected : Projection;
    captured, settlement_started : Boolean := False;
    viewport_release_attempted, column_release_attempted : Boolean := False;
    viewport_release_failed, column_release_failed : Boolean := False;
    -- Nested candidate uniquely pins its actual Box parent until every
    -- descendant, Viewport and uncertain release obligation has settled.
    parent_held, parent_release_attempted, parent_release_failed :
      Boolean := False;
  end record;
end Guiyom.Widget.Scroll_Viewport.Prepared;
