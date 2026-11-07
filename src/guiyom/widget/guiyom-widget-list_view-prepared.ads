-- Internal bounded immutable-Label List preparation.
-- Candidate ownership must be stored before every fallible operation.
with Interfaces;
with Guiyom.Widget.Scroll.Prepared;
private with Guiyom.Widget.Label.Prepared;
private with Ada.Containers.Vectors;

package Guiyom.Widget.List_View.Prepared is
  type Candidate is limited private;
  type Candidate_Access is access all Candidate;
  function create return Candidate_Access;

  -- Layout/staging *_locked entry points require the complete current original-root
  -- metadata/parent/factory/lifecycle census under uninterrupted root LCBS.
  -- The candidate additionally proves its own receiver/row leases before
  -- private reads. A retained address is never current logical authority.
  function topology_supported_locked
    (self : not null List_View_Access) return Boolean;

  procedure capture_locked
    (item : in out Candidate;
     self : not null List_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     axis : Guiyom.Widget.Scroll.Prepared.Observation;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False);
  -- Pure captured arithmetic/composition, no adapter/model query or rows.
  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result;
  -- Intrinsic/inactive capture is ready with its unchanged Geometry snapshot;
  -- no Box allocation is required or published. Active ordinary requires one.
  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect);
  function matches_allocation (item : Candidate; allocation : Guiyom.Rect)
    return Boolean;

  -- Ordinary active intent only; uses capture's real-axis observation.
  -- No fake horizontal Context is introduced.
  procedure begin_preflight_locked
    (item : in out Candidate;
     remaining_root_nodes : Natural);

  -- Window orchestrates bounded steps; NO validation callback under locks.
  -- next_operation_locked captures every operand into durable candidate
  -- storage. perform_operation accesses ONLY those copied operands outside
  -- ALL root/axis guards. At most one outstanding operation per candidate.
  type Operation_Kind is (Count_Model, Create_Row, Bind_Row, Finished);
  function next_operation_locked (item : in out Candidate)
    return Operation_Kind;
  procedure perform_operation (item : in out Candidate);
  -- Reprove the whole root after callback return before this operation.
  -- For Create_Row, detached Label authority/staging must be established by
  -- the reviewed Label staging API before subsequent root adoption.
  procedure finish_operation_locked
    (item : in out Candidate; current : out Boolean);
  -- Invalid operation phase/pending/completion remains an invariant error.
  -- False rejects stale receiver authority before binding/adoption; no phase
  -- or witness is refreshed. The caller must settle, never replay. Existing
  -- uncertain created-row transfer obligations remain quarantined.
  function has_pending_adoption (item : Candidate) return Boolean;
  procedure adopt_pending_row_locked (item : in out Candidate);
  -- Acquires the pending detached row authority under the original root;
  -- exact C2l staging/factory equality precedes private structural attachment.
  -- Ambiguous transfer retains obligations, never invokes Legacy rollback.

  function binding_complete (item : Candidate) return Boolean;
  -- Window must certainly dispose its OLD container candidate first, retain
  -- this independent candidate, then reprove/capture the WHOLE current tree.
  -- This transition discards all old layout/axis input authority, not holds,
  -- staging claim or successful immutable binding artifacts.
  procedure recapture_locked
    (item : in out Candidate;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     axis : Guiyom.Widget.Scroll.Prepared.Observation;
     ancestor_visible : Boolean);
  function capture_rows_locked
    (item : in out Candidate;
     axis : Guiyom.Widget.Scroll.Prepared.Observation) return Boolean;
  -- After recapture and its set_allocation, checks the fresh plan and captures
  -- exact attached Label candidates. False defers without another preflight.
  -- Fresh recomputed allocation, row height, selection/visibility intent,
  -- axis target, row-index sequence and each post-bind row stamp must match.
  -- False defers; there is no recursive preflight/re-capture retry.

  procedure prepare_rows (item : in out Candidate);
  -- Off-root Label.Prepared work only, after fresh artifact/plan validation.
  function is_current_locked (item : Candidate) return Boolean;
  -- Intrinsic/inactive Intent + allocation is ready without callbacks; active
  -- ordinary requires Rows_Ready. Caller proves currentness BEFORE axis guard.
  function guarded_publication_ready (item : Candidate) return Boolean;
  -- Copied real-axis witness, including intrinsic/inactive no-op preservation.
  function expected_axis (item : Candidate)
    return Guiyom.Widget.Scroll.Prepared.Observation;
  function axis_update (item : Candidate)
    return Guiyom.Widget.Scroll.Prepared.Axis_Update;
  procedure publish_after_axis_locked
    (item : in out Candidate;
     observed : Guiyom.Widget.Scroll.Prepared.Observation);
  procedure publish_measurement_locked (item : in out Candidate);
  -- Once-only selected-item offset notification, after root and axes exit.
  procedure complete_publication (item : in out Candidate);
  -- Publication attempt fenced before effects; availability is committed
  -- last. No Widget lease acquisition, callback, Provider call or deallocation. Partial failure is
  -- unavailable, never rollback. Intrinsic never claims/materializes pool or
  -- changes Scroll, Geometry, visibility, caret/input or binding state.

  function cache_current_locked
    (self : not null List_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False) return Boolean;
  function cached_axis_locked (self : not null List_View_Access)
    return Guiyom.Widget.Scroll.Prepared.Observation;
  -- Requires a real List publication witness plus each row cache and exact
  -- axis/mode/index mapping. Initial scalar equality is not authority.

  -- Cleanup alone may reacquire CURRENT live receiver authority to clear this
  -- candidate's exclusive scalar busy claim after a move/detach. It may not
  -- inspect the old pool or publish layout on that authority. Retired receiver:
  -- skip flag restoration. Copied row/adapter obligations settle off LCBS;
  -- uncertain authority/transfer/release retains obligations without retry.
  procedure settle (item : in out Candidate);
  function is_settled (item : Candidate) return Boolean;
  procedure dispose (item : in out Candidate_Access);
