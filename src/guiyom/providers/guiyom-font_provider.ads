-- ============================================================================
-- guiyom-font_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;

package Guiyom.Font_Provider is


  type Provider is limited interface;
  type Provider_Access is access all Provider'class;

  function get_identity (self : Provider)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function get_font_resource_family (self : Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id is abstract;

  function acquire (self : in out Provider)
  return Clair.Status.Code is abstract;

  function release (self : in out Provider)
  return Clair.Status.Code is abstract;

end Guiyom.Font_Provider;
