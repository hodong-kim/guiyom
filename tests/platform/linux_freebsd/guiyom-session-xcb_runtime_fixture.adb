-- ============================================================================
-- guiyom-session-xcb_runtime_fixture.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display.XCB;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Runtime.Default_Generic;
with Guiyom.Session.Owned_Runtime_Fixture;

package body Guiyom.Session.XCB_Runtime_Fixture is

  package XCB_Runtime is new Guiyom.Runtime.Default_Generic
    (Backend_Provider_Owner => Guiyom.Display.XCB.Provider_Owner,
     create_provider        => Guiyom.Display.XCB.create_provider,
     get_provider           => Guiyom.Display.XCB.get_provider,
     destroy_provider       => Guiyom.Display.XCB.destroy_provider,
     Rendering_Profile_Owner     => Guiyom.Rendering_Profile.Skia.Owner,
     create_rendering_profile    => Guiyom.Rendering_Profile.Skia.create_profile,
     get_rendering_profile       => Guiyom.Rendering_Profile.Skia.get_profile,
     destroy_rendering_profile   => Guiyom.Rendering_Profile.Skia.destroy_profile,
     rendering_profile_is_empty  => Guiyom.Rendering_Profile.Skia.is_empty);

  package Fixture is new Guiyom.Session.Owned_Runtime_Fixture
    (Owner_Type          => XCB_Runtime.Owner,
     Runtime_Access_Type => XCB_Runtime.Runtime_Access,
     initialize_owner    => XCB_Runtime.initialize,
     get_owned_runtime   => XCB_Runtime.get_runtime,
     finalize_owner      => XCB_Runtime.finalize,
     owner_is_empty      => XCB_Runtime.is_empty);

  procedure initialize (self : in out Context) is
  begin
    Fixture.initialize (self);
  end initialize;

  procedure finalize (self : in out Context) is
  begin
    Fixture.finalize (self);
  end finalize;

end Guiyom.Session.XCB_Runtime_Fixture;
