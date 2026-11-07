with Ada.Exceptions;
with Ada.Tags;
with Guiyom.Widget.Window_Impl;
package body Guiyom.Widget.Menu_View.Construction is
  function create_flat_root
    (model : not null Guiyom.Menus.Menu_Model_Access) return Menu_View_Access is
  begin
    return create_standalone_flat_root (model);
  end create_flat_root;

  procedure attach_root
    (owner : not null Guiyom.Widget.Widget_Access;
     root : aliased in out Menu_View_Access;
     overflow : Overflow_Policy;
     client_extent : Guiyom.Size := (0, 0))
  is
    package WI renames Guiyom.Widget.Window_Impl;
    window : constant WI.Ref := WI.from_widget(owner);
    hold : Guiyom.Widget.Live_Hold;
    use type Ada.Tags.Tag;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
  begin
    WI.require_initial_composition(window);
    -- Both objects are exclusively held unpublished construction inputs. No
    -- mutation or retain occurs until the complete preflight succeeds.
    if not owner.children.is_empty or else root = null or else
       root.all'Tag /= Object'Tag or else root.parent /= null or else
       root.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       root.lock_count /= 0 or else not root.standalone or else
       root.compact or else root.overflow /= overflow
    then
      raise Program_Error with "Menu construction: fresh standalone root required";
    end if;
    if overflow = Scroll_Overflow then
      require_fresh_flat_scroll_root(root, client_extent);
    end if;
    if not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(root)) then
      raise Program_Error with "Menu construction: fresh root is closing";
    end if;
    hold.widget := Guiyom.Widget.Widget_Access(root);
    root := null; -- add_child may transfer before reporting failure.
    begin
      owner.add_child(hold.widget);
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence(primary,failure);
          WI.quarantine_initial_child_hold(window,hold.widget);
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end;
    begin
      Guiyom.Widget.release_live_hold(hold);
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence(primary,failure);
          if hold.widget /= null then
            WI.quarantine_initial_child_hold(window,hold.widget);
          else
            WI.quarantine_about_construction(window);
          end if;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end;
  end attach_root;

  procedure attach_initial
    (owner : not null Guiyom.Widget.Widget_Access;
     root : aliased in out Menu_View_Access) is
  begin
    attach_root(owner, root, Reject_Overflow);
  end attach_initial;

  function create_flat_scroll_root
    (model : not null Guiyom.Menus.Menu_Model_Access;
     client_extent : Guiyom.Size) return Menu_View_Access is
  begin
    return create_standalone_flat_scroll_root(model, client_extent);
  end create_flat_scroll_root;

  procedure attach_initial_scroll
    (owner : not null Guiyom.Widget.Widget_Access;
     root : aliased in out Menu_View_Access;
     client_extent : Guiyom.Size)
  is
    attached_root : constant Menu_View_Access := root;
    size : Guiyom.Size := client_extent;
  begin
    attach_root(owner, root, Scroll_Overflow, client_extent);
    -- Known attachment owns the root now; this synchronous borrow cannot
    -- escape initial composition. No caller retain survives provider work.
    prepare_initial_menu_measurements
      (owner, attached_root, client_extent, Exact_Client, size);
    if size /= client_extent then
      raise Program_Error with "Menu_View: exact preparation changed client extent";
    end if;
  end attach_initial_scroll;

end Guiyom.Widget.Menu_View.Construction;
