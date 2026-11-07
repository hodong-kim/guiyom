-- ============================================================================
-- guiyom-widget-layout-stack.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Layout.Stack is

  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function create return Stack_Access is
  begin
    return new Object;
  end create;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    pragma unreferenced (index);
  begin
    if self.active_child = child then
      self.active_child := null;
    end if;
  end on_child_detached_locked;

  procedure select_child_locked
    (self    : in out Object;
     child   : Guiyom.Widget.Widget_Access;
     changed : out Boolean)
  is
    child_changed : Boolean;
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Stack: selection requires an Alive Stack";
    end if;

    if child /= null and then
       Guiyom.Widget.child_index_locked (Guiyom.Widget.Object(self), child) = 0
    then
      raise Constraint_Error with
        "Guiyom.Stack: selected widget is not a direct child";
    end if;

    changed := self.active_child /= child;
    for current_child of self.children loop
      Guiyom.Widget.set_visible_locked
        (Guiyom.Widget.Object(current_child.all),
         current_child = child,
         child_changed);
      changed := changed or child_changed;
    end loop;
    self.active_child := child;
  end select_child_locked;

  procedure set_visible_child
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access)
  is
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    self.acquire (token);
    begin
      select_child_locked (self, child, changed);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_visible_child;

  procedure set_visible_index
    (self  : in out Object;
     index : Positive)
  is
    token   : Guiyom.Widget.Lock_Token;
    child   : Guiyom.Widget.Widget_Access := null;
    changed : Boolean := False;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Stack: selection requires an Alive Stack";
      end if;

      if self.children.is_empty or else
         index not in self.children.first_index .. self.children.last_index
      then
        raise Constraint_Error with
          "Guiyom.Stack: selected index is outside the child range";
      end if;

      child := self.children(index);
      select_child_locked (self, child, changed);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_visible_index;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    result : Guiyom.Measure_Result
           := (minimum   => (width => 0, height => 0),
               preferred => (width => 0, height => 0));
  begin
    self.prepared_cache_valid := False;
    -- Measure hidden children to preserve a stable layout envelope.
    for child of self.children loop
      child.measure (Guiyom.Widget.loose_constraints (constraints));

      declare
        child_result : constant Guiyom.Measure_Result
                     := child.get_measure_result;
      begin
        result.minimum.width := Guiyom.Extent'max
          (result.minimum.width, child_result.minimum.width);
        result.minimum.height := Guiyom.Extent'max
          (result.minimum.height, child_result.minimum.height);
        result.preferred.width := Guiyom.Extent'max
          (result.preferred.width, child_result.preferred.width);
        result.preferred.height := Guiyom.Extent'max
          (result.preferred.height, child_result.preferred.height);
      end;
    end loop;

    return result;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect) is
  begin
    self.prepared_cache_valid := False;
    -- Hidden children may be measured for a stable envelope, but ordinary
    -- layout does not arrange them.
    for child of self.children loop
      if child.is_visible then
        child.arrange
          (Guiyom.Rect'(0, 0, allocated_rect.width, allocated_rect.height));
      end if;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    -- Draw only the active visible child.
    if self.active_child /= null and then self.active_child.is_visible then
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));

      declare
        geometry : constant Guiyom.Rect := self.active_child.get_geometry;
      begin
        batch.commands.append
          (Guiyom.Render_Commands.Command'(
             action => Guiyom.Render_Commands.Translate,
             tx     => geometry.x,
             ty     => geometry.y));
      end;

      self.active_child.draw (batch);

      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
    end if;
  end on_draw;

end Guiyom.Widget.Layout.Stack;
