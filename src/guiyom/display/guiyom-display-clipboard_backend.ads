-- ============================================================================
-- guiyom-display-clipboard_backend.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Protocol.Clipboard;

package Guiyom.Display.Clipboard_Backend is

  -- Optional implementation-only role implemented by Display contexts that
  -- provide native Clipboard semantics.  The role is separate from the public
  -- Display contract so unsupported/headless backends do not advertise a fake
  -- capability and the application SDK does not expose backend-native hooks.
  type Backend is limited interface;

  function capabilities (self : Backend)
  return Guiyom.Protocol.Clipboard.Capabilities is abstract;

  procedure set_text
    (self : in out Backend;
     text : String) is abstract;

  procedure clear (self : in out Backend) is abstract;

  procedure request_text
    (self       : in out Backend;
     request_id : Guiyom.Protocol.Clipboard.Request_Id) is abstract;

  -- Requests a processing opportunity for Session-owned Clipboard work.  This
  -- is a readiness hint only; it never transfers work ownership by itself.
  function request_processing (self : in out Backend)
  return Clair.Status.Code is abstract;

end Guiyom.Display.Clipboard_Backend;
