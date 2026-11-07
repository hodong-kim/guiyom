-- ============================================================================
-- guiyom-image_resource_factory.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Render_Resources;
with Interfaces;

package Guiyom.Image_Resource_Factory is

  type Factory is limited interface;
  type Factory_Access is access all Factory'class;

  -- Result of one bounded external asset load. Contract_Violation is reserved
  -- for a broken internal caller/factory invariant; all Asset_* and
  -- Provider_Failure outcomes are controlled external failures.
  type Load_Result is
    (Load_Success,
     Asset_Unavailable,
     Asset_Invalid,
     Budget_Exceeded,
     Load_Out_Of_Memory,
     Provider_Failure,
     Contract_Violation);

  MAX_PATH_BYTES : constant Positive := 4 * 1024;
  MAX_ICON_NAME_BYTES : constant Positive := 255;
  MAX_RASTER_ENCODED_BYTES : constant Interfaces.Unsigned_64 :=
    16_777_216;
  MAX_SVG_ENCODED_BYTES : constant Interfaces.Unsigned_64 :=
    4_194_304;
  MAX_RASTER_AXIS_EXTENT : constant Positive := 8_192;
  MAX_RASTER_PIXELS : constant Interfaces.Unsigned_64 :=
    16_777_216;
  MAX_RASTER_ACCOUNTED_BYTES_PER_PIXEL : constant Interfaces.Unsigned_64 := 8;
  MAX_RASTER_ACCOUNTED_BYTES : constant Interfaces.Unsigned_64 :=
    134_217_728;
  MAX_SVG_CONTAINER_EXTENT : constant Positive := 8_192;

  function encoded_size_within_budget
    (kind  : Guiyom.Render_Resources.Image_Kind;
     bytes : Interfaces.Unsigned_64) return Boolean;

  function raster_dimensions_within_budget
    (width  : Integer;
     height : Integer) return Boolean;

  function svg_container_within_budget
    (width  : Float;
     height : Float) return Boolean;

  function from_provider (provider : Guiyom.Graphics_Provider.Provider_Access)
  return Factory_Access;

  function get_provider_identity (self : Factory)
  return Guiyom.Provider_Identity.Provider_Id is abstract;

  function get_resource_family (self : Factory)
  return Guiyom.Provider_Identity.Resource_Family_Id is abstract;

  -- Short-lived usage pin on the exact Graphics Provider object that also
  -- implements this Factory view. This lets resource construction run outside
  -- Widget LCBS without inventing a second factory lifetime owner.
  function acquire_provider
    (self : not null Factory_Access) return Clair.Status.Code;

  function release_provider
    (self : not null Factory_Access) return Clair.Status.Code;

  -- Creates one backend-owned image resource from `path`.  The caller-supplied
  -- token must be empty.  Success publishes exactly one owned reference.
  function create_from_file
    (self     : in out Factory;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Load_Result is abstract;

  -- Optional capability implemented by the same exact Graphics Provider object
  -- when it can resolve platform named icons. This adds no second resource
  -- owner; file and named-icon resources retain the same Factory/Provider
  -- provenance and Image_Reference lifetime contract.
  type Named_Icon_Factory is limited interface and Factory;
  type Named_Icon_Factory_Access is access all Named_Icon_Factory'class;

  -- Named icons are opaque exact identities, not paths. The core does not
  -- rewrite names (including -symbolic suffixes). A concrete factory may map
  -- the exact identity through its platform icon-theme mechanism and returns
  -- the resolved asset's immutable color treatment with the resource.
  function is_valid_icon_name (name : String) return Boolean;

  function as_named_icon_factory
    (self : Factory_Access) return Named_Icon_Factory_Access;

  function create_from_icon_name
    (self             : in out Named_Icon_Factory;
     name             : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Load_Result is abstract;

end Guiyom.Image_Resource_Factory;
