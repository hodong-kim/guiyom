-- ============================================================================
-- guiyom-protocol-locking.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Locking is

  procedure begin_acquire_locked (state : in out Lease_State) is
  begin
    if state /= Inactive then
      raise Program_Error with
        "Guiyom.Protocol.Locking: duplicate boundary lease acquire";
    end if;

    state := Acquiring;
  end begin_acquire_locked;

  procedure commit_acquire_locked
    (state           : in out Lease_State;
     target_acquired : Boolean) is
  begin
    if state /= Acquiring or else not target_acquired then
      raise Program_Error with
        "Guiyom.Protocol.Locking: invalid boundary lease acquire commit";
    end if;

    state := Active;
  end commit_acquire_locked;

  procedure abort_acquire_locked (state : in out Lease_State) is
  begin
    if state /= Acquiring then
      raise Program_Error with
        "Guiyom.Protocol.Locking: acquire abort outside transition";
    end if;

    state := Inactive;
  end abort_acquire_locked;

  procedure begin_release_locked (state : in out Lease_State) is
  begin
    if state /= Active then
      raise Program_Error with
        "Guiyom.Protocol.Locking: release without active boundary lease";
    end if;

    state := Releasing;
  end begin_release_locked;

  procedure commit_release_locked
    (state           : in out Lease_State;
     target_released : Boolean) is
  begin
    if state /= Releasing or else not target_released then
      raise Program_Error with
        "Guiyom.Protocol.Locking: invalid boundary lease release commit";
    end if;

    state := Inactive;
  end commit_release_locked;

  procedure abort_release_locked (state : in out Lease_State) is
  begin
    if state /= Releasing then
      raise Program_Error with
        "Guiyom.Protocol.Locking: release abort outside transition";
    end if;

    state := Active;
  end abort_release_locked;

  procedure begin_boundary_initialization_locked (already_initialized : Boolean)
  is
  begin
    if already_initialized then
      raise Program_Error with
        "Guiyom.Protocol.Locking: duplicate boundary initialization";
    end if;
  end begin_boundary_initialization_locked;

  procedure commit_boundary_initialization_locked (is_boundary : Boolean) is
  begin
    if not is_boundary then
      raise Program_Error with
        "Guiyom.Protocol.Locking: boundary initialization did not commit";
    end if;
  end commit_boundary_initialization_locked;

end Guiyom.Protocol.Locking;
