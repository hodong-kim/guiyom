with Ada.Tags;
with Guiyom.Actions;
with Guiyom.Menus.Snapshots;
with Guiyom.Protocol.Window_Control;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget.Label;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Widget.Menu_Item_View.Tester;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Window_Impl;
with System.Storage_Elements;
with Guiyom.Widget.Menu_View.Construction;
with Ada.Containers;
with Ada.Exceptions;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Protocol.Widget_Lifecycle;
package body Guiyom.Widget.Menu_View.Wire_Tester is
  use type Ada.Containers.Count_Type;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  function observe_scroll_row
    (window : Guiyom.Widget.Window.Handle;
     row_position : Positive) return Scroll_Row_Observation
  is
    package WI renames Guiyom.Widget.Window_Impl;
    package MI renames Guiyom.Widget.Menu_Item_View;
    package MIT renames Guiyom.Widget.Menu_Item_View.Tester;
    use type Ada.Tags.Tag;
    use type Interfaces.Unsigned_64;
    use type Guiyom.Actions.Action_Access;
    use type Guiyom.Menus.Item_Kind;
    use type Guiyom.Text_Layout_Factory.Factory_Access;
    use type System.Address;
    use type System.Storage_Elements.Integer_Address;
    result : Scroll_Row_Observation;
    owner, scope, row, label, column, area, viewport :
      Guiyom.Widget.Widget_Access := null;
    view : Menu_View_Access := null;
    action : Guiyom.Actions.Action_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    leased, locked, uncertain : Boolean := False;
    control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
    position : Positive;
    activation : MIT.Activation_Observation;
    horizontal, vertical : Guiyom.Widget.Scroll.Snapshot;
    horizontal_context, vertical_context : Guiyom.Widget.Scroll.Context_Access;

    function checked_add (left, right : Guiyom.Coord) return Guiyom.Coord is
    begin
      if (right > 0 and then left > Guiyom.Coord'Last - right) or else
         (right < 0 and then left < Guiyom.Coord'First - right)
      then raise Constraint_Error with "Scroll observation coordinate overflow"; end if;
      return left + right;
    end checked_add;

    function absolute_bounds
      (item : not null Guiyom.Widget.Widget_Access) return Guiyom.Rect
    is
      x : Guiyom.Coord := item.x;
      y : Guiyom.Coord := item.y;
      parent : Guiyom.Widget.Widget_Access := item.parent;
    begin
      -- The qualified flat topology has at most six ancestors. Never follow
      -- an unbounded/cyclic chain in a test observation.
      for depth in 1 .. 8 loop
        if parent = owner then return (x, y, item.width, item.height); end if;
        if parent = null then
          raise Program_Error with "Scroll observation escaped exact Window";
        end if;
        x := checked_add(x, parent.x); y := checked_add(y, parent.y);
        parent := parent.parent;
      end loop;
      raise Program_Error with "Scroll observation exceeded flat ancestry";
    end absolute_bounds;

    function intersection (left, right : Guiyom.Rect) return Guiyom.Rect is
      x, y, far_x, far_y : Guiyom.Coord;
    begin
      if left.width <= 0 or else left.height <= 0 or else
         right.width <= 0 or else right.height <= 0
      then return (others => 0); end if;
      x := Guiyom.Coord'Max(left.x, right.x);
      y := Guiyom.Coord'Max(left.y, right.y);
      far_x := Guiyom.Coord'Min(checked_add(left.x, left.width),
                               checked_add(right.x, right.width));
      far_y := Guiyom.Coord'Min(checked_add(left.y, left.height),
                               checked_add(right.y, right.height));
      if far_x <= x or else far_y <= y then return (others => 0); end if;
      -- Both arguments intersect the finite in-Window viewport before any
      -- caller converts these copied coordinates to unsigned raster ROIs.
      return (x, y, far_x - x, far_y - y);
    end intersection;

    procedure unlock is
    begin
      locked := False; uncertain := True;
      Guiyom.Widget.release(token);
      uncertain := False;
    end unlock;

    procedure settle is
    begin
      if locked then unlock; end if;
      if action /= null then
        declare owned : Guiyom.Actions.Action_Access := action; begin
          action := null; uncertain := True;
          Guiyom.Actions.release(owned);
          uncertain := False;
        end;
      end if;
      if scope /= null then
        declare held : constant Guiyom.Widget.Widget_Access := scope; begin
          scope := null; uncertain := True;
          Guiyom.Widget.release_live(held);
          uncertain := False;
        end;
      end if;
      if leased then
        leased := False; uncertain := True;
        Guiyom.Session.Widget_Bridge.release_window_call(lease);
        uncertain := False;
      end if;
    end settle;

    procedure observe_locked is
      raw : System.Storage_Elements.Integer_Address;
      surface_bounds : constant Guiyom.Rect := (0, 0, owner.width, owner.height);
    begin
      if owner.layout_input_revision = Interfaces.Unsigned_64'Last or else
         scope = null or else scope /= Guiyom.Widget.Widget_Access(view) or else
         not WI.menu_scope_is_current_locked
           (WI.from_widget(owner), lease, Guiyom.Widget.Widget_Access(view),
            scope, control, publication) or else
         WI.test_is_layout_pending(WI.from_widget(owner), lease)
      then return; end if;
      require_content_locked(Object(view.all));
      column := Guiyom.Widget.Widget_Access(view.inner_col);
      area := Guiyom.Widget.Widget_Access(view.scroll_area);
      viewport := area.children.first_element;
      if column.children.length > Ada.Containers.Count_Type
           (Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN) or else
         row_position > Natural(column.children.length) or else
         Natural(column.children.length) /=
           Guiyom.Menus.Snapshots.direct_child_count(view.snapshot, 0)
      then raise Program_Error with "Scroll observation row ordinal/topology mismatch"; end if;
      row := column.children(row_position);
      if row = null or else row.parent /= column or else
         row.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         row.reclaim_requested or else row.is_lock_boundary or else
         row.cached_lock_target /= owner or else
         row.text_layout_factory /= owner.text_layout_factory
      then raise Program_Error with "Scroll observation row provenance changed"; end if;
      position := Guiyom.Menus.Snapshots.direct_child_position_at
        (view.snapshot, 0, row_position);
      result.kind := Guiyom.Menus.Snapshots.kind_at(view.snapshot, position);
      result.row_position := row_position;
      if result.kind = Guiyom.Menus.Action_Item then
        if row.all'Tag /= MI.Object'Tag then
          raise Program_Error with "Scroll observation Action row tag mismatch";
        end if;
        label := MI.Planning.owned_label_locked(MI.Object(row.all));
        if label = null or else label.parent /= row or else
           label.all'Tag /= Guiyom.Widget.Label.Object'Tag or else
           not label.children.is_empty or else label.is_lock_boundary or else
           label.cached_lock_target /= owner or else
           label.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
           label.reclaim_requested or else label.text_layout_factory /= owner.text_layout_factory
        then raise Program_Error with "Scroll observation label provenance changed"; end if;
        activation := MIT.observe_activation_locked(MI.Object(row.all));
        result.enabled := Guiyom.Menus.Snapshots.enabled_at(view.snapshot, position);
        if result.enabled then
          raw := System.Storage_Elements.To_Integer(activation.data);
          if not activation.activation_enabled or else not activation.callback_present or else
             raw = 0 or else raw > System.Storage_Elements.Integer_Address(Positive'Last) or else
             Positive(raw) /= position
          then raise Program_Error with "Scroll observation actual activation/Snapshot mismatch"; end if;
        elsif activation.activation_enabled or else activation.callback_present or else
              activation.data /= System.Null_Address
        then raise Program_Error with "Scroll observation disabled activation binding changed"; end if;
        -- This existing API copies Snapshot_Item (possibly allocating), then
        -- retains its actual Action. A failed retain has uncertain ownership;
        -- the isolated fixture must not continue cleanup/retry in that case.
        uncertain := True;
        Guiyom.Menus.Snapshots.retain_action_at(view.snapshot, position, action);
        uncertain := False;
        if action = null then
          raise Program_Error with "Scroll observation Action entry has no retained Action";
        end if;
        result.action_identity := action.all'Address;
        uncertain := True;
        if Guiyom.Actions.is_enabled(action.all) /= result.enabled then
          uncertain := False;
          raise Program_Error with "Scroll observation immutable Action eligibility changed";
        end if;
        uncertain := False;
        uncertain := True;
        result.pressed := MI.Menu_Item_View_Access(row).is_pressed;
        result.hovered := MI.Menu_Item_View_Access(row).is_hovered;
        uncertain := False;
        result.label_bounds := absolute_bounds(label);
      elsif result.kind = Guiyom.Menus.Separator then
        -- Separator_View is body-local to Menu_View. Its actual Snapshot kind,
        -- non-Menu_Item shell and exact empty child topology are observable;
        -- do not export a production type merely to inspect its tag here.
        if row.all in MI.Object'Class or else not row.children.is_empty then
          raise Program_Error with "Scroll observation separator topology changed";
        end if;
      else
        raise Program_Error with "Scroll observation requires a flat Snapshot";
      end if;
      -- Direct ancestor-private component under the held owner LCBS; this
      -- is not the public locking Guiyom.Widget.is_focused function.
      result.focused := row.is_focused;
      result.row_bounds := absolute_bounds(row);
      result.viewport_bounds := absolute_bounds(viewport);
      if result.viewport_bounds.width <= 0 or else result.viewport_bounds.height <= 0 or else
         intersection(result.viewport_bounds, surface_bounds) /= result.viewport_bounds
      then raise Program_Error with "Scroll observation viewport is not finite in-Window"; end if;
      result.visible_row := intersection(result.row_bounds, result.viewport_bounds);
      result.visible_label := intersection(result.label_bounds, result.viewport_bounds);
      uncertain := True;
      horizontal_context := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_horizontal_scroll_context;
      vertical_context := Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(viewport).
        get_vertical_scroll_context;
      horizontal := Guiyom.Widget.Scroll.get_snapshot(horizontal_context.all);
      vertical := Guiyom.Widget.Scroll.get_snapshot(vertical_context.all);
      uncertain := False;
      result.horizontal_offset := Guiyom.Coord(horizontal.offset);
      result.vertical_offset := Guiyom.Coord(vertical.offset);
      result.horizontal_maximum := Guiyom.Coord(horizontal.content_extent -
        Guiyom.Extent'Min(horizontal.content_extent, horizontal.viewport_extent));
      result.vertical_maximum := Guiyom.Coord(vertical.content_extent -
        Guiyom.Extent'Min(vertical.content_extent, vertical.viewport_extent));
      if column.x /= -result.horizontal_offset or else column.y /= -result.vertical_offset or else
         Guiyom.Extent(viewport.width) /= horizontal.viewport_extent or else
         Guiyom.Extent(viewport.height) /= vertical.viewport_extent
      then raise Program_Error with "Scroll observation projection/Scroll state mismatch"; end if;
      result.layout_revision := owner.layout_input_revision;
      result.paint_pending := WI.test_is_paint_pending(WI.from_widget(owner), lease);
      result.current := True;
    end observe_locked;
  begin
    uncertain := True;
    if not Guiyom.Widget.Window.Presentation.try_acquire_window(window, owner, lease) then
      uncertain := False; return result;
    end if;
    leased := True; uncertain := False;
    uncertain := True; owner.acquire(token); locked := True; uncertain := False;
    if owner.children.length /= 1 or else owner.children.first_element = null or else
       owner.children.first_element.all'Tag /= Object'Tag then
      raise Program_Error with "Scroll observation requires exact Menu_View root";
    end if;
    view := Menu_View_Access(owner.children.first_element);
    if not view.standalone or else view.compact or else view.compact_child or else
       view.overflow /= Scroll_Overflow or else view.parent /= owner or else
       view.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       view.reclaim_requested or else view.is_lock_boundary or else
       view.cached_lock_target /= owner
    then
      raise Program_Error with "Scroll observation requires standalone flat Scroll root";
    end if;
    require_content_locked(Object(view.all));
    unlock;
    -- This existing capture returns a retained scope, not merely a pointer.
    -- Its exceptional return can lose a by-copy out receipt; treat any such
    -- failure as uncertain and retain our Window lease for isolated fail-stop.
    uncertain := True;
    WI.capture_menu_scope(WI.from_widget(owner), lease,
      Guiyom.Widget.Widget_Access(view), scope, control, publication);
    uncertain := False;
    uncertain := True; owner.acquire(token); locked := True; uncertain := False;
    observe_locked;
    settle;
    return result;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if not uncertain then
          begin settle; exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end observe_scroll_row;

  function first_item_pressed(window:Guiyom.Widget.Window.Handle) return Boolean is
    owner,row:Guiyom.Widget.Widget_Access;
    view:Menu_View_Access;
    lease:Guiyom.Session_Internals.Window_Call_Lease;
    token:Guiyom.Widget.Lock_Token;
    leased,locked,uncertain:Boolean:=False;
    pressed:Boolean;
  begin
    if not Guiyom.Widget.Window.Presentation.try_acquire_window(window,owner,lease) then
      raise Program_Error with "Pressed-state query lacks live Window";
    end if;
    leased:=True;owner.acquire(token);locked:=True;
    if owner.children.length/=1 or else owner.children(1).all not in Object'Class then
      raise Program_Error with "Pressed-state root topology";
    end if;
    view:=Menu_View_Access(owner.children(1));require_content_locked(Object(view.all));
    if not view.standalone or else Guiyom.Widget.Object(view.inner_col.all).children.length/=4 then
      raise Program_Error with "Pressed-state requires exact four-row menu";
    end if;
    row:=Guiyom.Widget.Object(view.inner_col.all).children(1);
    if row.lifecycle_state/=Guiyom.Protocol.Widget_Lifecycle.Alive or else
       row.all not in Guiyom.Widget.Menu_Item_View.Object'Class
    then raise Program_Error with "Pressed-state first row is not a live menu item";end if;
    -- Inherited public Button_Base query observes its real pressed state.
    -- The exact structural lease keeps this row reachable; no pointer escapes.
    uncertain:=True;
    pressed:=Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row).is_pressed;
    uncertain:=False;
    locked:=False;uncertain:=True;Guiyom.Widget.release(token);uncertain:=False;
    leased:=False;Guiyom.Session.Widget_Bridge.release_window_call(lease);
    return pressed;
  exception when failure:others=>
    declare primary:Ada.Exceptions.Exception_Occurrence;begin
      Ada.Exceptions.Save_Occurrence(primary,failure);
      if locked and then not uncertain then
        locked:=False;uncertain:=True;
        begin Guiyom.Widget.release(token);uncertain:=False;exception when others=>null;end;
      end if;
      if leased and then not uncertain then
        leased:=False;begin Guiyom.Session.Widget_Bridge.release_window_call(lease);exception when others=>null;end;
      end if;
      Ada.Exceptions.Reraise_Occurrence(primary);
    end;
  end first_item_pressed;

  procedure geometry(window:Guiyom.Widget.Window.Handle;rows,labels:out Rectangles) is
    owner,row,label:Guiyom.Widget.Widget_Access;
    view:Menu_View_Access;
    lease:Guiyom.Session_Internals.Window_Call_Lease;
    token:Guiyom.Widget.Lock_Token;
    locked,leased:Boolean:=False;
    function absolute_bounds(item:Guiyom.Widget.Widget_Access) return Guiyom.Rect is
      x:Guiyom.Coord:=item.x;y:Guiyom.Coord:=item.y;
      parent:Guiyom.Widget.Widget_Access:=item.parent;
    begin
      while parent/=owner loop
        if parent=null then raise Program_Error with "Menu row outside exact root";end if;
        x:=x+parent.x;y:=y+parent.y;parent:=parent.parent;
      end loop;
      return(x,y,item.width,item.height);
    end absolute_bounds;
  begin
    if not Guiyom.Widget.Window.Presentation.try_acquire_window(window,owner,lease) then
      raise Program_Error with "Menu wire geometry lacks live Window";
    end if;
    leased:=True;owner.acquire(token);locked:=True;
    if owner.children.length/=1 or else owner.children(1).all not in Object'Class then
      raise Program_Error with "Menu wire geometry root topology";
    end if;
    view:=Menu_View_Access(owner.children(1));require_content_locked(Object(view.all));
    if not view.standalone or else Guiyom.Widget.Object(view.inner_col.all).children.length/=4 then
      raise Program_Error with "Menu wire geometry requires four flat standalone rows";
    end if;
    rows:=[others=>(others=>0)];labels:=rows;
    for i in rows'Range loop
      row:=Guiyom.Widget.Object(view.inner_col.all).children(i);
      if row.lifecycle_state/=Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with "Menu wire row retired";
      end if;
      rows(i):=absolute_bounds(row);
      if row.all in Guiyom.Widget.Menu_Item_View.Object'Class then
        if row.children.length/=1 then raise Program_Error with "Menu wire label topology";end if;
        label:=row.children(1);labels(i):=absolute_bounds(label);
      end if;
    end loop;
    locked:=False;Guiyom.Widget.release(token);
    leased:=False;Guiyom.Session.Widget_Bridge.release_window_call(lease);
  exception when failure:others=>
    declare primary:Ada.Exceptions.Exception_Occurrence;begin
      Ada.Exceptions.Save_Occurrence(primary,failure);
      if locked then locked:=False;begin Guiyom.Widget.release(token);exception when others=>null;end;end if;
      if leased then leased:=False;begin Guiyom.Session.Widget_Bridge.release_window_call(lease);exception when others=>null;end;end if;
      Ada.Exceptions.Reraise_Occurrence(primary);
    end;
  end geometry;
  procedure destroyed_owner_preflight
    (window:in out Guiyom.Widget.Window.Handle;root:aliased in out Menu_View_Access)
  is
    owner:Guiyom.Widget.Widget_Access;
    lease:Guiyom.Session_Internals.Window_Call_Lease;
    hold:Guiyom.Widget.Live_Hold;
    leased:Boolean:=False;
    rejected:Boolean:=False;
    hold_release_attempted:Boolean:=False;
    lease_release_uncertain:Boolean:=False;
    saved:constant Menu_View_Access:=root;
  begin
    if not Guiyom.Widget.Window.Presentation.try_acquire_window(window,owner,lease) then
      raise Program_Error with "Destroyed-owner probe lacks published Window";
    end if;
    leased:=True;
    if not Guiyom.Widget.retain_live(owner) then
      raise Program_Error with "Destroyed-owner probe cannot retain live owner";
    end if;
    hold.widget:=owner;
    -- Registry call leases defer logical teardown; the separate existing
    -- physical hold pins storage without preventing ordinary retirement.
    leased:=False;lease_release_uncertain:=True;
    Guiyom.Session.Widget_Bridge.release_window_call(lease);
    lease_release_uncertain:=False;
    window.destroy;
    if owner.lifecycle_state=Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with "Destroyed-owner probe did not logically retire";
    end if;
    begin
      Guiyom.Widget.Menu_View.Construction.attach_initial(owner,root);
    exception when failure:Program_Error=>
      if Ada.Exceptions.Exception_Message(failure)/="Window: exact initial composition required" then raise;end if;
      rejected:=True;
    end;
    if not rejected or else root/=saved or else root=null or else root.parent/=null or else
       root.lifecycle_state/=Guiyom.Protocol.Widget_Lifecycle.Alive
    then raise Program_Error with "Destroyed-owner preflight transferred detached root";end if;
    hold_release_attempted:=True;
    Guiyom.Widget.release_live_hold(hold);
  exception when failure:others=>
    declare primary:Ada.Exceptions.Exception_Occurrence;begin
      Ada.Exceptions.Save_Occurrence(primary,failure);
      if leased then
        leased:=False;lease_release_uncertain:=True;
        begin
          Guiyom.Session.Widget_Bridge.release_window_call(lease);
          lease_release_uncertain:=False;
        exception when others=>null;end;
      end if;
      if hold.widget/=null and then not hold_release_attempted and then not lease_release_uncertain then
        begin Guiyom.Widget.release_live_hold(hold);exception when others=>null;end;
      end if;
      Ada.Exceptions.Reraise_Occurrence(primary);
    end;
  end destroyed_owner_preflight;
end Guiyom.Widget.Menu_View.Wire_Tester;
