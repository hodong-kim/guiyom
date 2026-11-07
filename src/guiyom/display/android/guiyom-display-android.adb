-- ============================================================================
-- guiyom-display-android.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Display_Commands.Channel;
with Interfaces.C;
with Ada.Unchecked_Deallocation;
with Ada.Unchecked_Conversion;
with Guiyom.Events;
with Clair.Status;
with Clair.Log;
with Ada.Exceptions;

package body Guiyom.Display.Android is

  use type Guiyom.Display_Channels.Bundle_Access;

  use type Clair.Status.Code;
  use type Guiyom.Display_Commands.Command_Access;

  -----------------------------------------------------------------------------
  -- Import C Glue Functions
  -----------------------------------------------------------------------------
  function glue_init return System.Address;
  pragma import (c, glue_init, "guiyom_android_init");

  procedure glue_finalize (ctx : System.Address);
  pragma import (c, glue_finalize, "guiyom_android_finalize");

  function glue_poll_events (ctx : System.Address) return Interfaces.C.int;
  pragma import (c, glue_poll_events, "guiyom_android_poll_events");

  procedure glue_flush
    (ctx    : System.Address;
     pixels : System.Address;
     w : Interfaces.C.int;
     h : Interfaces.C.int);
  pragma import (c, glue_flush, "guiyom_android_flush");

  -----------------------------------------------------------------------------
  -- Helper & Task
  -----------------------------------------------------------------------------
  procedure process_commands (ctx : Context_Access)
  is
    cmd              : Guiyom.Display_Commands.Command_Access;
    found            : Boolean;
    execution_failed : Boolean;
    execution_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if ctx = null or else ctx.channels = null or else
       ctx.channels.control_consumer = null
    then
      return;
    end if;

    loop
      Guiyom.Display_Commands.Channel.get
        (ctx.channels.control_consumer.all, cmd, found);
      exit when not found;

      if cmd /= null then
        Guiyom.Display.Command_Execution.execute_and_release
          (cmd, ctx.all, execution_failed, execution_error);
        if execution_failed then
          Clair.Log.error
            ("Android Display Error: Command execution failed - " &
             Ada.Exceptions.exception_information (execution_error));
        end if;
      end if;
    end loop;
  end process_commands;

  task body Backend_Task is
    ctx       : constant Context_Access := parent;
    has_event : Interfaces.C.int;
    pragma unreferenced (has_event);
  begin
    accept start;
    ctx.native_c_ctx := glue_init;

    loop
      select
        accept stop;
        exit;
      else
        process_commands (ctx);
        exit when ctx.shutdown_requested;

        ctx.process_pending_presents;
        ctx.flush_pending_events;

        has_event := glue_poll_events (ctx.native_c_ctx);
      end select;
    end loop;

    if ctx.native_c_ctx /= System.NULL_ADDRESS then
      glue_finalize (ctx.native_c_ctx);
      ctx.native_c_ctx := System.NULL_ADDRESS;
    end if;
  end Backend_Task;

  -----------------------------------------------------------------------------
  -- [C Glue Callbacks] Async Surface Handshake Integration
  -----------------------------------------------------------------------------
  procedure on_surface_created
    (ctx_ptr    : System.Address;
     native_win : System.Address)
  with export, convention => c, external_name => "guiyom_on_surface_created";

  procedure on_surface_created
    (ctx_ptr    : System.Address;
     native_win : System.Address)
  is
    function to_ctx is new Ada.Unchecked_Conversion
      (System.Address, Context_Access);
    ctx : constant Context_Access := to_ctx (ctx_ptr);
  begin
    if ctx /= null
      and then ctx.channels /= null
      and then ctx.channels.event_queue /= null
      and then ctx.main_window_handle /= Guiyom.NULL_WINDOW_HANDLE
    then
      declare
        lease   : Guiyom.Display.Resource_Lease;
        ev      : aliased constant Guiyom.Events.Event
                := (kind        => Guiyom.Events.Window_Realized,
                    window_id   => ctx.main_window_handle,
                    timestamp   => 0,
                    presentation_revision => 0,
                    sequence_id => 0,
                    others      => <>);
        success : Boolean;
        status  : Clair.Status.Code;
      begin
        ctx.acquire_resource_lease (ctx.main_window_handle, lease);
        if Guiyom.Display.is_valid (lease) then
          Guiyom.Display.set_native_handle (lease, native_win);
          Guiyom.Display.release (lease);
        end if;

        status := Guiyom.Events.Queue.enqueue
          (ctx.channels.event_queue.all, ev, success);
        if status /= Clair.Status.OK or else not success then
          ctx.defer_window_event (ctx.main_window_handle, ev);
        end if;
      end;
    end if;
  end on_surface_created;

  procedure on_surface_redraw_needed (ctx_ptr : System.Address)
  with export,
       convention => c,
       external_name => "guiyom_on_surface_redraw_needed";

  procedure on_surface_redraw_needed (ctx_ptr : System.Address)
  is
    function to_ctx is new Ada.Unchecked_Conversion
      (System.Address, Context_Access);
    ctx     : constant Context_Access := to_ctx (ctx_ptr);
    success : Boolean;
    status  : Clair.Status.Code;
  begin
    if ctx /= null
      and then ctx.channels /= null
      and then ctx.channels.event_queue /= null
      and then ctx.main_window_handle /= Guiyom.NULL_WINDOW_HANDLE
    then
      declare
        ev      : aliased constant Guiyom.Events.Event
                := (kind        => Guiyom.Events.Window_Redraw_Needed,
                    window_id   => ctx.main_window_handle,
                    timestamp   => 0,
                    presentation_revision => 0,
                    sequence_id => 0,
                    others      => <>);
      begin
        status := Guiyom.Events.Queue.enqueue
          (ctx.channels.event_queue.all, ev, success);
        if status /= Clair.Status.OK or else not success then
          ctx.defer_window_event (ctx.main_window_handle, ev);
        end if;
      end;
    end if;
  end on_surface_redraw_needed;

  -----------------------------------------------------------------------------
  -- Implementation
  -----------------------------------------------------------------------------
  overriding function query_initial_typography (self : in out Context)
  return Guiyom.Display.Initial_Typography_Observation
  is
    pragma unreferenced (self);
  begin
    -- This backend currently defines logical typography at factor one,
    -- independently of native raster density. No platform text factor is
    -- currently observed; this explicit policy is also used before creation.
    return
      (status            => Guiyom.Display.Initial_Typography_Ready,
       text_scale_factor => Guiyom.UNIT_SCALE);
  end query_initial_typography;

  overriding procedure startup_backend (self : in out Context) is
  begin
    if self.backend_task = null then
      self.shutdown_requested := False;
      self.backend_task       := new Backend_Task (self'unchecked_access);
      self.backend_task.start;
    end if;
  end startup_backend;

  overriding procedure shutdown_backend (self : in out Context)
  is
    procedure free_task is new Ada.Unchecked_Deallocation
      (Backend_Task, Backend_Task_Access);
  begin
    if self.backend_task /= null then
      if not self.backend_task.all'terminated then
        self.backend_task.stop;
      end if;

      free_task (self.backend_task);
    end if;

  end shutdown_backend;

  overriding function create_window
    (self                : in out Context;
     attempt : Guiyom.Display.Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
  return Guiyom.Display.Native_Creation_Outcome
  is
    handle : constant Guiyom.Window_Handle := attempt.handle;
    pragma unreferenced (title);
    width  : constant Integer := Integer(initial_client_size.width);
    height : constant Integer := Integer(initial_client_size.height);
    lease  : Guiyom.Display.Resource_Lease;
  begin
    if not Guiyom.Display.supports_creation_policy
      (self.get_native_window_capabilities, policy)
    then
      raise Program_Error with
        "Guiyom.Display: unsupported Window creation policy reached backend";
    end if;

    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      raise Program_Error with
        "Guiyom.Display.Android: create_window requires a valid handle.";
    end if;

    begin
      Guiyom.Display.create_renderer (lease, width, height);
      Guiyom.Display.set_native_size (lease, width, height);
    exception
      when others =>
        Guiyom.Display.release (lease);
        raise;
    end;

    Guiyom.Display.release (lease);

    self.main_window_handle := handle;
    return Guiyom.Display.Creation_Accepted_Pending;
  end create_window;

  overriding procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                       := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is
    pragma unreferenced (is_modal, parent_handle, activation_mode);
  begin
    if Guiyom.Window_Control.Control_Revision'Pos(input_revision) /= 0 then
      raise Program_Error with "backend does not support anchored input admission";
    end if;
    -- Android owns native surface visibility through the Activity lifecycle.
    -- The backend still validates that the logical operation targets its
    -- single registered window.
    if handle /= self.main_window_handle then
      raise Program_Error with
        "Guiyom.Display.Android: show_window requires the main window handle.";
    end if;
  end show_window;

  overriding procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0)
  is
    pragma unreferenced (self, handle, timestamp);
  begin
    raise Program_Error with
      "Guiyom.Display.Android: active-focus request is unsupported";
  end request_active_focus;

  overriding procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address)
  is
    pragma unreferenced (device_context);
    lease : Guiyom.Display.Resource_Lease;
  begin
    if self.main_window_handle /= Guiyom.NULL_WINDOW_HANDLE then
      self.acquire_resource_lease (self.main_window_handle, lease);
      if Guiyom.Display.is_valid (lease) then
        if Guiyom.Display.native_handle (lease) = native_handle then
          Guiyom.Display.set_native_handle (lease, System.NULL_ADDRESS);
        end if;
        Guiyom.Display.release (lease);
      end if;
      self.main_window_handle := Guiyom.NULL_WINDOW_HANDLE;
    end if;
  end destroy_native_window;

  overriding procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index)
  is
    lease : Guiyom.Display.Resource_Lease;
    frame : Guiyom.Display.Resource_Frame_Snapshot;
  begin
    self.acquire_resource_lease (handle, lease);
    if not Guiyom.Display.is_valid (lease) then
      return;
    end if;

    frame := Guiyom.Display.snapshot_present_frame (lease, buffer_idx);
    if not frame.valid then
      Guiyom.Display.release (lease);
      return;
    end if;

    glue_flush
      (self.native_c_ctx,
       frame.pixels,
       Interfaces.C.int(frame.width),
       Interfaces.C.int(frame.height));

    Guiyom.Display.release (lease);

    if self.has_deferred_resources then
      self.cleanup_deferred_resources;
    end if;
  end present;

  overriding function get_fd (self : Context) return Clair.IO.Descriptor is
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  overriding procedure request_shutdown (self : in out Context) is
  begin
    self.shutdown_requested := True;
  end request_shutdown;

end Guiyom.Display.Android;
