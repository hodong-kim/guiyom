-- ============================================================================
-- guiyom-menus.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;

package body Guiyom.Menus is

  use type Guiyom.Actions.Action_Access;

  procedure free_model is new Ada.Unchecked_Deallocation
    (Menu_Model, Menu_Model_Access);

  function create return Menu_Model_Access
  is
    self : constant Menu_Model_Access := new Menu_Model;
  begin
    return self;
  end create;

  procedure append_item
    (self   : in out Menu_Model;
     label  : String;
     action : Guiyom.Actions.Action_Access)
  is
    item : constant Menu_Item
         := (kind    => Action_Item,
             label   => Ada.Strings.Unbounded.to_unbounded_string (label),
             action  => action,
             submenu => null);
  begin
    self.mutex.lock;
    begin
      self.items.append (item);
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
  end append_item;

  procedure append_submenu
    (self    : aliased in out Menu_Model;
     label   : String;
     submenu : Menu_Model_Access)
  is
    self_ref : constant Menu_Model_Access :=
      Menu_Model_Access'(self'unchecked_access);
    ancestor : Menu_Model_Access := self_ref;
    parent_reserved : Boolean := False;
    item : constant Menu_Item
         := (kind    => Guiyom.Menus.Submenu,
             label   => Ada.Strings.Unbounded.to_unbounded_string (label),
             action  => null,
             submenu => submenu);
  begin
    if submenu = null then
      raise Program_Error with "Guiyom.Menus: submenu is null";
    end if;

    -- Topology mutation is caller-serialized. The immutable parent chain is
    -- therefore safe to inspect here without holding an unbounded lock chain.
    while ancestor /= null loop
      if ancestor = submenu then
        raise Program_Error with
          "Guiyom.Menus: submenu would create an ownership cycle";
      end if;
      ancestor := ancestor.parent;
    end loop;

    submenu.mutex.lock;
    begin
      if submenu.parent /= null or else submenu.destroy_next /= null then
        raise Program_Error with
          "Guiyom.Menus: submenu already has an owner";
      end if;
      submenu.parent := self_ref;
      parent_reserved := True;
    exception
      when others =>
        submenu.mutex.unlock;
        raise;
    end;
    submenu.mutex.unlock;

    begin
      self.mutex.lock;
      begin
        self.items.append (item);
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;
    exception
      when others =>
        if parent_reserved then
          submenu.mutex.lock;
          submenu.parent := null;
          submenu.mutex.unlock;
        end if;
        raise;
    end;
  end append_submenu;

  procedure append_separator (self : in out Menu_Model)
  is
    item : constant Menu_Item
         := (kind    => Separator,
             label   => Ada.Strings.Unbounded.Null_Unbounded_String,
             action  => null,
             submenu => null);
  begin
    self.mutex.lock;
    begin
      self.items.append (item);
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
  end append_separator;

  function get_items (self : in out Menu_Model) return Item_Vectors.Vector
  is
    result : Item_Vectors.Vector;
  begin
    self.mutex.lock;
    begin
      result := self.items;
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
    return result;
  end get_items;

  procedure destroy (self : in out Menu_Model_Access)
  is
    pending : Menu_Model_Access := self;
    current : Menu_Model_Access := null;
    owned_items : Item_Vectors.Vector;
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failure_seen  : Boolean := False;

    procedure remember_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failure_seen then
        Ada.Exceptions.save_occurrence (first_failure, error);
        failure_seen := True;
      end if;
    end remember_failure;
  begin
    -- Consume the caller-visible root token before any Action destroy callback
    -- can re-enter application code. The tree itself owns every queued submenu.
    self := null;

    while pending /= null loop
      current := pending;
      pending := current.destroy_next;
      current.destroy_next := null;

      current.mutex.lock;
      begin
        Item_Vectors.move (owned_items, current.items);
        current.parent := null;
      exception
        when others =>
          current.mutex.unlock;
          raise;
      end;
      current.mutex.unlock;

      if not owned_items.is_empty then
        for item of owned_items loop
          if item.submenu /= null then
            item.submenu.parent := null;
            item.submenu.destroy_next := pending;
            pending := item.submenu;
          end if;

          if item.action /= null then
            declare
              action : Guiyom.Actions.Action_Access := item.action;
            begin
              begin
                Guiyom.Actions.release (action);
              exception
                when error : others =>
                  remember_failure (error);
              end;
            end;
          end if;
        end loop;
      end if;

      owned_items.clear;
      free_model (current);
    end loop;

    if failure_seen then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end destroy;

end Guiyom.Menus;
