with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Ada.Exceptions;
with Clair.Test.Assertions;
-- ============================================================================
-- guiyom-display-resource_pool-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Raster_Budget;

package body Guiyom.Display.Resource_Pool.Tester is

  function prepared_resource_for_test (self : Window_Preparation)
    return System.Address is
  begin
    return (if self.allocated_resource = null then System.Null_Address
            else self.allocated_resource.all'Address);
  end prepared_resource_for_test;

  use type Guiyom.Raster_Allocation_Byte_Count;
  use type Guiyom.Window_Control.Control_Revision;

  procedure bind_raster_budget_for_test
    (self     : in out Guiyom.Display.Context'class;
     fixture  : aliased in out Raster_Budget_Fixture;
     capacity : Guiyom.Raster_Allocation_Byte_Count :=
       Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET)
  is
    state : Guiyom.Raster_Allocation.Budget_Snapshot;
  begin
    if capacity = 0 then
      raise Program_Error with
        "Guiyom.Display.Resource_Pool.Tester: zero raster budget";
    end if;

    if not fixture.bound then
      Guiyom.Raster_Allocation.activate (fixture.budget, capacity);
      fixture.bound := True;
    else
      state := Guiyom.Raster_Allocation.snapshot (fixture.budget);
      if not state.active or else state.capacity_bytes /= capacity then
        raise Program_Error with
          "Guiyom.Display.Resource_Pool.Tester: raster budget fixture mismatch";
      end if;
    end if;

    Guiyom.Display.Raster_Budget.bind
      (self,
       fixture.budget'unchecked_access,
       fixture.waiter'unchecked_access);
  end bind_raster_budget_for_test;

  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Raster_Allocation.Budget_Access;

  function renderer_identity_for_test
    (lease : Guiyom.Display.Resource_Lease) return System.Address
  is
  begin
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with "renderer identity requires a valid resource lease";
    end if;
    if lease.res.renderer = null then
      return System.Null_Address;
    end if;
    return lease.res.renderer.all'Address;
  end renderer_identity_for_test;

  procedure configure_raster_budget_for_test
    (self     : in out Context;
     capacity : Guiyom.Raster_Allocation_Byte_Count :=
       Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET)
  is
    state : Guiyom.Raster_Allocation.Budget_Snapshot :=
      Guiyom.Raster_Allocation.snapshot (self.test_raster_budget);
  begin
    if self.raster_budget_bound then
      if self.raster_budget /= self.test_raster_budget'unchecked_access then
        raise Program_Error with
          "resource-pool tester budget is owned by another fixture";
      elsif state.capacity_bytes /= capacity then
        raise Program_Error with
          "resource-pool tester budget capacity changed";
      end if;
      return;
    end if;

    if not state.active then
      Guiyom.Raster_Allocation.activate (self.test_raster_budget, capacity);
      state := Guiyom.Raster_Allocation.snapshot (self.test_raster_budget);
    elsif state.capacity_bytes /= capacity then
      raise Program_Error with
        "resource-pool tester active budget capacity changed";
    end if;

    Guiyom.Display.Raster_Budget.bind
      (self,
       self.test_raster_budget'unchecked_access,
       self.test_raster_waiter'unchecked_access);
  end configure_raster_budget_for_test;

  function raster_allocation_byte_budget_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation_Byte_Count
  is
    state : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
      raster_budget_snapshot_for_test (self);
  begin
    return state.capacity_bytes;
  end raster_allocation_byte_budget_for_test;

  function raster_budget_control_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation.Budget_Access is
  begin
    return self.raster_budget;
  end raster_budget_control_for_test;

  function raster_budget_snapshot_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation.Budget_Snapshot is
  begin
    if self.raster_budget = null then
      return (others => <>);
    end if;
    return Guiyom.Raster_Allocation.snapshot (self.raster_budget.all);
  end raster_budget_snapshot_for_test;

  function raster_budget_fixture_snapshot_for_test
    (fixture : Raster_Budget_Fixture)
     return Guiyom.Raster_Allocation.Budget_Snapshot is
  begin
    if not fixture.bound then
      raise Program_Error with
        "resource-pool raster budget fixture is not bound";
    end if;
    return Guiyom.Raster_Allocation.snapshot (fixture.budget);
  end raster_budget_fixture_snapshot_for_test;

  function renderer_reserved_bytes_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Raster_Allocation_Byte_Count
  is
    lease  : Guiyom.Display.Resource_Lease;
    result : Guiyom.Raster_Allocation_Byte_Count := 0;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return 0;
    end if;

    if Guiyom.Raster_Allocation.is_active
         (lease.res.renderer_raster_reservation)
    then
      result := Guiyom.Raster_Allocation.reserved_bytes
        (lease.res.renderer_raster_reservation);
    end if;
    Guiyom.Display.release (lease);
    return result;
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end renderer_reserved_bytes_for_test;

  function has_pending_realization_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Boolean
  is
    use Interfaces;

    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 :=
      Unsigned_32(Shift_Right (raw, 32));
    result     : Boolean := False;
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      raise Program_Error with
        "pending realization fixture received an invalid handle";
    end if;

    declare
      slot : constant Guiyom.Display.Slot_Index :=
        Guiyom.Display.Slot_Index(raw_slot);
      expected_state : constant Unsigned_64 :=
        Shift_Left (Unsigned_64(generation), 32) or 1;
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(slot).generation_exhausted or else
           Unsigned_64(self.pool(slot).state) /= expected_state or else
           self.pool(slot).res = null or else
           self.pool(slot).res.generation /= generation
        then
          raise Program_Error with
            "pending realization fixture requires an active resource";
        end if;

        result := self.pool(slot).res.has_pending_realize;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;

    return result;
  end has_pending_realization_for_test;

  procedure publish_render_target_generation_for_test
    (self       : in out Guiyom.Display.Context'class;
     handle     : Guiyom.Window_Handle;
     generation : Guiyom.Renderer.Render_Target_Generation)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "render-target generation fixture could not acquire resource";
    end if;

    begin
      lease.res.configuration_gate.publish_target_generation (generation);
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);
  end publish_render_target_generation_for_test;

  function current_render_target_generation_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Renderer.Render_Target_Generation
  is
    lease  : Guiyom.Display.Resource_Lease;
    result : Guiyom.Renderer.Render_Target_Generation;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "render-target generation fixture could not acquire resource";
    end if;

    result := lease.res.configuration_gate.target_generation;
    Guiyom.Display.release (lease);
    return result;
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end current_render_target_generation_for_test;

  procedure retire_render_target_generation_for_test
    (self    : in out Guiyom.Display.Context'class;
     handle  : Guiyom.Window_Handle;
     retired : out Boolean)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    retired := False;
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "render-target retirement fixture could not acquire resource";
    end if;

    begin
      lease.res.configuration_gate.retire_target_generation (retired);
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);
  end retire_render_target_generation_for_test;

  procedure invalidate_renderer_target_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "renderer invalidation fixture could not acquire resource";
    end if;

    begin
      if lease.res.renderer = null then
        raise Program_Error with
          "renderer invalidation fixture requires a renderer";
      end if;

      Guiyom.Renderer.Tester.invalidate_target_generation_for_test
        (lease.res.renderer.all);
      lease.res.configuration_gate.invalidate_target_generation;
    exception
      when others =>
        if Guiyom.Display.is_valid (lease) then
          Guiyom.Display.release (lease);
        end if;
        raise;
    end;

    Guiyom.Display.release (lease);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end invalidate_renderer_target_for_test;

  function surface_configuration_revision
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Protocol.Window_Control.Configuration_Revision
  is
    use Interfaces;

    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right (raw, 32));
    result : Guiyom.Protocol.Window_Control.Configuration_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      raise Program_Error with "invalid generated Surface handle";
    end if;

    declare
      slot : constant Guiyom.Display.Slot_Index :=
        Guiyom.Display.Slot_Index(raw_slot);
      expected_state : constant Unsigned_64 :=
        Shift_Left (Unsigned_64(generation), 32) or 1;
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(slot).generation_exhausted or else
           Unsigned_64(self.pool(slot).state) /= expected_state
        then
          raise Program_Error with "inactive generated Surface handle";
        end if;

        result := self.pool(slot).surface_configuration.revision;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;

    return result;
  end surface_configuration_revision;

  function surface_configuration
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Protocol.Window_Control.Surface_Configuration
  is
    use Interfaces;
    raw      : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    result   : Guiyom.Protocol.Window_Control.Surface_Configuration :=
      (others => <>);
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      return result;
    end if;

    self.pool_mutex.lock;
    begin
      result := self.pool(Slot_Index(raw_slot)).surface_configuration;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    return result;
  end surface_configuration;

  procedure publish_surface_configuration_revision
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Configuration_Revision;
     advanced : out Boolean)
  is
    lease  : Guiyom.Display.Resource_Lease;
    width  : Integer;
    height : Integer;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Resource_Pool.Tester: invalid configuration handle";
    end if;

    width  := Guiyom.Display.native_width (lease);
    height := Guiyom.Display.native_height (lease);
    Guiyom.Display.release (lease);

    if width <= 0 or else height <= 0 then
      raise Program_Error with
        "Guiyom.Display.Resource_Pool.Tester: configuration needs an extent";
    end if;

    self.publish_surface_configuration
      (handle,
       (revision               => revision,
        scales                 => (others => Guiyom.UNIT_SCALE),
        logical_client_size    =>
          (present => True,
           value   =>
             (width  => Guiyom.Extent(width),
              height => Guiyom.Extent(height))),
        physical_render_size   =>
          (present => True,
           value   =>
             (width  => Guiyom.Physical_Extent(width),
              height => Guiyom.Physical_Extent(height))),
        presentation_available => True),
       advanced);
  exception
    when others =>
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      raise;
  end publish_surface_configuration_revision;

  procedure startup_backend (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end startup_backend;

  procedure shutdown_backend (self : in out Context) is
  begin
    self.shutdown_count := self.shutdown_count + 1;
    if self.shutdown_failure_pending then
      self.shutdown_failure_pending := False;
      raise Program_Error with "injected backend shutdown failure";
    end if;
  end shutdown_backend;

  procedure set_deferred_creation_for_test
    (self : in out Context'class; enabled : Boolean) is
  begin
    self.defer_creation_for_test := enabled;
  end set_deferred_creation_for_test;

  function creation_call_count_for_test (self : Context'class) return Natural is
  begin
    return self.creation_calls_for_test;
  end creation_call_count_for_test;

  function creation_attempt_for_test
    (self : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Native_Creation_Attempt
  is
    use Interfaces;
    raw : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right(raw, 32));
    result : Native_Creation_Attempt;
  begin
    if raw_slot = 0 or else raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
      or else generation = 0
    then
      raise Program_Error with "creation observation requires valid handle";
    end if;
    declare
      slot : constant Slot_Index := Slot_Index(raw_slot);
      expected : constant Unsigned_64 := Shift_Left(Unsigned_64(generation),32) or 1;
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(slot).generation_exhausted or else
          Unsigned_64(self.pool(slot).state) /= expected or else
          self.pool(slot).res = null or else
          self.pool(slot).res.generation /= generation
        then
          raise Program_Error with "creation observation requires current Resource";
        end if;
        result := (source_generation => self.anchor_source_generation,
          handle => handle, serial => self.pool(slot).res.creation_attempt);
      exception
        when others => self.pool_mutex.unlock; raise;
      end;
      self.pool_mutex.unlock;
    end;
    return result;
  end creation_attempt_for_test;

  function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    pragma unreferenced (initial_client_size, title, policy);
  begin
    self.creation_calls_for_test := self.creation_calls_for_test + 1;
    if self.defer_creation_for_test then
      return Guiyom.Display.Creation_Accepted_Pending;
    end if;
    if Guiyom.Display.complete_window_creation(self, attempt) /=
       Guiyom.Display.Completion_Committed
    then raise Program_Error with "test native completion refused"; end if;
    return Guiyom.Display.Creation_Complete;
  end create_window;

  procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    pragma unreferenced (input_revision);
    pragma unreferenced
      (handle, is_modal, parent_handle, activation_mode);
  begin
    self.show_count := self.show_count + 1;
  end show_window;

  procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    pragma unreferenced (handle);
  begin
    self.hide_count := self.hide_count + 1;
  end hide_window;

  procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    pragma unreferenced (self, handle);
  begin
    null;
  end restack_window;

  procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (self, handle, timestamp);
  begin
    null;
  end request_active_focus;

  procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    pragma unreferenced (self, handle, buffer_idx);
  begin
    null;
  end present;

  function get_fd (self : Context) return Clair.IO.Descriptor
  is
    pragma unreferenced (self);
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  procedure dispatch_events (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end dispatch_events;

  procedure request_shutdown (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end request_shutdown;

  procedure sever_connection (self : in out Context) is
  begin
    self.sever_count := self.sever_count + 1;
    if self.sever_failure_pending then
      self.sever_failure_pending := False;
      raise Program_Error with "deferred pressure notification injected";
    end if;
  end sever_connection;

  procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    pragma unreferenced (native_handle, device_context);
  begin
    self.destroy_count := self.destroy_count + 1;
  end destroy_native_window;

  function has_content_observation_for_test
    (lease : Guiyom.Display.Resource_Lease) return Boolean is
  begin
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with "Content observation test requires a live lease";
    end if;
    return lease.res.has_surface_observation;
  end has_content_observation_for_test;

  procedure prepare_completed_incarnation_for_test
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease)
  is
    attempt : Native_Creation_Attempt;
    start : Boolean;
  begin
    if not is_valid (lease) or else
       lease.res.creation_disposition /= Creation_Not_Attempted or else
       lease.res.has_pending_realize
    then
      raise Program_Error with "synthetic setup requires a pristine Resource";
    end if;
    begin_creation
      (self, lease,
       (if lease.res.creation_role_recorded then lease.res.creation_role
        else lease.res.prepared_policy.role), attempt, start);
    if not start then
      raise Program_Error with "synthetic setup creation already started";
    end if;
    -- Deliberately no native callback or lifecycle event. Async tests use
    -- complete_window_creation on the real executor instead of this seam.
    lease.res.creation_disposition := Creation_Completed;
  end prepare_completed_incarnation_for_test;

  procedure prepare_resource
    (self          : in out Context;
     handle        : out Guiyom.Window_Handle;
     native_handle : System.Address := System'to_address (16#1000#);
     device_context : System.Address := System'to_address (16#2000#);
     width         : Integer := 640;
     height        : Integer := 480)
  is
    lease : Guiyom.Display.Resource_Lease;
    use type System.Address;
  begin
    if not self.raster_budget_bound then
      configure_raster_budget_for_test (self);
    end if;

    handle := self.allocate_handle (Guiyom.Window_Identity(1));
    self.acquire_resource_lease (handle, lease);

    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Resource_Pool.Tester: allocation failed";
    end if;

    Guiyom.Display.set_native_handle (lease, native_handle);
    Guiyom.Display.set_device_context (lease, device_context);
    Guiyom.Display.set_native_size (lease, width, height);
    if native_handle /= System.Null_Address then
      prepare_completed_incarnation_for_test (self, lease);
    end if;
    Guiyom.Display.release (lease);
  end prepare_resource;

  procedure select_next_free_slot
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle)
  is
    use Interfaces;

    raw_index : constant Unsigned_64 :=
      Unsigned_64(handle) and 16#FFFF_FFFF#;
  begin
    if raw_index < 1 or else
       raw_index > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
    then
      raise Program_Error with "invalid resource slot selection";
    end if;

    self.next_free := Guiyom.Display.Slot_Index(raw_index);
  end select_next_free_slot;

  procedure configure_inactive_slot
    (self            : in out Context'class;
     slot            : Guiyom.Display.Slot_Index;
     next_generation : Interfaces.Unsigned_32;
     exhausted       : Boolean := False)
  is
    use Interfaces;
  begin
    if slot < 1 or else slot > Guiyom.MAX_WINDOW_HANDLES or else
       next_generation = 0
    then
      raise Program_Error with "invalid resource slot configuration";
    end if;

    self.pool_mutex.lock;
    begin
      if self.pool(slot).res /= null then
        raise Program_Error with "resource slot is not empty";
      end if;

      self.pool(slot).state := Guiyom.Display.Atomic_State
        (Shift_Left (Unsigned_64(next_generation), 32));
      self.pool(slot).generation_exhausted := exhausted;
      self.pool(slot).retirement_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
      self.pool(slot).surface_configuration := (others => <>);
      self.next_free := slot;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end configure_inactive_slot;

  function slot_generation
    (self : in out Context'class;
     slot : Guiyom.Display.Slot_Index) return Interfaces.Unsigned_32
  is
    use Interfaces;
    result : Unsigned_32;
  begin
    if slot < 1 or else slot > Guiyom.MAX_WINDOW_HANDLES then
      raise Program_Error with "invalid resource slot";
    end if;

    self.pool_mutex.lock;
    begin
      result := Unsigned_32
        (Shift_Right (Unsigned_64(self.pool(slot).state), 32));
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    return result;
  end slot_generation;

  function slot_is_generation_exhausted
    (self : in out Context'class;
     slot : Guiyom.Display.Slot_Index) return Boolean
  is
    result : Boolean;
  begin
    if slot < 1 or else slot > Guiyom.MAX_WINDOW_HANDLES then
      raise Program_Error with "invalid resource slot";
    end if;

    self.pool_mutex.lock;
    begin
      result := self.pool(slot).generation_exhausted;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
    return result;
  end slot_is_generation_exhausted;

  function deferred_slot_is_empty
    (self : Context; index : Positive) return Boolean is
  begin
    if index > self.deferred_resources.count then
      return True;
    end if;
    return self.deferred_resources.items(index) = null;
  end deferred_slot_is_empty;

  function remember_deferred_head (self : Context) return Deferred_Head_Probe is
  begin
    if self.deferred_resources.count /= 2 or else self.destroy_count /= 0 then
      raise Program_Error with "completed-head fixture requires two fresh resources";
    end if;
    return (owner => self'address, head => self.deferred_resources.items(1));
  end remember_deferred_head;

  procedure forget_completed_deferred_head
    (self : in out Context;
     probe : in out Deferred_Head_Probe;
     factory : Guiyom.Renderer.Tester.Fault_Factory)
  is
    use type System.Address;
    state : constant Guiyom.Renderer.Tester.Fault_Snapshot :=
      Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
  begin
    if probe.owner /= self'address or else probe.head = null or else
       self.destroy_count /= 1 or else self.deferred_resources.count /= 2 or else
       state.destroy_attempt_count /= 2 or else state.destroy_count /= 1 or else
       state.live_renderer_count /= 1 or else
       (self.deferred_resources.items(1) /= null and then
        self.deferred_resources.items(1) /= probe.head)
    then
      raise Program_Error with "completed-head fixture is not at its failure boundary";
    end if;
    -- The second renderer attempt proves that the first iteration, including
    -- resource reclamation, completed. Never dereference the remembered value.
    self.deferred_resources.items(1) := null;
    probe := (others => <>);
  end forget_completed_deferred_head;

  procedure fail_next_shutdown (self : in out Context) is
  begin
    self.shutdown_failure_pending := True;
  end fail_next_shutdown;

  function shutdown_attempt_count (self : Context) return Natural is
  begin
    return self.shutdown_count;
  end shutdown_attempt_count;

  function destroyed_native_count (self : Context) return Natural is
  begin
    return self.destroy_count;
  end destroyed_native_count;

  function shown_window_count (self : Context) return Natural is
  begin
    return self.show_count;
  end shown_window_count;

  function hidden_window_count (self : Context) return Natural is
  begin
    return self.hide_count;
  end hidden_window_count;

  procedure test_deferred_capacity_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;
    total : constant Positive := Guiyom.MAX_WINDOW_HANDLES + Guiyom.GC_THRESHOLD - 1;
    type Handle_Array is array (Positive range <>) of Guiyom.Window_Handle;
    type Lease_Array is array (Positive range <>) of Guiyom.Display.Resource_Lease;
    ctx : Context;
    handles : Handle_Array(1 .. total + 1) := [others => Guiyom.NULL_WINDOW_HANDLE];
    holds : Lease_Array(1 .. total + 1);
    probe : Guiyom.Display.Resource_Lease;
    snapshot : Guiyom.Display.Terminal_Failure_Snapshot;
    caught, refused, needs_creation : Boolean := False;
    physical : constant Positive := Guiyom.MAX_WINDOW_HANDLES + 2;

    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end check;
    procedure check_exact_owners is
      found : Natural;
    begin
      for hold of holds loop
        if is_valid(hold) then
          found := 0;
          for slot of ctx.pool loop
            if slot.res = hold.res then found := found + 1; end if;
          end loop;
          for index in 1 .. ctx.deferred_resources.count loop
            if ctx.deferred_resources.items(index) = hold.res then found := found + 1; end if;
          end loop;
          check(found = 1, "Each held Resource has exactly one durable pool/deferred owner");
        end if;
      end loop;
    end check_exact_owners;
    procedure allocate (index : Positive) is
    begin
      handles(index) := ctx.allocate_handle(Guiyom.Window_Identity(index));
      ctx.acquire_resource_lease(handles(index), holds(index));
      check(is_valid(holds(index)), "Real Resource lease acquired");
    end allocate;
    procedure terminal_confirm
      (handle : Guiyom.Window_Handle;
       revision : Guiyom.Protocol.Window_Control.Control_Revision) is
      command : aliased Guiyom.Display_Commands.Command :=
        (kind => Guiyom.Display_Commands.Destroy_Window,
         destroy_window => (handle => handle, revision => revision));
    begin
      Guiyom.Display.Command_Execution.execute(command'access, ctx);
    end terminal_confirm;
    procedure cleanup is
    begin
      for hold of holds loop
        if is_valid(hold) then release(hold); end if;
      end loop;
      -- Free actual capacity before moving remaining pool owners.
      ctx.cleanup_deferred_resources;
      for handle of handles loop ctx.invalidate_handle(handle); end loop;
      ctx.sever_failure_pending := True;
      begin
        ctx.reap_orphaned_windows;
      exception
        when error : Program_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
             "deferred pressure notification injected"
          then raise; end if;
      end;
      ctx.cleanup_deferred_resources;
    end cleanup;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    configure_raster_budget_for_test(ctx);
    for index in 1 .. Guiyom.MAX_WINDOW_HANDLES loop allocate(index); end loop;
    for index in 1 .. Guiyom.GC_THRESHOLD - 1 loop
      ctx.invalidate_handle(handles(index));
      ctx.confirm_destruction(handles(index), 2);
    end loop;
    check(ctx.deferred_resources.count = Guiyom.GC_THRESHOLD - 1,
      "Initial real deferred population stays below circuit breaker");
    -- Reuse the exact first slot at its last legal generation.
    configure_inactive_slot(ctx, 1, Unsigned_32'Last);
    ctx.next_free := 1;
    for index in Guiyom.MAX_WINDOW_HANDLES + 1 .. total loop allocate(index); end loop;
    ctx.sever_failure_pending := True;
    for index in Guiyom.GC_THRESHOLD .. Guiyom.MAX_WINDOW_HANDLES loop
      begin
        ctx.invalidate_handle(handles(index));
        ctx.confirm_destruction(handles(index), 2);
      exception
        when error : Program_Error =>
          check(index = Guiyom.GC_THRESHOLD and then
            Ada.Exceptions.Exception_Message(error) = "deferred pressure notification injected",
            "Only exact threshold notification failure escapes");
          caught := True;
      end;
    end loop;
    snapshot := ctx.get_terminal_failure;
    check(caught and then ctx.sever_count = 1 and then snapshot.valid and then
      snapshot.code = 2, "Pressure failure preserves durable first cause 2");
    check(ctx.deferred_resources.count = Guiyom.MAX_WINDOW_HANDLES and then
      ctx.destroy_count = 0, "Full real deferred population retains all held Resources");
    declare
      index : constant Positive := Guiyom.MAX_WINDOW_HANDLES + 1;
      slot : constant Slot_Index := Slot_Index(Unsigned_64(handles(index)) and 16#FFFF_FFFF#);
    begin
      terminal_confirm(handles(1), 99);
      check(ctx.pool(slot).res = holds(index).res and then
        ctx.pool(slot).res.owner_identity = Guiyom.Window_Identity(index),
        "Stale old generation cannot confirm replacement");
      terminal_confirm(handles(index), 2);
      ctx.acquire_resource_lease(handles(index), probe);
      check(not is_valid(probe) and then ctx.pool(slot).res = holds(index).res and then
        ctx.pool(slot).res.owner_identity = Guiyom.NULL_WINDOW_IDENTITY and then
        ctx.pool(slot).generation_exhausted,
        "Full direct confirm retires Last generation but retains exact source");
      terminal_confirm(handles(index), 2);
      check(ctx.pool(slot).res = holds(index).res,
        "Duplicate confirm cannot lose full-capacity retained source");
    end;
    begin
      ctx.confirm_destruction(handles(physical), 2);
    exception
      when error : Storage_Error =>
        check(Ada.Exceptions.Exception_Message(error) =
          "Guiyom: physical Resource replacement retained at capacity",
          "Physical full-capacity refusal is explicit known retention");
        refused := True;
    end;
    ctx.acquire_resource_lease(handles(physical), probe);
    check(refused and then is_valid(probe) and then probe.res = holds(physical).res and then
      probe.res.last_control_revision = 0 and then
      probe.res.owner_identity = Guiyom.Window_Identity(physical),
      "Physical refusal preserves exact live owner and revision for retry");
    release(probe);
    for index in Guiyom.MAX_WINDOW_HANDLES + 3 .. total loop
      ctx.invalidate_handle(handles(index));
    end loop;
    ctx.reap_orphaned_windows;
    check_exact_owners;
    for index in 1 .. 16 loop release(holds(index)); end loop;
    ctx.cleanup_deferred_resources;
    check(ctx.deferred_resources.count = Guiyom.MAX_WINDOW_HANDLES - 16 and then
      ctx.destroy_count = 16, "Only released leases make real deferred capacity");
    ctx.confirm_destruction(handles(physical), 2);
    ctx.restore_snapshot_resource(handles(physical), Guiyom.Window_Identity(physical), needs_creation);
    handles(total + 1) := handles(physical);
    ctx.acquire_resource_lease(handles(total + 1), holds(total + 1));
    check(needs_creation and then is_valid(holds(total + 1)) and then
      holds(total + 1).res /= holds(physical).res,
      "Known-retained physical replacement retries at same logical generation");
    ctx.invalidate_handle(handles(physical));
    ctx.reap_orphaned_windows;
    check(ctx.deferred_resources.count = Guiyom.MAX_WINDOW_HANDLES and then
      ctx.pool(1).res = null, "Capacity progress reaps retained source without duplicate confirm");
    check_exact_owners;
    cleanup;
    check(ctx.destroy_count = total + 1 and then ctx.deferred_resources.count = 0,
      "Every real Resource is reclaimed exactly once after its last lease");
    for slot of ctx.pool loop
      check(slot.res = null, "No pool owner remains after bounded cleanup");
    end loop;
  exception
    when others =>
      if is_valid(probe) then release(probe); end if;
      cleanup;
      raise;
  end test_deferred_capacity_ownership;

  procedure test_deferred_notification_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    count : constant Positive := Guiyom.GC_THRESHOLD + 2;
    type Handle_Array is array (Positive range <>) of Guiyom.Window_Handle;
    type Lease_Array is array (Positive range <>) of Guiyom.Display.Resource_Lease;
    ctx : Context;
    handles : Handle_Array(1 .. count) := [others => Guiyom.NULL_WINDOW_HANDLE];
    holds : Lease_Array(1 .. count);
    caught : Boolean := False;
    terminal : Guiyom.Display.Terminal_Failure_Snapshot;
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end check;
    procedure cleanup is
    begin
      for hold of holds loop
        if is_valid(hold) then release(hold); end if;
      end loop;
      ctx.cleanup_deferred_resources;
      for handle of handles loop ctx.invalidate_handle(handle); end loop;
      ctx.sever_failure_pending := True;
      begin
        ctx.reap_orphaned_windows;
      exception
        when error : Program_Error =>
          if Ada.Exceptions.Exception_Message(error) /=
             "deferred pressure notification injected"
          then raise; end if;
      end;
      ctx.cleanup_deferred_resources;
    end cleanup;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    configure_raster_budget_for_test(ctx);
    for index in handles'range loop
      handles(index) := ctx.allocate_handle(Guiyom.Window_Identity(index));
      ctx.acquire_resource_lease(handles(index), holds(index));
      ctx.invalidate_handle(handles(index));
    end loop;
    ctx.sever_failure_pending := True;
    begin
      ctx.reap_orphaned_windows;
    exception
      when error : Program_Error =>
        check(Ada.Exceptions.Exception_Message(error) =
          "deferred pressure notification injected",
          "Reap preserves exact notification exception");
        caught := True;
    end;
    terminal := ctx.get_terminal_failure;
    check(caught and then ctx.deferred_resources.count = count and then
      ctx.destroy_count = 0 and then terminal.valid and then terminal.code = 2,
      "Entire batch remains durable before fallible pressure notification");
    for index in handles'range loop
      check(ctx.pool(Slot_Index(index)).res = null and then
        ctx.deferred_resources.items(index) = holds(index).res and then
        is_valid(holds(index)), "Exact batch source cleared only after durable destination");
    end loop;
    ctx.reap_orphaned_windows;
    check(ctx.sever_count = 1 and then ctx.deferred_resources.count = count,
      "Repeated reap does not duplicate completed transfers or failed notification");
    cleanup;
    check(ctx.destroy_count = count and then ctx.deferred_resources.count = 0,
      "Notification failure cannot orphan later batch owners");
  exception
    when others => cleanup; raise;
  end test_deferred_notification_failure;

  procedure test_terminal_replacement_gap
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;
    ctx : Context;
    old_handle, replacement, fresh : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    old_hold, probe : Guiyom.Display.Resource_Lease;
    restored : Boolean := False;
    procedure terminal_confirm
      (handle : Guiyom.Window_Handle;
       revision : Guiyom.Protocol.Window_Control.Control_Revision) is
      command : aliased Guiyom.Display_Commands.Command :=
        (kind => Guiyom.Display_Commands.Destroy_Window,
         destroy_window => (handle => handle, revision => revision));
    begin
      Guiyom.Display.Command_Execution.execute(command'access, ctx);
    end terminal_confirm;
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end check;
    procedure cleanup is
    begin
      if is_valid(probe) then release(probe); end if;
      if is_valid(old_hold) then release(old_hold); end if;
      ctx.invalidate_handle(old_handle);
      ctx.invalidate_handle(replacement);
      ctx.invalidate_handle(fresh);
      ctx.reap_orphaned_windows;
      ctx.cleanup_deferred_resources;
    end cleanup;
  begin
    configure_raster_budget_for_test(ctx);
    old_handle := ctx.allocate_handle(1);
    ctx.acquire_resource_lease(old_handle, old_hold);
    ctx.confirm_destruction(old_handle, 2);
    terminal_confirm(old_handle, 3);
    ctx.restore_snapshot_resource(old_handle, 1, restored);
    ctx.acquire_resource_lease(old_handle, probe);
    check(not restored and then not is_valid(probe),
      "Actual terminal Destroy closes a null-Resource replacement gap");
    select_next_free_slot(ctx, old_handle);
    replacement := ctx.allocate_handle(2);
    ctx.confirm_destruction(replacement, 2);
    check(ctx.pool(1).res = null and then ctx.deferred_resources.count = 2,
      "New-generation low physical revision produces a real replacement gap");
    terminal_confirm(old_handle, 99);
    ctx.confirm_destruction(old_handle, 99);
    check(ctx.pool(1).retirement_revision = 2,
      "Stale terminal and physical receipts cannot contaminate newer gap revision");
    ctx.restore_snapshot_resource(replacement, 2, restored);
    ctx.acquire_resource_lease(replacement, probe);
    check(restored and then is_valid(probe) and then replacement /= old_handle,
      "Stale terminal Destroy cannot retire newer-generation physical gap");
    ctx.confirm_destruction(replacement, 1);
    terminal_confirm(replacement, 1);
    check(ctx.pool(1).res = probe.res and then ctx.pool(1).retirement_revision = 2,
      "Same-generation physical replacement retains legitimate revision ordering");
    release(probe);
    ctx.confirm_destruction(replacement, 3);
    check(ctx.pool(1).res = null and then ctx.deferred_resources.count = 3,
      "Same-generation physical retry preserves its own revision history");
    terminal_confirm(replacement, 4);
    fresh := Guiyom.Window_Handle
      (Shift_Left(Unsigned_64(slot_generation(ctx, 1)), 32) or 1);
    ctx.restore_snapshot_resource(fresh, 3, restored);
    check(restored and then ctx.pool(1).retirement_revision = 0,
      "Reconciliation-created new generation resets only old lifecycle revision");
    terminal_confirm(fresh, 1);
    ctx.acquire_resource_lease(fresh, probe);
    check(not is_valid(probe) and then ctx.deferred_resources.count = 4,
      "New-generation low terminal revision is not rejected by old watermark");
    cleanup;
    check(ctx.destroy_count = 4 and then ctx.deferred_resources.count = 0,
      "Terminal gap and physical replacement owners each release once: destroyed=" &
        Natural'Image(ctx.destroy_count) & " deferred=" & Natural'Image(ctx.deferred_resources.count));
  exception
    when others => cleanup; raise;
  end test_terminal_replacement_gap;

end Guiyom.Display.Resource_Pool.Tester;
