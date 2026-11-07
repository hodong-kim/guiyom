-- ============================================================================
-- tests-multi_session_runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Real_Time;
with Ada.Text_IO;
with Interfaces;
with System;
with System.Address_To_Access_Conversions;
with Guiyom.Renderer;
with Guiyom.Render_Commands;
with Guiyom.Runtime.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Window_Control;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display;
with Guiyom.Display.Reference_Provider;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Font_Provider;
with Guiyom.Fonts.Skia;
with Guiyom.Fonts.Skia.Tester;
with Guiyom.Graphics_Provider;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Raster_Allocation;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Text_Layout_Provider;
with Skia.FontMgr;

package body Tests.Multi_Session_Runtime is

  use type Guiyom.Raster_Allocation.Reservation_Attempt_Result;

  use type Clair.Status.Code;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;
  use type Guiyom.Runtime.State;
  use type Guiyom.Raster_Allocation.Budget_Access;
  use type Guiyom.Raster_Allocation_Byte_Count;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Standard.Skia.FontMgr.Handle;

  type Runtime_Fixture is limited record
    display_owner   : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    runtime         : aliased Guiyom.Runtime.Context;
    display_ready   : Boolean := False;
    profile_ready   : Boolean := False;
    runtime_ready   : Boolean := False;
  end record;


  function profile (fixture : Runtime_Fixture)
  return Guiyom.Rendering_Profile.Profile_Access is
  begin
    return Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
      (fixture.profile_fixture);
  end profile;

  procedure initialize_runtime_fixture
    (fixture : in out Runtime_Fixture;
     config  : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider
      (fixture.display_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Multi-session Display Provider creation failed";
    end if;
    fixture.display_ready := True;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (fixture.profile_fixture);
    if status /= Clair.Status.OK then
      raise Program_Error with "Multi-session Skia profile creation failed";
    end if;
    fixture.profile_ready := True;

    status := Guiyom.Runtime.initialize
      (fixture.runtime,
       Guiyom.Display.Reference_Provider.get_provider (fixture.display_owner),
       profile (fixture),
       config);
    if status /= Clair.Status.OK then
      raise Program_Error with "Multi-session Runtime initialization failed";
    end if;
    fixture.runtime_ready := True;
  end initialize_runtime_fixture;

  procedure cleanup_session (session : in out Guiyom.Session.Context) is
  begin
    Guiyom.Session.finalize (session);
  exception
    when others =>
      null;
  end cleanup_session;

  procedure finalize_runtime_fixture (fixture : in out Runtime_Fixture)
  is
    status : Clair.Status.Code;
  begin
    if fixture.runtime_ready then
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Ready then
        status := Guiyom.Runtime.shutdown (fixture.runtime);
        if status /= Clair.Status.OK then
          raise Program_Error with "Multi-session Runtime shutdown failed";
        end if;
      end if;
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Closing then
        status := Guiyom.Runtime.finalize (fixture.runtime);
        if status /= Clair.Status.OK then
          raise Program_Error with "Multi-session Runtime finalization failed";
        end if;
      end if;
      fixture.runtime_ready := False;
    end if;

    if fixture.profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (fixture.profile_fixture);
      if status /= Clair.Status.OK then
        raise Program_Error with "Multi-session Skia profile destruction failed";
      end if;
      fixture.profile_ready := False;
    end if;

    if fixture.display_ready then
      status := Guiyom.Display.Reference_Provider.destroy_provider
        (fixture.display_owner);
      if status /= Clair.Status.OK then
        raise Program_Error with "Multi-session Display Provider destruction failed";
      end if;
      fixture.display_ready := False;
    end if;
  exception
    when others =>
      null;
  end finalize_runtime_fixture;

  procedure assert_font_service_usable
    (reporter : in out Clair.Test.Reporter.Context;
     session  : Guiyom.Session.Context;
     message  : String)
  is
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Widget_Bridge.get_display (session);
    manager : constant Standard.Skia.FontMgr.Handle :=
      Guiyom.Fonts.Skia.get_font_manager;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       display /= null and then
       manager /= Standard.Skia.FontMgr.Null_Handle,
       message);
  end assert_font_service_usable;

  procedure assert_font_manager_released
    (reporter : in out Clair.Test.Reporter.Context;
     message  : String) is
  begin
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Fonts.Skia.Tester.get_manager_share_count,
       0,
       message);
  end assert_font_manager_released;

  procedure test_two_sessions_share_one_runtime_profile
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture   : Runtime_Fixture;
    session_a : Guiyom.Session.Context;
    session_b : Guiyom.Session.Context;
  begin
    initialize_runtime_fixture (fixture);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 1,
       "One Runtime profile must own one active FontCollection share.");

    Guiyom.Session.initialize (session_a, fixture.runtime);
    Guiyom.Session.initialize (session_b, fixture.runtime);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (fixture.runtime), 2,
       "Two Sessions must publish two leases on one Runtime.");
    assert_font_service_usable
      (reporter, session_a, "Session A must use the Runtime's Font resources.");
    assert_font_service_usable
      (reporter, session_b, "Session B must use the Runtime's Font resources.");

    Guiyom.Session.finalize (session_a);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Runtime.get_active_session_count (fixture.runtime), 1,
       "Finalizing Session A must preserve Session B's Runtime lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 1,
       "Session finalization must not release Runtime-owned Font Providers.");
    assert_font_service_usable
      (reporter, session_b, "Session B fonts must survive Session A finalization.");

    Guiyom.Session.finalize (session_b);
    finalize_runtime_fixture (fixture);
    assert_font_manager_released
      (reporter, "The Runtime profile release must retire its final Font share.");
  exception
    when others =>
      cleanup_session (session_a);
      cleanup_session (session_b);
      finalize_runtime_fixture (fixture);
      raise;
  end test_two_sessions_share_one_runtime_profile;

  procedure test_two_sessions_share_one_raster_budget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture   : Runtime_Fixture;
    session_a : Guiyom.Session.Context;
    session_b : Guiyom.Session.Context;
    display_a : access Guiyom.Display.Context'class;
    display_b : access Guiyom.Display.Context'class;
    budget_a  : Guiyom.Raster_Allocation.Budget_Access;
    budget_b  : Guiyom.Raster_Allocation.Budget_Access;
    first     : Guiyom.Raster_Allocation.Reservation;
    second    : Guiyom.Raster_Allocation.Reservation;
    first_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    second_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state     : Guiyom.Raster_Allocation.Budget_Snapshot;
    result    : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    woke      : Boolean;
    config    : constant Guiyom.Runtime.Configuration :=
      (raster_allocation_byte_budget => 10_000);
  begin
    initialize_runtime_fixture (fixture, config);
    Guiyom.Session.initialize (session_a, fixture.runtime);
    Guiyom.Session.initialize (session_b, fixture.runtime);

    display_a := Guiyom.Session.Widget_Bridge.get_display (session_a);
    display_b := Guiyom.Session.Widget_Bridge.get_display (session_b);
    budget_a := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_control_for_test (display_a.all);
    budget_b := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_control_for_test (display_b.all);

    Clair.Test.Assertions.assert_true
      (reporter,
       budget_a /= null and then budget_a = budget_b,
       "Two Sessions from one Runtime must borrow one aggregate raster budget.");

    result := Guiyom.Raster_Allocation.try_reserve
      (budget_a, 6_000, first, first_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "Session A aggregate reservation failed";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget_b, 5_000, second, second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget_a.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Waiting and then
       state.reserved_bytes = 6_000 and then state.waiter_count = 1,
       "Session B must observe Session A bytes in the shared Runtime ceiling.");

    Guiyom.Raster_Allocation.cancel_wait (budget_b, second_waiter);
    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget_b, second_waiter);
    if woke then
      raise Program_Error with
        "Session B cancelled aggregate wait unexpectedly received capacity";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget_b, 4_000, second, second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget_a.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       state.reserved_bytes = 10_000 and then state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Two Sessions must share the exact aggregate capacity boundary.");

    Guiyom.Raster_Allocation.release (second);
    Guiyom.Raster_Allocation.release (first);

    Guiyom.Session.finalize (session_a);
    Guiyom.Session.finalize (session_b);
    finalize_runtime_fixture (fixture);
  exception
    when others =>
      if Guiyom.Raster_Allocation.is_active (second) then
        Guiyom.Raster_Allocation.release (second);
      end if;
      if Guiyom.Raster_Allocation.is_active (first) then
        Guiyom.Raster_Allocation.release (first);
      end if;
      cleanup_session (session_a);
      cleanup_session (session_b);
      finalize_runtime_fixture (fixture);
      raise;
  end test_two_sessions_share_one_raster_budget;

  procedure test_two_runtimes_own_distinct_profiles
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first     : Runtime_Fixture;
    second    : Runtime_Fixture;
    session_a : Guiyom.Session.Context;
    session_b : Guiyom.Session.Context;
    profile_a : Guiyom.Rendering_Profile.Profile_Access;
    profile_b : Guiyom.Rendering_Profile.Profile_Access;
  begin
    initialize_runtime_fixture (first);
    initialize_runtime_fixture (second);
    profile_a := profile (first);
    profile_b := profile (second);

    Clair.Test.Assertions.assert_true
      (reporter,
       profile_a /= profile_b and then
       Guiyom.Rendering_Profile.get_graphics_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_graphics_provider (profile_b.all) and then
       Guiyom.Rendering_Profile.get_font_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_font_provider (profile_b.all) and then
       Guiyom.Rendering_Profile.get_text_layout_provider (profile_a.all) /=
         Guiyom.Rendering_Profile.get_text_layout_provider (profile_b.all),
       "Distinct Runtime owners must publish distinct Skia profile/provider objects.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 2,
       "Two distinct Runtime Font Providers must share only the process " &
       "FontCollection.");

    Guiyom.Session.initialize (session_a, first.runtime);
    Guiyom.Session.initialize (session_b, second.runtime);
    assert_font_service_usable
      (reporter, session_a,
       "Runtime A Session must use the shared FontCollection.");
    assert_font_service_usable
      (reporter, session_b,
       "Runtime B Session must use the shared FontCollection.");

    Guiyom.Session.finalize (session_a);
    finalize_runtime_fixture (first);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 1,
       "Finalizing Runtime A must preserve Runtime B's FontCollection share.");
    assert_font_service_usable
      (reporter, session_b, "Runtime B must survive Runtime A owner destruction.");

    Guiyom.Session.finalize (session_b);
    finalize_runtime_fixture (second);
    assert_font_manager_released
      (reporter, "The process FontCollection must retire after Runtime B exits.");
  exception
    when others =>
      cleanup_session (session_a);
      cleanup_session (session_b);
      finalize_runtime_fixture (first);
      finalize_runtime_fixture (second);
      raise;
  end test_two_runtimes_own_distinct_profiles;

  procedure test_failed_session_preserves_active_peer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture   : Runtime_Fixture;
    failed    : Guiyom.Session.Context;
    active    : Guiyom.Session.Context;
    raised    : Boolean := False;
  begin
    initialize_runtime_fixture (fixture);
    Guiyom.Session.initialize (active, fixture.runtime);
    Guiyom.Session.Tester.fail_display_creation_after_channels_once (failed);
    begin
      Guiyom.Session.initialize (failed, fixture.runtime);
    exception
      when Storage_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then Guiyom.Runtime.get_active_session_count (fixture.runtime) = 1,
       "Failed Session initialization must roll back only its own Runtime lease.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Guiyom.Fonts.Skia.Tester.get_manager_share_count, 1,
       "Failed Session initialization must not release Runtime-owned Providers.");
    assert_font_service_usable
      (reporter, active, "The active Session must survive its peer's rollback.");

    Guiyom.Session.finalize (active);
    finalize_runtime_fixture (fixture);
    assert_font_manager_released
      (reporter, "Failure isolation must preserve final FontCollection cleanup.");
  exception
    when others =>
      cleanup_session (failed);
      cleanup_session (active);
      finalize_runtime_fixture (fixture);
      raise;
  end test_failed_session_preserves_active_peer;

  procedure test_hidden_windows_retain_real_raster_resources
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Windows renames Guiyom.Widget.Window;
    package WT renames Guiyom.Widget.Window.Tester;
    package Pool renames Guiyom.Display.Resource_Pool.Tester;
    package Reference renames Guiyom.Display.Reference_Provider;
    package Commands renames Guiyom.Render_Commands;
    use type Ada.Real_Time.Time;
    use type Interfaces.Unsigned_32;
    use type System.Address;
    use type Guiyom.Frame_Index;
    use type Guiyom.Renderer.Render_Target_Generation;
    fixture : Runtime_Fixture;
    sessions : array (1 .. 2) of aliased Guiyom.Session.Context;
    windows_owned : array (1 .. 2) of Windows.Handle :=
      [others => Windows.NULL_HANDLE];
    displays : array (1 .. 2) of access Guiyom.Display.Context'class;
    handles : array (1 .. 2) of Guiyom.Window_Handle :=
      [others => Guiyom.NULL_WINDOW_HANDLE];
    live, paused : array (1 .. 2) of Boolean := [others => False];
    shown, hidden : array (1 .. 2) of Natural := [others => 0];
    width : constant := 64;
    height : constant := 48;
    per_window : constant Guiyom.Raster_Allocation_Byte_Count :=
      width * height * 4 * Guiyom.MAX_FRAMES_IN_FLIGHT;
    type Pixel_Buffer is array (0 .. width * height - 1) of Interfaces.Unsigned_32;
    package Pixels is new System.Address_To_Access_Conversions (Pixel_Buffer);
    type Backing_Array is array (Guiyom.Frame_Index) of System.Address;
    type Raster_Observation is record
      renderer : System.Address := System.Null_Address;
      backing : Backing_Array := [others => System.Null_Address];
      generation : Guiyom.Renderer.Render_Target_Generation :=
        Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    end record;
    baseline : array (1 .. 2) of Raster_Observation;
    lease : Guiyom.Display.Resource_Lease;
    guard, uncertain, cleanup_attempted : Boolean := False;
    batch : Commands.Batch;

    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true (reporter, condition, message);
      if not condition then
        raise Program_Error with message;
      end if;
    end check;

    procedure release_frame is
    begin
      if guard then
        uncertain := True;
        Guiyom.Display.end_present_frame (lease);
        guard := False; uncertain := False;
      end if;
      if Guiyom.Display.is_valid (lease) then
        uncertain := True;
        Guiyom.Display.release (lease);
        uncertain := False;
      end if;
    end release_frame;

    procedure resume (owner : Positive) is
    begin
      if paused(owner) then
        Reference.resume_control_processing (displays(owner).all);
        paused(owner) := False;
      end if;
    end resume;

    -- Counter + exact committed revision settle each transition. The existing
    -- consumer handoff excludes DCTR processing during each observation.
    -- No Session visual opportunities are dispatched; only this fixture draws.
    procedure settle (owner : Positive; retired : Boolean := False) is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds (2);
      snapshot : Guiyom.Display.Resource_Snapshot;
      found, done : Boolean;
      revision : Guiyom.Window_Control.Control_Revision;
    begin
      check (not Guiyom.Display.is_valid(lease) and then not guard,
        "Visibility and retirement are not pinned by fixture resource leases");
      if not retired then
        revision := WT.control_revision_for_test (windows_owned(owner));
      end if;
      Guiyom.Session.Tester.publish_control_commands_for_test (sessions(owner));
      resume (owner);
      loop
        Reference.pause_control_processing (displays(owner).all);
        paused(owner) := True;
        found := displays(owner).snapshot_resource (handles(owner), snapshot);
        done := not found and then retired;
        if found and then not retired then
          displays(owner).acquire_resource_lease (handles(owner), lease);
          done := Guiyom.Display.is_valid(lease)
            and then not Guiyom.Display.is_control_revision_newer(lease, revision)
            and then not Guiyom.Display.is_control_revision_stale(lease, revision)
            and then Reference.shown_window_count(displays(owner).all) = shown(owner)
            and then Reference.hidden_window_count(displays(owner).all) = hidden(owner);
          release_frame;
        end if;
        exit when done;
        resume (owner);
        if Ada.Real_Time.Clock >= deadline then
          raise Program_Error with "Reference Window control did not settle";
        end if;
        delay 0.001;
      end loop;
      check (done, "The exact Window control transition completed");
    end settle;

    procedure ledger (expected : Guiyom.Raster_Allocation_Byte_Count) is
      state : constant Guiyom.Raster_Allocation.Budget_Snapshot :=
        Guiyom.Runtime.Tester.raster_budget_snapshot (fixture.runtime);
    begin
      check (state.reserved_bytes = expected and then state.waiter_count = 0
        and then state.granted_waiter_count = 0,
        "Shared Runtime raster ledger expected" & expected'Image &
        " actual" & state.reserved_bytes'Image & " waiters" &
        state.waiter_count'Image & " grants" & state.granted_waiter_count'Image);
    end ledger;

    procedure observe
      (owner : Positive; paint, capture : Boolean;
       color : Guiyom.Color_RGBA := Guiyom.COLOR_WHITE;
       expected_pixel : Interfaces.Unsigned_32 := 16#FFFF_FFFF#)
    is
      current : Raster_Observation;
      accepted, ready, committed : Boolean;
      frame : Guiyom.Display.Resource_Frame_Snapshot;
      generation : Guiyom.Renderer.Render_Target_Generation;
      configuration : Guiyom.Window_Control.Surface_Configuration;
    begin
      check (paused(owner), "Resource observation requires the consumer handoff");
      displays(owner).acquire_resource_lease(handles(owner), lease);
      check (Guiyom.Display.is_valid(lease), "The Window resource is still live");
      configuration := Pool.surface_configuration(displays(owner).all, handles(owner));
      if paint then
        uncertain := True;
        Commands.clear(batch);
        uncertain := False;
        batch.commands.append
          (Commands.Command'(action => Commands.Clear, clear_color => color));
        Guiyom.Display.resize_renderer_if_needed(lease, width, height, ready);
        check (ready, "The real Skia renderer admitted its raster allocation");
      end if;
      current.renderer := Pool.renderer_identity_for_test(lease);
      check (current.renderer /= System.Null_Address, "A real renderer exists");
      for slot in Guiyom.Frame_Index loop
        if paint then
          Guiyom.Display.begin_renderer_frame
            (lease, slot, configuration.revision, accepted);
          check (accepted, "The configured frame was admitted");
          Guiyom.Display.draw_renderer_batch(lease, batch, slot, generation);
          Guiyom.Display.commit_renderer_frame
            (lease, slot, configuration.revision, generation, committed);
          check (committed, "The completed raster frame was committed");
        end if;
        Guiyom.Display.begin_present_frame(lease, slot, accepted);
        guard := accepted;
        check (accepted, "The committed frame is available under a present guard");
        frame := Guiyom.Display.snapshot_present_frame(lease, slot);
        check (frame.valid and then frame.width = width and then frame.height = height
          and then frame.pixels /= System.Null_Address,
          "The guarded frame has the expected real backing extent");
        current.backing(slot) := frame.pixels;
        if slot = Guiyom.Frame_Index'First then
          current.generation := frame.target_generation;
        end if;
        check (frame.target_generation = current.generation
          and then current.generation /= Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
          "All four backing slots retain one current target generation");
        declare
          content : constant Pixels.Object_Pointer := Pixels.To_Pointer(frame.pixels);
          matches : Boolean := True;
        begin
          for pixel of content.all loop
            matches := matches and then pixel = expected_pixel;
          end loop;
          check (matches, "Every pixel matches the submitted clear color");
        end;
        uncertain := True;
        Guiyom.Display.end_present_frame(lease);
        guard := False; uncertain := False;
      end loop;
      release_frame;
      check (Pool.renderer_reserved_bytes_for_test(displays(owner).all, handles(owner))
        = per_window, "Each Window retains exactly its four-slot reservation");
      if capture then
        baseline(owner) := current;
      else
        check (current = baseline(owner),
          "Renderer identity, four backing addresses and generation survive Hide/Show");
      end if;
    end observe;

    procedure destroy_window (owner : Positive) is
    begin
      if not windows_owned(owner).is_null then
        uncertain := True;
        Windows.destroy(windows_owned(owner));
        uncertain := False;
      end if;
    end destroy_window;

    procedure reclaim (owner : Positive) is
      before : constant Natural :=
        Reference.diagnostics(fixture.display_owner).physical_destroy_count;
    begin
      check (paused(owner) and then not Guiyom.Display.is_valid(lease)
        and then not guard and then displays(owner).has_deferred_resources,
        "Logical retirement leaves an unpinned deferred resource for cleanup");
      -- Reference does not schedule native reclamation. Supply one explicit
      -- cleanup opportunity under the existing exclusive consumer handoff.
      uncertain := True;
      displays(owner).cleanup_deferred_resources;
      uncertain := False;
      check (Reference.diagnostics(fixture.display_owner).physical_destroy_count
        = before + 1 and then not displays(owner).has_deferred_resources,
        "One cleanup opportunity physically reclaims exactly the retired Window");
    end reclaim;

    procedure cleanup is
      status : Clair.Status.Code;
    begin
      if cleanup_attempted or else uncertain then
        raise Program_Error with "Uncertain resource cleanup cannot be retried";
      end if;
      cleanup_attempted := True;
      release_frame;
      for owner in reverse live'Range loop
        if live(owner) then
          resume(owner);
          destroy_window(owner);
          uncertain := True;
          Guiyom.Session.finalize(sessions(owner));
          live(owner) := False; uncertain := False;
        end if;
      end loop;
      uncertain := True;
      Commands.clear(batch);
      uncertain := False;
      if fixture.runtime_ready then
        uncertain := True;
        status := Guiyom.Runtime.shutdown(fixture.runtime);
        check (status = Clair.Status.OK, "Runtime shutdown succeeds");
        status := Guiyom.Runtime.finalize(fixture.runtime);
        check (status = Clair.Status.OK, "Runtime finalization succeeds");
        fixture.runtime_ready := False; uncertain := False;
      end if;
      if fixture.profile_ready then
        uncertain := True;
        status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
          (fixture.profile_fixture);
        check (status = Clair.Status.OK, "The Skia profile has no outstanding owner");
        fixture.profile_ready := False; uncertain := False;
      end if;
      if fixture.display_ready then
        uncertain := True;
        status := Reference.destroy_provider(fixture.display_owner);
        check (status = Clair.Status.OK, "The Display Provider has no outstanding owner");
        fixture.display_ready := False; uncertain := False;
      end if;
    end cleanup;
  begin
    initialize_runtime_fixture(fixture);
    for owner in live'Range loop
      Guiyom.Session.initialize(sessions(owner), fixture.runtime);
      live(owner) := True;
      displays(owner) := Guiyom.Session.Widget_Bridge.get_display(sessions(owner));
      windows_owned(owner) := Windows.create
        (sessions(owner)'Unchecked_Access, (width, height), "Retained raster",
         dismissal_policy => Windows.Hide_On_Close);
      handles(owner) := windows_owned(owner).get_handle;
      windows_owned(owner).set_visible(True);
      shown(owner) := 1;
      settle(owner);
      -- Reference has no physical surface. Configure the actual Window resource
      -- through existing fixture APIs; do not allocate a substitute resource.
      displays(owner).acquire_resource_lease(handles(owner), lease);
      Guiyom.Display.set_native_handle(lease, System'To_Address(owner));
      Guiyom.Display.set_native_size(lease, width, height);
      release_frame;
      declare
        advanced : Boolean;
      begin
        displays(owner).publish_surface_configuration
          (handles(owner),
           (revision => 1, scales => (others => Guiyom.UNIT_SCALE),
            logical_client_size => (present => True, value => (width, height)),
            physical_render_size => (present => True, value => (width, height)),
            presentation_available => True), advanced);
        check (advanced, "The reference surface configuration was published");
      end;
      observe(owner, paint => True, capture => True);
    end loop;
    ledger(2 * per_window);
    for cycle in 1 .. 8 loop
      for owner in live'Range loop
        windows_owned(owner).request_close;
        hidden(owner) := hidden(owner) + 1;
        settle(owner);
        check (not windows_owned(owner).is_visible,
          "Hide-on-close commits logical invisibility");
        observe(owner, paint => False, capture => False);
        ledger(2 * per_window);
        windows_owned(owner).set_visible(True);
        shown(owner) := shown(owner) + 1;
        settle(owner);
        observe(owner, paint => False, capture => False);
      end loop;
    end loop;
    destroy_window(1);
    settle(1, retired => True);
    reclaim(1);
    ledger(per_window);
    resume(1);
    uncertain := True;
    Guiyom.Session.finalize(sessions(1));
    live(1) := False; uncertain := False;
    check (Guiyom.Runtime.get_active_session_count(fixture.runtime) = 1,
      "The peer retains the only remaining Session lease");
    observe(2, paint => True, capture => False,
      color => Guiyom.COLOR_BLACK, expected_pixel => 16#FF00_0000#);
    ledger(per_window);
    destroy_window(2);
    settle(2, retired => True);
    reclaim(2);
    ledger(0);
    cleanup;
    assert_font_manager_released(reporter, "Retained Window raster cleanup releases all owners");
  exception
    when original : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence(primary, original);
        if not cleanup_attempted and then not uncertain then
          begin
            cleanup;
          exception
            when secondary : others =>
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                "Retained raster secondary cleanup failure: " &
                Ada.Exceptions.Exception_Information(secondary));
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end test_hidden_windows_retain_real_raster_resources;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Sessions share one explicit Runtime profile lifetime",
       test_two_sessions_share_one_runtime_profile'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Sessions share one Runtime raster allocation budget",
       test_two_sessions_share_one_raster_budget'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Hide/Show retains real raster resources and Destroy isolates peer ownership",
       test_hidden_windows_retain_real_raster_resources'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Two Runtimes own distinct profiles and share only the FontCollection",
       test_two_runtimes_own_distinct_profiles'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed Session initialization preserves an active peer",
       test_failed_session_preserves_active_peer'access);
  end run;

end Tests.Multi_Session_Runtime;
