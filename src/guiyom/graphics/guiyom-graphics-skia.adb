-- ============================================================================
-- guiyom-graphics-skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Characters.Handling;
with Ada.Directories;
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with Guiyom.Icon_Theme_Resolver;
with Guiyom.Provider_Identity.Host_Raster;
with Guiyom.Provider_Identity.Skia;
with Guiyom.Renderer.Skia;
with Skia.Data;
with Skia.Graphics;
with Skia.Image;
with Skia.Stream;
with Skia.SVGDOM;
with System;

package body Guiyom.Graphics.Skia is

  use type Clair.Status.Code;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Guiyom.Renderer.Renderer_Access;
  use type Standard.Skia.Data.Handle;
  use type Standard.Skia.Image.Handle;
  use type Standard.Skia.SVGDOM.Handle;
  use type Interfaces.Unsigned_64;

  function image_to_address is new Ada.Unchecked_Conversion
    (Standard.Skia.Image.Handle, System.Address);
  function svg_to_address is new Ada.Unchecked_Conversion
    (Standard.Skia.SVGDOM.Handle, System.Address);
  function address_to_image is new Ada.Unchecked_Conversion
    (System.Address, Standard.Skia.Image.Handle);
  function address_to_svg is new Ada.Unchecked_Conversion
    (System.Address, Standard.Skia.SVGDOM.Handle);

  procedure release_image (handle : System.Address) is
  begin
    Standard.Skia.Image.Unref (address_to_image (handle));
  end release_image;

  procedure release_svg (handle : System.Address) is
  begin
    Standard.Skia.SVGDOM.Unref (address_to_svg (handle));
  end release_svg;

  function ends_with_svg (path : String) return Boolean
  is
    use Ada.Characters.Handling;
  begin
    return path'length >= 4 and then
      To_Lower (path (path'last - 3 .. path'last)) = ".svg";
  end ends_with_svg;

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      owner.provider := new Provider_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end create_provider;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    return Guiyom.Graphics_Provider.Provider_Access(owner.provider);
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    owner.provider.lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;

    begin
      free_provider (owner.provider);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end destroy_provider;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.GRAPHICS_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Graphics_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_shapes                => True,
       supports_images                => True,
       supports_native_text_resources => True,
       supports_portable_glyph_runs   => False);
  end get_capabilities;

  overriding function get_surface_resource_family
    (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.SURFACE_RESOURCE_FAMILY_ID;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = Guiyom.Provider_Identity.Host_Raster.TARGET_FAMILY_ID;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID;
  end accepts_text_resource_family;

  overriding function get_provider_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.get_identity;
  end get_provider_identity;

  overriding function get_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.IMAGE_RESOURCE_FAMILY_ID;
  end get_resource_family;

  function create_from_resolved_file
    (self       : in out Provider_Implementation;
     path       : String;
     color_mode : Guiyom.Render_Resources.Image_Color_Mode;
     resource   : in out Guiyom.Render_Resources.Image_Reference;
     width      : out Float;
     height     : out Float;
     kind       : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result
  is
    image       : Standard.Skia.Image.Handle := Standard.Skia.Image.Null_Handle;
    svg         : Standard.Skia.SVGDOM.Handle := Standard.Skia.SVGDOM.Null_Handle;
    data        : Standard.Skia.Data.Handle := Standard.Skia.Data.Null_Handle;
    stream      : Standard.Skia.Stream.RStream := Standard.Skia.Stream.Null_RStream;
    encoded_len : Interfaces.Unsigned_64 := 0;
  begin
    width  := 0.0;
    height := 0.0;
    kind   := Guiyom.Render_Resources.Raster_Image;

    if not self.lifecycle_state.is_active or else
       path'length = 0 or else
       not Guiyom.Render_Resources.is_null (resource)
    then
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    end if;

    if path'length > Guiyom.Image_Resource_Factory.MAX_PATH_BYTES then
      return Guiyom.Image_Resource_Factory.Budget_Exceeded;
    end if;

    if ends_with_svg (path) then
      kind := Guiyom.Render_Resources.SVG_Image;
    end if;

    begin
      encoded_len := Interfaces.Unsigned_64(Ada.Directories.Size (path));
    exception
      when Ada.Directories.Name_Error | Ada.Directories.Use_Error =>
        return Guiyom.Image_Resource_Factory.Asset_Unavailable;
      when Storage_Error =>
        return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
      when others =>
        return Guiyom.Image_Resource_Factory.Provider_Failure;
    end;

    if encoded_len = 0 then
      return Guiyom.Image_Resource_Factory.Asset_Invalid;
    elsif not Guiyom.Image_Resource_Factory.encoded_size_within_budget
      (kind, encoded_len)
    then
      return Guiyom.Image_Resource_Factory.Budget_Exceeded;
    end if;

    if kind = Guiyom.Render_Resources.SVG_Image then
      begin
        stream := Standard.Skia.Stream.Create_File_Read (path);
      exception
        when Storage_Error =>
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when others =>
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
      if not Standard.Skia.Stream.Is_Valid (stream) then
        Standard.Skia.Stream.Destroy (stream);
        return Guiyom.Image_Resource_Factory.Asset_Unavailable;
      end if;

      begin
        svg := Standard.Skia.SVGDOM.Make_From_Stream (stream);
      exception
        when Storage_Error =>
          Standard.Skia.Stream.Destroy (stream);
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when others =>
          Standard.Skia.Stream.Destroy (stream);
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
      Standard.Skia.Stream.Destroy (stream);

      if svg = Standard.Skia.SVGDOM.Null_Handle then
        return Guiyom.Image_Resource_Factory.Asset_Invalid;
      end if;

      begin
        Standard.Skia.SVGDOM.Get_Container_Size (svg, width, height);
        if width <= 0.0 or else height <= 0.0 then
          Standard.Skia.SVGDOM.Unref (svg);
          return Guiyom.Image_Resource_Factory.Asset_Invalid;
        elsif not Guiyom.Image_Resource_Factory.svg_container_within_budget
          (width, height)
        then
          Standard.Skia.SVGDOM.Unref (svg);
          return Guiyom.Image_Resource_Factory.Budget_Exceeded;
        end if;

        Guiyom.Render_Resources.adopt_image_reference
          (reference       => resource,
           handle          => svg_to_address (svg),
           provider        =>
             Guiyom.Graphics_Provider.Provider_Access'(self'unchecked_access),
           resource_family => self.get_resource_family,
           kind            => kind,
           color_mode      => color_mode,
           release_proc    => release_svg'access);
      exception
        when Storage_Error =>
          Standard.Skia.SVGDOM.Unref (svg);
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when Program_Error =>
          Standard.Skia.SVGDOM.Unref (svg);
          return Guiyom.Image_Resource_Factory.Contract_Violation;
        when others =>
          Standard.Skia.SVGDOM.Unref (svg);
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
    else
      begin
        data := Standard.Skia.Data.Make_From_File_Name (path);
      exception
        when Storage_Error =>
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when others =>
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
      if data = Standard.Skia.Data.Null_Handle then
        return Guiyom.Image_Resource_Factory.Asset_Unavailable;
      end if;

      begin
        image := Standard.Skia.Image.deferred_from_encoded_data
          (data, (has_value => False));
      exception
        when Storage_Error =>
          Standard.Skia.Data.Unref (data);
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when others =>
          Standard.Skia.Data.Unref (data);
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
      Standard.Skia.Data.Unref (data);

      if image = Standard.Skia.Image.Null_Handle then
        return Guiyom.Image_Resource_Factory.Asset_Invalid;
      end if;

      declare
        pixel_width  : constant Integer := Standard.Skia.Image.Get_Width (image);
        pixel_height : constant Integer := Standard.Skia.Image.Get_Height (image);
      begin
        if pixel_width <= 0 or else pixel_height <= 0 then
          Standard.Skia.Image.Unref (image);
          return Guiyom.Image_Resource_Factory.Asset_Invalid;
        elsif not Guiyom.Image_Resource_Factory.raster_dimensions_within_budget
          (pixel_width, pixel_height)
        then
          Standard.Skia.Image.Unref (image);
          return Guiyom.Image_Resource_Factory.Budget_Exceeded;
        end if;
        width  := Float(pixel_width);
        height := Float(pixel_height);
      end;

      begin
        Guiyom.Render_Resources.adopt_image_reference
          (reference       => resource,
           handle          => image_to_address (image),
           provider        =>
             Guiyom.Graphics_Provider.Provider_Access'(self'unchecked_access),
           resource_family => self.get_resource_family,
           kind            => kind,
           color_mode      => color_mode,
           release_proc    => release_image'access);
      exception
        when Storage_Error =>
          Standard.Skia.Image.Unref (image);
          return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
        when Program_Error =>
          Standard.Skia.Image.Unref (image);
          return Guiyom.Image_Resource_Factory.Contract_Violation;
        when others =>
          Standard.Skia.Image.Unref (image);
          return Guiyom.Image_Resource_Factory.Provider_Failure;
      end;
    end if;

    return Guiyom.Image_Resource_Factory.Load_Success;
  end create_from_resolved_file;

  overriding function create_from_file
    (self     : in out Provider_Implementation;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result is
  begin
    return create_from_resolved_file
      (self       => self,
       path       => path,
       color_mode => Guiyom.Render_Resources.Original_Colors,
       resource   => resource,
       width      => width,
       height     => height,
       kind       => kind);
  end create_from_file;

  overriding function create_from_icon_name
    (self             : in out Provider_Implementation;
     name             : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width            : out Float;
     height           : out Float;
     kind             : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result
  is
    resolution : Guiyom.Icon_Theme_Resolver.Resolution;
  begin
    width  := 0.0;
    height := 0.0;
    kind   := Guiyom.Render_Resources.Raster_Image;

    if not self.lifecycle_state.is_active or else
       not Guiyom.Image_Resource_Factory.is_valid_icon_name (name) or else
       requested_extent = 0 or else
       not Guiyom.Render_Resources.is_null (resource)
    then
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    end if;

    resolution :=
      Guiyom.Icon_Theme_Resolver.resolve (name, requested_extent);

    case resolution.status is
      when Guiyom.Icon_Theme_Resolver.Resolved =>
        return create_from_resolved_file
          (self       => self,
           path       => Guiyom.Icon_Theme_Resolver.path_value (resolution),
           color_mode => resolution.color_mode,
           resource   => resource,
           width      => width,
           height     => height,
           kind       => kind);

      when Guiyom.Icon_Theme_Resolver.Unavailable =>
        return Guiyom.Image_Resource_Factory.Asset_Unavailable;

      when Guiyom.Icon_Theme_Resolver.Failed =>
        return Guiyom.Image_Resource_Factory.Provider_Failure;
    end case;
  exception
    when Storage_Error =>
      return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
    when Program_Error =>
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    when others =>
      return Guiyom.Image_Resource_Factory.Provider_Failure;
  end create_from_icon_name;

  overriding function create_renderer
    (self     : in out Provider_Implementation;
     width    : Integer;
     height   : Integer;
     renderer : out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code is
  begin
    renderer := null;

    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if width <= 0 or else height <= 0 then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    begin
      renderer := Guiyom.Renderer.Renderer_Access
        (Guiyom.Renderer.Skia.create (width, height));
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    if renderer = null then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Clair.Status.OK;
  end create_renderer;

  overriding function destroy_renderer
    (self     : in out Provider_Implementation;
     renderer : in out Guiyom.Renderer.Renderer_Access)
  return Clair.Status.Code is
  begin
    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if renderer = null or else
       not (renderer.all in Guiyom.Renderer.Skia.Object'class)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    begin
      Guiyom.Renderer.free (renderer);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;

    if renderer /= null then
      return Clair.Status.INTERNAL_ERROR;
    end if;

    return Clair.Status.OK;
  end destroy_renderer;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);

    if status /= Clair.Status.OK or else not is_first then
      return status;
    end if;

    begin
      Standard.Skia.Graphics.initialize;
    exception
      when Storage_Error =>
        self.lifecycle_state.complete_acquire (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        self.lifecycle_state.complete_acquire (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_acquire (True);
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);

    if status /= Clair.Status.OK or else not is_last then
      return status;
    end if;

    -- Skia.Graphics.purge_all_caches purges process-wide Skia caches.  Provider
    -- ownership is intentionally local, so one Provider release must not
    -- perturb peer owners that remain active.
    self.lifecycle_state.complete_release (True);
    return Clair.Status.OK;
  end release;

  function diagnostic_reference_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.reference_total);
  end diagnostic_reference_count;

  function diagnostic_initialization_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.initialization_total);
  end diagnostic_initialization_count;

  function diagnostic_finalization_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.finalization_total);
  end diagnostic_finalization_count;

  function diagnostic_has_fault (owner : Provider_Owner) return Boolean is
  begin
    return owner.provider /= null and then owner.provider.lifecycle_state.has_fault;
  end diagnostic_has_fault;

  procedure reset_diagnostics_for_test (owner : in out Provider_Owner) is
  begin
    if owner.provider = null then
      raise Program_Error with "Skia Graphics Provider Owner is not initialized";
    end if;
    owner.provider.lifecycle_state.reset_diagnostics;
  end reset_diagnostics_for_test;

end Guiyom.Graphics.Skia;
