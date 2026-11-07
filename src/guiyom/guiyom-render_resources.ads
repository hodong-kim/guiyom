-- ============================================================================
-- guiyom-render_resources.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with System;

with Guiyom.Graphics_Provider;
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout_Provider;

package Guiyom.Render_Resources is

  type Paragraph_Release_Procedure is access procedure
    (handle : System.Address);

  type Image_Kind is (Raster_Image, SVG_Image);

  -- Immutable renderer-facing color treatment carried with an image resource.
  -- Original_Colors preserves the asset. Theme_Foreground treats the asset as
  -- an alpha/template source whose visible color is resolved by the Widget.
  type Image_Color_Mode is (Original_Colors, Theme_Foreground);

  type Image_Resource_View is record
    handle          : System.Address := System.NULL_ADDRESS;
    provider        : Guiyom.Provider_Identity.Provider_Id :=
      Guiyom.Provider_Identity.NULL_PROVIDER_ID;
    resource_family : Guiyom.Provider_Identity.Resource_Family_Id :=
      Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID;
    kind            : Image_Kind := Raster_Image;
    color_mode      : Image_Color_Mode := Original_Colors;
  end record;

  type Image_Release_Procedure is access procedure
    (handle : System.Address);

  type Image_Reference is limited private;
  type Image_Reference_List is limited private;

  -- Adopts one already-owned native image/SVG reference.  Success acquires
  -- exactly one Graphics Provider reference for the shared control block.
  -- The target must be empty.  A null handle leaves it empty.
  procedure adopt_image_reference
    (reference       : in out Image_Reference;
     handle          : System.Address;
     provider        : not null Guiyom.Graphics_Provider.Provider_Access;
     resource_family : Guiyom.Provider_Identity.Resource_Family_Id;
     kind            : Image_Kind;
     color_mode      : Image_Color_Mode := Original_Colors;
     release_proc    : not null Image_Release_Procedure);

  -- Acquires one independent native ownership token from an existing token.
  procedure acquire
    (source : Image_Reference;
     target : in out Image_Reference);

  function is_null (reference : Image_Reference) return Boolean;

  -- Releases the ownership count represented by `reference`.  The final token
  -- releases native ownership, then the Graphics Provider acquisition.
  procedure clear (reference : in out Image_Reference);

  procedure swap
    (left  : in out Image_Reference;
     right : in out Image_Reference);

  function snapshot (reference : Image_Reference) return Image_Resource_View;

  function length (references : Image_Reference_List) return Natural;

  procedure append_move
    (references : in out Image_Reference_List;
     reference  : in out Image_Reference);

  procedure clear (references : in out Image_Reference_List);

  procedure swap
    (left  : in out Image_Reference_List;
     right : in out Image_Reference_List);

  function snapshot
    (references : Image_Reference_List;
     index      : Positive) return Image_Resource_View;

  -- One explicit, non-copyable ownership token.  No Adjust or Finalize hook
  -- exists; creation, acquisition, movement, and release are named operations.
  type Paragraph_Reference is limited private;
  type Paragraph_Reference_List is limited private;

  -- Serializes mutable native execution, independently of ownership counts.
  -- The source token/list entry must remain live and unchanged through end.
  -- Never enter LCBS, construct layouts, or recursively execute this paragraph
  -- while guarded. Independent token retain/release remains available.
  type Paragraph_Execution_Guard is limited private;

  procedure begin_execution
    (reference : Paragraph_Reference;
     guard     : in out Paragraph_Execution_Guard);

  procedure begin_execution
    (references : Paragraph_Reference_List;
     index      : Positive;
     guard      : in out Paragraph_Execution_Guard);

  procedure end_execution (guard : in out Paragraph_Execution_Guard);

  type Paragraph_Resource_View is record
    handle          : System.Address := System.NULL_ADDRESS;
    provider        : Guiyom.Provider_Identity.Provider_Id :=
      Guiyom.Provider_Identity.NULL_PROVIDER_ID;
    resource_family : Guiyom.Provider_Identity.Resource_Family_Id :=
      Guiyom.Provider_Identity.NULL_RESOURCE_FAMILY_ID;
  end record;

  -- Creates one ownership token in `reference`.  The target must be empty.
  -- Success transfers the native handle and acquires one provider reference.
  procedure create_paragraph
    (reference    : in out Paragraph_Reference;
     handle       : System.Address;
     provider     : not null Guiyom.Text_Layout_Provider.Provider_Access;
     release_proc : not null Paragraph_Release_Procedure);

  -- Creates an independent ownership token.  The target must be empty.
  procedure acquire
    (source : Paragraph_Reference;
     target : in out Paragraph_Reference);

  function is_null (reference : Paragraph_Reference) return Boolean;

  -- Releases exactly the ownership count represented by `reference` and makes
  -- the token empty.  Native and provider cleanup run outside the object lock.
  procedure clear (reference : in out Paragraph_Reference);

  procedure swap
    (left  : in out Paragraph_Reference;
     right : in out Paragraph_Reference);

  function snapshot (reference : Paragraph_Reference)
  return Paragraph_Resource_View;

  -- Render_Batch owns a limited list so batch copying is rejected at compile
  -- time.  append_move transfers one token without retain/release churn.
  function length (references : Paragraph_Reference_List) return Natural;

  procedure append_move
    (references : in out Paragraph_Reference_List;
     reference  : in out Paragraph_Reference);

  -- Acquires one independent token from an owned list entry. The list remains
  -- the owner of its original reference and the target must be empty.
  procedure acquire
    (source : Paragraph_Reference_List;
     index  : Positive;
     target : in out Paragraph_Reference);

  procedure clear (references : in out Paragraph_Reference_List);

  procedure swap
    (left  : in out Paragraph_Reference_List;
     right : in out Paragraph_Reference_List);

  function snapshot
    (references : Paragraph_Reference_List;
     index      : Positive)
  return Paragraph_Resource_View;

