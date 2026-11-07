with Ada.Tags;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.List_View.Prepared is
  use type Ada.Tags.Tag;
  use type Ada.Containers.Count_Type;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Adapters.List_Adapter_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Widget.Label.Prepared.Candidate_Access;
  use type Guiyom.Widget.Scroll.Prepared.Observation;
  use type Guiyom.Widget.Scroll.Prepared.Axis_Update;
  -- Local pool capacity is independent of the enclosing whole-tree budget.
  MAX_ROWS : constant := 256;

  procedure reject (message : String) is
  begin
    raise Program_Error with "Guiyom.List_View.Prepared: " & message;
  end reject;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked (self : not null List_View_Access)
    return Boolean is
  begin
    -- Caller already proved every child metadata lease in the original tree.
    if self.all'Tag /= Object'Tag or else self.adapter = null or else
       not (self.adapter.all in Guiyom.Adapters.Immutable_Label_List_Adapter'Class) or else
       self.pool.length > MAX_ROWS or else
       self.pool.length /= Guiyom.Widget.Object(self.all).children.length
    then return False; end if;
    for i in 1 .. Natural(self.pool.length) loop
      declare
        row : constant Guiyom.Widget.Widget_Access := self.pool(i);
      begin
      if row = null or else Guiyom.Widget.Object(self.all).children(i) /= row or else
         Guiyom.Widget.Object(self.all).cached_lock_target = null then
        return False;
      end if;
      declare
        lease : Guiyom.Widget.Boundary_Lease;
        acquired, valid : Boolean;
      begin
        Guiyom.Widget.try_acquire_on_boundary
          (row.all, Guiyom.Widget.Object(self.all).cached_lock_target, lease, acquired);
        if not acquired then return False; end if;
        begin
          valid := row.all'Tag = Guiyom.Widget.Label.Object'Tag and then
            Guiyom.Widget.Object(row.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
            Guiyom.Widget.Object(row.all).parent = Guiyom.Widget.Widget_Access(self) and then
            Guiyom.Widget.has_child_locked(self.all, row) and then
            Guiyom.Widget.Object(row.all).children.is_empty and then
            not Guiyom.Widget.Object(row.all).is_lock_boundary;
        exception when others => Guiyom.Widget.release(lease); raise; end;
        Guiyom.Widget.release(lease);
        if not valid then return False; end if;
      end;
      end;
    end loop;
    return True;
  end topology_supported_locked;

  procedure capture_values_locked
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints;
     axis : Guiyom.Widget.Scroll.Prepared.Observation; ancestor_visible : Boolean)
  is
    definition : Guiyom.Theme.Definition;
    raw : Guiyom.Measure_Result := (minimum => (0, 0), preferred => (0, 0));
  begin
    Guiyom.validate (constraints);
    item.revision := Guiyom.Widget.Object(item.widget.all).layout_input_revision;
    item.text_factory := item.widget.get_text_layout_factory;
    item.image_factory := item.widget.get_image_resource_factory;
    item.local_visible := Guiyom.Widget.Object(item.widget.all).is_visible;
    item.visible := ancestor_visible and then item.local_visible;
    item.boundary.capture_theme_locked (definition, item.theme_revision);
    item.boundary.capture_scales_locked (item.scales);
    item.axis_before := axis;
    item.axis_target :=
      (viewport => Guiyom.Coord(axis.value.viewport_extent),
       content => Guiyom.Coord(axis.value.content_extent),
       offset => Guiyom.Coord(axis.value.offset),
       line_step => Guiyom.Coord(axis.value.line_step));
    if item.visible then
      raw := layout_intrinsic_locked (item.widget.all, constraints);
      item.measurement := Guiyom.Widget.compose_measure_result
        (raw, Guiyom.Widget.Object(item.widget.all).size_policy, constraints);
    else
      item.measurement := raw;
    end if;
    item.item_height := effective_item_height_locked (item.widget.all);
    item.selected_index := item.widget.selected_index;
    item.visibility_pending := item.widget.selection_visibility_pending or else
      item.widget.arranged_item_height /= item.item_height;
    item.allocation := item.widget.get_geometry;
    item.allocation_ready := item.measurement_only or else not item.visible;
  end capture_values_locked;

  procedure capture_locked
    (item : in out Candidate; self : not null List_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     axis : Guiyom.Widget.Scroll.Prepared.Observation;
     ancestor_visible : Boolean; measurement_only : Boolean := False)
  is
    lease : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
  begin
    if item.phase /= Empty or else item.widget /= null then reject("nonempty capture"); end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, lease, acquired);
    if not acquired then reject("capture boundary changed"); end if;
    begin
      if Guiyom.Widget.Object(self.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         Guiyom.Widget.Object(self.all).parent /= expected_parent or else
         Guiyom.Widget.Object(self.all).layout_input_revision = Interfaces.Unsigned_64'Last or else
         self.prepared_staging or else self.legacy_arrange_depth /= 0 or else
         not topology_supported_locked(self)
      then reject("unsupported capture"); end if;
      item.widget := self;
      item.cleanup_failed := True;
      if not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self)) then
        item.cleanup_failed := False;
        item.widget := null;
        reject("receiver hold refused");
      end if;
      item.receiver_held := True;
      item.cleanup_failed := False;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := lease.generation;
      item.adapter := self.adapter;
      -- Retain may fail after increment but before lease publication (unlock
      -- uncertainty). Quarantine rather than treating an empty lease as proof
      -- that no state reference was acquired.
      item.cleanup_failed := True;
      Guiyom.Widget.Scroll.acquire(self.v_scroll, item.axis_lease);
      item.axis_held := True;
      item.cleanup_failed := False;
      item.measurement_only := measurement_only;
      capture_values_locked(item, constraints, axis, ancestor_visible);
      item.phase := Intent;
    exception
      when others => Guiyom.Widget.release(lease); raise;
    end;
    Guiyom.Widget.release(lease);
  end capture_locked;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    if item.phase not in Intent | Fresh | Rows_Captured | Rows_Ready then reject("measurement phase"); end if;
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    if item.phase not in Intent | Fresh or else item.allocation_ready then reject("allocation phase"); end if;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "List_View Prepared negative allocation";
    end if;
    item.allocation := allocation;
    item.allocation_ready := True;
  end set_allocation;

  function matches_allocation (item : Candidate; allocation : Guiyom.Rect)
    return Boolean is
  begin
    return item.allocation_ready and then item.allocation = allocation;
  end matches_allocation;

  function receiver_current_locked (item : Candidate; revision : Boolean := True)
    return Boolean
  is
    lease : Guiyom.Widget.Boundary_Lease;
    acquired, valid : Boolean;
    definition : Guiyom.Theme.Definition;
    theme_revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    if item.widget = null or else item.boundary = null then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary(item.widget.all, item.boundary, lease, acquired);
    if not acquired then return False; end if;
    begin
      valid := lease.generation = item.generation and then
        Guiyom.Widget.Object(item.widget.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        Guiyom.Widget.Object(item.widget.all).parent = item.parent and then
        Guiyom.Widget.Object(item.widget.all).layout_input_revision < Interfaces.Unsigned_64'Last and then
        (not revision or else Guiyom.Widget.Object(item.widget.all).layout_input_revision = item.revision) and then
        item.widget.adapter = item.adapter and then
        item.widget.get_text_layout_factory = item.text_factory and then
        item.widget.get_image_resource_factory = item.image_factory;
      if valid then
        item.boundary.capture_theme_locked(definition, theme_revision);
        item.boundary.capture_scales_locked(scales);
        valid := theme_revision = item.theme_revision and then scales = item.scales;
      end if;
    exception
      when others => Guiyom.Widget.release(lease); raise;
    end;
    Guiyom.Widget.release(lease);
    return valid;
  end receiver_current_locked;

  function row_current_locked (item : Candidate; row : Guiyom.Widget.Widget_Access)
    return Boolean
  is
    lease : Guiyom.Widget.Boundary_Lease;
    acquired, current : Boolean;
  begin
    if row = null then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary(row.all, item.boundary, lease, acquired);
    if not acquired then return False; end if;
    begin
      current := lease.generation = item.generation and then
        row.all'Tag = Guiyom.Widget.Label.Object'Tag and then
        Guiyom.Widget.Object(row.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        Guiyom.Widget.Object(row.all).parent = Guiyom.Widget.Widget_Access(item.widget) and then
        Guiyom.Widget.has_child_locked(item.widget.all, row) and then
        Guiyom.Widget.Object(row.all).children.is_empty and then
        not Guiyom.Widget.Object(row.all).is_lock_boundary and then
        row.get_text_layout_factory = item.text_factory and then
        row.get_image_resource_factory = item.image_factory;
    exception when others => Guiyom.Widget.release(lease); raise; end;
    Guiyom.Widget.release(lease);
    return current;
  end row_current_locked;

  procedure begin_preflight_locked (item : in out Candidate; remaining_root_nodes : Natural) is
  begin
    if item.phase /= Intent or else not item.allocation_ready or else
       item.measurement_only or else not item.visible or else
       not receiver_current_locked(item) or else item.widget.prepared_staging or else
       item.widget.legacy_arrange_depth /= 0
    then reject("preflight phase or authority"); end if;
    item.widget.prepared_staging := True;
    item.claim_owned := True;
    item.phase := Preflight;
    item.widget.prepared_valid := False;
    item.widget.arrangement_available := False;
    Guiyom.Widget.invalidate_pointer_local_locked
      (item.widget.all, Guiyom.Widget.Pointer_Input, invalidate_focus_receipt => False);
    item.remaining_nodes := Natural'min(remaining_root_nodes, MAX_ROWS - Natural(item.widget.pool.length));
    -- Retain is the adapter's existing bounded lifetime handoff. An exception
    -- is ambiguous and keeps this candidate and the supplying runtime pinned.
    item.cleanup_failed := True;
    item.adapter.all.retain;
    item.adapter_held := True;
    item.cleanup_failed := False;
    item.rows.reserve_capacity(item.widget.pool.length);
    for row of item.widget.pool loop
      item.rows.append(Row_Obligation'(widget => row, others => <>));
      item.rows(item.rows.last_index).uncertain := True;
      if not Guiyom.Widget.retain_live(row) then
        item.rows(item.rows.last_index).uncertain := False;
        reject("row hold refused");
      end if;
      item.rows(item.rows.last_index).held := True;
      item.rows(item.rows.last_index).uncertain := False;
    end loop;
    if item.item_height = 0 then
      -- Legacy's unavailable-metrics path never queries the adapter model.
      item.binding_allocation := item.allocation;
      item.binding_height := 0;
      item.binding_axis_target := item.axis_target;
      item.operation := Finished;
    else
      item.operation := Count_Model;
    end if;
  end begin_preflight_locked;

  procedure plan
    (item : Candidate; target : out Guiyom.Widget.Scroll.Prepared.Axis_Update;
     first, count : out Natural; notify_required : out Boolean)
  is
    state : Guiyom.Widget.Scroll.Snapshot := item.axis_before.value;
    maximum : Guiyom.Extent;
    remaining : Natural;
    viewport_rows : Guiyom.Coord;
  begin
    first := 0; count := 0; notify_required := False;
    if item.item_height = 0 then
      target := (Guiyom.Coord(state.viewport_extent), Guiyom.Coord(state.content_extent),
        Guiyom.Coord(state.offset), Guiyom.Coord(state.line_step));
      return;
    end if;
    state.viewport_extent := Guiyom.Extent(item.allocation.height);
    state.content_extent := Guiyom.Extent(checked_content_height(item.item_height, item.model_count));
    state.line_step := Guiyom.Extent(item.item_height);
    maximum := (if state.content_extent > state.viewport_extent
      then state.content_extent - state.viewport_extent else 0);
    state.offset := Guiyom.Extent'min(state.offset, maximum);
    if item.visibility_pending and then state.viewport_extent > 0 then
      declare
        target_offset : constant Guiyom.Extent := Guiyom.Extent'min(maximum,
          Guiyom.Extent(visible_offset(item.selected_index, item.item_height, state)));
      begin
        notify_required := target_offset /= state.offset;
        state.offset := target_offset;
      end;
    end if;
    target := (Guiyom.Coord(state.viewport_extent), Guiyom.Coord(state.content_extent),
      Guiyom.Coord(state.offset), Guiyom.Coord(state.line_step));
    if item.model_count = 0 or else state.viewport_extent = 0 then return; end if;
    first := (if state.offset / Guiyom.Extent(item.item_height) >= Guiyom.Extent(item.model_count)
      then item.model_count else Natural(state.offset / Guiyom.Extent(item.item_height)) + 1);
    remaining := item.model_count - first + 1;
    viewport_rows := item.allocation.height / item.item_height;
    count := (if viewport_rows >= Guiyom.Coord(remaining - 1)
      then remaining else Natural(viewport_rows) + 2);
  end plan;

  function next_operation_locked (item : in out Candidate) return Operation_Kind is
    changed : Boolean;
  begin
    if item.phase /= Preflight or else item.operation_pending or else
       item.created_row /= null or else not receiver_current_locked(item, False)
    then reject("next operation authority/phase"); end if;
    if item.operation = Count_Model then
      item.operation_pending := True;
      return Count_Model;
    end if;
    if Natural(item.rows.length) < item.needed_rows then
      if item.remaining_nodes = 0 then reject("root budget before row creation"); end if;
      item.operation := Create_Row;
    else
      item.operation_slot := 0;
      for i in 1 .. item.needed_rows loop
        if not item.rows(i).bound then item.operation_slot := i; exit; end if;
      end loop;
      if item.operation_slot = 0 then
        for i in 1 .. Natural(item.rows.length) loop
          if not row_current_locked(item, item.rows(i).widget) then
            reject("finished row authority changed");
          end if;
          if i <= item.needed_rows then
            if Guiyom.Widget.Object(item.rows(i).widget.all).layout_input_revision /=
               item.rows(i).binding_revision
            then reject("later callback changed an earlier binding"); end if;
          else
            Guiyom.Widget.set_visible_locked
              (Guiyom.Widget.Object(item.rows(i).widget.all), False, changed);
          end if;
        end loop;
        item.operation := Finished;
        item.phase := Bound;
        return Finished;
      end if;
      item.operation := Bind_Row;
      Guiyom.Widget.Label.Prepared.stage_binding_locked
        (Guiyom.Widget.Label.Label_Access(item.rows(item.operation_slot).widget),
         Guiyom.Widget.Widget_Access(item.widget), item.boundary);
    end if;
    item.operation_attempted := False;
    item.operation_complete := False;
    item.operation_pending := True;
    return item.operation;
  end next_operation_locked;

  procedure perform_operation (item : in out Candidate) is
  begin
    if item.phase /= Preflight or else not item.operation_pending or else
       item.operation_attempted or else not item.adapter_held
    then reject("callback phase"); end if;
    item.operation_attempted := True;
    -- Only independently retained operands: never inspect live List state here.
    case item.operation is
      when Count_Model => item.returned_count := item.adapter.all.get_item_count;
      when Create_Row =>
        item.created_row := item.adapter.all.create_widget;
        if item.created_row /= null then
          item.transfer_uncertain := True;
          if not Guiyom.Widget.retain_live(item.created_row) then
            reject("created row storage hold refused");
          end if;
          item.created_held := True;
          -- Ownership is still provisional until detached staging validates it.
        end if;
      when Bind_Row =>
        item.adapter.all.bind_widget(item.rows(item.operation_slot).widget,
          Positive(item.first_index + (item.operation_slot - 1)));
      when Finished => reject("finished callback");
    end case;
    item.operation_complete := True;
  end perform_operation;

  procedure finish_operation_locked
    (item : in out Candidate; current : out Boolean) is
    changed : Boolean;
  begin
    current := False;
    if item.phase /= Preflight or else not item.operation_pending or else
       not item.operation_attempted or else not item.operation_complete
    then reject("callback return phase/completion"); end if;
    if not receiver_current_locked(item, False) then return; end if;
    case item.operation is
      when Count_Model =>
        item.model_count := item.returned_count;
        plan(item, item.axis_target, item.first_index, item.needed_rows, item.notify_required);
        item.binding_allocation := item.allocation;
        item.binding_height := item.item_height;
        item.binding_axis_target := item.axis_target;
        if item.needed_rows > MAX_ROWS or else
           item.needed_rows > Natural(item.rows.length) + item.remaining_nodes
        then reject("root budget before materialization"); end if;
      when Create_Row =>
        if item.created_row = null then reject("null created row"); end if;
        -- Detached authority and resource certainty are proved by C2l staging.
        -- A malformed attached/custom return is not blindly consumed by cleanup.
        item.transfer_uncertain := True;
        declare
          detached : Guiyom.Widget.Boundary_Lease;
          acquired : Boolean;
        begin
          Guiyom.Widget.try_acquire_on_boundary
            (item.created_row.all, item.created_row, detached, acquired);
          if not acquired then reject("created row is not detached"); end if;
          begin
            if item.created_row.all'Tag /= Guiyom.Widget.Label.Object'Tag then
              reject("created row is not an exact Label");
            end if;
            Guiyom.Widget.Label.Prepared.stage_detached_binding
              (Guiyom.Widget.Label.Label_Access(item.created_row), item.text_factory, item.image_factory);
          exception
            when others => Guiyom.Widget.release(detached); raise;
          end;
          Guiyom.Widget.release(detached);
        end;
        item.transfer_uncertain := False;
      when Bind_Row =>
        declare
          row : constant Guiyom.Widget.Widget_Access := item.rows(item.operation_slot).widget;
        begin
          -- Window's complete metadata proof precedes these private reads.
          if not row_current_locked(item, row) or else
             Guiyom.Widget.Object(row.all).parent /= Guiyom.Widget.Widget_Access(item.widget) or else
             row.get_text_layout_factory /= item.text_factory or else
             row.get_image_resource_factory /= item.image_factory or else
             not Guiyom.Widget.Object(row.all).children.is_empty or else
             Guiyom.Widget.Object(row.all).layout_input_revision = Interfaces.Unsigned_64'Last
          then reject("bound row changed ownership or shape"); end if;
          Guiyom.Widget.set_visible_locked(Guiyom.Widget.Object(row.all), True, changed);
          item.rows(item.operation_slot).binding_revision :=
            Guiyom.Widget.Object(row.all).layout_input_revision;
          item.rows(item.operation_slot).model_index := item.first_index + (item.operation_slot - 1);
          item.rows(item.operation_slot).bound := True;
        end;
      when Finished => reject("finished callback return");
    end case;
    item.operation_pending := False;
    item.operation := Finished;
    current := True;
  end finish_operation_locked;

  function has_pending_adoption (item : Candidate) return Boolean is
  begin
    return item.created_row /= null and then not item.transfer_uncertain and then
      not item.operation_pending;
  end has_pending_adoption;

  procedure adopt_pending_row_locked (item : in out Candidate) is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    row : constant Guiyom.Widget.Widget_Access := item.created_row;
    index : Positive;
  begin
    if item.phase /= Preflight or else not has_pending_adoption(item) or else
       not receiver_current_locked(item, False) or else item.remaining_nodes = 0
    then reject("adoption phase or authority"); end if;
    Guiyom.Widget.try_acquire_on_boundary(row.all, row, token, acquired);
    if not acquired then item.transfer_uncertain := True; reject("adoption row moved"); end if;
    begin
      if Guiyom.Widget.Object(row.all).parent /= null or else
         Guiyom.Widget.Object(row.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         row.get_text_layout_factory /= item.text_factory or else
         row.get_image_resource_factory /= item.image_factory
      then item.transfer_uncertain := True; reject("detached adoption changed"); end if;
      item.rows.append(Row_Obligation'
        (widget => row, exclusive => True, held => item.created_held, others => <>));
      index := item.rows.last_index;
      item.created_row := null;
      item.created_held := False;
      item.widget.pool.reserve_capacity(item.widget.pool.length + 1);
      begin
        Guiyom.Widget.attach_child_locked(item.widget.all, row);
        item.widget.pool.append(row);
        item.rows(index).exclusive := False;
      exception
        when others =>
          -- Only exact consistent metadata can classify a failed transfer.
          if Guiyom.Widget.Object(item.widget.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
             Guiyom.Widget.Object(row.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
          then
            item.rows(index).uncertain := True;
            item.transfer_uncertain := True;
          elsif Guiyom.Widget.Object(row.all).parent = null and then
             not Guiyom.Widget.has_child_locked(item.widget.all, row) and then
             not item.widget.pool.contains(row)
          then null; -- certainly exclusive, no structural rollback
          elsif Guiyom.Widget.Object(row.all).parent = Guiyom.Widget.Widget_Access(item.widget) and then
                Guiyom.Widget.has_child_locked(item.widget.all, row) and then
                item.widget.pool.contains(row)
          then
                item.rows(index).exclusive := False;
          else
            item.rows(index).uncertain := True;
            item.transfer_uncertain := True;
          end if;
          raise;
      end;
      item.remaining_nodes := item.remaining_nodes - 1;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end adopt_pending_row_locked;

  function binding_complete (item : Candidate) return Boolean is
  begin
    return item.phase = Bound;
  end binding_complete;

  procedure recapture_locked
    (item : in out Candidate;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     axis : Guiyom.Widget.Scroll.Prepared.Observation; ancestor_visible : Boolean)
  is
  begin
    if item.phase /= Bound or else expected_parent /= item.parent or else
       boundary /= item.boundary or else not item.claim_owned or else
       not receiver_current_locked(item, False) or else not item.widget.prepared_staging or else
       not topology_supported_locked(item.widget)
    then reject("fresh capture authority/phase"); end if;
    -- The old outer plan was certainly disposed by Window before this call.
    -- These are NEW layout inputs, never an updated old publication authority.
    capture_values_locked(item, constraints, axis, ancestor_visible);
    if not item.visible or else item.measurement_only then reject("fresh participation changed"); end if;
    item.phase := Fresh;
  end recapture_locked;

  function capture_rows_locked
    (item : in out Candidate; axis : Guiyom.Widget.Scroll.Prepared.Observation)
    return Boolean
  is
    target : Guiyom.Widget.Scroll.Prepared.Axis_Update;
    first, count : Natural;
    notify_required : Boolean;
    y : Guiyom.Coord;
  begin
    if item.phase /= Fresh or else not item.allocation_ready or else
       axis /= item.axis_before or else not receiver_current_locked(item)
    then return False; end if;
    plan(item, target, first, count, notify_required);
    if target /= item.binding_axis_target or else
       item.allocation /= item.binding_allocation or else
       item.item_height /= item.binding_height or else
       first /= item.first_index or else count /= item.needed_rows or else
       Natural(item.widget.pool.length) /= Natural(item.rows.length)
    then return False; end if;
    for i in 1 .. Natural(item.rows.length) loop
      if not row_current_locked(item, item.rows(i).widget) or else
         item.widget.pool(i) /= item.rows(i).widget or else
         Guiyom.Widget.Object(item.rows(i).widget.all).parent /= Guiyom.Widget.Widget_Access(item.widget) or else
         Guiyom.Widget.Object(item.rows(i).widget.all).is_visible /= (i <= count)
      then return False; end if;
      if i <= count and then
        (not item.rows(i).bound or else item.rows(i).model_index /= first + (i - 1) or else
         Guiyom.Widget.Object(item.rows(i).widget.all).layout_input_revision /= item.rows(i).binding_revision)
      then return False; end if;
    end loop;
    item.axis_target := target;
    item.notify_required := notify_required;
    item.phase := Failed; -- failed partial capture may only settle
    y := (if item.item_height = 0 then 0 else -(target.offset rem item.item_height));
    for i in 1 .. count loop
      item.rows(i).label_candidate := Guiyom.Widget.Label.Prepared.create;
      Guiyom.Widget.Label.Prepared.capture_locked
        (item.rows(i).label_candidate.all,
         Guiyom.Widget.Label.Label_Access(item.rows(i).widget),
         Guiyom.Widget.Widget_Access(item.widget), item.boundary,
         (x => 0, y => y, width => item.allocation.width, height => item.item_height),
         (horizontal => (minimum => 0, maximum => Guiyom.finite_limit(Guiyom.Extent(item.allocation.width))),
          vertical => (minimum => 0, maximum => Guiyom.finite_limit(Guiyom.Extent(item.item_height)))));
      if i < count then y := y + item.item_height; end if;
    end loop;
    item.phase := Rows_Captured;
    return True;
  end capture_rows_locked;

  procedure prepare_rows (item : in out Candidate) is
  begin
    if item.phase /= Rows_Captured then reject("prepare rows phase"); end if;
    -- Consume the phase first: a failed Provider operation cannot be retried.
    item.phase := Failed;
    for i in 1 .. item.needed_rows loop
      Guiyom.Widget.Label.Prepared.prepare(item.rows(i).label_candidate.all);
    end loop;
    item.phase := Rows_Ready;
  end prepare_rows;

  function guarded_publication_ready (item : Candidate) return Boolean is
  begin
    return item.widget /= null and then item.allocation_ready and then
      not item.cleanup_failed and then not item.transfer_uncertain and then
      ((item.phase = Intent and then (item.measurement_only or else not item.visible)) or else
       (item.phase = Rows_Ready and then item.claim_owned));
  end guarded_publication_ready;

  function is_current_locked (item : Candidate) return Boolean is
  begin
    if not guarded_publication_ready(item) or else not receiver_current_locked(item) or else
       Guiyom.Widget.Object(item.widget.all).is_visible /= item.local_visible or else
       not topology_supported_locked(item.widget)
    then return False; end if;
    if item.phase = Rows_Ready then
      if not item.widget.prepared_staging or else
         Natural(item.widget.pool.length) /= Natural(item.rows.length)
      then return False; end if;
      for i in 1 .. Natural(item.rows.length) loop
        if not row_current_locked(item, item.rows(i).widget) or else
           item.widget.pool(i) /= item.rows(i).widget or else
           Guiyom.Widget.Object(item.rows(i).widget.all).is_visible /= (i <= item.needed_rows)
        then return False; end if;
        if i <= item.needed_rows and then
          (Guiyom.Widget.Object(item.rows(i).widget.all).layout_input_revision /= item.rows(i).binding_revision or else
           not Guiyom.Widget.Label.Prepared.is_current_locked(item.rows(i).label_candidate.all))
        then return False; end if;
      end loop;
    end if;
    return True;
  end is_current_locked;

  function expected_axis (item : Candidate) return Guiyom.Widget.Scroll.Prepared.Observation is
  begin
    return item.axis_before;
  end expected_axis;

  function axis_update (item : Candidate) return Guiyom.Widget.Scroll.Prepared.Axis_Update is
  begin
    if not guarded_publication_ready(item) then reject("axis target not ready"); end if;
    return item.axis_target;
  end axis_update;

  procedure publish_frame_locked
    (item : in out Candidate; observed : Guiyom.Widget.Scroll.Prepared.Observation)
  is
  begin
    if not guarded_publication_ready(item) or else
       observed.value.viewport_extent /= Guiyom.Extent(item.axis_target.viewport) or else
       observed.value.content_extent /= Guiyom.Extent(item.axis_target.content) or else
       observed.value.offset /= Guiyom.Extent(item.axis_target.offset) or else
       observed.value.line_step /= Guiyom.Extent(item.axis_target.line_step)
    then reject("publication phase or axis target"); end if;
    -- All Widget currentness was proved before Window acquired real-axis guard.
    -- No acquisition, callbacks, resource release or visibility mutation here.
    item.phase := Publication_Attempted;
    item.widget.prepared_valid := False;
    if item.visible then
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not item.measurement_only then
        for i in 1 .. item.needed_rows loop
          Guiyom.Widget.Label.Prepared.publish_locked(item.rows(i).label_candidate.all);
        end loop;
        Guiyom.Widget.commit_geometry(Guiyom.Widget.Object(item.widget.all), item.allocation);
        item.widget.arranged_item_height := item.item_height;
        item.widget.selection_visibility_pending := item.item_height = 0;
      end if;
    end if;
    item.widget.prepared_revision := item.revision;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_theme := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_factory := item.text_factory;
    item.widget.prepared_allocation := item.allocation;
    item.widget.prepared_measurement := item.measurement;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_visible := item.visible;
    item.widget.prepared_axis := observed.value;
    item.widget.prepared_axis_revision := observed.revision;
    item.widget.prepared_count := item.needed_rows;
    item.widget.prepared_valid := True;
    item.publication_succeeded := True;
    -- Last effective frame commit: every scalar/resource/witness above is ready.
    if item.visible and then not item.measurement_only then
      item.widget.arrangement_available := item.item_height > 0;
    end if;
  end publish_frame_locked;

  procedure publish_after_axis_locked
    (item : in out Candidate; observed : Guiyom.Widget.Scroll.Prepared.Observation) is
  begin
    if item.measurement_only then reject("ordinary publication of intrinsic"); end if;
    publish_frame_locked(item, observed);
  end publish_after_axis_locked;

  procedure publish_measurement_locked (item : in out Candidate) is
  begin
    if not item.measurement_only then reject("intrinsic publication of ordinary"); end if;
    publish_frame_locked(item, item.axis_before);
  end publish_measurement_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if item.phase /= Publication_Attempted or else not item.publication_succeeded or else
       item.completion_attempted then
      reject("completion phase");
    end if;
    item.completion_attempted := True;
    if item.notify_required and then item.visible and then not item.measurement_only then
      item.completion_failed := True;
      Guiyom.Widget.Scroll.Prepared.notify(item.axis_lease);
      item.completion_failed := False;
    end if;
  end complete_publication;

  function cache_current_locked
    (self : not null List_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean; measurement_only : Boolean := False)
    return Boolean
  is
    lease : Guiyom.Widget.Boundary_Lease;
    acquired, current, visible : Boolean;
    definition : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    y : Guiyom.Coord;
    row : Guiyom.Widget.Widget_Access;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, lease, acquired);
    if not acquired then return False; end if;
    begin
      visible := ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible;
      current := Guiyom.Widget.Object(self.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        Guiyom.Widget.Object(self.all).parent = expected_parent and then
        self.prepared_valid and then not self.prepared_staging and then
        self.legacy_arrange_depth = 0 and then
        self.prepared_measurement_only = measurement_only and then
        self.prepared_visible = visible and then
        self.prepared_boundary = boundary and then self.prepared_generation = lease.generation and then
        self.prepared_revision < Interfaces.Unsigned_64'Last and then
        self.prepared_revision = Guiyom.Widget.Object(self.all).layout_input_revision and then
        self.prepared_factory = self.get_text_layout_factory and then
        topology_supported_locked(self);
      if current then
        boundary.capture_theme_locked(definition, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme and then scales = self.prepared_scales;
      end if;
      if current and then visible then
        current := Guiyom.Widget.Object(self.all).measure_result = self.prepared_measurement;
        if current and then not measurement_only then
          current := self.arrangement_available and then self.get_geometry = self.prepared_allocation and then
            self.arranged_item_height = effective_item_height_locked(self.all) and then
            self.prepared_count <= Natural(self.pool.length);
          if current then
            y := -(Guiyom.Coord(self.prepared_axis.offset) rem self.arranged_item_height);
            for i in 1 .. Natural(self.pool.length) loop
              if Guiyom.Widget.Object(self.pool(i).all).is_visible /= (i <= self.prepared_count) or else
                 (i <= self.prepared_count and then not
                  Guiyom.Widget.Label.Prepared.cache_current_locked
                    (Guiyom.Widget.Label.Label_Access(self.pool(i))))
              then current := False; exit; end if;
              if i <= self.prepared_count then
                row := self.pool(i);
                if row.get_geometry /=
                   Guiyom.Rect'(0, y, self.prepared_allocation.width, self.arranged_item_height)
                then current := False; exit; end if;
                if i < self.prepared_count then y := y + self.arranged_item_height; end if;
              end if;
            end loop;
          end if;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release(lease); raise;
    end;
    Guiyom.Widget.release(lease);
    -- Axis freshness is checked as ONE unified Window batch, not sequentially.
    return current;
  end cache_current_locked;

  function cached_axis_locked (self : not null List_View_Access)
    return Guiyom.Widget.Scroll.Prepared.Observation is
  begin
    if not self.prepared_valid then reject("unpublished cached axis"); end if;
    return (self.prepared_axis, self.prepared_axis_revision);
  end cached_axis_locked;

  procedure clear_claim (item : in out Candidate) is
    token : Guiyom.Widget.Lock_Token;
  begin
    if not item.claim_owned then return; end if;
    -- CURRENT authority permits only owner-exclusive scalar claim cleanup.
    -- Never read the old pool or publish using a moved receiver's new root.
    item.widget.acquire(token);
    begin
      if Guiyom.Widget.Object(item.widget.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        if not item.widget.prepared_staging then reject("exclusive staging claim lost"); end if;
        item.widget.prepared_staging := False;
      end if;
      item.claim_owned := False;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end clear_claim;

  procedure settle (item : in out Candidate) is
    failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then Ada.Exceptions.Save_Occurrence(failure, error); end if;
      failed := True;
    end remember;
  begin
    if item.phase = Settled then return; end if;
    if item.phase = Settlement_Started then reject("uncertain settlement retry"); end if;
    item.phase := Settlement_Started;
    -- Each Label resource owner is independent; continue later rows on failure.
    for i in 1 .. Natural(item.rows.length) loop
      if item.rows(i).label_candidate /= null then
        begin
          Guiyom.Widget.Label.Prepared.settle(item.rows(i).label_candidate.all);
          if Guiyom.Widget.Label.Prepared.is_settled(item.rows(i).label_candidate.all) then
            Guiyom.Widget.Label.Prepared.dispose(item.rows(i).label_candidate);
          else item.rows(i).uncertain := True; end if;
        exception when e : others => item.rows(i).uncertain := True; remember(e); end;
      end if;
    end loop;
    if item.created_row /= null and then not item.transfer_uncertain then
      declare
        row : Guiyom.Widget.Widget_Access := item.created_row;
      begin
        item.transfer_uncertain := True;
        Guiyom.Widget.destroy(row);
        if item.created_held then
          Guiyom.Widget.release_live(item.created_row);
          item.created_held := False;
        end if;
        item.created_row := null;
        item.transfer_uncertain := False;
      exception when e : others => remember(e); end;
    end if;
    for i in 1 .. Natural(item.rows.length) loop
      if not item.rows(i).uncertain and then item.rows(i).label_candidate = null then
        if item.rows(i).exclusive then
          begin
            declare
              row : Guiyom.Widget.Widget_Access := item.rows(i).widget;
            begin Guiyom.Widget.destroy(row); end;
            item.rows(i).exclusive := False;
          exception when e : others => item.rows(i).uncertain := True; remember(e); end;
        end if;
        if item.rows(i).held and then not item.rows(i).uncertain then
          begin
            Guiyom.Widget.release_live(item.rows(i).widget);
            item.rows(i).held := False;
          exception when e : others => item.rows(i).uncertain := True; remember(e); end;
        end if;
      end if;
    end loop;
    for row of item.rows loop
      if row.held or else row.exclusive or else row.uncertain or else row.label_candidate /= null then
        item.cleanup_failed := True;
      end if;
    end loop;
    item.cleanup_failed := item.cleanup_failed or else item.transfer_uncertain or else
      item.completion_failed or else failed;
    -- Keep the busy claim through uncertain row/resource recovery. Only certain
    -- recovery permits current-authority scalar claim release.
    if not item.cleanup_failed then
      begin clear_claim(item); exception when e : others => item.cleanup_failed := True; remember(e); end;
    end if;
    -- Adapter/runtime remain alive until every row obligation certainly ends.
    if not item.cleanup_failed and then item.adapter_held then
      begin
        item.adapter.all.release;
        item.adapter_held := False;
      exception when e : others => item.cleanup_failed := True; remember(e); end;
    end if;
    if not item.cleanup_failed and then item.axis_held then
      begin
        Guiyom.Widget.Scroll.release(item.axis_lease);
        item.axis_held := False;
      exception when e : others => item.cleanup_failed := True; remember(e); end;
    end if;
    if not item.cleanup_failed and then item.receiver_held then
      begin
        Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.widget));
        item.receiver_held := False;
      exception when e : others => item.cleanup_failed := True; remember(e); end;
    end if;
    if not item.cleanup_failed then item.phase := Settled; end if;
    if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.phase = Settled;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation(Candidate, Candidate_Access);
  begin
    if item = null then return; end if;
    if not is_settled(item.all) then reject("dispose unsettled candidate"); end if;
    free(item);
  end dispose;
end Guiyom.Widget.List_View.Prepared;
