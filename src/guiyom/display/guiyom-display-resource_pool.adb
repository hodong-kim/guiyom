-- ============================================================================
-- guiyom-display-resource_pool.adb
-- Copyright (c) 2025,2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Log;
with Clair.Status;
with Guiyom.Raster_Allocation;

package body Guiyom.Display.Resource_Pool is

  use type Guiyom.Display_Channels.Bundle_Access;
  use type Guiyom.Window_Control.Position_Target_Kind;

  use type System.Address;
  use type Interfaces.Unsigned_32;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Events.Event;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Events.Event_Source;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Protocol.Window_Control.Position_Control_Revision;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Protocol.Window_Control.Surface_Configuration;
  use type Clair.Status.Code;
  use type Guiyom.Renderer.Renderer_Access;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Guiyom.Raster_Allocation.Budget_Access;
  use type Guiyom.Raster_Allocation.Waiter_Access;
  use type Guiyom.Raster_Allocation.Reservation_Attempt_Result;

  procedure notify_deferred_pressure (self : in out Guiyom.Display.Context);

  -- Caller owns pool_mutex and the sole Display deferred-queue executor.
  -- Full capacity retains the exact source; never create a stack-only owner.
  procedure transfer_to_deferred_locked
    (self : in out Guiyom.Display.Context; idx : Slot_Index)
  is
    destination : Natural;
  begin
    if self.pool(idx).res = null or else
       self.deferred_resources.count = Guiyom.MAX_WINDOW_HANDLES
    then
      return;
    end if;
    destination := self.deferred_resources.count + 1;
    self.deferred_resources.items(destination) := self.pool(idx).res;
    self.deferred_resources.count := destination;
    self.pool(idx).res := null;
  end transfer_to_deferred_locked;

  procedure destroy_renderer_storage
    (res : Guiyom.Display.Window_Resource_Access)
  is
    status : Clair.Status.Code;
  begin
    if res = null then
      return;
    elsif res.renderer = null then
      if Guiyom.Raster_Allocation.is_active
           (res.renderer_raster_reservation)
      then
        raise Program_Error with
          "Guiyom.Display: renderer reservation exists without renderer";
      end if;
      return;
    end if;

    if res.renderer_factory = null then
      raise Program_Error with
        "Guiyom.Display: renderer has no owning factory";
    elsif not Guiyom.Raster_Allocation.is_active
                (res.renderer_raster_reservation)
    then
      raise Program_Error with
        "Guiyom.Display: renderer has no raster reservation";
    end if;

    status := Guiyom.Renderer_Factory.destroy_renderer
      (res.renderer_factory.all, res.renderer);
    if status /= Clair.Status.OK or else res.renderer /= null then
      raise Program_Error with
        "Guiyom.Display: renderer factory destruction failed";
    end if;

    Guiyom.Raster_Allocation.release (res.renderer_raster_reservation);
  end destroy_renderer_storage;

  procedure destroy_bound_renderer (res : Guiyom.Display.Window_Resource_Access)
  is
  begin
    if res = null then
      return;
    elsif res.renderer = null then
      if Guiyom.Raster_Allocation.is_active
           (res.renderer_raster_reservation)
      then
        raise Program_Error with
          "Guiyom.Display: raster reservation exists without renderer";
      end if;
      return;
    end if;

    declare
      retired : Boolean := False;
    begin
      -- This protected operation is the linearization point against present
      -- admission.  Either an admitted present keeps the renderer alive, or
      -- all later admission observes an invalid target generation.
      res.configuration_gate.retire_target_generation (retired);
      if not retired then
        raise Program_Error with
          "Guiyom.Display: renderer destruction raced active presentation";
      end if;
    end;

    destroy_renderer_storage (res);
  end destroy_bound_renderer;

  function try_destroy_invalid_renderer
    (res : Guiyom.Display.Window_Resource_Access) return Boolean
  is
    retired : Boolean := False;
  begin
    if res = null or else res.renderer = null then
      return True;
    end if;

    if res.configuration_gate.target_generation /=
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
    then
      raise Program_Error with
        "Guiyom.Display: renderer recovery requires an unpublished target";
    end if;

    -- The Display publication is the usability authority.  A renderer whose
    -- factory rollback failed may still own a concrete target generation, but
    -- it remains cleanup-only until this resource destroys it successfully.
    -- Never wait on an admitted native presentation from the shared renderer
    -- worker.  The configuration gate retains one exact retry while that
    -- presentation owns the old target and releases it on the last guard.
    res.configuration_gate.retire_target_generation (retired);
    if not retired then
      return False;
    end if;

    destroy_renderer_storage (res);
    return True;
  end try_destroy_invalid_renderer;

  procedure initialize_preparation
    (self : in out Window_Preparation;
     source_session, source_display : System.Address;
     source_generation : Interfaces.Unsigned_64;
     policy : Guiyom.Window_Creation_Policy;
     device_context : System.Address;
     target_hold : not null Resource_Lease_Access;
     admission_closed : not null Admission_Flag_Access;
     target_closed : not null Admission_Flag_Access;
     fault_after_for_test : Natural := 0;
     fixed_initial_configuration : Boolean := False) is
  begin
    if self.state /= Empty or else source_session = System.Null_Address or else
       source_display = System.Null_Address or else source_generation = 0 or else
       device_context = System.Null_Address or else target_hold.active or else
       target_hold.res /= null or else target_hold.presentation_guard_held or else
       target_hold.presentation_guard_index /= 0
    then
      raise Program_Error with "Guiyom: invalid Window preparation";
    end if;
    if fixed_initial_configuration and then
       policy.role /= Guiyom.Non_Activating_Auxiliary_Window
    then
      raise Program_Error with "Guiyom: fixed prepared policy lacks auxiliary qualification";
    end if;
    self.source_session := source_session;
    self.source_display := source_display;
    self.source_generation := source_generation;
    self.policy := policy;
    self.fixed_initial_configuration := fixed_initial_configuration;
    self.device_context := device_context;
    self.target_hold := target_hold;
    self.admission_closed := admission_closed;
    self.target_closed := target_closed;
    self.fault_after_for_test := fault_after_for_test;
    self.state := Caller_Owned;
  end initialize_preparation;

  function preparation_admits
    (self : Guiyom.Display.Context'class; preparation : Window_Preparation;
     policy : Guiyom.Window_Creation_Policy) return Boolean is
  begin
    return preparation.state = Caller_Owned and then
      preparation.fixed_initial_configuration and then
      policy.role = Guiyom.Non_Activating_Auxiliary_Window and then
      preparation.source_session = self.anchor_source_session and then
      preparation.source_display = self'Address and then
      preparation.source_generation /= 0 and then
      preparation.source_generation = self.anchor_source_generation and then
      preparation.policy = policy and then
      preparation.admission_closed /= null and then
      preparation.target_closed /= null and then
      not Boolean(preparation.admission_closed.all) and then
      not Boolean(preparation.target_closed.all);
  end preparation_admits;

  function requires_qualified_input (preparation : Window_Preparation) return Boolean is
    (preparation.fixed_initial_configuration);

  function disposition (self : Window_Preparation)
    return Preparation_Disposition is (self.state);
  function owns_window (self : Window_Preparation; identity : Guiyom.Window_Identity)
    return Boolean is
    (self.state = Resource_Owned and then identity /= Guiyom.NULL_WINDOW_IDENTITY
     and then self.owner_identity = identity);
  function allocated_handle (self : Window_Preparation)
    return Guiyom.Window_Handle is (self.handle);

  function allocate_handle_impl
    (self           : in out Guiyom.Display.Context;
     owner_identity : Guiyom.Window_Identity;
     preparation : access Window_Preparation;
     policy : Guiyom.Window_Creation_Policy) return Guiyom.Window_Handle
  is
    use Interfaces;
    idx          : Slot_Index := self.next_free;
    generation   : Unsigned_32;
    state        : Unsigned_64;
    first        : constant Slot_Index := self.next_free;
    new_resource : Window_Resource_Access := null;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    active_state : Atomic_State := 0;

    procedure fault (stage : Natural) is
    begin
      if preparation /= null and then
         preparation.fault_after_for_test = stage
      then
        raise Program_Error with "Guiyom: prepared allocation injected failure";
      end if;
    end fault;
  begin
    if owner_identity = Guiyom.NULL_WINDOW_IDENTITY then
      raise Program_Error with
        "Guiyom.Display: Window owner identity must be nonzero";
    elsif not self.raster_budget_bound or else
          self.raster_budget = null or else
          self.raster_budget_waiter = null
    then
      raise Program_Error with
        "Guiyom.Display: Runtime raster budget is not bound";
    end if;

    if self.circuit_breaker_tripped then
      raise Program_Error with
        "Guiyom: Circuit Breaker active - New allocation restricted";
    end if;

    if preparation /= null then
      if preparation.state /= Caller_Owned or else
         preparation.allocated_resource /= null or else
         preparation.source_display /= self'Address or else
         preparation.source_session /= self.anchor_source_session or else
         preparation.source_generation /= self.anchor_source_generation or else
         preparation.policy /= policy or else
         preparation.target_hold = null or else
         preparation.target_hold.active or else
         preparation.target_hold.res /= null or else
         preparation.target_hold.presentation_guard_held or else
         preparation.target_hold.presentation_guard_index /= 0 or else
         preparation.admission_closed = null or else
         preparation.target_closed = null
      then
        raise Program_Error with "Guiyom: stale or consumed Window preparation";
      end if;
    end if;

    self.pool_mutex.lock;
    begin
      loop
        state := Unsigned_64(self.pool(idx).state);
        exit when not self.pool(idx).generation_exhausted and then
          (state and 1) = 0 and then self.pool(idx).res = null;

        idx := (idx mod Slot_Index(Guiyom.MAX_WINDOW_HANDLES)) + 1;
        if idx = first then
          raise Storage_Error with "Guiyom: Resource Pool exhausted";
        end if;
      end loop;

      if state = 0 then
        generation := 1;
      else
        generation := Unsigned_32(Shift_Right (state, 32));
        if generation = 0 then
          generation := 1;
        end if;
      end if;

      if generation = 0 or else self.pool(idx).generation_exhausted then
        raise Storage_Error with "Guiyom: Resource generation exhausted";
      end if;

      handle := Guiyom.Window_Handle
        (Shift_Left (Unsigned_64(generation), 32) or Unsigned_64(idx));
      active_state := Atomic_State (Shift_Left (Unsigned_64(generation), 32) or 1);
      if preparation = null then
        new_resource := new Window_Resource;
      else
        if preparation.admission_closed.all or else preparation.target_closed.all then
          raise Program_Error with "Guiyom: Window preparation admission closed";
        end if;
        fault (1);
        -- Direct durable allocation: no untracked post-allocation local gap.
        preparation.allocated_resource := new Window_Resource;
        new_resource := preparation.allocated_resource;
        fault (2);
        preparation.owner_identity := owner_identity;
        preparation.handle := handle;
        preparation.state := Transfer_Started;
        fault (3);
      end if;
      new_resource.res_index        := idx;
      new_resource.generation       := generation;
      new_resource.owner_identity   := owner_identity;
      new_resource.renderer_factory := self.renderer_factory;
      new_resource.raster_budget        := self.raster_budget;
      new_resource.raster_budget_waiter := self.raster_budget_waiter;

      if preparation /= null then
        new_resource.construction_prepared := True;
        new_resource.prepared_policy := preparation.policy;
        new_resource.prepared_source_display := preparation.source_display;
        new_resource.prepared_source_session := preparation.source_session;
        new_resource.prepared_source_generation := preparation.source_generation;
        new_resource.prepared_fixed_configuration := preparation.fixed_initial_configuration;
        new_resource.prepared_closed := preparation.target_closed;
        new_resource.device_context := preparation.device_context;
        fault (4);
        new_resource.ref_count := 1;
        preparation.target_hold.res := new_resource;
        preparation.target_hold.active := True;
        preparation.target_hold.presentation_guard_held := False;
        preparation.target_hold.presentation_guard_index := 0;
        fault (5);
      end if;
      self.pool(idx).retirement_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
      self.pool(idx).last_surface_observation_sequence :=
        Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
      self.pool(idx).last_surface_observation_scale := Guiyom.UNIT_SCALE;
      self.pool(idx).has_surface_observation_scale := False;
      self.pool(idx).surface_configuration := (others => <>);
      if preparation /= null then
        preparation.state := Resource_Owned;
        fault (6);
      end if;
      self.pool(idx).res := new_resource;
      fault (7);
      self.pool(idx).state := active_state;
      fault (8);
      self.next_free :=
        (idx mod Slot_Index(Guiyom.MAX_WINDOW_HANDLES)) + 1;
    exception
      when others =>
        if preparation /= null and then
           preparation.allocated_resource /= null
        then
          if self.pool(idx).res = preparation.allocated_resource and then
             self.pool(idx).state = active_state and then
             (Unsigned_64(active_state) and 1) /= 0
          then
            preparation.state := Resource_Owned;
          else
            preparation.state := Transfer_Unknown;
          end if;
        end if;
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    fault (9);
    return handle;
  end allocate_handle_impl;

  function allocate_handle
    (self : in out Guiyom.Display.Context;
     owner_identity : Guiyom.Window_Identity) return Guiyom.Window_Handle is
  begin
    return allocate_handle_impl
      (self, owner_identity, null, Guiyom.DEFAULT_WINDOW_CREATION_POLICY);
  end allocate_handle;

  function allocate_prepared_handle
    (self : in out Guiyom.Display.Context;
     owner_identity : Guiyom.Window_Identity;
     policy : Guiyom.Window_Creation_Policy;
     preparation : aliased in out Window_Preparation)
    return Guiyom.Window_Handle is
  begin
    return allocate_handle_impl (self, owner_identity, preparation'access, policy);
  end allocate_prepared_handle;

  function is_prepared_handle
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle)
    return Boolean
  is
    use Interfaces;
    raw : constant Unsigned_64 := Unsigned_64(handle);
    slot : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right(raw, 32));
    result : Boolean := False;
  begin
    if slot = 0 or else slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then return False; end if;
    self.pool_mutex.lock;
    begin
      result := self.pool(Slot_Index(slot)).res /= null and then
        self.pool(Slot_Index(slot)).res.generation = generation and then
        Unsigned_64(self.pool(Slot_Index(slot)).state) = (Shift_Left(Unsigned_64(generation), 32) or 1)
        and then self.pool(Slot_Index(slot)).res.construction_prepared;
    exception
      when others => self.pool_mutex.unlock; raise;
    end;
    self.pool_mutex.unlock;
    return result;
  end is_prepared_handle;

  procedure invalidate_handle
    (self   : in out Guiyom.Display.Context;
     handle : Guiyom.Window_Handle)
  is
    use Interfaces;
    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 :=
      Unsigned_32(Shift_Right (raw, 32));
    expected   : constant Unsigned_64 :=
      Shift_Left (Unsigned_64(generation), 32) or 1;
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      return;
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(idx).generation_exhausted or else
           Unsigned_64(self.pool(idx).state) /= expected
        then
          self.pool_mutex.unlock;
          return;
        end if;

        if self.pool(idx).res /= null then
          self.pool(idx).res.configuration_gate.cancel_target_retry;
          self.pool(idx).res.owner_identity := Guiyom.NULL_WINDOW_IDENTITY;
        end if;

        if generation = Unsigned_32'last then
          self.pool(idx).state := Atomic_State
            (Shift_Left (Unsigned_64(Unsigned_32'last), 32));
          self.pool(idx).generation_exhausted := True;
        else
          self.pool(idx).state := Atomic_State
            (Shift_Left (Unsigned_64(generation + 1), 32));
        end if;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;
  end invalidate_handle;

  procedure retire_exact_locked
    (self       : in out Guiyom.Display.Context;
     idx        : Slot_Index;
     generation : Interfaces.Unsigned_32;
     revision   : Guiyom.Protocol.Window_Control.Control_Revision;
     result     : out Guiyom.Display.Exact_Handle_Retirement_Result)
  is
    use Interfaces;
    state       : constant Unsigned_64 := Unsigned_64(self.pool(idx).state);
    active      : constant Boolean := (state and 1) /= 0;
    state_gen   : constant Unsigned_32 := Unsigned_32(Shift_Right (state, 32));
  begin
    if generation = 0 then
      result := Guiyom.Display.Invalid_Handle;
      return;
    end if;

    if self.pool(idx).generation_exhausted then
      result := Guiyom.Display.Generation_Exhausted;
      return;
    end if;

    if active then
      if state_gen < generation then
        result := Guiyom.Display.Conflicting_Generation;
      elsif state_gen > generation then
        result := Guiyom.Display.Already_Retired;
      else
        if self.pool(idx).res /= null then
          self.pool(idx).res.configuration_gate.cancel_target_retry;
          self.pool(idx).res.owner_identity := Guiyom.NULL_WINDOW_IDENTITY;
        end if;
        self.pool(idx).retirement_revision := revision;
        if generation = Unsigned_32'last then
          self.pool(idx).state := Atomic_State
            (Shift_Left (Unsigned_64(Unsigned_32'last), 32));
          self.pool(idx).generation_exhausted := True;
        else
          self.pool(idx).state := Atomic_State
            (Shift_Left (Unsigned_64(generation + 1), 32));
        end if;
        result := Guiyom.Display.Retired_Active;
      end if;
      return;
    end if;

    if state = 0 then
      if generation = Unsigned_32'last then
        self.pool(idx).state := Atomic_State
          (Shift_Left (Unsigned_64(Unsigned_32'last), 32));
        self.pool(idx).generation_exhausted := True;
      else
        self.pool(idx).state := Atomic_State
          (Shift_Left (Unsigned_64(generation + 1), 32));
      end if;
      self.pool(idx).retirement_revision := revision;
      result := Guiyom.Display.Retirement_Tombstone_Installed;
    elsif state_gen > generation then
      if state_gen = generation + 1 and then
         revision > self.pool(idx).retirement_revision
      then
        self.pool(idx).retirement_revision := revision;
      end if;
      result := Guiyom.Display.Already_Retired;
    elsif state_gen = generation and then self.pool(idx).res = null then
      if generation = Unsigned_32'last then
        self.pool(idx).generation_exhausted := True;
      else
        self.pool(idx).state := Atomic_State
          (Shift_Left (Unsigned_64(generation + 1), 32));
      end if;
      self.pool(idx).retirement_revision := revision;
      result := Guiyom.Display.Retirement_Tombstone_Installed;
    else
      result := Guiyom.Display.Conflicting_Generation;
    end if;
  end retire_exact_locked;

  procedure ensure_current_display_exact_retirement
    (self     : in out Guiyom.Display.Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     result   : out Guiyom.Display.Exact_Handle_Retirement_Result)
  is
    use Interfaces;
    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right (raw, 32));
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      result := Guiyom.Display.Invalid_Handle;
      return;
    end if;

    self.pool_mutex.lock;
    begin
      retire_exact_locked
        (self, Slot_Index(raw_slot), generation, revision, result);
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end ensure_current_display_exact_retirement;

  procedure install_replacement_retirement_watermark
    (self       : in out Guiyom.Display.Context;
     slot       : Slot_Index;
     generation : Interfaces.Unsigned_32;
     revision   : Guiyom.Protocol.Window_Control.Control_Revision;
     result     : out Guiyom.Display.Exact_Handle_Retirement_Result) is
  begin
    if slot < 1 or else slot > Guiyom.MAX_WINDOW_HANDLES or else
       generation = 0
    then
      result := Guiyom.Display.Invalid_Handle;
      return;
    end if;

    self.pool_mutex.lock;
    begin
      if self.pool(slot).res /= null or else
         (Interfaces.Unsigned_64(self.pool(slot).state) and 1) /= 0
      then
        result := Guiyom.Display.Conflicting_Generation;
      else
        retire_exact_locked (self, slot, generation, revision, result);
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end install_replacement_retirement_watermark;

  procedure confirm_destruction
    (self     : in out Guiyom.Display.Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     terminal_retirement : Boolean := False)
  is
    use Interfaces;
    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right (raw, 32));
    target     : Window_Resource_Access := null;
    retirement : Guiyom.Display.Exact_Handle_Retirement_Result;
  begin
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      return;
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(idx).res = null then
          if terminal_retirement then
            if revision >= self.pool(idx).retirement_revision then
              -- A terminal command also closes a physical replacement gap.
              -- Exact state/generation validation cannot retire a replacement.
              retire_exact_locked(self, idx, generation, revision, retirement);
            end if;
          else
            declare
              state : constant Unsigned_64 := Unsigned_64(self.pool(idx).state);
              state_generation : constant Unsigned_32 := Unsigned_32(Shift_Right(state, 32));
              same_lifetime : constant Boolean :=
                (if (state and 1) /= 0 then state_generation = generation
                 elsif self.pool(idx).generation_exhausted then state_generation = generation
                 else generation < Unsigned_32'Last and then state_generation = generation + 1);
            begin
              if same_lifetime and then revision > self.pool(idx).retirement_revision then
                self.pool(idx).retirement_revision := revision;
              end if;
            end;
          end if;
          self.pool_mutex.unlock;
          return;
        end if;

        if self.pool(idx).res.generation /= generation then
          self.pool_mutex.unlock;
          return;
        end if;

        if revision <= self.pool(idx).res.last_control_revision or else
           revision < self.pool(idx).retirement_revision
        then
          self.pool_mutex.unlock;
          return;
        end if;

        target                       := self.pool(idx).res;
        if not terminal_retirement and then target.prepared_fixed_configuration and then
           (Unsigned_64(self.pool(idx).state) and 1) /= 0
        then
          raise Program_Error with "Guiyom: qualified prepared Resource cannot be reconstructed";
        end if;
        if terminal_retirement then
          -- Actual Destroy command owns logical retirement authority. Physical
          -- replacement through the ordinary wrapper preserves its generation.
          retire_exact_locked (self, idx, generation, revision, retirement);
          if retirement not in Guiyom.Display.Retired_Active |
                               Guiyom.Display.Already_Retired |
                               Guiyom.Display.Generation_Exhausted
          then
            self.pool_mutex.unlock;
            return;
          end if;
          if target.owner_identity /= Guiyom.NULL_WINDOW_IDENTITY then
            raise Program_Error with "Guiyom: retired Resource still has live owner";
          end if;
        elsif self.deferred_resources.count = Guiyom.MAX_WINDOW_HANDLES and then
              (Unsigned_64(self.pool(idx).state) and 1) /= 0
        then
          -- Known nonconsumption: caller can retry physical replacement after
          -- real capacity progress. No revision/generation/owner mutation.
          raise Storage_Error with "Guiyom: physical Resource replacement retained at capacity";
        end if;
        target.last_control_revision := revision;
        self.pool(idx).retirement_revision := revision;
        transfer_to_deferred_locked (self, idx);
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;

    if target /= null then
      notify_deferred_pressure (self);
    end if;
  end confirm_destruction;

  procedure reap_orphaned_windows (self : in out Guiyom.Display.Context)
  is
    use Interfaces;

  begin
    self.pool_mutex.lock;
    begin
      for i in self.pool'range loop
        declare
          current_state : constant Unsigned_64
                        := Unsigned_64(self.pool(i).state);
          state_active  : constant Boolean := (current_state and 1) /= 0;
          target_res    : constant Window_Resource_Access
                        := self.pool(i).res;
        begin
          if not state_active
             and then target_res /= null
             and then target_res.owner_identity = Guiyom.NULL_WINDOW_IDENTITY
          then
            transfer_to_deferred_locked (self, i);
          end if;
        end;
      end loop;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    -- Every selected owner is durable before any fallible notification.
    notify_deferred_pressure (self);
  end reap_orphaned_windows;

  procedure restore_snapshot_resource
    (self           : in out Guiyom.Display.Context;
     handle         : Guiyom.Window_Handle;
     owner_identity : Guiyom.Window_Identity;
     needs_creation : out Boolean)
  is
    use Interfaces;
    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right (raw, 32));
  begin
    needs_creation := False;
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0 or else
       owner_identity = Guiyom.NULL_WINDOW_IDENTITY
    then
      return;
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
      active_state : constant Unsigned_64 :=
        Shift_Left (Unsigned_64(generation), 32) or 1;
      activating_generation : Boolean := False;
    begin
      self.pool_mutex.lock;
      begin
        if self.pool(idx).generation_exhausted then
          self.pool_mutex.unlock;
          return;
        end if;

        declare
          state : constant Unsigned_64 := Unsigned_64(self.pool(idx).state);
          state_generation : constant Unsigned_32 :=
            Unsigned_32(Shift_Right (state, 32));
        begin
          if (state and 1) /= 0 then
            if state /= active_state then
              self.pool_mutex.unlock;
              return;
            end if;
          elsif state /= 0 and then state_generation > generation then
            -- A terminal retirement watermark dominates this stale snapshot.
            self.pool_mutex.unlock;
            return;
          elsif self.pool(idx).res /= null then
            self.pool_mutex.unlock;
            return;
          else
            self.pool(idx).state := Atomic_State(active_state);
            activating_generation := True;
          end if;
        end;

        if activating_generation then
          self.pool(idx).retirement_revision :=
            Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
          self.pool(idx).last_surface_observation_sequence :=
            Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
          self.pool(idx).last_surface_observation_scale := Guiyom.UNIT_SCALE;
          self.pool(idx).has_surface_observation_scale := False;
          self.pool(idx).surface_configuration := (others => <>);
        end if;

        if self.pool(idx).res = null then
          self.pool(idx).res := new Window_Resource;
          self.pool(idx).res.res_index := idx;
          self.pool(idx).res.generation := generation;
          self.pool(idx).res.owner_identity := owner_identity;
          self.pool(idx).res.renderer_factory := self.renderer_factory;
          self.pool(idx).res.raster_budget := self.raster_budget;
          self.pool(idx).res.raster_budget_waiter := self.raster_budget_waiter;
          self.pool(idx).res.configuration_gate.initialize
            (self.pool(idx).surface_configuration);
          needs_creation := True;
        else
          self.pool(idx).res.owner_identity := owner_identity;
          needs_creation :=
            self.pool(idx).res.creation_disposition = Creation_Not_Attempted;
        end if;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;
  end restore_snapshot_resource;

  function is_current_handle
    (self : Guiyom.Display.Context'class; handle : Guiyom.Window_Handle)
    return Boolean
  is
    use Interfaces;
    val : constant Unsigned_64 := Unsigned_64(handle);
    idx : constant Slot_Index := Slot_Index(val and 16#FFFF_FFFF#);
    expected : constant Unsigned_64 :=
      (val and 16#FFFF_FFFF_0000_0000#) or 1;
    current : Boolean;
    mtx : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    if idx < 1 or else idx > Guiyom.MAX_WINDOW_HANDLES then return False; end if;
    mtx.lock;
    current := not self.pool(idx).generation_exhausted and then
      Unsigned_64(self.pool(idx).state) = expected;
    mtx.unlock;
    return current;
  end is_current_handle;

  function acquire_resource_access
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Window_Resource_Access
  is
    use Interfaces;
    val            : constant Unsigned_64 := Unsigned_64(handle);
    idx            : constant Slot_Index  := Slot_Index(val and 16#FFFF_FFFF#);
    expected_state : constant Unsigned_64
                   := (val and 16#FFFF_FFFF_0000_0000#) or 1;
    res            : Window_Resource_Access;
    dummy          : Reference_Count;
    mtx            : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    if idx < 1 or else idx > Guiyom.MAX_WINDOW_HANDLES then
      return null;
    end if;

    mtx.lock;
    begin
      if self.pool(idx).generation_exhausted or else
         Unsigned_64(self.pool(idx).state) /= expected_state
      then
        mtx.unlock;
        return null;
      end if;

      res := self.pool(idx).res;
      if res /= null then
        dummy := Atomic_Ref_Ops.atomic_fetch_and_add (res.ref_count, 1);
      end if;
    exception
      when others =>
        mtx.unlock;
        raise;
    end;
    mtx.unlock;

    if res /= null then
      return res;
    end if;

    return null;
  end acquire_resource_access;

  procedure acquire_resource_lease
    (self   : Guiyom.Display.Context'class;
    handle : Guiyom.Window_Handle;
    lease  : out Guiyom.Display.Resource_Lease)
  is
    res : constant Window_Resource_Access :=
      acquire_resource_access (self, handle);
  begin
    lease.res                      := res;
    lease.active                   := res /= null;
    lease.presentation_guard_held  := False;
    lease.presentation_guard_index := 0;
  end acquire_resource_lease;

  function is_valid (lease : Guiyom.Display.Resource_Lease) return Boolean is
  begin
    return lease.active and then lease.res /= null;
  end is_valid;

  procedure require_valid_lease (lease : Guiyom.Display.Resource_Lease) is
  begin
    if not is_valid (lease) then
      raise Program_Error with "Guiyom.Display: invalid resource lease.";
    end if;
  end require_valid_lease;

  procedure release (lease : in out Guiyom.Display.Resource_Lease)
  is
    dummy : Reference_Count;
  begin
    require_valid_lease (lease);

    if lease.presentation_guard_held then
      raise Program_Error with
        "Guiyom.Display: resource lease released with active present guard";
    end if;

    dummy := Atomic_Ref_Ops.atomic_fetch_and_subtract (lease.res.ref_count, 1);

    if dummy = 0 then
      raise Program_Error with
        "Guiyom.Display: release without matching resource acquire.";
    end if;

    lease.res                      := null;
    lease.active                   := False;
    lease.presentation_guard_held  := False;
    lease.presentation_guard_index := 0;
  end release;

  function leased_resource (lease : Guiyom.Display.Resource_Lease)
  return Window_Resource_Access is
  begin
    require_valid_lease (lease);

    return lease.res;
  end leased_resource;

  function native_handle (lease : Guiyom.Display.Resource_Lease)
  return System.Address is
  begin
    return leased_resource (lease).native_handle;
  end native_handle;

  function device_context (lease : Guiyom.Display.Resource_Lease)
  return System.Address is
  begin
    return leased_resource (lease).device_context;
  end device_context;

  function native_width (lease : Guiyom.Display.Resource_Lease)
  return Integer is
  begin
    return leased_resource (lease).native_width;
  end native_width;

  function native_height (lease : Guiyom.Display.Resource_Lease)
  return Integer is
  begin
    return leased_resource (lease).native_height;
  end native_height;

  function is_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean is
  begin
    return
      revision > leased_resource (lease).last_control_revision;
  end is_control_revision_newer;

  function is_control_revision_stale
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean is
  begin
    return
      revision < leased_resource (lease).last_control_revision;
  end is_control_revision_stale;

  procedure commit_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if revision < res.last_control_revision then
      raise Program_Error with
        "Guiyom.Display: control revision regression";
    end if;

    res.last_control_revision := revision;
  end commit_control_revision;

  function is_size_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean is
  begin
    return revision > leased_resource (lease).last_size_control_revision;
  end is_size_control_revision_newer;

  function is_size_control_revision_stale
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean is
  begin
    return revision < leased_resource (lease).last_size_control_revision;
  end is_size_control_revision_stale;

  procedure commit_size_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if revision < res.last_size_control_revision then
      raise Program_Error with
        "Guiyom.Display: size-control revision regression";
    end if;

    res.last_size_control_revision := revision;
  end commit_size_control_revision;

  function is_position_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision)
     return Boolean is
  begin
    return revision > leased_resource (lease).last_position_control_revision;
  end is_position_control_revision_newer;

  procedure commit_position_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision;
     ready : Boolean := True;
     kind : Guiyom.Window_Control.Position_Target_Kind :=
       Guiyom.Window_Control.Logical_Position)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if revision < res.last_position_control_revision then
      raise Program_Error with
        "Guiyom.Display: position-control revision regression";
    end if;

    res.last_position_control_revision := revision;
    res.position_ready := ready;
    res.position_kind := kind;
  end commit_position_control_revision;

  function position_is_ready
    (lease : Guiyom.Display.Resource_Lease;
     required_revision : Guiyom.Window_Control.Position_Control_Revision;
     anchored : Boolean := False)
    return Boolean
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if not res.position_ready then return False; end if;
    if anchored then
      return res.position_kind = Guiyom.Window_Control.Anchored_Position and then
        res.last_position_control_revision = required_revision;
    end if;
    return res.position_kind = Guiyom.Window_Control.Logical_Position and then
      res.last_position_control_revision >= required_revision;
  end position_is_ready;

  function current_position_control_revision (lease : Guiyom.Display.Resource_Lease)
    return Guiyom.Window_Control.Position_Control_Revision is
  begin
    return leased_resource (lease).last_position_control_revision;
  end current_position_control_revision;

  function current_size_control_revision (lease : Guiyom.Display.Resource_Lease)
     return Guiyom.Protocol.Window_Control.Size_Control_Revision is
  begin
    return leased_resource (lease).last_size_control_revision;
  end current_size_control_revision;

  procedure publish_surface_configuration
    (self          : in out Guiyom.Display.Context'class;
     handle        : Guiyom.Window_Handle;
     configuration : Guiyom.Protocol.Window_Control.Surface_Configuration;
     advanced      : out Boolean)
  is
    use Interfaces;

    raw        : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot   : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation : constant Unsigned_32 := Unsigned_32(Shift_Right (raw, 32));
    previous_revision : Guiyom.Protocol.Window_Control.Configuration_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
  begin
    advanced := False;
    Guiyom.Protocol.Window_Control.validate (configuration);
    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0 or else
       configuration.revision =
         Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION
    then
      raise Program_Error with
        "Guiyom.Display: invalid Surface configuration publication";
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
      expected_state : constant Unsigned_64 :=
        Shift_Left (Unsigned_64(generation), 32) or 1;
      res : Window_Resource_Access;
    begin
      self.pool_mutex.lock;
      begin
        if not self.pool(idx).generation_exhausted and then
           Unsigned_64(self.pool(idx).state) = expected_state
        then
          previous_revision :=
            self.pool(idx).surface_configuration.revision;

          if configuration.revision = previous_revision and then
             previous_revision /=
               Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION and then
             configuration /= self.pool(idx).surface_configuration
          then
            raise Program_Error with
              "Guiyom.Display: equal Surface revision changed configuration";
          elsif configuration.revision >= previous_revision then
            res := self.pool(idx).res;
            if res /= null then
              if res.generation /= generation then
                raise Program_Error with
                  "Guiyom.Display: Surface resource generation mismatch";
              end if;

              -- This protected update is the linearization point for future
              -- renderer and present admission.  Already-admitted native
              -- presents retain their frame guards and may finish normally.
              res.configuration_gate.publish (configuration);
            end if;

            self.pool(idx).surface_configuration := configuration;
            advanced := configuration.revision > previous_revision;
          end if;
        end if;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end;
  end publish_surface_configuration;

  procedure request_renderer_retry
    (lease                  : Guiyom.Display.Resource_Lease;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     requested              : out Boolean)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    res.configuration_gate.request_target_retry
      (configuration_revision, requested);
  end request_renderer_retry;

  procedure begin_renderer_frame
    (lease                  : Guiyom.Display.Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     accepted               : out Boolean)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if configuration_revision =
       Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION
    then
      raise Program_Error with
        "Guiyom.Display: renderer frame has no Surface configuration";
    end if;

    res.frame_mutexes(buffer_idx).lock;
    begin
      res.configuration_gate.begin_renderer_frame
        (buffer_idx, configuration_revision, accepted);
    exception
      when others =>
        res.frame_mutexes(buffer_idx).unlock;
        raise;
    end;
    res.frame_mutexes(buffer_idx).unlock;
  end begin_renderer_frame;

  procedure commit_renderer_frame
    (lease                  : Guiyom.Display.Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     target_generation      : Guiyom.Renderer.Render_Target_Generation;
     committed              : out Boolean)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    if configuration_revision =
       Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION
    then
      raise Program_Error with
        "Guiyom.Display: renderer completion has no Surface configuration";
    end if;

    res.frame_mutexes(buffer_idx).lock;
    begin
      res.configuration_gate.commit_renderer_frame
        (buffer_idx, configuration_revision, target_generation, committed);
    exception
      when others =>
        res.frame_mutexes(buffer_idx).unlock;
        raise;
    end;
    res.frame_mutexes(buffer_idx).unlock;
  end commit_renderer_frame;

  procedure begin_present_frame
    (lease      : in out Guiyom.Display.Resource_Lease;
     buffer_idx : Guiyom.Frame_Index;
     accepted   : out Boolean)
  is
    res        : Window_Resource_Access;
    lock_held  : Boolean := False;
    registered : Boolean := False;
  begin
    require_valid_lease (lease);
    if lease.presentation_guard_held then
      raise Program_Error with
        "Guiyom.Display: duplicate present guard acquisition";
    end if;

    res                            := lease.res;
    accepted                       := False;
    lease.presentation_guard_index := 0;
    -- Configuration and native creation are independent admission facts.
    -- A partial native owner may already have a usable configuration.
    if res.creation_disposition /= Creation_Completed or else
       not Guiyom.Display.native_admission_open(lease)
    then return; end if;
    res.frame_mutexes(buffer_idx).lock;
    lock_held := True;

    res.configuration_gate.begin_present_frame (buffer_idx, accepted);
    registered := accepted;

    if accepted then
      lease.presentation_guard_held  := True;
      lease.presentation_guard_index := buffer_idx;
      return;
    end if;

    res.frame_mutexes(buffer_idx).unlock;
  exception
    when others =>
      lease.presentation_guard_held  := False;
      lease.presentation_guard_index := 0;
      if registered then
        begin
          declare
            retry_ready : Boolean;
          begin
            res.configuration_gate.end_present_frame
              (buffer_idx, retry_ready);
          end;
        exception
          when others =>
            if lock_held then
              res.frame_mutexes(buffer_idx).unlock;
            end if;
            raise;
        end;
      end if;
      if lock_held then
        res.frame_mutexes(buffer_idx).unlock;
      end if;
      raise;
  end begin_present_frame;

  procedure end_present_frame
    (lease                : in out Guiyom.Display.Resource_Lease;
     renderer_retry_ready : out Boolean)
  is
    res        : Window_Resource_Access;
    buffer_idx : Guiyom.Frame_Index;
  begin
    renderer_retry_ready := False;
    require_valid_lease (lease);
    if not lease.presentation_guard_held then
      raise Program_Error with
        "Guiyom.Display: present guard release without acquisition";
    end if;

    res        := lease.res;
    buffer_idx := lease.presentation_guard_index;
    begin
      res.configuration_gate.end_present_frame
        (buffer_idx, renderer_retry_ready);
    exception
      when others =>
        lease.presentation_guard_held  := False;
        lease.presentation_guard_index := 0;
        res.frame_mutexes(buffer_idx).unlock;
        raise;
    end;

    lease.presentation_guard_held  := False;
    lease.presentation_guard_index := 0;
    res.frame_mutexes(buffer_idx).unlock;
  end end_present_frame;

  function snapshot_present_frame
    (lease      : Guiyom.Display.Resource_Lease;
     buffer_idx : Guiyom.Frame_Index)
  return Guiyom.Display.Resource_Frame_Snapshot
  is
    res   : constant Window_Resource_Access := leased_resource (lease);
    rend  : constant Guiyom.Renderer.Renderer_Access := res.renderer;
    frame : Guiyom.Display.Resource_Frame_Snapshot;
    accepted_generation : Guiyom.Renderer.Render_Target_Generation;
    renderer_generation : Guiyom.Renderer.Render_Target_Generation;
  begin
    accepted_generation :=
      res.configuration_gate.presenting_target_generation (buffer_idx);

    if accepted_generation =
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION or else
       rend = null
    then
      -- The generated handle may still be current while resource storage was
      -- reconstructed after the outer present lease was acquired.  Treat a
      -- guard mismatch as obsolete work and return an empty snapshot.
      return frame;
    end if;

    renderer_generation := rend.frame_target_generation (buffer_idx);
    if renderer_generation /= accepted_generation then
      return frame;
    end if;
    frame.target_generation := renderer_generation;
    frame.configuration :=
      res.configuration_gate.presenting_configuration (buffer_idx);

    if frame.configuration.revision =
         Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION or else
       not Guiyom.Protocol.Window_Control.is_renderable (frame.configuration)
    then
      return (others => <>);
    end if;

    frame.width  := rend.get_buffer_width (buffer_idx);
    frame.height := rend.get_buffer_height (buffer_idx);

    if frame.configuration.physical_render_size.value.width /=
         Guiyom.Physical_Extent(frame.width) or else
       frame.configuration.physical_render_size.value.height /=
         Guiyom.Physical_Extent(frame.height) or else
       frame.width /= res.native_width or else
       frame.height /= res.native_height
    then
      return (others => <>);
    end if;

    if frame.width <= 0 or else
       frame.height <= 0 or else
       frame.width > MAX_RENDER_FRAME_EXTENT or else
       frame.height > MAX_RENDER_FRAME_EXTENT
    then
      return frame;
    end if;

    frame.pixels := rend.get_pixels (buffer_idx);
    frame.valid  := frame.pixels /= System.NULL_ADDRESS;
    return frame;
  end snapshot_present_frame;

  procedure set_native_handle
    (lease : Guiyom.Display.Resource_Lease;
     value : System.Address) is
  begin
    leased_resource (lease).native_handle := value;
  end set_native_handle;

  procedure set_device_context
    (lease : Guiyom.Display.Resource_Lease;
     value : System.Address) is
  begin
    leased_resource (lease).device_context := value;
  end set_device_context;

  function renderer_frame_set_bytes
    (res    : not null Guiyom.Display.Window_Resource_Access;
     width  : Integer;
     height : Integer) return Guiyom.Raster_Allocation_Byte_Count
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
  begin
    if res.raster_budget = null then
      raise Program_Error with
        "Guiyom.Display: renderer resource has no Runtime raster budget";
    end if;

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => width,
       height          => height,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => Guiyom.Raster_Allocation_Byte_Count'last,
       result_metrics  => metrics);

    case result is
      when Guiyom.Raster_Allocation.Accepted =>
        return metrics.total_bytes;
      when Guiyom.Raster_Allocation.Invalid_Input =>
        raise Program_Error with
          "Guiyom.Display: invalid renderer raster request";
      when Guiyom.Raster_Allocation.Arithmetic_Overflow |
           Guiyom.Raster_Allocation.Budget_Exceeded =>
        raise Storage_Error with
          "Guiyom.Display: renderer raster arithmetic overflow";
    end case;
  end renderer_frame_set_bytes;

  function renderer_single_frame_bytes
    (res    : not null Guiyom.Display.Window_Resource_Access;
     width  : Integer;
     height : Integer) return Guiyom.Raster_Allocation_Byte_Count
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
  begin
    if res.raster_budget = null then
      raise Program_Error with
        "Guiyom.Display: renderer resource has no Runtime raster budget";
    end if;

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => width,
       height          => height,
       bytes_per_pixel => 4,
       buffer_count    => 1,
       budget          => Guiyom.Raster_Allocation_Byte_Count'last,
       result_metrics  => metrics);

    case result is
      when Guiyom.Raster_Allocation.Accepted =>
        return metrics.total_bytes;
      when Guiyom.Raster_Allocation.Invalid_Input |
           Guiyom.Raster_Allocation.Budget_Exceeded =>
        raise Program_Error with
          "Guiyom.Display: renderer published invalid raster storage extent";
      when Guiyom.Raster_Allocation.Arithmetic_Overflow =>
        raise Program_Error with
          "Guiyom.Display: renderer published overflowing raster storage extent";
    end case;
  end renderer_single_frame_bytes;

  procedure reserve_renderer_target
    (res    : not null Guiyom.Display.Window_Resource_Access;
     width  : Integer;
     height : Integer)
  is
    amount : constant Guiyom.Raster_Allocation_Byte_Count :=
      renderer_frame_set_bytes (res, width, height);
  begin
    if Guiyom.Raster_Allocation.is_active
         (res.renderer_raster_reservation)
    then
      raise Program_Error with
        "Guiyom.Display: renderer target reservation already active";
    end if;

    if res.raster_budget_waiter = null then
      raise Program_Error with
        "Guiyom.Display: renderer resource has no raster budget waiter";
    end if;

    case Guiyom.Raster_Allocation.try_reserve
      (res.raster_budget,
       amount,
       res.renderer_raster_reservation,
       res.raster_budget_waiter)
    is
      when Guiyom.Raster_Allocation.Reservation_Acquired =>
        null;
      when Guiyom.Raster_Allocation.Reservation_Waiting =>
        raise Guiyom.Raster_Allocation.Budget_Exhausted with
          "Guiyom.Display: Runtime raster budget temporarily exhausted";
      when Guiyom.Raster_Allocation.Reservation_Limit_Exceeded =>
        raise Guiyom.Raster_Allocation.Budget_Limit_Exceeded with
          "Guiyom.Display: renderer reservation exceeds Runtime raster budget";
    end case;
  end reserve_renderer_target;

  function renderer_required_bytes_for_target
    (res    : not null Guiyom.Display.Window_Resource_Access;
     width  : Integer;
     height : Integer) return Guiyom.Raster_Allocation_Byte_Count
  is
    rend : constant Guiyom.Renderer.Renderer_Access := res.renderer;
    target_frame_bytes : constant Guiyom.Raster_Allocation_Byte_Count :=
      renderer_single_frame_bytes (res, width, height);
    required : Guiyom.Raster_Allocation_Byte_Count := 0;
  begin
    if rend = null then
      raise Program_Error with
        "Guiyom.Display: renderer reservation requires a live renderer";
    end if;

    -- A resize may coexist with completed slots from an older target
    -- generation. Admission therefore covers, for each fixed slot, the larger
    -- of the storage still concretely owned by that slot and the proposed
    -- target storage that may replace it. This is stronger than comparing only
    -- the two whole-frame-set totals: after a partial shrink, a later growth
    -- can otherwise combine old-large and new-medium slots above both totals.
    for index in Guiyom.Frame_Index loop
      declare
        current_width  : constant Integer := rend.get_buffer_width (index);
        current_height : constant Integer := rend.get_buffer_height (index);
        frame_bytes    : Guiyom.Raster_Allocation_Byte_Count :=
          target_frame_bytes;
      begin
        if current_width = 0 and then current_height = 0 then
          null;
        elsif current_width <= 0 or else current_height <= 0 then
          raise Program_Error with
            "Guiyom.Display: renderer published partial frame extent";
        else
          declare
            actual : constant Guiyom.Raster_Allocation_Byte_Count :=
              renderer_single_frame_bytes
                (res, current_width, current_height);
          begin
            if actual > frame_bytes then
              frame_bytes := actual;
            end if;
          end;
        end if;

        if frame_bytes >
             Guiyom.Raster_Allocation_Byte_Count'last - required
        then
          raise Program_Error with
            "Guiyom.Display: renderer reservation requirement overflow";
        end if;
        required := required + frame_bytes;
      end;
    end loop;

    return required;
  end renderer_required_bytes_for_target;

  procedure reserve_renderer_growth
    (res    : not null Guiyom.Display.Window_Resource_Access;
     width  : Integer;
     height : Integer)
  is
    required : Guiyom.Raster_Allocation_Byte_Count;
    current  : Guiyom.Raster_Allocation_Byte_Count;
  begin
    if not Guiyom.Raster_Allocation.is_active
             (res.renderer_raster_reservation)
    then
      raise Program_Error with
        "Guiyom.Display: live renderer has no raster reservation";
    end if;

    required := renderer_required_bytes_for_target (res, width, height);
    current := Guiyom.Raster_Allocation.reserved_bytes
      (res.renderer_raster_reservation);
    if required > current then
      if res.raster_budget_waiter = null then
        raise Program_Error with
          "Guiyom.Display: renderer resource has no raster budget waiter";
      end if;

      case Guiyom.Raster_Allocation.try_resize
        (res.renderer_raster_reservation,
         required,
         res.raster_budget_waiter)
      is
        when Guiyom.Raster_Allocation.Reservation_Acquired =>
          null;
        when Guiyom.Raster_Allocation.Reservation_Waiting =>
          raise Guiyom.Raster_Allocation.Budget_Exhausted with
            "Guiyom.Display: Runtime raster budget temporarily exhausted " &
            "during growth";
        when Guiyom.Raster_Allocation.Reservation_Limit_Exceeded =>
          raise Guiyom.Raster_Allocation.Budget_Limit_Exceeded with
            "Guiyom.Display: renderer growth exceeds Runtime raster budget";
      end case;
    end if;
  end reserve_renderer_growth;

  procedure reconcile_renderer_reservation
    (res : not null Guiyom.Display.Window_Resource_Access)
  is
    rend : constant Guiyom.Renderer.Renderer_Access := res.renderer;
    required : Guiyom.Raster_Allocation_Byte_Count;
    current  : Guiyom.Raster_Allocation_Byte_Count;
  begin
    if rend = null or else
       not Guiyom.Raster_Allocation.is_active
             (res.renderer_raster_reservation)
    then
      raise Program_Error with
        "Guiyom.Display: reservation reconciliation requires live renderer";
    end if;

    required := renderer_required_bytes_for_target
      (res, rend.get_width, rend.get_height);
    current := Guiyom.Raster_Allocation.reserved_bytes
      (res.renderer_raster_reservation);
    if required > current then
      raise Program_Error with
        "Guiyom.Display: renderer storage escaped its raster reservation";
    elsif required < current then
      if res.raster_budget_waiter = null then
        raise Program_Error with
          "Guiyom.Display: renderer resource has no raster budget waiter";
      end if;

      if Guiyom.Raster_Allocation.try_resize
           (res.renderer_raster_reservation,
            required,
            res.raster_budget_waiter) /=
         Guiyom.Raster_Allocation.Reservation_Acquired
      then
        raise Program_Error with
          "Guiyom.Display: renderer reservation shrink was rejected";
      end if;
    end if;
  end reconcile_renderer_reservation;

  procedure create_renderer
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer)
  is
    res      : constant Window_Resource_Access := leased_resource (lease);
    renderer : Guiyom.Renderer.Renderer_Access := null;
    status   : Clair.Status.Code;
  begin
    if width <= 0 or else height <= 0 then
      raise Program_Error with
        "Guiyom.Display: create_renderer requires positive dimensions.";
    end if;

    if res.renderer_factory = null then
      raise Program_Error with
        "Guiyom.Display: renderer factory is not bound.";
    elsif res.renderer /= null then
      raise Program_Error with
        "Guiyom.Display: create_renderer requires no existing renderer.";
    end if;

    reserve_renderer_target (res, width, height);

    status := Guiyom.Renderer_Factory.create_renderer
      (res.renderer_factory.all, width, height, renderer);

    -- Once a factory returns a concrete renderer, keep its exact ownership in
    -- the Window resource before any validation or cleanup can fail.  The
    -- configuration gate remains the separate publication authority.
    if renderer /= null then
      res.renderer := renderer;
      renderer     := null;
    end if;

    if status /= Clair.Status.OK then
      if res.renderer /= null then
        res.configuration_gate.invalidate_target_generation;
        destroy_renderer_storage (res);
      else
        Guiyom.Raster_Allocation.release (res.renderer_raster_reservation);
      end if;

      if status = Clair.Status.OUT_OF_MEMORY then
        raise Storage_Error with
          "Guiyom.Display: renderer target allocation failed.";
      end if;

      raise Program_Error with
        "Guiyom.Display: renderer factory creation failed.";
    end if;

    if res.renderer = null then
      Guiyom.Raster_Allocation.release (res.renderer_raster_reservation);
      raise Program_Error with
        "Guiyom.Display: renderer creation returned null.";
    end if;

    declare
      target_generation : constant Guiyom.Renderer.Render_Target_Generation :=
        res.renderer.current_target_generation;
    begin
      if target_generation =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
      then
        raise Program_Error with
          "Guiyom.Display: renderer factory returned an unqualified target";
      end if;

      res.configuration_gate.publish_target_generation (target_generation);
    exception
      when others =>
        res.configuration_gate.invalidate_target_generation;
        destroy_renderer_storage (res);
        raise;
    end;
  end create_renderer;

  procedure set_native_size
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    res.native_width  := width;
    res.native_height := height;
  end set_native_size;

  procedure clear_native_resource (lease : Guiyom.Display.Resource_Lease)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    destroy_bound_renderer (res);
    res.native_handle  := System.NULL_ADDRESS;
    res.possible_native_transient_parent := System.NULL_ADDRESS;
    res.device_context := System.NULL_ADDRESS;
    res.native_width   := 0;
    res.native_height  := 0;
    res.has_surface_observation := False;
    res.last_surface_observation := (others => <>);
    res.rejected_show_revision := 0;
    res.has_pending_resize := False;
    -- Sequence watermark remains with the generated pool slot. These cached
    -- native-incarnation values retire under the existing EBRA/lease boundary.
    -- Application watermarks belong to the native incarnation, not retained LCBS.
    res.last_position_control_revision := 0;
    res.position_ready := True;
    res.position_kind := Guiyom.Window_Control.Logical_Position;
  end clear_native_resource;

  procedure free_renderer (lease : Guiyom.Display.Resource_Lease)
  is
    res : constant Window_Resource_Access := leased_resource (lease);
  begin
    destroy_bound_renderer (res);
  end free_renderer;

  procedure resize_renderer_if_needed
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer;
     ready  : out Boolean)
  is
    res  : constant Window_Resource_Access := leased_resource (lease);
    rend : constant Guiyom.Renderer.Renderer_Access := res.renderer;
  begin
    ready := False;
    if width <= 0 or else height <= 0 then
      raise Program_Error with
        "Guiyom.Display: renderer target requires positive dimensions";
    end if;

    if rend = null then
      create_renderer (lease, width, height);
      ready := True;
      return;
    end if;

    if res.configuration_gate.target_generation =
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
    then
      if not try_destroy_invalid_renderer (res) then
        return;
      end if;

      create_renderer (lease, width, height);
      ready := True;
      return;
    end if;

    reserve_renderer_growth (res, width, height);

    begin
      rend.resize_target_if_needed (width, height);
      res.configuration_gate.publish_target_generation
        (rend.current_target_generation);
      ready := True;
    exception
      when others =>
        -- A failed or partially applied resize cannot leave the previous
        -- target admissible for future presentation.  Already-admitted frames
        -- retain their per-frame guard and may finish normally.
        res.configuration_gate.invalidate_target_generation;
        raise;
    end;
  end resize_renderer_if_needed;

  procedure draw_renderer_batch
    (lease             : Guiyom.Display.Resource_Lease;
     batch             : Guiyom.Render_Commands.Batch;
     idx               : Guiyom.Frame_Index;
     target_generation : out Guiyom.Renderer.Render_Target_Generation)
  is
    res  : constant Window_Resource_Access := leased_resource (lease);
    rend : constant Guiyom.Renderer.Renderer_Access := res.renderer;
  begin
    target_generation := Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    if rend = null then
      raise Program_Error with
        "Guiyom.Display: renderer batch has no target owner";
    end if;

    Guiyom.Renderer.draw_batch (rend.all, batch, idx);
    target_generation := rend.frame_target_generation (idx);
    if target_generation =
         Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
    then
      raise Program_Error with
        "Guiyom.Display: renderer did not publish frame target provenance";
    end if;

    res.configuration_gate.publish_target_generation (target_generation);
    reconcile_renderer_reservation (res);
  end draw_renderer_batch;

  function snapshot_resource
    (self     : Guiyom.Display.Context'class;
     handle   : Guiyom.Window_Handle;
     snapshot : out Guiyom.Display.Resource_Snapshot) return Boolean
  is
    use Interfaces;
    val            : constant Unsigned_64 := Unsigned_64(handle);
    idx            : constant Slot_Index
                   := Slot_Index(val and 16#FFFF_FFFF#);
    expected_state : constant Unsigned_64
                   := (val and 16#FFFF_FFFF_0000_0000#) or 1;
    res            : Window_Resource_Access;
    mtx            : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    snapshot := (others => <>);

    if idx < 1 or else idx > Guiyom.MAX_WINDOW_HANDLES then
      return False;
    end if;

    mtx.lock;
    begin
      if self.pool(idx).generation_exhausted or else
         Unsigned_64(self.pool(idx).state) /= expected_state
      then
        mtx.unlock;
        return False;
      end if;

      res := self.pool(idx).res;
      if res = null then
        mtx.unlock;
        return False;
      end if;

      snapshot :=
        (handle         => handle,
         owner_identity => res.owner_identity,
         native_handle  => res.native_handle,
         device_context => res.device_context,
         native_width   => res.native_width,
         native_height  => res.native_height,
         size_control_revision =>
           res.last_size_control_revision);
    exception
      when others =>
        mtx.unlock;
        raise;
    end;
    mtx.unlock;

    return True;
  end snapshot_resource;

  procedure notify_deferred_pressure (self : in out Guiyom.Display.Context) is
    is_new : Boolean;
    status : Clair.Status.Code;
  begin
    if self.deferred_resources.count >= Guiyom.GC_THRESHOLD and then
       not self.circuit_breaker_tripped
    then
      -- Durable causal state precedes all fallible secondary operations.
      self.circuit_breaker_tripped := True;
      Guiyom.Display.record_terminal_failure
        (Guiyom.Display.Context'class(self), 2, is_new);
      Guiyom.Display.Context'class(self).sever_connection;
      if is_new then
        status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
        if status /= Clair.Status.OK then
          Clair.Log.error
            ("Guiyom.Display.Resource_Pool: terminal failure notification signal failed");
        end if;
      end if;
      Clair.Log.error
        ("Display Fatal: Circuit Breaker Tripped! GC_THRESHOLD exceeded.");
    end if;
  end notify_deferred_pressure;

  function has_deferred_resources (self : Guiyom.Display.Context'class)
  return Boolean is
  begin
    return self.deferred_resources.count > 0;
  end has_deferred_resources;

  procedure cleanup_deferred_resources (self : in out Guiyom.Display.Context)
  is
    procedure free_res is new Ada.Unchecked_Deallocation
      (Window_Resource, Window_Resource_Access);
    new_count : Natural := 0;
  begin
    if not Guiyom.Display.Resource_Pool.has_deferred_resources (self) then
      return;
    end if;

    for i in 1 .. self.deferred_resources.count loop
      declare
        item : constant Window_Resource_Access :=
          self.deferred_resources.items(i);
      begin
        if item /= null then
          if item.ref_count = 0 then
            destroy_bound_renderer (item);
            detach_transient_dependents (self, item.native_handle);
            Guiyom.Display.Context'class(self).destroy_native_window
              (item.native_handle, item.device_context);
            -- Clear the authoritative owner when reclamation succeeds.
            free_res (self.deferred_resources.items(i));
          end if;
        end if;
      end;
    end loop;
    -- Compact only after the fallible destruction pass, so a later failure
    -- cannot leave aliases to completed or moved resources.
    for i in 1 .. self.deferred_resources.count loop
      if self.deferred_resources.items(i) /= null then
        new_count := new_count + 1;
        if new_count /= i then
          self.deferred_resources.items(new_count) :=
            self.deferred_resources.items(i);
          self.deferred_resources.items(i) := null;
        end if;
      end if;
    end loop;
    self.deferred_resources.count := new_count;

    if self.circuit_breaker_tripped and then
       self.deferred_resources.count < Guiyom.GC_THRESHOLD
    then
      self.circuit_breaker_tripped := False;
      Clair.Log.info ("Display: Circuit Breaker reset. Allocation restored.");
    end if;
  end cleanup_deferred_resources;

  procedure purge_deferred_resources (self : in out Guiyom.Display.Context'class)
  is
    procedure free_res is new Ada.Unchecked_Deallocation
      (Window_Resource, Window_Resource_Access);
  begin
    if not Guiyom.Display.Resource_Pool.has_deferred_resources (self) then
      return;
    end if;

    for i in 1 .. self.deferred_resources.count loop
      declare
        item : constant Window_Resource_Access :=
          self.deferred_resources.items(i);
      begin
        if item /= null then
          if item.ref_count > 0 then
            Clair.Log.warning
              ("Display: Resource forcefully purged at teardown. " &
               "Possible runtime reference leak.");
          end if;
          destroy_bound_renderer (item);
          detach_transient_dependents (self, item.native_handle);
          self.destroy_native_window
            (item.native_handle, item.device_context);
          free_res (self.deferred_resources.items(i));
        end if;
      end;
    end loop;
    self.deferred_resources.count := 0;

    if self.circuit_breaker_tripped then
      self.circuit_breaker_tripped := False;
    end if;
  end purge_deferred_resources;

  procedure prepare_transient_for
    (self : in out Guiyom.Display.Context'class;
     handle, transient_for : Guiyom.Window_Handle)
  is
    target, parent : Guiyom.Display.Resource_Lease;
    target_held, parent_held : Boolean := False;
    installed : System.Address := System.NULL_ADDRESS;

    procedure drain is
      first : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
    begin
      if parent_held then
        parent_held := False;
        begin
          Guiyom.Display.Resource_Pool.release (parent);
        exception
          when failure : others =>
            Ada.Exceptions.Save_Occurrence (first, failure);
            failed := True;
        end;
      end if;
      if target_held then
        target_held := False;
        begin
          Guiyom.Display.Resource_Pool.release (target);
        exception
          when failure : others =>
            if not failed then
              Ada.Exceptions.Save_Occurrence (first, failure);
              failed := True;
            end if;
        end;
      end if;
      if failed then Ada.Exceptions.Reraise_Occurrence (first); end if;
    end drain;
  begin
    if transient_for /= Guiyom.NULL_WINDOW_HANDLE and then
       not self.get_native_window_capabilities.transient_relationship
    then
      raise Program_Error with "Unsupported transient relationship after admission";
    end if;
    acquire_resource_lease (self, handle, target);
    target_held := is_valid (target);
    if not target_held then return; end if;
    if transient_for /= Guiyom.NULL_WINDOW_HANDLE then
      acquire_resource_lease (self, transient_for, parent);
      parent_held := is_valid (parent);
      if parent_held then
        installed := native_handle (parent);
        if installed = System.NULL_ADDRESS then
          raise Program_Error with "Transient target has not been realized";
        end if;
      end if;
    end if;
    -- An exact retired target resolves to no native relationship. It never
    -- resolves by slot alone to a replacement generation.
    -- An attempted native install may take effect before reporting failure.
    -- This conservative teardown barrier is not a success/revision receipt.
    if installed /= System.NULL_ADDRESS then
      self.pool_mutex.lock;
      target.res.possible_native_transient_parent := installed;
      self.pool_mutex.unlock;
    end if;
    self.apply_native_transient_for (target, parent);
    self.pool_mutex.lock;
    target.res.possible_native_transient_parent := installed;
    self.pool_mutex.unlock;
    drain;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin drain;
        exception when others =>
          Clair.Log.error ("Display transient lease cleanup failed");
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end prepare_transient_for;

  procedure update_transient_dependents
    (self : in out Guiyom.Display.Context'class; native_parent : System.Address;
     desired_parent : Guiyom.Display.Resource_Lease)
  is
    target : Guiyom.Display.Resource_Lease;
    held : Boolean := False;
    candidate : Window_Resource_Access;

    procedure consider (resource : Window_Resource_Access) is
      previous : Reference_Count;
      pragma Unreferenced (previous);
    begin
      if candidate = null and then resource /= null and then
         resource.native_handle /= System.NULL_ADDRESS and then
         resource.native_handle /= native_parent and then
         resource.possible_native_transient_parent = native_parent
      then
        if resource.ref_count = Reference_Count'Last then
          raise Constraint_Error with "Transient resource lease count exhausted";
        end if;
        previous := Atomic_Ref_Ops.atomic_fetch_and_add (resource.ref_count, 1);
        candidate := resource;
      end if;
    end consider;
  begin
    if native_parent = System.NULL_ADDRESS then return; end if;
    -- EBRA serializes this native teardown pass. Lease release does not
    -- compact either collection, so one forward cursor covers active/deferred
    -- resources without retaining pointers across a native call.
    for cursor in 1 .. 2 * Guiyom.MAX_WINDOW_HANDLES loop
      candidate := null;
      self.pool_mutex.lock;
      begin
        if cursor <= Guiyom.MAX_WINDOW_HANDLES then
          consider (self.pool(Slot_Index(cursor)).res);
        elsif cursor - Guiyom.MAX_WINDOW_HANDLES <=
              self.deferred_resources.count
        then
          consider (self.deferred_resources.items
            (cursor - Guiyom.MAX_WINDOW_HANDLES));
        end if;
      exception
        when others => self.pool_mutex.unlock; raise;
      end;
      self.pool_mutex.unlock;
      if candidate /= null then
      target.res := candidate;
      target.active := True;
      held := True;
      self.apply_native_transient_for (target, desired_parent);
      self.pool_mutex.lock;
      target.res.possible_native_transient_parent :=
        (if is_valid(desired_parent) then native_parent else System.NULL_ADDRESS);
      self.pool_mutex.unlock;
      held := False;
      Guiyom.Display.Resource_Pool.release (target);
      end if;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if held then
          held := False;
          begin Guiyom.Display.Resource_Pool.release (target);
          exception when others =>
            Clair.Log.error ("Display transient dependent cleanup failed");
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end update_transient_dependents;

  procedure detach_transient_dependents
    (self : in out Guiyom.Display.Context'class; native_parent : System.Address)
  is
    empty_parent : Guiyom.Display.Resource_Lease;
  begin
    update_transient_dependents(self, native_parent, empty_parent);
  end detach_transient_dependents;

  procedure restore_transient_dependents
    (self : in out Guiyom.Display.Context'class;
     parent : Guiyom.Display.Resource_Lease)
  is
  begin
    if not is_valid(parent) then
      raise Program_Error with "Transient restoration requires a retained parent";
    end if;
    update_transient_dependents(self, native_handle(parent), parent);
  end restore_transient_dependents;

  function get_owner_identity
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Guiyom.Window_Identity
  is
    resource : constant Window_Resource_Access :=
      acquire_resource_access (self, handle);
    owner : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    dummy : Reference_Count;
  begin
    if resource /= null then
      owner := resource.owner_identity;
      dummy := Atomic_Ref_Ops.atomic_fetch_and_subtract (resource.ref_count, 1);
      if dummy = 0 then
        raise Program_Error with
          "Guiyom.Display: owner lookup release without acquire";
      end if;
    end if;
    return owner;
  end get_owner_identity;

  function get_native_width
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Integer
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if snapshot_resource (self, handle, snapshot) then
      return snapshot.native_width;
    end if;
    return 0;
  end get_native_width;

  function get_native_height
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Integer
  is
    snapshot : Guiyom.Display.Resource_Snapshot;
  begin
    if snapshot_resource (self, handle, snapshot) then
      return snapshot.native_height;
    end if;

    return 0;
  end get_native_height;

  procedure set_native_size
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     width  : Integer;
     height : Integer)
  is
    use Interfaces;
    val            : constant Unsigned_64 := Unsigned_64(handle);
    idx            : constant Slot_Index
                   := Slot_Index(val and 16#FFFF_FFFF#);
    expected_state : constant Unsigned_64
                   := (val and 16#FFFF_FFFF_0000_0000#) or 1;
    res            : Window_Resource_Access;
    mtx            : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    if idx < 1 or else idx > Guiyom.MAX_WINDOW_HANDLES then
      return;
    end if;

    mtx.lock;
    begin
      if Unsigned_64(self.pool(idx).state) /= expected_state then
        mtx.unlock;
        return;
      end if;

      res := self.pool(idx).res;
      if res = null then
        mtx.unlock;
        return;
      end if;

      res.native_width  := width;
      res.native_height := height;
    exception
      when others =>
        mtx.unlock;
        raise;
    end;
    mtx.unlock;
  end set_native_size;

  procedure issue_surface_observation
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     display_scale : Guiyom.Rational_Scale;
     sequence : out
       Guiyom.Protocol.Window_Control.Surface_Observation_Sequence)
  is
    use Interfaces;
    raw            : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot       : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation     : constant Unsigned_32 :=
      Unsigned_32(Shift_Right (raw, 32));
    expected_state : constant Unsigned_64 :=
      (raw and 16#FFFF_FFFF_0000_0000#) or 1;
    mtx : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    sequence :=
      Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
    Guiyom.validate (display_scale);

    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      return;
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
    begin
      mtx.lock;
      begin
        if self.pool(idx).generation_exhausted or else
           Unsigned_64(self.pool(idx).state) /= expected_state or else
           self.pool(idx).res = null
        then
          mtx.unlock;
          return;
        end if;

        if self.pool(idx).last_surface_observation_sequence =
           Guiyom.Protocol.Window_Control.Surface_Observation_Sequence'last
        then
          raise Program_Error with
            "Guiyom.Display: Surface observation sequence exhausted";
        end if;

        self.pool(idx).last_surface_observation_sequence :=
          self.pool(idx).last_surface_observation_sequence + 1;
        self.pool(idx).last_surface_observation_scale := display_scale;
        self.pool(idx).has_surface_observation_scale := True;
        sequence := self.pool(idx).last_surface_observation_sequence;
      exception
        when others =>
          mtx.unlock;
          raise;
      end;
      mtx.unlock;
    end;
  end issue_surface_observation;

  function capture_surface_observation_scale
    (self          : Guiyom.Display.Context'class;
     handle        : Guiyom.Window_Handle;
     display_scale : out Guiyom.Rational_Scale) return Boolean
  is
    use Interfaces;
    raw            : constant Unsigned_64 := Unsigned_64(handle);
    raw_slot       : constant Unsigned_64 := raw and 16#FFFF_FFFF#;
    generation     : constant Unsigned_32 :=
      Unsigned_32(Shift_Right (raw, 32));
    expected_state : constant Unsigned_64 :=
      (raw and 16#FFFF_FFFF_0000_0000#) or 1;
    result : Boolean := False;
    mtx : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    display_scale := Guiyom.UNIT_SCALE;

    if raw_slot = 0 or else
       raw_slot > Unsigned_64(Guiyom.MAX_WINDOW_HANDLES) or else
       generation = 0
    then
      return False;
    end if;

    declare
      idx : constant Slot_Index := Slot_Index(raw_slot);
    begin
      mtx.lock;
      begin
        if not self.pool(idx).generation_exhausted and then
           Unsigned_64(self.pool(idx).state) = expected_state and then
           self.pool(idx).res /= null and then
           self.pool(idx).has_surface_observation_scale
        then
          display_scale := self.pool(idx).last_surface_observation_scale;
          result        := True;
        end if;
      exception
        when others =>
          mtx.unlock;
          raise;
      end;
      mtx.unlock;
    end;

    return result;
  end capture_surface_observation_scale;

  procedure qualify_surface_observation
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     observation : in out Guiyom.Window_Surface_Observation)
  is
    lease : Resource_Lease;
  begin
    self.acquire_resource_lease (handle, lease);
    if not is_valid (lease) then return; end if;
    begin
      self.pool_mutex.lock;
      begin
        if observation.sequence /= 0 and then
           observation.sequence =
             self.pool(lease.res.res_index).last_surface_observation_sequence
        then
          observation.source_generation := self.anchor_source_generation;
          observation.rejected_show_revision :=
            Interfaces.Unsigned_64(lease.res.rejected_show_revision);
          lease.res.last_surface_observation := observation;
          lease.res.has_surface_observation := True;
        else
          raise Program_Error with "Display: stale observation qualification";
        end if;
      exception when others => self.pool_mutex.unlock; raise; end;
      self.pool_mutex.unlock;
    exception when others => Guiyom.Display.release (lease); raise; end;
    Guiyom.Display.release (lease);
  end qualify_surface_observation;

  function content_proof_current
    (self : Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     proof : Guiyom.Window_Control.Content_Readiness) return Boolean
  is
    lease : Resource_Lease;
    result : Boolean := False;
    mtx : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    if not proof.required then return True; end if;
    if not proof.ready or else proof.source_generation = 0 or else
       proof.source_generation /= self.anchor_source_generation
    then return False; end if;
    self.acquire_resource_lease (handle, lease);
    if not is_valid (lease) then return False; end if;
    begin
      mtx.lock;
      begin
        result := Guiyom.Display.native_admission_open(lease) and then
          lease.res.native_handle /= System.Null_Address and then
          lease.res.has_surface_observation and then
          proof.observation_sequence /= 0 and then
          proof.observation_sequence =
            self.pool(lease.res.res_index).last_surface_observation_sequence and then
          proof.configuration_revision /= 0 and then
          proof.configuration_revision =
            self.pool(lease.res.res_index).surface_configuration.revision and then
          self.pool(lease.res.res_index).surface_configuration.presentation_available and then
          self.pool(lease.res.res_index).surface_configuration.physical_render_size.present and then
          self.pool(lease.res.res_index).surface_configuration.physical_render_size.value =
            proof.physical_extent;
      exception when others => mtx.unlock; raise; end;
      mtx.unlock;
    exception when others => Guiyom.Display.release (lease); raise; end;
    Guiyom.Display.release (lease);
    return result;
  end content_proof_current;

  procedure set_content_rejection
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision)
  is
    lease : Resource_Lease;
    pending : Boolean := False;
  begin
    self.acquire_resource_lease (handle, lease);
    if not is_valid (lease) then return; end if;
    begin
      self.pool_mutex.lock;
      begin
        lease.res.rejected_show_revision := revision;
        if revision = 0 then
          -- A successful same-revision reconciliation may later be rejected
          -- again. Clear the cache too, without rewriting already copied events.
          lease.res.last_surface_observation.rejected_show_revision := 0;
        end if;
        if revision /= 0 and then lease.res.has_surface_observation and then
           lease.res.last_surface_observation.rejected_show_revision /=
             Interfaces.Unsigned_64(revision)
         then
          declare
            slot : Resource_Slot renames self.pool(lease.res.res_index);
            observation : Guiyom.Window_Surface_Observation :=
              lease.res.last_surface_observation;
          begin
            if slot.last_surface_observation_sequence =
               Guiyom.Window_Control.Surface_Observation_Sequence'Last
            then
              raise Program_Error with "Display: rejection observation exhausted";
            end if;
            slot.last_surface_observation_sequence :=
              slot.last_surface_observation_sequence + 1;
            observation.sequence := slot.last_surface_observation_sequence;
            observation.source_generation := self.anchor_source_generation;
            observation.rejected_show_revision := Interfaces.Unsigned_64(revision);
            lease.res.last_surface_observation := observation;
            lease.res.pending_resize :=
              (kind => Guiyom.Events.Window_Resize,
               source => Guiyom.Events.Native_Input,
               window_id => handle, resize => (observation => observation),
               others => <>);
            lease.res.has_pending_resize := True;
            self.pending_window_event_delivery := True;
            pending := True;
          end;
        end if;
      exception when others => self.pool_mutex.unlock; raise; end;
      self.pool_mutex.unlock;
    exception when others => Guiyom.Display.release (lease); raise; end;
    Guiyom.Display.release (lease);
    if pending then rearm_deferred_event_delivery (self); end if;
  end set_content_rejection;

  procedure defer_window_event
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     ev     : Guiyom.Events.Event)
  is
    use Interfaces;
    val            : constant Unsigned_64 := Unsigned_64(handle);
    idx            : constant Slot_Index
                   := Slot_Index(val and 16#FFFF_FFFF#);
    expected_state : constant Unsigned_64
                   := (val and 16#FFFF_FFFF_0000_0000#) or 1;
    res            : Window_Resource_Access;
    mtx            : Mutex renames self'unrestricted_access.pool_mutex;
  begin
    if ev.window_id /= handle or else
       ev.kind not in Guiyom.Events.Window_Resize |
                      Guiyom.Events.Window_Redraw_Needed
    then
      raise Program_Error with "Display: invalid deferred Window event";
    end if;
    if idx < 1 or else idx > Guiyom.MAX_WINDOW_HANDLES then
      return;
    end if;

    mtx.lock;
    begin
      if Unsigned_64(self.pool(idx).state) /= expected_state then
        mtx.unlock;
        return;
      end if;

      res := self.pool(idx).res;
      if res = null then
        mtx.unlock;
        return;
      end if;

      if ev.kind = Guiyom.Events.Window_Resize then
        res.pending_resize := ev;
        res.has_pending_resize := True;
        self.pending_window_event_delivery := True;
      elsif ev.kind = Guiyom.Events.Window_Redraw_Needed then
        res.pending_redraw                 := ev;
        res.has_pending_redraw             := True;
        self.pending_window_event_delivery := True;
      end if;
    exception
      when others =>
        mtx.unlock;
        raise;
    end;
    mtx.unlock;
  end defer_window_event;

  procedure rearm_deferred_event_delivery
    (self : in out Guiyom.Display.Context'class)
  is
    should_signal : Boolean;
  begin
    self.pool_mutex.lock;
    begin
      should_signal := self.pending_window_event_delivery;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    if should_signal then
      Guiyom.Display.send_wake_up_signal (self);
    end if;
  end rearm_deferred_event_delivery;

  procedure flush_pending_events (self : in out Guiyom.Display.Context'class)
  is
    type Pending_Event_Item is record
      slot  : Slot_Index;
      event : Guiyom.Events.Event;
    end record;

    type Pending_Event_Array is array (1 .. Guiyom.MAX_EVENTS_PER_CYCLE)
      of Pending_Event_Item;

    pending          : Pending_Event_Array;
    count            : Natural := 0;
    success          : Boolean;
    delivery_blocked : Boolean := False;
    should_rearm     : Boolean := False;

    procedure commit_delivery (item : Pending_Event_Item)
    is
      res : Window_Resource_Access;
    begin
      self.pool_mutex.lock;
      begin
        res := self.pool(item.slot).res;
        if res /= null then
          if item.event.kind = Guiyom.Events.Window_Realized then
            if res.has_pending_realize and then
               res.pending_realize = item.event
            then
              res.has_pending_realize := False;
            end if;
          elsif item.event.kind = Guiyom.Events.Window_Resize then
            if res.has_pending_resize and then
               res.pending_resize = item.event
            then
              res.has_pending_resize := False;
            end if;
          elsif item.event.kind = Guiyom.Events.Window_Redraw_Needed then
            if res.has_pending_redraw and then
               res.pending_redraw = item.event
            then
              res.has_pending_redraw := False;
            end if;
          end if;
        end if;
      exception
        when others =>
          self.pool_mutex.unlock;
          raise;
      end;
      self.pool_mutex.unlock;
    end commit_delivery;
  begin
    self.pool_mutex.lock;
    begin
      -- Lifecycle completion has priority over redraw work so a redraw storm
      -- cannot indefinitely delay realization.  The resource-local slot stays
      -- authoritative until the Session queue has accepted the event.
      for i in self.pool'range loop
        exit when count = pending'last;
        declare
          res : constant Window_Resource_Access := self.pool(i).res;
        begin
          if res /= null and then res.construction_prepared and then
             (res.prepared_closed = null or else Boolean(res.prepared_closed.all))
          then
            res.has_pending_realize := False;
            res.has_pending_resize := False;
            res.has_pending_redraw := False;
          end if;
          if res /= null and then res.has_pending_realize then
            count          := count + 1;
            pending(count) :=
              (slot  => i,
               event => res.pending_realize);
          end if;
        end;
      end loop;

      -- Rotate across resource slots so sustained observations from one
      -- Window cannot starve unrelated resize/redraw obligations.
      for visited in self.pool'range loop
        exit when count = pending'last;
        declare
          slot : constant Slot_Index := self.pending_window_event_cursor;
          res  : constant Window_Resource_Access := self.pool(slot).res;
        begin
          self.pending_window_event_cursor :=
            (if slot = self.pool'last then self.pool'first else slot + 1);
          if res /= null then
            if res.has_pending_resize then
              count := count + 1;
              pending(count) := (slot => slot, event => res.pending_resize);
            end if;
            if count < pending'last and then res.has_pending_redraw then
              count := count + 1;
              pending(count) := (slot => slot, event => res.pending_redraw);
            end if;
          end if;
        end;
      end loop;

      -- The hint is cached only.  Repair it from authoritative owner-local
      -- state before any transfer attempt so a failed enqueue cannot leave
      -- deferred work without a future Session capacity rearm.
      if count > 0 then
        self.pending_window_event_delivery := True;
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    for i in 1 .. count loop
      declare
        status : Clair.Status.Code;
      begin
        if pending(i).event.kind = Guiyom.Events.Window_Realized then
          status := Guiyom.Events.Queue.enqueue_reserved
            (self.channels.event_queue.all, pending(i).event, success);
        else
          status := Guiyom.Events.Queue.enqueue
            (self.channels.event_queue.all, pending(i).event, success);
        end if;

        if status in Clair.Status.INVALID_STATE | Clair.Status.INVALID_ARGUMENT |
                     Clair.Status.INTERNAL_ERROR | Clair.Status.CONTRACT_VIOLATION
        then
          raise Program_Error with
            "Display: deferred event delivery contract failure, status" &
            Clair.Status.Code'image (status);
        elsif status /= Clair.Status.OK then
          -- Queue admission rolled back its item on a hard wake failure.
          -- Keep the exact Resource slot; no capacity edge owns this failure.
          raise Guiyom.Display.External_Failure with
            "Display: deferred event delivery failed, status" &
            Clair.Status.Code'image (status);
        end if;
      end;

      if not success then
        delivery_blocked := True;
        exit;
      end if;

      commit_delivery (pending(i));
    end loop;

    -- A capacity failure leaves every unaccepted event in its authoritative
    -- resource-local slot and keeps the cached hint set.  Session queue
    -- progress will rearm the Display boundary after capacity is available.
    if delivery_blocked then
      return;
    end if;

    -- All selected events were accepted.  Recompute the cached hint from the
    -- authoritative slots before deciding whether another bounded Display
    -- opportunity is required.  Keeping the hint set throughout the transfer
    -- prevents a concurrent Session capacity notification from being lost.
    self.pool_mutex.lock;
    begin
      self.pending_window_event_delivery := False;
      for i in self.pool'range loop
        declare
          res : constant Window_Resource_Access := self.pool(i).res;
        begin
          if res /= null and then
             (res.has_pending_realize or else res.has_pending_resize or else
              res.has_pending_redraw)
          then
            self.pending_window_event_delivery := True;
            exit;
          end if;
        end;
      end loop;
      should_rearm := self.pending_window_event_delivery;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    if should_rearm then
      Guiyom.Display.send_wake_up_signal (self);
    end if;
  end flush_pending_events;

  procedure finalize_pool (self : in out Guiyom.Display.Context'class)
  is
    procedure free_res is new Ada.Unchecked_Deallocation
      (Window_Resource, Window_Resource_Access);
    use Interfaces;
  begin
    -- Releases resources remaining in deferred storage first.
    Guiyom.Display.Resource_Pool.purge_deferred_resources (self);

    -- Releases resource objects still attached to pool slots.
    for i in self.pool'range loop
      if self.pool(i).res /= null then
        destroy_bound_renderer (self.pool(i).res);

        detach_transient_dependents (self, self.pool(i).res.native_handle);
        self.destroy_native_window
          (self.pool(i).res.native_handle,
           self.pool(i).res.device_context);

        free_res (self.pool(i).res);
        self.pool(i).res := null;

        -- Clears the active bit while preserving the generation value.
        self.pool(i).state := Atomic_State
          (Unsigned_64(self.pool(i).state) and (not Unsigned_64(1)));
      end if;
    end loop;

    self.raster_budget        := null;
    self.raster_budget_waiter := null;
    self.raster_budget_bound  := False;
  end finalize_pool;


  function current_creation_resource
    (self : Guiyom.Display.Context'class; handle : Guiyom.Window_Handle)
    return Window_Resource_Access
  is
    raw : constant Interfaces.Unsigned_64 := Interfaces.Unsigned_64(handle);
    slot : constant Interfaces.Unsigned_64 := raw and 16#FFFF_FFFF#;
    expected : constant Interfaces.Unsigned_64 :=
      (raw and 16#FFFF_FFFF_0000_0000#) or 1;
  begin
    -- Caller holds pool_mutex. No pointer escapes this authority without lease.
    if slot = 0 or else slot > Interfaces.Unsigned_64(Guiyom.MAX_WINDOW_HANDLES)
      or else Interfaces.Unsigned_64(self.pool(Slot_Index(slot)).state) /= expected
    then return null; end if;
    return self.pool(Slot_Index(slot)).res;
  end current_creation_resource;

  function creation_handle (lease : Resource_Lease) return Guiyom.Window_Handle is
  begin
    return Guiyom.Window_Handle
      (Interfaces.Shift_Left(Interfaces.Unsigned_64(lease.res.generation), 32)
       or Interfaces.Unsigned_64(lease.res.res_index));
  end creation_handle;

  procedure begin_creation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease;
     role : Guiyom.Window_Creation_Role;
     attempt : out Native_Creation_Attempt; start : out Boolean)
  is
    res : constant Window_Resource_Access := leased_resource(lease);
    handle : constant Guiyom.Window_Handle := creation_handle(lease);
  begin
    attempt := (others => <>);
    start := False;
    self.pool_mutex.lock;
    begin
      if current_creation_resource(self, handle) = res and then
         Guiyom.Display.native_admission_open(lease)
      then
        if res.creation_role_recorded and then res.creation_role /= role then
          raise Program_Error with "Display: native creation role changed";
        end if;
        if res.creation_disposition = Creation_Executing then
          raise Program_Error with "Display: reentrant native creation attempt";
        elsif res.creation_disposition = Creation_Not_Attempted then
          if self.creation_attempt_issuer = Interfaces.Unsigned_64'Last then
            raise Program_Error with "Display: native creation attempt exhausted";
          end if;
          self.creation_attempt_issuer := self.creation_attempt_issuer + 1;
          res.creation_attempt := self.creation_attempt_issuer;
          res.creation_role := role;
          res.creation_role_recorded := True;
          res.creation_disposition := Creation_Executing;
          start := True;
        end if;
        attempt := (source_generation => self.anchor_source_generation,
                    handle => handle, serial => res.creation_attempt);
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
  end begin_creation;

  procedure finish_creation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease;
     attempt : Native_Creation_Attempt; outcome : in out Native_Creation_Outcome)
  is
    res : constant Window_Resource_Access := leased_resource(lease);
  begin
    self.pool_mutex.lock;
    begin
      if attempt.serial = 0 or else
         attempt.source_generation /= self.anchor_source_generation or else
         current_creation_resource(self, attempt.handle) /= res or else
         res.creation_attempt /= attempt.serial
      then
        outcome := Creation_Stale;
      else
        case outcome is
          when Creation_Complete =>
            if res.creation_disposition /= Creation_Completed then
              raise Program_Error with "Display: native completion was not committed";
            end if;
          when Creation_Accepted_Pending =>
            if res.creation_disposition = Creation_Executing then
              res.creation_disposition := Creation_Pending;
            elsif res.creation_disposition = Creation_Completed then
              outcome := Creation_Complete;
            else
              raise Program_Error with "Display: contradictory pending creation";
            end if;
          when Creation_Stale | Creation_Unsupported =>
            if res.creation_disposition /= Creation_Executing then
              raise Program_Error with "Display: contradictory creation refusal";
            end if;
            res.creation_disposition :=
              (if outcome = Creation_Stale then Creation_Refused_Stale
               else Creation_Refused_Unsupported);
            res.creation_reconciliation_pending := False;
        end case;
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
  end finish_creation;

  procedure signal_creation_reconciliation
    (self : in out Guiyom.Display.Context'class)
  is
    status : Clair.Status.Code;
  begin
    -- Unbound test/standalone owners retain the local debt. A live Session
    -- always binds its channels before native backend startup.
    if self.channels /= null then
      status := Guiyom.Events.Queue.signal_if_empty(self.channels.event_queue.all);
      if status in Clair.Status.INVALID_STATE | Clair.Status.INVALID_ARGUMENT |
                   Clair.Status.INTERNAL_ERROR | Clair.Status.CONTRACT_VIOLATION
      then
        raise Program_Error with
          "Display: creation reconciliation wake contract failure, status" &
          Clair.Status.Code'image (status);
      elsif status /= Clair.Status.OK then
        -- Completed ownership, exact event and recovery debt remain committed.
        -- An OS wake failure is not an impossible lifecycle transition.
        raise Guiyom.Display.External_Failure with
          "Display: creation reconciliation wake failed, status" &
          Clair.Status.Code'image (status);
      end if;
    end if;
  end signal_creation_reconciliation;

  function complete_creation
    (self : in out Guiyom.Display.Context'class; attempt : Native_Creation_Attempt)
    return Native_Completion_Result
  is
    res : Window_Resource_Access;
    result : Native_Completion_Result := Completion_Rejected;
    wake : Boolean := False;
  begin
    self.pool_mutex.lock;
    begin
      res := current_creation_resource(self, attempt.handle);
      if attempt.serial /= 0 and then
         attempt.source_generation = self.anchor_source_generation and then
         res /= null and then res.creation_attempt = attempt.serial and then
         (not res.construction_prepared or else
          (res.prepared_closed /= null and then not Boolean(res.prepared_closed.all)))
      then
        case res.creation_disposition is
          when Creation_Completed => result := Completion_Duplicate;
          when Creation_Executing | Creation_Pending =>
            if res.creation_disposition = Creation_Pending then
              wake := not res.creation_reconciliation_pending;
              res.creation_reconciliation_pending := True;
              self.creation_reconciliation_hint := True;
            end if;
            res.pending_realize :=
              (kind => Guiyom.Events.Window_Realized,
               source => Guiyom.Events.Native_Input,
               window_id => attempt.handle,
               realized => (source_generation => attempt.source_generation,
                            attempt => attempt.serial),
               others => <>);
            res.has_pending_realize := True;
            self.pending_window_event_delivery := True;
            res.creation_disposition := Creation_Completed;
            result := Completion_Committed;
          when others => null;
        end case;
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
    -- Caller owns the sole native executor/source lifetime. This is NOT a
    -- cross-thread completion API: normal flush and this flush cannot overlap.
    -- Completion and durable event ownership precede every fallible wake.
    if wake then signal_creation_reconciliation(self); end if;
    if result = Completion_Committed and then self.channels /= null then
      flush_pending_events(self);
    end if;
    return result;
  end complete_creation;

  procedure request_creation_reconciliation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease)
  is
    res : constant Window_Resource_Access := leased_resource(lease);
    wake : Boolean := False;
  begin
    self.pool_mutex.lock;
    begin
      if current_creation_resource(self, creation_handle(lease)) = res and then
         Guiyom.Display.native_admission_open(lease) and then
         res.creation_disposition not in Creation_Refused_Stale |
                                         Creation_Refused_Unsupported
      then
        wake := not res.creation_reconciliation_pending;
        res.creation_reconciliation_pending := True;
        self.creation_reconciliation_hint := True;
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
    if wake then signal_creation_reconciliation(self); end if;
  end request_creation_reconciliation;

  procedure take_creation_reconciliation
    (self : in out Guiyom.Display.Context'class; requested : out Boolean)
  is
  begin
    requested := False;
    self.pool_mutex.lock;
    begin
      if self.creation_reconciliation_hint then
        for slot in self.pool'Range loop
          declare
            res : constant Window_Resource_Access := self.pool(slot).res;
          begin
            if res /= null and then res.creation_reconciliation_pending then
              if (Interfaces.Unsigned_64(self.pool(slot).state) and 1) /= 0 and then
                 (not res.construction_prepared or else
                  (res.prepared_closed /= null and then not Boolean(res.prepared_closed.all))) and then
                 res.creation_disposition not in Creation_Refused_Stale |
                                                 Creation_Refused_Unsupported
              then requested := True; end if;
              res.creation_reconciliation_pending := False;
            end if;
          end;
        end loop;
        self.creation_reconciliation_hint := False;
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
  end take_creation_reconciliation;

  procedure admit_creation_observation
    (self : in out Guiyom.Display.Context'class; event : Guiyom.Events.Event;
     identity : out Guiyom.Window_Identity; admitted : out Boolean)
  is
    res : Window_Resource_Access;
  begin
    identity := Guiyom.NULL_WINDOW_IDENTITY;
    admitted := False;
    if event.kind /= Guiyom.Events.Window_Realized or else
       event.source /= Guiyom.Events.Native_Input then return; end if;
    self.pool_mutex.lock;
    begin
      res := current_creation_resource(self, event.window_id);
      if res /= null and then event.realized.source_generation /= 0 and then
         event.realized.attempt /= 0 and then
         event.realized.source_generation = self.anchor_source_generation and then
         res.creation_attempt = event.realized.attempt and then
         res.creation_disposition = Creation_Completed and then
         (not res.construction_prepared or else
          (res.prepared_closed /= null and then not Boolean(res.prepared_closed.all))) and then
         res.owner_identity /= Guiyom.NULL_WINDOW_IDENTITY
      then
        identity := res.owner_identity;
        admitted := True;
      end if;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
  end admit_creation_observation;

  procedure invalidate_creation_incarnation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease)
  is
    res : constant Window_Resource_Access := leased_resource(lease);
  begin
    self.pool_mutex.lock;
    begin
      if current_creation_resource(self, creation_handle(lease)) /= res or else
         res.creation_disposition /= Creation_Completed or else
         res.prepared_fixed_configuration
      then
        raise Program_Error with "Display: invalid native incarnation retirement";
      end if;
      res.creation_disposition := Creation_Not_Attempted;
      res.creation_reconciliation_pending := False;
      res.has_pending_realize := False;
    exception when others => self.pool_mutex.unlock; raise; end;
    self.pool_mutex.unlock;
  end invalidate_creation_incarnation;

end Guiyom.Display.Resource_Pool;
