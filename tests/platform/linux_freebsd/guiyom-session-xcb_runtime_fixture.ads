-- ============================================================================
-- guiyom-session-xcb_runtime_fixture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Session.XCB_Runtime_Fixture is

  --! summary: Initializes a Session with an explicitly selected XCB Runtime.
  procedure initialize (self : in out Context);

  --! summary: Finalizes the Session and releases the XCB Runtime.
  procedure finalize (self : in out Context);

end Guiyom.Session.XCB_Runtime_Fixture;
