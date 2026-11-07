-- ============================================================================
-- guiyom-rendering_profile-skia-test_fixture.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts.Skia.Tester;
with Guiyom.Graphics.Skia.Tester;
with Guiyom.Text_Layout.Skia.Tester;

package body Guiyom.Rendering_Profile.Skia.Test_Fixture is

  function initialize (self : in out Context) return Clair.Status.Code is
  begin
    return Guiyom.Rendering_Profile.Skia.create_profile (self.owner);
  end initialize;

  function get_profile (self : Context)
  return Guiyom.Rendering_Profile.Profile_Access is
  begin
    return Guiyom.Rendering_Profile.Skia.get_profile (self.owner);
  end get_profile;

  function finalize (self : in out Context) return Clair.Status.Code is
  begin
    if Guiyom.Rendering_Profile.Skia.is_empty (self.owner) then
      return Clair.Status.OK;
    end if;
    return Guiyom.Rendering_Profile.Skia.destroy_profile (self.owner);
  end finalize;

  function is_empty (self : Context) return Boolean is
  begin
    return Guiyom.Rendering_Profile.Skia.is_empty (self.owner);
  end is_empty;

  procedure reset_diagnostics (self : in out Context) is
  begin
    Guiyom.Graphics.Skia.Tester.reset_diagnostics
      (self.owner.graphics_owner);
    Guiyom.Fonts.Skia.Tester.reset_diagnostics
      (self.owner.font_owner);
    Guiyom.Text_Layout.Skia.Tester.reset_diagnostics
      (self.owner.text_layout_owner);
  end reset_diagnostics;

  function reference_counts_equal
    (self     : Context;
     expected : Natural) return Boolean is
  begin
    return
      Guiyom.Graphics.Skia.Tester.get_reference_count
        (self.owner.graphics_owner) = expected and then
      Guiyom.Fonts.Skia.Tester.get_reference_count
        (self.owner.font_owner) = expected and then
      Guiyom.Text_Layout.Skia.Tester.get_reference_count
        (self.owner.text_layout_owner) = expected;
  end reference_counts_equal;

  function initialization_counts_equal
    (self     : Context;
     expected : Natural) return Boolean is
  begin
    return
      Guiyom.Graphics.Skia.Tester.get_initialization_count
        (self.owner.graphics_owner) = expected and then
      Guiyom.Fonts.Skia.Tester.get_initialization_count
        (self.owner.font_owner) = expected and then
      Guiyom.Text_Layout.Skia.Tester.get_initialization_count
        (self.owner.text_layout_owner) = expected;
  end initialization_counts_equal;

  function finalization_counts_equal
    (self     : Context;
     expected : Natural) return Boolean is
  begin
    return
      Guiyom.Graphics.Skia.Tester.get_finalization_count
        (self.owner.graphics_owner) = expected and then
      Guiyom.Fonts.Skia.Tester.get_finalization_count
        (self.owner.font_owner) = expected and then
      Guiyom.Text_Layout.Skia.Tester.get_finalization_count
        (self.owner.text_layout_owner) = expected;
  end finalization_counts_equal;

  function providers_are_healthy (self : Context) return Boolean is
  begin
    return
      not Guiyom.Graphics.Skia.Tester.has_fault
        (self.owner.graphics_owner) and then
      not Guiyom.Fonts.Skia.Tester.has_fault
        (self.owner.font_owner) and then
      not Guiyom.Text_Layout.Skia.Tester.has_fault
        (self.owner.text_layout_owner);
  end providers_are_healthy;

end Guiyom.Rendering_Profile.Skia.Test_Fixture;
