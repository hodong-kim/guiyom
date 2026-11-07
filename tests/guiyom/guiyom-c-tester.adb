-- ============================================================================
-- guiyom-c-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System.Address_To_Access_Conversions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Session;
with Guiyom.Session.Tester;

package body Guiyom.C.Tester is

  procedure reset_adapter_lifecycle_counters is
  begin
    Adapter_Lifecycle_Counters.reset;
  end reset_adapter_lifecycle_counters;

  function live_adapter_count return Natural is
  begin
    return Adapter_Lifecycle_Counters.live_count;
  end live_adapter_count;

  function created_adapter_count return Natural is
  begin
    return Adapter_Lifecycle_Counters.created_count;
  end created_adapter_count;

  function retained_adapter_count return Natural is
  begin
    return Adapter_Lifecycle_Counters.retained_count;
  end retained_adapter_count;

  function released_adapter_count return Natural is
  begin
    return Adapter_Lifecycle_Counters.released_count;
  end released_adapter_count;

  function freed_adapter_count return Natural is
  begin
    return Adapter_Lifecycle_Counters.freed_count;
  end freed_adapter_count;

  function context_create_with_runtime
    (result  : Context_Access;
     runtime : aliased in out Guiyom.Runtime.Context)
  return C_Status is
  begin
    return context_create_with_runtime_for_test
      (result, runtime'address);
  end context_create_with_runtime;

  package Session_Conversions is new
    System.Address_To_Access_Conversions (Guiyom.Session.Context);
  use type Session_Conversions.Object_Pointer;

  function session_from_handle
    (handle : Context) return Session_Conversions.Object_Pointer
  is
    result : constant Session_Conversions.Object_Pointer :=
      Session_Conversions.To_Pointer
        (context_session_address_for_test (handle));
  begin
    if result = null then
      raise Program_Error with "C test Context has no live Session";
    end if;
    return result;
  end session_from_handle;

  procedure reject_reference_recovery
    (display : in out Guiyom.Display.Context'class)
  is
    pragma Unreferenced (display);
  begin
    raise Storage_Error with "Injected C-host replacement resource outage";
  end reject_reference_recovery;

  procedure disconnect_reference_display_for_test (handle : Context)
  is
    session : constant Session_Conversions.Object_Pointer :=
      session_from_handle (handle);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Tester.get_display_for_test (session.all);
    detached : Boolean := False;
  begin
    if display = null then
      raise Program_Error with "C host Reference Display is absent at startup";
    end if;
    Guiyom.Session.Tester.set_display_startup_hook
      (session.all, reject_reference_recovery'access);
    Guiyom.Display.Reference_Provider.crash_backend_for_test (display.all);
    Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session.all);
    for attempt in 1 .. 250 loop
      detached :=
        Guiyom.Session.Tester.display_recovery_attempt_count (session.all) > 0
        and then Guiyom.Session.Tester.display_instance_is_absent_for_test
          (session.all);
      exit when detached;
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test
        (session.all);
      delay 0.015;
    end loop;
    if not detached then
      raise Program_Error with
        "C host failed to detach the terminated Reference Display";
    end if;
  end disconnect_reference_display_for_test;

  procedure set_usable_area_result
    (handle : Context;
     result : Guiyom.Usable_Area_Query_Result)
  is
    session : constant Session_Conversions.Object_Pointer :=
      session_from_handle (handle);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Tester.get_display_for_test (session.all);
  begin
    Guiyom.Display.Reference_Provider.set_usable_area_result
      (display.all, result);
  end set_usable_area_result;

  procedure set_absolute_position_supported
    (handle    : Context;
     supported : Boolean)
  is
    session : constant Session_Conversions.Object_Pointer :=
      session_from_handle (handle);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Tester.get_display_for_test (session.all);
  begin
    Guiyom.Display.Reference_Provider.set_absolute_position_supported
      (display.all, supported);
  end set_absolute_position_supported;

  procedure set_client_size_request_supported
    (handle    : Context;
     supported : Boolean)
  is
    session : constant Session_Conversions.Object_Pointer :=
      session_from_handle (handle);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Tester.get_display_for_test (session.all);
  begin
    Guiyom.Display.Reference_Provider.set_client_size_request_supported
      (display.all, supported);
  end set_client_size_request_supported;

  procedure set_non_activating_auxiliary_creation_supported
    (handle    : Context;
     supported : Boolean)
  is
    session : constant Session_Conversions.Object_Pointer :=
      session_from_handle (handle);
    display : constant access Guiyom.Display.Context'class :=
      Guiyom.Session.Tester.get_display_for_test (session.all);
  begin
    Guiyom.Display.Reference_Provider
      .set_non_activating_auxiliary_creation_supported
        (display.all, supported);
  end set_non_activating_auxiliary_creation_supported;

end Guiyom.C.Tester;
