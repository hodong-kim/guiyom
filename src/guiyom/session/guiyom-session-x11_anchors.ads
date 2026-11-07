-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

-- Explicit X11 interoperability boundary. The caller guarantees the source
-- rectangle was observed on the same X server and root as this Session.
-- Root equality alone is not proof of server identity or a security property.
-- The returned value is copied, owns no native resource, and must not outlive
-- Session storage. Display replacement requires a fresh capture.
package Guiyom.Session.X11_Anchors is
  function capture
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result;
end Guiyom.Session.X11_Anchors;
