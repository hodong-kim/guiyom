-- ============================================================================
-- guiyom-actions.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Ada.Strings.Unbounded;
with System;

package Guiyom.Actions is

  type Action is limited private;
  type Action_Access is access all Action;

  -- Callback invoked when an action is executed.
  type Action_Callback is access procedure
    (user_data : System.Address);

  type Destroy_Callback is access procedure
    (user_data : System.Address);

  function create
    (name       : String;
     callback   : Action_Callback;
     user_data  : System.Address := System.NULL_ADDRESS;
     destroy_cb : Destroy_Callback := null)
  return Action_Access;

  --! Acquires one strong reference. The caller must already own a valid
  --! reference, or perform this retain while another owner protects the
  --! observed Action pointer from release.
  procedure retain (self : in out Action);

  --! Releases one caller-owned strong reference and clears the access value
  --! before any external destroy callback is invoked.
  procedure release (self : in out Action_Access);

  -- Executes the action. The caller must keep one strong reference for the
  -- duration of this call, including callback execution.
  procedure execute (self : in out Action);

  -- Enables or disables the action.
  procedure set_enabled
    (self  : in out Action;
     state : Boolean);

  function is_enabled (self : in out Action) return Boolean;

  function get_name (self : in out Action) return String;

private

  type Action is limited record
    name       : Ada.Strings.Unbounded.Unbounded_String;
    enabled    : Boolean := True;
    callback   : Action_Callback := null;
    user_data  : System.Address := System.NULL_ADDRESS;
    destroy_cb      : Destroy_Callback := null;
    reference_count : Natural := 1;
    mutex           : Guiyom.Mutex;
  end record;

end Guiyom.Actions;
