-- ============================================================================
-- tests-c_host_context.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces.C;
with Interfaces.C.Strings;
with System;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.C;
with Guiyom.C.Tester;
with Guiyom.Display.Reference_Provider;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;

package body Tests.C_Host_Context is

  use type Clair.Status.Code;
  use type Interfaces.C.Strings.chars_ptr;
  use type Guiyom.C.C_Status;
  use type Guiyom.C.Context;
  use type Guiyom.C.Window;
  use type Guiyom.C.Widget;
  use type Guiyom.C.Listener_Id;
  use type Guiyom.C.C_Int64;
  use type Guiyom.C.C_Usable_Area_Query_Status;
  use type Guiyom.Coord;
  use type Guiyom.Runtime.State;

  C_FALSE : constant Interfaces.C.C_bool := Interfaces.C.C_bool'val (0);
  C_TRUE  : constant Interfaces.C.C_bool := Interfaces.C.C_bool'val (1);

  function c_bool_is_true (value : Interfaces.C.C_bool) return Boolean;
  pragma no_inline (c_bool_is_true);

  function c_bool_is_true (value : Interfaces.C.C_bool) return Boolean is
  begin
    return Interfaces.C.C_bool'pos (value) /= 0;
  end c_bool_is_true;

  function on_window_event
    (sender    : System.Address;
     event     : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
  with convention => c;

  function on_window_event
    (sender    : System.Address;
     event     : System.Address;
     user_data : System.Address) return Interfaces.C.C_bool
  is
    pragma unreferenced (sender, event, user_data);
  begin
    return Interfaces.C.C_bool(False);
  end on_window_event;

  type Test_Fixture is limited record
    display_owner  : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    runtime        : aliased Guiyom.Runtime.Context;
    context_handle : aliased Guiyom.C.Context := Guiyom.C.NULL_CONTEXT;
    provider_ready : Boolean := False;
    profile_ready     : Boolean := False;
    runtime_ready  : Boolean := False;
  end record;

  function context_slot
    (fixture : aliased in out Test_Fixture) return Guiyom.C.Context_Access is
  begin
    return Guiyom.C.Context_Access'(fixture.context_handle'unchecked_access);
  end context_slot;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure initialize_runtime (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider
      (fixture.display_owner);
    require_ok (status, "C host reference provider creation failed");
    fixture.provider_ready := True;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (fixture.profile_fixture);
    require_ok (status, "C host Skia profile creation failed");
    fixture.profile_ready := True;

    status := Guiyom.Runtime.initialize
      (fixture.runtime,
       Guiyom.Display.Reference_Provider.get_provider (fixture.display_owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
         (fixture.profile_fixture));
    require_ok (status, "C host Runtime initialization failed");
    fixture.runtime_ready := True;
  end initialize_runtime;

  procedure cleanup (fixture : aliased in out Test_Fixture)
  is
    c_status : Guiyom.C.C_Status;
    status   : Clair.Status.Code;
  begin
    if fixture.context_handle /= Guiyom.C.NULL_CONTEXT then
      c_status := Guiyom.C.context_destroy (context_slot (fixture));
      if c_status /= Guiyom.C.C_STATUS_OK then
        raise Program_Error with "C host context cleanup failed";
      end if;
    end if;

    if fixture.runtime_ready then
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Ready then
        status := Guiyom.Runtime.shutdown (fixture.runtime);
        require_ok (status, "C host Runtime shutdown failed");
      end if;
      status := Guiyom.Runtime.finalize (fixture.runtime);
      require_ok (status, "C host Runtime finalization failed");
      fixture.runtime_ready := False;
    end if;

    if fixture.profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (fixture.profile_fixture);
      require_ok (status, "C host Skia profile destruction failed");
      fixture.profile_ready := False;
    end if;

    if fixture.provider_ready then
      status := Guiyom.Display.Reference_Provider.destroy_provider
        (fixture.display_owner);
      require_ok (status, "C host reference provider destruction failed");
      fixture.provider_ready := False;
    end if;
  end cleanup;

  procedure explicit_host_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture    : aliased Test_Fixture;
    status     : Guiyom.C.C_Status;
    dispatched : aliased Interfaces.C.C_bool := C_FALSE;
    wrong_thread_status : Guiyom.C.C_Status := Guiyom.C.C_STATUS_OK;
    wrong_thread_completed : Boolean := False;

    task wrong_thread is
      entry run;
    end wrong_thread;

    task body wrong_thread is
      local_dispatched : aliased Interfaces.C.C_bool :=
        C_FALSE;
    begin
      select
        accept run do
          wrong_thread_status := Guiyom.C.context_iterate
            (fixture.context_handle,
             0,
             Guiyom.C.C_Bool_Access'(local_dispatched'unchecked_access));
          wrong_thread_completed := True;
        end run;
      or
        terminate;
      end select;
    end wrong_thread;

    wrong_destroy_status : Guiyom.C.C_Status := Guiyom.C.C_STATUS_OK;
    wrong_destroy_completed : Boolean := False;
    task wrong_destroy is
      entry run;
    end wrong_destroy;

    task body wrong_destroy is
    begin
      select
        accept run do
          wrong_destroy_status := Guiyom.C.context_destroy
            (context_slot (fixture));
          wrong_destroy_completed := True;
        end run;
      or
        terminate;
      end select;
    end wrong_destroy;
  begin
    initialize_runtime (fixture);

    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       fixture.context_handle /= Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 1,
       "C host creation must publish one explicit Session owner.");

    -- HANDLE readiness reaches IOCP through an asynchronous wait callback.
    -- Allow that bounded delivery while still requiring actual dispatch.
    status := Guiyom.C.context_iterate
      (fixture.context_handle,
       1_000,
       Guiyom.C.C_Bool_Access'(dispatched'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       c_bool_is_true (dispatched),
       "C host iteration must process the Session bootstrap opportunity.");

    dispatched := C_TRUE;
    status := Guiyom.C.context_iterate
      (fixture.context_handle,
       -1,
       Guiyom.C.C_Bool_Access'(dispatched'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       not c_bool_is_true (dispatched),
       "C host iteration must reject negative timeout values before dispatch.");

    wrong_thread.run;
    Clair.Test.Assertions.assert_true
      (reporter,
       wrong_thread_completed and then
       wrong_thread_status = Guiyom.C.C_STATUS_INVALID_STATE,
       "C host iteration must preserve the owned Event Loop thread affinity.");

    wrong_destroy.run;
    Clair.Test.Assertions.assert_true
      (reporter,
       wrong_destroy_completed and then
       wrong_destroy_status = Guiyom.C.C_STATUS_INVALID_STATE and then
       fixture.context_handle /= Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 1,
       "Wrong-thread destruction must retain all host cleanup ownership.");

    status := Guiyom.C.context_destroy (context_slot (fixture));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       fixture.context_handle = Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 0,
       "C host destruction must release Session and Event Loop ownership.");

    status := Guiyom.C.context_destroy (context_slot (fixture));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_HANDLE,
       "C host double destruction must be rejected rather than normalized.");

    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end explicit_host_lifecycle;

  procedure initialization_rollback
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : aliased Test_Fixture;
    status  : Guiyom.C.C_Status;
    diag    : Guiyom.Display.Reference_Provider.Diagnostic_Snapshot;
  begin
    initialize_runtime (fixture);
    Guiyom.Display.Reference_Provider.fail_next
      (fixture.display_owner,
       Guiyom.Display.Reference_Provider.Create_Before_Allocation);

    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    diag := Guiyom.Display.Reference_Provider.diagnostics
      (fixture.display_owner);

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INTERNAL_ERROR and then
       fixture.context_handle = Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 0 and then
       diag.live_instances = 0,
       "C host creation failure must roll back Session and Event Loop ownership.");

    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       fixture.context_handle /= Guiyom.C.NULL_CONTEXT,
       "C host storage and Runtime must remain reusable after complete rollback.");

    status := Guiyom.C.context_destroy (context_slot (fixture));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       fixture.context_handle = Guiyom.C.NULL_CONTEXT,
       "C host retry fixture must destroy normally after rollback recovery.");

    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end initialization_rollback;

  procedure window_facade_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : aliased Test_Fixture;
    window_handle : aliased Guiyom.C.Window := Guiyom.C.NULL_WINDOW;
    child         : Guiyom.C.Widget := Guiyom.C.NULL_WIDGET;
    listener_id   : aliased Guiyom.C.Listener_Id := 0;
    status        : Guiyom.C.C_Status;
    title         : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String ("C host window");
    button_text   : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String ("child");
    event_value : constant Guiyom.C.C_Event_Type :=
      Guiyom.C.C_EVENT_WINDOW_CLOSE;
    child_attached : Boolean := False;
    creation_accepted : aliased Interfaces.C.C_bool := C_TRUE;
    ownership_transferred : aliased Interfaces.C.C_bool := C_FALSE;

    function window_slot return Guiyom.C.Window_Access is
    begin
      return Guiyom.C.Window_Access'(window_handle'unchecked_access);
    end window_slot;

    procedure cleanup_window is
    begin
      if window_handle /= Guiyom.C.NULL_WINDOW then
        status := Guiyom.C.window_destroy (window_slot);
        if status /= Guiyom.C.C_STATUS_OK then
          raise Program_Error with "C Window cleanup failed";
        end if;
      end if;
      if child /= Guiyom.C.NULL_WIDGET and then not child_attached then
        Guiyom.C.widget_destroy (child);
        child := Guiyom.C.NULL_WIDGET;
      end if;
      Interfaces.C.Strings.Free (title);
      Interfaces.C.Strings.Free (button_text);
    end cleanup_window;
  begin
    initialize_runtime (fixture);
    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    if status /= Guiyom.C.C_STATUS_OK then
      raise Program_Error with "C Window fixture could not create host";
    end if;

    status := Guiyom.C.window_create
      (fixture.context_handle,
       0,
       100,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
       Guiyom.C.C_Bool_Access'(creation_accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       not c_bool_is_true (creation_accepted) and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C Window creation must reject non-positive client extents.");

    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
       Guiyom.C.C_Bool_Access'(creation_accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       c_bool_is_true (creation_accepted) and then
       window_handle /= Guiyom.C.NULL_WINDOW,
       "C Window creation must publish a separate generational facade.");

    status := Guiyom.C.context_destroy (context_slot (fixture));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_STATE and then
       fixture.context_handle /= Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 1,
       "A live C Window facade must keep its owning Context and Session alive.");

    child := Guiyom.C.widget_button_create (button_text);
    if child = Guiyom.C.NULL_WIDGET then
      raise Program_Error with "C Window fixture could not create child";
    end if;
    status := Guiyom.C.window_add_child
      (window_handle, child,
       Guiyom.C.C_Bool_Access'(ownership_transferred'unchecked_access));
    child_attached := c_bool_is_true (ownership_transferred);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then child_attached,
       "C Window add must report structural child ownership on success.");

    status := Guiyom.C.window_set_visible (window_handle, C_TRUE);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.C.C_STATUS_OK,
       "C Window visibility must use the generational Window facade.");

    listener_id := Guiyom.C.Listener_Id'last;
    status := Guiyom.C.window_add_listener
      (window_handle, event_value, null, System.NULL_ADDRESS,
       Guiyom.C.Listener_Id_Access'(listener_id'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then listener_id = 0,
       "C Window listener rejection must clear its output ID.");

    status := Guiyom.C.window_add_listener
      (window_handle, event_value, on_window_event'access, System.NULL_ADDRESS,
       Guiyom.C.Listener_Id_Access'(listener_id'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then listener_id /= 0,
       "C Window must register a typed Window-event listener.");

    status := Guiyom.C.window_remove_listener
      (window_handle, event_value, listener_id);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.C.C_STATUS_OK,
       "C Window must remove its listener through the same facade.");

    status := Guiyom.C.window_destroy (window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C Window destruction must consume and clear the facade.");
    child := Guiyom.C.NULL_WIDGET;
    child_attached := False;

    status := Guiyom.C.context_destroy (context_slot (fixture));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       fixture.context_handle = Guiyom.C.NULL_CONTEXT and then
       Guiyom.Runtime.get_active_session_count (fixture.runtime) = 0,
       "Context destruction must proceed after the last C Window facade ends.");

    cleanup_window;
    cleanup (fixture);
  exception
    when others =>
      cleanup_window;
      cleanup (fixture);
      raise;
  end window_facade_lifecycle;

  procedure window_position_and_usable_area_c_parity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : aliased Test_Fixture;
    window_handle : aliased Guiyom.C.Window := Guiyom.C.NULL_WINDOW;
    title         : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String ("C position/query parity");
    status        : Guiyom.C.C_Status;
    area          : aliased Guiyom.C.C_Usable_Area_Query_Result :=
      Guiyom.C.C_DEFAULT_USABLE_AREA_QUERY_RESULT;
    accepted      : aliased Interfaces.C.C_bool := C_TRUE;

    function window_slot return Guiyom.C.Window_Access is
    begin
      return Guiyom.C.Window_Access'(window_handle'unchecked_access);
    end window_slot;

    procedure set_area
      (query_status : Guiyom.Usable_Area_Query_Status;
       rect         : Guiyom.Rect := (others => 0)) is
    begin
      Guiyom.C.Tester.set_usable_area_result
        (fixture.context_handle,
         (status => query_status, area => rect));
    end set_area;

    procedure cleanup_window is
    begin
      if window_handle /= Guiyom.C.NULL_WINDOW then
        status := Guiyom.C.window_destroy (window_slot);
        if status /= Guiyom.C.C_STATUS_OK then
          raise Program_Error with "C parity Window cleanup failed";
        end if;
      end if;
      Interfaces.C.Strings.Free (title);
      title := Interfaces.C.Strings.Null_Ptr;
    end cleanup_window;
  begin
    initialize_runtime (fixture);
    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    if status /= Guiyom.C.C_STATUS_OK then
      raise Program_Error with "C parity fixture could not create host";
    end if;

    area :=
      (status   => Guiyom.C.C_USABLE_AREA_FAILED,
       reserved => 16#FFFF_FFFF#,
       x        => 11,
       y        => 22,
       width    => 33,
       height   => 44);
    status := Guiyom.C.context_query_usable_area
      (Guiyom.C.NULL_CONTEXT,
       10,
       20,
       Guiyom.C.C_Usable_Area_Query_Result_Access'(area'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_HANDLE and then
       area.status = Guiyom.C.C_USABLE_AREA_UNSUPPORTED and then
       area.reserved = 0 and then area.x = 0 and then area.y = 0 and then
       area.width = 0 and then area.height = 0,
       "C usable-area query must clear output before invalid-handle rejection.");

    status := Guiyom.C.context_query_usable_area
      (fixture.context_handle, 10, 20, null);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C usable-area query must reject a null result slot.");

    set_area
      (Guiyom.Usable_Area_Available,
       (x => -100, y => 30, width => 1920, height => 1040));
    status := Guiyom.C.context_query_usable_area
      (fixture.context_handle,
       10,
       20,
       Guiyom.C.C_Usable_Area_Query_Result_Access'(area'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       area.status = Guiyom.C.C_USABLE_AREA_AVAILABLE and then
       area.reserved = 0 and then area.x = -100 and then area.y = 30 and then
       area.width = 1920 and then area.height = 1040,
       "C usable-area query must preserve Available logical rectangle values.");

    set_area (Guiyom.Usable_Area_Unavailable);
    status := Guiyom.C.context_query_usable_area
      (fixture.context_handle,
       -5,
       6,
       Guiyom.C.C_Usable_Area_Query_Result_Access'(area'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       area.status = Guiyom.C.C_USABLE_AREA_UNAVAILABLE and then
       area.reserved = 0 and then area.x = 0 and then area.y = 0 and then
       area.width = 0 and then area.height = 0,
       "C usable-area Unavailable result must not publish stale rectangle data.");

    set_area (Guiyom.Usable_Area_Unsupported);
    status := Guiyom.C.context_query_usable_area
      (fixture.context_handle,
       0,
       0,
       Guiyom.C.C_Usable_Area_Query_Result_Access'(area'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       area.status = Guiyom.C.C_USABLE_AREA_UNSUPPORTED and then
       area.x = 0 and then area.y = 0 and then
       area.width = 0 and then area.height = 0,
       "C usable-area Unsupported result must remain distinct from call failure.");

    set_area (Guiyom.Usable_Area_Failed);
    status := Guiyom.C.context_query_usable_area
      (fixture.context_handle,
       0,
       0,
       Guiyom.C.C_Usable_Area_Query_Result_Access'(area'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       area.status = Guiyom.C.C_USABLE_AREA_FAILED and then
       area.x = 0 and then area.y = 0 and then
       area.width = 0 and then area.height = 0,
       "C usable-area Failed result must remain a semantic query outcome.");

    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       c_bool_is_true (accepted) and then
       window_handle /= Guiyom.C.NULL_WINDOW,
       "C position parity fixture must create a Window facade.");

    status := Guiyom.C.window_request_client_size
      (window_handle, 640, 480, null);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C Window client-size request must reject a null accepted output.");

    accepted := C_TRUE;
    status := Guiyom.C.window_request_client_size
      (window_handle,
       0,
       480,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       not c_bool_is_true (accepted),
       "C Window client-size request must reject non-positive extents.");

    accepted := C_TRUE;
    status := Guiyom.C.window_request_client_size
      (window_handle,
       640,
       480,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then not c_bool_is_true (accepted),
       "C Window client-size request must report unsupported capability.");

    Guiyom.C.Tester.set_client_size_request_supported
      (fixture.context_handle, True);
    status := Guiyom.C.window_request_client_size
      (window_handle,
       640,
       480,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then c_bool_is_true (accepted),
       "C Window client-size request must forward an accepted Ada request.");

    status := Guiyom.C.window_request_position
      (window_handle, -321, 456, null);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C Window position request must reject a null accepted output.");

    accepted := C_TRUE;
    status := Guiyom.C.window_request_position
      (window_handle,
       -321,
       456,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then not c_bool_is_true (accepted),
       "C Window position request must explicitly report unsupported capability.");

    Guiyom.C.Tester.set_absolute_position_supported
      (fixture.context_handle, True);
    status := Guiyom.C.window_request_position
      (window_handle,
       -321,
       456,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then c_bool_is_true (accepted),
       "C Window position request must forward an accepted generic Ada request.");

    status := Guiyom.C.window_destroy (window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C position parity Window must destroy normally.");

    accepted := C_TRUE;
    status := Guiyom.C.window_request_client_size
      (window_handle,
       1,
       2,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_HANDLE and then
       not c_bool_is_true (accepted),
       "C Window client-size rejection must clear accepted output first.");

    accepted := C_TRUE;
    status := Guiyom.C.window_request_position
      (window_handle,
       1,
       2,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_HANDLE and then
       not c_bool_is_true (accepted),
       "C Window position rejection must clear accepted output first.");

    cleanup_window;
    cleanup (fixture);
  exception
    when others =>
      cleanup_window;
      cleanup (fixture);
      raise;
  end window_position_and_usable_area_c_parity;

  procedure window_creation_role_c_parity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture       : aliased Test_Fixture;
    window_handle : aliased Guiyom.C.Window := Guiyom.C.NULL_WINDOW;
    title         : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String ("C creation-role parity");
    status        : Guiyom.C.C_Status;
    accepted      : aliased Interfaces.C.C_bool := C_TRUE;

    function window_slot return Guiyom.C.Window_Access is
    begin
      return Guiyom.C.Window_Access'(window_handle'unchecked_access);
    end window_slot;

    procedure cleanup_window is
    begin
      if window_handle /= Guiyom.C.NULL_WINDOW then
        status := Guiyom.C.window_destroy (window_slot);
        if status /= Guiyom.C.C_STATUS_OK then
          raise Program_Error with "C role Window cleanup failed";
        end if;
      end if;
      Interfaces.C.Strings.Free (title);
      title := Interfaces.C.Strings.Null_Ptr;
    end cleanup_window;
  begin
    initialize_runtime (fixture);
    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    if status /= Guiyom.C.C_STATUS_OK then
      raise Program_Error with "C role fixture could not create host";
    end if;

    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
       null,
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C Window creation must reject a null accepted output.");

    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_Window_Creation_Role'last,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_ARGUMENT and then
       not c_bool_is_true (accepted) and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C Window creation must reject an unknown role before admission.");

    accepted := C_TRUE;
    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       not c_bool_is_true (accepted) and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C auxiliary creation must report unsupported before Window admission.");

    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       c_bool_is_true (accepted) and then
       window_handle /= Guiyom.C.NULL_WINDOW,
       "C ordinary role must map to the supported default creation policy.");

    status := Guiyom.C.window_destroy (window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C ordinary role Window must destroy normally.");

    Guiyom.C.Tester.set_non_activating_auxiliary_creation_supported
      (fixture.context_handle, True);
    accepted := C_FALSE;
    status := Guiyom.C.window_create
      (fixture.context_handle,
       320,
       200,
       title,
       Guiyom.C.C_WINDOW_CREATION_ROLE_NON_ACTIVATING_AUXILIARY,
       Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
       window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       c_bool_is_true (accepted) and then
       window_handle /= Guiyom.C.NULL_WINDOW,
       "C auxiliary role must forward the existing Ada creation policy.");

    status := Guiyom.C.window_destroy (window_slot);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_OK and then
       window_handle = Guiyom.C.NULL_WINDOW,
       "C auxiliary role Window must destroy normally.");

    cleanup_window;
    cleanup (fixture);
  exception
    when others =>
      cleanup_window;
      cleanup (fixture);
      raise;
  end window_creation_role_c_parity;

  procedure disconnected_display_creation_c_parity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : aliased Test_Fixture;
    title   : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String ("C Window with Display unavailable");
    win     : aliased Guiyom.C.Window := Guiyom.C.NULL_WINDOW;
    accepted : aliased Interfaces.C.C_bool := C_TRUE;
    status   : Guiyom.C.C_Status;

    function window_slot return Guiyom.C.Window_Access is
    begin
      return Guiyom.C.Window_Access'(win'unchecked_access);
    end window_slot;

    procedure cleanup_all is
    begin
      if win /= Guiyom.C.NULL_WINDOW then
        status := Guiyom.C.window_destroy (window_slot);
        if status /= Guiyom.C.C_STATUS_OK then
          raise Program_Error with "C disconnected Window cleanup failed";
        end if;
      end if;
      if title /= Interfaces.C.Strings.Null_Ptr then
        Interfaces.C.Strings.Free (title);
      end if;
      cleanup (fixture);
    end cleanup_all;
  begin
    initialize_runtime (fixture);
    status := Guiyom.C.Tester.context_create_with_runtime
      (context_slot (fixture), fixture.runtime);
    if status /= Guiyom.C.C_STATUS_OK then
      raise Program_Error with "C disconnected Session fixture failed";
    end if;

    Guiyom.C.Tester.disconnect_reference_display_for_test
      (fixture.context_handle);
    for attempt in 1 .. 8 loop
      accepted := C_TRUE;
      status := Guiyom.C.window_create
        (fixture.context_handle,
         320, 200, title,
         Guiyom.C.C_WINDOW_CREATION_ROLE_ORDINARY,
         Guiyom.C.C_Bool_Access'(accepted'unchecked_access),
         window_slot);
      Clair.Test.Assertions.assert_true
        (reporter,
         status = Guiyom.C.C_STATUS_EXTERNAL_FAILURE and then
         not c_bool_is_true (accepted) and then
         win = Guiyom.C.NULL_WINDOW,
         "C Window creation with detached Display must remain an external " &
         "failure without accepting or allocating any Window facade.");
      exit when win /= Guiyom.C.NULL_WINDOW;
    end loop;

    cleanup_all;
  exception
    when others =>
      cleanup_all;
      raise;
  end disconnected_display_creation_c_parity;

  procedure invalid_host_arguments
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context_handle : aliased Guiyom.C.Context := Guiyom.C.NULL_CONTEXT;
    dispatched     : aliased Interfaces.C.C_bool := C_TRUE;
    status         : Guiyom.C.C_Status;
  begin
    status := Guiyom.C.context_create (null);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C host creation must reject a null result slot.");

    status := Guiyom.C.context_destroy (null);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C host destruction must reject a null handle slot.");

    status := Guiyom.C.context_iterate
      (Guiyom.C.NULL_CONTEXT,
       0,
       Guiyom.C.C_Bool_Access'(dispatched'unchecked_access));
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.C.C_STATUS_INVALID_HANDLE and then
       not c_bool_is_true (dispatched),
       "C host iteration must clear output before rejecting a null handle.");

    context_handle := Guiyom.C.NULL_CONTEXT;
    status := Guiyom.C.context_iterate (context_handle, 0, null);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.C.C_STATUS_INVALID_ARGUMENT,
       "C host iteration must reject a null dispatched output slot.");
  end invalid_host_arguments;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "C host rejects malformed boundary arguments",
       invalid_host_arguments'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "explicit C host lifecycle and thread-affine iteration",
       explicit_host_lifecycle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C Window facade owns Session-dependent lifetime",
       window_facade_lifecycle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C usable-area and Window controls match Ada semantics",
       window_position_and_usable_area_c_parity'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C Window creation roles match Ada admission semantics",
       window_creation_role_c_parity'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "C Window unavailable Display remains external and unadmitted",
       disconnected_display_creation_c_parity'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "C host initialization rollback releases completed ownership",
       initialization_rollback'access);
  end run;

end Tests.C_Host_Context;
