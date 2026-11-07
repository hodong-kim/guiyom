-- ============================================================================
-- guiyom-session-reference_runtime_fixture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Session.Reference_Runtime_Fixture is

  --! summary: Initializes a Session with the deterministic reference Display.
  procedure initialize (self : in out Context);

  --! summary: Finalizes the Session and releases the reference Runtime owner.
  procedure finalize (self : in out Context);

end Guiyom.Session.Reference_Runtime_Fixture;