private

  type Image_Resource_State is (Live, Finalizing);

  type Image_Control_Block is limited record
    mutex           : Guiyom.Mutex;
    state           : Image_Resource_State := Live;
    view            : Image_Resource_View;
    provider_owner  : Guiyom.Graphics_Provider.Provider_Access := null;
    release_proc    : Image_Release_Procedure := null;
    reference_count : Natural := 1;
  end record;

  type Image_Control_Access is access all Image_Control_Block;

  type Image_Reference is limited record
    control : Image_Control_Access := null;
  end record;

  package Image_Control_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Image_Control_Access);

  type Image_Reference_List is limited record
    controls : Image_Control_Vectors.Vector;
  end record;

  procedure retain_image_control (control : Image_Control_Access);
  procedure release_image_control (control : Image_Control_Access);

  type Paragraph_Resource_State is (Live, Finalizing);

  type Paragraph_Control_Block is limited record
    mutex           : Guiyom.Mutex;
    execution_mutex : Guiyom.Mutex;
    state           : Paragraph_Resource_State := Live;
    view            : Paragraph_Resource_View;
    provider_owner  : Guiyom.Text_Layout_Provider.Provider_Access := null;
    release_proc    : Paragraph_Release_Procedure := null;
    reference_count : Natural := 1;
  end record;

  type Paragraph_Control_Access is access all Paragraph_Control_Block;

  type Paragraph_Execution_Guard is limited record
    control : Paragraph_Control_Access := null;
  end record;

  type Paragraph_Reference is limited record
    control : Paragraph_Control_Access := null;
  end record;

  package Paragraph_Control_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Paragraph_Control_Access);

  type Paragraph_Reference_List is limited record
    controls : Paragraph_Control_Vectors.Vector;
  end record;

  procedure retain_control (control : Paragraph_Control_Access);
  procedure release_control (control : Paragraph_Control_Access);

end Guiyom.Render_Resources;
