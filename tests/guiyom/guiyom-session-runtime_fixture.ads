-- ============================================================================
-- guiyom-session-runtime_fixture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Default_Runtime;
with Guiyom.Session.Owned_Runtime_Fixture;

package Guiyom.Session.Runtime_Fixture is new
  Guiyom.Session.Owned_Runtime_Fixture
    (Owner_Type          => Guiyom.Default_Runtime.Owner,
     Runtime_Access_Type => Guiyom.Default_Runtime.Runtime_Access,
     initialize_owner    => Guiyom.Default_Runtime.initialize,
     get_owned_runtime   => Guiyom.Default_Runtime.get_runtime,
     finalize_owner      => Guiyom.Default_Runtime.finalize,
     owner_is_empty      => Guiyom.Default_Runtime.is_empty);
