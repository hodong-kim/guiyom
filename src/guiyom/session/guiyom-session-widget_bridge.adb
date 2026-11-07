-- ============================================================================
-- guiyom-session-widget_bridge.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Session.Window_Registry;
package body Guiyom.Session.Widget_Bridge is

  procedure observe_initial_about_construction_for_test
    (self : in out Context; owner : Guiyom.Widget.Widget_Access;
     identity : Guiyom.Window_Identity) is
  begin
    if self.initial_about_observer_for_test /= null then
      self.initial_about_observer_for_test.all (owner, identity);
    end if;
  end observe_initial_about_construction_for_test;
  use type Guiyom.Display.Initial_Typography_Status;

  procedure quarantine_window_construction
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access) is
  begin
    Window_Registry.quarantine_construction(self, identity, object);
  end quarantine_window_construction;

  function initial_text_scale
    (capture : Initial_Typography_Capture) return Guiyom.Rational_Scale is
  begin
    if capture.value.observation.status /=
       Guiyom.Display.Initial_Typography_Ready
    then
      raise Program_Error with
        "Guiyom.Session.Widget_Bridge: initial typography was not captured";
    end if;
    return capture.value.observation.text_scale_factor;
  end initial_text_scale;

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
  return Boolean is
  begin
    return Guiyom.Session.try_begin_window_construction
      (self, policy, identity, factory, image_factory, requires_transient,
       initial_typography =>
         (if initial_typography = null then null
          else initial_typography.value'access),
       require_fixed_size => require_fixed_size, preparation => preparation);
  exception
    when Guiyom.Session.Initial_Fixed_Size_Unsupported =>
      raise Initial_Fixed_Size_Unsupported with "Initial fixed-size control unavailable";
  end try_begin_window_construction;

  procedure attach_window_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks) is
  begin
    Guiyom.Session.attach_window_object (self, identity, object, callbacks);
  end attach_window_object;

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
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null) is
  begin
    Guiyom.Session.publish_window_creation
      (self, identity, object, assign_handle, committed, title,
       initial_client_size, policy, requires_transient,
       initial_typography =>
         (if initial_typography = null then null
          else initial_typography.value'access),
       require_fixed_size => require_fixed_size, preparation => preparation);
  exception
    when Guiyom.Session.Initial_Fixed_Size_Unsupported =>
      raise Initial_Fixed_Size_Unsupported with "Initial fixed-size control unavailable";
  end publish_window_creation;

  procedure abort_window_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Session.abort_window_construction (self, identity, object);
  end abort_window_construction;

  procedure acquire_window_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) is
  begin
    Guiyom.Session.acquire_window_call (self, identity, object, lease);
  end acquire_window_call;

  function try_acquire_window_dispatch
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease) return Boolean is
  begin
    return Guiyom.Session.try_acquire_window_dispatch
      (self, identity, object, lease);
  end try_acquire_window_dispatch;

  procedure release_window_call (lease : in out Window_Call_Lease) is
  begin
    Guiyom.Session.release_window_call (lease);
  end release_window_call;

  procedure validate_window_call_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Session.validate_window_call_lease (lease, object);
  end validate_window_call_lease;

  function window_listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return Guiyom.Session.window_listener_dispatch_allowed
      (self, identity, object);
  end window_listener_dispatch_allowed;

  procedure retire_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False) is
  begin
    Guiyom.Session.retire_window (self, identity, already_retiring_ok);
  end retire_window;

  procedure register_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Session.register_window (self, identity, object);
  end register_window;

  procedure unregister_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access) is
  begin
    Guiyom.Session.unregister_window (self, identity, object);
  end unregister_window;

  procedure register_modal_window
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean) is
  begin
    Guiyom.Session.register_modal_window
      (self, identity, object, modal);
  end register_modal_window;

  procedure wake_ordinary_presentation (self : in out Context) is
  begin
    Guiyom.Session.wake_ordinary_presentation (self);
  end wake_ordinary_presentation;

  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null) is
  begin
    Guiyom.Session.commit_window_visibility
      (self, identity, object, visible, result, retire_input);
  end commit_window_visibility;

  procedure clear_modal_window
    (self     : in out Context;
     identity : Guiyom.Window_Identity) is
  begin
    Guiyom.Session.clear_modal_window (self, identity);
  end clear_modal_window;

  procedure ensure_terminal_destroy_authority
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision) is
  begin
    Guiyom.Session.ensure_terminal_destroy_authority (self, handle, revision);
  end ensure_terminal_destroy_authority;

  function to_context (address : System.Address) return Context_Access is
  begin
    return Guiyom.Session.to_context (address);
  end to_context;

  function to_address (self : Context_Access) return System.Address is
  begin
    return Guiyom.Session.to_address (self);
  end to_address;

  procedure append_command
    (self : in out Context;
     cmd  : Guiyom.Display_Commands.Command_Access) is
  begin
    Guiyom.Session.append_command (self, cmd);
  end append_command;

  function anchor_is_current
    (self : in out Context; anchor : Guiyom.Desktop_Anchor) return Boolean
  is
    use type System.Address;
    use type Interfaces.Unsigned_64;
    result : Boolean;
  begin
    self.display_recovery_mutex.lock;
    begin
      result := not self.is_finalizing and then self.init_phase = Running and then
        self.conn /= null and then anchor.space /= Guiyom.No_Anchor_Space and then
        anchor.source_session = self'Address and then
        anchor.source_generation /= 0 and then
        anchor.source_generation = Interfaces.Unsigned_64(self.display_lifetime_generation);
    exception
      when others =>
        self.display_recovery_mutex.unlock;
        raise;
    end;
    self.display_recovery_mutex.unlock;
    return result;
  end anchor_is_current;

  function current_display_generation (self : in out Context)
    return Interfaces.Unsigned_64
  is
    value : Interfaces.Unsigned_64;
  begin
    self.display_recovery_mutex.lock;
    value := Interfaces.Unsigned_64(self.display_lifetime_generation);
    self.display_recovery_mutex.unlock;
    return value;
  end current_display_generation;

  function get_display (self : Context)
  return access Guiyom.Display.Context'class is
  begin
    return Guiyom.Session.get_display (self);
  end get_display;

  function get_text_layout_factory (self : Context)
  return Guiyom.Text_Layout_Factory.Factory_Access is
  begin
    return Guiyom.Session.get_text_layout_factory (self);
  end get_text_layout_factory;

  function get_image_resource_factory (self : Context)
  return Guiyom.Image_Resource_Factory.Factory_Access is
  begin
    return Guiyom.Session.get_image_resource_factory (self);
  end get_image_resource_factory;

  procedure enqueue_event
    (self  : in out Context;
     event : Guiyom.Events.Event) is
  begin
    Guiyom.Session.enqueue_event (self, event);
  end enqueue_event;

  procedure enqueue_event
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean) is
  begin
    Guiyom.Session.enqueue_event (self, event, success);
  end enqueue_event;

  procedure dequeue_event
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean) is
  begin
    Guiyom.Session.dequeue_event (self, event, found);
  end dequeue_event;

  procedure submit_render
    (self : in out Context;
     job  : in out Guiyom.Renderer.Render_Job) is
  begin
    Guiyom.Session.submit_render (self, job);
  end submit_render;

  procedure submit_render
    (self      : in out Context;
     job       : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean) is
  begin
    Guiyom.Session.submit_render (self, job, submitted);
  end submit_render;

  function request_window_visual_opportunity
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean is
  begin
    return Guiyom.Session.request_window_visual_opportunity (self, identity);
  end request_window_visual_opportunity;

  function request_window_temporal_deadline
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     deadline : Ada.Real_Time.Time) return Boolean is
  begin
    return Guiyom.Session.request_window_temporal_deadline
      (self, identity, deadline);
  end request_window_temporal_deadline;

  function submit_blocking_work
    (self     : in out Context;
     item     : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     accepted : out Boolean) return Clair.Status.Code is
  begin
    return Guiyom.Session.submit_blocking_work (self, item, accepted);
  end submit_blocking_work;

  function notify_input_completion (self : in out Context) return Clair.Status.Code is
  begin
    return Guiyom.Events.Queue.signal_if_empty (self.q_event);
  end notify_input_completion;

  procedure cancel_deferred_render
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    Guiyom.Session.cancel_deferred_render (self, handle);
  end cancel_deferred_render;

  procedure enqueue_widget_reclaim
    (self   : in out Context;
     widget : Guiyom.Widget.Widget_Access;
     transferred : access Boolean := null) is
  begin
    Guiyom.Session.enqueue_widget_reclaim (self, widget, transferred);
  end enqueue_widget_reclaim;

  function request_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean is
  begin
    return Guiyom.Session.request_window_blocking_credit (self, identity);
  end request_window_blocking_credit;
  procedure cancel_window_blocking_credit
    (self : in out Context; identity : Guiyom.Window_Identity) is
  begin
    Guiyom.Session.cancel_window_blocking_credit (self, identity);
  end cancel_window_blocking_credit;
  function submit_reserved_blocking_work
    (self : in out Context;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     credit : not null access Boolean; accepted : out Boolean) return Clair.Status.Code is
  begin
    return Guiyom.Session.submit_reserved_blocking_work (self, item, credit, accepted);
  end submit_reserved_blocking_work;
  procedure note_lifecycle_failure
    (self : in out Context; status : Clair.Status.Code) is
  begin
    Guiyom.Session.note_lifecycle_failure_status(self, status);
  end note_lifecycle_failure;

end Guiyom.Session.Widget_Bridge;
