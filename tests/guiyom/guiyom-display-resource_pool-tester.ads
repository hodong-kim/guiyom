with Clair.Test.Reporter;
-- ============================================================================
-- guiyom-display-resource_pool-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Interfaces;
with System;
with Guiyom.Renderer;
with Guiyom.Renderer.Tester;
with Guiyom.Raster_Allocation;

package Guiyom.Display.Resource_Pool.Tester is

  -- Setup only: caller exclusively owns an unpublished synthetic Resource,
  -- before any command/event/present execution. Never use on a running native
  -- provider or count this as evidence of native creation/completion.
  procedure prepare_completed_incarnation_for_test
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease);

  function prepared_resource_for_test (self : Window_Preparation)
    return System.Address;

  type Raster_Budget_Fixture is limited private;

  procedure bind_raster_budget_for_test
    (self     : in out Guiyom.Display.Context'class;
     fixture  : aliased in out Raster_Budget_Fixture;
     capacity : Guiyom.Raster_Allocation_Byte_Count :=
       Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET);

  type Context is new Guiyom.Display.Context with private;

  -- Configure before startup or while the native consumer is paused.
  procedure set_deferred_creation_for_test
    (self : in out Context'class; enabled : Boolean);
  -- Observe counters only while the native executor is paused/quiescent.
  function creation_call_count_for_test (self : Context'class) return Natural;
  -- Pool-authority observation; zero serial means not attempted yet.
  function creation_attempt_for_test
    (self : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Native_Creation_Attempt;


  procedure configure_raster_budget_for_test
    (self     : in out Context;
     capacity : Guiyom.Raster_Allocation_Byte_Count :=
       Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET);

  function raster_allocation_byte_budget_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation_Byte_Count;

  function raster_budget_control_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation.Budget_Access;

  function raster_budget_snapshot_for_test
    (self : Guiyom.Display.Context'class)
     return Guiyom.Raster_Allocation.Budget_Snapshot;

  function raster_budget_fixture_snapshot_for_test
    (fixture : Raster_Budget_Fixture)
     return Guiyom.Raster_Allocation.Budget_Snapshot;

  -- Observation only. The caller owns a valid Resource_Lease and excludes
  -- renderer mutation (for example by the existing Reference consumer handoff).
  -- This address is an identity token, never a dereferenceable borrowed owner.
  function renderer_identity_for_test
    (lease : Guiyom.Display.Resource_Lease) return System.Address;

  function renderer_reserved_bytes_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Raster_Allocation_Byte_Count;

  function has_pending_realization_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Boolean;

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

  overriding procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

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

  function has_content_observation_for_test
    (lease : Guiyom.Display.Resource_Lease) return Boolean;

  procedure prepare_resource
    (self          : in out Context;
     handle        : out Guiyom.Window_Handle;
     native_handle : System.Address := System'to_address (16#1000#);
     device_context : System.Address := System'to_address (16#2000#);
     width         : Integer := 640;
     height        : Integer := 480);

  procedure select_next_free_slot
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle);

  procedure configure_inactive_slot
    (self            : in out Context'class;
     slot            : Guiyom.Display.Slot_Index;
     next_generation : Interfaces.Unsigned_32;
     exhausted       : Boolean := False);

  function slot_generation
    (self : in out Context'class;
     slot : Guiyom.Display.Slot_Index) return Interfaces.Unsigned_32;

  function slot_is_generation_exhausted
    (self : in out Context'class;
     slot : Guiyom.Display.Slot_Index) return Boolean;

  function surface_configuration_revision
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Protocol.Window_Control.Configuration_Revision;

  function surface_configuration
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Protocol.Window_Control.Surface_Configuration;

  procedure publish_surface_configuration_revision
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Configuration_Revision;
     advanced : out Boolean);

  procedure publish_render_target_generation_for_test
    (self       : in out Guiyom.Display.Context'class;
     handle     : Guiyom.Window_Handle;
     generation : Guiyom.Renderer.Render_Target_Generation);

  function current_render_target_generation_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle)
     return Guiyom.Renderer.Render_Target_Generation;

  procedure retire_render_target_generation_for_test
    (self    : in out Guiyom.Display.Context'class;
     handle  : Guiyom.Window_Handle;
     retired : out Boolean);

  procedure invalidate_renderer_target_for_test
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle);

  -- Observe bookkeeping without dereferencing a possibly completed resource.
  function deferred_slot_is_empty
    (self : Context; index : Positive) return Boolean;

  type Deferred_Head_Probe is private;
  function remember_deferred_head (self : Context) return Deferred_Head_Probe;

  -- Test cleanup only: caller has proven that the first resource release
  -- completed before the second fake renderer rejected destruction.
  procedure forget_completed_deferred_head
    (self : in out Context;
     probe : in out Deferred_Head_Probe;
     factory : Guiyom.Renderer.Tester.Fault_Factory);

  procedure fail_next_shutdown (self : in out Context);
  function shutdown_attempt_count (self : Context) return Natural;

  function destroyed_native_count (self : Context) return Natural;

  function shown_window_count (self : Context) return Natural;

  function hidden_window_count (self : Context) return Natural;

  procedure test_terminal_replacement_gap
    (reporter : in out Clair.Test.Reporter.Context);
  procedure test_deferred_capacity_ownership
    (reporter : in out Clair.Test.Reporter.Context);
  procedure test_deferred_notification_failure
    (reporter : in out Clair.Test.Reporter.Context);

private

  type Deferred_Head_Probe is record
    owner : System.Address := System.NULL_ADDRESS;
    head : Window_Resource_Access := null;
  end record;

  type Raster_Budget_Fixture is limited record
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    waiter : aliased Guiyom.Raster_Allocation.Waiter;
    bound  : Boolean := False;
  end record;

  type Context is new Guiyom.Display.Context with record
    defer_creation_for_test : Boolean := False;
    creation_calls_for_test : Natural := 0;

    test_raster_budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    test_raster_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    destroy_count      : Natural := 0;
    sever_count : Natural := 0;
    sever_failure_pending : Boolean := False;
    shutdown_count     : Natural := 0;
    shutdown_failure_pending : Boolean := False;
    show_count         : Natural := 0;
    hide_count         : Natural := 0;
  end record;

end Guiyom.Display.Resource_Pool.Tester;