private
  type Phase_Kind is
    (Empty, Intent, Preflight, Bound, Fresh, Failed, Rows_Captured, Rows_Ready,
     Publication_Attempted, Settlement_Started, Settled);
  type Row_Obligation is record
    widget : Guiyom.Widget.Widget_Access := null;
    label_candidate : Guiyom.Widget.Label.Prepared.Candidate_Access := null;
    binding_revision : Interfaces.Unsigned_64 := 0;
    model_index : Natural := 0;
    held, exclusive, bound : Boolean := False;
    uncertain : Boolean := False;
  end record;
  package Row_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Row_Obligation);
  type Candidate is limited record
    phase : Phase_Kind := Empty;
    widget : List_View_Access := null;
    parent, boundary : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    revision : Interfaces.Unsigned_64 := 0;
    theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    text_factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    adapter : Guiyom.Adapters.List_Adapter_Access := null;
    rows : Row_Vectors.Vector;
    allocation, binding_allocation : Guiyom.Rect := (others => 0);
    measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    axis_lease : Guiyom.Widget.Scroll.Context_Lease;
    axis_held : Boolean := False;
    notify_required, completion_attempted, completion_failed : Boolean := False;
    publication_succeeded : Boolean := False;
    axis_before : Guiyom.Widget.Scroll.Prepared.Observation;
    axis_target, binding_axis_target : Guiyom.Widget.Scroll.Prepared.Axis_Update;
    binding_height : Guiyom.Coord := 0;
    item_height : Guiyom.Coord := 0;
    selected_index, model_count, first_index, needed_rows : Natural := 0;
    remaining_nodes, operation_slot : Natural := 0;
    operation : Operation_Kind := Finished;
    created_row : Guiyom.Widget.Widget_Access := null;
    created_held : Boolean := False;
    returned_count : Natural := 0;
    local_visible, visible, measurement_only : Boolean := False;
    visibility_pending, allocation_ready, claim_owned : Boolean := False;
    adapter_held, operation_pending, operation_attempted : Boolean := False;
    operation_complete, receiver_held : Boolean := False;
    cleanup_failed, transfer_uncertain : Boolean := False;
  end record;
end Guiyom.Widget.List_View.Prepared;
