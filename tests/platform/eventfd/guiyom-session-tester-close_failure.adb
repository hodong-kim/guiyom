with Guiyom.Display_Commands.Channel.Tester.Close_Failure;

package body Guiyom.Session.Tester.Close_Failure is
  procedure move_control_to_failure_slot (self : in out Context) is
  begin
    if not self.initialization_operation_active or else
       self.init_phase /= Channels_Ready or else self.is_initialized
    then
      raise Program_Error with "Close fixture must run before Display startup";
    end if;
    Guiyom.Display_Commands.Channel.Tester.Close_Failure.move_to_failure_slot
      (self.control_shared);
  end move_control_to_failure_slot;

  function control_is_quarantined (self : Context) return Boolean is
  begin
    return Guiyom.Display_Commands.Channel.Tester.Close_Failure.is_quarantined
      (self.control_shared);
  end control_is_quarantined;
end Guiyom.Session.Tester.Close_Failure;
