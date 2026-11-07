-- ============================================================================
-- guiyom-wakeup-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Errno;
with Clair.IO;
with Clair.Status;
with System.Storage_Elements;

package body Guiyom.Wakeup.Tester is

  use type Clair.IO.Byte_Count;
  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;

  procedure try_consume
    (self  : in out Context;
     found : out Boolean)
  is
    buffer : System.Storage_Elements.Storage_Array (1 .. 8);
    length : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    found := False;

    if self.state /= Ready or else
       self.wait_fd = Clair.IO.INVALID_DESCRIPTOR
    then
      raise Program_Error with "Wakeup tester requires an initialized eventfd";
    end if;

    status := Clair.IO.read (self.wait_fd, buffer, length);
    if status = Clair.Status.OK then
      if length /= 8 then
        raise Program_Error with "Wakeup tester observed a short eventfd read";
      end if;
      found := True;
      return;
    end if;

    if status = Clair.Status.from_errno (Clair.Errno.EAGAIN) then
      return;
    end if;

    raise Program_Error with "Wakeup tester observed an unexpected read error";
  end try_consume;

end Guiyom.Wakeup.Tester;
