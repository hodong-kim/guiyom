-- ============================================================================
-- guiyom-display-windows.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
with Ada.Containers.Hashed_Maps;
with Ada.Strings.Unbounded;
with Clair.IO;
with Clair.Status;
with Interfaces.C;
with Guiyom.Display_Factory;
with Guiyom.Display_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Provider_Lifecycle;
with Guiyom.Protocol.Event_Staging;
with Guiyom.Text_Input;

package Guiyom.Display.Windows is

  Native_Window_Error : exception;

  type Provider_Owner is limited private;

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Display_Provider.Provider_Access;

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

  overriding procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x : Guiyom.Coord;
     y : Guiyom.Coord);

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0);

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index);

  overriding function get_fd (self : Context) return Clair.IO.Descriptor;

  overriding procedure dispatch_events  (self : in out Context) is null;
  overriding procedure rearm_native_event_ingress (self : in out Context);
  overriding procedure request_shutdown (self : in out Context);
  overriding procedure sever_connection (self : in out Context) is null;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address);

  overriding function get_backend_crash_count (self : Context) return Natural;

private

  procedure update_native_transient_owner
    (target, desired : System.Address);

  use type System.Address;

  subtype HWND is System.Address;
  subtype HDC  is System.Address;

  NULL_HWND : constant HWND := System.NULL_ADDRESS;

  function hash_hwnd (key : HWND) return Ada.Containers.Hash_Type;

  package HWND_Maps is new Ada.Containers.Hashed_Maps
    (Key_Type        => HWND,
     Element_Type    => Guiyom.Window_Handle,
     Hash            => hash_hwnd,
     Equivalent_Keys => "=");

  task type Backend_Task (parent : access Context) is
    entry start;
    entry started;
    entry stop (success : out Boolean);
  end Backend_Task;

  type Backend_Task_Access is access all Backend_Task;

  type Provider_Implementation is limited new
    Guiyom.Display_Provider.Provider and
    Guiyom.Display_Factory.Factory with record
      lifecycle_state : Guiyom.Provider_Lifecycle.Control;
      instance_handle : System.Address := System.NULL_ADDRESS;
      class_atom      : Interfaces.C.unsigned_short := 0;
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
  -- Native/backend callback addresses alias the original Ada Context.
  -- Do not let optimized builds assume otherwise when dereferencing.
  pragma No_Strict_Aliasing (Context_Access);

  type Context is
  new Guiyom.Display.Context with record
    provider_owner_address : System.Address := System.NULL_ADDRESS;
    instance_handle        : System.Address := System.NULL_ADDRESS;
    class_atom             : Interfaces.C.unsigned_short := 0;
    backend_task           : Backend_Task_Access := null;
    shutdown_requested     : Boolean := False;
    pragma atomic (shutdown_requested);

    window_map    : HWND_Maps.Map;
    staged_events : Guiyom.Protocol.Event_Staging.State;

    native_event_ingress_blocked : Boolean := False;
    pragma atomic (native_event_ingress_blocked);

    native_event_delivery_pending : Boolean := False;
    pragma atomic (native_event_delivery_pending);

    backend_task_crash_count : Natural := 0;
    pragma atomic (backend_task_crash_count);

    -- Retain partial Win32 WHEEL_DELTA units until one logical step exists.
    -- Reset the partial state whenever wheel input moves to another Window.
    wheel_remainder_window  : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    wheel_delta_x_remainder : Integer := 0;
    wheel_delta_y_remainder : Integer := 0;

    -- UTF-16 WM_CHAR is delivered as code units.  Retain at most one pending
    -- high surrogate and bind it to the originating native Window so a focus
    -- change or interleaved Window message cannot splice two text targets.
    pending_utf16_high   : Interfaces.Unsigned_16 := 0;
    pending_utf16_window : HWND := NULL_HWND;

    -- IME composition is bound to one exact editor observation.  The backend
    -- keeps only bounded scalar authority, never a Widget pointer.
    ime_active            : Boolean := False;
    ime_window            : HWND := NULL_HWND;
    ime_window_id         : Guiyom.Window_Handle :=
      Guiyom.NULL_WINDOW_HANDLE;
    ime_target_generation : Guiyom.Display.Native_Text_Target_Token :=
      Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    ime_revision          : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    ime_activation        : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    ime_selection         : Guiyom.Text_Input.Selection := (others => 0);
    ime_replacement       : Guiyom.Text_Input.Text_Range := (others => 0);
    ime_preedit_published : Boolean := False;
    ime_preedit_text      : Ada.Strings.Unbounded.Unbounded_String;
    ime_preedit_cursor    : Guiyom.Text_Input.Offset := 0;
    ime_char_stream       : Boolean := False;

    is_shutdown : Boolean := False;
  end record;

end Guiyom.Display.Windows;
