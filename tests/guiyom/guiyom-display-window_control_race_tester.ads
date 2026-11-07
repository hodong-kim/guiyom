-- ============================================================================
-- guiyom-display-window_control_race_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Guiyom.Protocol.Window_Control;
with System;
with Guiyom.Raster_Allocation;

package Guiyom.Display.Window_Control_Race_Tester is

  -- Deterministic backend fixture with resource-pool revision diagnostics.
  type Context is new Guiyom.Display.Context with private;

  overriding procedure startup_backend (self : in out Context);
  overriding procedure shutdown_backend (self : in out Context);

  overriding function get_native_window_capabilities (self : Context)
  return Guiyom.Display.Native_Window_Capabilities;

  procedure set_active_focus_supported
    (self      : in out Context;
     supported : Boolean);

  procedure set_absolute_position_supported
    (self      : in out Context;
     supported : Boolean);


  procedure set_undecorated_creation_supported
    (self      : in out Context;
     supported : Boolean);

  procedure set_non_activating_auxiliary_creation_supported
    (self      : in out Context;
     supported : Boolean);

  function created_window_count (self : Context) return Natural;
  function last_creation_policy (self : Context)
  return Guiyom.Window_Creation_Policy;

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome;

  overriding procedure apply_native_transient_for
    (self : in out Context; target, transient_for : Guiyom.Display.Resource_Lease);
  procedure fail_next_transient_install (self : in out Context);
  procedure fail_next_transient_clear (self : in out Context);
  function transient_clear_count (self : Context) return Natural;
  function transient_install_count (self : Context) return Natural;
  function possible_transient_parent
    (self : in out Context; handle : Guiyom.Window_Handle) return System.Address;
  function creations_at_last_show (self : Context) return Natural;
  procedure realize_created_windows (self : in out Context);

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                      := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0);

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  overriding procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord);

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

  procedure prepare_resource
    (self          : in out Context;
     handle        : out Guiyom.Window_Handle;
     native_handle : System.Address := System'to_address (16#1000#);
     device_context : System.Address := System'to_address (16#2000#);
     width         : Integer := 640;
     height        : Integer := 480);

  procedure reuse_slot_for_next_resource
    (self            : in out Context;
     previous_handle : Guiyom.Window_Handle);

  function destroyed_native_count (self : Context) return Natural;

  function shown_window_count (self : Context) return Natural;

  function moved_window_count (self : Context) return Natural;

  function last_move_x (self : Context) return Guiyom.Coord;
  function last_move_y (self : Context) return Guiyom.Coord;
  procedure fail_next_move (self : in out Context);

  function restacked_window_count (self : Context) return Natural;

  function focused_window_count (self : Context) return Natural;

  function last_show_handle (self : Context) return Guiyom.Window_Handle;

  function last_restack_handle (self : Context) return Guiyom.Window_Handle;

  function last_focus_handle (self : Context) return Guiyom.Window_Handle;

  function last_show_sequence (self : Context) return Natural;

  function last_restack_sequence (self : Context) return Natural;

  function last_focus_sequence (self : Context) return Natural;

  procedure fail_next_restack (self : in out Context);
  procedure fail_next_focus (self : in out Context);

  function last_show_is_modal (self : Context) return Boolean;

  function last_show_parent_handle (self : Context) return Guiyom.Window_Handle;

  function last_show_activation_mode (self : Context)
  return Guiyom.Activation_Mode;

  function applied_control_revision
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  return Guiyom.Protocol.Window_Control.Control_Revision;

  function applied_position_control_revision
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  return Guiyom.Protocol.Window_Control.Position_Control_Revision;

  function total_resource_reference_count (self : in out Context)
  return Natural;

  function deferred_resources_pending (self : in out Context) return Boolean;

private

  type Creation_Mode is
    (Complete_Immediately, Defer_Completion, Refuse_Stale, Refuse_Unsupported,
     Complete_Then_Pending, Complete_Then_Raise, Complete_Then_Contradict);
  type Context is new Guiyom.Display.Context with record
    test_raster_budget     : aliased Guiyom.Raster_Allocation.Budget_Control;
    test_raster_waiter     : aliased Guiyom.Raster_Allocation.Waiter;
    destroy_count          : Natural := 0;
    show_count             : Natural := 0;
    hide_count             : Natural := 0;
    move_count             : Natural := 0;
    last_move_x            : Guiyom.Coord := 0;
    last_move_y            : Guiyom.Coord := 0;
    restack_count          : Natural := 0;
    focus_count            : Natural := 0;
    operation_sequence     : Natural := 0;
    last_show_sequence     : Natural := 0;
    last_restack_sequence  : Natural := 0;
    last_focus_sequence    : Natural := 0;
    last_handle            : Guiyom.Window_Handle
                           := Guiyom.NULL_WINDOW_HANDLE;
    last_restack_handle    : Guiyom.Window_Handle
                           := Guiyom.NULL_WINDOW_HANDLE;
    last_focus_handle      : Guiyom.Window_Handle
                           := Guiyom.NULL_WINDOW_HANDLE;
    last_modal             : Boolean := False;
    last_parent_handle     : Guiyom.Window_Handle
                           := Guiyom.NULL_WINDOW_HANDLE;
    last_activation_mode   : Guiyom.Activation_Mode := Guiyom.Activate;
    fail_restack_once       : Boolean := False;
    fail_focus_once         : Boolean := False;
    fail_move_once          : Boolean := False;
    active_focus_supported          : Boolean := True;
    absolute_position_supported     : Boolean := False;
    undecorated_creation_supported : Boolean := False;
    non_activating_auxiliary_creation_supported : Boolean := False;
    creation_mode_value : Creation_Mode := Complete_Immediately;
    create_count                    : Natural := 0;
    create_count_at_show : Natural := 0;
    realize_creations : Boolean := False;
    transient_clears : Natural := 0;
    transient_installs : Natural := 0;
    fail_transient_install_once : Boolean := False;
    fail_transient_clear_once : Boolean := False;
    last_creation_policy_value      : Guiyom.Window_Creation_Policy :=
      Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
  end record;

end Guiyom.Display.Window_Control_Race_Tester;
