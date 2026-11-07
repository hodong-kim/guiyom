package Guiyom.Display_Commands.Channel.Tester.Close_Failure is
  procedure move_to_failure_slot (self : in out Relay);
  function is_quarantined (self : Relay) return Boolean;
  function is_detached_and_empty
    (shared : Relay; prod : Producer; cons : Consumer) return Boolean;
end Guiyom.Display_Commands.Channel.Tester.Close_Failure;
