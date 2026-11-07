with Clair.IO;
with Clair.Status;
with Interfaces.C;

package body Guiyom.Wakeup.Tester.Close_Failure is
  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;
  use type Interfaces.C.int;

  function duplicate_for_failure (fd : Interfaces.C.int) return Interfaces.C.int
  with Import, Convention => C,
       External_Name => "guiyom_test_duplicate_close_failure_fd";

  procedure move_to_failure_slot (self : in out Context) is
    duplicate : Interfaces.C.int;
    status    : Clair.Status.Code;
  begin
    if self.state /= Ready or else
       self.wait_fd = Clair.IO.INVALID_DESCRIPTOR or else
       self.signal_fd /= self.wait_fd
    then
      raise Program_Error with "Close fixture requires a valid owned eventfd";
    end if;
    duplicate := duplicate_for_failure (Interfaces.C.int(self.wait_fd));
    if duplicate < 0 then
      raise Program_Error with "Close fixture descriptor slot is unavailable";
    end if;

    -- The duplicate is separately owned until the original is retired.
    -- finalize retires the original even on failure; never close it again.
    status := Guiyom.Wakeup.finalize (self);
    if status /= Clair.Status.OK then
      declare
        ignored : constant Clair.Status.Code :=
          Clair.IO.close (Clair.IO.Descriptor(duplicate));
        pragma Unreferenced (ignored);
      begin
        null;
      end;
      raise Program_Error with "Close fixture original release failed";
    end if;
    self.wait_fd   := Clair.IO.Descriptor(duplicate);
    self.signal_fd := self.wait_fd;
    self.state     := Ready;
  end move_to_failure_slot;

  function is_quarantined (self : Context) return Boolean is
  begin
    return self.state = Quarantined;
  end is_quarantined;
end Guiyom.Wakeup.Tester.Close_Failure;
