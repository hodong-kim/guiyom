-- ============================================================================
-- guiyom-menus-snapshots.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Containers.Hashed_Sets;
with Ada.Exceptions;
with System;
with System.Storage_Elements;

package body Guiyom.Menus.Snapshots is

  use type Ada.Containers.Count_Type;
  use type Guiyom.Actions.Action_Access;
  use type System.Address;
  use type System.Storage_Elements.Integer_Address;

  type Pending_Menu is record
    model           : Menu_Model_Access := null;
    identity        : System.Address := System.NULL_ADDRESS;
    expected_parent : Menu_Model_Access := null;
    parent_position : Natural := 0;
    depth           : Natural := 0;
    check_parent    : Boolean := False;
  end record;

  package Pending_Menu_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Pending_Menu);

  type Pending_Copy is record
    source_parent_position : Natural := 0;
    target_parent_position : Natural := 0;
  end record;

  package Pending_Copy_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Pending_Copy);

  function hash_address (value : System.Address)
  return Ada.Containers.Hash_Type is
  begin
    return Ada.Containers.Hash_Type
      (System.Storage_Elements.to_integer (value) mod
       System.Storage_Elements.Integer_Address
         (Ada.Containers.Hash_Type'last));
  end hash_address;

  package Address_Sets is new Ada.Containers.Hashed_Sets
    (Element_Type        => System.Address,
     Hash                => hash_address,
     Equivalent_Elements => "=");

  function checked_item (self : Snapshot; index : Positive)
  return Snapshot_Item is
  begin
    if Ada.Containers.Count_Type(index) > self.items.length then
      raise Constraint_Error with "Guiyom.Menus.Snapshots: index out of range";
    end if;
    return self.items.element (index);
  end checked_item;

  function checked_child_range
    (self            : Snapshot;
     parent_position : Natural) return Child_Range
  is
    vector_index : Positive;
  begin
    if parent_position > Natural(self.items.length) then
      raise Constraint_Error with
        "Guiyom.Menus.Snapshots: parent position out of range";
    end if;

    if parent_position /= 0 and then
       checked_item (self, Positive(parent_position)).kind /= Submenu
    then
      raise Program_Error with
        "Guiyom.Menus.Snapshots: parent position is not a Submenu";
    end if;

    if self.child_ranges.is_empty then
      if parent_position = 0 and then self.items.is_empty then
        return (first_position => 0, count => 0);
      end if;
      raise Program_Error with
        "Guiyom.Menus.Snapshots: child topology index is missing";
    end if;

    vector_index := Positive(parent_position + 1);
    if Ada.Containers.Count_Type(vector_index) > self.child_ranges.length then
      raise Program_Error with
        "Guiyom.Menus.Snapshots: child topology index is inconsistent";
    end if;
    return self.child_ranges.element (vector_index);
  end checked_child_range;

  procedure clear (self : in out Snapshot)
  is
    owned_items   : Snapshot_Item_Vectors.Vector;
    owned_ranges  : Child_Range_Vectors.Vector;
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
    -- Publish empty ownership/topology before any final Action release can
    -- invoke external destruction code reentrantly.
    Snapshot_Item_Vectors.move (owned_items, self.items);
    Child_Range_Vectors.move (owned_ranges, self.child_ranges);

    if not owned_items.is_empty then
      for item of owned_items loop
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
    owned_ranges.clear;
    if failure_seen then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end clear;

  procedure copy_subtree
    (target          : in out Snapshot;
     source          : Snapshot;
     parent_position : Natural)
  is
    pending : Pending_Copy_Vectors.Vector;
    cursor  : Natural := 1;
    initial_range : constant Child_Range :=
      checked_child_range (source, parent_position);
  begin
    if not target.items.is_empty or else not target.child_ranges.is_empty then
      raise Program_Error with
        "Guiyom.Menus.Snapshots: copy target must be empty";
    end if;

    if initial_range.count = 0 then
      return;
    end if;

    begin
      target.child_ranges.append
        (Child_Range'(first_position => 0, count => 0));
      pending.append
        (Pending_Copy'
           (source_parent_position => parent_position,
            target_parent_position => 0));

      while Ada.Containers.Count_Type(cursor) <= pending.length loop
        declare
          current : constant Pending_Copy :=
            pending.element (Positive(cursor));
          source_range : constant Child_Range :=
            checked_child_range (source, current.source_parent_position);
          target_range_index : constant Positive :=
            Positive(current.target_parent_position + 1);
          first_position : Natural := 0;
        begin
          cursor := cursor + 1;

          if source_range.count /= 0 then
            first_position := Natural(target.items.length) + 1;
          end if;
          target.child_ranges.replace_element
            (target_range_index,
             (first_position => first_position,
              count          => source_range.count));

          for child_ordinal in 1 .. source_range.count loop
            declare
              source_position : constant Positive :=
                Positive(source_range.first_position + child_ordinal - 1);
              source_item : constant Snapshot_Item :=
                checked_item (source, source_position);
              target_position : constant Positive :=
                Positive(Natural(target.items.length) + 1);
              item : Snapshot_Item :=
                (kind            => source_item.kind,
                 parent_position => current.target_parent_position,
                 label           => source_item.label,
                 action          => null,
                 enabled         => source_item.enabled);
              action_hold : Guiyom.Actions.Action_Access := null;
            begin
              begin
                if source_item.action /= null then
                  action_hold := source_item.action;
                  Guiyom.Actions.retain (action_hold.all);
                  item.action := action_hold;
                end if;

                target.items.append (item);
                target.child_ranges.append
                  (Child_Range'(first_position => 0, count => 0));
                action_hold := null;

                if source_item.kind = Submenu then
                  pending.append
                    (Pending_Copy'
                       (source_parent_position => Natural(source_position),
                        target_parent_position => Natural(target_position)));
                end if;
              exception
                when others =>
                  if action_hold /= null then
                    Guiyom.Actions.release (action_hold);
                  end if;
                  raise;
              end;
            end;
          end loop;
        end;
      end loop;
    exception
      when others =>
        begin
          clear (target);
        exception
          when others =>
            null;
        end;
        raise;
    end;
  end copy_subtree;

  procedure copy
    (target : in out Snapshot;
     source : Snapshot) is
  begin
    copy_subtree (target, source, 0);
  end copy;

  procedure exchange
    (left  : in out Snapshot;
     right : in out Snapshot)
  is
    temporary_items  : Snapshot_Item_Vectors.Vector;
    temporary_ranges : Child_Range_Vectors.Vector;
  begin
    Snapshot_Item_Vectors.move (temporary_items, left.items);
    Snapshot_Item_Vectors.move (left.items, right.items);
    Snapshot_Item_Vectors.move (right.items, temporary_items);

    Child_Range_Vectors.move (temporary_ranges, left.child_ranges);
    Child_Range_Vectors.move (left.child_ranges, right.child_ranges);
    Child_Range_Vectors.move (right.child_ranges, temporary_ranges);
  end exchange;

  procedure capture
    (self  : in out Snapshot;
     model : not null Menu_Model_Access)
  is
    pending : Pending_Menu_Vectors.Vector;
    seen    : Address_Sets.Set;
    cursor  : Natural := 1;
  begin
    if not self.items.is_empty or else not self.child_ranges.is_empty then
      raise Program_Error with
        "Guiyom.Menus.Snapshots: capture target must be empty";
    end if;

    begin
      -- Index 1 is the root Menu range. One additional empty range is appended
      -- for every captured item so a Submenu position can be populated later.
      self.child_ranges.append (Child_Range'(first_position => 0, count => 0));

      pending.append
        (Pending_Menu'
           (model           => model,
            identity        => model.all'address,
            expected_parent => null,
            parent_position => 0,
            depth           => 0,
            check_parent    => False));

      while Ada.Containers.Count_Type(cursor) <= pending.length loop
        declare
          current : constant Pending_Menu := pending.element (Positive(cursor));
        begin
          if cursor = Natural'last then
            raise Constraint_Error with
              "Guiyom.Menus.Snapshots: traversal position exhausted";
          end if;
          cursor := cursor + 1;

          if current.model = null or else
             current.identity = System.NULL_ADDRESS
          then
            raise Program_Error with
              "Guiyom.Menus.Snapshots: invalid Menu ownership entry";
          elsif seen.contains (current.identity) then
            raise Program_Error with
              "Guiyom.Menus.Snapshots: duplicate or cyclic Menu topology";
          end if;
          seen.insert (current.identity);

          current.model.mutex.lock;
          begin
            if current.check_parent and then
               current.model.parent /= current.expected_parent
            then
              raise Program_Error with
                "Guiyom.Menus.Snapshots: submenu ownership changed during capture";
            end if;

            if current.depth > MAX_NESTING_DEPTH then
              raise Constraint_Error with
                "Guiyom.Menus.Snapshots: nesting depth exceeds admission bound";
            end if;

            declare
              direct_count : constant Ada.Containers.Count_Type :=
                current.model.items.length;
              range_index : constant Positive :=
                Positive(current.parent_position + 1);
              first_position : Natural := 0;
            begin
              if direct_count >
                   Ada.Containers.Count_Type(MAX_DIRECT_CHILDREN)
              then
                raise Constraint_Error with
                  "Guiyom.Menus.Snapshots: direct-child count exceeds admission bound";
              end if;

              if self.items.length + direct_count >
                   Ada.Containers.Count_Type(MAX_ITEMS)
              then
                raise Constraint_Error with
                  "Guiyom.Menus.Snapshots: item count exceeds admission bound";
              end if;

              if direct_count /= 0 then
                first_position := Natural(self.items.length) + 1;
              end if;

              if Ada.Containers.Count_Type(range_index) >
                   self.child_ranges.length
              then
                raise Program_Error with
                  "Guiyom.Menus.Snapshots: child topology index is inconsistent";
              end if;

              self.child_ranges.replace_element
                (range_index,
                 (first_position => first_position,
                  count          => Natural(direct_count)));

              if not current.model.items.is_empty then
                for source of current.model.items loop
                  if Ada.Strings.Unbounded.length (source.label) >
                       MAX_LABEL_BYTES
                  then
                    raise Constraint_Error with
                      "Guiyom.Menus.Snapshots: label exceeds byte admission bound";
                  end if;

                  declare
                    position : constant Positive :=
                      Positive(Natural(self.items.length) + 1);
                    captured_item : Snapshot_Item :=
                      (kind            => source.kind,
                       parent_position => current.parent_position,
                       label           => source.label,
                       action          => null,
                       enabled         => False);
                    action_hold : Guiyom.Actions.Action_Access := null;
                  begin
                    begin
                      if source.kind = Action_Item and then source.action /= null then
                        action_hold := source.action;
                        Guiyom.Actions.retain (action_hold.all);
                        captured_item.action  := action_hold;
                        captured_item.enabled :=
                          Guiyom.Actions.is_enabled (action_hold.all);
                      end if;

                      self.items.append (captured_item);
                      self.child_ranges.append
                        (Child_Range'(first_position => 0, count => 0));
                      action_hold := null;

                      if source.kind = Submenu then
                        if source.submenu = null then
                          raise Program_Error with
                            "Guiyom.Menus.Snapshots: null submenu in owned tree";
                        elsif current.depth >= MAX_NESTING_DEPTH then
                          raise Constraint_Error with
                            "Guiyom.Menus.Snapshots: nesting depth exceeds admission bound";
                        end if;

                        pending.append
                          (Pending_Menu'
                             (model           => source.submenu,
                              identity        => source.submenu.all'address,
                              expected_parent => current.model,
                              parent_position => position,
                              depth           => current.depth + 1,
                              check_parent    => True));
                      end if;
                    exception
                      when others =>
                        if action_hold /= null then
                          Guiyom.Actions.release (action_hold);
                        end if;
                        raise;
                    end;
                  end;
                end loop;
              end if;
            end;
          exception
            when others =>
              current.model.mutex.unlock;
              raise;
          end;
          current.model.mutex.unlock;
        end;
      end loop;
    exception
      when others =>
        begin
          clear (self);
        exception
          when others =>
            null;
        end;
        raise;
    end;
  end capture;

  function is_empty (self : Snapshot) return Boolean is
  begin
    return self.items.is_empty;
  end is_empty;

  function length (self : Snapshot) return Natural is
  begin
    if self.items.length > Ada.Containers.Count_Type(Natural'last) then
      raise Constraint_Error with
        "Guiyom.Menus.Snapshots: item count exceeds Natural range";
    end if;
    return Natural(self.items.length);
  end length;

  function kind_at
    (self  : Snapshot;
     index : Positive) return Item_Kind is
  begin
    return checked_item (self, index).kind;
  end kind_at;

  function parent_position_at
    (self  : Snapshot;
     index : Positive) return Natural is
  begin
    return checked_item (self, index).parent_position;
  end parent_position_at;

  function direct_child_count
    (self            : Snapshot;
     parent_position : Natural) return Natural is
  begin
    return checked_child_range (self, parent_position).count;
  end direct_child_count;

  function direct_child_position_at
    (self            : Snapshot;
     parent_position : Natural;
     child_ordinal   : Positive) return Positive
  is
    range_info : constant Child_Range :=
      checked_child_range (self, parent_position);
  begin
    if child_ordinal > range_info.count then
      raise Constraint_Error with
        "Guiyom.Menus.Snapshots: direct-child ordinal out of range";
    elsif range_info.first_position = 0 then
      raise Program_Error with
        "Guiyom.Menus.Snapshots: nonempty child range has no first position";
    end if;

    return Positive(range_info.first_position + child_ordinal - 1);
  end direct_child_position_at;

  function label_at
    (self  : Snapshot;
     index : Positive) return String is
  begin
    return Ada.Strings.Unbounded.to_string (checked_item (self, index).label);
  end label_at;

  function enabled_at
    (self  : Snapshot;
     index : Positive) return Boolean is
  begin
    return checked_item (self, index).enabled;
  end enabled_at;

  procedure retain_action_at
    (self   : Snapshot;
     index  : Positive;
     action : out Guiyom.Actions.Action_Access)
  is
    item : constant Snapshot_Item := checked_item (self, index);
  begin
    action := null;
    if item.kind /= Action_Item or else item.action = null then
      return;
    end if;

    Guiyom.Actions.retain (item.action.all);
    action := item.action;
  end retain_action_at;

end Guiyom.Menus.Snapshots;
