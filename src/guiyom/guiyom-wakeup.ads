-- ============================================================================
-- guiyom-wakeup.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Status;
with System;

package Guiyom.Wakeup is

  -- A Wakeup only supplies a coalesced processing opportunity.  It does not
  -- carry command ownership, work count, Session authority, or Display
  -- authority.
  type Context is limited private;

  function initialize (self : in out Context) return Clair.Status.Code;

  function finalize (self : in out Context) return Clair.Status.Code;

  function signal (self : in out Context) return Clair.Status.Code;

  function consume (self : in out Context) return Clair.Status.Code;

  -- Descriptor-based targets expose the waitable descriptor here.  Other
  -- targets return INVALID_DESCRIPTOR and use their native wait primitive.
  function get_fd (self : Context) return Clair.IO.Descriptor;

  -- Native-handle targets expose their borrowed wait handle here.
  -- Descriptor-based targets return Null_Address.  The caller must not close
  -- or otherwise transfer ownership of the returned handle.
  function get_native_handle (self : Context) return System.Address;

  -- True only while the Wakeup is usable. A terminal Quarantined Context
  -- returns False but remains non-reinitializable.
  function is_initialized (self : Context) return Boolean;

private

  type Lifecycle_State is (Uninitialized, Ready, Quarantined);

  -- Descriptor backends split the wait and signal roles explicitly.  A backend
  -- may use one descriptor for both roles (eventfd) or distinct descriptors
  -- (Darwin pipe).  Native-handle backends leave both descriptors invalid.
  --
  -- Quarantined is terminal.  It records that native release failed or that
  -- release ownership was structurally ambiguous; the numeric native identity
  -- is never retried and this Context cannot be reinitialized.
  type Context is limited record
    wait_fd       : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    signal_fd     : Clair.IO.Descriptor := Clair.IO.INVALID_DESCRIPTOR;
    native_handle : System.Address := System.NULL_ADDRESS;
    state         : Lifecycle_State := Uninitialized;
  end record;

end Guiyom.Wakeup;
