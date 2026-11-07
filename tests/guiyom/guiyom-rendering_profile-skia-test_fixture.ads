-- ============================================================================
-- guiyom-rendering_profile-skia-test_fixture.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;

package Guiyom.Rendering_Profile.Skia.Test_Fixture is

  type Context is limited private;

  function initialize (self : in out Context) return Clair.Status.Code;

  function get_profile (self : Context)
  return Guiyom.Rendering_Profile.Profile_Access;

  function finalize (self : in out Context) return Clair.Status.Code;

  function is_empty (self : Context) return Boolean;

  procedure reset_diagnostics (self : in out Context);

  function reference_counts_equal
    (self     : Context;
     expected : Natural) return Boolean;

  function initialization_counts_equal
    (self     : Context;
     expected : Natural) return Boolean;

  function finalization_counts_equal
    (self     : Context;
     expected : Natural) return Boolean;

  function providers_are_healthy (self : Context) return Boolean;

private

  type Context is limited record
    owner : Guiyom.Rendering_Profile.Skia.Owner;
  end record;

end Guiyom.Rendering_Profile.Skia.Test_Fixture;
