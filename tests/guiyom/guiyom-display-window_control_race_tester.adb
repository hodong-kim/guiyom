with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-display-window_control_race_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
with Guiyom.Display.Raster_Budget;

package body Guiyom.Display.Window_Control_Race_Tester is

  use type Interfaces.Unsigned_64;
  use type System.Address;

  procedure ensure_raster_budget_for_test (self : in out Context) is
  begin
    if self.raster_budget_bound then
      return;
    end if;

    Guiyom.Raster_Allocation.activate
      (self.test_raster_budget,
       Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET);
    Guiyom.Display.Raster_Budget.bind
      (self,
       self.test_raster_budget'unchecked_access,
       self.test_raster_waiter'unchecked_access);
  end ensure_raster_budget_for_test;

  function next_operation_sequence (self : in out Context) return Natural is
  begin
    if self.operation_sequence = Natural'last then
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: operation sequence exhausted";
    end if;

    self.operation_sequence := self.operation_sequence + 1;
    return self.operation_sequence;
  end next_operation_sequence;

  procedure startup_backend (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end startup_backend;

  procedure shutdown_backend (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
  end shutdown_backend;

  function get_native_window_capabilities (self : Context)
  return Guiyom.Display.Native_Window_Capabilities is
  begin
    return
      (absolute_position_request => self.absolute_position_supported,
       undecorated_creation      => self.undecorated_creation_supported,
       non_activating_auxiliary_creation =>
         self.non_activating_auxiliary_creation_supported,
       active_focus_request      => self.active_focus_supported,
       transient_relationship    => True,
       others                    => False);
  end get_native_window_capabilities;

  procedure set_active_focus_supported
    (self      : in out Context;
     supported : Boolean) is
  begin
    self.active_focus_supported := supported;
  end set_active_focus_supported;

  procedure set_absolute_position_supported
    (self      : in out Context;
     supported : Boolean) is
  begin
    self.absolute_position_supported := supported;
  end set_absolute_position_supported;

  procedure set_undecorated_creation_supported
    (self      : in out Context;
     supported : Boolean) is
  begin
    self.undecorated_creation_supported := supported;
  end set_undecorated_creation_supported;

  procedure set_non_activating_auxiliary_creation_supported
    (self      : in out Context;
     supported : Boolean) is
  begin
    self.non_activating_auxiliary_creation_supported := supported;
  end set_non_activating_auxiliary_creation_supported;

  function created_window_count (self : Context) return Natural is
    (self.create_count);

  function last_creation_policy (self : Context)
  return Guiyom.Window_Creation_Policy is (self.last_creation_policy_value);

  function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    handle : constant Guiyom.Window_Handle := attempt.handle;
    pragma unreferenced (initial_client_size, title);
  begin
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Window_Control_Race_Tester: unsupported creation policy";
    end if;
    self.create_count               := self.create_count + 1;
    self.last_creation_policy_value := policy;
    case self.creation_mode_value is
      when Defer_Completion => return Creation_Accepted_Pending;
      when Refuse_Stale => return Creation_Stale;
      when Refuse_Unsupported => return Creation_Unsupported;
      when others => null;
    end case;
    if self.realize_creations then
      declare
        lease : Guiyom.Display.Resource_Lease;
      begin
        self.acquire_resource_lease(handle, lease);
        Guiyom.Display.set_native_handle
          (lease, System'to_address(16#5000# + self.create_count));
        Guiyom.Display.release(lease);
      end;
    end if;
    if Guiyom.Display.complete_window_creation(self, attempt) /=
       Guiyom.Display.Completion_Committed
    then raise Program_Error with "test native completion refused"; end if;
    case self.creation_mode_value is
      when Complete_Then_Pending => return Creation_Accepted_Pending;
      when Complete_Then_Raise =>
        raise Constraint_Error with "injected post-completion failure";
      when Complete_Then_Contradict => return Creation_Unsupported;
      when others => return Guiyom.Display.Creation_Complete;
    end case;
  end create_window;

  procedure apply_native_transient_for
    (self : in out Context; target, transient_for : Guiyom.Display.Resource_Lease)
  is
    pragma Unreferenced (target);
  begin
    if Guiyom.Display.is_valid(transient_for) then
      self.transient_installs := self.transient_installs + 1;
      if self.fail_transient_install_once then
        self.fail_transient_install_once := False;
        raise Program_Error with "Injected native install after side effect";
      end if;
    else
      self.transient_clears := self.transient_clears + 1;
      if self.fail_transient_clear_once then
        self.fail_transient_clear_once := False;
        raise Program_Error with "Injected native relationship clear failure";
      end if;
    end if;
  end apply_native_transient_for;

  procedure fail_next_transient_install (self : in out Context) is
  begin self.fail_transient_install_once := True; end fail_next_transient_install;
  procedure fail_next_transient_clear (self : in out Context) is
  begin self.fail_transient_clear_once := True; end fail_next_transient_clear;
  function transient_clear_count (self : Context) return Natural is
    (self.transient_clears);
  function transient_install_count (self : Context) return Natural is
    (self.transient_installs);
  procedure realize_created_windows (self : in out Context) is
  begin self.realize_creations := True; end realize_created_windows;
  function creations_at_last_show (self : Context) return Natural is
    (self.create_count_at_show);

  function possible_transient_parent
    (self : in out Context; handle : Guiyom.Window_Handle) return System.Address
  is
    lease : Guiyom.Display.Resource_Lease;
    value : System.Address := System.NULL_ADDRESS;
  begin
    self.acquire_resource_lease(handle, lease);
    if Guiyom.Display.is_valid(lease) then
      self.pool_mutex.lock;
      value := lease.res.possible_native_transient_parent;
      self.pool_mutex.unlock;
      Guiyom.Display.release(lease);
    end if;
    return value;
  end possible_transient_parent;

  procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                          := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0) is
    pragma unreferenced (input_revision);
  begin
    if self.realize_creations then self.prepare_transient_for(handle, parent_handle); end if;
    self.create_count_at_show := self.create_count;
    self.show_count           := self.show_count + 1;
    self.last_show_sequence   := next_operation_sequence (self);
    self.last_handle          := handle;
    self.last_modal           := is_modal;
    self.last_parent_handle   := parent_handle;
    self.last_activation_mode := activation_mode;
  end show_window;

  procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    pragma unreferenced (handle);
  begin
    self.hide_count := self.hide_count + 1;
  end hide_window;

  procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    pragma unreferenced (handle);
  begin
    self.move_count  := self.move_count + 1;
    self.last_move_x := x;
    self.last_move_y := y;

    if self.fail_move_once then
      self.fail_move_once := False;
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: injected move failure";
    end if;
  end move_window;

  procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
  begin
    self.restack_count         := self.restack_count + 1;
    self.last_restack_sequence := next_operation_sequence (self);
    self.last_restack_handle   := handle;

    if self.fail_restack_once then
      self.fail_restack_once := False;
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: injected restack failure";
    end if;
  end restack_window;

  procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (timestamp);
  begin
    self.focus_count         := self.focus_count + 1;
    self.last_focus_sequence := next_operation_sequence (self);
    self.last_focus_handle   := handle;

    if self.fail_focus_once then
      self.fail_focus_once := False;
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: injected focus failure";
    end if;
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

  procedure sever_connection (self : in out Context)
  is
    pragma unreferenced (self);
  begin
    null;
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

  procedure prepare_resource
    (self          : in out Context;
     handle        : out Guiyom.Window_Handle;
     native_handle : System.Address := System'to_address (16#1000#);
     device_context : System.Address := System'to_address (16#2000#);
     width         : Integer := 640;
     height        : Integer := 480)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    ensure_raster_budget_for_test (self);
    handle := self.allocate_handle (Guiyom.Window_Identity(1));
    self.acquire_resource_lease (handle, lease);

    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: allocation failed";
    end if;

    Guiyom.Display.set_native_handle (lease, native_handle);
    Guiyom.Display.set_device_context (lease, device_context);
    Guiyom.Display.set_native_size (lease, width, height);
    if native_handle /= System.Null_Address then
      Guiyom.Display.Resource_Pool.Tester.prepare_completed_incarnation_for_test
        (self, lease);
    end if;
    Guiyom.Display.release (lease);
  end prepare_resource;

  procedure reuse_slot_for_next_resource
    (self            : in out Context;
     previous_handle : Guiyom.Window_Handle)
  is
    value : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(previous_handle);
    index : constant Slot_Index :=
      Slot_Index(value and 16#FFFF_FFFF#);
  begin
    if index < 1 or else index > Guiyom.MAX_WINDOW_HANDLES then
      raise Program_Error with "Invalid handle slot for deterministic reuse";
    end if;

    self.pool_mutex.lock;
    begin
      if self.pool(index).res /= null or else
         (Interfaces.Unsigned_64(self.pool(index).state) and 1) /= 0
      then
        raise Program_Error with
          "Window control tester requires a detached inactive resource slot";
      end if;

      self.next_free := index;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end reuse_slot_for_next_resource;

  function destroyed_native_count (self : Context) return Natural is
  begin
    return self.destroy_count;
  end destroyed_native_count;

  function shown_window_count (self : Context) return Natural is
  begin
    return self.show_count;
  end shown_window_count;

  function moved_window_count (self : Context) return Natural is
  begin
    return self.move_count;
  end moved_window_count;

  function last_move_x (self : Context) return Guiyom.Coord is
  begin
    return self.last_move_x;
  end last_move_x;

  function last_move_y (self : Context) return Guiyom.Coord is
  begin
    return self.last_move_y;
  end last_move_y;

  procedure fail_next_move (self : in out Context) is
  begin
    if self.fail_move_once then
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: move failure already armed";
    end if;
    self.fail_move_once := True;
  end fail_next_move;

  function restacked_window_count (self : Context) return Natural is
  begin
    return self.restack_count;
  end restacked_window_count;

  function focused_window_count (self : Context) return Natural is
  begin
    return self.focus_count;
  end focused_window_count;

  function last_show_handle (self : Context) return Guiyom.Window_Handle is
  begin
    return self.last_handle;
  end last_show_handle;

  function last_restack_handle (self : Context) return Guiyom.Window_Handle is
  begin
    return self.last_restack_handle;
  end last_restack_handle;

  function last_focus_handle (self : Context) return Guiyom.Window_Handle is
  begin
    return self.last_focus_handle;
  end last_focus_handle;

  function last_show_sequence (self : Context) return Natural is
  begin
    return self.last_show_sequence;
  end last_show_sequence;

  function last_restack_sequence (self : Context) return Natural is
  begin
    return self.last_restack_sequence;
  end last_restack_sequence;

  function last_focus_sequence (self : Context) return Natural is
  begin
    return self.last_focus_sequence;
  end last_focus_sequence;

  procedure fail_next_restack (self : in out Context) is
  begin
    if self.fail_restack_once then
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: restack failure already armed";
    end if;

    self.fail_restack_once := True;
  end fail_next_restack;

  procedure fail_next_focus (self : in out Context) is
  begin
    if self.fail_focus_once then
      raise Program_Error with
        "Guiyom.Display.Window_Control_Race_Tester: focus failure already armed";
    end if;

    self.fail_focus_once := True;
  end fail_next_focus;

  function last_show_is_modal (self : Context) return Boolean is
  begin
    return self.last_modal;
  end last_show_is_modal;

  function last_show_parent_handle (self : Context)
  return Guiyom.Window_Handle is
  begin
    return self.last_parent_handle;
  end last_show_parent_handle;

  function last_show_activation_mode (self : Context)
  return Guiyom.Activation_Mode is
  begin
    return self.last_activation_mode;
  end last_show_activation_mode;

  function applied_control_revision
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  return Guiyom.Protocol.Window_Control.Control_Revision
  is
    lease  : Guiyom.Display.Resource_Lease;
    result : Guiyom.Protocol.Window_Control.Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_CONTROL_REVISION;
  begin
    self.acquire_resource_lease (handle, lease);

    if Guiyom.Display.is_valid (lease) then
      result := lease.res.last_control_revision;
      Guiyom.Display.release (lease);
    end if;

    return result;
  end applied_control_revision;

  function applied_position_control_revision
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  return Guiyom.Protocol.Window_Control.Position_Control_Revision
  is
    lease  : Guiyom.Display.Resource_Lease;
    result : Guiyom.Protocol.Window_Control.Position_Control_Revision :=
      Guiyom.Protocol.Window_Control.INITIAL_POSITION_CONTROL_REVISION;
  begin
    self.acquire_resource_lease (handle, lease);

    if Guiyom.Display.is_valid (lease) then
      result := lease.res.last_position_control_revision;
      Guiyom.Display.release (lease);
    end if;

    return result;
  end applied_position_control_revision;

  function total_resource_reference_count (self : in out Context) return Natural
  is
    result : Natural := 0;
  begin
    self.pool_mutex.lock;
    begin
      for index in self.pool'range loop
        if self.pool(index).res /= null then
          result := result + Natural(self.pool(index).res.ref_count);
        end if;
      end loop;

      for index in 1 .. self.deferred_resources.count loop
        if self.deferred_resources.items(index) /= null then
          result := result + Natural
            (self.deferred_resources.items(index).ref_count);
        end if;
      end loop;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;

    return result;
  end total_resource_reference_count;

  function deferred_resources_pending (self : in out Context) return Boolean is
  begin
    return Guiyom.Display.has_deferred_resources
      (Guiyom.Display.Context(self));
  end deferred_resources_pending;

end Guiyom.Display.Window_Control_Race_Tester;
