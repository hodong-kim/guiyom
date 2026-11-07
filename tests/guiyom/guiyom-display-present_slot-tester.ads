-- ============================================================================
-- guiyom-display-present_slot-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with System;
with Guiyom.Raster_Allocation;

package Guiyom.Display.Present_Slot.Tester is

  type Context is new Guiyom.Display.Context with private;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0);

  overriding procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;
  overriding procedure dispatch_events (self : in out Context);
  overriding procedure request_shutdown (self : in out Context);
  overriding procedure sever_connection (self : in out Context);

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  procedure prepare_presentable_resource
    (self   : in out Context;
     handle : out Guiyom.Window_Handle);

  function present_observed_active_resource_reference (self : Context)
  return Boolean;

  function native_present_count (self : Context) return Natural;

  procedure arm_renderer_retry_during_present (self : in out Context);

  function present_observed_deferred_renderer_retry (self : Context)
  return Boolean;

  procedure process_pending_presents_for_test (self : in out Context);

private

  type Context is new Guiyom.Display.Context with record
    test_raster_budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    test_raster_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    present_count      : Natural := 0;
    saw_active_ref     : Boolean := False;
    destroyed_native_count : Natural := 0;
    arm_retry_on_present    : Boolean := False;
    saw_deferred_retry      : Boolean := False;
  end record;

end Guiyom.Display.Present_Slot.Tester;
