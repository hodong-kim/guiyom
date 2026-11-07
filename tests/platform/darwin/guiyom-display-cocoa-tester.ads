-- Test-only access to the native execution lifetime boundary.
package Guiyom.Display.Cocoa.Tester is
  procedure stage_unfinished_dispatch (self : in out Context);
  function input_is_idle (self : in out Context) return Boolean;

  procedure hold_next_native_service_for_test (self : in out Context);
  function native_service_is_held_for_test (self : Context) return Boolean;
  procedure release_native_service_for_test (self : in out Context);
  procedure fail_native_service_resource_for_test (self : in out Context);
  procedure hold_next_native_input_for_test (self : in out Context);
  function native_input_is_held_for_test (self : Context) return Boolean;
  procedure release_native_input_for_test (self : in out Context);
  procedure publish_terminal_during_native_input_for_test
    (self : in out Context; status : Clair.Status.Code);
  function shutdown_requested_for_test (self : Context) return Boolean;
  function native_source_attached_for_test (self : Context) return Boolean;
  function provider_instance_count_for_test
    (provider : Guiyom.Display_Provider.Provider_Access) return Natural;
end Guiyom.Display.Cocoa.Tester;
