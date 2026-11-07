-- ============================================================================
-- guiyom-display-xcb-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Ada.Real_Time;
with Guiyom.Bindings.XCB;
with Interfaces.C.Strings;
with System;
with System.Address_To_Access_Conversions;
with System.Storage_Elements;

package body Guiyom.Display.XCB.Tester is
  procedure enable_ordinary_menu_for_test (self : in out Context) is
  begin
    self.ordinary_menu_enabled_for_test := True;
  end enable_ordinary_menu_for_test;

  procedure force_legacy_autorepeat_for_test (self : in out Context) is
    use type System.Address;
  begin
    if self.conn /= Guiyom.Bindings.XCB.NULL_CONNECTION then
      raise Program_Error with "Legacy mode must be configured before startup";
    end if;
    self.force_legacy_autorepeat_for_test := True;
  end force_legacy_autorepeat_for_test;

  procedure hold_ordinary_prepare
    (self : in out Context; barrier : aliased in out Ordinary_Prepare_Barrier) is
  begin
    self.pool_mutex.lock;
    if self.ordinary_prepare_barrier_for_test /= null or else
       barrier.state.armed or else barrier.state.entered
    then
      self.pool_mutex.unlock;
      raise Program_Error with "ordinary admission barrier is one-shot";
    end if;
    barrier.state.armed := True;
    self.ordinary_prepare_barrier_for_test := barrier.state'Unchecked_Access;
    self.pool_mutex.unlock;
  end hold_ordinary_prepare;

  function ordinary_prepare_entered (barrier : Ordinary_Prepare_Barrier)
    return Boolean is (barrier.state.entered);
  procedure release_ordinary_prepare (barrier : in out Ordinary_Prepare_Barrier) is
  begin
    barrier.state.release_requested := True;
  end release_ordinary_prepare;
  function ordinary_prepare_completed (barrier : Ordinary_Prepare_Barrier)
    return Boolean is (barrier.state.completed);


  procedure use_manual_native_ingress_for_test (self : in out Context) is
    use type System.Address;
  begin
    if self.backend /= null or else
       self.conn /= Guiyom.Bindings.XCB.NULL_CONNECTION
    then
      raise Program_Error with "manual native fixture must precede startup";
    end if;
    self.manual_native_ingress_for_test := True;
  end use_manual_native_ingress_for_test;

  procedure enqueue_native_button_backlog_for_test
    (self : in out Context; handle : Guiyom.Window_Handle; count : Positive)
  is
    use type Guiyom.Bindings.XCB.Generic_Error_Access;
    snapshot : Guiyom.Display.Resource_Snapshot;
    cookie : Guiyom.Bindings.XCB.Void_Cookie_T;
    error : Guiyom.Bindings.XCB.Generic_Error_Access;
    event : aliased Guiyom.Bindings.XCB.Button_Press_Event_T :=
      (response_type => Guiyom.Bindings.XCB.XCB_BUTTON_PRESS,
       detail => 1, sequence => 0, time => 1, root => 0, event => 0, child => 0,
       root_x => 1, root_y => 1, event_x => 1, event_y => 1,
       state => 0, same_screen => 1, pad0 => 0);
  begin
    if not self.manual_native_ingress_for_test or else self.backend /= null then
      raise Program_Error with "native backlog fixture requires exclusive ingress";
    end if;
    if count > 128 or else not self.snapshot_resource(handle, snapshot) then
      raise Program_Error with "bounded native backlog fixture requires a live resource";
    end if;
    event.event := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(snapshot.native_handle));
    for index in 1 .. count loop
      cookie := Guiyom.Bindings.XCB.xcb_send_event_checked
        (self.conn, 0, event.event, 0, event'Address);
      error := Guiyom.Bindings.XCB.xcb_request_check(self.conn, cookie);
      if error /= null then
        Guiyom.Bindings.XCB.free(error.all'Address);
        raise Program_Error with "native backlog fixture send failed";
      end if;
    end loop;
  end enqueue_native_button_backlog_for_test;

  procedure poll_native_ingress_for_test (self : in out Context) is
  begin
    if not self.manual_native_ingress_for_test or else self.backend /= null then
      raise Program_Error with "native poll fixture requires exclusive ingress";
    end if;
    poll_xcb_events(self'Unchecked_Access, False, False);
  end poll_native_ingress_for_test;

  procedure capture_anchor_input_for_test
    (self : in out Context; handle : Guiyom.Window_Handle;
     pending : out Boolean; revision : out Guiyom.Window_Control.Control_Revision)
  is
    use type Interfaces.Unsigned_64;
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index(Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    self.pool_mutex.lock;
    if self.surface_scale_states(idx).handle /= handle then
      pending := False;
      revision := 0;
    else
      pending := self.surface_scale_states(idx).anchor_input_pending;
      revision := self.surface_scale_states(idx).anchor_input_revision;
    end if;
    self.pool_mutex.unlock;
  end capture_anchor_input_for_test;


  function anchor_with_provenance_for_test
    (anchor : Guiyom.Desktop_Anchor; owner : System.Address;
     generation : Interfaces.Unsigned_64) return Guiyom.Desktop_Anchor
  is
    result : Guiyom.Desktop_Anchor := anchor;
  begin
    result.source_session := owner;
    result.source_generation := generation;
    return result;
  end anchor_with_provenance_for_test;

  function native_root_for_anchor_test (self : Context)
    return Interfaces.Unsigned_32 is
  begin
    return Interfaces.Unsigned_32(self.root_window);
  end native_root_for_anchor_test;


  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;
  use type Interfaces.C.unsigned_char;
  use type Guiyom.Bindings.XCB.Setup_Access;
  use type Guiyom.Bindings.XCB.Screen_Access;
  use type Guiyom.Bindings.XCB.Get_Window_Attributes_Reply_Access;

  procedure require_xcb (self : Guiyom.Display.Context'class) is
  begin
    if self not in Context'class then
      raise Program_Error with
        "Guiyom.Display.XCB.Tester requires an XCB Context";
    end if;
  end require_xcb;

  procedure trigger_executor_fatal_for_test (self : in out Context) is
  begin
    if self.backend = null or else self.backend'terminated then
      raise Program_Error with "XCB backend executor not alive";
    end if;
    self.executor_fatal_requested_for_test := True;
    declare
      status : constant Clair.Status.Code := self.request_processing;
    begin
      if status /= Clair.Status.OK then
        self.executor_fatal_requested_for_test := False;
        raise Program_Error with "Failed to wake XCB executor for fatal probe";
      end if;
    end;
  end trigger_executor_fatal_for_test;

  procedure fail_startup_after_watches_for_test (self : in out Context) is
  begin
    if self.backend /= null then
      raise Program_Error with "XCB startup fault must be armed before start";
    end if;
    self.startup_after_watches_fatal_for_test := True;
  end fail_startup_after_watches_for_test;

  function executor_terminated_for_test (self : Context) return Boolean is
  begin
    return self.backend /= null and then self.backend'terminated;
  end executor_terminated_for_test;

  procedure trigger_backend_loop_error_for_test
    (self : in out Context)
  is
  begin
    if self.backend = null or else self.backend'terminated then
      raise Program_Error with "XCB backend executor not running";
    end if;
    self.backend_loop_error_seen_for_test := False;
    self.backend_loop_failure_requested_for_test := True;
    declare
      status : constant Clair.Status.Code := self.request_processing;
    begin
      if status /= Clair.Status.OK then
        self.backend_loop_failure_requested_for_test := False;
        raise Program_Error with "Failed to wake XCB loop error probe";
      end if;
    end;
  end trigger_backend_loop_error_for_test;

  function backend_loop_error_seen_for_test
    (self : Context) return Boolean
  is
  begin
    return self.backend_loop_error_seen_for_test;
  end backend_loop_error_seen_for_test;

  function cleanup_finished_for_test (self : Context) return Boolean is
  begin
    return self.cleanup_finish_seen_for_test;
  end cleanup_finished_for_test;

  function cleanup_finalize_ok_for_test (self : Context) return Boolean is
  begin
    return self.cleanup_finalize_ok_for_test;
  end cleanup_finalize_ok_for_test;

  procedure hold_after_stop
    (self : in out Context; barrier : aliased in out Exit_Barrier) is
  begin
    if self.exit_barrier_for_test /= null or else barrier.state.entered then
      raise Program_Error with "XCB exit barrier is already armed";
    end if;
    self.exit_barrier_for_test := barrier.state'unchecked_access;
  end hold_after_stop;

  function stop_returned (barrier : Exit_Barrier) return Boolean is
  begin
    return barrier.state.entered;
  end stop_returned;

  procedure release_exit (barrier : in out Exit_Barrier) is
  begin
    barrier.state.release_requested := True;
  end release_exit;

  function exit_completed (barrier : Exit_Barrier) return Boolean is
  begin
    return barrier.state.completed;
  end exit_completed;

  procedure drop_native_resource_for_recovery
    (self : in out Context; handle : Guiyom.Window_Handle)
  is
    status : Clair.Status.Code;
  begin
    if self.manual_native_ingress_for_test and then self.backend = null then
      retire_native_for_recovery_test(self, handle);
      return;
    end if;
    if self.backend = null or else self.backend'terminated or else
       self.recovery_retirement_state_for_test = 1
    then
      raise Program_Error with "XCB recovery retirement executor unavailable";
    end if;
    self.recovery_retirement_handle_for_test := handle;
    self.recovery_retirement_state_for_test := 1;
    status := self.request_processing;
    if status /= Clair.Status.OK then
      -- Retain uncertain in-flight test request; do not cancel owner work.
      raise Program_Error with "XCB recovery retirement wake failed";
    end if;
    for opportunity in 1 .. 5_000 loop
      case self.recovery_retirement_state_for_test is
        when 2 => return;
        when -1 =>
          Ada.Exceptions.Reraise_Occurrence(self.recovery_retirement_error_for_test);
        when others => null;
      end case;
      delay 0.001;
    end loop;
    raise Program_Error with "XCB recovery retirement did not settle";
  end drop_native_resource_for_recovery;

  procedure submit_pointer_projection_for_test
    (self           : in out Context;
     kind           : Pointer_Projection_Kind;
     xid            : Interfaces.C.unsigned;
     handle         : Guiyom.Window_Handle;
     logical_x      : Guiyom.Coord;
     logical_y      : Guiyom.Coord;
     prime_surface  : Boolean;
     surface_width  : Interfaces.C.unsigned_short;
     surface_height : Interfaces.C.unsigned_short;
     accepted       : out Boolean)
  is
    internal_kind : constant Pointer_Projection_Test_Kind :=
      (case kind is
         when Motion_Then_Enter => Pointer_Motion_Then_Enter,
         when Left_Button_Press => Pointer_Left_Button_Press);
  begin
    self.pointer_projection_probe_state.submit
      ((kind           => internal_kind,
        xid            => xid,
        handle         => handle,
        logical_x      => logical_x,
        logical_y      => logical_y,
        prime_surface  => prime_surface,
        surface_width  => surface_width,
        surface_height => surface_height),
       accepted);
    if accepted then
      self.pointer_projection_request_pending_for_test := True;
    end if;
  end submit_pointer_projection_for_test;

  procedure reset_pointer_projection_probe_for_test (self : in out Context) is
  begin
    self.pointer_projection_request_pending_for_test := False;
    self.pointer_projection_probe_state.reset;
  end reset_pointer_projection_probe_for_test;

  procedure capture_pointer_projection_probe_for_test
    (self      : in out Context;
     completed : out Boolean;
     admitted  : out Boolean)
  is
    state : Pointer_Projection_Test_State renames
      self.pointer_projection_probe_state;
  begin
    state.capture (completed, admitted);
  end capture_pointer_projection_probe_for_test;

  function provider_reference_count (owner : Provider_Owner) return Natural is
  begin
    return diagnostic_provider_reference_count (owner);
  end provider_reference_count;

  function provider_live_instance_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_live_instance_count (owner);
  end provider_live_instance_count;

  function provider_initialization_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_initialization_count (owner);
  end provider_initialization_count;

  function provider_finalization_count (owner : Provider_Owner)
  return Natural is
  begin
    return diagnostic_provider_finalization_count (owner);
  end provider_finalization_count;

  function provider_has_fault (owner : Provider_Owner) return Boolean is
  begin
    return diagnostic_provider_has_fault (owner);
  end provider_has_fault;

  procedure reset_provider_diagnostics (owner : in out Provider_Owner) is
  begin
    reset_provider_diagnostics_for_test (owner);
  end reset_provider_diagnostics;

  function backend_task_crash_count (self : Context) return Natural is
  begin
    return self.backend_task_crash_count;
  end backend_task_crash_count;

  function capture_native_realization_diagnostics
    (self : Guiyom.Display.Context'class)
     return Native_Realization_Diagnostics is
  begin
    require_xcb (self);

    declare
      ctx : Context renames Context(self);
    begin
      return
        (show_window_calls       => ctx.show_window_call_count_for_test,
         hide_window_calls       => ctx.hide_window_call_count_for_test,
         successful_map_requests => ctx.map_window_success_count_for_test,
         map_notifications       => ctx.map_notify_count_for_test,
         resolved_map_notifications =>
           ctx.resolved_map_notify_count_for_test,
         realized_publish_attempts =>
           ctx.realized_publish_attempt_count_for_test,
         realized_events_enqueued =>
           ctx.realized_enqueue_count_for_test,
         xcb_watch_callbacks =>
           ctx.xcb_watch_callback_count_for_test,
         raw_events => ctx.raw_event_count_for_test,
         direct_key_releases_enqueued => ctx.direct_key_release_enqueue_count_for_test,
         legacy_repeats_filtered => ctx.legacy_repeat_filtered_count_for_test,
         managed_configure_events =>
           ctx.managed_configure_count_for_test,
         sync_requests => ctx.sync_request_count_for_test,
         sync_counter_updates => ctx.sync_counter_update_count_for_test);
    end;
  end capture_native_realization_diagnostics;

  function native_input_ingress_blocked_for_test
    (self : Context) return Boolean is
  begin
    return self.native_event_ingress_blocked;
  end native_input_ingress_blocked_for_test;

  procedure block_after_realization_publish_for_test
    (self : in out Guiyom.Display.Context'class) is
  begin
    require_xcb (self);

    declare
      ctx : Context renames Context(self);
    begin
      ctx.release_realization_publish_block_for_test := False;
      ctx.realization_publish_block_entered_for_test := False;
      ctx.block_after_realization_publish_for_test   := True;
    end;
  end block_after_realization_publish_for_test;

  function realization_publish_barrier_entered_for_test
    (self : Guiyom.Display.Context'class) return Boolean is
  begin
    require_xcb (self);
    return Context(self).realization_publish_block_entered_for_test;
  end realization_publish_barrier_entered_for_test;

  procedure release_realization_publish_barrier_for_test
    (self : in out Guiyom.Display.Context'class) is
  begin
    require_xcb (self);

    declare
      ctx : Context renames Context(self);
    begin
      -- Set release even if the backend observed the arm flag immediately
      -- before this call.  The next arm resets release to False.
      ctx.block_after_realization_publish_for_test   := False;
      ctx.release_realization_publish_block_for_test := True;
    end;
  end release_realization_publish_barrier_for_test;

  function observe_native_map_state (native_handle : System.Address)
     return Native_Map_State_View
  is
    use type System.Address;

    package XCB_API renames Guiyom.Bindings.XCB;

    screen_number : aliased Interfaces.C.int := 0;
    connection    : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    cookie        : XCB_API.Get_Window_Attributes_Cookie_T;
    reply         : XCB_API.Get_Window_Attributes_Reply_Access := null;
    xid           : Interfaces.C.unsigned;
    result        : Native_Map_State_View := Map_State_Query_Failed;
  begin
    if native_handle = System.NULL_ADDRESS then
      return Map_State_Query_Failed;
    end if;

    begin
      xid := Interfaces.C.unsigned
        (System.Storage_Elements.to_integer (native_handle));
    exception
      when Constraint_Error =>
        return Map_State_Query_Failed;
    end;

    connection := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if connection = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (connection) /= 0
    then
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Map_State_Query_Failed;
    end if;

    cookie := XCB_API.xcb_get_window_attributes (connection, xid);
    reply  := XCB_API.xcb_get_window_attributes_reply
      (connection, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    elsif reply /= null then
      case reply.map_state is
        when 0 =>
          result := Native_Unmapped;
        when 1 =>
          result := Native_Unviewable;
        when 2 =>
          result := Native_Viewable;
        when others =>
          result := Map_State_Query_Failed;
      end case;
    end if;

    if reply /= null then
      XCB_API.free (reply.all'address);
      reply := null;
    end if;
    XCB_API.xcb_disconnect (connection);
    return result;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply /= null then
        XCB_API.free (reply.all'address);
      end if;
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Map_State_Query_Failed;
  end observe_native_map_state;

  function intern_observer_atom
    (connection : Guiyom.Bindings.XCB.Connection;
     name       : String) return Interfaces.C.unsigned
  is
    package XCB_API renames Guiyom.Bindings.XCB;

    use type XCB_API.Intern_Atom_Reply_Access;

    c_name : aliased Interfaces.C.char_array := Interfaces.C.to_c (name);
    cookie : XCB_API.Intern_Atom_Cookie_T;
    reply  : XCB_API.Intern_Atom_Reply_Access := null;
    result : Interfaces.C.unsigned := 0;
  begin
    cookie := XCB_API.xcb_intern_atom
      (connection,
       0,
       Interfaces.C.unsigned_short(name'length),
       c_name (c_name'first)'address);
    reply := XCB_API.xcb_intern_atom_reply
      (connection, cookie, System.NULL_ADDRESS);

    if reply /= null then
      result := reply.atom;
      XCB_API.free (reply.all'address);
      reply := null;
    end if;

    return result;
  exception
    when others =>
      if reply /= null then
        XCB_API.free (reply.all'address);
      end if;
      return 0;
  end intern_observer_atom;

  function observe_native_wm_state (native_handle : System.Address)
     return Native_Wm_State_View
  is
    use type System.Address;

    package XCB_API renames Guiyom.Bindings.XCB;
    package Reply_Conversions is new
      System.Address_To_Access_Conversions
        (XCB_API.Get_Property_Reply_T);
    package Word_Conversions is new
      System.Address_To_Access_Conversions
        (Interfaces.C.unsigned);

    screen_number : aliased Interfaces.C.int := 0;
    connection    : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    value_address : System.Address := System.NULL_ADDRESS;
    wm_state_atom : Interfaces.C.unsigned := 0;
    cookie        : XCB_API.Get_Property_Cookie_T;
    xid           : Interfaces.C.unsigned;
    result        : Native_Wm_State_View := Wm_State_Query_Failed;
  begin
    if native_handle = System.NULL_ADDRESS then
      return Wm_State_Query_Failed;
    end if;

    begin
      xid := Interfaces.C.unsigned
        (System.Storage_Elements.to_integer (native_handle));
    exception
      when Constraint_Error =>
        return Wm_State_Query_Failed;
    end;

    connection := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if connection = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (connection) /= 0
    then
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Wm_State_Query_Failed;
    end if;

    wm_state_atom := intern_observer_atom (connection, "WM_STATE");
    if wm_state_atom = 0 then
      XCB_API.xcb_disconnect (connection);
      return Wm_State_Query_Failed;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => connection,
       delete      => 0,
       window      => xid,
       property    => wm_state_atom,
       data_type   => wm_state_atom,
       long_offset => 0,
       long_length => 2);
    reply_address := XCB_API.xcb_get_property_reply
      (connection, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    elsif reply_address /= System.NULL_ADDRESS then
      declare
        reply : constant Reply_Conversions.Object_Pointer :=
          Reply_Conversions.to_pointer (reply_address);
      begin
        if reply.property_type = 0 or else reply.value_len = 0 then
          result := Wm_State_Absent;
        elsif reply.format /= 32 then
          result := Wm_State_Query_Failed;
        else
          value_address := XCB_API.xcb_get_property_value (reply_address);
          if value_address = System.NULL_ADDRESS then
            result := Wm_State_Query_Failed;
          else
            case Word_Conversions.to_pointer (value_address).all is
              when 0 =>
                result := Wm_State_Withdrawn;
              when 1 =>
                result := Wm_State_Normal;
              when 3 =>
                result := Wm_State_Iconic;
              when others =>
                result := Wm_State_Other;
            end case;
          end if;
        end if;
      end;
    end if;

    if reply_address /= System.NULL_ADDRESS then
      XCB_API.free (reply_address);
      reply_address := System.NULL_ADDRESS;
    end if;
    XCB_API.xcb_disconnect (connection);
    return result;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Wm_State_Query_Failed;
  end observe_native_wm_state;

  function observer_root_window
    (connection    : Guiyom.Bindings.XCB.Connection;
     screen_number : Interfaces.C.int) return Interfaces.C.unsigned
  is
    use type System.Address;

    package XCB_API renames Guiyom.Bindings.XCB;

    setup : XCB_API.Setup_Access;
    iter  : XCB_API.Screen_Iterator_T;
  begin
    if connection = XCB_API.NULL_CONNECTION or else screen_number < 0 then
      return 0;
    end if;

    setup := XCB_API.xcb_get_setup (connection);
    if setup = null then
      return 0;
    end if;

    iter := XCB_API.xcb_setup_roots_iterator (setup);
    for index in 1 .. Integer(screen_number) loop
      if iter.remaining <= 0 then
        return 0;
      end if;
      XCB_API.xcb_screen_next (iter);
    end loop;

    if iter.remaining <= 0 or else iter.data = null then
      return 0;
    end if;

    return iter.data.root;
  end observer_root_window;

  procedure read_observer_cardinal_property
    (connection : Guiyom.Bindings.XCB.Connection;
     window     : Interfaces.C.unsigned;
     property   : Interfaces.C.unsigned;
     known      : out Boolean;
     value      : out Interfaces.Unsigned_32)
  is
    use type System.Address;

    package XCB_API renames Guiyom.Bindings.XCB;
    package Reply_Conversions is new
      System.Address_To_Access_Conversions
        (XCB_API.Get_Property_Reply_T);
    package Word_Conversions is new
      System.Address_To_Access_Conversions
        (Interfaces.C.unsigned);

    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    value_address : System.Address;
    cookie        : XCB_API.Get_Property_Cookie_T;
  begin
    known := False;
    value := 0;
    if property = 0 then
      return;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => connection,
       delete      => 0,
       window      => window,
       property    => property,
       data_type   => 6,
       long_offset => 0,
       long_length => 1);
    reply_address := XCB_API.xcb_get_property_reply
      (connection, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    elsif reply_address /= System.NULL_ADDRESS then
      declare
        reply : constant Reply_Conversions.Object_Pointer :=
          Reply_Conversions.to_pointer (reply_address);
      begin
        if reply.property_type /= 0 and then
           reply.format = 32 and then
           reply.value_len >= 1
        then
          value_address := XCB_API.xcb_get_property_value (reply_address);
          if value_address /= System.NULL_ADDRESS then
            value := Interfaces.Unsigned_32
              (Word_Conversions.to_pointer (value_address).all);
            known := True;
          end if;
        end if;
      end;
    end if;

    if reply_address /= System.NULL_ADDRESS then
      XCB_API.free (reply_address);
    end if;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      known := False;
      value := 0;
  end read_observer_cardinal_property;

  procedure observer_atom_property_contains
    (connection : Guiyom.Bindings.XCB.Connection;
     window     : Interfaces.C.unsigned;
     property   : Interfaces.C.unsigned;
     atom       : Interfaces.C.unsigned;
     known      : out Boolean;
     contains   : out Boolean)
  is
    use type System.Address;

    package XCB_API renames Guiyom.Bindings.XCB;
    package Reply_Conversions is new
      System.Address_To_Access_Conversions
        (XCB_API.Get_Property_Reply_T);
    package Word_Conversions is new
      System.Address_To_Access_Conversions
        (Interfaces.C.unsigned);

    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    value_address : System.Address;
    cookie        : XCB_API.Get_Property_Cookie_T;
  begin
    known    := False;
    contains := False;
    if property = 0 or else atom = 0 then
      return;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => connection,
       delete      => 0,
       window      => window,
       property    => property,
       data_type   => XCB_API.XCB_ATOM_ATOM,
       long_offset => 0,
       long_length => 256);
    reply_address := XCB_API.xcb_get_property_reply
      (connection, cookie, error_address'address);

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
      error_address := System.NULL_ADDRESS;
    elsif reply_address /= System.NULL_ADDRESS then
      declare
        reply : constant Reply_Conversions.Object_Pointer :=
          Reply_Conversions.to_pointer (reply_address);
      begin
        if reply.property_type = 0 then
          known := True;
        elsif reply.format = 32 then
          value_address := XCB_API.xcb_get_property_value (reply_address);
          if reply.value_len = 0 then
            known := True;
          elsif value_address /= System.NULL_ADDRESS then
            for index in 0 .. Natural(reply.value_len) - 1 loop
              declare
                item_address : constant System.Address :=
                  System.Storage_Elements."+"
                    (value_address,
                     System.Storage_Elements.Storage_Offset (index * 4));
              begin
                if Word_Conversions.to_pointer (item_address).all = atom then
                  contains := True;
                  exit;
                end if;
              end;
            end loop;
            known := contains or else reply.bytes_after = 0;
          end if;
        end if;
      end;
    end if;

    if reply_address /= System.NULL_ADDRESS then
      XCB_API.free (reply_address);
    end if;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      known    := False;
      contains := False;
  end observer_atom_property_contains;

  function native_transient_matches
    (self : in out Context; child, parent : Guiyom.Window_Handle) return Boolean
  is
    use type System.Address;
    package API renames Guiyom.Bindings.XCB;
    package Replies is new System.Address_To_Access_Conversions(API.Get_Property_Reply_T);
    package Words is new System.Address_To_Access_Conversions(Interfaces.C.unsigned);
    item, target : Guiyom.Display.Resource_Snapshot;
    expected : Interfaces.C.unsigned := 0;
    reply : System.Address := System.NULL_ADDRESS;
    error : aliased System.Address := System.NULL_ADDRESS;
    result : Boolean := False;
  begin
    if not self.snapshot_resource(child, item) then return False; end if;
    if parent /= Guiyom.NULL_WINDOW_HANDLE then
      if not self.snapshot_resource(parent, target) then return False; end if;
      expected := Interfaces.C.unsigned(System.Storage_Elements.To_Integer(target.native_handle));
    end if;
    reply := API.xcb_get_property_reply
      (self.conn, API.xcb_get_property
        (self.conn, 0, Interfaces.C.unsigned(System.Storage_Elements.To_Integer(item.native_handle)),
         API.XCB_ATOM_WM_TRANSIENT_FOR, API.XCB_ATOM_WINDOW, 0, 1), error'address);
    if error /= System.NULL_ADDRESS then
      API.free(error);
    elsif reply /= System.NULL_ADDRESS then
      declare
        header : constant Replies.Object_Pointer := Replies.To_Pointer(reply);
      begin
        if expected = 0 then
          result := header.property_type = 0;
        elsif header.format = 32 and then header.value_len = 1 and then header.bytes_after = 0 then
          result := Words.To_Pointer(API.xcb_get_property_value(reply)).all = expected;
        end if;
      end;
    end if;
    if reply /= System.NULL_ADDRESS then API.free(reply); end if;
    return result;
  end native_transient_matches;

  function native_modal_hint
    (self : in out Context; child : Guiyom.Window_Handle) return Boolean
  is
    item : Guiyom.Display.Resource_Snapshot;
    known, contains : Boolean;
  begin
    if not self.snapshot_resource(child, item) then return False; end if;
    observer_atom_property_contains
      (self.conn, Interfaces.C.unsigned(System.Storage_Elements.To_Integer(item.native_handle)),
       self.atom_net_wm_state, self.atom_net_wm_state_modal, known, contains);
    return known and then contains;
  end native_modal_hint;

  function capture_native_modal_relation_for_test
    (self   : in out Context;
     child  : Guiyom.Window_Handle;
     parent : Guiyom.Window_Handle) return Native_Modal_Relation_View
  is
    use type System.Address;
    package API renames Guiyom.Bindings.XCB;
    package Replies is new System.Address_To_Access_Conversions
      (API.Get_Property_Reply_T);
    package Words is new System.Address_To_Access_Conversions
      (Interfaces.C.unsigned);
    view : Native_Modal_Relation_View;
    child_resource, parent_resource : Guiyom.Display.Resource_Snapshot;
    reply : System.Address := System.NULL_ADDRESS;
    error : aliased System.Address := System.NULL_ADDRESS;
    attributes : API.Get_Window_Attributes_Reply_Access := null;
  begin
    if not self.snapshot_resource(child, child_resource) or else
       child_resource.native_handle = System.NULL_ADDRESS
    then
      return view;
    end if;
    view.child_xid := Interfaces.C.unsigned
      (System.Storage_Elements.To_Integer(child_resource.native_handle));
    if parent /= Guiyom.NULL_WINDOW_HANDLE and then
       self.snapshot_resource(parent, parent_resource) and then
       parent_resource.native_handle /= System.NULL_ADDRESS
    then
      view.expected_xid := Interfaces.C.unsigned
        (System.Storage_Elements.To_Integer(parent_resource.native_handle));
    end if;

    observer_atom_property_contains
      (self.conn, view.child_xid, self.atom_net_wm_state,
       self.atom_net_wm_state_modal, view.modal_known, view.modal_present);

    reply := API.xcb_get_property_reply
      (self.conn, API.xcb_get_property
        (self.conn, 0, view.child_xid, API.XCB_ATOM_WM_TRANSIENT_FOR,
         API.XCB_ATOM_WINDOW, 0, 1), error'address);
    if error = System.NULL_ADDRESS and then reply /= System.NULL_ADDRESS then
      declare
        header : constant Replies.Object_Pointer := Replies.To_Pointer(reply);
      begin
        if header.property_type = 0 then
          view.transient_known := True;
        elsif header.property_type = API.XCB_ATOM_WINDOW and then
              header.format = 32 and then header.value_len = 1 and then
              header.bytes_after = 0
        then
          view.transient_known := True;
          view.transient_present := True;
          view.transient_xid := Words.To_Pointer
            (API.xcb_get_property_value(reply)).all;
        end if;
      end;
    end if;
    if error /= System.NULL_ADDRESS then
      API.free(error);
      error := System.NULL_ADDRESS;
    end if;
    if reply /= System.NULL_ADDRESS then
      API.free(reply);
      reply := System.NULL_ADDRESS;
    end if;

    attributes := API.xcb_get_window_attributes_reply
      (self.conn, API.xcb_get_window_attributes(self.conn, view.child_xid),
       error'address);
    if error = System.NULL_ADDRESS and then attributes /= null then
      view.map_known := True;
      view.mapped := attributes.map_state /= 0;
    end if;
    if error /= System.NULL_ADDRESS then
      API.free(error);
      error := System.NULL_ADDRESS;
    end if;
    if attributes /= null then
      API.free(attributes.all'address);
      attributes := null;
    end if;
    return view;
  exception
    when others =>
      if error /= System.NULL_ADDRESS then API.free(error); end if;
      if reply /= System.NULL_ADDRESS then API.free(reply); end if;
      if attributes /= null then API.free(attributes.all'address); end if;
      raise;
  end capture_native_modal_relation_for_test;

  function observe_native_ewmh_visibility (native_handle : System.Address)
     return Native_Ewmh_Visibility_View
  is
    use type System.Address;
    use type Interfaces.Unsigned_32;

    package XCB_API renames Guiyom.Bindings.XCB;

    ALL_DESKTOPS : constant Interfaces.Unsigned_32 := 16#FFFF_FFFF#;

    screen_number : aliased Interfaces.C.int := 0;
    connection    : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    root          : Interfaces.C.unsigned := 0;
    xid           : Interfaces.C.unsigned;
    net_wm_state  : Interfaces.C.unsigned;
    hidden_atom   : Interfaces.C.unsigned;
    net_wm_desktop : Interfaces.C.unsigned;
    net_current_desktop : Interfaces.C.unsigned;
    net_showing_desktop : Interfaces.C.unsigned;
    hidden_known  : Boolean;
    hidden        : Boolean;
    window_desktop_known : Boolean;
    window_desktop       : Interfaces.Unsigned_32;
    current_desktop_known : Boolean;
    current_desktop       : Interfaces.Unsigned_32;
    showing_desktop_known : Boolean;
    showing_desktop       : Interfaces.Unsigned_32;
  begin
    if native_handle = System.NULL_ADDRESS then
      return Ewmh_Visibility_Query_Failed;
    end if;

    begin
      xid := Interfaces.C.unsigned
        (System.Storage_Elements.to_integer (native_handle));
    exception
      when Constraint_Error =>
        return Ewmh_Visibility_Query_Failed;
    end;

    connection := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if connection = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (connection) /= 0
    then
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Ewmh_Visibility_Query_Failed;
    end if;

    root := observer_root_window (connection, screen_number);
    if root = 0 then
      XCB_API.xcb_disconnect (connection);
      return Ewmh_Visibility_Query_Failed;
    end if;

    net_wm_state := intern_observer_atom (connection, "_NET_WM_STATE");
    hidden_atom  :=
      intern_observer_atom (connection, "_NET_WM_STATE_HIDDEN");
    net_wm_desktop :=
      intern_observer_atom (connection, "_NET_WM_DESKTOP");
    net_current_desktop :=
      intern_observer_atom (connection, "_NET_CURRENT_DESKTOP");
    net_showing_desktop :=
      intern_observer_atom (connection, "_NET_SHOWING_DESKTOP");

    observer_atom_property_contains
      (connection, xid, net_wm_state, hidden_atom,
       hidden_known, hidden);
    read_observer_cardinal_property
      (connection, xid, net_wm_desktop,
       window_desktop_known, window_desktop);
    read_observer_cardinal_property
      (connection, root, net_current_desktop,
       current_desktop_known, current_desktop);
    read_observer_cardinal_property
      (connection, root, net_showing_desktop,
       showing_desktop_known, showing_desktop);

    XCB_API.xcb_disconnect (connection);
    connection := XCB_API.NULL_CONNECTION;

    if showing_desktop_known and then showing_desktop /= 0 then
      return Ewmh_Showing_Desktop;
    elsif hidden_known and then hidden then
      return Ewmh_Hidden;
    elsif window_desktop_known and then current_desktop_known and then
          window_desktop /= ALL_DESKTOPS and then
          window_desktop /= current_desktop
    then
      return Ewmh_Other_Desktop;
    elsif window_desktop_known and then current_desktop_known then
      return Ewmh_Current_Desktop_Not_Hidden;
    elsif hidden_known then
      return Ewmh_Desktop_Unknown_Not_Hidden;
    else
      return Ewmh_Visibility_Query_Failed;
    end if;
  exception
    when others =>
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return Ewmh_Visibility_Query_Failed;
  end observe_native_ewmh_visibility;

  procedure configure_initial_scale_from_xsettings_for_test
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean) is
  begin
    configure_initial_scale_from_xsettings_data (self, data, length, parsed);
  end configure_initial_scale_from_xsettings_for_test;

  procedure apply_xsettings_scales_from_data_for_test
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean) is
  begin
    apply_xsettings_scales_from_data
      (self, data, length, initial => False, parsed => parsed);
  end apply_xsettings_scales_from_data_for_test;

  function initial_display_scale_source_for_test (self : Context)
  return Initial_Display_Scale_Source_View is
  begin
    case self.initial_display_scale_source is
      when Initial_Display_Scale_Unresolved =>
        return Display_Unresolved_Source;
      when Initial_Display_Scale_XSettings_Gdk =>
        return Display_XSettings_Gdk_Source;
      when Initial_Display_Scale_Default_Fallback =>
        return Display_Default_Fallback_Source;
    end case;
  end initial_display_scale_source_for_test;

  function initial_font_scale_source_for_test (self : Context)
  return Initial_Font_Scale_Source_View is
  begin
    case self.initial_font_scale_source is
      when Initial_Font_Scale_Unresolved =>
        return Font_Unresolved_Source;
      when Initial_Font_Scale_XSettings_Unscaled_DPI =>
        return Font_XSettings_Unscaled_DPI_Source;
      when Initial_Font_Scale_XSettings_Xft_DPI =>
        return Font_XSettings_Xft_DPI_Source;
      when Initial_Font_Scale_Default_Fallback =>
        return Font_Default_Fallback_Source;
    end case;
  end initial_font_scale_source_for_test;

  function initial_scales_for_test (self : Context) return Guiyom.Scale_Set is
  begin
    return self.scales;
  end initial_scales_for_test;

  function creation_physical_pixel_for_test
    (self  : Context;
     value : Integer) return Integer is
  begin
    return to_physical_pixel (self, value);
  end creation_physical_pixel_for_test;

  procedure initialize_surface_scale_state_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scale  : Guiyom.Rational_Scale) is
  begin
    initialize_surface_scale_state
      (self,
       handle,
       (display_scale => scale,
        text_scale_factor => Guiyom.UNIT_SCALE,
        font_scale => scale));
  end initialize_surface_scale_state_for_test;

  procedure initialize_surface_scales_state_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scales : Guiyom.Scale_Set) is
  begin
    initialize_surface_scale_state (self, handle, scales);
  end initialize_surface_scales_state_for_test;

  procedure begin_surface_scale_transition_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scale            : Guiyom.Rational_Scale;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord) is
  begin
    begin_surface_scale_transition
      (self,
       handle,
       (display_scale => scale,
        text_scale_factor => Guiyom.UNIT_SCALE,
        font_scale => scale),
       request_sequence,
       logical_width,
       logical_height);
  end begin_surface_scale_transition_for_test;

  procedure begin_surface_scales_transition_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord) is
  begin
    begin_surface_scale_transition
      (self,
       handle,
       scales,
       request_sequence,
       logical_width,
       logical_height);
  end begin_surface_scales_transition_for_test;

  procedure begin_surface_size_request_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scale            : Guiyom.Rational_Scale;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord) is
  begin
    begin_surface_size_request
      (self,
       handle,
       (display_scale => scale,
        text_scale_factor => Guiyom.UNIT_SCALE,
        font_scale => scale),
       request_sequence,
       logical_width,
       logical_height);
  end begin_surface_size_request_for_test;

  function surface_configure_scale_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Rational_Scale is
  begin
    return surface_configure_scales (self, handle).display_scale;
  end surface_configure_scale_for_test;

  function sequence_has_reached_for_test
    (observed  : Interfaces.Unsigned_32;
     requested : Interfaces.Unsigned_32) return Boolean is
  begin
    return sequence_has_reached (observed, requested);
  end sequence_has_reached_for_test;

  function surface_active_scale_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Guiyom.Rational_Scale
  is
    scale : Guiyom.Rational_Scale;
  begin
    if self.capture_surface_observation_scale (handle, scale) then
      return scale;
    end if;

    declare
      idx : constant Guiyom.Display.Slot_Index :=
        Guiyom.Display.Slot_Index
          (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
    begin
      if self.surface_scale_states(idx).handle = handle then
        return self.surface_scale_states(idx).active_scales.display_scale;
      end if;
    end;

    return Guiyom.UNIT_SCALE;
  end surface_active_scale_for_test;

  function surface_active_scales_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Guiyom.Scale_Set
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    if self.surface_scale_states(idx).handle = handle then
      return self.surface_scale_states(idx).active_scales;
    end if;
    return Guiyom.DEFAULT_SCALE;
  end surface_active_scales_for_test;

  function surface_transition_pending_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Boolean
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    return self.surface_scale_states(idx).handle = handle and then
      self.surface_scale_states(idx).pending_kind /= No_Pending_Configure;
  end surface_transition_pending_for_test;

  function geometry_query_floor_for_test
    (self : Context; handle : Guiyom.Window_Handle)
     return Geometry_Query_Floor_View
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    if self.surface_scale_states(idx).handle /= handle then
      raise Program_Error with "floor test requires a current Surface";
    end if;
    return
      (valid => self.surface_scale_states(idx).geometry_query_floor_valid,
       sequence => self.surface_scale_states(idx).geometry_query_floor);
  end geometry_query_floor_for_test;

  procedure set_geometry_query_floor_for_test
    (self : in out Context; handle : Guiyom.Window_Handle;
     sequence : Interfaces.Unsigned_32)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    self.pool_mutex.lock;
    begin
      if self.surface_scale_states(idx).handle /= handle then
        raise Program_Error with "floor test requires a current Surface";
      end if;
      self.surface_scale_states(idx).geometry_query_floor := sequence;
      self.surface_scale_states(idx).geometry_query_floor_valid := True;
      self.geometry_query_floors_armed := True;
    exception
      when others => self.pool_mutex.unlock; raise;
    end;
    self.pool_mutex.unlock;
  end set_geometry_query_floor_for_test;

  function surface_reconfigure_required_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Boolean
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    return self.surface_scale_states(idx).handle = handle and then
      self.surface_scale_states(idx).reconfigure_required;
  end surface_reconfigure_required_for_test;

  function scale_transition_active_for_test (self : Context) return Boolean is
  begin
    return self.scale_transition_active;
  end scale_transition_active_for_test;

  function scale_transition_target_for_test (self : Context)
  return Guiyom.Rational_Scale is
  begin
    return self.scale_transition_target.display_scale;
  end scale_transition_target_for_test;

  function scale_transition_target_scales_for_test (self : Context)
  return Guiyom.Scale_Set is
  begin
    return self.scale_transition_target;
  end scale_transition_target_scales_for_test;

  procedure prepare_surface_resource_for_test
    (self          : in out Context;
     handle        : Guiyom.Window_Handle;
     native_handle : System.Address;
     width         : Integer;
     height        : Integer)
  is
    lease : Guiyom.Display.Resource_Lease;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "XCB scale-transition fixture requires an active resource";
    end if;

    begin
      Guiyom.Display.set_native_handle (lease, native_handle);
      Guiyom.Display.set_native_size (lease, width, height);
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;
    Guiyom.Display.release (lease);
  end prepare_surface_resource_for_test;

  procedure process_scale_transition_batch_for_test
    (self : in out Context) is
  begin
    process_scale_transition_batch (self'unchecked_access);
  end process_scale_transition_batch_for_test;

  function native_event_delivery_pending_for_test
    (self : Context) return Boolean is
  begin
    return self.native_event_delivery_pending;
  end native_event_delivery_pending_for_test;

  procedure flush_staged_events_for_test (self : in out Context) is
  begin
    flush_staged_xcb_events
      (self'unchecked_access, clear_on_failed => False);
  end flush_staged_events_for_test;

  function native_window_create_count (self : Context) return Natural is
  begin
    return self.native_window_create_count_for_test;
  end native_window_create_count;

  procedure invalidate_auxiliary_role_atom_for_test
    (self : in out Context) is
  begin
    self.atom_net_wm_window_type_utility := 0;
  end invalidate_auxiliary_role_atom_for_test;

  function root_property_is_absent_for_test
    (self     : in out Context;
     property : Interfaces.C.unsigned) return Boolean
  is
    use type System.Address;
    package XCB_API renames Guiyom.Bindings.XCB;
    package Reply_Conversions is new
      System.Address_To_Access_Conversions (XCB_API.Get_Property_Reply_T);
    cookie        : XCB_API.Get_Property_Cookie_T;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    result        : Boolean := False;
  begin
    if self.conn = XCB_API.NULL_CONNECTION or else
       self.root_window = 0 or else
       property = 0
    then
      return False;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => self.conn,
       delete      => 0,
       window      => self.root_window,
       property    => property,
       data_type   => XCB_API.XCB_ATOM_NONE,
       long_offset => 0,
       long_length => 0);
    reply_address := XCB_API.xcb_get_property_reply
      (self.conn, cookie, error_address'address);

    if error_address = System.NULL_ADDRESS and then
       reply_address /= System.NULL_ADDRESS
    then
      declare
        reply : constant Reply_Conversions.Object_Pointer :=
          Reply_Conversions.to_pointer (reply_address);
      begin
        result := reply.property_type = XCB_API.XCB_ATOM_NONE;
      end;
    end if;

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
    end if;
    if reply_address /= System.NULL_ADDRESS then
      XCB_API.free (reply_address);
    end if;
    return result;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      return False;
  end root_property_is_absent_for_test;

  procedure clear_root_usable_area_for_test (self : in out Context)
  is
    use type System.Address;
    package XCB_API renames Guiyom.Bindings.XCB;
    cookie : XCB_API.Void_Cookie_T;
    pragma unreferenced (cookie);
  begin
    if self.conn = XCB_API.NULL_CONNECTION or else self.root_window = 0 then
      raise Program_Error with
        "XCB usable-area fixture cleanup requires an active connection";
    end if;

    cookie := XCB_API.xcb_delete_property
      (self.conn, self.root_window, self.atom_net_current_desktop);
    cookie := XCB_API.xcb_delete_property
      (self.conn, self.root_window, self.atom_net_workarea);
    if XCB_API.xcb_flush (self.conn) <= 0 or else
       not root_property_is_absent_for_test
         (self, self.atom_net_current_desktop) or else
       not root_property_is_absent_for_test
         (self, self.atom_net_workarea)
    then
      raise Program_Error with
        "XCB usable-area fixture failed to restore absent root properties";
    end if;
  end clear_root_usable_area_for_test;

  procedure set_root_usable_area_for_test
    (self            : in out Context;
     current_desktop : Interfaces.Unsigned_32;
     x               : Interfaces.Unsigned_32;
     y               : Interfaces.Unsigned_32;
     width           : Interfaces.Unsigned_32;
     height          : Interfaces.Unsigned_32;
     installed       : out Boolean)
  is
    package XCB_API renames Guiyom.Bindings.XCB;
    use type XCB_API.Generic_Error_Access;
    use type System.Address;
    type Workarea_Words is array (Natural range 0 .. 3)
      of Interfaces.Unsigned_32
    with convention => c;
    desktop : aliased Interfaces.Unsigned_32 := current_desktop;
    workarea : aliased constant Workarea_Words := [x, y, width, height];
    cookie : XCB_API.Void_Cookie_T;
    error  : XCB_API.Generic_Error_Access := null;
    mutation_started : Boolean := False;

    procedure check (label_text : String) is
    begin
      error := XCB_API.xcb_request_check (self.conn, cookie);
      if error /= null then
        XCB_API.free (error.all'address);
        error := null;
        raise Program_Error with label_text;
      end if;
    end check;
  begin
    installed := False;
    if self.conn = XCB_API.NULL_CONNECTION or else self.root_window = 0 then
      raise Program_Error with
        "XCB usable-area fixture requires an active connection";
    end if;

    -- Never overwrite a real window manager's root properties. Deterministic
    -- injection is permitted only on a server where both properties are absent
    -- (for example the dedicated Xvfb acceptance server).
    if not root_property_is_absent_for_test
         (self, self.atom_net_current_desktop) or else
       not root_property_is_absent_for_test
         (self, self.atom_net_workarea)
    then
      return;
    end if;

    cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => XCB_API.XCB_PROP_MODE_REPLACE,
       window    => self.root_window,
       property  => self.atom_net_current_desktop,
       data_type => XCB_API.XCB_ATOM_CARDINAL,
       format    => 32,
       data_len  => 1,
       data      => desktop'address);
    check ("XCB usable-area fixture failed to set current desktop");
    mutation_started := True;

    cookie := XCB_API.xcb_change_property_checked
      (conn      => self.conn,
       mode      => XCB_API.XCB_PROP_MODE_REPLACE,
       window    => self.root_window,
       property  => self.atom_net_workarea,
       data_type => XCB_API.XCB_ATOM_CARDINAL,
       format    => 32,
       data_len  => Interfaces.C.unsigned(Workarea_Words'length),
       data      => workarea'address);
    check ("XCB usable-area fixture failed to set work area");

    if XCB_API.xcb_flush (self.conn) <= 0 then
      raise Program_Error with "XCB usable-area fixture flush failed";
    end if;
    installed := True;
  exception
    when others =>
      if error /= null then
        XCB_API.free (error.all'address);
      end if;
      if mutation_started then
        begin
          clear_root_usable_area_for_test (self);
        exception
          when others =>
            null;
        end;
      end if;
      raise;
  end set_root_usable_area_for_test;

  function observe_native_undecorated_hint
    (native_handle : System.Address) return Boolean
  is
    use type System.Address;
    use type Interfaces.Unsigned_32;
    package XCB_API renames Guiyom.Bindings.XCB;
    type Motif_Words is array (Natural range 0 .. 4)
      of Interfaces.Unsigned_32
    with convention => c;
    package Reply_Conversions is new
      System.Address_To_Access_Conversions (XCB_API.Get_Property_Reply_T);
    package Word_Conversions is new
      System.Address_To_Access_Conversions (Motif_Words);

    screen_number : aliased Interfaces.C.int := 0;
    connection    : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    error_address : aliased System.Address := System.NULL_ADDRESS;
    reply_address : System.Address := System.NULL_ADDRESS;
    value_address : System.Address := System.NULL_ADDRESS;
    atom           : Interfaces.C.unsigned := 0;
    xid            : Interfaces.C.unsigned;
    cookie         : XCB_API.Get_Property_Cookie_T;
    result         : Boolean := False;
  begin
    if native_handle = System.NULL_ADDRESS then
      return False;
    end if;
    begin
      xid := Interfaces.C.unsigned
        (System.Storage_Elements.to_integer (native_handle));
    exception
      when Constraint_Error =>
        return False;
    end;

    connection := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if connection = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (connection) /= 0
    then
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return False;
    end if;

    atom := intern_observer_atom (connection, "_MOTIF_WM_HINTS");
    if atom = 0 then
      XCB_API.xcb_disconnect (connection);
      return False;
    end if;

    cookie := XCB_API.xcb_get_property
      (conn        => connection,
       delete      => 0,
       window      => xid,
       property    => atom,
       data_type   => atom,
       long_offset => 0,
       long_length => 5);
    reply_address := XCB_API.xcb_get_property_reply
      (connection, cookie, error_address'address);

    if error_address = System.NULL_ADDRESS and then
       reply_address /= System.NULL_ADDRESS
    then
      declare
        reply : constant Reply_Conversions.Object_Pointer :=
          Reply_Conversions.to_pointer (reply_address);
      begin
        if reply.property_type = atom and then reply.format = 32 and then
           reply.value_len >= 5
        then
          value_address := XCB_API.xcb_get_property_value (reply_address);
          if value_address /= System.NULL_ADDRESS then
            declare
              words : Motif_Words renames
                Word_Conversions.to_pointer (value_address).all;
            begin
              result :=
                (words(0) and Interfaces.Unsigned_32(2)) /= 0 and then
                words(2) = 0;
            end;
          end if;
        end if;
      end;
    end if;

    if error_address /= System.NULL_ADDRESS then
      XCB_API.free (error_address);
    end if;
    if reply_address /= System.NULL_ADDRESS then
      XCB_API.free (reply_address);
    end if;
    XCB_API.xcb_disconnect (connection);
    return result;
  exception
    when others =>
      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return False;
  end observe_native_undecorated_hint;

  function observe_native_auxiliary_role_hints
    (native_handle : System.Address) return Boolean
  is
    use type System.Address;
    use type Interfaces.Unsigned_32;
    package XCB_API renames Guiyom.Bindings.XCB;

    type WM_Hint_Words is array (Natural range 0 .. 8)
      of Interfaces.Unsigned_32
    with convention => c;
    type One_Atom_Words is array (Natural range 0 .. 0)
      of Interfaces.Unsigned_32
    with convention => c;

    package Reply_Conversions is new
      System.Address_To_Access_Conversions (XCB_API.Get_Property_Reply_T);
    package WM_Hint_Conversions is new
      System.Address_To_Access_Conversions (WM_Hint_Words);
    package One_Atom_Conversions is new
      System.Address_To_Access_Conversions (One_Atom_Words);

    screen_number : aliased Interfaces.C.int := 0;
    connection    : XCB_API.Connection := XCB_API.NULL_CONNECTION;
    xid           : Interfaces.C.unsigned;

    window_type_atom  : Interfaces.C.unsigned := 0;
    utility_atom      : Interfaces.C.unsigned := 0;
    state_atom        : Interfaces.C.unsigned := 0;
    skip_taskbar_atom : Interfaces.C.unsigned := 0;
    skip_pager_atom   : Interfaces.C.unsigned := 0;

    function input_is_rejected return Boolean
    is
      error_address : aliased System.Address := System.NULL_ADDRESS;
      reply_address : System.Address := System.NULL_ADDRESS;
      value_address : System.Address := System.NULL_ADDRESS;
      cookie         : XCB_API.Get_Property_Cookie_T;
      result         : Boolean := False;
    begin
      cookie := XCB_API.xcb_get_property
        (conn        => connection,
         delete      => 0,
         window      => xid,
         property    => XCB_API.XCB_ATOM_WM_HINTS,
         data_type   => XCB_API.XCB_ATOM_WM_HINTS,
         long_offset => 0,
         long_length => 9);
      reply_address := XCB_API.xcb_get_property_reply
        (connection, cookie, error_address'address);

      if error_address = System.NULL_ADDRESS and then
         reply_address /= System.NULL_ADDRESS
      then
        declare
          reply : constant Reply_Conversions.Object_Pointer :=
            Reply_Conversions.to_pointer (reply_address);
        begin
          if reply.property_type = XCB_API.XCB_ATOM_WM_HINTS and then
             reply.format = 32 and then
             reply.value_len >= 2
          then
            value_address := XCB_API.xcb_get_property_value (reply_address);
            if value_address /= System.NULL_ADDRESS then
              declare
                words : WM_Hint_Words renames
                  WM_Hint_Conversions.to_pointer (value_address).all;
              begin
                result :=
                  (words(0) and Interfaces.Unsigned_32(1)) /= 0 and then
                  words(1) = 0;
              end;
            end if;
          end if;
        end;
      end if;

      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      return result;
    exception
      when others =>
        if error_address /= System.NULL_ADDRESS then
          XCB_API.free (error_address);
        end if;
        if reply_address /= System.NULL_ADDRESS then
          XCB_API.free (reply_address);
        end if;
        return False;
    end input_is_rejected;

    function has_utility_type return Boolean
    is
      error_address : aliased System.Address := System.NULL_ADDRESS;
      reply_address : System.Address := System.NULL_ADDRESS;
      value_address : System.Address := System.NULL_ADDRESS;
      cookie         : XCB_API.Get_Property_Cookie_T;
      result         : Boolean := False;
    begin
      cookie := XCB_API.xcb_get_property
        (conn        => connection,
         delete      => 0,
         window      => xid,
         property    => window_type_atom,
         data_type   => XCB_API.XCB_ATOM_ATOM,
         long_offset => 0,
         long_length => 1);
      reply_address := XCB_API.xcb_get_property_reply
        (connection, cookie, error_address'address);

      if error_address = System.NULL_ADDRESS and then
         reply_address /= System.NULL_ADDRESS
      then
        declare
          reply : constant Reply_Conversions.Object_Pointer :=
            Reply_Conversions.to_pointer (reply_address);
        begin
          if reply.property_type = XCB_API.XCB_ATOM_ATOM and then
             reply.format = 32 and then
             reply.value_len = 1
          then
            value_address := XCB_API.xcb_get_property_value (reply_address);
            if value_address /= System.NULL_ADDRESS then
              declare
                words : One_Atom_Words renames
                  One_Atom_Conversions.to_pointer (value_address).all;
              begin
                result := words(0) = Interfaces.Unsigned_32(utility_atom);
              end;
            end if;
          end if;
        end;
      end if;

      if error_address /= System.NULL_ADDRESS then
        XCB_API.free (error_address);
      end if;
      if reply_address /= System.NULL_ADDRESS then
        XCB_API.free (reply_address);
      end if;
      return result;
    exception
      when others =>
        if error_address /= System.NULL_ADDRESS then
          XCB_API.free (error_address);
        end if;
        if reply_address /= System.NULL_ADDRESS then
          XCB_API.free (reply_address);
        end if;
        return False;
    end has_utility_type;

    function skips_taskbar_and_pager return Boolean
    is
      taskbar_known, taskbar_present : Boolean;
      pager_known, pager_present : Boolean;
    begin
      -- An EWMH window manager may insert _NET_WM_STATE_MODAL (or other
      -- atoms) while the window is mapped. Presence, not a fixed two-atom
      -- count or ordering, is the auxiliary role's preservation contract.
      observer_atom_property_contains
        (connection, xid, state_atom, skip_taskbar_atom,
         taskbar_known, taskbar_present);
      observer_atom_property_contains
        (connection, xid, state_atom, skip_pager_atom,
         pager_known, pager_present);
      return taskbar_known and then taskbar_present and then
             pager_known and then pager_present;
    end skips_taskbar_and_pager;

  begin
    if native_handle = System.NULL_ADDRESS then
      return False;
    end if;

    begin
      xid := Interfaces.C.unsigned
        (System.Storage_Elements.to_integer (native_handle));
    exception
      when Constraint_Error =>
        return False;
    end;

    connection := XCB_API.xcb_connect
      (Interfaces.C.Strings.Null_Ptr, screen_number'access);
    if connection = XCB_API.NULL_CONNECTION or else
       XCB_API.xcb_connection_has_error (connection) /= 0
    then
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return False;
    end if;

    window_type_atom := intern_observer_atom (connection, "_NET_WM_WINDOW_TYPE");
    utility_atom :=
      intern_observer_atom (connection, "_NET_WM_WINDOW_TYPE_UTILITY");
    state_atom := intern_observer_atom (connection, "_NET_WM_STATE");
    skip_taskbar_atom :=
      intern_observer_atom (connection, "_NET_WM_STATE_SKIP_TASKBAR");
    skip_pager_atom :=
      intern_observer_atom (connection, "_NET_WM_STATE_SKIP_PAGER");

    if window_type_atom = 0 or else utility_atom = 0 or else
       state_atom = 0 or else skip_taskbar_atom = 0 or else
       skip_pager_atom = 0
    then
      XCB_API.xcb_disconnect (connection);
      return False;
    end if;

    declare
      result : constant Boolean :=
        input_is_rejected and then
        has_utility_type and then
        skips_taskbar_and_pager and then
        observe_native_undecorated_hint (native_handle);
    begin
      XCB_API.xcb_disconnect (connection);
      return result;
    end;
  exception
    when others =>
      if connection /= XCB_API.NULL_CONNECTION then
        XCB_API.xcb_disconnect (connection);
      end if;
      return False;
  end observe_native_auxiliary_role_hints;

  function configure_window_call_count (self : Context) return Natural is
  begin
    return self.configure_window_call_count_for_test;
  end configure_window_call_count;

  function last_configure_mask (self : Context)
  return Interfaces.C.unsigned_short is
  begin
    return self.last_configure_mask_for_test;
  end last_configure_mask;

  function last_configure_x (self : Context) return Interfaces.Integer_32 is
  begin
    return self.last_configure_x_for_test;
  end last_configure_x;

  function last_configure_y (self : Context) return Interfaces.Integer_32 is
  begin
    return self.last_configure_y_for_test;
  end last_configure_y;

  function size_configure_call_count (self : Context) return Natural is
  begin
    return self.size_configure_call_count_for_test;
  end size_configure_call_count;

  function last_size_configure_mask (self : Context)
  return Interfaces.C.unsigned_short is
  begin
    return self.last_size_configure_mask_for_test;
  end last_size_configure_mask;

  function last_size_configure_width (self : Context) return Integer is
  begin
    return self.last_size_configure_width_for_test;
  end last_size_configure_width;

  function last_size_configure_height (self : Context) return Integer is
  begin
    return self.last_size_configure_height_for_test;
  end last_size_configure_height;

  function size_hint_write_count (self : Context) return Natural is
  begin
    return self.size_hint_write_count_for_test;
  end size_hint_write_count;

  function last_size_hint_flags (self : Context)
  return Interfaces.Unsigned_32 is
  begin
    return self.last_size_hint_flags_for_test;
  end last_size_hint_flags;

  function last_size_hint_min_width (self : Context) return Integer is
  begin
    return self.last_size_hint_min_width_for_test;
  end last_size_hint_min_width;

  function last_size_hint_min_height (self : Context) return Integer is
  begin
    return self.last_size_hint_min_height_for_test;
  end last_size_hint_min_height;

  function last_size_hint_max_width (self : Context) return Integer is
  begin
    return self.last_size_hint_max_width_for_test;
  end last_size_hint_max_width;

  function last_size_hint_max_height (self : Context) return Integer is
  begin
    return self.last_size_hint_max_height_for_test;
  end last_size_hint_max_height;

  function malloc (size : Interfaces.C.size_t) return System.Address
  with import, convention => c, external_name => "malloc";

  procedure process_allocated_event_with_injected_failure
    (self               : in out Context;
     catch_event_errors : Boolean;
     raised             : out Boolean;
     released           : out Boolean)
  is
    use type System.Address;

    event_size : constant Interfaces.C.size_t :=
      Interfaces.C.size_t
        (Guiyom.Bindings.XCB.generic_event_t'size / System.Storage_Unit);

    before_count : constant Natural := self.polled_event_free_count_for_test;
    evt_ptr      : constant System.Address := malloc (event_size);
  begin
    if evt_ptr = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.XCB.Tester: malloc failed for test event";
    end if;

    self.fail_next_raw_event_for_test := True;
    raised                            := False;

    begin
      process_polled_event
        (ctx                => self'unchecked_access,
         evt_ptr            => evt_ptr,
         catch_event_errors => catch_event_errors);
    exception
      when others =>
        raised := True;
    end;

    released := self.polled_event_free_count_for_test = before_count + 1;

    if not released then
      Guiyom.Bindings.XCB.free (evt_ptr);
    end if;
  end process_allocated_event_with_injected_failure;

  procedure register_xid_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     handle : Guiyom.Window_Handle) is
  begin
    self.pool_mutex.lock;
    begin
      self.window_map.insert (key => xid, new_item => handle);
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end register_xid_for_test;

  procedure unregister_xid_for_test
    (self : in out Context;
     xid  : Interfaces.C.unsigned) is
  begin
    self.pool_mutex.lock;
    begin
      self.window_map.exclude (xid);
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end unregister_xid_for_test;

  procedure set_display_scale_for_test
    (self  : in out Context;
     scale : Guiyom.Rational_Scale) is
  begin
    Guiyom.validate (scale);
    self.pool_mutex.lock;
    begin
      self.scales.display_scale := scale;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end set_display_scale_for_test;

  procedure process_motion_event_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     x      : Interfaces.C.short;
     y      : Interfaces.C.short;
     queued : out Boolean) is
  begin
    process_motion_event
      (ctx       => self'unchecked_access,
       xid       => xid,
       x         => x,
       y         => y,
       timestamp => 1,
       queued    => queued);
  end process_motion_event_for_test;

  procedure process_button_event_for_test
    (self    : in out Context;
     xid     : Interfaces.C.unsigned;
     x       : Interfaces.C.short;
     y       : Interfaces.C.short;
     detail  : Interfaces.C.unsigned_char;
     pressed : Boolean;
     queued  : out Boolean;
     raw_state : Interfaces.C.unsigned_short := 0) is
  begin
    process_button_event
      (ctx       => self'unchecked_access,
       xid       => xid,
       x         => x,
       y         => y,
       detail    => detail,
       timestamp => 2,
       code      =>
         (if pressed then Guiyom.Bindings.XCB.XCB_BUTTON_PRESS
          else Guiyom.Bindings.XCB.XCB_BUTTON_RELEASE),
       raw_state => raw_state,
       queued    => queued);
  end process_button_event_for_test;

  procedure process_key_event_for_test
    (self      : in out Context;
     xid       : Interfaces.C.unsigned;
     detail    : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     pressed   : Boolean) is
  begin
    publish_key_event
      (ctx       => self'unchecked_access,
       xid       => xid,
       detail    => detail,
       raw_state => raw_state,
       time      => 3,
       code      =>
         (if pressed then Guiyom.Bindings.XCB.XCB_KEY_PRESS
          else Guiyom.Bindings.XCB.XCB_KEY_RELEASE));
  end process_key_event_for_test;

  procedure process_focus_out_event_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle)
  is
    success : Boolean := False;
    event_data : aliased constant Guiyom.Events.Event :=
      (kind        => Guiyom.Events.Focus_Out,
       source      => Guiyom.Events.Native_Input,
       window_id   => handle,
       timestamp   => 0,
       presentation_revision => 0,
       sequence_id => 0,
       others      => <>);
  begin
    process_discrete_event
      (ctx     => self'unchecked_access,
       ev_data => event_data,
       success => success);
    self.alt_state_known       := False;
    self.alt_held_keys         := [others => 0];
    self.xkb_group_state_known := False;
    self.xkb_effective_group   := 0;
  end process_focus_out_event_for_test;

  procedure process_crossing_event_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     kind   : Guiyom.Events.Event_Type;
     queued : out Boolean) is
  begin
    process_crossing_event
      (ctx    => self'unchecked_access,
       xid    => xid,
       kind   => Crossing_Event_Type(kind),
       queued => queued);
  end process_crossing_event_for_test;

  procedure process_configure_event_for_test
    (self          : in out Context;
     xid           : Interfaces.C.unsigned;
     width         : Interfaces.C.unsigned_short;
     height        : Interfaces.C.unsigned_short;
     queued        : out Boolean;
     full_sequence : Interfaces.Unsigned_32 := 0) is
  begin
    process_configure_event
      (ctx           => self'unchecked_access,
       xid           => xid,
       width         => width,
       height        => height,
       full_sequence => full_sequence,
       queued        => queued);
  end process_configure_event_for_test;

  procedure process_destroy_notify_for_test
    (self : in out Context;
     xid  : Interfaces.C.unsigned)
  is
    use type System.Address;

    event_size : constant Interfaces.C.size_t :=
      Interfaces.C.size_t
        (Guiyom.Bindings.XCB.Destroy_Notify_Event_T'size /
         System.Storage_Unit);

    evt_ptr : constant System.Address := malloc (event_size);

    ev : Guiyom.Bindings.XCB.Destroy_Notify_Event_T;
    for ev'address use evt_ptr;
    pragma import (ada, ev);
  begin
    if evt_ptr = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Display.XCB.Tester: malloc failed for DestroyNotify";
    end if;

    ev :=
      (response_type => Guiyom.Bindings.XCB.XCB_DESTROY_NOTIFY,
       pad0          => 0,
       sequence      => 0,
       event         => xid,
       window        => xid);

    process_polled_event
      (ctx                => self'unchecked_access,
       evt_ptr            => evt_ptr,
       catch_event_errors => False);
  end process_destroy_notify_for_test;

  procedure set_sync_counter_for_test
    (self    : in out Context;
     handle  : Guiyom.Window_Handle;
     counter : Interfaces.C.unsigned)
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    self.sync_states(idx).counter_id := counter;
  end set_sync_counter_for_test;

  function sync_counter_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Interfaces.C.unsigned
  is
    idx : constant Guiyom.Display.Slot_Index :=
      Guiyom.Display.Slot_Index
        (Interfaces.Unsigned_64(handle) and 16#FFFF_FFFF#);
  begin
    return self.sync_states(idx).counter_id;
  end sync_counter_for_test;

  function is_synthetic_autorepeat_pair_for_test
    (release_xid    : Interfaces.C.unsigned;
     release_detail : Interfaces.C.unsigned_char;
     release_time   : Interfaces.C.unsigned;
     press_xid      : Interfaces.C.unsigned;
     press_detail   : Interfaces.C.unsigned_char;
     press_time     : Interfaces.C.unsigned) return Boolean
  is
    pending : constant Pending_Key_Release_State :=
      (event  => release_xid,
       detail => release_detail,
       state  => 0,
       time   => release_time,
       others => <>);
    press : constant Guiyom.Bindings.XCB.Key_Press_Event_T :=
      (response_type => Guiyom.Bindings.XCB.XCB_KEY_PRESS,
       detail        => press_detail,
       sequence      => 0,
       time          => press_time,
       root          => 0,
       event         => press_xid,
       child         => 0,
       root_x        => 0,
       root_y        => 0,
       event_x       => 0,
       event_y       => 0,
       state         => 0,
       same_screen   => 1,
       pad0          => 0);
  begin
    return is_synthetic_autorepeat_pair (pending, press);
  end is_synthetic_autorepeat_pair_for_test;

  function modifier_observation_for_test
    (raw_state  : Interfaces.C.unsigned_short;
     alt_known  : Boolean;
     alt_active : Boolean) return Guiyom.Events.Modifier_Observation is
  begin
    return build_modifier_observation
      (raw_state  => raw_state,
       alt_known  => alt_known,
       alt_active => alt_active);
  end modifier_observation_for_test;

  function logical_key_observation_for_test
    (xkb_available : Boolean;
     group_known   : Boolean;
     keysym        : Interfaces.Unsigned_32)
     return Guiyom.Events.Logical_Key_Observation is
  begin
    return build_logical_key_observation
      (xkb_available => xkb_available,
       group_known   => group_known,
       keysym        => keysym);
  end logical_key_observation_for_test;

  function two_alt_keys_preserve_active_state_for_test
    (first  : Interfaces.C.unsigned_char;
     second : Interfaces.C.unsigned_char) return Boolean
  is
    bitmap : Key_Held_Bitmap := [others => 0];
  begin
    set_held_key (bitmap, first, True);
    set_held_key (bitmap, second, True);
    set_held_key (bitmap, first, False);
    return any_held_key (bitmap);
  end two_alt_keys_preserve_active_state_for_test;

  function xkb_per_client_cookie_object_size_for_test return Natural is
  begin
    return diagnostic_xkb_per_client_cookie_object_size;
  end xkb_per_client_cookie_object_size_for_test;

  function xkb_per_client_reply_object_size_for_test return Natural is
  begin
    return diagnostic_xkb_per_client_reply_object_size;
  end xkb_per_client_reply_object_size_for_test;

  function xkb_get_state_cookie_object_size_for_test return Natural is
  begin
    return diagnostic_xkb_get_state_cookie_object_size;
  end xkb_get_state_cookie_object_size_for_test;

  function xkb_get_state_reply_object_size_for_test return Natural is
  begin
    return diagnostic_xkb_get_state_reply_object_size;
  end xkb_get_state_reply_object_size_for_test;

  function query_keymap_cookie_object_size_for_test return Natural is
  begin
    return diagnostic_query_keymap_cookie_object_size;
  end query_keymap_cookie_object_size_for_test;

  function query_keymap_reply_object_size_for_test return Natural is
  begin
    return diagnostic_query_keymap_reply_object_size;
  end query_keymap_reply_object_size_for_test;

  function xkb_state_notify_object_size_for_test return Natural is
  begin
    return diagnostic_xkb_state_notify_object_size;
  end xkb_state_notify_object_size_for_test;

  function xkb_event_sync_enabled_for_test (self : Context) return Boolean is
  begin
    return self.xkb_events_selected;
  end xkb_event_sync_enabled_for_test;

  function xkb_group_state_known_for_test (self : Context) return Boolean is
  begin
    return self.xkb_group_state_known;
  end xkb_group_state_known_for_test;

  function alt_state_known_for_test (self : Context) return Boolean is
  begin
    return self.alt_state_known;
  end alt_state_known_for_test;

  function detectable_autorepeat_for_test (self : Context) return Boolean is
  begin
    return self.detectable_autorepeat;
  end detectable_autorepeat_for_test;


  function exercise_sync_tail_for_test return Sync_Tail_Observations is
    function open_probe (counter : access Interfaces.C.unsigned)
      return System.Address
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_open";
    function value_matches
      (conn : System.Address; counter, low, high : Interfaces.C.unsigned)
      return Interfaces.C.int
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_value";
    function break_probe (conn : System.Address) return Interfaces.C.int
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_break";
    procedure close_probe (conn : System.Address)
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_close";
    ctx : aliased Context;
    counter : aliased Interfaces.C.unsigned := 0;
    connection : System.Address := System.NULL_ADDRESS;
    handle : constant Guiyom.Window_Handle := 16#1_0000_0001#;
    xid : constant Interfaces.C.unsigned := 17;
    result : Sync_Tail_Observations;
    use type System.Address;

    procedure request (low, high : Interfaces.C.unsigned) is
      size : constant Interfaces.C.size_t :=
        Interfaces.C.size_t
          (Guiyom.Bindings.XCB.Client_Message_Event_T'size / System.Storage_Unit);
      ptr : constant System.Address := malloc (size);
      event : Guiyom.Bindings.XCB.Client_Message_Event_T;
      for event'address use ptr;
      pragma import (ada, event);
    begin
      if ptr = System.NULL_ADDRESS then
        raise Storage_Error with "XCB sync probe event allocation failed";
      end if;
      event :=
        (response_type => Guiyom.Bindings.XCB.XCB_CLIENT_MESSAGE,
         format => 32, sequence => 0, window => xid,
         message_type => ctx.wm_protocols,
         data32 => [0 => ctx.atom_net_wm_sync_request, 1 => 0,
                    2 => low, 3 => high, 4 => 0]);
      process_polled_event
        (ctx'unchecked_access, ptr, catch_event_errors => False);
    end request;

    procedure sample (index : Positive; low, high : Interfaces.C.unsigned) is
    begin
      finish_present (ctx, handle);
      result.updates(index) := ctx.sync_counter_update_count_for_test;
      result.values_match := result.values_match and then
        value_matches (connection, counter, low, high) /= 0;
    end sample;

    procedure cleanup is
      owned : constant System.Address := connection;
    begin
      connection := System.NULL_ADDRESS;
      ctx.conn := Guiyom.Bindings.XCB.NULL_CONNECTION;
      if owned /= System.NULL_ADDRESS then
        close_probe (owned);
      end if;
    end cleanup;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    connection := open_probe (counter'access);
    if connection = System.NULL_ADDRESS then
      raise Program_Error with "XCB sync probe connection/counter setup failed";
    end if;
    ctx.conn := connection;
    ctx.sync_supported := True;
    ctx.wm_protocols := 31;
    ctx.atom_net_wm_sync_request := 32;
    ctx.window_map.insert (xid, handle);
    ctx.sync_states(1).counter_id := counter;
    for frame in 1 .. 1_000 loop
      finish_present (ctx, handle);
    end loop;
    sample (1, 0, 0);
    request (0, 0);
    sample (2, 0, 0);
    for frame in 1 .. 1_000 loop
      finish_present (ctx, handle);
    end loop;
    sample (3, 0, 0);
    request (0, 0);
    sample (4, 0, 0);
    request (41, 2);
    request (42, 3);
    sample (5, 42, 3);
    sample (6, 42, 3);
    request (43, 4);
    release_sync_counter (ctx, handle);
    result.reset_clears_request :=
      ctx.sync_states(1).counter_id = 0 and then
      ctx.sync_states(1).val_lo = 0 and then
      ctx.sync_states(1).val_hi = 0 and then
      not ctx.sync_states(1).request_pending;
    cleanup;

    -- A fresh test-owned connection provides a real transport failure without
    -- injecting a production hook or retrying a failed native operation.
    connection := open_probe (counter'access);
    if connection = System.NULL_ADDRESS then
      raise Program_Error with "XCB sync fault probe setup failed";
    end if;
    ctx.conn := connection;
    ctx.sync_states(1).counter_id := counter;
    request (44, 5);
    if break_probe (connection) /= 0 then
      raise Program_Error with "XCB sync fault probe transport shutdown failed";
    end if;
    begin
      finish_present (ctx, handle);
    exception
      when error : Program_Error =>
        if Ada.Exceptions.Exception_Message (error) /=
          "Failed to flush to X Server."
        then
          raise;
        end if;
        result.flush_failure_preserves_request :=
          ctx.sync_states(1).request_pending and then
          ctx.sync_states(1).val_lo = 44 and then
          ctx.sync_states(1).val_hi = 5;
    end;
    cleanup;
    return result;
  exception
    when others =>
      cleanup;
      raise;
  end exercise_sync_tail_for_test;

  function wm_atom_initialization_for_test return WM_Atom_Observations is
    function open_probe (counter : access Interfaces.C.unsigned)
      return System.Address
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_open";
    procedure close_probe (conn : System.Address)
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_close";
    function break_probe (conn : System.Address) return Interfaces.C.int
      with import, convention => c,
           external_name => "guiyom_xcb_sync_probe_break";
    function check_name
      (conn : System.Address; atom : Interfaces.C.unsigned;
       name : System.Address; length : Interfaces.C.size_t)
      return Interfaces.C.int
      with import, convention => c,
           external_name => "guiyom_xcb_probe_atom_name";
    ctx : Context;
    counter : aliased Interfaces.C.unsigned;
    connection : System.Address := System.NULL_ADDRESS;
    type Atom_Values is array (1 .. 15) of Interfaces.C.unsigned;
    function values return Atom_Values is
      ([
        ctx.wm_protocols,
        ctx.wm_delete_window,
        ctx.atom_net_wm_state,
        ctx.atom_net_wm_state_modal,
        ctx.atom_net_wm_state_skip_taskbar,
        ctx.atom_net_wm_state_skip_pager,
        ctx.atom_net_wm_window_type,
        ctx.atom_net_wm_window_type_utility,
        ctx.atom_net_active_window,
        ctx.atom_net_wm_user_time,
        ctx.atom_net_workarea,
        ctx.atom_net_current_desktop,
        ctx.atom_motif_wm_hints,
        ctx.atom_net_wm_sync_request,
        ctx.atom_net_wm_sync_request_counter]);
    before : Atom_Values;
    result : WM_Atom_Observations;
    started : Ada.Real_Time.Time;
    use type System.Address;
    failed : Boolean := False;
    procedure expect (atom : Interfaces.C.unsigned; name : String) is
    begin
      result.valid := result.valid and then atom /= 0 and then
        check_name (connection, atom, name(name'first)'address,
                    Interfaces.C.size_t(name'length)) /= 0;
    end expect;
    procedure cleanup is
      owned : constant System.Address := connection;
    begin
      connection := System.NULL_ADDRESS;
      ctx.conn := System.NULL_ADDRESS;
      if owned /= System.NULL_ADDRESS then close_probe (owned); end if;
    end cleanup;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    connection := open_probe (counter'access);
    if connection = System.NULL_ADDRESS then
      raise Program_Error with "XCB atom probe setup failed";
    end if;
    ctx.conn := connection;
    for supported in reverse Boolean loop
      ctx.sync_supported := supported;
      started := Ada.Real_Time.Clock;
      initialize_wm_atoms (ctx);
      result.seconds(supported) := Ada.Real_Time.To_Duration
        (Ada.Real_Time."-" (Ada.Real_Time.Clock, started));
      expect (ctx.wm_protocols, "WM_PROTOCOLS");
      expect (ctx.wm_delete_window, "WM_DELETE_WINDOW");
      expect (ctx.atom_net_wm_state, "_NET_WM_STATE");
      expect (ctx.atom_net_wm_state_modal, "_NET_WM_STATE_MODAL");
      expect (ctx.atom_net_wm_state_skip_taskbar, "_NET_WM_STATE_SKIP_TASKBAR");
      expect (ctx.atom_net_wm_state_skip_pager, "_NET_WM_STATE_SKIP_PAGER");
      expect (ctx.atom_net_wm_window_type, "_NET_WM_WINDOW_TYPE");
      expect (ctx.atom_net_wm_window_type_utility, "_NET_WM_WINDOW_TYPE_UTILITY");
      expect (ctx.atom_net_active_window, "_NET_ACTIVE_WINDOW");
      expect (ctx.atom_net_wm_user_time, "_NET_WM_USER_TIME");
      expect (ctx.atom_net_workarea, "_NET_WORKAREA");
      expect (ctx.atom_net_current_desktop, "_NET_CURRENT_DESKTOP");
      expect (ctx.atom_motif_wm_hints, "_MOTIF_WM_HINTS");
      if supported then
        expect (ctx.atom_net_wm_sync_request, "_NET_WM_SYNC_REQUEST");
        expect (ctx.atom_net_wm_sync_request_counter, "_NET_WM_SYNC_REQUEST_COUNTER");
      else
        result.valid := result.valid and then ctx.atom_net_wm_sync_request = 0 and then
          ctx.atom_net_wm_sync_request_counter = 0;
      end if;
    end loop;
    before := values;
    if break_probe (connection) /= 0 then
      raise Program_Error with "XCB atom probe transport shutdown failed";
    end if;
    begin
      initialize_wm_atoms (ctx);
    exception
      when error : Guiyom.Display.External_Failure =>
        if Ada.Exceptions.Exception_Message(error) /=
          "XCB IO Error: Connection lost or invalid reply [Atom: 'WM_PROTOCOLS']"
        then
          raise;
        end if;
        failed := True;
    end;
    result.valid := result.valid and then failed and then values = before;
    cleanup;
    return result;
  exception
    when others => cleanup; raise;
  end wm_atom_initialization_for_test;

end Guiyom.Display.XCB.Tester;
