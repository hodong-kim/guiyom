-- ============================================================================
-- guiyom-display-cocoa.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Ada.Exceptions;
with Clair.IO;
with Clair.Status;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Events;

package Guiyom.Display.Cocoa is

  use type System.Address;

  type Provider_Owner is limited private;

  -- The host serializes create, borrowed-access publication, and destroy for
  -- one Owner.  A borrowed Provider access must not race Owner destruction.

  --! summary: Creates one independently owned Cocoa Display Provider object.
  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  --! summary: Returns the Provider object borrowed from `owner`.
  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

  --! summary: Destroys an idle Provider object owned by `owner`.
  --! contract: No acquired references or live Display instances may remain.
  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  type Context is
  new Guiyom.Display.Context with private;

  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);
  overriding procedure complete_shutdown (self : in out Context);

  overriding function get_native_window_capabilities (self : Context)
     return Guiyom.Display.Native_Window_Capabilities;

  overriding procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      : Guiyom.Window_Control.Size_Control_Snapshot);

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

  overriding procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Guiyom.Display.Resource_Lease);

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

  overriding procedure hide_window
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

  overriding procedure dispatch_events  (self : in out Context);
  overriding procedure rearm_native_event_ingress (self : in out Context);
  overriding procedure request_shutdown (self : in out Context);
  overriding procedure sever_connection (self : in out Context) is null;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count (self : Context) return Natural;

private

  type Provider_Implementation is limited new
    Guiyom.Display_Provider.Provider and
    Guiyom.Display_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
    end record;

  overriding function create_instance
    (self     : in out Provider_Implementation;
     instance : out Guiyom.Display_Factory.Instance_Access)
  return Clair.Status.Code;

  overriding function get_terminal_failure_policy
    (self : Provider_Implementation)
  return Guiyom.Display_Factory.Terminal_Failure_Policy;

  overriding function prepare_instance_release
    (self        : in out Provider_Implementation;
     instance    : Guiyom.Display_Factory.Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Guiyom.Display_Factory.Release_Preparation_Outcome)
  return Clair.Status.Code;

  overriding function release_instance_storage
    (self     : in out Provider_Implementation;
     instance : in out Guiyom.Display_Factory.Instance_Access;
     outcome  : out Guiyom.Display_Factory.Storage_Release_Outcome)
  return Clair.Status.Code;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding procedure validate_session_teardown_context
    (self : Provider_Implementation);

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Display_Provider.Capabilities;

  overriding function get_target_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  type Provider_Implementation_Access is access all Provider_Implementation;

  type Provider_Owner is limited record
    provider : Provider_Implementation_Access := null;
  end record;

  type Context_Access is access all Context;

  -- AppKit callbacks cannot pause the host's native source for one Display.
  -- Retain at most 256 observations plus bounded native key carriers. Only
  -- consecutive motion for the same generated Window may replace the tail.
  COCOA_INPUT_CAPACITY : constant := 256;
  type Native_Input_Slot is record
    -- None carries only a native modifier event; it never enters Session.
    observation : Guiyom.Events.Event;
    key_event : System.Address := System.Null_Address;
  end record;
  type Native_Input_Array is array (1 .. COCOA_INPUT_CAPACITY) of Native_Input_Slot;

  type Input_Wait is (Input_Idle, Editor_Readiness, Event_Dispatch);
  -- One handoff for the existing FIFO head. Only a dependent key waits for
  -- prior editor work; pointer/focus/cancellation dispatch remains independent.
  protected type Input_Completion is
    procedure reset;
    procedure publish
      (delivery : Guiyom.Events.Queue.Delivery_Id;
       window : Guiyom.Window_Handle);
    procedure snapshot
      (delivery : out Guiyom.Events.Queue.Delivery_Id;
       window : out Guiyom.Window_Handle; waiting : out Input_Wait; ready : out Boolean);
    procedure complete;
    procedure retire;
  private
    phase : Input_Wait := Input_Idle;
    current : Guiyom.Events.Queue.Delivery_Id := Guiyom.Events.Queue.NO_DELIVERY;
    target : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    completed : Boolean := False;
  end Input_Completion;

  type Context is
  new Guiyom.Display.Context with record
    provider_owner_address : System.Address := System.NULL_ADDRESS;
    native_attachment  : System.Address := System.NULL_ADDRESS;
    lifecycle_error    : Ada.Exceptions.Exception_Occurrence;
    servicing          : Boolean := False; -- main-thread only reentrancy guard
    input_events : Native_Input_Array;
    input_head : Positive := 1;
    input_count : Natural := 0;
    text_refresh_pending : Boolean := False; -- main-thread dispatch observation
    input_completion : Guiyom.Display.Cocoa.Input_Completion;
    input_delivery_pending : Boolean := False with Atomic;
    shutdown_requested : Boolean := False;
    pragma atomic (shutdown_requested);

    -- Test-only, owner-local CFRunLoop callback lifetime/failure probe.
    hold_service_callback_for_test : Boolean := False with Atomic;
    service_callback_held_for_test : Boolean := False with Atomic;
    fail_service_resource_for_test : Boolean := False with Atomic;
    -- Keep the exact AppKit/NSWindow callback borrowed while replacement
    -- seeks main-thread teardown; no separate callback owner or scheduler.
    hold_native_input_for_test : Boolean := False with Atomic;
    native_input_held_for_test : Boolean := False with Atomic;

    backend_task_crash_count : Natural := 0;
    pragma atomic (backend_task_crash_count);

    is_shutdown : Boolean := False;
  end record;

end Guiyom.Display.Cocoa;
