-- ============================================================================
-- guiyom-widget-scroll.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Finalization;
private with Ada.Exceptions;
private with Interfaces;

package Guiyom.Widget.Scroll is

  MAX_OBSERVERS_PER_CONTEXT : constant := 64;

  type Snapshot is record
    offset          : Guiyom.Extent := 0;
    viewport_extent : Guiyom.Extent := 0;
    content_extent  : Guiyom.Extent := 0;
    line_step       : Guiyom.Extent := Guiyom.Extent(Guiyom.DEFAULT_SCROLL_STEP);
  end record;

  type Context is tagged limited private;
  type Context_Access is access all Context;

  -- Pins shared Scroll state independently of Context object storage.  The
  -- token is limited and automatically releases its pin at scope finalization;
  -- explicit release is available for deterministic teardown. The last value
  -- handle must be observer-free: explicitly detach/close before releasing it.
  -- A non-last release does not close the surviving handles' observer channel.
  type Context_Lease is limited private;

  procedure acquire
    (self  : in out Context;
     lease : in out Context_Lease);

  procedure acquire
    (source : in out Context_Lease;
     lease  : in out Context_Lease);

  procedure release (lease : in out Context_Lease);

  function get_snapshot (self : in out Context) return Snapshot;
  function get_snapshot (lease : in out Context_Lease) return Snapshot;

  procedure set_offset
    (self   : in out Context;
     offset : Guiyom.Coord);

  procedure set_offset
    (lease  : in out Context_Lease;
     offset : Guiyom.Coord);

  function get_offset (self : in out Context) return Guiyom.Coord;

  -- Sets the semantic extent of one line movement.  The value is positive and
  -- does not itself change the current offset or notify observers.
  procedure set_line_step
    (self      : in out Context;
     line_step : Guiyom.Coord);

  -- Relative movement is committed atomically with range clamping under the
  -- Scroll owner.  Signed counts may span the complete Coord range.
  procedure move_lines
    (self  : in out Context;
     count : Guiyom.Coord);

  -- Atomic displacement in logical coordinates, independent of line/page size.
  procedure move_distance
    (self : in out Context; distance : Guiyom.Coord);

  procedure move_distance
    (lease : in out Context_Lease; distance : Guiyom.Coord);

  procedure move_lines
    (lease : in out Context_Lease;
     count : Guiyom.Coord);

  procedure move_pages
    (self  : in out Context;
     count : Guiyom.Coord);

  procedure move_pages
    (lease : in out Context_Lease;
     count : Guiyom.Coord);

  procedure set_geometry
    (self            : in out Context;
     viewport_extent : Guiyom.Coord;
     content_extent  : Guiyom.Coord);

  function get_viewport_extent (self : in out Context) return Guiyom.Coord;
  function get_content_extent (self : in out Context) return Guiyom.Coord;
  function get_max_offset (self : in out Context) return Guiyom.Coord;

  -- Registration owns one live hold until detach or explicit close. Duplicate
  -- Active registration is a no-op after open/Alive admission. A retiring or
  -- releasing registration cannot be reopened until its exact hold is settled.
  -- Registration beyond the fixed bound is rejected.
  procedure attach
    (self   : in out Context;
     target : Guiyom.Widget.Widget_Access);

  procedure attach
    (lease  : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access);

  procedure detach
    (self   : in out Context;
     target : Guiyom.Widget.Widget_Access);

  -- An inactive lease has no subscription; detach is a no-op.
  procedure detach
    (lease  : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access);

  type Close_Result is (Completed, Pending);

  -- Irreversibly stop new observers/notifications and settle all existing
  -- observer holds. Pending retains exact in-flight ownership in this state;
  -- keep a value handle until Completed. Values remain independently usable.
  procedure close_observers (self : in out Context; result : out Close_Result);
  procedure close_observers
    (lease : in out Context_Lease; result : out Close_Result);

  -- Borrower-specific readiness; does not close other subscriptions.
  -- An inactive lease is already detached (partial constructor cleanup).
  function observer_detached
    (self : in out Context; target : Guiyom.Widget.Widget_Access) return Boolean;
  function observer_detached
    (lease : in out Context_Lease;
     target : Guiyom.Widget.Widget_Access) return Boolean;

private
  type Relative_Unit is (Line_Unit, Page_Unit, Distance_Unit);
  -- Pure clamped displacement shared by ordinary and qualified transactions.
  function relative_offset
    (value : Snapshot; count : Guiyom.Coord; unit : Relative_Unit)
    return Guiyom.Extent;

  type Target_Phase is (Empty, Active, Retired, Releasing, Faulted);
  type Target_Entry is limited record
    target    : Guiyom.Widget.Widget_Access := null;
    phase     : Target_Phase := Empty;
    in_flight : Natural := 0;
    hold      : Guiyom.Widget.Live_Hold;
    failure   : Ada.Exceptions.Exception_Occurrence;
  end record;

  type Target_Table is array
    (Positive range 1 .. MAX_OBSERVERS_PER_CONTEXT) of Target_Entry;

  type Shared_State is limited record
    current         : Snapshot;
    -- Non-wrapping, owner-local witness for every effective value mutation.
    change_revision : Interfaces.Unsigned_64 := 1;
    targets         : Target_Table;
    observer_count  : Natural := 0;
    reference_count : Natural := 1;
    batch_count     : Natural := 0;
    observers_open  : Boolean := True;
    mutex           : Guiyom.Mutex;
  end record;

  type Shared_State_Access is access all Shared_State;

  -- Internal off-lock notification; caller retains the exact state lifetime.
  type Notification_Kind is (Geometry_Changed, Offset_Changed);
  procedure notify_targets
    (state : Shared_State_Access; kind : Notification_Kind := Geometry_Changed);

  -- Called only while this exact Context state mutex is held. The guarded
  -- two-axis path preflights both revisions before calling this twice.
  procedure commit_geometry_locked
    (state : in out Shared_State;
     viewport_extent, content_extent : Guiyom.Extent);


  type Context is new Ada.Finalization.Limited_Controlled with record
    state : Shared_State_Access := null;
  end record;

  overriding procedure initialize (self : in out Context);
  overriding procedure finalize (self : in out Context);

  type Lease_Holder is new Ada.Finalization.Limited_Controlled with record
    state : Shared_State_Access := null;
  end record;

  overriding procedure finalize (holder : in out Lease_Holder);

  type Context_Lease is limited record
    holder : Lease_Holder;
  end record;

end Guiyom.Widget.Scroll;
