with Clair.Status;
with Guiyom.Display_Commands.Channel;
with System;

package body Guiyom.Display.Cocoa.Tester is
  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  procedure stage_unfinished_dispatch (self : in out Context) is
  begin
    self.input_completion.publish (1, Guiyom.NULL_WINDOW_HANDLE);
  end stage_unfinished_dispatch;

  function input_is_idle (self : in out Context) return Boolean is
    delivery : Guiyom.Events.Queue.Delivery_Id;
    window : Guiyom.Window_Handle;
    waiting : Input_Wait;
    ready : Boolean;
  begin
    self.input_completion.snapshot (delivery, window, waiting, ready);
    return waiting = Input_Idle;
  end input_is_idle;

  procedure hold_next_native_service_for_test (self : in out Context) is
    status : Clair.Status.Code;
  begin
    if self.native_attachment = System.NULL_ADDRESS or else
       self.shutdown_requested
    then
      raise Program_Error with "Cocoa service hold requires attached Display";
    end if;
    self.service_callback_held_for_test := False;
    self.hold_service_callback_for_test := True;
    status := Guiyom.Display_Commands.Channel.signal_checked
      (self.channels.control_consumer.all);
    if status /= Clair.Status.OK then
      self.hold_service_callback_for_test := False;
      raise Program_Error with "Cocoa native service wakeup failed";
    end if;
  end hold_next_native_service_for_test;

  function native_service_is_held_for_test
    (self : Context) return Boolean is
  begin
    return self.service_callback_held_for_test;
  end native_service_is_held_for_test;

  procedure release_native_service_for_test (self : in out Context) is
  begin
    self.hold_service_callback_for_test := False;
  end release_native_service_for_test;

  procedure fail_native_service_resource_for_test (self : in out Context) is
  begin
    self.fail_service_resource_for_test := True;
  end fail_native_service_resource_for_test;

  procedure hold_next_native_input_for_test (self : in out Context) is
  begin
    if self.native_attachment = System.NULL_ADDRESS or else
       self.shutdown_requested
    then
      raise Program_Error with "Cocoa input hold requires an attached Display";
    end if;
    self.native_input_held_for_test := False;
    self.hold_native_input_for_test := True;
  end hold_next_native_input_for_test;

  function native_input_is_held_for_test (self : Context) return Boolean is
  begin
    return self.native_input_held_for_test;
  end native_input_is_held_for_test;

  procedure release_native_input_for_test (self : in out Context) is
  begin
    self.hold_native_input_for_test := False;
  end release_native_input_for_test;

  procedure publish_terminal_during_native_input_for_test
    (self : in out Context; status : Clair.Status.Code)
  is
    is_new : Boolean;
    wake_status : Clair.Status.Code;
  begin
    if not self.native_input_held_for_test or else
       self.native_attachment = System.NULL_ADDRESS
    then
      raise Program_Error with
        "Cocoa synthetic terminal generation requires a borrowed native input callback";
    end if;
    -- Mirror the actual Cocoa fail_execution ordering. The atomic
    -- shutdown gate prevents the already-borrowed AppKit callback from
    -- publishing a new input event after terminal failure is announced.
    -- TS-09m separately verifies the real native exception path.
    self.request_shutdown;
    self.record_terminal_failure (Integer (status), is_new);
    if not is_new then
      raise Program_Error with "Cocoa native input failure was not fresh";
    end if;
    wake_status := Guiyom.Events.Queue.signal (self.channels.event_queue.all);
    if wake_status /= Clair.Status.OK then
      raise Program_Error with "Cocoa native input terminal wakeup failed";
    end if;
  end publish_terminal_during_native_input_for_test;

  function shutdown_requested_for_test (self : Context) return Boolean is
  begin
    return self.shutdown_requested;
  end shutdown_requested_for_test;

  function native_source_attached_for_test (self : Context) return Boolean is
  begin
    return self.native_attachment /= System.NULL_ADDRESS;
  end native_source_attached_for_test;

  function provider_instance_count_for_test
    (provider : Guiyom.Display_Provider.Provider_Access) return Natural
  is
  begin
    if provider = null or else
       not (provider.all in Provider_Implementation'class)
    then
      raise Program_Error with "Cocoa Provider probe requires exact owner";
    end if;
    return Provider_Implementation (provider.all).lifecycle_state.live_instance_total;
  end provider_instance_count_for_test;
end Guiyom.Display.Cocoa.Tester;
