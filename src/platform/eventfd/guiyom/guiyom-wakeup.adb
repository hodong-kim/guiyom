-- ============================================================================
-- guiyom-wakeup.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Errno;
with Clair.Platform;
with Interfaces;
with Interfaces.C;

package body Guiyom.Wakeup is

  use type Clair.IO.Descriptor;
  use type Clair.IO.Byte_Count;
  use type Clair.Status.Code;
  use type Interfaces.C.int;

  function eventfd
    (initval : Interfaces.C.unsigned;
     flags   : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c, external_name => "eventfd";

  function eagain_status return Clair.Status.Code is
  begin
    return Clair.Status.from_errno (Clair.Errno.EAGAIN);
  end eagain_status;

  function initialize (self : in out Context) return Clair.Status.Code
  is
    retval : Interfaces.C.int;
  begin
    if self.state /= Uninitialized then
      return Clair.Status.INVALID_STATE;
    end if;

    retval := eventfd
      (0,
       Interfaces.C.int
         (Clair.Platform.EFD_NONBLOCK + Clair.Platform.EFD_CLOEXEC));

    if retval < 0 then
      return Clair.Status.from_errno (Clair.Errno.get_errno);
    end if;

    self.wait_fd   := Clair.IO.Descriptor (retval);
    self.signal_fd := self.wait_fd;
    self.state     := Ready;
    return Clair.Status.OK;
  end initialize;

  function finalize (self : in out Context) return Clair.Status.Code
  is
    fd     : Clair.IO.Descriptor;
    status : Clair.Status.Code;
  begin
    if self.state /= Ready then
      return Clair.Status.INVALID_STATE;
    end if;

    fd := self.wait_fd;
    if fd = Clair.IO.INVALID_DESCRIPTOR
      or else self.signal_fd /= fd
    then
      self.state := Quarantined;
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    status := Clair.IO.close (fd);

    -- A POSIX close error does not make the numeric descriptor safe to retry:
    -- the value may already have been released and reused.  Retire both local
    -- roles after this one release attempt and preserve the reported status.
    self.wait_fd   := Clair.IO.INVALID_DESCRIPTOR;
    self.signal_fd := Clair.IO.INVALID_DESCRIPTOR;
    self.state :=
      (if status = Clair.Status.OK then Uninitialized else Quarantined);
    return status;
  end finalize;

  function signal (self : in out Context) return Clair.Status.Code
  is
    value  : aliased constant Interfaces.Unsigned_64 := 1;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    if self.state /= Ready or else
       self.signal_fd = Clair.IO.INVALID_DESCRIPTOR
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.IO.write
      (fd     => self.signal_fd,
       buffer => value'address,
       count  => Clair.IO.Byte_Count(8),
       bytes_written => bytes);

    if status = eagain_status then
      return Clair.Status.OK;
    elsif status /= Clair.Status.OK then
      return status;
    elsif bytes /= 8 then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Clair.Status.OK;
  end signal;

  function consume (self : in out Context) return Clair.Status.Code
  is
    value  : aliased Interfaces.Unsigned_64;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    if self.state /= Ready or else
       self.wait_fd = Clair.IO.INVALID_DESCRIPTOR
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.IO.read
      (fd     => self.wait_fd,
       buffer => value'address,
       count  => Clair.IO.Byte_Count(8),
       bytes_read => bytes);

    if status = eagain_status then
      return Clair.Status.OK;
    elsif status /= Clair.Status.OK then
      return status;
    elsif bytes /= 8 then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Clair.Status.OK;
  end consume;

  function get_fd (self : Context) return Clair.IO.Descriptor is
  begin
    if self.state /= Ready then
      return Clair.IO.INVALID_DESCRIPTOR;
    end if;
    return self.wait_fd;
  end get_fd;

  function get_native_handle (self : Context) return System.Address
  is
    pragma unreferenced (self);
  begin
    return System.NULL_ADDRESS;
  end get_native_handle;

  function is_initialized (self : Context) return Boolean is
  begin
    return self.state = Ready;
  end is_initialized;

end Guiyom.Wakeup;
