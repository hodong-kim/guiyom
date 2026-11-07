-- ============================================================================
-- guiyom-widget-layout-flow.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Layout.Flow.Planning;

package body Guiyom.Widget.Layout.Flow is

  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function create return Flow_Access is
    self : constant Flow_Access := new Object;
  begin
    self.set_visible (True);
    return self;
  end create;

  procedure set_spacing
    (self    : in out Object;
     spacing : Guiyom.Extent)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with "Guiyom.Flow: set_spacing requires an Alive Flow";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Flow: set_spacing requires an Alive Flow";
      end if;
      if self.spacing /= spacing then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.spacing := spacing;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_spacing;

  procedure set_padding
    (self    : in out Object;
     padding : Guiyom.Widget.Layout.Insets)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    changed  : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with "Guiyom.Flow: set_padding requires an Alive Flow";
    end if;

    self.acquire (token);
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "Guiyom.Flow: set_padding requires an Alive Flow";
      end if;
      if self.padding /= padding then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.padding := padding;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_padding;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    horizontal_padding : constant Guiyom.Extent :=
      inset_total (self.padding.left, self.padding.right);
    vertical_padding : constant Guiyom.Extent :=
      inset_total (self.padding.top, self.padding.bottom);
    child_constraints : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints
        (constraints, horizontal_padding, vertical_padding);
    minimum_pack   : Planning.Pack_State;
    preferred_pack : Planning.Pack_State;
  begin
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child.is_visible then
        child.measure (child_constraints);
        declare
          measured : constant Guiyom.Measure_Result := child.get_measure_result;
        begin
          Planning.add_to_pack
            (minimum_pack, measured.minimum, self.spacing,
             child_constraints.horizontal.maximum);
          Planning.add_to_pack
            (preferred_pack, measured.preferred, self.spacing,
             child_constraints.horizontal.maximum);
        end;
      end if;
    end loop;

    Planning.finish_row (minimum_pack, self.spacing);
    Planning.finish_row (preferred_pack, self.spacing);

    declare
      minimum_width : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_add
          (minimum_pack.max_width, horizontal_padding);
      minimum_height : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_add
          (minimum_pack.total_height, vertical_padding);
      preferred_width : constant Guiyom.Extent := Guiyom.Extent'max
        (minimum_width,
         Guiyom.Widget.saturating_add
           (preferred_pack.max_width, horizontal_padding));
      preferred_height : constant Guiyom.Extent := Guiyom.Extent'max
        (minimum_height,
         Guiyom.Widget.saturating_add
           (preferred_pack.total_height, vertical_padding));
    begin
      return
        (minimum   => (width => minimum_width, height => minimum_height),
         preferred => (width => preferred_width, height => preferred_height));
    end;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    horizontal_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocated_rect.width),
       self.padding.left, self.padding.right);
    vertical_axis : constant Inner_Axis := resolve_inner_axis
      (Guiyom.Extent(allocated_rect.height),
       self.padding.top, self.padding.bottom);
    state : Planning.Allocation_State;
  begin
    self.prepared_cache_valid := False;
    for child of self.children loop
      if child.is_visible then
        declare
          measured : constant Guiyom.Measure_Result := child.get_measure_result;
          step : Planning.Allocation_Step;
          child_rect : Guiyom.Rect;
        begin
          Planning.next_rectangle
            (state, measured.preferred,
             horizontal_axis.offset, horizontal_axis.extent,
             vertical_axis.offset, vertical_axis.extent,
             self.spacing, step, child_rect);
          child.arrange (child_rect);
          Planning.advance_allocation (state, step);
        end;
      end if;
    end loop;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;

end Guiyom.Widget.Layout.Flow;
