with Ada.Exceptions;
-- ============================================================================
-- guiyom-display.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands.Channel;
with Guiyom.Display.Resource_Pool;
with Guiyom.Display.Present_Slot;
with Guiyom.Protocol.Window_Control;
with Clair.Log;
with Clair.Status;

package body Guiyom.Display is



  use type Guiyom.Display_Channels.Bundle_Access;
  use type Terminal_Failure_Storage.Control_Access;

  use type Guiyom.Renderer_Factory.Factory_Access;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Protocol.Window_Control.Surface_Configuration;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Text_Input.Offset;
  use type Guiyom.Text_Input.Status;
  use type Clair.Status.Code;
  use type System.Address;

  protected body Terminal_Failure_Control is

    procedure publish (code : Integer; is_new : out Boolean) is
    begin
      is_new := False;
      if value.pending then
        return;
      end if;

      value.valid   := True;
      value.pending := True;
      if value.generation = Interfaces.Unsigned_64'last then
        generation_exhausted := True;
      else
        value.generation := value.generation + 1;
      end if;
      value.code := code;
      is_new     := True;
    end publish;

    procedure acknowledge (generation : Interfaces.Unsigned_64) is
    begin
      if not generation_exhausted and then value.pending and then
         value.generation = generation
      then
        value.pending := False;
      end if;
    end acknowledge;

    function snapshot return Terminal_Failure_Snapshot is
    begin
      return value;
    end snapshot;

  end Terminal_Failure_Control;

  procedure prepare_control_storage (self : in out Context) is
  begin
    Terminal_Failure_Storage.acquire (self.terminal_failure);
  end prepare_control_storage;

  procedure record_terminal_failure
    (self   : in out Context;
     code   : Integer;
     is_new : out Boolean) is
  begin
    if self.terminal_failure.value = null then
      raise Program_Error with "Guiyom.Display: terminal storage is not prepared";
    end if;
    self.terminal_failure.value.publish (code, is_new);
  end record_terminal_failure;

  function get_terminal_failure (self : Context)
  return Terminal_Failure_Snapshot is
  begin
    if self.terminal_failure.value = null then
      return (others => <>);
    end if;
    return self.terminal_failure.value.snapshot;
  end get_terminal_failure;

  procedure acknowledge_terminal_failure
    (self       : in out Context;
     generation : Interfaces.Unsigned_64) is
  begin
    if self.terminal_failure.value /= null then
      self.terminal_failure.value.acknowledge (generation);
    end if;
  end acknowledge_terminal_failure;

  procedure publish_native_text_terminal_failure
    (self   : in out Context'class;
     status : Clair.Status.Code)
  is
    is_new        : Boolean := False;
    notify_status : Clair.Status.Code := Clair.Status.OK;
  begin
    Guiyom.Display.record_terminal_failure
      (self, Integer (status), is_new);
    if is_new and then self.channels /= null and then
       self.channels.event_queue /= null
    then
      begin
        notify_status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
        if notify_status /= Clair.Status.OK then
          Clair.Log.error
            ("Guiyom.Display: native text terminal failure signal failed");
        end if;
      exception
        when others =>
          Clair.Log.error
            ("Guiyom.Display: native text terminal failure notification raised");
      end;
    end if;
  exception
    when others =>
      -- This routine is itself a foreign-boundary failure sink. Never unwind
      -- through the native callback merely because diagnostics publication
      -- encountered a secondary failure.
      Clair.Log.error
        ("Guiyom.Display: native text terminal failure publication raised");
  end publish_native_text_terminal_failure;

  procedure bind_native_text_commit_ingress
    (self     : in out Context'class;
     owner    : System.Address;
     callback : Native_Text_Commit_Callback) is
  begin
    if owner = System.NULL_ADDRESS or else callback = null then
      raise Program_Error with
        "Guiyom.Display: invalid native text ingress binding";
    end if;

    if self.native_text_callback /= null or else
       self.native_text_owner /= System.NULL_ADDRESS
    then
      raise Program_Error with
        "Guiyom.Display: native text ingress already bound";
    end if;

    self.native_text_owner    := owner;
    self.native_text_callback := callback;
  end bind_native_text_commit_ingress;

  function submit_native_text_commit
    (self      : in out Context'class;
     window_id : Guiyom.Window_Handle;
     text      : String) return Boolean is
  begin
    if window_id = Guiyom.NULL_WINDOW_HANDLE or else
       text'length = 0 or else
       Guiyom.Text_Input.Offset(text'length) >
         Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES or else
       self.native_text_owner = System.NULL_ADDRESS or else
       self.native_text_callback = null
    then
      return False;
    end if;

    begin
      return self.native_text_callback
        (owner          => self.native_text_owner,
         source_display => self'address,
         window_id      => window_id,
         text           => text);
    exception
      when Storage_Error =>
        -- Allocation exhaustion is an explicit recoverable resource failure;
        -- the trusted callback must leave editor state coherent.
        return False;
      when Program_Error =>
        publish_native_text_terminal_failure
          (self, Clair.Status.CONTRACT_VIOLATION);
        return False;
      when others =>
        publish_native_text_terminal_failure
          (self, Clair.Status.INTERNAL_ERROR);
        return False;
    end;
  end submit_native_text_commit;

  procedure bind_native_text_transaction_ingress
    (self    : in out Context'class;
     capture : Native_Text_Target_Capture_Callback;
     apply   : Native_Text_Transaction_Callback) is
  begin
    if self.native_text_owner = System.NULL_ADDRESS or else
       capture = null or else apply = null
    then
      raise Program_Error with
        "Guiyom.Display: invalid native text transaction binding";
    end if;

    if self.native_text_capture_callback /= null or else
       self.native_text_apply_callback /= null
    then
      raise Program_Error with
        "Guiyom.Display: native text transaction ingress already bound";
    end if;

    self.native_text_capture_callback := capture;
    self.native_text_apply_callback   := apply;
  end bind_native_text_transaction_ingress;

  function capture_native_text_target
    (self              : in out Context'class;
     window_id         : Guiyom.Window_Handle;
     target_generation : out Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status is
  begin
    target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
    snapshot          := (others => <>);
    if window_id = Guiyom.NULL_WINDOW_HANDLE or else
       self.native_text_owner = System.NULL_ADDRESS or else
       self.native_text_capture_callback = null
    then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    begin
      declare
        accepted : constant Guiyom.Text_Input.Status := self.native_text_capture_callback
          (owner             => self.native_text_owner,
           source_display    => self'address,
           window_id         => window_id,
           target_generation => target_generation,
           snapshot          => snapshot);
      begin
        if accepted /= Guiyom.Text_Input.Applied then
          target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
          snapshot          := (others => <>);
          return accepted;
        end if;

        if target_generation = NO_NATIVE_TEXT_TARGET_TOKEN or else
           snapshot.revision = Guiyom.Text_Input.NO_REVISION or else
           snapshot.revision = Guiyom.Text_Input.Revision'Last or else
           snapshot.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
           not Guiyom.Text_Input.snapshot_mapping_valid (snapshot)
        then
          publish_native_text_terminal_failure
            (self, Clair.Status.CONTRACT_VIOLATION);
          target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
          snapshot          := (others => <>);
          return Guiyom.Text_Input.External_Failure;
        end if;

        return Guiyom.Text_Input.Applied;
      end;
    exception
      when Storage_Error =>
        target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
        snapshot          := (others => <>);
        return Guiyom.Text_Input.Resource_Limited;
      when Program_Error =>
        publish_native_text_terminal_failure
          (self, Clair.Status.CONTRACT_VIOLATION);
        target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
        snapshot          := (others => <>);
        return Guiyom.Text_Input.External_Failure;
      when others =>
        publish_native_text_terminal_failure
          (self, Clair.Status.INTERNAL_ERROR);
        target_generation := NO_NATIVE_TEXT_TARGET_TOKEN;
        snapshot          := (others => <>);
        return Guiyom.Text_Input.External_Failure;
    end;
  end capture_native_text_target;

  function submit_native_text_transaction
    (self              : in out Context'class;
     window_id         : Guiyom.Window_Handle;
     target_generation : Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status
  is
    shape : Guiyom.Text_Input.Status;
  begin
    if window_id = Guiyom.NULL_WINDOW_HANDLE or else
       target_generation = NO_NATIVE_TEXT_TARGET_TOKEN or else
       self.native_text_owner = System.NULL_ADDRESS or else
       self.native_text_apply_callback = null
    then
      return Guiyom.Text_Input.Stale_Activation;
    end if;
    shape := Guiyom.Text_Input.validate_transaction_shape (transaction);
    if shape /= Guiyom.Text_Input.Applied then
      return shape;
    end if;

    return self.native_text_apply_callback
      (owner             => self.native_text_owner,
       source_display    => self'address,
       window_id         => window_id,
       target_generation => target_generation,
       transaction       => transaction);
  exception
    when Storage_Error =>
      return Guiyom.Text_Input.Resource_Limited;
    when Program_Error =>
      publish_native_text_terminal_failure
        (self, Clair.Status.CONTRACT_VIOLATION);
      return Guiyom.Text_Input.External_Failure;
    when others =>
      publish_native_text_terminal_failure
        (self, Clair.Status.INTERNAL_ERROR);
      return Guiyom.Text_Input.External_Failure;
  end submit_native_text_transaction;

  protected body Surface_Configuration_Gate is

    procedure initialize
      (configuration : Guiyom.Protocol.Window_Control.Surface_Configuration) is
    begin
      Guiyom.Protocol.Window_Control.validate (configuration);
      current_revision      := configuration.revision;
      current_configuration := configuration;
      last_retry_revision    :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      pending_retry_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      frame_revisions :=
        [others =>
           Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION];
      current_target_generation :=
        Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
      frame_target_generations :=
        [others => Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION];
      presenting_frames := [others => False];
    end initialize;

    procedure publish
      (candidate : Guiyom.Protocol.Window_Control.Surface_Configuration) is
    begin
      Guiyom.Protocol.Window_Control.validate (candidate);
      if candidate.revision =
           Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION
      then
        raise Program_Error with
          "Guiyom.Display: published configuration revision is initial";
      elsif candidate.revision > current_revision then
        current_revision      := candidate.revision;
        current_configuration := candidate;
        pending_retry_revision :=
          Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      elsif candidate.revision = current_revision and then
            current_revision /=
              Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION and then
            candidate /= current_configuration
      then
        raise Program_Error with
          "Guiyom.Display: equal Surface revision changed configuration";
      end if;
      -- The slot watermark normally filters lower candidates before this
      -- operation.  Ignore one defensively rather than regressing the per-
      -- resource admission state.
    end publish;

    procedure request_target_retry
      (candidate_revision :
         Guiyom.Protocol.Window_Control.Configuration_Revision;
       requested          : out Boolean) is
    begin
      requested := False;
      if candidate_revision /= current_revision or else
         candidate_revision =
           Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION or else
         last_retry_revision = candidate_revision or else
         pending_retry_revision = candidate_revision
      then
        return;
      end if;

      if current_target_generation =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
      then
        for buffer_idx in Guiyom.Frame_Index loop
          if presenting_frames(buffer_idx) then
            pending_retry_revision := candidate_revision;
            return;
          end if;
        end loop;
      end if;

      last_retry_revision := candidate_revision;
      requested           := True;
    end request_target_retry;

    procedure cancel_target_retry is
    begin
      pending_retry_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    end cancel_target_retry;

    procedure publish_target_generation
      (candidate_generation : Guiyom.Renderer.Render_Target_Generation) is
    begin
      if candidate_generation =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION
      then
        raise Program_Error with
          "Guiyom.Display: published target generation is initial";
      elsif current_target_generation =
              Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION or else
            candidate_generation > current_target_generation
      then
        current_target_generation := candidate_generation;
        pending_retry_revision    :=
          Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
      elsif candidate_generation < current_target_generation then
        raise Program_Error with
          "Guiyom.Display: render-target generation regression";
      end if;
    end publish_target_generation;

    procedure invalidate_target_generation is
    begin
      current_target_generation :=
        Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

      for buffer_idx in Guiyom.Frame_Index loop
        if not presenting_frames(buffer_idx) then
          frame_target_generations(buffer_idx) :=
            Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
        end if;
      end loop;
    end invalidate_target_generation;

    procedure retire_target_generation (retired : out Boolean) is
    begin
      retired := False;
      for buffer_idx in Guiyom.Frame_Index loop
        if presenting_frames(buffer_idx) then
          return;
        end if;
      end loop;

      current_target_generation :=
        Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
      frame_target_generations :=
        [others => Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION];
      retired := True;
    end retire_target_generation;

    function target_generation
      return Guiyom.Renderer.Render_Target_Generation is
    begin
      return current_target_generation;
    end target_generation;

    procedure begin_renderer_frame
      (buffer_idx             : Guiyom.Frame_Index;
       configuration_revision :
         Guiyom.Protocol.Window_Control.Configuration_Revision;
       accepted               : out Boolean) is
    begin
      accepted := False;
      if current_revision /=
         Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION and then
         configuration_revision = current_revision
      then
        frame_revisions(buffer_idx) :=
          Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
        frame_target_generations(buffer_idx) :=
          Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
        accepted := True;
      end if;
    end begin_renderer_frame;

    procedure commit_renderer_frame
      (buffer_idx             : Guiyom.Frame_Index;
       configuration_revision :
         Guiyom.Protocol.Window_Control.Configuration_Revision;
       target_generation      : Guiyom.Renderer.Render_Target_Generation;
       committed              : out Boolean) is
    begin
      if target_generation =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION or else
         target_generation > current_target_generation
      then
        raise Program_Error with
          "Guiyom.Display: renderer frame has unpublished target generation";
      end if;

      committed := False;
      if current_revision /=
         Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION and then
         configuration_revision = current_revision and then
         current_target_generation /=
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION and then
         target_generation = current_target_generation
      then
        frame_revisions(buffer_idx)          := configuration_revision;
        frame_target_generations(buffer_idx) := target_generation;
        committed                            := True;
      else
        frame_revisions(buffer_idx) :=
          Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
        frame_target_generations(buffer_idx) :=
          Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
      end if;
    end commit_renderer_frame;

    procedure begin_present_frame
      (buffer_idx : Guiyom.Frame_Index;
       accepted   : out Boolean) is
    begin
      accepted := False;
      if current_revision /=
         Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION and then
         frame_revisions(buffer_idx) = current_revision and then
         current_target_generation /=
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION and then
         frame_target_generations(buffer_idx) = current_target_generation
      then
        if presenting_frames(buffer_idx) then
          raise Program_Error with
            "Guiyom.Display: frame slot is already being presented";
        end if;

        presenting_frames(buffer_idx) := True;
        accepted                      := True;
      end if;
    end begin_present_frame;

    procedure end_present_frame
      (buffer_idx           : Guiyom.Frame_Index;
       renderer_retry_ready : out Boolean)
    is
    begin
      renderer_retry_ready := False;
      if not presenting_frames(buffer_idx) then
        raise Program_Error with
          "Guiyom.Display: protected present guard release mismatch";
      end if;

      presenting_frames(buffer_idx) := False;
      for frame_idx in Guiyom.Frame_Index loop
        if presenting_frames(frame_idx) then
          return;
        end if;
      end loop;

      if pending_retry_revision = current_revision and then
         pending_retry_revision /=
           Guiyom.Protocol.Window_Control
             .INITIAL_CONFIGURATION_REVISION and then
         current_target_generation =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION and then
         last_retry_revision /= pending_retry_revision
      then
        last_retry_revision    := pending_retry_revision;
        renderer_retry_ready   := True;
      end if;

      pending_retry_revision :=
        Guiyom.Protocol.Window_Control.INITIAL_CONFIGURATION_REVISION;
    end end_present_frame;

    function frame_is_presenting (buffer_idx : Guiyom.Frame_Index)
    return Boolean is
    begin
      return presenting_frames(buffer_idx);
    end frame_is_presenting;

    function presenting_target_generation (buffer_idx : Guiyom.Frame_Index)
       return Guiyom.Renderer.Render_Target_Generation is
    begin
      if presenting_frames(buffer_idx) then
        return frame_target_generations(buffer_idx);
      end if;
      return Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    end presenting_target_generation;

    function presenting_configuration (buffer_idx : Guiyom.Frame_Index)
       return Guiyom.Protocol.Window_Control.Surface_Configuration is
    begin
      if presenting_frames(buffer_idx) and then
         frame_revisions(buffer_idx) = current_revision
      then
        return current_configuration;
      end if;
      return (others => <>);
    end presenting_configuration;

  end Surface_Configuration_Gate;

  function capture_release_diagnostics (self : Context'class)
  return Release_Diagnostic_Snapshot is
  begin
    return
      (capture_failed             => False,
       backend_crash_count        => self.get_backend_crash_count,
       callback_failure_count     =>
         self.get_callback_boundary_failure_count,
       notification_failure_count =>
         self.get_fatal_notification_failure_count,
       terminal_failure           => self.get_terminal_failure,
       teardown                   => self.get_teardown_diagnostics);
  exception
    when others =>
      return
        (capture_failed => True,
         teardown       =>
           (valid => True, capture_failed => True, others => <>),
         others         => <>);
  end capture_release_diagnostics;

  function supports_creation_policy
    (capabilities : Native_Window_Capabilities;
     policy       : Guiyom.Window_Creation_Policy) return Boolean
  is
  begin
    case policy.role is
      when Guiyom.Ordinary_Window =>
        return
          policy.decoration_mode = Guiyom.Decorated or else
          capabilities.undecorated_creation;
      when Guiyom.Non_Activating_Auxiliary_Window =>
        return capabilities.non_activating_auxiliary_creation;
      when Guiyom.Ordinary_Menu_Window =>
        return capabilities.ordinary_menu_creation;
    end case;
  end supports_creation_policy;

  function get_native_window_capabilities (self : Context)
  return Native_Window_Capabilities
  is
    pragma unreferenced (self);
  begin
    return (others => False);
  end get_native_window_capabilities;

  function query_initial_typography (self : in out Context)
  return Initial_Typography_Observation
  is
    pragma unreferenced (self);
  begin
    return (status => Initial_Typography_Unsupported);
  end query_initial_typography;

  function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result
  is
    pragma unreferenced (self, x, y);
  begin
    return (status => Guiyom.Usable_Area_Unsupported, area => (others => 0));
  end query_usable_area;

  function import_x11_root_anchor
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result
  is
    pragma Unreferenced (self, root, rectangle);
  begin
    return (status => Guiyom.Anchor_Unsupported, anchor => Guiyom.NO_DESKTOP_ANCHOR);
  end import_x11_root_anchor;

  procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    pragma unreferenced (self, handle, x, y);
  begin
    raise Program_Error with
      "Guiyom.Display: absolute-position request is unsupported";
  end move_window;

  function place_anchor
    (self : in out Context; handle : Guiyom.Window_Handle;
     anchor : Guiyom.Desktop_Anchor) return Boolean
  is
    pragma Unreferenced (self, handle, anchor);
  begin
    return False;
  end place_anchor;

  function apply_position_target
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     target : Guiyom.Window_Control.Position_Target) return Boolean
  is
    ready : Boolean := False;
  begin
    case target.kind is
      when Guiyom.Window_Control.Logical_Position =>
        self.move_window (handle, target.x, target.y);
        return True;
      when Guiyom.Window_Control.Anchored_Position =>
        if target.anchor.source_session = self.anchor_source_session and then
           target.anchor.source_generation /= 0 and then
           target.anchor.source_generation = self.anchor_source_generation
        then
          ready := self.place_anchor (handle, target.anchor);
        end if;
      when Guiyom.Window_Control.Invalidated_Anchor =>
        null;
    end case;
    if not ready then
      self.hide_window (handle);
    end if;
    return ready;
  end apply_position_target;

  procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      :
       Guiyom.Window_Control.Size_Control_Snapshot)
  is
    pragma unreferenced (self, native_handle, snapshot);
  begin
    raise Program_Error with
      "Guiyom.Display: native size control is not supported";
  end apply_window_size_control;

  procedure bind_renderer_factory
    (self    : in out Context'class;
     factory : Guiyom.Renderer_Factory.Factory_Access) is
  begin
    if factory = null then
      raise Program_Error with
        "Guiyom.Display: renderer factory must not be null";
    end if;

    self.pool_mutex.lock;
    begin
      if self.renderer_factory = null then
        self.renderer_factory := factory;

        for index in self.pool'range loop
          if self.pool(index).res /= null then
            self.pool(index).res.renderer_factory := factory;
          end if;
        end loop;
      elsif self.renderer_factory /= factory then
        raise Program_Error with
          "Guiyom.Display: renderer factory rebinding is not allowed";
      end if;
    exception
      when others =>
        self.pool_mutex.unlock;
        raise;
    end;
    self.pool_mutex.unlock;
  end bind_renderer_factory;

  function allocate_handle
    (self           : in out Context;
     owner_identity : Guiyom.Window_Identity) return Guiyom.Window_Handle is
  begin
    return Guiyom.Display.Resource_Pool.allocate_handle (self, owner_identity);
  end allocate_handle;

  procedure invalidate_handle
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    Guiyom.Display.Resource_Pool.invalidate_handle (self, handle);
  end invalidate_handle;

  -----------------------------------------------------------------------------
  -- Snapshot Reconciliation
  -----------------------------------------------------------------------------
  procedure confirm_destruction
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision) is
  begin
    Guiyom.Display.Resource_Pool.confirm_destruction (self, handle, revision);
  end confirm_destruction;

  procedure ensure_current_display_exact_retirement
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision;
     result   : out Exact_Handle_Retirement_Result) is
  begin
    Guiyom.Display.Resource_Pool.ensure_current_display_exact_retirement
      (self, handle, revision, result);
  end ensure_current_display_exact_retirement;

  procedure install_replacement_retirement_watermark
    (self       : in out Context;
     slot       : Slot_Index;
     generation : Interfaces.Unsigned_32;
     revision   : Guiyom.Protocol.Window_Control.Control_Revision;
     result     : out Exact_Handle_Retirement_Result) is
  begin
    Guiyom.Display.Resource_Pool.install_replacement_retirement_watermark
      (self, slot, generation, revision, result);
  end install_replacement_retirement_watermark;

  procedure reap_orphaned_windows (self : in out Context) is
  begin
    Guiyom.Display.Resource_Pool.reap_orphaned_windows (self);
  end reap_orphaned_windows;

  procedure restore_snapshot_resource
    (self           : in out Context;
     handle         : Guiyom.Window_Handle;
     owner_identity : Guiyom.Window_Identity;
     needs_creation : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.restore_snapshot_resource
      (self, handle, owner_identity, needs_creation);
  end restore_snapshot_resource;

  -----------------------------------------------------------------------------
  -- Resource Reference Acquisition
  -----------------------------------------------------------------------------
  procedure prepare_transient_for
    (self : in out Context'class;
     handle, transient_for : Guiyom.Window_Handle) is
  begin
    Resource_Pool.prepare_transient_for (self, handle, transient_for);
  end prepare_transient_for;

  procedure restore_transient_dependents
    (self : in out Context'class; parent : Resource_Lease) is
  begin
    Guiyom.Display.Resource_Pool.restore_transient_dependents(self, parent);
  end restore_transient_dependents;

  procedure detach_transient_dependents
    (self : in out Context'class; native_parent : System.Address) is
  begin
    Resource_Pool.detach_transient_dependents (self, native_parent);
  end detach_transient_dependents;

  procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Resource_Lease)
  is
    pragma Unreferenced (self, target);
  begin
    if is_valid (transient_for) then
      raise Program_Error with "Display transient relationship is unsupported";
    end if;
  end apply_native_transient_for;

  procedure acquire_resource_lease
    (self   : Context'class;
     handle : Guiyom.Window_Handle;
     lease  : out Resource_Lease) is
  begin
    Guiyom.Display.Resource_Pool.acquire_resource_lease (self, handle, lease);
  end acquire_resource_lease;

  function is_valid (lease : Resource_Lease) return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_valid (lease);
  end is_valid;

  procedure release (lease : in out Resource_Lease) is
  begin
    Guiyom.Display.Resource_Pool.release (lease);
  end release;

  function native_handle (lease : Resource_Lease) return System.Address is
  begin
    return Guiyom.Display.Resource_Pool.native_handle (lease);
  end native_handle;

  function device_context (lease : Resource_Lease) return System.Address is
  begin
    return Guiyom.Display.Resource_Pool.device_context (lease);
  end device_context;

  function native_width (lease : Resource_Lease) return Integer is
  begin
    return Guiyom.Display.Resource_Pool.native_width (lease);
  end native_width;

  function native_height (lease : Resource_Lease) return Integer is
  begin
    return Guiyom.Display.Resource_Pool.native_height (lease);
  end native_height;

  function is_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_control_revision_newer
      (lease, revision);
  end is_control_revision_newer;

  function is_control_revision_stale
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision)
     return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_control_revision_stale
      (lease, revision);
  end is_control_revision_stale;

  procedure commit_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Control_Revision) is
  begin
    Guiyom.Display.Resource_Pool.commit_control_revision (lease, revision);
  end commit_control_revision;

  function is_size_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_size_control_revision_newer
      (lease, revision);
  end is_size_control_revision_newer;

  function is_size_control_revision_stale
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision)
     return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_size_control_revision_stale
      (lease, revision);
  end is_size_control_revision_stale;

  procedure commit_size_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Size_Control_Revision) is
  begin
    Guiyom.Display.Resource_Pool.commit_size_control_revision (lease, revision);
  end commit_size_control_revision;

  function is_position_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision)
     return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.is_position_control_revision_newer
      (lease, revision);
  end is_position_control_revision_newer;

  procedure commit_position_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Protocol.Window_Control.Position_Control_Revision;
      ready : Boolean := True;
     kind : Guiyom.Window_Control.Position_Target_Kind :=
       Guiyom.Window_Control.Logical_Position) is
  begin
    Guiyom.Display.Resource_Pool.commit_position_control_revision
      (lease, revision, ready, kind);
  end commit_position_control_revision;

  function position_is_ready
    (lease : Resource_Lease;
     required_revision : Guiyom.Window_Control.Position_Control_Revision;
     anchored : Boolean := False)
    return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.position_is_ready (lease, required_revision, anchored);
  end position_is_ready;

  function current_position_control_revision (lease : Resource_Lease)
    return Guiyom.Window_Control.Position_Control_Revision is
  begin
    return Guiyom.Display.Resource_Pool.current_position_control_revision (lease);
  end current_position_control_revision;

  function current_size_control_revision (lease : Resource_Lease)
     return Guiyom.Protocol.Window_Control.Size_Control_Revision is
  begin
    return Guiyom.Display.Resource_Pool.current_size_control_revision (lease);
  end current_size_control_revision;

  procedure publish_surface_configuration
    (self          : in out Context'class;
     handle        : Guiyom.Window_Handle;
     configuration : Guiyom.Protocol.Window_Control.Surface_Configuration;
     advanced      : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.publish_surface_configuration
      (self, handle, configuration, advanced);
  end publish_surface_configuration;

  procedure request_renderer_retry
    (lease                  : Resource_Lease;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     requested              : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.request_renderer_retry
      (lease, configuration_revision, requested);
  end request_renderer_retry;

  procedure begin_renderer_frame
    (lease                  : Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     accepted               : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.begin_renderer_frame
      (lease, buffer_idx, configuration_revision, accepted);
  end begin_renderer_frame;

  procedure commit_renderer_frame
    (lease                  : Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     target_generation      : Guiyom.Renderer.Render_Target_Generation;
     committed              : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.commit_renderer_frame
      (lease, buffer_idx, configuration_revision, target_generation, committed);
  end commit_renderer_frame;

  procedure begin_present_frame
    (lease      : in out Resource_Lease;
     buffer_idx : Guiyom.Frame_Index;
     accepted   : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.begin_present_frame
      (lease, buffer_idx, accepted);
  end begin_present_frame;

  procedure end_present_frame (lease : in out Resource_Lease) is
    renderer_retry_ready : Boolean;
  begin
    Guiyom.Display.Resource_Pool.end_present_frame
      (lease, renderer_retry_ready);
    if renderer_retry_ready then
      raise Program_Error with
        "Guiyom.Display: present retry readiness requires an owner";
    end if;
  end end_present_frame;

  procedure end_present_frame
    (lease                : in out Resource_Lease;
     renderer_retry_ready : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.end_present_frame
      (lease, renderer_retry_ready);
  end end_present_frame;

  function snapshot_present_frame
    (lease      : Resource_Lease;
     buffer_idx : Guiyom.Frame_Index) return Resource_Frame_Snapshot is
  begin
    return Guiyom.Display.Resource_Pool.snapshot_present_frame
      (lease, buffer_idx);
  end snapshot_present_frame;

  procedure set_native_handle
    (lease : Resource_Lease;
     value : System.Address) is
  begin
    Guiyom.Display.Resource_Pool.set_native_handle (lease, value);
  end set_native_handle;

  procedure set_device_context
    (lease : Resource_Lease;
     value : System.Address) is
  begin
    Guiyom.Display.Resource_Pool.set_device_context (lease, value);
  end set_device_context;

  procedure create_renderer
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer) is
  begin
    Guiyom.Display.Resource_Pool.create_renderer (lease, width, height);
  end create_renderer;

  procedure set_native_size
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer) is
  begin
    Guiyom.Display.Resource_Pool.set_native_size (lease, width, height);
  end set_native_size;

  procedure clear_native_resource (lease : Resource_Lease) is
  begin
    Guiyom.Display.Resource_Pool.clear_native_resource (lease);
  end clear_native_resource;

  procedure free_renderer (lease : Resource_Lease) is
  begin
    Guiyom.Display.Resource_Pool.free_renderer (lease);
  end free_renderer;

  procedure resize_renderer_if_needed
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer;
     ready  : out Boolean) is
  begin
    Guiyom.Display.Resource_Pool.resize_renderer_if_needed
      (lease, width, height, ready);
  end resize_renderer_if_needed;

  procedure draw_renderer_batch
    (lease             : Resource_Lease;
     batch             : Guiyom.Render_Commands.Batch;
     idx               : Guiyom.Frame_Index;
     target_generation : out Guiyom.Renderer.Render_Target_Generation) is
  begin
    Guiyom.Display.Resource_Pool.draw_renderer_batch
      (lease, batch, idx, target_generation);
  end draw_renderer_batch;

  function snapshot_resource
    (self     : Context'class;
     handle   : Guiyom.Window_Handle;
     snapshot : out Resource_Snapshot) return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.snapshot_resource
      (self, handle, snapshot);
  end snapshot_resource;

  -----------------------------------------------------------------------------
  -- Pending Present Processing
  -----------------------------------------------------------------------------
  procedure process_pending_presents (self : in out Context'class) is
  begin
    Guiyom.Display.Present_Slot.process_pending_presents (self);
  end process_pending_presents;

  procedure commit_present_buffer
    (self         : in out Context'class;
     handle       : Guiyom.Window_Handle;
     buffer_index : Guiyom.Frame_Index) is
  begin
    Guiyom.Display.Present_Slot.commit_present_buffer
      (self, handle, buffer_index);
  end commit_present_buffer;

  function has_deferred_resources (self : Context) return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.has_deferred_resources (self);
  end has_deferred_resources;
  pragma inline (has_deferred_resources);

  -----------------------------------------------------------------------------
  -- Deferred Physical Release
  -----------------------------------------------------------------------------
  procedure cleanup_deferred_resources (self : in out Context) is
  begin
    Guiyom.Display.Resource_Pool.cleanup_deferred_resources (self);
  end cleanup_deferred_resources;

  procedure purge_deferred_resources (self : in out Context) is
  begin
    Guiyom.Display.Resource_Pool.purge_deferred_resources (self);
  end purge_deferred_resources;

  -----------------------------------------------------------------------------
  -- Deferred Event Staging
  -----------------------------------------------------------------------------
  procedure defer_window_event
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     ev     : Guiyom.Events.Event) is
  begin
    Guiyom.Display.Resource_Pool.defer_window_event (self, handle, ev);
  end defer_window_event;

  procedure request_window_redraw
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle)
  is
    ev : constant Guiyom.Events.Event :=
      (kind      => Guiyom.Events.Window_Redraw_Needed,
       source    => Guiyom.Events.Synthetic_Input,
       window_id => handle,
       others    => <>);
  begin
    self.defer_window_event (handle, ev);
    self.send_wake_up_signal;
  end request_window_redraw;

  procedure flush_pending_events (self : in out Context'class) is
  begin
    Guiyom.Display.Resource_Pool.flush_pending_events (self);
  end flush_pending_events;

  procedure rearm_deferred_event_delivery (self : in out Context'class) is
  begin
    Guiyom.Display.Resource_Pool.rearm_deferred_event_delivery (self);
    rearm_native_event_ingress (self);
  end rearm_deferred_event_delivery;

  procedure startup (self : in out Context'class) is
  begin
    -- Reopen common teardown before backend startup because startup failure may
    -- itself need the normal shutdown path to reclaim partially published state.
    self.common_shutdown_completed := False;
    self.startup_backend;
  end startup;

  procedure finalize_common_shutdown (self : in out Context'class) is
  begin
    if self.common_shutdown_completed then
      return;
    end if;

    Guiyom.Display.Resource_Pool.finalize_pool (self);
    self.common_shutdown_completed := True;
  end finalize_common_shutdown;

  procedure shutdown (self : in out Context'class) is
  begin
    self.shutdown_backend;

    -- Backend entry has stopped before borrowed Session callbacks and retained
    -- Clipboard text are detached.  This makes Display storage release safe
    -- even when a native protocol retains ownership after set_text returns.
    Guiyom.Protocol.Clipboard.release_text (self.clipboard_owned_text);
    self.clipboard_owner              := System.NULL_ADDRESS;
    self.clipboard_take_work          := null;
    self.clipboard_publish_completion := null;
    self.clipboard_publish_changed    := null;

    finalize_common_shutdown (self);
    self.complete_shutdown;
  end shutdown;

  function get_owner_identity
    (self   : Context'class;
     handle : Guiyom.Window_Handle) return Guiyom.Window_Identity is
  begin
    return Guiyom.Display.Resource_Pool.get_owner_identity (self, handle);
  end get_owner_identity;
  pragma inline (get_owner_identity);

  function get_native_width
    (self   : Context'class;
     handle : Guiyom.Window_Handle)
  return Integer is
  begin
    return Guiyom.Display.Resource_Pool.get_native_width (self, handle);
  end get_native_width;

  function get_native_height
    (self   : Context'class;
     handle : Guiyom.Window_Handle)
  return Integer is
  begin
    return Guiyom.Display.Resource_Pool.get_native_height (self, handle);
  end get_native_height;

  procedure set_native_size
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     width  : Integer;
     height : Integer) is
  begin
    Guiyom.Display.Resource_Pool.set_native_size (self, handle, width, height);
  end set_native_size;

  procedure issue_surface_observation
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     display_scale : Guiyom.Rational_Scale;
     sequence : out
       Guiyom.Protocol.Window_Control.Surface_Observation_Sequence) is
  begin
    Guiyom.Display.Resource_Pool.issue_surface_observation
      (self, handle, display_scale, sequence);
  end issue_surface_observation;

  procedure qualify_surface_observation
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     observation : in out Guiyom.Window_Surface_Observation) is
  begin
    Guiyom.Display.Resource_Pool.qualify_surface_observation
      (self, handle, observation);
  end qualify_surface_observation;

  function content_extent_matches
    (self : in out Context; handle : Guiyom.Window_Handle;
     expected : Guiyom.Physical_Size) return Boolean
  is
    resource : Resource_Snapshot;
  begin
    return self.snapshot_resource (handle, resource) and then
      Guiyom.Physical_Coord(resource.native_width) = expected.width and then
      Guiyom.Physical_Coord(resource.native_height) = expected.height;
  end content_extent_matches;

  function admit_content_presentation
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision;
     proof : Guiyom.Window_Control.Content_Readiness) return Boolean
  is
    ready : Boolean;
  begin
    if not proof.required then
      clear_content_rejection (self, handle);
      return True;
    end if;
    ready := Guiyom.Display.Resource_Pool.content_proof_current
      (self, handle, proof);
    if ready then
      ready := self.content_extent_matches (handle, proof.physical_extent);
      -- A checked native query may itself issue a newer observation.
      ready := ready and then
        Guiyom.Display.Resource_Pool.content_proof_current (self, handle, proof);
    end if;
    Guiyom.Display.Resource_Pool.set_content_rejection
      (self, handle, (if ready then 0 else revision));
    return ready;
  end admit_content_presentation;

  procedure clear_content_rejection
    (self : in out Context'class; handle : Guiyom.Window_Handle) is
  begin
    Guiyom.Display.Resource_Pool.set_content_rejection (self, handle, 0);
  end clear_content_rejection;

  function capture_surface_observation_scale
    (self          : Context'class;
     handle        : Guiyom.Window_Handle;
     display_scale : out Guiyom.Rational_Scale) return Boolean is
  begin
    return Guiyom.Display.Resource_Pool.capture_surface_observation_scale
      (self, handle, display_scale);
  end capture_surface_observation_scale;

  -----------------------------------------------------------------------------
  -- Unified Shutdown Protocol
  -----------------------------------------------------------------------------
  procedure send_wake_up_signal (self : in out Context'class) is
  begin
    if self.channels /= null and then
       self.channels.control_consumer /= null
    then
      Guiyom.Display_Commands.Channel.signal
        (self.channels.control_consumer.all);
    end if;
  end send_wake_up_signal;


  function ensure_window_created
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     initial_client_size : Guiyom.Size; title : String;
     policy : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
    return Native_Creation_Outcome
  is
    lease : Resource_Lease;
    attempt : Native_Creation_Attempt;
    start : Boolean;
    outcome : Native_Creation_Outcome;
  begin
    self.acquire_resource_lease(handle, lease);
    if not is_valid(lease) then return Creation_Stale; end if;
    begin
      if not supports_resource_creation(self, lease, policy) then
        raise Program_Error with "Display: unsupported exact native creation policy admitted";
      end if;
      if not native_admission_open(lease) then
        outcome := Creation_Stale;
      else
      Resource_Pool.begin_creation(self, lease, policy.role, attempt, start);
      if attempt.serial = 0 then
        outcome := Creation_Stale;
      elsif start then
        outcome := self.create_window(attempt, initial_client_size, title, policy);
        Resource_Pool.finish_creation(self, lease, attempt, outcome);
      else
        case creation_state(lease) is
          when Creation_Completed => outcome := Creation_Complete;
          when Creation_Pending => outcome := Creation_Accepted_Pending;
          when Creation_Refused_Stale => outcome := Creation_Stale;
          when Creation_Refused_Unsupported => outcome := Creation_Unsupported;
          when others =>
            raise Program_Error with "Display: invalid retained creation disposition";
        end case;
      end if;
      end if;
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          begin release(lease);
          exception when others =>
            begin Clair.Log.error("Display: creation lease cleanup failed");
            exception when others => null; end;
          end;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end;
    release(lease);
    return outcome;
  end ensure_window_created;

  function complete_window_creation
    (self : in out Context'class; attempt : Native_Creation_Attempt)
    return Native_Completion_Result is
  begin
    return Resource_Pool.complete_creation(self, attempt);
  end complete_window_creation;

  function creation_state (lease : Resource_Lease)
    return Native_Creation_State is
  begin
    if not is_valid(lease) then
      raise Program_Error with "Display: creation query requires exact lease";
    end if;
    return lease.res.creation_disposition;
  end creation_state;

  function native_admission_open (lease : Resource_Lease) return Boolean is
  begin
    if not is_valid(lease) then
      raise Program_Error with "Display: native admission requires exact lease";
    end if;
    return not lease.res.construction_prepared or else
      (lease.res.prepared_closed /= null and then not Boolean(lease.res.prepared_closed.all));
  end native_admission_open;

  function requires_qualified_input (lease : Resource_Lease) return Boolean is
  begin
    if not is_valid(lease) then
      raise Program_Error with "Display: input qualification requires exact lease";
    end if;
    return lease.res.prepared_fixed_configuration or else
      (lease.res.creation_role_recorded and then
       lease.res.creation_role = Guiyom.Ordinary_Menu_Window);
  end requires_qualified_input;

  function presentation_admitted
    (self : Context'class; lease : Resource_Lease;
     revision : Guiyom.Window_Control.Control_Revision) return Boolean
  is
    use type Guiyom.Display_Channels.Ordinary_Presentation_Access;
    use type Guiyom.Window_Control.Control_Revision;
    observed : Guiyom.Display_Channels.Presentation_Snapshot;
    handle : Guiyom.Window_Handle;
  begin
    if not native_admission_open (lease) then return False; end if;
    if not lease.res.creation_role_recorded or else
       lease.res.creation_role /= Guiyom.Ordinary_Menu_Window
    then
      return True;
    end if;
    if self.channels = null or else self.channels.ordinary_presentation = null then
      return False;
    end if;
    observed := self.channels.ordinary_presentation.snapshot;
    handle := Guiyom.Window_Handle
      (Interfaces.Shift_Left (Interfaces.Unsigned_64 (lease.res.generation), 32)
       or Interfaces.Unsigned_64 (lease.res.res_index));
    return observed.occupied and then observed.committed and then
      observed.key.source = self.anchor_source_generation and then
      observed.key.identity = lease.res.owner_identity and then
      observed.key.handle = handle and then observed.native_admitted and then
      observed.native_revision = revision and then
      not observed.native_retired and then
      self.channels.ordinary_presentation.permits_input (observed.key);
  end presentation_admitted;

  function supports_resource_creation
    (self : Context'class; lease : Resource_Lease;
     policy : Guiyom.Window_Creation_Policy) return Boolean is
  begin
    if not is_valid(lease) then return False; end if;
    if lease.res.construction_prepared then
      -- A valid lease pins storage; it does not authenticate another Display's
      -- exact preparation or permit a forged policy for that Resource.
      if lease.res.prepared_source_display /= self'Address or else
         lease.res.prepared_source_session /= self.anchor_source_session or else
         lease.res.prepared_source_generation = 0 or else
         lease.res.prepared_source_generation /= self.anchor_source_generation or else
         lease.res.prepared_policy /= policy or else
         lease.res.prepared_closed = null
      then
        return False;
      end if;
      if lease.res.prepared_fixed_configuration then
        return policy.role = Guiyom.Non_Activating_Auxiliary_Window;
      end if;
    end if;
    return supports_creation_policy(self.get_native_window_capabilities, policy);
  end supports_resource_creation;

  function admits_native_observation
    (self : Context'class; handle : Guiyom.Window_Handle) return Boolean
  is
    lease : Resource_Lease;
    accepted : Boolean;
  begin
    self.acquire_resource_lease(handle, lease);
    if not is_valid(lease) then return False; end if;
    accepted := native_admission_open(lease);
    release(lease);
    return accepted;
  end admits_native_observation;

  procedure request_creation_reconciliation
    (self : in out Context'class; lease : Resource_Lease) is
  begin
    Resource_Pool.request_creation_reconciliation(self, lease);
  end request_creation_reconciliation;

  procedure take_creation_reconciliation
    (self : in out Context'class; requested : out Boolean) is
  begin
    Resource_Pool.take_creation_reconciliation(self, requested);
  end take_creation_reconciliation;

  procedure admit_creation_observation
    (self : in out Context'class; event : Guiyom.Events.Event;
     identity : out Guiyom.Window_Identity; admitted : out Boolean) is
  begin
    Resource_Pool.admit_creation_observation(self, event, identity, admitted);
  end admit_creation_observation;

  procedure invalidate_creation_incarnation
    (self : in out Context'class; lease : Resource_Lease) is
  begin
    Resource_Pool.invalidate_creation_incarnation(self, lease);
  end invalidate_creation_incarnation;

end Guiyom.Display;
