-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with Ada.Task_Identification;

-- Internal bounded Scroll owner guards. The caller must retain all Context
-- lifetimes (or their supplying Widget) until release. All callers acquire
-- Window/root LCBS before this guard; callbacks, Provider work, deallocation
-- and waits for another owner are forbidden while the guard is held.
package Guiyom.Widget.Scroll.Prepared is
  -- Pure page displacement; does not acquire or mutate a Context.
  function page_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord;

  -- Immutable built-in manual intent. Under the exact source root LCBS,
  -- commit=False admits the owner before mutation; commit=True acknowledges
  -- effective movement before unlock/notification and must return True.
  -- No owner mutation occurs between phases. Static bounded nonraising scalar
  -- work only: no allocation, locks, reentry, callbacks, provider/native work
  -- or retained payload. Rejected/no-op movement has no commit=True call.
  type Manual_Commit_Callback is access function
    (source : not null Guiyom.Widget.Widget_Access; commit : Boolean) return Boolean;
  function line_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord;
  function distance_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord;

  type Observation is record
    value : Snapshot;
    revision : Interfaces.Unsigned_64 := 0;
  end record;

  -- One-axis conditional commit for an already LCBS-qualified interaction.
  -- The caller pins the lease and acquires root LCBS before this state mutex.
  -- No notification is delivered; notify only after releasing root LCBS.
  function observe (lease : Context_Lease) return Observation;
  function try_set_offset
    (lease : Context_Lease; expected : Observation; value : Guiyom.Coord;
     changed : out Boolean) return Boolean;

  type Pair_Observation is record
    horizontal, vertical : Observation;
  end record;

  type Pair_Guard is limited private;

  -- Stable borrowed identity: both the owning Context and the Scroll_Bar's
  -- retained lease must remain live until this root-LCBS check completes.
  -- No mutex is acquired and no lease is copied or released.
  function same_context
    (lease : Context_Lease; expected : Context) return Boolean;

  -- Both exact state mutexes are held in one stable address order, so
  -- observations and later callback-free commit can validate both axes
  -- while offset mutations are excluded. Nesting/reacquisition is invalid.
  procedure acquire_pair
    (horizontal, vertical : in out Context;
     guard : in out Pair_Guard);
  function observe_pair (guard : Pair_Guard) return Pair_Observation;
  function matches
    (guard : Pair_Guard; expected : Pair_Observation) return Boolean;
  -- Both geometry updates are preflighted and committed under the two state
  -- mutexes; if either extent or revision is invalid, neither state changes.
  -- No observer callback or Widget publication runs inside this operation.
  procedure set_geometry_pair
    (guard : in out Pair_Guard;
     h_viewport, h_content, v_viewport, v_content : Guiyom.Coord);
  function geometry_pair_admissible
    (guard : Pair_Guard;
     h_viewport, h_content, v_viewport, v_content : Guiyom.Coord)
     return Boolean;
  -- Atomic two-axis offset update; preflight both revisions before mutation.
  -- The returned changed flags select later off-LCBS notification.
  procedure set_offset_pair
    (guard : in out Pair_Guard;
     horizontal, vertical : Guiyom.Coord;
     horizontal_changed, vertical_changed : out Boolean);
  -- Requires an exact Context lease and no logical/Scroll owner lock.
  procedure notify (lease : in out Context_Lease);
  -- Only after a successful offset-only mutation, off root/axis locks.
  -- Publication notifications retain the conservative notify entry point.
  procedure notify_offset_change (lease : in out Context_Lease);

  -- Explicit release is mandatory before leaving root LCBS. Automatic
  -- finalization also releases after exceptions, but never owns Context
  -- lifetime or creates Scroll observer notifications.
  procedure release_pair (guard : in out Pair_Guard);

  -- Pair admission remains seven Viewports. Mixed batches additionally admit
  -- one real List axis; a List never contributes a fabricated second axis.
  -- No new state owner: this is a bounded, task-affine guard over the
  -- existing Scroll Context mutexes, acquired after the Window LCBS.
  MAX_GUARDED_VIEWPORTS : constant := 7;
  MAX_GUARDED_AXES : constant := 2 * MAX_GUARDED_VIEWPORTS + 1;
  type Context_Pair is record
    horizontal, vertical : Context_Access := null;
  end record;
  type Context_Pairs is array (Positive range <>) of Context_Pair;
  type Pair_Observations is array (Positive range <>) of Pair_Observation;
  type Pair_Geometry is record
    h_viewport, h_content, v_viewport, v_content : Guiyom.Coord := 0;
  end record;
  type Pair_Geometries is array (Positive range <>) of Pair_Geometry;
  type Multi_Guard is limited private;

  type Contexts is array (Positive range <>) of Context_Access;
  type Observations is array (Positive range <>) of Observation;
  type Axis_Update is record
    viewport, content, offset : Guiyom.Coord := 0;
    line_step : Guiyom.Coord := Guiyom.DEFAULT_SCROLL_STEP;
  end record;
  type Axis_Updates is array (Positive range <>) of Axis_Update;
  type Axis_Changes is array (Positive range <>) of Boolean;

  -- One normalized set of 1..MAX_GUARDED_AXES distinct axes, including
  -- mixed single and paired owners. Logical indices are 1..Length in input order, independent
  -- of the input array's lower bound; locking uses one canonical address order.
  -- Empty, excessive, null and duplicate state input is rejected before locks.
  -- Do not nest this guard with any other Scroll guard or reacquire an axis.
  procedure acquire_axes (axes : Contexts; guard : in out Multi_Guard);
  function observe_axis
    (guard : Multi_Guard; index : Positive) return Observation;
  function matches_axes
    (guard : Multi_Guard; expected : Observations) return Boolean;

  -- Validate the entire batch before mutation: nonnegative geometry, positive
  -- line step and sufficient revision space. Offset clamps to the NEW geometry.
  -- This does not validate an expected observation; callers must use matches_axes
  -- under the same uninterrupted guard when conditional publication is needed.
  -- Each effective Snapshot change advances its axis revision exactly once;
  -- a normalized no-op remains admissible even at a saturated revision.
  function updates_admissible
    (guard : Multi_Guard; values : Axis_Updates) return Boolean;
  procedure set_updates
    (guard : in out Multi_Guard; values : Axis_Updates;
     offset_changed : out Axis_Changes);
  -- Result flags report offset changes ONLY, in logical input order. No
  -- notification occurs here; any required notify runs after axes AND root
  -- have been released, while the exact supplying Context lease remains live.
  procedure release_axes (guard : in out Multi_Guard);

  -- Reject empty/over-budget/duplicate/retired-axis input before acquiring
  -- *any* mutex. The caller retains every Context owner through release.
  -- All exact axis locks, not each pair in turn, use one address order.
  -- Pair wrappers require an even axis count and map pair i to axes 2i-1/2i.
  procedure acquire_pairs
    (pairs : Context_Pairs; guard : in out Multi_Guard);
  function observe_pair
    (guard : Multi_Guard; index : Positive) return Pair_Observation;
  function matches
    (guard : Multi_Guard; expected : Pair_Observations) return Boolean;
  -- Preflight the *entire* batch before the first axis update. A stale
  -- snapshot or saturated revision blocks whole-Window publication.
  function geometries_admissible
    (guard : Multi_Guard; values : Pair_Geometries) return Boolean;
  procedure set_geometries
    (guard : in out Multi_Guard; values : Pair_Geometries);
  procedure release_pairs (guard : in out Multi_Guard);

private
  type Pair_Guard is new Ada.Finalization.Limited_Controlled with record
    horizontal, vertical : Shared_State_Access := null;
    first, second : Shared_State_Access := null;
    owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
  end record;
  overriding procedure Finalize (guard : in out Pair_Guard);

  type State_Pair is record
    horizontal, vertical : Shared_State_Access := null;
  end record;
  type Ordered_States is array
    (Positive range 1 .. MAX_GUARDED_AXES)
    of Shared_State_Access;
  type Multi_Guard is new Ada.Finalization.Limited_Controlled with record
    members : Ordered_States := [others => null];
    ordered : Ordered_States := [others => null];
    count : Natural := 0;
    owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
  end record;
  overriding procedure Finalize (guard : in out Multi_Guard);
end Guiyom.Widget.Scroll.Prepared;
