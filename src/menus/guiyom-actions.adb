-- ============================================================================
-- guiyom-actions.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;

package body Guiyom.Actions is

  procedure free_action is new Ada.Unchecked_Deallocation
    (Action, Action_Access);

  function create
    (name       : String;
     callback   : Action_Callback;
     user_data  : System.Address := System.NULL_ADDRESS;
     destroy_cb : Destroy_Callback := null)
  return Action_Access
  is
    self : constant Action_Access := new Action;
  begin
    self.name       := Ada.Strings.Unbounded.to_unbounded_string (name);
    self.callback   := callback;
    self.user_data  := user_data;
    self.destroy_cb := destroy_cb;
    self.enabled    := True;
    return self;
  end create;

  procedure retain (self : in out Action) is
  begin
    self.mutex.lock;
    begin
      if self.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Actions: cannot retain a released Action";
      elsif self.reference_count = Natural'last then
        raise Storage_Error with
          "Guiyom.Actions: reference count exhausted";
      end if;

      self.reference_count := self.reference_count + 1;
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
  end retain;

  procedure release (self : in out Action_Access)
  is
    owned      : Action_Access := self;
    destroy_cb : Destroy_Callback := null;
    user_data  : System.Address := System.NULL_ADDRESS;
    final      : Boolean := False;
  begin
    -- Detach the caller-visible ownership token before any external callback.
    -- A destroy callback failure must not make this exact reference releasable
    -- a second time.
    self := null;
    if owned = null then
      return;
    end if;

    owned.mutex.lock;
    begin
      if owned.reference_count = 0 then
        raise Program_Error with
          "Guiyom.Actions: Action reference count is already zero";
      end if;

      owned.reference_count := owned.reference_count - 1;
      if owned.reference_count = 0 then
        final               := True;
        destroy_cb          := owned.destroy_cb;
        user_data           := owned.user_data;
        owned.callback      := null;
        owned.destroy_cb    := null;
        owned.user_data     := System.NULL_ADDRESS;
        owned.enabled       := False;
      end if;
    exception
      when others =>
        owned.mutex.unlock;
        raise;
    end;
    owned.mutex.unlock;

    if not final then
      return;
    end if;

    begin
      if destroy_cb /= null then
        destroy_cb (user_data);
      end if;
    exception
      when others =>
        free_action (owned);
        raise;
    end;

    free_action (owned);
  end release;

  procedure execute (self : in out Action)
  is
    callback   : Action_Callback;
    user_data  : System.Address;
    should_run : Boolean;
  begin
    self.mutex.lock;
    should_run := self.enabled;
    callback   := self.callback;
    user_data  := self.user_data;
    self.mutex.unlock;

    if should_run and then callback /= null then
      callback (user_data);
    end if;
  end execute;

  procedure set_enabled
    (self  : in out Action;
     state : Boolean) is
  begin
    self.mutex.lock;
    self.enabled := state;
    self.mutex.unlock;

    -- TODO: Notify bound widgets when observer support is introduced.
  end set_enabled;

  function is_enabled (self : in out Action) return Boolean
  is
    result : Boolean;
  begin
    self.mutex.lock;
    result := self.enabled;
    self.mutex.unlock;
    return result;
  end is_enabled;

  function get_name (self : in out Action) return String
  is
    result : Ada.Strings.Unbounded.Unbounded_String;
  begin
    self.mutex.lock;
    result := self.name;
    self.mutex.unlock;
    return Ada.Strings.Unbounded.to_string (result);
  end get_name;

end Guiyom.Actions;
