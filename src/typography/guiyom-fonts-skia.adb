-- ============================================================================
-- guiyom-fonts-skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Guiyom.Provider_Identity.Skia;

package body Guiyom.Fonts.Skia is

  use type Clair.Status.Code;
  use type Standard.Skia.FontMgr.Handle;

  manager_mutex  : Guiyom.Mutex;
  manager_shares : Natural := 0;
  global_manager : Standard.Skia.FontMgr.Handle :=
    Standard.Skia.FontMgr.NULL_HANDLE;

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  function create_font_manager return Standard.Skia.FontMgr.Handle is separate;

  procedure clear_manager_locked (failed : out Boolean) is
  begin
    failed := False;
    if global_manager /= Standard.Skia.FontMgr.NULL_HANDLE then
      begin
        Standard.Skia.FontMgr.unref (global_manager);
        global_manager := Standard.Skia.FontMgr.NULL_HANDLE;
      exception
        when others =>
          failed := True;
      end;
    end if;
  end clear_manager_locked;

  function initialize_manager_locked return Clair.Status.Code
  is
    cleanup_failed : Boolean;
  begin
    global_manager := create_font_manager;
    return (if global_manager = Standard.Skia.FontMgr.NULL_HANDLE
            then Clair.Status.INTERNAL_ERROR else Clair.Status.OK);
  exception
    when Storage_Error =>
      clear_manager_locked (cleanup_failed);
      return (if cleanup_failed then Clair.Status.INTERNAL_ERROR
              else Clair.Status.OUT_OF_MEMORY);
    when others =>
      clear_manager_locked (cleanup_failed);
      return Clair.Status.INTERNAL_ERROR;
  end initialize_manager_locked;

  function acquire_manager_share return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    manager_mutex.lock;
    begin
      if manager_shares = Natural'Last then
        status := Clair.Status.RANGE_ERROR;
      elsif manager_shares > 0 then
        manager_shares := manager_shares + 1;
        status := Clair.Status.OK;
      else
        status := initialize_manager_locked;
        if status = Clair.Status.OK then
          manager_shares := 1;
        end if;
      end if;
    exception
      when others =>
        manager_mutex.unlock;
        raise;
    end;
    manager_mutex.unlock;
    return status;
  end acquire_manager_share;

  function release_manager_share return Clair.Status.Code
  is
    failed : Boolean := False;
    status : Clair.Status.Code := Clair.Status.OK;
  begin
    manager_mutex.lock;
    begin
      if manager_shares = 0 then
        status := Clair.Status.CONTRACT_VIOLATION;
      elsif manager_shares > 1 then
        manager_shares := manager_shares - 1;
      else
        clear_manager_locked (failed);
        if failed then
          status := Clair.Status.INTERNAL_ERROR;
        else
          manager_shares := 0;
        end if;
      end if;
    exception
      when others =>
        manager_mutex.unlock;
        raise;
    end;
    manager_mutex.unlock;
    return status;
  end release_manager_share;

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
  return Guiyom.Font_Provider.Provider_Access is
  begin
    return Guiyom.Font_Provider.Provider_Access(owner.provider);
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
    return Guiyom.Provider_Identity.Skia.FONT_PROVIDER_ID;
  end get_identity;

  overriding function get_font_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.FONT_RESOURCE_FAMILY_ID;
  end get_font_resource_family;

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

    status := acquire_manager_share;
    self.lifecycle_state.complete_acquire (status = Clair.Status.OK);
    return status;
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

    status := release_manager_share;
    self.lifecycle_state.complete_release (status = Clair.Status.OK);
    return status;
  end release;


  function acquire_font_manager return Standard.Skia.FontMgr.Handle
  is
    result : Standard.Skia.FontMgr.Handle;
  begin
    manager_mutex.lock;
    result := (if manager_shares = 0 then Standard.Skia.FontMgr.NULL_HANDLE
               else global_manager);
    Standard.Skia.FontMgr.ref (result);
    manager_mutex.unlock;
    return result;
  end acquire_font_manager;

  function get_font_manager return Standard.Skia.FontMgr.Handle is
  begin
    return global_manager;
  end get_font_manager;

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

  function diagnostic_manager_share_count return Natural
  is
    result : Natural;
  begin
    manager_mutex.lock;
    result := manager_shares;
    manager_mutex.unlock;
    return result;
  end diagnostic_manager_share_count;

  procedure reset_diagnostics_for_test (owner : in out Provider_Owner) is
  begin
    if owner.provider = null then
      raise Program_Error with "Skia Font Provider Owner is not initialized";
    end if;
    owner.provider.lifecycle_state.reset_diagnostics;
  end reset_diagnostics_for_test;

end Guiyom.Fonts.Skia;
