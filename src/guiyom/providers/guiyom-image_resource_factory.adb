-- ============================================================================
-- guiyom-image_resource_factory.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Image_Resource_Factory is

  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Interfaces.Unsigned_64;


  function encoded_size_within_budget
    (kind  : Guiyom.Render_Resources.Image_Kind;
     bytes : Interfaces.Unsigned_64) return Boolean is
  begin
    return bytes > 0 and then
      (if kind = Guiyom.Render_Resources.SVG_Image
       then bytes <= MAX_SVG_ENCODED_BYTES
       else bytes <= MAX_RASTER_ENCODED_BYTES);
  end encoded_size_within_budget;

  function raster_dimensions_within_budget
    (width  : Integer;
     height : Integer) return Boolean
  is
    w         : Interfaces.Unsigned_64;
    h         : Interfaces.Unsigned_64;
    pixels    : Interfaces.Unsigned_64;
    row_bytes : Interfaces.Unsigned_64;
  begin
    if width <= 0 or else height <= 0 or else
       width > MAX_RASTER_AXIS_EXTENT or else
       height > MAX_RASTER_AXIS_EXTENT
    then
      return False;
    end if;

    w := Interfaces.Unsigned_64(width);
    h := Interfaces.Unsigned_64(height);

    if w > MAX_RASTER_PIXELS / h then
      return False;
    end if;
    pixels := w * h;

    if w > MAX_RASTER_ACCOUNTED_BYTES /
             MAX_RASTER_ACCOUNTED_BYTES_PER_PIXEL
    then
      return False;
    end if;
    row_bytes := w * MAX_RASTER_ACCOUNTED_BYTES_PER_PIXEL;

    return pixels <= MAX_RASTER_PIXELS and then
      row_bytes <= MAX_RASTER_ACCOUNTED_BYTES and then
      h <= MAX_RASTER_ACCOUNTED_BYTES / row_bytes;
  end raster_dimensions_within_budget;

  function svg_container_within_budget
    (width  : Float;
     height : Float) return Boolean is
  begin
    return width > 0.0 and then height > 0.0 and then
      width <= Float(MAX_SVG_CONTAINER_EXTENT) and then
      height <= Float(MAX_SVG_CONTAINER_EXTENT);
  end svg_container_within_budget;

  function provider_view
    (self : not null Factory_Access)
  return Guiyom.Graphics_Provider.Provider_Access
  is
    provider : Guiyom.Graphics_Provider.Provider_Access := null;
  begin
    if not (self.all in Guiyom.Graphics_Provider.Provider'class) then
      return null;
    end if;

    provider := Guiyom.Graphics_Provider.Provider_Access(self);
    if provider.get_identity /= self.get_provider_identity then
      return null;
    end if;
    return provider;
  end provider_view;

  function acquire_provider
    (self : not null Factory_Access) return Clair.Status.Code
  is
    provider : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider_view (self);
  begin
    if provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    return provider.acquire;
  end acquire_provider;

  function release_provider
    (self : not null Factory_Access) return Clair.Status.Code
  is
    provider : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider_view (self);
  begin
    if provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    return provider.release;
  end release_provider;

  function from_provider (provider : Guiyom.Graphics_Provider.Provider_Access)
  return Factory_Access
  is
    resolved_factory  : Factory_Access;
    provider_identity : Guiyom.Provider_Identity.Provider_Id;
    factory_identity  : Guiyom.Provider_Identity.Provider_Id;
  begin
    if provider = null or else
       not provider.get_capabilities.supports_images or else
       not (provider.all in Factory'class)
    then
      return null;
    end if;

    resolved_factory  := Factory_Access(provider);
    provider_identity := provider.get_identity;
    factory_identity  := resolved_factory.get_provider_identity;

    if Guiyom.Provider_Identity.is_null (provider_identity) or else
       Guiyom.Provider_Identity.is_null (factory_identity) or else
       provider_identity /= factory_identity
    then
      return null;
    end if;

    if Guiyom.Provider_Identity.is_null
      (resolved_factory.get_resource_family)
    then
      return null;
    end if;

    return resolved_factory;
  end from_provider;


  function is_valid_icon_name (name : String) return Boolean is
  begin
    if name'length = 0 or else name'length > MAX_ICON_NAME_BYTES then
      return False;
    end if;

    for ch of name loop
      if ch = '/' or else Character'Pos(ch) = 16#5C# or else
         Character'Pos(ch) = 0
      then
        return False;
      end if;
    end loop;
    return True;
  end is_valid_icon_name;


  function as_named_icon_factory
    (self : Factory_Access) return Named_Icon_Factory_Access is
  begin
    if self = null or else
       not (self.all in Named_Icon_Factory'class)
    then
      return null;
    end if;

    return Named_Icon_Factory_Access(self);
  end as_named_icon_factory;

end Guiyom.Image_Resource_Factory;
