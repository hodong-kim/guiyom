-- ============================================================================
-- guiyom-graphics_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;

package Guiyom.Graphics_Provider is

  type Capabilities is record
    supports_shapes                : Boolean := False;
    supports_images                : Boolean := False;
    supports_native_text_resources : Boolean := False;
    supports_portable_glyph_runs   : Boolean := False;
  end record;

  type Provider is limited interface;
  type Provider_Access is access all Provider'class;

  function get_identity (self : Provider)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function get_capabilities (self : Provider) return Capabilities is abstract;

  function get_surface_resource_family (self : Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id is abstract;

  function accepts_target_resource_family
    (self   : Provider;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is abstract;

  function accepts_text_resource_family
    (self   : Provider;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is abstract;

  function acquire (self : in out Provider)
  return Clair.Status.Code is abstract;

  function release (self : in out Provider)
  return Clair.Status.Code is abstract;

end Guiyom.Graphics_Provider;
