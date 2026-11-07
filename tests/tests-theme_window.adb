-- ============================================================================
-- tests-theme_window.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;

with Clair.Test.Assertions;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Lifecycle;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Session.Tester;
with Guiyom.Theme;
with Guiyom.Widget;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;

package body Tests.Theme_Window is

  use type Guiyom.Coord;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Disposition;
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase;
  use type Guiyom.Protocol.Window_Lifecycle.Pending_Release_State;
  use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
  use type Guiyom.Theme.Definition;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Window_Identity;

  type Probe_Widget is new Guiyom.Widget.Object with null record;

  type Probe_Access is access all Probe_Widget;
  type Theme_Definition_Reference is access constant Guiyom.Theme.Definition;
  type Window_Handle_Access is access all Guiyom.Widget.Window.Handle;

  protected type Start_Gate is
    entry wait;
    procedure open;
  private
    opened : Boolean := False;
  end Start_Gate;

  protected body Start_Gate is
    entry wait when opened is
    begin
      null;
    end wait;

    procedure open is
    begin
      opened := True;
    end open;
  end Start_Gate;

  type Start_Gate_Access is access all Start_Gate;

  protected type Setter_Result is
    procedure record_failure;
    function failures return Natural;
  private
    failure_count : Natural := 0;
  end Setter_Result;

  protected body Setter_Result is
    procedure record_failure is
    begin
      failure_count := failure_count + 1;
    end record_failure;

    function failures return Natural is
    begin
      return failure_count;
    end failures;
  end Setter_Result;

  type Setter_Result_Access is access all Setter_Result;

  task type Theme_Setter
    (target     : Window_Handle_Access;
     definition : Theme_Definition_Reference;
     gate       : Start_Gate_Access;
     result     : Setter_Result_Access);

  task body Theme_Setter is
  begin
    gate.wait;
    target.all.set_theme (definition.all);
  exception
    when others =>
      result.record_failure;
  end Theme_Setter;

  type Test_Fixture is limited record
    session             : aliased Guiyom.Session.Context;
    window              : aliased Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    probe               : Probe_Access := null;
    probe_attached      : Boolean := False;
    session_initialized : Boolean := False;
  end record;

  procedure finalize (fixture : in out Test_Fixture);

  procedure initialize (fixture : in out Test_Fixture) is
  begin
    Guiyom.Session.Runtime_Fixture.initialize (fixture.session);
    fixture.session_initialized := True;

    fixture.window := Guiyom.Widget.Window.create
                        (context             => fixture.session'unchecked_access,
                         initial_client_size =>
                           (width  => Guiyom.Extent(640),
                            height => Guiyom.Extent(480)),
                         title               => "Theme Window test");

    fixture.probe := new Probe_Widget;
    fixture.window.add_child (Guiyom.Widget.Widget_Access(fixture.probe));
    fixture.probe_attached := True;

    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (fixture.window);
  exception
    when others =>
      finalize (fixture);
      raise;
  end initialize;

  procedure finalize (fixture : in out Test_Fixture)
  is
    detached_probe : Guiyom.Widget.Widget_Access;
  begin
    if fixture.probe /= null and then not fixture.probe_attached then
      detached_probe := Guiyom.Widget.Widget_Access(fixture.probe);
      Guiyom.Widget.destroy (detached_probe);
      fixture.probe := null;
    end if;

    if not fixture.window.is_null then
      Guiyom.Widget.Window.destroy (fixture.window);
      fixture.probe          := null;
      fixture.probe_attached := False;
    end if;

    if fixture.session_initialized then
      Guiyom.Session.Runtime_Fixture.finalize (fixture.session);
      fixture.session_initialized := False;
    end if;
  end finalize;

  procedure capture_theme
    (fixture    : in out Test_Fixture;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision) is
  begin
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (fixture.window, definition, revision);
  end capture_theme;

  procedure clear_pending_work (fixture : in out Test_Fixture) is
  begin
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (fixture.window);
  end clear_pending_work;

  procedure assert_no_pending_work
    (fixture  : in out Test_Fixture;
     reporter : in out Clair.Test.Reporter.Context;
     message  : String)
  is
    layout_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window);
    paint_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_paint_pending (fixture.window);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       not layout_pending and then not paint_pending,
       message);
  end assert_no_pending_work;

  procedure assert_paint_only
    (fixture  : in out Test_Fixture;
     reporter : in out Clair.Test.Reporter.Context;
     message  : String)
  is
    layout_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window);
    paint_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_paint_pending (fixture.window);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       not layout_pending and then paint_pending,
       message);
  end assert_paint_only;

  procedure assert_measure_changed
    (fixture  : in out Test_Fixture;
     reporter : in out Clair.Test.Reporter.Context;
     message  : String)
  is
    layout_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_layout_pending (fixture.window);
    paint_pending : constant Boolean :=
      Guiyom.Widget.Window.Tester.is_paint_pending (fixture.window);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       layout_pending and then paint_pending,
       message);
  end assert_measure_changed;

  procedure test_null_handle_set_theme_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    definition : constant Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    original : constant Guiyom.Theme.Definition := definition;
    rejected : Boolean := False;
  begin
    begin
      window.set_theme (definition);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "A null Window Handle must reject set_theme with Program_Error.");
    Clair.Test.Assertions.assert_true
      (reporter,
       window.is_null,
       "Rejected null-Handle Theme mutation must preserve the null Handle.");
    Clair.Test.Assertions.assert_true
      (reporter,
       definition = original,
       "Rejected null-Handle Theme mutation must not alter caller state.");
  end test_null_handle_set_theme_rejected;

  procedure test_stale_handle_set_theme_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    stale : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    replacement : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    before_definition : Guiyom.Theme.Definition;
    after_definition : Guiyom.Theme.Definition;
    candidate : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    before_revision : Guiyom.Theme.Revision;
    after_revision : Guiyom.Theme.Revision;
    stale_identity : Guiyom.Window_Identity :=
      Guiyom.NULL_WINDOW_IDENTITY;
    replacement_identity : Guiyom.Window_Identity :=
      Guiyom.NULL_WINDOW_IDENTITY;
    session_initialized : Boolean := False;
    rejected : Boolean := False;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Stale Theme Handle");
    stale          := window;
    stale_identity :=
      Guiyom.Widget.Window.Tester.identity_for_test (stale);

    Guiyom.Widget.Window.destroy (window);
    Clair.Test.Assertions.assert_true
      (reporter,
       window.is_null and then not stale.is_null,
       "Destroy must clear only the owning Handle, not its stale copy.");

    replacement := Guiyom.Widget.Window.create
                     (context             => session'unchecked_access,
                      initial_client_size =>
                        (width  => Guiyom.Extent(640),
                         height => Guiyom.Extent(480)),
                      title               => "Replacement Theme Window");
    replacement_identity :=
      Guiyom.Widget.Window.Tester.identity_for_test (replacement);
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (replacement);
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (replacement, before_definition, before_revision);

    candidate.palette.background := Guiyom.COLOR_BLACK;
    begin
      stale.set_theme (candidate);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (replacement, after_definition, after_revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected,
       "A stale Window Handle must reject set_theme with Program_Error.");
    Clair.Test.Assertions.assert_true
      (reporter,
       stale_identity /= replacement_identity,
       "A replacement Window must not reuse the stale complete identity.");
    Clair.Test.Assertions.assert_true
      (reporter,
       before_definition = after_definition and then
         before_revision = after_revision,
       "A stale Handle must not mutate a replacement Window Theme.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Window.Tester.is_layout_pending (replacement) and then
         not Guiyom.Widget.Window.Tester.is_paint_pending (replacement),
       "A stale Handle must schedule no work on a replacement Window.");

    Guiyom.Widget.Window.destroy (replacement);
    Guiyom.Session.Runtime_Fixture.finalize (session);
    session_initialized := False;
  exception
    when others =>
      if not replacement.is_null then
        Guiyom.Widget.Window.destroy (replacement);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;
      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
      end if;
      raise;
  end test_stale_handle_set_theme_rejected;

  procedure test_active_call_destruction_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    stale : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    call : Guiyom.Widget.Window.Tester.Active_Call;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    committed : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    live_snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    retiring_snapshot :
      Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    theme_released_snapshot :
      Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    released_snapshot :
      Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    completed_before : Natural;
    completed_after : Natural;
    pending_gc_before : Natural;
    pending_gc_after : Natural;
    session_initialized : Boolean := False;
    call_active : Boolean := False;
    z_blocker_active : Boolean := False;
    new_call_rejected : Boolean := False;
    layout_pending : Boolean;
    paint_pending : Boolean;

    procedure cleanup is
    begin
      if call_active then
        Guiyom.Widget.Window.Tester.release_call_for_test (call);
        call_active := False;
      end if;

      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
      end if;

      if z_blocker_active then
        Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
          (session, 0);
        z_blocker_active := False;
      end if;

      if session_initialized then
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test
          (session);
        Guiyom.Session.Tester.process_widget_gc_for_test (session);
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(640),
                    height => Guiyom.Extent(480)),
                 title               => "Theme active call destruction");

    committed.palette.surface := Guiyom.COLOR_BLACK;
    window.set_theme (committed);
    Guiyom.Widget.Window.Tester.clear_pending_work_for_test (window);
    Guiyom.Widget.Window.Tester.capture_theme_for_test
      (window, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = committed and then revision = 1,
       "The lifecycle fixture must own the replacement Theme.");

    identity         := Guiyom.Widget.Window.Tester.identity_for_test (window);
    stale            := window;
    completed_before :=
      Guiyom.Session.Tester.completed_window_reclaim_count (session);
    pending_gc_before :=
      Guiyom.Session.Tester.pending_widget_gc_count (session);

    Guiyom.Widget.Window.Tester.acquire_call_for_test (window, call);
    call_active := True;
    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, live_snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       live_snapshot.generation_matches and then
         live_snapshot.state = Guiyom.Protocol.Window_Lifecycle.Live and then
         live_snapshot.active_call_count = 1 and then
         live_snapshot.object_present,
       "The held Registry call lease must account for one live call.");

    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, retiring_snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       window.is_null and then
         retiring_snapshot.generation_matches and then
         retiring_snapshot.state =
           Guiyom.Protocol.Window_Lifecycle.Retiring and then
         retiring_snapshot.active_call_count = 1 and then
         retiring_snapshot.object_present and then
         retiring_snapshot.retirement_retain_owned,
       "Destroy must retire the Registry entry while the old call remains.");
    Clair.Test.Assertions.assert_true
      (reporter,
       retiring_snapshot.cleanup_phase =
         Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started and then
         not retiring_snapshot.cleanup_in_progress and then
         not retiring_snapshot.cleanup_work_queued,
       "An active call must defer logical cleanup until the lease returns.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.completed_window_reclaim_count (session) =
         completed_before and then
       Guiyom.Session.Tester.pending_widget_gc_count (session) =
         pending_gc_before,
       "Registry reclaim must not start before the active call returns.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Window.Tester.lifecycle_state_with_call_for_test (call) =
         Guiyom.Protocol.Widget_Lifecycle.Alive,
       "An already admitted call must remain logically Alive until release.");

    begin
      stale.set_theme (committed);
    exception
      when Program_Error =>
        new_call_rejected := True;
    end;

    Guiyom.Widget.Window.Tester.capture_theme_with_call_for_test
      (call, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       new_call_rejected,
       "Retiring Registry state must reject every new Theme call lease.");
    Clair.Test.Assertions.assert_true
      (reporter,
       observed = committed and then revision = 1,
       "The already admitted call must retain coherent Theme state.");
    layout_pending :=
      Guiyom.Widget.Window.Tester.is_layout_pending_with_call_for_test (call);
    paint_pending :=
      Guiyom.Widget.Window.Tester.is_paint_pending_with_call_for_test (call);
    Clair.Test.Assertions.assert_true
      (reporter,
       not layout_pending and then not paint_pending,
       "Theme observation during retirement must schedule no Window work.");

    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, retiring_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       retiring_snapshot.active_call_count = 1 and then
         retiring_snapshot.cleanup_phase =
           Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started,
       "Theme observation must preserve deferred cleanup and call accounting.");

    Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
      (session, 1);
    z_blocker_active := True;
    Guiyom.Widget.Window.Tester.release_call_for_test (call);
    call_active := False;

    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, theme_released_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       theme_released_snapshot.generation_matches and then
         theme_released_snapshot.state =
           Guiyom.Protocol.Window_Lifecycle.Retiring and then
         theme_released_snapshot.active_call_count = 0 and then
         theme_released_snapshot.object_present and then
         theme_released_snapshot.cleanup_phase =
           Guiyom.Protocol.Window_Lifecycle.Reclaim_Execution_Deferred and then
         theme_released_snapshot.cleanup_disposition =
           Guiyom.Protocol.Window_Lifecycle.Deferred_To_Z and then
         theme_released_snapshot.deferred_schedule_published,
       "Call return must pass Theme release before Z-deferred reclamation.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.completed_window_reclaim_count (session) =
         completed_before and then
       Guiyom.Session.Tester.pending_widget_gc_count (session) =
         pending_gc_before,
       "The Z blocker must retain storage after Theme release.");

    Guiyom.Session.Tester.set_active_z_dispatch_snapshot_count_for_test
      (session, 0);
    z_blocker_active := False;
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);

    completed_after :=
      Guiyom.Session.Tester.completed_window_reclaim_count (session);
    Guiyom.Session.Tester.capture_window_registry_entry_for_test
      (session, identity, released_snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       completed_after = completed_before + 1,
       "Removing the Z blocker must complete one Registry reclaim.");
    Clair.Test.Assertions.assert_true
      (reporter,
       released_snapshot.active_call_count = 0 and then
         (not released_snapshot.generation_matches or else
          (not released_snapshot.object_present and then
           released_snapshot.final_release_state =
             Guiyom.Protocol.Window_Lifecycle.Released)),
       "Registry cleanup must remove the retired Window after call return.");

    pending_gc_after :=
      Guiyom.Session.Tester.pending_widget_gc_count (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       pending_gc_after = pending_gc_before,
       "Registry maintenance must drain the Window GC reclaim hold.");

    Guiyom.Session.Tester.process_widget_gc_for_test (session);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.pending_widget_gc_count (session),
       pending_gc_before,
       "A second Widget GC pass must find no leaked Window reclaim hold.");

    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    Guiyom.Session.Tester.process_widget_gc_for_test (session);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Session.Tester.completed_window_reclaim_count (session),
       completed_after,
       "Later maintenance must not reclaim the same Window twice.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_active_call_destruction_cleanup;

  procedure test_initial_theme_and_equal_no_op
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Test_Fixture;
    initial  : Guiyom.Theme.Definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    capture_theme (fixture, initial, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Theme.is_valid (initial),
       "A new Window must own a valid Theme Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "A new Window Theme Revision must start at zero.");

    fixture.window.set_theme (initial);
    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = initial,
       "An equal Theme setter must preserve the committed Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "An equal Theme setter must not increment Revision.");
    assert_no_pending_work
      (fixture,
       reporter,
       "An equal Theme setter must schedule no layout or paint work.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_initial_theme_and_equal_no_op;

  procedure test_change_classification_and_owned_value
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture           : Test_Fixture;
    current           : Guiyom.Theme.Definition;
    observed          : Guiyom.Theme.Definition;
    palette_change    : Guiyom.Theme.Definition;
    expected_palette  : Guiyom.Theme.Definition;
    typography_change : Guiyom.Theme.Definition;
    metrics_change    : Guiyom.Theme.Definition;
    revision          : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    capture_theme (fixture, current, revision);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "The classification test must start at Revision zero.");

    palette_change := current;
    palette_change.palette.view_background := Guiyom.COLOR_BLACK;
    expected_palette := palette_change;

    fixture.window.set_theme (palette_change);
    palette_change.palette.view_background :=
      current.palette.view_background;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(palette_change.palette.view_background.red),
       Natural(current.palette.view_background.red),
       "Caller view background storage must remain independently mutable.");

    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = expected_palette,
       "Window must own a copy instead of borrowing caller Theme storage.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       1,
       "A Palette change must increment Revision exactly once.");
    assert_paint_only
      (fixture,
       reporter,
       "A Palette-only Theme change must schedule paint only.");

    clear_pending_work (fixture);
    fixture.window.set_theme (expected_palette);
    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = expected_palette,
       "A repeated equal Theme must preserve the Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       1,
       "A repeated equal Theme must preserve Revision.");
    assert_no_pending_work
      (fixture,
       reporter,
       "A repeated equal Theme must schedule no work.");

    typography_change                              := expected_palette;
    typography_change.typography.default_font.Size :=
      typography_change.typography.default_font.Size + 1;

    fixture.window.set_theme (typography_change);
    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = typography_change,
       "A Typography change must commit the complete Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       2,
       "A Typography change must increment Revision exactly once.");
    assert_measure_changed
      (fixture,
       reporter,
       "A Typography change must schedule layout and paint.");

    clear_pending_work (fixture);
    metrics_change                         := typography_change;
    metrics_change.metrics.control_spacing :=
      metrics_change.metrics.control_spacing + 1;

    fixture.window.set_theme (metrics_change);
    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = metrics_change,
       "A Metrics change must commit the complete Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       3,
       "A Metrics change must increment Revision exactly once.");
    assert_measure_changed
      (fixture,
       reporter,
       "A Metrics change must schedule layout and paint.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_change_classification_and_owned_value;

  procedure test_component_metrics_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    current : Guiyom.Theme.Definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    previous_revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    capture_theme (fixture, current, revision);
    for field in 1 .. 4 loop
      previous_revision := revision;
      clear_pending_work (fixture);
      if field = 1 then
        current.metrics.image_button_padding :=
          current.metrics.image_button_padding + 1;
      elsif field = 2 then
        current.metrics.image_button_minimum_diameter :=
          current.metrics.image_button_minimum_diameter + 1;
      elsif field = 3 then
        current.metrics.expander_header_padding_vertical :=
          current.metrics.expander_header_padding_vertical + 1;
      else
        current.metrics.expander_header_minimum_height :=
          current.metrics.expander_header_minimum_height + 1;
      end if;
      fixture.window.set_theme (current);
      capture_theme (fixture, observed, revision);
      Clair.Test.Assertions.assert_true
        (reporter,
         observed = current and then revision = previous_revision + 1,
         "Each component metric publishes one complete Theme revision.");
      assert_measure_changed
        (fixture, reporter,
         "Each component metric schedules measurement and paint.");

      clear_pending_work (fixture);
      previous_revision := revision;
      fixture.window.set_theme (current);
      capture_theme (fixture, observed, revision);
      Clair.Test.Assertions.assert_true
        (reporter,
         observed = current and then revision = previous_revision,
         "Equal component metrics preserve the committed revision.");
      assert_no_pending_work
        (fixture, reporter, "Equal component metrics schedule no work.");
    end loop;
    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_component_metrics_invalidation;

  procedure test_mixed_change_prefers_measure_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture      : Test_Fixture;
    current      : Guiyom.Theme.Definition;
    mixed_change : Guiyom.Theme.Definition;
    observed     : Guiyom.Theme.Definition;
    revision     : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    capture_theme (fixture, current, revision);

    mixed_change                         := current;
    mixed_change.palette.background      := Guiyom.COLOR_BLACK;
    mixed_change.metrics.control_spacing :=
      mixed_change.metrics.control_spacing + 1;

    fixture.window.set_theme (mixed_change);
    capture_theme (fixture, observed, revision);

    Clair.Test.Assertions.assert_true
      (reporter,
       observed = mixed_change,
       "A mixed Theme change must commit the complete Definition.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       1,
       "A mixed Theme change must increment Revision exactly once.");
    assert_measure_changed
      (fixture,
       reporter,
       "Metrics must make a mixed Theme change schedule layout and paint.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_mixed_change_prefers_measure_invalidation;

  procedure test_concurrent_setters_serialize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture  : Test_Fixture;
    original : Guiyom.Theme.Definition;
    observed : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
  begin
    initialize (fixture);
    capture_theme (fixture, original, revision);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "The concurrency test must start at Revision zero.");
    clear_pending_work (fixture);

    declare
      first_definition : aliased Guiyom.Theme.Definition := original;
      second_definition : aliased Guiyom.Theme.Definition := original;
      gate   : aliased Start_Gate;
      result : aliased Setter_Result;
    begin
      first_definition.palette.background  := Guiyom.COLOR_BLACK;
      second_definition.palette.background := Guiyom.COLOR_TRANSPARENT;

      declare
        first : Theme_Setter
          (fixture.window'unchecked_access,
           first_definition'unchecked_access,
           gate'unchecked_access,
           result'unchecked_access);
        second : Theme_Setter
          (fixture.window'unchecked_access,
           second_definition'unchecked_access,
           gate'unchecked_access,
           result'unchecked_access);
        pragma unreferenced (first, second);
      begin
        gate.open;
      end;

      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         result.failures,
         0,
         "Concurrent Theme setters must complete without failure.");

      capture_theme (fixture, observed, revision);
      Clair.Test.Assertions.assert_equal_natural
        (reporter,
         Natural(revision),
         2,
         "Two distinct concurrent Theme setters must receive two Revisions.");
      Clair.Test.Assertions.assert_true
        (reporter,
         observed = first_definition or else
           observed = second_definition,
         "The committed Theme must be one complete concurrent candidate.");
    end;

    assert_paint_only
      (fixture,
       reporter,
       "Concurrent Palette setters must coalesce as paint-only work.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_concurrent_setters_serialize;

  procedure test_invalid_and_exhausted_changes_are_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture             : Test_Fixture;
    original            : Guiyom.Theme.Definition;
    observed            : Guiyom.Theme.Definition;
    invalid             : Guiyom.Theme.Definition;
    changed             : Guiyom.Theme.Definition;
    revision            : Guiyom.Theme.Revision;
    invalid_rejected    : Boolean := False;
    exhaustion_rejected : Boolean := False;
  begin
    initialize (fixture);
    capture_theme (fixture, original, revision);

    invalid                                := original;
    invalid.typography.default_font.Family :=
      Ada.Strings.Unbounded.Null_Unbounded_String;

    begin
      fixture.window.set_theme (invalid);
    exception
      when Constraint_Error =>
        invalid_rejected := True;
    end;

    capture_theme (fixture, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       invalid_rejected and then observed = original,
       "Invalid Theme input must leave the committed Definition unchanged.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Natural(revision),
       0,
       "Invalid Theme input must leave Revision unchanged.");
    assert_no_pending_work
      (fixture,
       reporter,
       "Invalid Theme input must schedule no work.");

    invalid := original;
    invalid.typography.default_font.size := Guiyom.Coord'last / 2 + 1;
    invalid_rejected := False;
    begin
      fixture.window.set_theme (invalid);
    exception
      when Constraint_Error =>
        invalid_rejected := True;
    end;
    capture_theme (fixture, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       invalid_rejected and then observed = original and then
       revision = Guiyom.Theme.INITIAL_REVISION,
       "An unrepresentable semantic-size baseline must not publish " &
       "Theme state.");
    assert_no_pending_work
      (fixture, reporter,
       "Rejected semantic-size baseline must schedule no work.");

    Guiyom.Widget.Window.Tester.set_theme_revision_for_test
      (fixture.window, Guiyom.Theme.Revision'last);
    clear_pending_work (fixture);

    changed                 := original;
    changed.palette.surface := Guiyom.COLOR_BLACK;

    begin
      fixture.window.set_theme (changed);
    exception
      when Constraint_Error =>
        exhaustion_rejected := True;
    end;

    capture_theme (fixture, observed, revision);
    Clair.Test.Assertions.assert_true
      (reporter,
       exhaustion_rejected and then observed = original,
       "Revision exhaustion must reject Theme publication atomically.");
    Clair.Test.Assertions.assert_true
      (reporter,
       revision = Guiyom.Theme.Revision'last,
       "Revision exhaustion must preserve the previous Revision.");
    assert_no_pending_work
      (fixture,
       reporter,
       "Revision exhaustion must schedule no work.");

    finalize (fixture);
  exception
    when others =>
      finalize (fixture);
      raise;
  end test_invalid_and_exhausted_changes_are_atomic;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Component Theme metrics publication and invalidation",
       test_component_metrics_invalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme null Handle rejection",
       test_null_handle_set_theme_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme stale Handle rejection",
       test_stale_handle_set_theme_rejected'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme active call destruction cleanup",
       test_active_call_destruction_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme initial state and equal no-op",
       test_initial_theme_and_equal_no_op'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme classification and value ownership",
       test_change_classification_and_owned_value'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme mixed-change invalidation precedence",
       test_mixed_change_prefers_measure_invalidation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme concurrent setter serialization",
       test_concurrent_setters_serialize'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window Theme rejection atomicity",
       test_invalid_and_exhausted_changes_are_atomic'access);
  end run;

end Tests.Theme_Window;
