with Guiyom.Wakeup.Tester.Close_Failure;

package body Guiyom.Display_Commands.Channel.Tester.Close_Failure is
  procedure move_to_failure_slot (self : in out Relay) is
  begin
    Guiyom.Wakeup.Tester.Close_Failure.move_to_failure_slot (self.wakeup);
  end move_to_failure_slot;

  function is_quarantined (self : Relay) return Boolean is
  begin
    return Guiyom.Wakeup.Tester.Close_Failure.is_quarantined (self.wakeup);
  end is_quarantined;

  function is_detached_and_empty
    (shared : Relay; prod : Producer; cons : Consumer) return Boolean is
  begin
    if prod.shared /= null or else cons.shared /= null or else
       prod.staging_token /= 0 or else cons.active_token /= 0
    then
      return False;
    end if;
    for buffer of shared.command_buffers loop
      if buffer.count /= 0 then
        return False;
      end if;
    end loop;
    return True;
  end is_detached_and_empty;
end Guiyom.Display_Commands.Channel.Tester.Close_Failure;
