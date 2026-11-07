-- ============================================================================
-- guiyom-widget-radio_button.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Radio_Button is


  procedure free_group is new Ada.Unchecked_Deallocation
    (Group, Group_Access);

  use type Ada.Task_Identification.Task_Id;

  procedure acquire_group_change (self : in out Object)
  is
    owner : constant Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Current_Task;
  begin
    if self.group_change_owner = owner then
      raise Program_Error with
        "Radio_Button group change reentry is not allowed";
    end if;

    self.group_change_mutex.lock;
    self.group_change_owner := owner;
  end acquire_group_change;

  procedure release_group_change (self : in out Object) is
  begin
    if self.group_change_owner /= Ada.Task_Identification.Current_Task then
      raise Program_Error with
        "Radio_Button group change released by non-owner task";
    end if;

    self.group_change_owner := Ada.Task_Identification.Null_Task_Id;
    self.group_change_mutex.unlock;
  end release_group_change;

  procedure acquire_selection (self : in out Group)
  is
    owner : constant Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Current_Task;
  begin
    if self.selection_owner = owner then
      raise Program_Error with
        "Radio_Button group selection reentry is not allowed";
    end if;

    self.selection_mutex.lock;
    self.selection_owner := owner;
  end acquire_selection;

  procedure release_selection (self : in out Group) is
  begin
    if self.selection_owner /= Ada.Task_Identification.Current_Task then
      raise Program_Error with
        "Radio_Button group selection released by non-owner task";
    end if;

    self.selection_owner := Ada.Task_Identification.Null_Task_Id;
    self.selection_mutex.unlock;
  end release_selection;

  function create_managed_group return Group_Access
  is
    result : constant Group_Access := new Group;
  begin
    result.managed_lifetime := True;
    result.reference_count  := 1;
    return result;
  end create_managed_group;

  function retain_group_reference (group_ref : Group_Access)
  return Group_Access is
  begin
    if group_ref = null or else not group_ref.managed_lifetime then
      return group_ref;
    end if;

    group_ref.mutex.lock;
    begin
      if group_ref.reference_count = 0 then
        raise Program_Error with "retaining released Radio_Button group";
      end if;
      if group_ref.reference_count = Natural'Last then
        raise Program_Error with "Radio_Button group reference overflow";
      end if;
      group_ref.reference_count := group_ref.reference_count + 1;
    exception
      when others =>
        group_ref.mutex.unlock;
        raise;
    end;
    group_ref.mutex.unlock;
    return group_ref;
  end retain_group_reference;

  procedure release_group_reference (group_ref : in out Group_Access)
  is
    target      : Group_Access := group_ref;
    should_free : Boolean := False;
  begin
    if target = null then
      return;
    end if;

    if not target.managed_lifetime then
      group_ref := null;
      return;
    end if;

    target.mutex.lock;
    begin
      if target.reference_count = 0 then
        raise Program_Error with "releasing dead Radio_Button group";
      end if;
      if target.reference_count = 1 and then not target.buttons.is_empty then
        raise Program_Error with
          "Radio_Button group lost member ownership references";
      end if;
      target.reference_count := target.reference_count - 1;
      should_free := target.reference_count = 0;
    exception
      when others =>
        target.mutex.unlock;
        raise;
    end;
    target.mutex.unlock;

    group_ref := null;
    if should_free then
      free_group (target);
    end if;
  end release_group_reference;

  procedure add_member
    (self : in out Group;
     btn  : Radio_Button_Access) is
  begin
    if btn = null then
      return;
    end if;

    self.mutex.lock;
    begin
      for current of self.buttons loop
        if current = btn then
          self.mutex.unlock;
          return;
        end if;
      end loop;
      self.buttons.append (btn);
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
  end add_member;

  procedure remove_member
    (self : in out Group;
     btn  : Radio_Button_Access) is
  begin
    if btn = null then
      return;
    end if;

    self.mutex.lock;
    begin
      if not self.buttons.is_empty then
        for index in self.buttons.first_index .. self.buttons.last_index loop
          if self.buttons(index) = btn then
            self.buttons.delete (index);
            exit;
          end if;
        end loop;
      end if;
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
  end remove_member;

  procedure enforce_single_selection
    (self     : in out Group;
     selected : Radio_Button_Access)
  is
    retained       : Radio_Vectors.Vector;
    extra_retained : Guiyom.Widget.Widget_Access := null;

    procedure release_snapshot is
    begin
      for button of retained loop
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(button));
      end loop;
      retained.clear;
    end release_snapshot;
  begin
    self.mutex.lock;
    begin
      for button of self.buttons loop
        if button /= null and then button /= selected then
          declare
            candidate : constant Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(button);
          begin
            if Guiyom.Widget.retain_live (candidate) then
              extra_retained := candidate;
              retained.append (button);
              extra_retained := null;
            end if;
          end;
        end if;
      end loop;
    exception
      when others =>
        self.mutex.unlock;
        if extra_retained /= null then
          Guiyom.Widget.release_live (extra_retained);
        end if;
        release_snapshot;
        raise;
    end;
    self.mutex.unlock;

    begin
      for button of retained loop
        Guiyom.Widget.Toggle_Base.set_checked
          (Guiyom.Widget.Toggle_Base.Object(button.all), False);
      end loop;
    exception
      when others =>
        release_snapshot;
        raise;
    end;
    release_snapshot;
  end enforce_single_selection;

  overriding procedure set_checked
    (self  : in out Object;
     state : Boolean)
  is
    group_snapshot     : Group_Access := null;
    snapshot_retained  : Boolean := False;
    group_change_locked : Boolean := False;
    selection_locked    : Boolean := False;
    token              : Guiyom.Widget.Lock_Token;

    procedure cleanup is
    begin
      if selection_locked then
        selection_locked := False;
        release_selection (group_snapshot.all);
      end if;
      if group_change_locked then
        group_change_locked := False;
        release_group_change (self);
      end if;
      if snapshot_retained then
        snapshot_retained := False;
        release_group_reference (group_snapshot);
      end if;
    end cleanup;
  begin
    acquire_group_change (self);
    group_change_locked := True;

    if not state then
      Guiyom.Widget.Toggle_Base.set_checked
        (Guiyom.Widget.Toggle_Base.Object(self), False);
      cleanup;
      return;
    end if;

    if self.is_checked then
      cleanup;
      return;
    end if;

    self.acquire (token);
    begin
      group_snapshot := self.group_ref;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if group_snapshot /= null then
      group_snapshot    := retain_group_reference (group_snapshot);
      snapshot_retained := True;
      acquire_selection (group_snapshot.all);
      selection_locked := True;

      -- Clear peers before publishing this button as selected. Internal peer
      -- clearing deliberately bypasses the Radio_Button override so the group
      -- selection lock never nests through another member's group-change lock.
      enforce_single_selection
        (group_snapshot.all, Radio_Button_Access'(self'unchecked_access));
    end if;

    Guiyom.Widget.Toggle_Base.set_checked
      (Guiyom.Widget.Toggle_Base.Object(self), True);
    cleanup;
  exception
    when others =>
      begin
        cleanup;
      exception
        when others =>
          null;
      end;
      raise;
  end set_checked;

  function create
    (text  : String := "";
     group : Group_Access := null) return Radio_Button_Access
  is
    self : constant Radio_Button_Access := new Object;
  begin
    self.inner_label := Guiyom.Widget.Label.create (text);
    self.inner_label.set_hit_test_enabled (False);
    self.inner_label.set_visible (True);

    self.set_focusable (True);
    self.set_visible (True);
    self.add_child (Guiyom.Widget.Widget_Access(self.inner_label));

    if group /= null then
      self.set_group (group);
    end if;

    return self;
  exception
    when failure : others =>
      declare
        label_owner : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(self.inner_label);
        owner : Guiyom.Widget.Widget_Access;
        label_settled : Boolean := True;
      begin
        -- add_child can fail after attachment. Destroy the Label first:
        -- Widget.destroy detaches it before consuming its owning token.
        -- Never infer transfer solely from add_child returning normally.
        if label_owner /= null then
          begin
            Guiyom.Widget.destroy (label_owner);
          exception
            when others =>
              label_settled := False;
          end;
          label_settled := label_settled and then label_owner = null;
        end if;

        if label_settled then
          self.inner_label := null;
          owner := Guiyom.Widget.Widget_Access(self);
          begin
            Guiyom.Widget.destroy (owner);
          exception
            when others => null;
          end;
        end if;
        -- If Label teardown raised or retained its token, do not retry it
        -- indirectly through owner teardown. Cleanup uncertainty can retain
        -- this unpublished allocation; the original failure still wins.
        -- A failed or unconsumed owner teardown is likewise not retried.
        Ada.Exceptions.reraise_occurrence (failure);
      end;
  end create;

  procedure set_text
    (self : in out Object;
     text  : String) is
  begin
    self.inner_label.set_text (text);
    self.repaint;
  end set_text;

  procedure set_group
    (self  : in out Object;
     group : Group_Access)
  is
    token          : Guiyom.Widget.Lock_Token;
    old_group      : Group_Access := null;
    new_reference  : Group_Access := null;
    new_added      : Boolean := False;
    committed      : Boolean := False;
    change_locked  : Boolean := False;
    selection_locked : Boolean := False;

    procedure cleanup_locks is
    begin
      if selection_locked then
        selection_locked := False;
        release_selection (old_group.all);
      end if;
      if change_locked then
        change_locked := False;
        release_group_change (self);
      end if;
    end cleanup_locks;
  begin
    acquire_group_change (self);
    change_locked := True;

    self.acquire (token);
    begin
      old_group := self.group_ref;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if old_group = group then
      cleanup_locks;
      return;
    end if;

    if old_group /= null then
      acquire_selection (old_group.all);
      selection_locked := True;
    end if;

    -- Moving a selected Radio_Button would otherwise transfer checked state
    -- into a new group without a selection transaction there. Require callers
    -- to clear selection first; this keeps group membership changes semantic-
    -- free and makes concurrent selection/membership changes linearizable.
    if self.is_checked then
      raise Program_Error with
        "clear Radio_Button selection before changing group";
    end if;

    if group /= null then
      new_reference := retain_group_reference (group);
      add_member (group.all, Radio_Button_Access'(self'unchecked_access));
      new_added := True;
    end if;

    self.acquire (token);
    begin
      self.group_ref := group;
      committed := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if old_group /= null then
      remove_member
        (old_group.all, Radio_Button_Access'(self'unchecked_access));
      if selection_locked then
        selection_locked := False;
        release_selection (old_group.all);
      end if;
      release_group_reference (old_group);
    end if;

    cleanup_locks;
  exception
    when others =>
      if not committed then
        if new_added and then group /= null then
          begin
            remove_member
              (group.all, Radio_Button_Access'(self'unchecked_access));
          exception
            when others =>
              null;
          end;
        end if;
        if new_reference /= null then
          begin
            release_group_reference (new_reference);
          exception
            when others =>
              null;
          end;
        end if;
      end if;
      begin
        cleanup_locks;
      exception
        when others =>
          null;
      end;
      raise;
  end set_group;

  overriding function on_measure
    (self : in out Object;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result
  is
    parameters : constant Guiyom.Widget.Check_Radio_Layout.Layout_Parameters :=
      Guiyom.Widget.Check_Radio_Layout.resolve_layout_parameters
        (self.get_theme, self.get_scales);
  begin
    self.inner_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, parameters.horizontal_inset, parameters.vertical_inset));
    return Guiyom.Widget.Check_Radio_Layout.intrinsic_measurement
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect)
  is
    parameters : constant Guiyom.Widget.Check_Radio_Layout.Layout_Parameters :=
      Guiyom.Widget.Check_Radio_Layout.resolve_layout_parameters
        (self.get_theme, self.get_scales);
  begin
    self.inner_label.arrange
      (Guiyom.Widget.Check_Radio_Layout.label_allocation
         (parameters, allocated_rect, self.inner_label.get_measure_result.preferred));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    theme      : constant Guiyom.Theme.Palette := definition.palette;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    indicator  : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, scale.display_scale);
    padding_x : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (Guiyom.Widget.Object(self).border_policy,
            metrics.control_border_width), scale.display_scale);
    focus_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_width, scale.display_scale);
    focus_offset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.focus_ring_offset, scale.display_scale);
    box_x : constant Guiyom.Coord := Guiyom.Coord(padding_x);
    box_y : constant Guiyom.Coord :=
      (self.get_height - Guiyom.Coord(indicator)) / 2;
    radius  : constant Guiyom.Extent := indicator / 2;
    enabled : constant Boolean := self.is_enabled;
    checked : constant Boolean := self.is_checked;
    focused : constant Boolean :=
      enabled and then Guiyom.Widget.Object(self).is_focus_visible;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_pressed then Guiyom.Theme.Pressed
       elsif self.is_hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    bg_color : constant Guiyom.Color_RGBA := theme.Control_Bg(state);
    border_color : constant Guiyom.Color_RGBA :=
      Guiyom.Widget.resolve_border_color
      (Guiyom.Widget.Object(self).border_policy, theme.Border);
  begin
    if not self.is_visible then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx             => box_x,
          rry             => box_y,
          rrw             => Guiyom.Coord(indicator),
          rrh             => Guiyom.Coord(indicator),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   => bg_color,
          rr_border_color => border_color,
          rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width
               (Guiyom.Widget.Object(self).border_policy, border_width))));

    if checked then
      declare
        inner_pad : constant Guiyom.Extent := indicator / 4;
        inner_dim : constant Guiyom.Extent :=
          indicator - Guiyom.Widget.saturating_multiply (inner_pad, 2);
      begin
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action          => Guiyom.Render_Commands.Round_Rect,
              rrx             => Guiyom.Coord
                (Guiyom.Widget.saturating_add (padding_x, inner_pad)),
              rry             => box_y + Guiyom.Coord(inner_pad),
              rrw             => Guiyom.Coord(inner_dim),
              rrh             => Guiyom.Coord(inner_dim),
              rr_radius       => Guiyom.Coord(inner_dim / 2),
              rr_fill_color   => theme.Control_Fg(state),
              rr_border_color => Guiyom.COLOR_TRANSPARENT,
              rr_border_width => 0));
      end;
    end if;

    if focused and then
       indicator > 0 and then
       focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((box_x, box_y, indicator, indicator), focus_offset);
        half_minor : constant Guiyom.Extent :=
          Guiyom.Extent'min (ring.width, ring.height) / 2;
        ring_radius : constant Guiyom.Extent :=
          radius + focus_offset;
        ring_stroke : constant Guiyom.Extent :=
          Guiyom.Extent'min (focus_width, half_minor);
      begin
        if ring_stroke > 0 then
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action          => Guiyom.Render_Commands.Round_Rect,
                rrx             => ring.x,
                rry             => ring.y,
                rrw             => ring.width,
                rrh             => ring.height,
                rr_radius       => Guiyom.Coord(ring_radius),
                rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
                rr_border_color => theme.Focus_Ring,
                rr_border_width => Guiyom.Coord(ring_stroke)));
        end if;
      end;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));

    declare
      geometry : constant Guiyom.Rect := self.inner_label.get_geometry;
    begin
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Translate,
            tx     => geometry.x,
            ty     => geometry.y));
    end;

    self.inner_label.draw (batch);
    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end on_draw;

  overriding procedure on_clicked (self : in out Object) is
  begin
    if not self.is_checked then
      self.set_checked (True);
    end if;
  end on_clicked;

  overriding procedure on_destroying (self : in out Object)
  is
    token          : Guiyom.Widget.Lock_Token;
    group_snapshot : Group_Access := null;
  begin
    acquire_group_change (self);
    begin
      self.acquire (token);
      begin
        group_snapshot := self.group_ref;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if group_snapshot /= null then
        remove_member
          (group_snapshot.all, Radio_Button_Access'(self'unchecked_access));
        release_group_reference (group_snapshot);
      end if;

      self.acquire (token);
      begin
        self.group_ref := null;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    exception
      when others =>
        release_group_change (self);
        raise;
    end;
    release_group_change (self);
  end on_destroying;

  function prepared_owned_label (self : not null Radio_Button_Access)
  return Guiyom.Widget.Label.Label_Access is (self.inner_label);

  function read_prepared_cache (self : not null Radio_Button_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp is (self.prepared_cache);

  procedure write_prepared_cache
    (self : not null Radio_Button_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp) is
  begin
    self.prepared_cache := value;
  end write_prepared_cache;

end Guiyom.Widget.Radio_Button;
