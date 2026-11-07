-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Widget.Button.Prepared;
limited private with Guiyom.Widget.Layout.Box.Prepared;

-- A Window-root-bound, Box-owned Stack: 2..12 exact Button or bounded Column
-- pages, plus Window-mapped exact direct View pages. Each page retains a child
-- candidate or a direct Widget hold; only the selected page
-- is arranged, while participating hidden descendants receive measurement.
-- Known page Scroll/Bar Rows are borrowed scalar bridges, never Stack-owned
-- View candidates. The original Window enumerates every independent pair,
-- enforces its unchanged node/axis bounds and authorizes the complete batch.
-- No new Stack solver, generic Viewport nesting or boundary owner is introduced.
package Guiyom.Widget.Layout.Stack.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Requires exact root LCBS, checked membership, boundary/factory/lifetime.
  -- Enabling allow_page_scroll does not authorize publish_locked.
  -- Explicit intrinsic mode accepts only 2..12 exact Button pages, measures
  -- ALL pages (including selected), and forces only the Stack root. It changes
  -- no Geometry, selection or visibility. It excludes external page Scrolls.
  -- Caller retains the original boundary root throughout off-root work and
  -- settlement; expected_parent is borrowed identity, not a retained owner.
  -- Complete current-tree authority and unique child ownership are premises;
  -- the enclosing constraint epoch also covers original child envelopes.
  function topology_supported_locked
    (self : not null Stack_Access;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False) return Boolean;
  procedure capture_locked
    (item : in out Candidate;
     self : not null Stack_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False);
  -- Borrowed deep Scroll scalar bridge for a known page's exact paired Row.
  -- Window must still own the Scroll candidate and every axis guard.
  function contains_external_scroll
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access) return Boolean;
  function has_external_scroll (item : Candidate) return Boolean;
  function external_scroll_constraints
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access;
     parent_constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints;
  procedure supply_external_scroll_measure
    (item : in out Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result;
     constraints : Guiyom.Measure_Constraints);
  function external_scroll_allocation
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect;
  function external_scroll_measurement
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Result;
  procedure prepare (item : in out Candidate);
  -- Staged parents change only scalar constraints; hidden Button and
  -- direct-Label Column pages' loose intrinsic typography is prepared once.
  -- In both modes this changes only the Stack scalar composition envelope;
  -- child measurements remain at their original captured loose constraints.
  -- A changed typography envelope requires fresh capture, not recomposition.
  procedure recompose_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints);
  function prepared_measurement (item : Candidate)
    return Guiyom.Measure_Result;
  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect);
  function is_current_locked (item : Candidate) return Boolean;
  -- Caller must revalidate the entire root including all hidden descendants.
  -- A nonnull published_root_revision is an immutable copy owned by Window's
  -- geometry-only preflight under this same root LCBS, after positive geometry
  -- epoch/configuration/topology proof. It is never retained or rewritten.
  -- Null preserves strict ordinary currentness; this proof does not authorize
  -- publication, drawing, or bypass any local/ancestor/resource witness.
  function cache_current_locked
    (self : not null Stack_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean;
  -- Scalar-only readiness, after complete root/current and external-owner proof.
  -- Safe to repeat under the axis guard: no boundary acquisition or callbacks.
  function guarded_publication_ready (item : Candidate) return Boolean;
  procedure publish_locked (item : in out Candidate);
  -- Window-only publication after the original root LCBS and all-axis
  -- preflight. This Stack never commits a Scroll Context.
  procedure publish_guarded_scroll_row_locked (item : in out Candidate);
  -- All repeated settlement entries are rejected, even after success.
  -- First pass still attempts independent siblings and preserves first error.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Child_Slot is record
    candidate : Guiyom.Widget.Button.Prepared.Candidate_Access := null;
    column_candidate : access Guiyom.Widget.Layout.Box.Prepared.Candidate :=
      null;
    -- Direct Scroll pages have their own Widget hold, but no View candidate.
    -- This closes the Window's off-root corrective recapture lifetime gap.
    widget : Guiyom.Widget.Widget_Access := null;
    direct_scroll : Boolean := False;
    page_hold : Boolean := False;
    page_release_attempted : Boolean := False;
    page_release_failed : Boolean := False;
    scroll_measure_ready : Boolean := False;
    scroll_constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    scroll_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    revision : Interfaces.Unsigned_64 := 0;
    label_revision : Interfaces.Unsigned_64 := 0;
    visible : Boolean := False;
  end record;
  type Child_Slots is array
    (Positive range 1 .. MAX_PREPARED_PAGES) of Child_Slot;
  type Candidate is limited record
    widget : Stack_Access := null; -- retained until every child settles
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    selected : Guiyom.Widget.Widget_Access := null;
    policy : Guiyom.Size_Policy := Guiyom.DEFAULT_SIZE_POLICY;
    constraints : Guiyom.Measure_Constraints;
    allocation : Guiyom.Rect := (others => 0);
    intrinsic : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    children : Child_Slots;
    count : Natural := 0;
    allow_page_scroll : Boolean := False;
    measurement_only : Boolean := False;
    captured : Boolean := False;
    attempted : Boolean := False;
    prepared : Boolean := False;
    allocation_attempted : Boolean := False;
    allocation_ready : Boolean := False;
    published : Boolean := False;
    settlement_started : Boolean := False;
    release_attempted : Boolean := False;
    release_failed : Boolean := False;
  end record;
end Guiyom.Widget.Layout.Stack.Prepared;
