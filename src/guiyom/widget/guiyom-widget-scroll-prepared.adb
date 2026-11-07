-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System.Storage_Elements;

package body Guiyom.Widget.Scroll.Prepared is
  function line_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord is
  begin
    return Guiyom.Coord(relative_offset(value, count, Line_Unit));
  end line_offset;
  function distance_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord is
  begin
    return Guiyom.Coord(relative_offset(value, count, Distance_Unit));
  end distance_offset;

  function page_offset (value : Snapshot; count : Guiyom.Coord) return Guiyom.Coord is
  begin
    return Guiyom.Coord(relative_offset(value, count, Page_Unit));
  end page_offset;

  use type System.Storage_Elements.Integer_Address;
  use type Interfaces.Unsigned_64;
  use type Ada.Task_Identification.Task_Id;

  function observe (lease : Context_Lease) return Observation is
    state : constant Shared_State_Access := lease.holder.state;
    result : Observation;
  begin
    if state = null then
      raise Program_Error with "Guiyom.Scroll.Prepared: observation needs lease";
    end if;
    state.mutex.lock;
    result := (value => state.current, revision => state.change_revision);
    state.mutex.unlock;
    return result;
  end observe;

  function try_set_offset
    (lease : Context_Lease; expected : Observation; value : Guiyom.Coord;
     changed : out Boolean) return Boolean
  is
    state : constant Shared_State_Access := lease.holder.state;
    maximum, target : Guiyom.Extent;
  begin
    changed := False;
    if state = null then
      raise Program_Error with "Guiyom.Scroll.Prepared: commit needs lease";
    end if;
    state.mutex.lock;
    begin
      if state.change_revision /= expected.revision or else
         state.current /= expected.value
      then
        state.mutex.unlock;
        return False;
      end if;
      maximum := state.current.content_extent -
        Guiyom.Extent'min(state.current.content_extent, state.current.viewport_extent);
      target := (if value <= 0 then 0 else
        Guiyom.Extent'min(Guiyom.Extent(value), maximum));
      if target /= state.current.offset then
        if state.change_revision = Interfaces.Unsigned_64'Last then
          raise Program_Error with "Guiyom.Scroll.Prepared: offset revision exhausted";
        end if;
        state.change_revision := state.change_revision + 1;
        state.current.offset := target;
        changed := True;
      end if;
    exception
      when others => state.mutex.unlock; raise;
    end;
    state.mutex.unlock;
    return True;
  end try_set_offset;

  function same_context
    (lease : Context_Lease; expected : Context) return Boolean is
  begin
    return lease.holder.state /= null and then
      expected.state /= null and then lease.holder.state = expected.state;
  end same_context;

  procedure acquire_pair
    (horizontal, vertical : in out Context;
     guard : in out Pair_Guard)
  is
    h : constant Shared_State_Access := horizontal.state;
    v : constant Shared_State_Access := vertical.state;
    first, second : Shared_State_Access;
  begin
    if guard.first /= null or else guard.second /= null then
      raise Program_Error with "Guiyom.Scroll.Prepared: guard already active";
    end if;
    if h = null or else v = null or else h = v then
      raise Program_Error with "Guiyom.Scroll.Prepared: invalid axis owners";
    end if;
    if System.Storage_Elements.To_Integer(h.all'Address) <
       System.Storage_Elements.To_Integer(v.all'Address)
    then
      first := h;
      second := v;
    else
      first := v;
      second := h;
    end if;
    first.mutex.lock;
    begin
      second.mutex.lock;
    exception
      when others => first.mutex.unlock; raise;
    end;
    guard.horizontal := h;
    guard.vertical := v;
    guard.first := first;
    guard.second := second;
    guard.owner := Ada.Task_Identification.Current_Task;
  end acquire_pair;

  function observe_pair (guard : Pair_Guard) return Pair_Observation is
  begin
    if guard.first = null or else guard.second = null or else
       guard.owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with "Guiyom.Scroll.Prepared: inactive or foreign guard";
    end if;
    return
      (horizontal => (value => guard.horizontal.current,
                      revision => guard.horizontal.change_revision),
       vertical   => (value => guard.vertical.current,
                      revision => guard.vertical.change_revision));
  end observe_pair;

  function matches
    (guard : Pair_Guard; expected : Pair_Observation) return Boolean
  is
    current : constant Pair_Observation := observe_pair (guard);
  begin
    return current.horizontal = expected.horizontal and then
      current.vertical = expected.vertical;
  end matches;

  function geometry_pair_admissible
    (guard : Pair_Guard;
     h_viewport, h_content, v_viewport, v_content : Guiyom.Coord)
     return Boolean is
  begin
    if guard.first = null or else guard.second = null or else
      guard.owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with "Guiyom.Scroll.Prepared: inactive guard";
    end if;
    if h_viewport < 0 or else h_content < 0 or else
       v_viewport < 0 or else v_content < 0
    then
      return False;
    end if;
    return not
      (((guard.horizontal.current.viewport_extent /= Guiyom.Extent(h_viewport)
          or else
         guard.horizontal.current.content_extent /= Guiyom.Extent(h_content))
        and then
        guard.horizontal.change_revision = Interfaces.Unsigned_64'Last)
       or else
       ((guard.vertical.current.viewport_extent /= Guiyom.Extent(v_viewport)
          or else
         guard.vertical.current.content_extent /= Guiyom.Extent(v_content))
        and then
        guard.vertical.change_revision = Interfaces.Unsigned_64'Last));
  end geometry_pair_admissible;

  procedure set_geometry_pair
    (guard : in out Pair_Guard;
     h_viewport, h_content, v_viewport, v_content : Guiyom.Coord)
  is
    h : constant Shared_State_Access := guard.horizontal;
    v : constant Shared_State_Access := guard.vertical;
    hv, hc, vv, vc : Guiyom.Extent;
  begin
    if guard.first = null or else guard.second = null or else
       guard.owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: inactive or foreign geometry guard";
    end if;
    if h_viewport < 0 or else h_content < 0 or else
       v_viewport < 0 or else v_content < 0
    then
      raise Constraint_Error with "Guiyom.Scroll.Prepared: negative geometry";
    end if;
    hv := Guiyom.Extent(h_viewport);
    hc := Guiyom.Extent(h_content);
    vv := Guiyom.Extent(v_viewport);
    vc := Guiyom.Extent(v_content);
    -- Preflight both axes before changing either. A saturated revision
    -- cannot leave half of a new viewport geometry published.
    if ((h.current.viewport_extent /= hv or else
         h.current.content_extent /= hc) and then
        h.change_revision = Interfaces.Unsigned_64'Last) or else
       ((v.current.viewport_extent /= vv or else
         v.current.content_extent /= vc) and then
        v.change_revision = Interfaces.Unsigned_64'Last)
    then
      raise Program_Error with "Guiyom.Scroll.Prepared: revision exhausted";
    end if;
    commit_geometry_locked(h.all, hv, hc);
    commit_geometry_locked(v.all, vv, vc);
  end set_geometry_pair;

  procedure set_offset_pair
    (guard : in out Pair_Guard;
     horizontal, vertical : Guiyom.Coord;
     horizontal_changed, vertical_changed : out Boolean)
  is
    current : constant Pair_Observation := observe_pair(guard);
    function bounded (value : Guiyom.Coord; state : Snapshot)
      return Guiyom.Extent is
      maximum : constant Guiyom.Extent := state.content_extent -
        Guiyom.Extent'min(state.content_extent, state.viewport_extent);
    begin
      return (if value <= 0 then 0 else
        Guiyom.Extent'min(Guiyom.Extent(value), maximum));
    end bounded;
    h : constant Guiyom.Extent := bounded(horizontal, current.horizontal.value);
    v : constant Guiyom.Extent := bounded(vertical, current.vertical.value);
  begin
    horizontal_changed := False;
    vertical_changed := False;
    if (h /= current.horizontal.value.offset and then
        current.horizontal.revision = Interfaces.Unsigned_64'Last) or else
       (v /= current.vertical.value.offset and then
        current.vertical.revision = Interfaces.Unsigned_64'Last)
    then
      raise Program_Error with "Guiyom.Scroll.Prepared: offset revision exhausted";
    end if;
    if h /= current.horizontal.value.offset then
      guard.horizontal.change_revision := guard.horizontal.change_revision + 1;
      guard.horizontal.current.offset := h;
      horizontal_changed := True;
    end if;
    if v /= current.vertical.value.offset then
      guard.vertical.change_revision := guard.vertical.change_revision + 1;
      guard.vertical.current.offset := v;
      vertical_changed := True;
    end if;
  end set_offset_pair;

  procedure notify (lease : in out Context_Lease) is
  begin
    if lease.holder.state = null then
      raise Program_Error with "Guiyom.Scroll.Prepared: notification needs lease";
    end if;
    notify_targets(lease.holder.state);
  end notify;

  procedure notify_offset_change (lease : in out Context_Lease) is
  begin
    if lease.holder.state = null then
      raise Program_Error with "Guiyom.Scroll.Prepared: notification needs lease";
    end if;
    notify_targets (lease.holder.state, Offset_Changed);
  end notify_offset_change;

  procedure release_pair (guard : in out Pair_Guard) is
    first : constant Shared_State_Access := guard.first;
    second : constant Shared_State_Access := guard.second;
  begin
    if first = null or else second = null or else
       guard.owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with "Guiyom.Scroll.Prepared: inactive or foreign release";
    end if;
    -- No callbacks or reclamation: exactly the two previously acquired locks.
    guard.first := null;
    guard.second := null;
    guard.horizontal := null;
    guard.vertical := null;
    guard.owner := Ada.Task_Identification.Null_Task_Id;
    second.mutex.unlock;
    first.mutex.unlock;
  end release_pair;

  overriding procedure Finalize (guard : in out Pair_Guard) is
  begin
    if guard.first /= null then
      release_pair (guard);
    end if;
  end Finalize;
  -- One total lock order across all exact Context states. Acquiring whole
  -- pairs sequentially could deadlock with another Window's overlapping
  -- pair, even though acquire_pair itself sorts its two states.
  procedure acquire_axes
    (axes : Contexts; guard : in out Multi_Guard)
  is
    members, ordered : Ordered_States := [others => null];
    total, locked : Natural := 0;
    state, key : Shared_State_Access;
    cursor : Natural;
  begin
    if guard.count /= 0 or else
      guard.owner /= Ada.Task_Identification.Null_Task_Id
    then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi guard already active";
    end if;
    if axes'Length not in 1 .. MAX_GUARDED_AXES then
      raise Constraint_Error with
        "Guiyom.Scroll.Prepared: multi guard axis budget";
    end if;
    for axis of axes loop
      if axis = null then
        raise Program_Error with "Guiyom.Scroll.Prepared: null multi axis";
      end if;
      state := axis.state;
      if state = null then
        raise Program_Error with
          "Guiyom.Scroll.Prepared: invalid multi axis owners";
      end if;
      for j in 1 .. total loop
        if members(j) = state then
          raise Program_Error with
            "Guiyom.Scroll.Prepared: duplicate multi axis owner";
        end if;
      end loop;
      total := total + 1;
      members(total) := state;
      ordered(total) := state;
    end loop;

    -- Same canonical address order as Pair_Guard; no allocation or new owner.
    for i in 2 .. total loop
      key := ordered(i);
      cursor := i;
      while cursor > 1 loop
        exit when System.Storage_Elements.To_Integer
          (ordered(cursor - 1).all'Address) <
          System.Storage_Elements.To_Integer (key.all'Address);
        ordered(cursor) := ordered(cursor - 1);
        cursor := cursor - 1;
      end loop;
      ordered(cursor) := key;
    end loop;
    for i in 1 .. total loop
      ordered(i).mutex.lock;
      locked := i;
    end loop;
    guard.members := members;
    guard.ordered := ordered;
    guard.count := total;
    guard.owner := Ada.Task_Identification.Current_Task;
  exception
    when others =>
      -- Publish no guard until the full acquisition succeeds. Release only
      -- the acquired prefix, in reverse canonical order.
      for i in reverse 1 .. locked loop
        ordered(i).mutex.unlock;
      end loop;
      raise;
  end acquire_axes;

  procedure acquire_pairs
    (pairs : Context_Pairs; guard : in out Multi_Guard)
  is
    axes : Contexts(1 .. MAX_GUARDED_AXES) := [others => null];
    count : Natural := 0;
  begin
    if guard.count /= 0 or else
      guard.owner /= Ada.Task_Identification.Null_Task_Id
    then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi guard already active";
    end if;
    if pairs'Length not in 1 .. MAX_GUARDED_VIEWPORTS then
      raise Constraint_Error with
        "Guiyom.Scroll.Prepared: multi guard viewport budget";
    end if;
    for pair of pairs loop
      axes(count + 1) := pair.horizontal;
      axes(count + 2) := pair.vertical;
      count := count + 2;
    end loop;
    acquire_axes(axes(1 .. count), guard);
  end acquire_pairs;

  procedure require_multi
    (guard : Multi_Guard) is
  begin
    if guard.count = 0 or else
      guard.owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: inactive or foreign multi guard";
    end if;
  end require_multi;

  procedure require_pairs (guard : Multi_Guard) is
  begin
    require_multi(guard);
    if guard.count mod 2 /= 0 then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: odd multi axis count for pairs";
    end if;
  end require_pairs;

  function observe_axis
    (guard : Multi_Guard; index : Positive) return Observation is
  begin
    require_multi(guard);
    if index > guard.count then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: out-of-range multi axis";
    end if;
    return (value => guard.members(index).current,
            revision => guard.members(index).change_revision);
  end observe_axis;

  function matches_axes
    (guard : Multi_Guard; expected : Observations) return Boolean is
  begin
    require_multi(guard);
    if expected'Length /= guard.count then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi axis observations shape mismatch";
    end if;
    for i in 1 .. guard.count loop
      if observe_axis(guard, i) /= expected(expected'First + (i - 1)) then
        return False;
      end if;
    end loop;
    return True;
  end matches_axes;

  -- Called only after validating geometry and line-step arguments.
  function normalized (value : Axis_Update) return Snapshot is
    viewport : constant Guiyom.Extent := Guiyom.Extent(value.viewport);
    content : constant Guiyom.Extent := Guiyom.Extent(value.content);
    maximum : constant Guiyom.Extent := content -
      Guiyom.Extent'min(content, viewport);
  begin
    return (offset => (if value.offset <= 0 then 0 else
                       Guiyom.Extent'min(Guiyom.Extent(value.offset), maximum)),
            viewport_extent => viewport, content_extent => content,
            line_step => Guiyom.Extent(value.line_step));
  end normalized;

  function updates_admissible
    (guard : Multi_Guard; values : Axis_Updates) return Boolean is
    target : Axis_Update;
  begin
    require_multi(guard);
    if values'Length /= guard.count then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi updates shape mismatch";
    end if;
    for i in 1 .. guard.count loop
      target := values(values'First + (i - 1));
      if target.viewport < 0 or else target.content < 0 or else
        target.line_step <= 0
      then return False; end if;
      if normalized(target) /= guard.members(i).current and then
        guard.members(i).change_revision = Interfaces.Unsigned_64'Last
      then return False; end if;
    end loop;
    return True;
  end updates_admissible;

  procedure set_updates
    (guard : in out Multi_Guard; values : Axis_Updates;
     offset_changed : out Axis_Changes)
  is
    type Snapshots is array (Positive range 1 .. MAX_GUARDED_AXES)
      of Snapshot;
    targets : Snapshots;
  begin
    offset_changed := [others => False];
    require_multi(guard);
    if values'Length /= guard.count or else
      offset_changed'Length /= guard.count
    then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi updates shape mismatch";
    end if;
    for value of values loop
      if value.viewport < 0 or else value.content < 0 or else
        value.line_step <= 0
      then
        raise Constraint_Error with
          "Guiyom.Scroll.Prepared: invalid multi update geometry or line step";
      end if;
    end loop;
    -- Compute and validate ALL targets before the first state mutation.
    for i in 1 .. guard.count loop
      targets(i) := normalized(values(values'First + (i - 1)));
      if targets(i) /= guard.members(i).current and then
        guard.members(i).change_revision = Interfaces.Unsigned_64'Last
      then
        raise Program_Error with
          "Guiyom.Scroll.Prepared: multi update revision exhausted";
      end if;
    end loop;
    for i in 1 .. guard.count loop
      offset_changed(offset_changed'First + (i - 1)) :=
        targets(i).offset /= guard.members(i).current.offset;
      if targets(i) /= guard.members(i).current then
        guard.members(i).change_revision := guard.members(i).change_revision + 1;
        guard.members(i).current := targets(i);
      end if;
    end loop;
  end set_updates;

  function observe_pair
    (guard : Multi_Guard; index : Positive) return Pair_Observation
  is
    pair : State_Pair;
  begin
    require_pairs(guard);
    if index > guard.count / 2 then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: out-of-range multi pair";
    end if;
    pair := (horizontal => guard.members(2 * index - 1),
             vertical => guard.members(2 * index));
    return
      (horizontal => (value => pair.horizontal.current,
                      revision => pair.horizontal.change_revision),
       vertical => (value => pair.vertical.current,
                    revision => pair.vertical.change_revision));
  end observe_pair;

  function matches
    (guard : Multi_Guard; expected : Pair_Observations) return Boolean
  is
  begin
    require_pairs(guard);
    if expected'Length /= guard.count / 2 then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi observations shape mismatch";
    end if;
    for i in 1 .. guard.count / 2 loop
      if observe_pair(guard, i) /= expected(expected'First + (i - 1)) then
        return False;
      end if;
    end loop;
    return True;
  end matches;

  function geometries_admissible
    (guard : Multi_Guard; values : Pair_Geometries) return Boolean
  is
    pair : State_Pair;
    target : Pair_Geometry;
  begin
    require_pairs(guard);
    if values'Length /= guard.count / 2 then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi geometry shape mismatch";
    end if;
    for i in 1 .. guard.count / 2 loop
      pair := (horizontal => guard.members(2 * i - 1),
               vertical => guard.members(2 * i));
      target := values(values'First + (i - 1));
      if target.h_viewport < 0 or else target.h_content < 0 or else
        target.v_viewport < 0 or else target.v_content < 0
      then
        return False;
      end if;
      if ((pair.horizontal.current.viewport_extent /=
             Guiyom.Extent(target.h_viewport) or else
           pair.horizontal.current.content_extent /=
             Guiyom.Extent(target.h_content)) and then
          pair.horizontal.change_revision = Interfaces.Unsigned_64'Last)
        or else
         ((pair.vertical.current.viewport_extent /=
             Guiyom.Extent(target.v_viewport) or else
           pair.vertical.current.content_extent /=
             Guiyom.Extent(target.v_content)) and then
          pair.vertical.change_revision = Interfaces.Unsigned_64'Last)
      then
        return False;
      end if;
    end loop;
    return True;
  end geometries_admissible;

  procedure set_geometries
    (guard : in out Multi_Guard; values : Pair_Geometries)
  is
    pair : State_Pair;
    target : Pair_Geometry;
  begin
    require_pairs(guard);
    if values'Length /= guard.count / 2 then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi geometry shape mismatch";
    end if;
    for value of values loop
      if value.h_viewport < 0 or else value.h_content < 0 or else
        value.v_viewport < 0 or else value.v_content < 0
      then
        raise Constraint_Error with
          "Guiyom.Scroll.Prepared: negative multi geometry";
      end if;
    end loop;
    if not geometries_admissible(guard, values) then
      raise Program_Error with
        "Guiyom.Scroll.Prepared: multi geometry revision exhausted";
    end if;
    -- The full batch is preflighted under all 2N held mutexes. No observer,
    -- callback, Widget mutation, allocation or external call occurs here.
    for i in 1 .. guard.count / 2 loop
      pair := (horizontal => guard.members(2 * i - 1),
               vertical => guard.members(2 * i));
      target := values(values'First + (i - 1));
      commit_geometry_locked
        (pair.horizontal.all, Guiyom.Extent(target.h_viewport),
         Guiyom.Extent(target.h_content));
      commit_geometry_locked
        (pair.vertical.all, Guiyom.Extent(target.v_viewport),
         Guiyom.Extent(target.v_content));
    end loop;
  end set_geometries;

  procedure release_axes (guard : in out Multi_Guard) is
    saved : Ordered_States;
    count : Natural;
  begin
    require_multi(guard);
    saved := guard.ordered;
    count := guard.count;
    -- Detach the exact captured locks before unlocking: an unexpected
    -- release exception cannot turn Finalize into a destructive retry.
    guard.count := 0;
    guard.owner := Ada.Task_Identification.Null_Task_Id;
    guard.ordered := [others => null];
    guard.members := [others => null];
    for i in reverse 1 .. count loop
      saved(i).mutex.unlock;
    end loop;
  end release_axes;

  procedure release_pairs (guard : in out Multi_Guard) is
  begin
    require_pairs(guard);
    release_axes(guard);
  end release_pairs;

  overriding procedure Finalize (guard : in out Multi_Guard) is
  begin
    if guard.count /= 0 then
      release_axes(guard);
    end if;
  end Finalize;
end Guiyom.Widget.Scroll.Prepared;
