-- ============================================================================
-- guiyom-wakeup.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Errno;
with Interfaces;
with Interfaces.C;
with System.Storage_Elements;

package body Guiyom.Wakeup is

  use type Clair.IO.Byte_Count;
  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;
  use type Interfaces.C.int;

  function create_pipe
    (read_fd  : access Interfaces.C.int;
     write_fd : access Interfaces.C.int) return Interfaces.C.int
  with import,
       convention    => c,
       external_name => "guiyom_wakeup_pipe_create";

  function eagain_status return Clair.Status.Code is
  begin
    return Clair.Status.from_errno (Clair.Errno.EAGAIN);
  end eagain_status;

  function initialize (self : in out Context) return Clair.Status.Code
  is
    read_fd  : aliased Interfaces.C.int := -1;
    write_fd : aliased Interfaces.C.int := -1;
  begin
    if self.state /= Uninitialized then
      return Clair.Status.INVALID_STATE;
    end if;

    if create_pipe (read_fd'access, write_fd'access) /= 0 then
      return Clair.Status.from_errno (Clair.Errno.get_errno);
    end if;

    self.wait_fd   := Clair.IO.Descriptor (read_fd);
    self.signal_fd := Clair.IO.Descriptor (write_fd);
    self.state     := Ready;
    return Clair.Status.OK;
  end initialize;

  function finalize (self : in out Context) return Clair.Status.Code
  is
    primary : Clair.Status.Code := Clair.Status.OK;
    status  : Clair.Status.Code;
  begin
    if self.state /= Ready then
      return Clair.Status.INVALID_STATE;
    end if;

    if self.wait_fd = Clair.IO.INVALID_DESCRIPTOR
      or else self.signal_fd = Clair.IO.INVALID_DESCRIPTOR
      or else self.wait_fd = self.signal_fd
    then
      self.state := Quarantined;
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    -- Stop producer signaling first.  A POSIX descriptor is retired locally
    -- after its single close attempt even when close reports an error, because
    -- retrying a reused numeric descriptor could close an unrelated resource.
    status := Clair.IO.close (self.signal_fd);
    self.signal_fd := Clair.IO.INVALID_DESCRIPTOR;
    primary := status;

    status := Clair.IO.close (self.wait_fd);
    self.wait_fd := Clair.IO.INVALID_DESCRIPTOR;
    if primary = Clair.Status.OK then
      primary := status;
    end if;

    self.state :=
      (if primary = Clair.Status.OK then Uninitialized else Quarantined);
    return primary;
  end finalize;

  function signal (self : in out Context) return Clair.Status.Code
  is
    value  : aliased constant Interfaces.Unsigned_8 := 1;
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    if self.state /= Ready
      or else self.signal_fd = Clair.IO.INVALID_DESCRIPTOR
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.IO.write
      (fd     => self.signal_fd,
       buffer => value'address,
       count  => Clair.IO.Byte_Count (1),
       bytes_written => bytes);

    if status = eagain_status then
      return Clair.Status.OK;
    elsif status /= Clair.Status.OK then
      return status;
    elsif bytes /= 1 then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Clair.Status.OK;
  end signal;

  function consume (self : in out Context) return Clair.Status.Code
  is
    buffer : System.Storage_Elements.Storage_Array (1 .. 4096);
    bytes  : Clair.IO.Byte_Count;
    status : Clair.Status.Code;
  begin
    if self.state /= Ready
      or else self.wait_fd = Clair.IO.INVALID_DESCRIPTOR
    then
      return Clair.Status.INVALID_STATE;
    end if;

    status := Clair.IO.read (self.wait_fd, buffer, bytes);
    if status = eagain_status then
      return Clair.Status.OK;
    elsif status /= Clair.Status.OK then
      return status;
    elsif bytes = 0 then
      return Clair.Status.CONTRACT_VIOLATION;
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
