with Guiyom.Display.Resource_Pool;
-- ============================================================================
-- guiyom-session-widget_bridge.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Real_Time;
with Ada.Strings.Unbounded;
with Guiyom.Display_Commands;
with System;
with Guiyom.Renderer;
with Guiyom.Display;
with Guiyom.Events;
with Guiyom.Image_Resource_Factory;
with Guiyom.Session_Internals;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Protocol.Window_Control;

-- Repository-internal Session <-> Widget bridge. This child exists so the
-- application-facing Guiyom.Session package does not publish registry, render,
-- reclamation, or Display-control authority. It is excluded from the Ada SDK.
package Guiyom.Session.Widget_Bridge is

  Initial_Fixed_Size_Unsupported : exception;

  -- Registry-only fatal ownership record. No callback, release, wake, DR or WF.
  procedure quarantine_window_construction
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access);

  -- Test observation only: invokes no callback unless a per-Session fixture
  -- installed one. The caller owns the exact construction object throughout.
  procedure observe_initial_about_construction_for_test
    (self : in out Context; owner : Guiyom.Widget.Widget_Access;
     identity : Guiyom.Window_Identity);

  subtype Window_Call_Lease is Guiyom.Session_Internals.Window_Call_Lease;
  subtype Window_Callbacks is Guiyom.Session_Internals.Window_Callbacks;

  -- Internal construction value; cannot be fabricated by Window consumers.
  type Initial_Typography_Capture is private;

  function initial_text_scale
    (capture : Initial_Typography_Capture) return Guiyom.Rational_Scale;

  function try_begin_window_construction
    (self          : in out Context;
     policy        : Guiyom.Window_Creation_Policy;
     identity      : out Guiyom.Window_Identity;
     factory       : out Guiyom.Text_Layout_Factory.Factory_Access;
     image_factory : out Guiyom.Image_Resource_Factory.Factory_Access;
     requires_transient : Boolean := False;
     initial_typography : access Initial_Typography_Capture := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null)
  return Boolean;

  procedure attach_window_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks);

  procedure publish_window_creation
    (self                : in out Context;
     identity            : Guiyom.Window_Identity;
     object              : Guiyom.Widget.Widget_Access;
     assign_handle       : not null access procedure (value : Guiyom.Window_Handle);
     committed           : not null access Boolean;
     title               : Ada.Strings.Unbounded.Unbounded_String;
     initial_client_size : Guiyom.Size;
     policy              : Guiyom.Window_Creation_Policy;
     requires_transient  : Boolean;
     initial_typography : access constant Initial_Typography_Capture := null;
     require_fixed_size : Boolean := False;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null);

  procedure abort_window_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure acquire_window_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease);

  function try_acquire_window_dispatch
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) return Boolean;

  procedure release_window_call (lease : in out Window_Call_Lease);

  procedure validate_window_call_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access);

  function window_listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean;

  procedure retire_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False);

  procedure register_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure unregister_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);

  procedure register_modal_window
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean);

  procedure wake_ordinary_presentation (self : in out Context);

  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null);

  procedure clear_modal_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity);

  procedure ensure_terminal_destroy_authority
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision);

  function to_context (address : System.Address) return Context_Access;
  function to_address (self : Context_Access) return System.Address;

  procedure append_command
    (self : in out Context;
     cmd  : Guiyom.Display_Commands.Command_Access);

  function anchor_is_current
    (self : in out Context; anchor : Guiyom.Desktop_Anchor) return Boolean;

  function current_display_generation (self : in out Context)
    return Interfaces.Unsigned_64;

  function get_display (self : Context)
  return access Guiyom.Display.Context'class;

  function get_text_layout_factory (self : Context)
  return Guiyom.Text_Layout_Factory.Factory_Access;

  function get_image_resource_factory (self : Context)
  return Guiyom.Image_Resource_Factory.Factory_Access;

  procedure enqueue_event
    (self  : in out Context;
     event : Guiyom.Events.Event);

  procedure enqueue_event
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean);

  procedure dequeue_event
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean);

  procedure submit_render
    (self : in out Context;
     job  : in out Guiyom.Renderer.Render_Job);

  procedure submit_render
    (self      : in out Context;
     job       : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean);

  function request_window_visual_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean;

  function request_window_temporal_deadline
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     deadline : Ada.Real_Time.Time) return Boolean;

  function submit_blocking_work
    (self     : in out Context;
     item     : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     accepted : out Boolean) return Clair.Status.Code;

  -- Signals changed semantic input readiness after admitted worker completion
  -- or logical focus cancellation. Call outside Widget LCBS while an admitted
  -- worker, Window operation, or Session teardown owner keeps the Queue alive
  -- through worker join / Window retirement. A raw Widget pointer is not a
  -- Session lifetime guarantee.
  function notify_input_completion (self : in out Context) return Clair.Status.Code;

  procedure cancel_deferred_render
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  -- Optional receipt commits at queue append, before the wakeup tail.
  procedure enqueue_widget_reclaim
    (self   : in out Context;
     widget : Guiyom.Widget.Widget_Access;
     transferred : access Boolean := null);

  function request_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean;
  procedure cancel_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity);
  function submit_reserved_blocking_work
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     credit : not null access Boolean; accepted : out Boolean) return Clair.Status.Code;

  procedure note_lifecycle_failure
    (self : in out Context; status : Clair.Status.Code);

private
  type Initial_Typography_Capture is record
    value : aliased Guiyom.Session.Window_Construction_Typography;
  end record;

end Guiyom.Session.Widget_Bridge;
