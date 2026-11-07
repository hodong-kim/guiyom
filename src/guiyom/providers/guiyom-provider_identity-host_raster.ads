-- ============================================================================
-- guiyom-provider_identity-host_raster.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Provider_Identity.Host_Raster is

  -- Host-readable raster targets shared by display and graphics providers.
  TARGET_FAMILY_ID : constant Resource_Family_Id :=
    make_resource_family_id (16#4755_4959_4852_0001#, 1);

end Guiyom.Provider_Identity.Host_Raster;
