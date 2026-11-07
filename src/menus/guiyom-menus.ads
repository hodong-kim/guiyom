-- ============================================================================
-- guiyom-menus.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;

with Guiyom.Actions;

package Guiyom.Menus is

  type Menu_Model is limited private;
  type Menu_Model_Access is access all Menu_Model;

  function create return Menu_Model_Access;
  procedure destroy (self : in out Menu_Model_Access);

  --! Appends an action-backed menu item.
  --!
  --! ownership:
  --!   On success, a non-null `action` transfers exactly one existing strong
  --!   Action reference to the Menu_Model. The caller must not release that same
  --!   reference afterward; retain the Action before this call when shared
  --!   ownership is required. Null represents an inert menu item and transfers no
  --!   Action ownership. Failure transfers no ownership.
  procedure append_item
    (self   : in out Menu_Model;
     label  : String;
     action : Guiyom.Actions.Action_Access);

  --! Appends a submenu to the hierarchical menu model.
  --!
  --! ownership:
  --!   On success exclusive ownership of `submenu` transfers to `self`. A
  --!   submenu may have only one parent and may not be self or an ancestor.
  --!   Failure transfers no ownership. Menu topology mutation must be serialized
  --!   by the caller; item storage itself remains protected by each model mutex.
  procedure append_submenu
    (self    : aliased in out Menu_Model;
     label   : String;
     submenu : Menu_Model_Access);

  --! Appends a visual separator.
  procedure append_separator (self : in out Menu_Model);

  -- Menu item values consumed by view-layer renderers.
  type Item_Kind is (Action_Item, Submenu, Separator);

  type Menu_Item is record
    kind    : Item_Kind := Action_Item;
    label   : Ada.Strings.Unbounded.Unbounded_String;
    action  : Guiyom.Actions.Action_Access := null;
    submenu : Menu_Model_Access := null;
  end record;

  package Item_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Menu_Item);

  --! Returns a thread-safe copy of the current menu items. Action/Submenu access
  --! values in the copy are borrowed only; they remain valid only while the
  --! owning Menu tree remains alive. Use the protected snapshot boundary rather
  --! than this view when independent lifetime is required.
  function get_items (self : in out Menu_Model) return Item_Vectors.Vector;

private

  type Menu_Model is limited record
    items        : Item_Vectors.Vector;
    parent       : Menu_Model_Access := null;
    destroy_next : Menu_Model_Access := null;
    mutex        : Guiyom.Mutex;
  end record;

end Guiyom.Menus;
