-- ============================================================================
-- tests-provider_identity.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Provider_Identity;

package body Tests.Provider_Identity is

  use type Guiyom.Provider_Identity.Identity_Word;
  use type Guiyom.Provider_Identity.Provider_Id;

  procedure test_fixed_size_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider_a : constant Guiyom.Provider_Identity.Provider_Id
               := Guiyom.Provider_Identity.make_provider_id (1, 2);
    provider_b : constant Guiyom.Provider_Identity.Provider_Id
               := Guiyom.Provider_Identity.make_provider_id (1, 3);
    profile : constant Guiyom.Provider_Identity.Profile_Id
            := Guiyom.Provider_Identity.make_profile_id (4, 5);
    family : constant Guiyom.Provider_Identity.Resource_Family_Id
           := Guiyom.Provider_Identity.make_resource_family_id (6, 7);
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.Provider_Id'size = 128,
       True,
       "Provider identities must remain 128-bit values.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.Profile_Id'size = 128,
       True,
       "Profile identities must remain 128-bit values.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.Resource_Family_Id'size = 128,
       True,
       "Resource-family identities must remain 128-bit values.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       provider_a /= provider_b,
       True,
       "Provider identity equality must compare both words.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.high_word (provider_a) = 1 and then
       Guiyom.Provider_Identity.low_word (provider_a) = 2,
       True,
       "Provider identity accessors must preserve both words.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.high_word (profile) = 4 and then
       Guiyom.Provider_Identity.low_word (profile) = 5,
       True,
       "Profile identity accessors must preserve both words.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.high_word (family) = 6 and then
       Guiyom.Provider_Identity.low_word (family) = 7,
       True,
       "Resource-family accessors must preserve both words.");
  end test_fixed_size_values;

  procedure test_null_state (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Provider_Identity.Provider_Id;
    profile  : Guiyom.Provider_Identity.Profile_Id;
    family   : Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null (provider),
       True,
       "A default provider identity must be null.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null (profile),
       True,
       "A default profile identity must be null.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null (family),
       True,
       "A default resource-family identity must be null.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null
         (Guiyom.Provider_Identity.NULL_PROVIDER_ID),
       True,
       "The null provider identity constant must be null.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null
         (Guiyom.Provider_Identity.NULL_PROFILE_ID),
       True,
       "The null profile identity constant must be null.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Provider_Identity.is_null
         (Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID),
       True,
       "The null resource-family identity constant must be null.");
  end test_null_state;

  procedure test_null_construction_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider_rejected : Boolean := False;
    profile_rejected  : Boolean := False;
    family_rejected   : Boolean := False;
  begin
    begin
      declare
        identity : constant Guiyom.Provider_Identity.Provider_Id
                 := Guiyom.Provider_Identity.make_provider_id (0, 0);
        pragma unreferenced (identity);
      begin
        null;
      end;
    exception
      when Program_Error =>
        provider_rejected := True;
    end;

    begin
      declare
        identity : constant Guiyom.Provider_Identity.Profile_Id
                 := Guiyom.Provider_Identity.make_profile_id (0, 0);
        pragma unreferenced (identity);
      begin
        null;
      end;
    exception
      when Program_Error =>
        profile_rejected := True;
    end;

    begin
      declare
        identity : constant Guiyom.Provider_Identity.Resource_Family_Id
                 := Guiyom.Provider_Identity.make_resource_family_id (0, 0);
        pragma unreferenced (identity);
      begin
        null;
      end;
    exception
      when Program_Error =>
        family_rejected := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       provider_rejected,
       True,
       "Provider identity construction must reject the null value.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       profile_rejected,
       True,
       "Profile identity construction must reject the null value.");
    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       family_rejected,
       True,
       "Resource-family construction must reject the null value.");
  end test_null_construction_is_rejected;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider identities preserve fixed-size values",
       test_fixed_size_values'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider identity null state is explicit",
       test_null_state'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Provider identity constructors reject null values",
       test_null_construction_is_rejected'access);
  end run;

end Tests.Provider_Identity;
