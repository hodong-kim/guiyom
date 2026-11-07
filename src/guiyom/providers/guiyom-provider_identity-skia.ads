-- ============================================================================
-- guiyom-provider_identity-skia.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Provider_Identity.Skia is

  GRAPHICS_PROVIDER_ID : constant Provider_Id :=
    make_provider_id (16#4755_4959_534B_4941#, 1);

  FONT_PROVIDER_ID : constant Provider_Id :=
    make_provider_id (16#4755_4959_534B_4941#, 2);

  TEXT_LAYOUT_PROVIDER_ID : constant Provider_Id :=
    make_provider_id (16#4755_4959_534B_4941#, 3);

  SKIA_PROFILE_ID : constant Profile_Id :=
    make_profile_id (16#4755_4959_534B_4941#, 1);

  SURFACE_RESOURCE_FAMILY_ID : constant Resource_Family_Id :=
    make_resource_family_id (16#4755_4959_534B_5201#, 1);

  FONT_RESOURCE_FAMILY_ID : constant Resource_Family_Id :=
    make_resource_family_id (16#4755_4959_534B_5201#, 2);

  TEXT_RESOURCE_FAMILY_ID : constant Resource_Family_Id :=
    make_resource_family_id (16#4755_4959_534B_5201#, 3);

  IMAGE_RESOURCE_FAMILY_ID : constant Resource_Family_Id :=
    make_resource_family_id (16#4755_4959_534B_5201#, 4);

end Guiyom.Provider_Identity.Skia;
