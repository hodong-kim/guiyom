-- ============================================================================
-- tests-session_shutdown_races.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Display_Commands;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Guiyom.Diagnostics;
with Guiyom.Display;
with Guiyom.Display.XCB;
with Guiyom.Display.XCB.Shutdown_Tester;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Render_Resources;
with Guiyom.Renderer;
with Guiyom.Protocol.Window_Control;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.XCB_Runtime_Fixture;
with Guiyom.Session.Shutdown_Tester;
with Guiyom.Session.Tester;
with Guiyom.Text_Layout.Reference_Provider;
with System;
with System.Storage_Elements;

package body Tests.Session_Shutdown_Races is

  use type System.Address;
  use type Guiyom.Diagnostics.Counter;
  use type Guiyom.Renderer.Render_Target_Generation;

  POLL_DELAY         : constant Duration := 0.001;
  POLL_LIMIT         : constant Positive := 2_000;
  PENDING_POLL_LIMIT : constant Positive := 50;

  TEST_PARAGRAPH_HANDLE : constant System.Address :=
    System.Storage_Elements.to_address (16#51A7#);

  render_entered          : Boolean := False with atomic;
  render_release          : Boolean := False with atomic;
  render_completed        : Boolean := False with atomic;
  render_lease_valid      : Boolean := False with atomic;
  render_failed           : Boolean := False with atomic;
  render_recovery_deferred : Boolean := False with atomic;
  paragraph_snapshot_valid : Boolean := False with atomic;

  protected Paragraph_Release_Probe is
    procedure reset;
    procedure record_release (handle : System.Address);
    function count return Natural;
    function last_handle return System.Address;
  private
    release_count   : Natural := 0;
    released_handle : System.Address := System.NULL_ADDRESS;
  end Paragraph_Release_Probe;

  protected body Paragraph_Release_Probe is
    procedure reset is
    begin
      release_count   := 0;
      released_handle := System.NULL_ADDRESS;
    end reset;

    procedure record_release (handle : System.Address) is
    begin
      release_count   := release_count + 1;
      released_handle := handle;
    end record_release;

    function count return Natural is
    begin
      return release_count;
    end count;

    function last_handle return System.Address is
    begin
      return released_handle;
    end last_handle;
  end Paragraph_Release_Probe;

  procedure release_test_paragraph (handle : System.Address) is
  begin
    Paragraph_Release_Probe.record_release (handle);
  end release_test_paragraph;

  function paragraph_provider_references return Natural
  is
    diagnostic : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Text_Layout.Reference_Provider.diagnostics;
  begin
    return diagnostic.provider_references;
  end paragraph_provider_references;

  finalize_started   : Boolean := False with atomic;
  finalize_completed : Boolean := False with atomic;
  finalize_failed    : Boolean := False with atomic;

  procedure reset_render_state is
  begin
    render_entered           := False;
    render_release           := False;
    render_completed         := False;
    render_lease_valid       := False;
    render_failed            := False;
    render_recovery_deferred := False;
    paragraph_snapshot_valid := False;
    Paragraph_Release_Probe.reset;
  end reset_render_state;

  procedure reset_finalize_state is
  begin
    finalize_started   := False;
    finalize_completed := False;
    finalize_failed    := False;
  end reset_finalize_state;

  function wait_for_render_entered return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if render_entered then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_render_entered;

  function wait_for_render_completed return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if render_completed then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_render_completed;

  function wait_for_renderer_stop_count
    (session  : Guiyom.Session.Context;
     expected : Natural) return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if Guiyom.Session.Tester.renderer_worker_stop_count (session) >=
           expected
      then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_renderer_stop_count;

  function wait_for_finalize_started return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if finalize_started then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_finalize_started;

  function wait_for_finalize_completed return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if finalize_completed then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_finalize_completed;

  function finalize_remained_pending return Boolean is
  begin
    for attempt in 1 .. PENDING_POLL_LIMIT loop
      if finalize_completed then
        return False;
      end if;

      delay POLL_DELAY;
    end loop;

    return True;
  end finalize_remained_pending;

  function wait_for_xcb_present_entered
    (barrier : Guiyom.Display.XCB.Shutdown_Tester.Present_Barrier)
     return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if Guiyom.Display.XCB.Shutdown_Tester.blocked_present_entered (barrier) then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_xcb_present_entered;

  function wait_for_xcb_present_completed
    (barrier : Guiyom.Display.XCB.Shutdown_Tester.Present_Barrier)
     return Boolean is
  begin
    for attempt in 1 .. POLL_LIMIT loop
      if Guiyom.Display.XCB.Shutdown_Tester.blocked_present_completed (barrier) then
        return True;
      end if;

      delay POLL_DELAY;
    end loop;

    return False;
  end wait_for_xcb_present_completed;

  procedure blocked_render
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     idx           : Guiyom.Frame_Index)
  is
    pragma unreferenced
      (target_width, target_height, configuration_revision, idx);

    session    : constant Guiyom.Session.Context_Access :=
      Guiyom.Session.Widget_Bridge.to_context (user_data);
    display    : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Widget_Bridge.get_display (session.all);
    lease      : Guiyom.Display.Resource_Lease;
    lease_held : Boolean := False;
  begin
    if batch /= null and then
      Guiyom.Render_Resources.length (batch.paragraph_resources) = 1
    then
      declare
        view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
          Guiyom.Render_Resources.snapshot (batch.paragraph_resources, 1);
      begin
        paragraph_snapshot_valid := view.handle = TEST_PARAGRAPH_HANDLE;
      end;
    end if;

    display.acquire_resource_lease (handle, lease);
    lease_held         := Guiyom.Display.is_valid (lease);
    render_lease_valid := lease_held;
    render_entered     := True;

    while not render_release loop
      delay POLL_DELAY;
    end loop;

    if lease_held then
      Guiyom.Display.release (lease);
      lease_held := False;
    end if;

    render_completed := True;
  exception
    when others =>
      if lease_held then
        begin
          Guiyom.Display.release (lease);
        exception
          when others =>
            null;
        end;
      end if;

      render_failed    := True;
      render_entered   := True;
      render_completed := True;
  end blocked_render;

  procedure blocked_target_recovery
    (user_data     : System.Address;
     handle        : Guiyom.Window_Handle;
     target_width  : Integer;
     target_height : Integer;
     configuration_revision :
       Guiyom.Protocol.Window_Control.Configuration_Revision;
     batch         : access constant Guiyom.Render_Commands.Batch;
     idx           : Guiyom.Frame_Index)
  is
    pragma unreferenced (batch);

    session : constant Guiyom.Session.Context_Access :=
      Guiyom.Session.Widget_Bridge.to_context (user_data);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Widget_Bridge.get_display (session.all);
    lease        : Guiyom.Display.Resource_Lease;
    lease_held   : Boolean := False;
    accepted     : Boolean := False;
    target_ready : Boolean := False;
  begin
    display.acquire_resource_lease (handle, lease);
    lease_held         := Guiyom.Display.is_valid (lease);
    render_lease_valid := lease_held;

    if lease_held then
      Guiyom.Display.begin_renderer_frame
        (lease, idx, configuration_revision, accepted);
      if accepted then
        Guiyom.Display.resize_renderer_if_needed
          (lease, target_width, target_height, target_ready);
      end if;
    end if;

    render_recovery_deferred :=
      lease_held and then accepted and then not target_ready;
    render_entered := True;

    while not render_release loop
      delay POLL_DELAY;
    end loop;

    if lease_held then
      Guiyom.Display.release (lease);
      lease_held := False;
    end if;

    render_completed := True;
  exception
    when others =>
      if lease_held then
        begin
          Guiyom.Display.release (lease);
        exception
          when others =>
            null;
        end;
      end if;

      render_failed    := True;
      render_entered   := True;
      render_completed := True;
  end blocked_target_recovery;

  task type Finalize_Worker
    (session : Guiyom.Session.Context_Access)
  is
    entry start;
  end Finalize_Worker;

  task body Finalize_Worker is
  begin
    accept start;
    finalize_started := True;

    begin
      Guiyom.Session.XCB_Runtime_Fixture.finalize (session.all);
    exception
      when others =>
        finalize_failed := True;
    end;

    finalize_completed := True;
  end Finalize_Worker;

  -- Only the effect-dependent fixtures use actual native creation. The first
  -- scenario deliberately tests a pure Resource lease and remains unchanged.
  procedure create_native_target_for_test
    (session : in out Guiyom.Session.Context;
     display : in out Guiyom.Display.Context'class;
     handle : Guiyom.Window_Handle; size : Guiyom.Size)
  is
  begin
    -- Native completion must be produced by the existing backend executor.
    Guiyom.Session.Widget_Bridge.append_command
      (session, new Guiyom.Display_Commands.Command'
        (kind => Guiyom.Display_Commands.Create_Window,
         create_window => (handle => handle, initial_client_size => size,
           title => Ada.Strings.Unbounded.to_unbounded_string ("Shutdown native target"),
           others => <>)));
    Guiyom.Session.Tester.publish_control_commands_for_test (session);
    declare
      use type Guiyom.Display.Native_Creation_State;
      ready : Boolean := False;
      observed : Guiyom.Display.Resource_Lease;
    begin
      for pass in 1 .. POLL_LIMIT loop
        display.acquire_resource_lease (handle, observed);
        if Guiyom.Display.is_valid (observed) then
          ready := Guiyom.Display.creation_state (observed) =
            Guiyom.Display.Creation_Completed;
          Guiyom.Display.release (observed);
        end if;
        exit when ready;
        delay POLL_DELAY;
      end loop;
      if not ready then
        raise Program_Error with "Fixture native creation did not complete";
      end if;
    end;
    -- Wait for every nested native creation lease to settle before frame setup.
    declare
      settled : Boolean := False;
    begin
      for pass in 1 .. POLL_LIMIT loop
        settled := Guiyom.Display.XCB.Shutdown_Tester.resource_reference_count
          (display, handle) = 0;
        exit when settled;
        delay POLL_DELAY;
      end loop;
      if not settled then
        raise Program_Error with "Fixture native creation lease did not settle";
      end if;
    end;
  end create_native_target_for_test;

  procedure test_shutdown_waits_for_render_resource_lease
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    display     : access Guiyom.Display.Context'class := null;
    handle      : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    job         : Guiyom.Renderer.Render_Job;
    paragraph   : Guiyom.Render_Resources.Paragraph_Reference;
    initialized : Boolean := False;

    entered          : Boolean := False;
    started          : Boolean := False;
    remained_pending : Boolean := False;
    render_done      : Boolean := False;
    finalize_done    : Boolean := False;
    stop_count_before_finalize : Natural := 0;

    procedure cleanup is
    begin
      render_release := True;
      Guiyom.Render_Resources.clear (paragraph);

      begin
        Guiyom.Render_Commands.clear (job.batch);
      exception
        when others =>
          null;
      end;

      if initialized then
        begin
          Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        exception
          when others =>
            null;
        end;
        initialized := False;
      end if;
    end cleanup;
  begin
    reset_render_state;
    reset_finalize_state;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    display     := Guiyom.Session.Widget_Bridge.get_display (session);
    handle      := display.allocate_handle (Guiyom.Window_Identity(1));

    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Guiyom.Render_Resources.create_paragraph
      (reference    => paragraph,
       handle       => TEST_PARAGRAPH_HANDLE,
       provider     => Guiyom.Text_Layout.Reference_Provider.get_provider,
       release_proc => release_test_paragraph'access);
    Guiyom.Render_Commands.append_draw_paragraph (job.batch, paragraph, 0, 0);
    Guiyom.Render_Resources.clear (paragraph);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       paragraph_provider_references,
       1,
       "The submitted batch must own one text-provider reference.");

    Guiyom.Session.Shutdown_Tester.restart_renderer_with_delegate
      (self     => session,
       delegate =>
         (user_data => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access),
          render    => blocked_render'access));

    stop_count_before_finalize :=
      Guiyom.Session.Tester.renderer_worker_stop_count (session);

    job.target_handle          := handle;
    job.target_width           := 1;
    job.target_height          := 1;
    job.configuration_revision := 1;
    Guiyom.Session.Widget_Bridge.submit_render (session, job);

    entered := wait_for_render_entered;
    Clair.Test.Assertions.assert_true
      (reporter,
       entered,
       "Renderer callback must acquire the target resource before shutdown.");

    if not entered then
      cleanup;
      return;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       render_lease_valid,
       "Renderer callback must hold a valid resource lease at the barrier.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.XCB.Shutdown_Tester.resource_reference_count
         (display.all, handle),
       1,
       "Blocked renderer callback must own exactly one resource lease.");
    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_snapshot_valid and then
       Paragraph_Release_Probe.count = 0 and then
       paragraph_provider_references = 1,
       "The renderer-held batch must pin paragraph and provider lifetime.");

    declare
      worker : Finalize_Worker (session'unchecked_access);
    begin
      worker.start;
      started := wait_for_finalize_started;

      if started then
        remained_pending := finalize_remained_pending;
      end if;

      render_release := True;
      render_done    := wait_for_render_completed;
      finalize_done  := wait_for_finalize_completed;

      if not finalize_done then
        abort worker;
      end if;
    end;

    if finalize_done and then not finalize_failed then
      initialized := False;
      display     := null;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       started,
       "Session finalization worker must start while rendering is blocked.");
    Clair.Test.Assertions.assert_true
      (reporter,
       remained_pending,
       "Session finalization must wait for the renderer-held resource lease.");
    Clair.Test.Assertions.assert_true
      (reporter,
       render_done,
       "Renderer callback must complete after its barrier is released.");
    Clair.Test.Assertions.assert_true
      (reporter,
       finalize_done,
       "Session finalization must complete after the render lease " &
       "is released.");
    Clair.Test.Assertions.assert_false
      (reporter,
       render_failed,
       "Renderer callback must not fail during Session shutdown.");
    Clair.Test.Assertions.assert_false
      (reporter,
       finalize_failed,
       "Session finalization must not fail after the render lease " &
       "is released.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_stop_count (session),
       stop_count_before_finalize + 1,
       "Session shutdown must join exactly one active renderer worker.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).display_backend_crash_count = 0,
       "Render-lease shutdown must not crash the display backend.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Paragraph_Release_Probe.count = 1 and then
       Paragraph_Release_Probe.last_handle = TEST_PARAGRAPH_HANDLE and then
       paragraph_provider_references = 0,
       "Renderer shutdown must release paragraph before provider ownership.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_shutdown_waits_for_render_resource_lease;

  procedure test_shutdown_waits_for_deferred_target_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    display : access Guiyom.Display.Context'class := null;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    job     : Guiyom.Renderer.Render_Job;
    initialized : Boolean := False;
    hook_armed  : Boolean := False;
    present_barrier : aliased
      Guiyom.Display.XCB.Shutdown_Tester.Present_Barrier;

    accepted          : Boolean := False;
    committed         : Boolean := False;
    revision_advanced : Boolean := False;
    target_ready      : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    present_entered  : Boolean := False;
    entered          : Boolean := False;
    started          : Boolean := False;
    worker_pending   : Boolean := False;
    present_pending  : Boolean := False;
    render_done      : Boolean := False;
    renderer_stopped : Boolean := False;
    present_done     : Boolean := False;
    finalize_done    : Boolean := False;
    stop_count_before_finalize : Natural := 0;

    procedure release_present_barrier is
    begin
      if hook_armed then
        Guiyom.Display.XCB.Shutdown_Tester.release_blocked_present
          (present_barrier);
        hook_armed := False;
      end if;
    end release_present_barrier;

    procedure cleanup is
    begin
      render_release := True;
      release_present_barrier;

      begin
        Guiyom.Render_Commands.clear (job.batch);
      exception
        when others =>
          null;
      end;

      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;

      if initialized then
        begin
          Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        exception
          when others =>
            null;
        end;
        initialized := False;
      end if;
    end cleanup;
  begin
    reset_render_state;
    reset_finalize_state;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    display     := Guiyom.Session.Widget_Bridge.get_display (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       display.all in Guiyom.Display.XCB.Context'class,
       "Runtime fixture must provide XCB presentation race coverage.");

    if display.all not in Guiyom.Display.XCB.Context'class then
      cleanup;
      return;
    end if;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    create_native_target_for_test (session, display.all, handle, (200, 100));
    display.publish_surface_configuration
      (handle,
       (revision               => 2,
        scales                 => (others => Guiyom.UNIT_SCALE),
        logical_client_size    =>
          (present => True, value => (width => 200, height => 100)),
        physical_render_size   =>
          (present => True, value => (width => 200, height => 100)),
        presentation_available => True),
       revision_advanced);
    display.acquire_resource_lease (handle, lease);
    Guiyom.Display.set_native_size (lease, 200, 100);
    Guiyom.Display.begin_renderer_frame (lease, 1, 2, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    target_generation :=
      Guiyom.Display.Resource_Pool.Tester
        .current_render_target_generation_for_test (display.all, handle);
    Guiyom.Display.commit_renderer_frame
      (lease, 1, 2, target_generation, committed);
    Guiyom.Display.release (lease);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then accepted and then target_ready and then
       committed and then target_generation = 1,
       "Shutdown recovery fixture must publish one presentable frame.");

    Guiyom.Display.XCB.Shutdown_Tester.block_next_present
      (display.all, present_barrier);
    hook_armed := True;
    display.commit_present_buffer (handle, 1);
    present_entered := wait_for_xcb_present_entered (present_barrier);

    Clair.Test.Assertions.assert_true
      (reporter,
       present_entered,
       "XCB present must admit the frame before target invalidation.");

    if not present_entered then
      cleanup;
      return;
    end if;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.XCB.Shutdown_Tester.resource_reference_count
         (display.all, handle),
       2,
       "Blocked XCB present must own its outer and nested resource leases.");

    Guiyom.Display.Resource_Pool.Tester.invalidate_renderer_target_for_test
      (display.all, handle);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (display.all, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Shutdown fixture must revoke target admission before recovery.");

    Guiyom.Session.Shutdown_Tester.restart_renderer_with_delegate
      (self     => session,
       delegate =>
         (user_data => Guiyom.Session.Widget_Bridge.to_address (session'unchecked_access),
          render    => blocked_target_recovery'access));

    stop_count_before_finalize :=
      Guiyom.Session.Tester.renderer_worker_stop_count (session);

    job.target_handle          := handle;
    job.target_width           := 200;
    job.target_height          := 100;
    job.configuration_revision := 2;
    Guiyom.Session.Widget_Bridge.submit_render (session, job);

    entered := wait_for_render_entered;
    Clair.Test.Assertions.assert_true
      (reporter,
       entered,
       "Renderer callback must reach deferred target recovery.");

    if not entered then
      cleanup;
      return;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       render_lease_valid and then render_recovery_deferred and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (display.all, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION and then
       Guiyom.Display.XCB.Shutdown_Tester.resource_reference_count
         (display.all, handle) = 3,
       "Backend presentation must defer recovery with all leases pinned.");

    declare
      worker : Finalize_Worker (session'unchecked_access);
    begin
      worker.start;
      started := wait_for_finalize_started;

      if started then
        worker_pending := finalize_remained_pending;
      end if;

      render_release   := True;
      render_done      := wait_for_render_completed;
      renderer_stopped := wait_for_renderer_stop_count
        (session, stop_count_before_finalize + 1);

      if renderer_stopped then
        present_pending := finalize_remained_pending and then
          not Guiyom.Display.XCB.Shutdown_Tester.blocked_present_completed
            (present_barrier);
      end if;

      release_present_barrier;
      present_done  := wait_for_xcb_present_completed (present_barrier);
      finalize_done := wait_for_finalize_completed;

      if not finalize_done then
        abort worker;
      end if;
    end;

    if finalize_done and then not finalize_failed then
      initialized := False;
      display     := null;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       started,
       "Session finalization must start during deferred target recovery.");
    Clair.Test.Assertions.assert_true
      (reporter,
       worker_pending,
       "Session finalization must wait for the recovery callback lease.");
    Clair.Test.Assertions.assert_true
      (reporter,
       render_done,
       "Deferred target recovery callback must finish after release.");
    Clair.Test.Assertions.assert_true
      (reporter,
       renderer_stopped,
       "Session finalization must join the renderer after callback release.");
    Clair.Test.Assertions.assert_true
      (reporter,
       present_pending,
       "Session finalization must still wait for backend presentation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       present_done,
       "XCB presentation must complete after its barrier is released.");
    Clair.Test.Assertions.assert_true
      (reporter,
       finalize_done,
       "Session finalization must complete after both owners release.");
    Clair.Test.Assertions.assert_false
      (reporter,
       render_failed,
       "Deferred target recovery callback must not fail during shutdown.");
    Clair.Test.Assertions.assert_false
      (reporter,
       finalize_failed,
       "Session finalization must not fail after target recovery is canceled.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_stop_count (session),
       stop_count_before_finalize + 1,
       "Target-recovery shutdown must join exactly one renderer worker.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).display_backend_crash_count = 0,
       "Target-recovery shutdown must not crash the display backend.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_shutdown_waits_for_deferred_target_recovery;

  procedure test_shutdown_waits_for_backend_present_leases
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session     : aliased Guiyom.Session.Context;
    display     : access Guiyom.Display.Context'class := null;
    handle      : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    initialized : Boolean := False;
    hook_armed  : Boolean := False;
    present_barrier : aliased
      Guiyom.Display.XCB.Shutdown_Tester.Present_Barrier;
    lease       : Guiyom.Display.Resource_Lease;
    accepted    : Boolean := False;
    committed   : Boolean := False;
    revision_advanced : Boolean := False;

    entered          : Boolean := False;
    started          : Boolean := False;
    remained_pending : Boolean := False;
    present_done     : Boolean := False;
    finalize_done    : Boolean := False;
    stop_count_before_finalize : Natural := 0;

    procedure release_present_barrier is
    begin
      if hook_armed then
        Guiyom.Display.XCB.Shutdown_Tester.release_blocked_present
          (present_barrier);
        hook_armed := False;
      end if;
    end release_present_barrier;

    procedure cleanup is
    begin
      release_present_barrier;

      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;

      if initialized then
        begin
          Guiyom.Session.XCB_Runtime_Fixture.finalize (session);
        exception
          when others =>
            null;
        end;
        initialized := False;
      end if;
    end cleanup;
  begin
    reset_finalize_state;

    Guiyom.Session.XCB_Runtime_Fixture.initialize (session);
    initialized := True;
    display     := Guiyom.Session.Widget_Bridge.get_display (session);

    Clair.Test.Assertions.assert_true
      (reporter,
       display.all in Guiyom.Display.XCB.Context'class,
       "Runtime fixture must provide an XCB display for backend " &
       "race coverage.");

    if display.all not in Guiyom.Display.XCB.Context'class then
      cleanup;
      return;
    end if;

    handle := display.allocate_handle (Guiyom.Window_Identity(1));
    create_native_target_for_test (session, display.all, handle, (1, 1));
    display.publish_surface_configuration
      (handle,
       (revision               => 2,
        scales                 => (others => Guiyom.UNIT_SCALE),
        logical_client_size    =>
          (present => True, value => (width => 1, height => 1)),
        physical_render_size   =>
          (present => True, value => (width => 1, height => 1)),
        presentation_available => True),
       revision_advanced);
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (display.all, handle, 1);
    display.acquire_resource_lease (handle, lease);
    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 0,
       configuration_revision => 2,
       accepted               => accepted);
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 0,
       configuration_revision => 2,
       target_generation      => 1,
       committed              => committed);
    if not revision_advanced or else not accepted or else not committed then
      raise Program_Error with
        "Shutdown present fixture could not publish frame provenance";
    end if;
    Guiyom.Display.release (lease);

    Guiyom.Display.XCB.Shutdown_Tester.block_next_present
      (display.all, present_barrier);
    hook_armed := True;
    display.commit_present_buffer (handle, 0);

    entered := wait_for_xcb_present_entered (present_barrier);
    Clair.Test.Assertions.assert_true
      (reporter,
       entered,
       "XCB present must reach the barrier while resource leases are held.");

    if not entered then
      cleanup;
      return;
    end if;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.XCB.Shutdown_Tester.resource_reference_count
         (display.all, handle),
       2,
       "Blocked XCB present must own outer and nested resource leases.");

    stop_count_before_finalize :=
      Guiyom.Session.Tester.renderer_worker_stop_count (session);

    declare
      worker : Finalize_Worker (session'unchecked_access);
    begin
      worker.start;
      started := wait_for_finalize_started;

      if started then
        remained_pending := finalize_remained_pending;
      end if;

      Guiyom.Display.XCB.Shutdown_Tester.release_blocked_present
          (present_barrier);
      hook_armed := False;

      present_done  := wait_for_xcb_present_completed (present_barrier);
      finalize_done := wait_for_finalize_completed;

      if not finalize_done then
        abort worker;
      end if;
    end;

    if finalize_done and then not finalize_failed then
      initialized := False;
      display     := null;
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       started,
       "Session finalization worker must start while XCB present is blocked.");
    Clair.Test.Assertions.assert_true
      (reporter,
       remained_pending,
       "Session finalization must wait for backend present resource leases.");
    Clair.Test.Assertions.assert_true
      (reporter,
       present_done,
       "XCB present must complete after its barrier is released.");
    Clair.Test.Assertions.assert_true
      (reporter,
       finalize_done,
       "Session finalization must complete after backend present returns.");
    Clair.Test.Assertions.assert_false
      (reporter,
       finalize_failed,
       "Session finalization must not fail after backend leases are released.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.renderer_worker_stop_count (session),
       stop_count_before_finalize + 1,
       "Session shutdown must stop its renderer before display teardown.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.get_diagnostics_snapshot
         (session).display_backend_crash_count = 0,
       "Present-lease shutdown must not crash the display backend.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_shutdown_waits_for_backend_present_leases;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session shutdown waits for renderer resource lease",
       test_shutdown_waits_for_render_resource_lease'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session shutdown waits for deferred target recovery",
       test_shutdown_waits_for_deferred_target_recovery'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Session shutdown waits for backend present resource leases",
       test_shutdown_waits_for_backend_present_leases'access);
  end run;

end Tests.Session_Shutdown_Races;
