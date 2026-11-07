-- ============================================================================
-- guiyom-render_resources.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Status;

package body Guiyom.Render_Resources is

  use type Ada.Containers.Count_Type;
  use type Clair.Status.Code;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Text_Layout_Provider.Text_Resource_Kind;
  use type System.Address;

  procedure free_control is new Ada.Unchecked_Deallocation
    (Object => Paragraph_Control_Block,
     Name   => Paragraph_Control_Access);

  procedure free_image_control is new Ada.Unchecked_Deallocation
    (Object => Image_Control_Block,
     Name   => Image_Control_Access);

  procedure require_empty (reference : Paragraph_Reference) is
  begin
    if reference.control /= null then
      raise Program_Error with
        "Guiyom.Render_Resources: ownership target is not empty";
    end if;
  end require_empty;

  procedure require_empty (reference : Image_Reference) is
  begin
    if reference.control /= null then
      raise Program_Error with
        "Guiyom.Render_Resources: image ownership target is not empty";
    end if;
  end require_empty;

  procedure retain_image_control (control : Image_Control_Access) is
  begin
    if control = null then
      return;
    end if;

    control.mutex.lock;
    begin
      if control.state /= Live or else control.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Render_Resources: retain of dead image reference";
      end if;

      if control.reference_count = Natural'last then
        raise Program_Error with
          "Guiyom.Render_Resources: image reference count overflow";
      end if;

      control.reference_count := control.reference_count + 1;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end retain_image_control;

  procedure release_image_control (control : Image_Control_Access)
  is
    owned           : Image_Control_Access := control;
    final_release   : Boolean := False;
    view            : Image_Resource_View;
    provider_owner  : Guiyom.Graphics_Provider.Provider_Access := null;
    release_proc    : Image_Release_Procedure := null;
    provider_status : Clair.Status.Code := Clair.Status.OK;
    native_failed   : Boolean := False;
    provider_failed : Boolean := False;
    provider_raised : Boolean := False;
    native_error    : Ada.Exceptions.Exception_Occurrence;
    provider_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if owned = null then
      return;
    end if;

    owned.mutex.lock;
    begin
      if owned.state /= Live or else owned.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Render_Resources: duplicate image release";
      end if;

      owned.reference_count := owned.reference_count - 1;
      if owned.reference_count = 0 then
        final_release        := True;
        owned.state          := Finalizing;
        view                 := owned.view;
        provider_owner       := owned.provider_owner;
        release_proc         := owned.release_proc;
        owned.view           := (others => <>);
        owned.provider_owner := null;
        owned.release_proc   := null;
      end if;
    exception
      when others =>
        owned.mutex.unlock;
        raise;
    end;
    owned.mutex.unlock;

    if not final_release then
      return;
    end if;

    begin
      if release_proc /= null and then view.handle /= System.NULL_ADDRESS then
        release_proc (view.handle);
      end if;
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (native_error, error);
        native_failed := True;
    end;

    begin
      if provider_owner = null then
        provider_failed := True;
      else
        provider_status := provider_owner.release;
        provider_failed := provider_status /= Clair.Status.OK;
      end if;
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (provider_error, error);
        provider_failed := True;
        provider_raised := True;
    end;

    free_image_control (owned);

    if native_failed and then provider_failed then
      raise Program_Error with
        "Guiyom.Render_Resources: native and provider image cleanup failed; " &
        "native error: " & Ada.Exceptions.exception_information (native_error);
    elsif native_failed then
      Ada.Exceptions.reraise_occurrence (native_error);
    elsif provider_failed then
      if provider_raised then
        Ada.Exceptions.reraise_occurrence (provider_error);
      end if;

      raise Program_Error with
        "Guiyom.Render_Resources: image provider release failed";
    end if;
  end release_image_control;

  procedure adopt_image_reference
    (reference       : in out Image_Reference;
     handle          : System.Address;
     provider        : not null Guiyom.Graphics_Provider.Provider_Access;
     resource_family : Guiyom.Provider_Identity.Resource_Family_Id;
     kind            : Image_Kind;
     color_mode      : Image_Color_Mode := Original_Colors;
     release_proc    : not null Image_Release_Procedure)
  is
    control     : Image_Control_Access := null;
    status      : Clair.Status.Code;
    provider_id : Guiyom.Provider_Identity.Provider_Id;
  begin
    require_empty (reference);

    if handle = System.NULL_ADDRESS then
      return;
    end if;

    provider_id := provider.get_identity;
    if Guiyom.Provider_Identity.is_null (provider_id) or else
       Guiyom.Provider_Identity.is_null (resource_family)
    then
      raise Program_Error with
        "Guiyom.Render_Resources: image metadata is incomplete";
    end if;

    control := new Image_Control_Block'
      (mutex           => <>,
       state           => Live,
       view            =>
         (handle          => handle,
          provider        => provider_id,
          resource_family => resource_family,
          kind            => kind,
          color_mode      => color_mode),
       provider_owner  => provider,
       release_proc    => release_proc,
       reference_count => 1);

    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Render_Resources: image provider acquire failed";
    end if;

    reference.control := control;
    control           := null;
  exception
    when others =>
      if control /= null then
        free_image_control (control);
      end if;
      raise;
  end adopt_image_reference;

  procedure acquire
    (source : Image_Reference;
     target : in out Image_Reference) is
  begin
    require_empty (target);
    retain_image_control (source.control);
    target.control := source.control;
  end acquire;

  function is_null (reference : Image_Reference) return Boolean is
  begin
    return reference.control = null;
  end is_null;

  procedure clear (reference : in out Image_Reference)
  is
    control : constant Image_Control_Access := reference.control;
  begin
    reference.control := null;
    release_image_control (control);
  end clear;

  procedure swap
    (left  : in out Image_Reference;
     right : in out Image_Reference)
  is
    temporary : constant Image_Control_Access := left.control;
  begin
    left.control  := right.control;
    right.control := temporary;
  end swap;

  function snapshot (reference : Image_Reference) return Image_Resource_View is
  begin
    if reference.control = null then
      return (others => <>);
    end if;

    return reference.control.view;
  end snapshot;

  function length (references : Image_Reference_List) return Natural is
  begin
    if references.controls.length >
       Ada.Containers.Count_Type(Natural'last)
    then
      raise Program_Error with
        "Guiyom.Render_Resources: image list length overflow";
    end if;

    return Natural(references.controls.length);
  end length;

  procedure append_move
    (references : in out Image_Reference_List;
     reference  : in out Image_Reference) is
  begin
    if reference.control = null then
      return;
    end if;

    if references.controls.length >=
       Ada.Containers.Count_Type(Natural'last)
    then
      raise Storage_Error with
        "Guiyom.Render_Resources: image list index space exhausted";
    end if;

    references.controls.append (reference.control);
    reference.control := null;
  end append_move;

  procedure clear (references : in out Image_Reference_List)
  is
    cleanup_failed : Boolean := False;
    first_error    : Ada.Exceptions.Exception_Occurrence;
  begin
    while not references.controls.is_empty loop
      declare
        control : constant Image_Control_Access :=
          references.controls.last_element;
      begin
        references.controls.delete_last;

        begin
          release_image_control (control);
        exception
          when error : others =>
            if not cleanup_failed then
              Ada.Exceptions.save_occurrence (first_error, error);
              cleanup_failed := True;
            end if;
        end;
      end;
    end loop;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_error);
    end if;
  end clear;

  procedure swap
    (left  : in out Image_Reference_List;
     right : in out Image_Reference_List)
  is
    temporary : Image_Control_Vectors.Vector;
  begin
    Image_Control_Vectors.move (target => temporary, source => left.controls);
    Image_Control_Vectors.move
      (target => left.controls, source => right.controls);
    Image_Control_Vectors.move (target => right.controls, source => temporary);
  end swap;

  function snapshot
    (references : Image_Reference_List;
     index      : Positive) return Image_Resource_View
  is
    control : Image_Control_Access;
  begin
    if index > length (references) then
      raise Constraint_Error with
        "Guiyom.Render_Resources: image list index out of range";
    end if;

    control := references.controls (index);
    if control = null then
      return (others => <>);
    end if;

    return control.view;
  end snapshot;

  procedure retain_control (control : Paragraph_Control_Access) is
  begin
    if control = null then
      return;
    end if;

    control.mutex.lock;
    begin
      if control.state /= Live or else control.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Render_Resources: retain of dead paragraph reference";
      end if;

      if control.reference_count = Natural'last then
        raise Program_Error with
          "Guiyom.Render_Resources: paragraph reference count overflow";
      end if;

      control.reference_count := control.reference_count + 1;
    exception
      when others =>
        control.mutex.unlock;
        raise;
    end;
    control.mutex.unlock;
  end retain_control;

  procedure release_control (control : Paragraph_Control_Access)
  is
    owned           : Paragraph_Control_Access := control;
    final_release   : Boolean := False;
    view            : Paragraph_Resource_View;
    provider_owner  : Guiyom.Text_Layout_Provider.Provider_Access := null;
    release_proc    : Paragraph_Release_Procedure := null;
    provider_status : Clair.Status.Code := Clair.Status.OK;
    native_failed   : Boolean := False;
    provider_failed : Boolean := False;
    provider_raised : Boolean := False;
    native_error    : Ada.Exceptions.Exception_Occurrence;
    provider_error  : Ada.Exceptions.Exception_Occurrence;
  begin
    if owned = null then
      return;
    end if;

    owned.mutex.lock;
    begin
      if owned.state /= Live or else owned.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Render_Resources: duplicate paragraph release";
      end if;

      owned.reference_count := owned.reference_count - 1;
      if owned.reference_count = 0 then
        final_release        := True;
        owned.state          := Finalizing;
        view                 := owned.view;
        provider_owner       := owned.provider_owner;
        release_proc         := owned.release_proc;
        owned.view           := (others => <>);
        owned.provider_owner := null;
        owned.release_proc   := null;
      end if;
    exception
      when others =>
        owned.mutex.unlock;
        raise;
    end;
    owned.mutex.unlock;

    if not final_release then
      return;
    end if;

    begin
      if release_proc /= null and then view.handle /= System.NULL_ADDRESS then
        release_proc (view.handle);
      end if;
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (native_error, error);
        native_failed := True;
    end;

    begin
      if provider_owner = null then
        provider_failed := True;
      else
        provider_status := provider_owner.release;
        provider_failed := provider_status /= Clair.Status.OK;
      end if;
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (provider_error, error);
        provider_failed := True;
        provider_raised := True;
    end;

    free_control (owned);

    if native_failed and then provider_failed then
      raise Program_Error with
        "Guiyom.Render_Resources: native and provider paragraph cleanup " &
        "failed; native error: " &
        Ada.Exceptions.exception_information (native_error);
    elsif native_failed then
      Ada.Exceptions.reraise_occurrence (native_error);
    elsif provider_failed then
      if provider_raised then
        Ada.Exceptions.reraise_occurrence (provider_error);
      end if;

      raise Program_Error with
        "Guiyom.Render_Resources: paragraph provider release failed";
    end if;
  end release_control;

  procedure create_paragraph
    (reference    : in out Paragraph_Reference;
     handle       : System.Address;
     provider     : not null Guiyom.Text_Layout_Provider.Provider_Access;
     release_proc : not null Paragraph_Release_Procedure)
  is
    control         : Paragraph_Control_Access := null;
    status          : Clair.Status.Code;
    provider_id     : Guiyom.Provider_Identity.Provider_Id;
    resource_family : Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    require_empty (reference);

    if handle = System.NULL_ADDRESS then
      return;
    end if;

    if provider.get_text_resource_kind /=
       Guiyom.Text_Layout_Provider.Native_Text_Resource
    then
      raise Program_Error with
        "Guiyom.Render_Resources: provider has no native text resource";
    end if;

    provider_id     := provider.get_identity;
    resource_family := provider.get_text_resource_family;

    if Guiyom.Provider_Identity.is_null (provider_id) then
      raise Program_Error with
        "Guiyom.Render_Resources: null paragraph provider identity";
    end if;

    if Guiyom.Provider_Identity.is_null (resource_family) then
      raise Program_Error with
        "Guiyom.Render_Resources: null paragraph resource family";
    end if;

    control := new Paragraph_Control_Block'
      (mutex           => <>,
       execution_mutex => <>,
       state           => Live,
       view            =>
         (handle          => handle,
          provider        => provider_id,
          resource_family => resource_family),
       provider_owner  => provider,
       release_proc    => release_proc,
       reference_count => 1);

    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with
        "Guiyom.Render_Resources: paragraph provider acquire failed";
    end if;

    reference.control := control;
    control           := null;
  exception
    when others =>
      if control /= null then
        free_control (control);
      end if;
      raise;
  end create_paragraph;

  procedure acquire
    (source : Paragraph_Reference;
     target : in out Paragraph_Reference) is
  begin
    require_empty (target);
    retain_control (source.control);
    target.control := source.control;
  end acquire;

  function is_null (reference : Paragraph_Reference) return Boolean is
  begin
    return reference.control = null;
  end is_null;

  procedure clear (reference : in out Paragraph_Reference)
  is
    control : constant Paragraph_Control_Access := reference.control;
  begin
    -- Detach the caller token before cleanup can report an exception.  An
    -- access-type in out formal may use copy-in/copy-out, and exceptional
    -- return does not perform copy-back.
    reference.control := null;
    release_control (control);
  end clear;

  procedure swap
    (left  : in out Paragraph_Reference;
     right : in out Paragraph_Reference)
  is
    temporary : constant Paragraph_Control_Access := left.control;
  begin
    left.control  := right.control;
    right.control := temporary;
  end swap;

  procedure begin_execution
    (reference : Paragraph_Reference;
     guard     : in out Paragraph_Execution_Guard) is
  begin
    if guard.control /= null or else reference.control = null then
      raise Program_Error with
        "Guiyom.Render_Resources: invalid paragraph execution guard";
    end if;
    reference.control.execution_mutex.lock;
    guard.control := reference.control;
  end begin_execution;

  procedure begin_execution
    (references : Paragraph_Reference_List;
     index      : Positive;
     guard      : in out Paragraph_Execution_Guard)
  is
    control : Paragraph_Control_Access;
  begin
    if guard.control /= null or else index > length (references) then
      raise Program_Error with
        "Guiyom.Render_Resources: invalid paragraph execution guard";
    end if;
    control := references.controls (index);
    if control = null then
      raise Program_Error with
        "Guiyom.Render_Resources: empty paragraph execution source";
    end if;
    control.execution_mutex.lock;
    guard.control := control;
  end begin_execution;

  procedure end_execution (guard : in out Paragraph_Execution_Guard) is
  begin
    if guard.control = null then
      raise Program_Error with
        "Guiyom.Render_Resources: paragraph execution guard is not held";
    end if;
    -- Guiyom.Mutex.unlock is a nonallocating protected Boolean assignment.
    -- The captured source remains live; no ownership lock or callback occurs.
    guard.control.execution_mutex.unlock;
    guard.control := null;
  end end_execution;

  function snapshot (reference : Paragraph_Reference)
  return Paragraph_Resource_View is
  begin
    if reference.control = null then
      return (others => <>);
    end if;

    return reference.control.view;
  end snapshot;

  function length (references : Paragraph_Reference_List) return Natural is
  begin
    if references.controls.length >
       Ada.Containers.Count_Type(Natural'last)
    then
      raise Program_Error with
        "Guiyom.Render_Resources: paragraph list length overflow";
    end if;

    return Natural(references.controls.length);
  end length;

  procedure append_move
    (references : in out Paragraph_Reference_List;
     reference  : in out Paragraph_Reference) is
  begin
    if reference.control = null then
      return;
    end if;

    if references.controls.length >=
       Ada.Containers.Count_Type(Natural'last)
    then
      raise Storage_Error with
        "Guiyom.Render_Resources: paragraph list index space exhausted";
    end if;

    references.controls.append (reference.control);
    reference.control := null;
  end append_move;

  procedure acquire
    (source : Paragraph_Reference_List;
     index  : Positive;
     target : in out Paragraph_Reference)
  is
    control : Paragraph_Control_Access;
  begin
    require_empty (target);
    if index > length (source) then
      raise Constraint_Error with
        "Guiyom.Render_Resources: paragraph list index out of range";
    end if;

    control := source.controls (index);
    retain_control (control);
    target.control := control;
  end acquire;

  procedure clear (references : in out Paragraph_Reference_List)
  is
    cleanup_failed : Boolean := False;
    first_error    : Ada.Exceptions.Exception_Occurrence;
  begin
    while not references.controls.is_empty loop
      declare
        control : constant Paragraph_Control_Access
                := references.controls.last_element;
      begin
        references.controls.delete_last;

        begin
          release_control (control);
        exception
          when error : others =>
            if not cleanup_failed then
              Ada.Exceptions.save_occurrence (first_error, error);
              cleanup_failed := True;
            end if;
        end;
      end;
    end loop;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_error);
    end if;
  end clear;

  procedure swap
    (left  : in out Paragraph_Reference_List;
     right : in out Paragraph_Reference_List)
  is
    temporary : Paragraph_Control_Vectors.Vector;
  begin
    Paragraph_Control_Vectors.move
      (target => temporary, source => left.controls);
    Paragraph_Control_Vectors.move
      (target => left.controls, source => right.controls);
    Paragraph_Control_Vectors.move
      (target => right.controls, source => temporary);
  end swap;

  function snapshot
    (references : Paragraph_Reference_List;
     index      : Positive)
  return Paragraph_Resource_View
  is
    control : Paragraph_Control_Access;
  begin
    if index > length (references) then
      raise Constraint_Error with
        "Guiyom.Render_Resources: paragraph list index out of range";
    end if;

    control := references.controls (index);
    if control = null then
      return (others => <>);
    end if;

    return control.view;
  end snapshot;

end Guiyom.Render_Resources;
