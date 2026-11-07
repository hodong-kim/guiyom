-- ============================================================================
-- guiyom-wakeup.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Errno;
with Interfaces.C;

package body Guiyom.Wakeup is

  use type Interfaces.C.int;
  use type System.Address;

  FALSE_VALUE : constant Interfaces.C.int := 0;
  TRUE_VALUE  : constant Interfaces.C.int := 1;

  ERROR_ACCESS_DENIED     : constant Interfaces.C.unsigned_long := 5;
  ERROR_INVALID_HANDLE    : constant Interfaces.C.unsigned_long := 6;
  ERROR_NOT_ENOUGH_MEMORY : constant Interfaces.C.unsigned_long := 8;
  ERROR_OUTOFMEMORY       : constant Interfaces.C.unsigned_long := 14;
  ERROR_INVALID_PARAMETER : constant Interfaces.C.unsigned_long := 87;

  function create_event
    (event_attributes : System.Address;
     manual_reset     : Interfaces.C.int;
     initial_state    : Interfaces.C.int;
     name             : System.Address) return System.Address
  with import, convention => stdcall, external_name => "CreateEventW";

  function set_event (event : System.Address) return Interfaces.C.int
  with import, convention => stdcall, external_name => "SetEvent";

  function reset_event (event : System.Address) return Interfaces.C.int
  with import, convention => stdcall, external_name => "ResetEvent";

  function close_handle (handle : System.Address) return Interfaces.C.int
  with import, convention => stdcall, external_name => "CloseHandle";

  function get_last_error return Interfaces.C.unsigned_long
  with import, convention => stdcall, external_name => "GetLastError";

  function status_from_last_error return Clair.Status.Code
  is
    error : constant Interfaces.C.unsigned_long := get_last_error;
  begin
    case error is
      when ERROR_NOT_ENOUGH_MEMORY | ERROR_OUTOFMEMORY =>
        return Clair.Status.OUT_OF_MEMORY;
      when ERROR_ACCESS_DENIED =>
        return Clair.Status.from_errno (Clair.Errno.EACCES);
      when ERROR_INVALID_HANDLE =>
        return Clair.Status.INVALID_HANDLE;
      when ERROR_INVALID_PARAMETER =>
        return Clair.Status.CONTRACT_VIOLATION;
      when others =>
        return Clair.Status.from_errno (Clair.Errno.EIO);
    end case;
  end status_from_last_error;

  function initialize (self : in out Context) return Clair.Status.Code
  is
    event : System.Address;
  begin
    if self.state /= Uninitialized then
      return Clair.Status.INVALID_STATE;
    end if;

    event := create_event
      (System.NULL_ADDRESS,
       TRUE_VALUE,
       FALSE_VALUE,
       System.NULL_ADDRESS);

    if event = System.NULL_ADDRESS then
      return status_from_last_error;
    end if;

    self.native_handle := event;
    self.state         := Ready;
    return Clair.Status.OK;
  end initialize;

  function finalize (self : in out Context) return Clair.Status.Code
  is
    result : Interfaces.C.int;
  begin
    if self.state /= Ready then
      return Clair.Status.INVALID_STATE;
    end if;

    if self.native_handle = System.NULL_ADDRESS then
      self.state := Quarantined;
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    result := close_handle (self.native_handle);

    -- Guiyom owns this Event HANDLE exclusively and performs one release
    -- attempt.  CloseHandle does not provide Guiyom a retry contract after a
    -- reported failure, so retire the numeric identity and quarantine Context.
    self.native_handle := System.NULL_ADDRESS;

    if result = FALSE_VALUE then
      self.state := Quarantined;
      return status_from_last_error;
    end if;

    self.state := Uninitialized;
    return Clair.Status.OK;
  end finalize;

  function signal (self : in out Context) return Clair.Status.Code is
  begin
    if self.state /= Ready or else
       self.native_handle = System.NULL_ADDRESS
    then
      return Clair.Status.INVALID_STATE;
    end if;

    if set_event (self.native_handle) = FALSE_VALUE then
      return status_from_last_error;
    end if;

    return Clair.Status.OK;
  end signal;

  function consume (self : in out Context) return Clair.Status.Code is
  begin
    if self.state /= Ready or else
       self.native_handle = System.NULL_ADDRESS
    then
      return Clair.Status.INVALID_STATE;
    end if;

    if reset_event (self.native_handle) = FALSE_VALUE then
      return status_from_last_error;
    end if;

    return Clair.Status.OK;
  end consume;

  function get_fd (self : Context) return Clair.IO.Descriptor
  is
    pragma unreferenced (self);
  begin
    return Clair.IO.INVALID_DESCRIPTOR;
  end get_fd;

  function get_native_handle (self : Context) return System.Address is
  begin
    if self.state /= Ready then
      return System.NULL_ADDRESS;
    end if;
    return self.native_handle;
  end get_native_handle;

  function is_initialized (self : Context) return Boolean is
  begin
    return self.state = Ready;
  end is_initialized;

end Guiyom.Wakeup;
