-- ============================================================================
-- guiyom-display-present_slot-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Display.Raster_Budget;

package body Guiyom.Display.Present_Slot.Tester is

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
      (self, handle, is_modal, parent_handle, activation_mode);
  begin
    null;
  end show_window;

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
    lease           : Guiyom.Display.Resource_Lease;
    retry_requested : Boolean := False;
    pragma unreferenced (buffer_idx);
  begin
    self.present_count := self.present_count + 1;

    self.acquire_resource_lease (handle, lease);
    if Guiyom.Display.is_valid (lease) then
      self.saw_active_ref := True;
      if self.arm_retry_on_present then
        lease.res.configuration_gate.invalidate_target_generation;
        lease.res.configuration_gate.request_target_retry
          (1, retry_requested);
        self.saw_deferred_retry   := not retry_requested;
        self.arm_retry_on_present := False;
      end if;
      Guiyom.Display.release (lease);
    end if;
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
    self.destroyed_native_count := self.destroyed_native_count + 1;
  end destroy_native_window;

  procedure prepare_presentable_resource
    (self   : in out Context;
     handle : out Guiyom.Window_Handle)
  is
    lease    : Guiyom.Display.Resource_Lease;
    advanced : Boolean := False;
  begin
    ensure_raster_budget_for_test (self);
    handle := self.allocate_handle (Guiyom.Window_Identity(1));
    self.acquire_resource_lease (handle, lease);

    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Present_Slot.Tester: allocation failed";
    end if;

    Guiyom.Display.set_native_handle (lease, System'to_address (16#1000#));
    Guiyom.Display.set_device_context (lease, System'to_address (16#2000#));
    Guiyom.Display.set_native_size (lease, 1, 1);
    Guiyom.Display.Resource_Pool.Tester.prepare_completed_incarnation_for_test
      (self, lease);
    Guiyom.Display.release (lease);

    self.publish_surface_configuration
      (handle,
       (revision               => 1,
        scales                 => (others => Guiyom.UNIT_SCALE),
        logical_client_size    =>
          (present => True, value => (width => 1, height => 1)),
        physical_render_size   =>
          (present => True, value => (width => 1, height => 1)),
        presentation_available => True),
       advanced);
    if not advanced then
      raise Program_Error with
        "Guiyom.Display.Present_Slot.Tester: revision was not published";
    end if;
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (self, handle, 1);
    self.acquire_resource_lease (handle, lease);
    declare
      accepted  : Boolean := False;
      committed : Boolean := False;
    begin
      Guiyom.Display.begin_renderer_frame
        (lease                  => lease,
         buffer_idx             => 0,
         configuration_revision => 1,
         accepted               => accepted);
      if not accepted then
        raise Program_Error with
          "Guiyom.Display.Present_Slot.Tester: frame begin rejected";
      end if;

      Guiyom.Display.commit_renderer_frame
        (lease                  => lease,
         buffer_idx             => 0,
         configuration_revision => 1,
         target_generation      => 1,
         committed              => committed);
      if not committed then
        raise Program_Error with
          "Guiyom.Display.Present_Slot.Tester: frame commit rejected";
      end if;
    end;
    Guiyom.Display.release (lease);
  end prepare_presentable_resource;

  function present_observed_active_resource_reference (self : Context)
  return Boolean is
  begin
    return self.saw_active_ref;
  end present_observed_active_resource_reference;

  function native_present_count (self : Context) return Natural is
  begin
    return self.present_count;
  end native_present_count;

  procedure arm_renderer_retry_during_present (self : in out Context) is
  begin
    self.arm_retry_on_present := True;
    self.saw_deferred_retry   := False;
  end arm_renderer_retry_during_present;

  function present_observed_deferred_renderer_retry (self : Context)
  return Boolean is
  begin
    return self.saw_deferred_retry;
  end present_observed_deferred_renderer_retry;

  procedure process_pending_presents_for_test (self : in out Context) is
  begin
    Guiyom.Display.Present_Slot.process_pending_presents
      (Guiyom.Display.Context'class(self));
  end process_pending_presents_for_test;

end Guiyom.Display.Present_Slot.Tester;
