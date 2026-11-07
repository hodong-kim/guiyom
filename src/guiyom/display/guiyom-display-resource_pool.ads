-- ============================================================================
-- guiyom-display-resource_pool.ads
-- Copyright (c) 2025,2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with System;
with Interfaces;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;

package Guiyom.Display.Resource_Pool is

  -- Internal single-use construction receipt, excluded from the SDK.
  -- No destructor: an uncertain transfer retains the exact durable owner.
  subtype Admission_Flag is Guiyom.Display.Admission_Flag;
  subtype Admission_Flag_Access is Guiyom.Display.Admission_Flag_Access;
  type Resource_Lease_Access is access all Guiyom.Display.Resource_Lease;
  type Preparation_Disposition is
    (Empty, Caller_Owned, Transfer_Started, Resource_Owned, Transfer_Unknown);
  type Window_Preparation is limited private;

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
     fixed_initial_configuration : Boolean := False);
  function preparation_admits
    (self : Guiyom.Display.Context'class; preparation : Window_Preparation;
     policy : Guiyom.Window_Creation_Policy) return Boolean;
  function requires_qualified_input (preparation : Window_Preparation) return Boolean;
  function disposition (self : Window_Preparation)
    return Preparation_Disposition;
  function owns_window (self : Window_Preparation; identity : Guiyom.Window_Identity)
    return Boolean;
  function allocated_handle (self : Window_Preparation)
    return Guiyom.Window_Handle;
  function allocate_prepared_handle
    (self : in out Guiyom.Display.Context;
     owner_identity : Guiyom.Window_Identity;
     policy : Guiyom.Window_Creation_Policy;
     preparation : aliased in out Window_Preparation)
    return Guiyom.Window_Handle;

  function allocate_handle
    (self           : in out Guiyom.Display.Context;
     owner_identity : Guiyom.Window_Identity) return Guiyom.Window_Handle;

  function is_prepared_handle
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle)
    return Boolean;

  -- Exact logical generation, including an active physical reconstruction gap.
  -- False means the old relationship has retired, not a missing native owner.
  function is_current_handle
    (self : Guiyom.Display.Context'class; handle : Guiyom.Window_Handle)
    return Boolean;

  procedure invalidate_handle
    (self   : in out Guiyom.Display.Context;
     handle : Guiyom.Window_Handle);

  procedure confirm_destruction
    (self     : in out Guiyom.Display.Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     terminal_retirement : Boolean := False);

  procedure ensure_current_display_exact_retirement
    (self     : in out Guiyom.Display.Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     result   : out Guiyom.Display.Exact_Handle_Retirement_Result);

  procedure install_replacement_retirement_watermark
    (self       : in out Guiyom.Display.Context;
     slot       : Guiyom.Display.Slot_Index;
     generation : Interfaces.Unsigned_32;
     revision   : Guiyom.Protocol.Window_Control.Control_Revision;
     result     : out Guiyom.Display.Exact_Handle_Retirement_Result);

  procedure reap_orphaned_windows (self : in out Guiyom.Display.Context);

  procedure restore_snapshot_resource
    (self           : in out Guiyom.Display.Context;
     handle         : Guiyom.Window_Handle;
     owner_identity : Guiyom.Window_Identity;
     needs_creation : out Boolean);

  procedure prepare_transient_for
    (self : in out Guiyom.Display.Context'class;
     handle, transient_for : Guiyom.Window_Handle);
  procedure restore_transient_dependents
    (self : in out Guiyom.Display.Context'class;
     parent : Guiyom.Display.Resource_Lease);

  procedure detach_transient_dependents
    (self : in out Guiyom.Display.Context'class; native_parent : System.Address);

  procedure acquire_resource_lease
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     lease  : out Guiyom.Display.Resource_Lease);

  function is_valid (lease : Guiyom.Display.Resource_Lease) return Boolean;

  procedure release (lease : in out Guiyom.Display.Resource_Lease);

  function native_handle (lease : Guiyom.Display.Resource_Lease)
  return System.Address;

  function device_context (lease : Guiyom.Display.Resource_Lease)
  return System.Address;

  function native_width (lease : Guiyom.Display.Resource_Lease) return Integer;

  function native_height (lease : Guiyom.Display.Resource_Lease) return Integer;

  function is_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean;

  function is_control_revision_stale
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean;

  procedure commit_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision);

  function is_size_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean;

  function is_size_control_revision_stale
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean;

  procedure commit_size_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision);

  function is_position_control_revision_newer
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision)
     return Boolean;

  procedure commit_position_control_revision
    (lease    : Guiyom.Display.Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision;
      ready : Boolean := True;
     kind : Guiyom.Window_Control.Position_Target_Kind :=
       Guiyom.Window_Control.Logical_Position);
  function position_is_ready
    (lease : Guiyom.Display.Resource_Lease;
     required_revision : Guiyom.Window_Control.Position_Control_Revision;
     anchored : Boolean := False)
    return Boolean;


  function current_position_control_revision (lease : Guiyom.Display.Resource_Lease)
    return Guiyom.Window_Control.Position_Control_Revision;

  function current_size_control_revision (lease : Guiyom.Display.Resource_Lease)
     return Guiyom.Protocol.Window_Control.Size_Control_Revision;

  procedure publish_surface_configuration
    (self          : in out Guiyom.Display.Context'class;
     handle        : Guiyom.Window_Handle;
     configuration : Guiyom.Protocol.Window_Control.Surface_Configuration;
     advanced      : out Boolean);

  procedure request_renderer_retry
    (lease                  : Guiyom.Display.Resource_Lease;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     requested              : out Boolean);

  procedure begin_renderer_frame
    (lease                  : Guiyom.Display.Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     accepted               : out Boolean);

  procedure commit_renderer_frame
    (lease                  : Guiyom.Display.Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     target_generation      : Guiyom.Renderer.Render_Target_Generation;
     committed              : out Boolean);

  procedure begin_present_frame
    (lease      : in out Guiyom.Display.Resource_Lease;
     buffer_idx : Guiyom.Frame_Index;
     accepted   : out Boolean);

  procedure end_present_frame
    (lease                : in out Guiyom.Display.Resource_Lease;
     renderer_retry_ready : out Boolean);

  function snapshot_present_frame
    (lease      : Guiyom.Display.Resource_Lease;
     buffer_idx : Guiyom.Frame_Index)
  return Guiyom.Display.Resource_Frame_Snapshot;

  procedure set_native_handle
    (lease : Guiyom.Display.Resource_Lease;
     value : System.Address);

  procedure set_device_context
    (lease : Guiyom.Display.Resource_Lease;
     value : System.Address);

  procedure create_renderer
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer);

  procedure set_native_size
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer);

  procedure clear_native_resource (lease : Guiyom.Display.Resource_Lease);

  procedure free_renderer (lease : Guiyom.Display.Resource_Lease);

  procedure resize_renderer_if_needed
    (lease  : Guiyom.Display.Resource_Lease;
     width  : Integer;
     height : Integer;
     ready  : out Boolean);

  procedure draw_renderer_batch
    (lease             : Guiyom.Display.Resource_Lease;
     batch             : Guiyom.Render_Commands.Batch;
     idx               : Guiyom.Frame_Index;
     target_generation : out Guiyom.Renderer.Render_Target_Generation);

  function snapshot_resource
    (self     : Guiyom.Display.Context'class;
     handle   : Guiyom.Window_Handle;
     snapshot : out Guiyom.Display.Resource_Snapshot) return Boolean;

  function has_deferred_resources (self : Guiyom.Display.Context'class)
  return Boolean;

  procedure cleanup_deferred_resources (self : in out Guiyom.Display.Context);

  procedure purge_deferred_resources (self : in out Guiyom.Display.Context'class);

  function get_owner_identity
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Guiyom.Window_Identity;

  function get_native_width
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Integer;

  function get_native_height
    (self   : Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle) return Integer;

  procedure set_native_size
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     width  : Integer;
     height : Integer);

  procedure issue_surface_observation
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     display_scale : Guiyom.Rational_Scale;
     sequence : out
       Guiyom.Protocol.Window_Control.Surface_Observation_Sequence);

  function capture_surface_observation_scale
    (self          : Guiyom.Display.Context'class;
     handle        : Guiyom.Window_Handle;
     display_scale : out Guiyom.Rational_Scale) return Boolean;

  procedure qualify_surface_observation
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     observation : in out Guiyom.Window_Surface_Observation);

  function content_proof_current
    (self : Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     proof : Guiyom.Window_Control.Content_Readiness) return Boolean;

  procedure set_content_rejection
    (self : in out Guiyom.Display.Context'class; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision);

  procedure defer_window_event
    (self   : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle;
     ev     : Guiyom.Events.Event);

  procedure flush_pending_events (self : in out Guiyom.Display.Context'class);

  procedure rearm_deferred_event_delivery
    (self : in out Guiyom.Display.Context'class);

  -- Releases all resource-pool owned resources during display finalization.
  -- This is the fallback cleanup path for resources that remain attached to
  -- pool slots after deferred resources have been purged.
  procedure finalize_pool (self : in out Guiyom.Display.Context'class);

  procedure begin_creation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease;
     role : Guiyom.Window_Creation_Role;
     attempt : out Native_Creation_Attempt; start : out Boolean);
  procedure finish_creation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease;
     attempt : Native_Creation_Attempt; outcome : in out Native_Creation_Outcome);
  function complete_creation
    (self : in out Guiyom.Display.Context'class; attempt : Native_Creation_Attempt)
    return Native_Completion_Result;
  procedure request_creation_reconciliation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease);
  procedure take_creation_reconciliation
    (self : in out Guiyom.Display.Context'class; requested : out Boolean);
  procedure admit_creation_observation
    (self : in out Guiyom.Display.Context'class; event : Guiyom.Events.Event;
     identity : out Guiyom.Window_Identity; admitted : out Boolean);
  procedure invalidate_creation_incarnation
    (self : in out Guiyom.Display.Context'class; lease : Resource_Lease);

private
  type Window_Preparation is limited record
    source_session, source_display : System.Address := System.Null_Address;
    source_generation : Interfaces.Unsigned_64 := 0;
    policy : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    fixed_initial_configuration : Boolean := False;
    device_context : System.Address := System.Null_Address;
    target_hold : Resource_Lease_Access := null;
    admission_closed : Admission_Flag_Access := null;
    target_closed : Admission_Flag_Access := null;
    state : Preparation_Disposition := Empty;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    owner_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    allocated_resource : Window_Resource_Access := null;
    fault_after_for_test : Natural := 0;
  end record;
end Guiyom.Display.Resource_Pool;
