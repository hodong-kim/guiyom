-- ============================================================================
-- guiyom-text_layout_provider.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Provider_Identity;

package Guiyom.Text_Layout_Provider is

  type Text_Resource_Kind is
    (Native_Text_Resource,
     Portable_Glyph_Run);

  type Capabilities is record
    -- True means bidirectional layout is supported within each complete,
    -- self-contained Layout text. It does not promise recovery of omitted
    -- shaping or directional context across caller-defined fragment boundaries.
    supports_bidirectional_text : Boolean := False;
    -- True means Layout.get_rects_for_range is supported.
    supports_range_geometry     : Boolean := False;
    -- True means Layout.get_text_position_at_coordinate is supported.
    supports_hit_testing        : Boolean := False;
  end record;

  type Provider is limited interface;
  type Provider_Access is access all Provider'class;

  function get_identity (self : Provider)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function get_capabilities (self : Provider) return Capabilities is abstract;

  function accepts_font_resource_family
    (self   : Provider;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean is abstract;

  function get_text_resource_family (self : Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id is abstract;

  function get_text_resource_kind (self : Provider)
  return Text_Resource_Kind is abstract;

  function acquire (self : in out Provider)
  return Clair.Status.Code is abstract;

  function release (self : in out Provider)
  return Clair.Status.Code is abstract;

end Guiyom.Text_Layout_Provider;
