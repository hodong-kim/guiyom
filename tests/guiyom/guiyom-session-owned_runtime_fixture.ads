-- ============================================================================
-- guiyom-session-owned_runtime_fixture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Runtime;

generic
  type Owner_Type is limited private;
  type Runtime_Access_Type is access all Guiyom.Runtime.Context;

  with function initialize_owner
    (self   : in out Owner_Type;
     config : Guiyom.Runtime.Configuration :=
       Guiyom.Runtime.DEFAULT_CONFIGURATION) return Clair.Status.Code;
  with function get_owned_runtime
    (self : in out Owner_Type) return Runtime_Access_Type;
  with function finalize_owner
    (self : in out Owner_Type) return Clair.Status.Code;
  with function owner_is_empty (self : Owner_Type) return Boolean;

package Guiyom.Session.Owned_Runtime_Fixture is

  --! summary: Initializes a Session with one explicitly selected Runtime owner.
  procedure initialize (self : in out Context);

  --! summary: Finalizes the Session and releases that exact Runtime owner.
  procedure finalize (self : in out Context);

end Guiyom.Session.Owned_Runtime_Fixture;
