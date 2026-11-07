with Guiyom.Widget.Window;
with Guiyom.Menus;
with Interfaces;
with System;
package Guiyom.Widget.Menu_View.Wire_Tester is
  type Scroll_Row_Observation is record
    current : Boolean := False;
    row_position : Natural := 0;
    kind : Guiyom.Menus.Item_Kind := Guiyom.Menus.Separator;
    enabled, pressed, hovered, focused : Boolean := False;
    row_bounds, label_bounds, viewport_bounds, visible_row, visible_label :
      Guiyom.Rect := (others => 0);
    horizontal_offset, vertical_offset,
      horizontal_maximum, vertical_maximum : Guiyom.Coord := 0;
    layout_revision : Interfaces.Unsigned_64 := 0;
    action_identity : System.Address := System.Null_Address;
    paint_pending : Boolean := False;
  end record;

  -- Sole application producer/native consumer paused throughout the query.
  -- Identity is copied from the actual owned Snapshot Action, never the input
  -- ordinal; caller keeps independent Action holds and compares addresses only.
  -- Snapshot retain may allocate. Temporary scope/Action holds settle off LCBS.
  -- A stale/nonvisible layout returns current=False; topology errors raise.
  -- Any exception is fail-stop for the isolated native fixture. In particular,
  -- uncertain acquisition/release retains obligations, never cleanup/retry.
  function observe_scroll_row
    (window : Guiyom.Widget.Window.Handle;
     row_position : Positive) return Scroll_Row_Observation;

  type Rectangles is array(1..4) of Guiyom.Rect;
  -- Copies only currently arranged geometry under the real Window/root lease;
  -- no identity escapes and no layout/cache/topology field is installed.
  function first_item_pressed(window:Guiyom.Widget.Window.Handle) return Boolean;
  procedure geometry(window:Guiyom.Widget.Window.Handle;rows,labels:out Rectangles);
  -- Test-only exact physical hold across ordinary published Window.destroy.
  -- This is not destruction of a Constructing owner or an active-compose test.
  procedure destroyed_owner_preflight
    (window:in out Guiyom.Widget.Window.Handle;root:aliased in out Menu_View_Access);
end Guiyom.Widget.Menu_View.Wire_Tester;
