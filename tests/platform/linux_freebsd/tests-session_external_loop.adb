-- ============================================================================
-- tests-session_external_loop.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Display.Reference_Provider;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Runtime;
with Guiyom.Session;
with Guiyom.Session.Tester;
with System;
with System.Address_To_Access_Conversions;

package body Tests.Session_External_Loop is

  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;
  use type Guiyom.Runtime.State;
  use type Guiyom.Session.Dispatcher_Callback;
  use type System.Address;

  procedure validate_registration
    (fd      : Clair.IO.Descriptor;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is
  begin
    if fd = Clair.IO.INVALID_DESCRIPTOR
      or else data = System.NULL_ADDRESS
      or else handler = null
    then
      raise Program_Error with
        "descriptor host received an invalid Session registration";
    end if;
  end validate_registration;

  type Host_State is record
    registrations : Natural := 0;
    dispatcher_data : System.Address := System.Null_Address;
    fd : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    events : Integer := 0;
    handler : Guiyom.Session.Dispatcher_Callback := null;
    throw_after_capture : Boolean := False;
  end record;
  package Host_States is new System.Address_To_Access_Conversions (Host_State);
  procedure observe_context (registration_context, dispatcher_data : System.Address) is
    state : constant Host_States.Object_Pointer :=
      Host_States.To_Pointer(registration_context);
  begin
    if registration_context = System.Null_Address or else
       registration_context = dispatcher_data
    then
      raise Program_Error with "Host registration context is not independent";
    end if;
    state.registrations := state.registrations + 1;
    state.dispatcher_data := dispatcher_data;
  end observe_context;

  procedure dispatch_once
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  with convention => c;

  procedure dispatch_once
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is
  begin
    observe_context(registration_context, data);
    validate_registration (fd, data, handler);
    handler (fd, events, data);
  end dispatch_once;

  procedure dispatch_twice
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  with convention => c;

  procedure dispatch_twice
    (registration_context : System.Address;
     fd      : Clair.IO.Descriptor;
     events  : Integer;
     data    : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is
  begin
    observe_context(registration_context, data);
    validate_registration (fd, data, handler);
    handler (fd, events, data);
    handler (fd, events, data);
  end dispatch_twice;

  Registration_Failed : exception;
  procedure capture_registration
    (registration_context : System.Address;
     fd : Clair.IO.Descriptor; events : Integer; data : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback) with Convention => C;
  procedure capture_registration
    (registration_context : System.Address;
     fd : Clair.IO.Descriptor; events : Integer; data : System.Address;
     handler : Guiyom.Session.Dispatcher_Callback)
  is
    state : constant Host_States.Object_Pointer :=
      Host_States.To_Pointer(registration_context);
  begin
    observe_context(registration_context, data);
    validate_registration(fd, data, handler);
    state.fd := fd; state.events := events; state.handler := handler;
    if state.throw_after_capture then raise Registration_Failed; end if;
  end capture_registration;

  type Test_Fixture is limited record
    display_owner  : Guiyom.Display.Reference_Provider.Provider_Owner;
    profile_fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    runtime        : aliased Guiyom.Runtime.Context;
    session        : aliased Guiyom.Session.Context;
    provider_ready : Boolean := False;
    profile_ready     : Boolean := False;
    runtime_ready  : Boolean := False;
    session_ready  : Boolean := False;
  end record;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure initialize_fixture (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
  begin
    status := Guiyom.Display.Reference_Provider.create_provider
      (fixture.display_owner);
    require_ok (status, "external-loop reference provider creation failed");
    fixture.provider_ready := True;

    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize
      (fixture.profile_fixture);
    require_ok (status, "external-loop Skia profile creation failed");
    fixture.profile_ready := True;

    status := Guiyom.Runtime.initialize
      (fixture.runtime,
       Guiyom.Display.Reference_Provider.get_provider (fixture.display_owner),
       Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile
         (fixture.profile_fixture));
    require_ok (status, "external-loop Runtime initialization failed");
    fixture.runtime_ready := True;

    Guiyom.Session.initialize (fixture.session, fixture.runtime);
    fixture.session_ready := True;
  end initialize_fixture;

  procedure cleanup (fixture : in out Test_Fixture)
  is
    status : Clair.Status.Code;
  begin
    if fixture.session_ready then
      Guiyom.Session.finalize (fixture.session);
      fixture.session_ready := False;
    end if;

    if fixture.runtime_ready then
      if Guiyom.Runtime.get_state (fixture.runtime) = Guiyom.Runtime.Ready then
        status := Guiyom.Runtime.shutdown (fixture.runtime);
        require_ok (status, "external-loop Runtime shutdown failed");
      end if;
      status := Guiyom.Runtime.finalize (fixture.runtime);
      require_ok (status, "external-loop Runtime finalization failed");
      fixture.runtime_ready := False;
    end if;

    if fixture.profile_ready then
      status := Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize
        (fixture.profile_fixture);
      require_ok (status, "external-loop Skia profile destruction failed");
      fixture.profile_ready := False;
    end if;

    if fixture.provider_ready then
      status := Guiyom.Display.Reference_Provider.destroy_provider
        (fixture.display_owner);
      require_ok
        (status, "external-loop reference provider destruction failed");
      fixture.provider_ready := False;
    end if;
  end cleanup;

  procedure host_owned_descriptor_pump
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Test_Fixture;
    first_host, second_host : aliased Host_State;
  begin
    initialize_fixture (fixture);

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test
      (fixture.session);
    Guiyom.Session.register_event_sources
      (fixture.session, first_host'Address, dispatch_once'access);
    Clair.Test.Assertions.assert_true(reporter,
      first_host.registrations = 1 and then second_host.registrations = 0,
      "Exact first host registration context, without global routing");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "host pump must consume pending Session maintenance");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test
         (fixture.session),
       "host pump must not change Runtime lease ownership");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_ingress_is_open_for_test
         (fixture.session),
       "host pump must not change control-ingress authority");

    Guiyom.Session.Tester.request_maintenance_wakeup_for_test
      (fixture.session);
    Guiyom.Session.register_event_sources
      (fixture.session, second_host'Address, dispatch_twice'access);
    Clair.Test.Assertions.assert_true(reporter,
      first_host.registrations = 1 and then second_host.registrations = 1 and then
      first_host.dispatcher_data = second_host.dispatcher_data,
      "Independent host contexts receive the unchanged opaque Session cookie");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test
         (fixture.session),
       "duplicate host opportunity must not recreate consumed work");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.runtime_lease_is_active_for_test
         (fixture.session),
       "duplicate opportunity must leave the Runtime lease active");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.control_ingress_is_open_for_test
         (fixture.session),
       "duplicate opportunity must leave control ingress open");

    cleanup (fixture);
  exception
    when others =>
      cleanup (fixture);
      raise;
  end host_owned_descriptor_pump;

  procedure independent_host_contexts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first, second : Test_Fixture;
    a, b : aliased Host_State;
    raised : Boolean := False;
  begin
    initialize_fixture(first); initialize_fixture(second);
    -- Deliberately opposite user data: registration routing must not derive
    -- host state by reinterpreting a Session cookie or consulting user_data.
    Guiyom.Session.set_user_data(first.session, b'Address);
    Guiyom.Session.set_user_data(second.session, a'Address);
    Guiyom.Session.Tester.request_maintenance_wakeup_for_test(first.session);
    Guiyom.Session.Tester.request_maintenance_wakeup_for_test(second.session);
    a.throw_after_capture := True;
    begin
      Guiyom.Session.register_event_sources
        (first.session, a'Address, capture_registration'Access);
    exception when Registration_Failed => raised := True; end;
    Guiyom.Session.register_event_sources
      (second.session, b'Address, capture_registration'Access);
    Clair.Test.Assertions.assert_true(reporter,
      raised and then a.registrations = 1 and then b.registrations = 1,
      "Throwing registration preserves primary failure and exact caller captures");
    Clair.Test.Assertions.assert_true(reporter,
      a.dispatcher_data /= b.dispatcher_data and then a.handler /= null and then b.handler /= null,
      "Independent Sessions retain distinct opaque dispatch cookies");
    Clair.Test.Assertions.assert_true(reporter,
      not Guiyom.Session.is_closed(first.session) and then
      Guiyom.Session.Tester.runtime_lease_is_active_for_test(first.session),
      "Registration failure does not implicitly finalize Session ownership");
    a.handler(a.fd,a.events,a.dispatcher_data);
    Clair.Test.Assertions.assert_true(reporter,
      not Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test(first.session) and then
      Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test(second.session),
      "Retained first capture dispatches only its own Session after callback throw");
    b.handler(b.fd,b.events,b.dispatcher_data);
    Clair.Test.Assertions.assert_false(reporter,
      Guiyom.Session.Tester.maintenance_wakeup_is_pending_for_test(second.session),
      "Second host context dispatch remains independent");
    -- These captures have no OS watch. Explicitly retire the host references
    -- after callback return and before either borrowed Session is finalized.
    a.handler := null; b.handler := null;
    a.dispatcher_data := System.Null_Address; b.dispatcher_data := System.Null_Address;
    cleanup(second); cleanup(first);
  exception
    when others =>
      a.handler := null; b.handler := null;
      cleanup(second); cleanup(first);
      raise;
  end independent_host_contexts;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Host-owned descriptor pump preserves Session authority",
       host_owned_descriptor_pump'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Explicit contexts isolate Sessions and retain throwing registrations",
       independent_host_contexts'Access);
  end run;

end Tests.Session_External_Loop;
