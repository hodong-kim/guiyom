-- ============================================================================
-- guiyom-widget-drag_surface.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Interfaces;
with Guiyom.Boundary_Lifetime;
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Drag_Surface is
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Theme.Revision;

  procedure require_alive_locked (self : Object) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with "Guiyom.Drag_Surface: operation requires Alive";
    end if;
  end require_alive_locked;

  overriding procedure validate_child_attachment_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access) is
  begin
    if self.inner_label = null or else
      child /= Guiyom.Widget.Widget_Access(self.inner_label) or else
      not self.children.is_empty
    then
      raise Program_Error with "Guiyom.Drag_Surface: only its original Label is admitted";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access; index : Positive)
  is
    pragma Unreferenced (index);
  begin
    if child = Guiyom.Widget.Widget_Access(self.inner_label) then
      self.prepared_mode := Invalid;
      self.inner_label := null;
    end if;
  end on_child_detached_locked;

  function create (text : String) return Drag_Surface_Access is
    self : Drag_Surface_Access := null;
    child : Guiyom.Widget.Widget_Access := null;
  begin
    self := new Object;
    child := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create(text));
    child.set_hit_test_enabled(False);
    child.set_visible(True);
    self.inner_label := Guiyom.Widget.Label.Label_Access(child);
    self.add_child(child);
    child := null; -- The Widget tree now owns the only child.
    self.set_visible(True);
    return self;
  exception
    when primary : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
        cleanup : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
        parent : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence(cleanup, error);
            cleanup_failed := True;
          end if;
        end remember;
      begin
        Ada.Exceptions.Save_Occurrence(saved, primary);
        -- Constructor operands are unpublished, with no application handlers.
        -- add_child may have committed before a later completion failure.
        -- Never destroy a child separately when its parent already owns it.
        if child /= null then
          begin
            if child.get_parent = parent then
              child := null;
            else
              Guiyom.Widget.destroy(child);
            end if;
          exception when error : others => remember(error); end;
        end if;
        begin
          Guiyom.Widget.destroy(parent);
        exception when error : others => remember(error); end;
        if cleanup_failed then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity(saved),
             Ada.Exceptions.Exception_Message(saved) & "; cleanup=" &
             Ada.Exceptions.Exception_Information(cleanup));
        end if;
        Ada.Exceptions.Reraise_Occurrence(saved);
      end;
  end create;

  procedure set_text (self : in out Object; text : String) is
    token : Guiyom.Widget.Lock_Token;
    hold : Guiyom.Widget.Live_Hold;
    procedure release_after_failure (primary : Ada.Exceptions.Exception_Occurrence) is
      saved : Ada.Exceptions.Exception_Occurrence;
    begin
      Ada.Exceptions.Save_Occurrence(saved, primary);
      begin
        Guiyom.Widget.release_live_hold(hold);
      exception
        when cleanup : others =>
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity(saved),
             Ada.Exceptions.Exception_Message(saved) & "; cleanup=" &
             Ada.Exceptions.Exception_Information(cleanup));
      end;
      Ada.Exceptions.Reraise_Occurrence(saved);
    end release_after_failure;
  begin
    begin
      self.acquire(token);
      begin
        require_alive_locked(self);
        if self.inner_label = null then
          raise Program_Error with "Guiyom.Drag_Surface: Label was detached";
        end if;
        Guiyom.Widget.acquire_live_hold_locked
          (Guiyom.Widget.Widget_Access(self.inner_label), token, hold);
      exception
        when others => Guiyom.Widget.release(token); raise;
      end;
      Guiyom.Widget.release(token);
    exception when primary : others => release_after_failure(primary); end;
    -- The snapshot hold protects the child across its own operation. No
    -- container lock is held while Label may invoke its legacy Provider.
    begin
      Guiyom.Widget.Label.Label_Access(hold.widget).set_text(text);
    exception when primary : others => release_after_failure(primary); end;
    Guiyom.Widget.release_live_hold(hold);
  end set_text;

  procedure set_handlers
    (self : in out Object; callbacks : Handlers;
     user_data : System.Address := System.Null_Address)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      require_alive_locked(self);
      self.callbacks := callbacks;
      self.callback_data := user_data;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end set_handlers;

  procedure capture_handlers
    (self : in out Object; callbacks : out Handlers; user_data : out System.Address)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      require_alive_locked(self);
      callbacks := self.callbacks;
      user_data := self.callback_data;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end capture_handlers;

  procedure set_drag_over
    (self : in out Object; state : Boolean; changed : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    hold : Guiyom.Widget.Live_Hold;
  begin
    begin
      self.acquire(token);
      begin
        require_alive_locked(self);
        changed := self.drag_over /= state;
        if changed then
          Guiyom.Widget.acquire_live_hold_locked(self'Unchecked_Access, token, hold);
          self.drag_over := state;
        end if;
      exception when others => Guiyom.Widget.release(token); raise; end;
      Guiyom.Widget.release(token);
      if changed then self.repaint; end if;
    exception
      when primary : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence(saved, primary);
          begin
            Guiyom.Widget.release_live_hold(hold);
          exception
            when cleanup : others =>
              Ada.Exceptions.Raise_Exception
                (Ada.Exceptions.Exception_Identity(saved),
                 Ada.Exceptions.Exception_Message(saved) & "; cleanup=" &
                 Ada.Exceptions.Exception_Information(cleanup));
          end;
          Ada.Exceptions.Reraise_Occurrence(saved);
        end;
    end;
    Guiyom.Widget.release_live_hold(hold);
  end set_drag_over;

  overriding function on_drag_start (self : in out Object) return Guiyom.DnD.Offer is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    if callbacks.on_start /= null then
      return callbacks.on_start(self'Unchecked_Access, data);
    end if;
    return Guiyom.DnD.EMPTY_OFFER;
  end on_drag_start;

  overriding function on_drag_accept
    (self : in out Object; offer : Guiyom.DnD.Offer) return Boolean
  is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    return callbacks.on_accept /= null and then
      callbacks.on_accept(self'Unchecked_Access, offer, data);
  end on_drag_accept;

  overriding procedure on_drag_enter (self : in out Object) is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    if callbacks.on_enter /= null then callbacks.on_enter(self'Unchecked_Access, data); end if;
  end on_drag_enter;

  overriding procedure on_drag_leave (self : in out Object) is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    if callbacks.on_leave /= null then callbacks.on_leave(self'Unchecked_Access, data); end if;
  end on_drag_leave;

  overriding function on_drag_drop
    (self : in out Object; offer : Guiyom.DnD.Offer) return Boolean
  is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    return callbacks.on_drop /= null and then
      callbacks.on_drop(self'Unchecked_Access, offer, data);
  end on_drag_drop;

  overriding procedure on_drag_finished
    (self : in out Object; result : Guiyom.DnD.Terminal_Result)
  is
    callbacks : Handlers;
    data : System.Address;
  begin
    capture_handlers(self, callbacks, data);
    if callbacks.on_finished /= null then
      callbacks.on_finished(self'Unchecked_Access, result, data);
    end if;
  end on_drag_finished;

  function subtract_extent (value, inset : Guiyom.Extent) return Guiyom.Extent is
    (if value <= inset then 0 else value - inset);
  function inset_limit (limit : Guiyom.Extent_Limit; inset : Guiyom.Extent)
    return Guiyom.Extent_Limit is
    (case limit.kind is
       when Guiyom.Finite => Guiyom.finite_limit(subtract_extent(limit.value, inset)),
       when Guiyom.Unbounded => Guiyom.unbounded_limit);

  function child_constraints
    (metrics : Guiyom.Theme.Metrics; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints
  is
    x : constant Guiyom.Extent := Guiyom.Widget.saturating_multiply
      (metrics.drag_surface_padding_horizontal, 2);
    y : constant Guiyom.Extent := Guiyom.Widget.saturating_multiply
      (metrics.drag_surface_padding_vertical, 2);
  begin
    return
      (horizontal => (subtract_extent(constraints.horizontal.minimum, x),
                      inset_limit(constraints.horizontal.maximum, x)),
       vertical => (subtract_extent(constraints.vertical.minimum, y),
                    inset_limit(constraints.vertical.maximum, y)));
  end child_constraints;

  function intrinsic_measurement
    (metrics : Guiyom.Theme.Metrics; child_result : Guiyom.Measure_Result)
    return Guiyom.Measure_Result
  is
    x : constant Guiyom.Extent := Guiyom.Widget.saturating_multiply
      (metrics.drag_surface_padding_horizontal, 2);
    y : constant Guiyom.Extent := Guiyom.Widget.saturating_multiply
      (metrics.drag_surface_padding_vertical, 2);
  begin
    return
      (minimum =>
        (Guiyom.Extent'Max(metrics.drag_surface_minimum_width,
           Guiyom.Widget.saturating_add(child_result.minimum.width, x)),
         Guiyom.Extent'Max(metrics.drag_surface_minimum_height,
           Guiyom.Widget.saturating_add(child_result.minimum.height, y))),
       preferred =>
        (Guiyom.Extent'Max(metrics.drag_surface_preferred_width,
           Guiyom.Widget.saturating_add(child_result.preferred.width, x)),
         Guiyom.Extent'Max(metrics.drag_surface_preferred_height,
           Guiyom.Widget.saturating_add(child_result.preferred.height, y))));
  end intrinsic_measurement;

  function child_allocation
    (allocation : Guiyom.Rect; desired : Guiyom.Size) return Guiyom.Rect
  is
    width : constant Guiyom.Extent := Guiyom.Widget.to_extent(allocation.width);
    height : constant Guiyom.Extent := Guiyom.Widget.to_extent(allocation.height);
    child_width : constant Guiyom.Extent := Guiyom.Extent'Min(width, desired.width);
    child_height : constant Guiyom.Extent := Guiyom.Extent'Min(height, desired.height);
  begin
    return (x => (width - child_width) / 2, y => (height - child_height) / 2,
            width => child_width, height => child_height);
  end child_allocation;

  -- Stack-only witness. Widget's layout/draw dispatch retains the receiver
  -- and holds its original boundary throughout these overridable hooks.
  type Child_Witness is record
    boundary, parent : Guiyom.Widget.Widget_Access := null;
    generation : Guiyom.Boundary_Lifetime.Generation;
    revision, child_revision : Interfaces.Unsigned_64;
    child : Guiyom.Widget.Widget_Access := null;
    theme_revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  end record;

  procedure capture_child
    (self : in out Object; witness : out Child_Witness;
     theme : out Guiyom.Theme.Definition)
  is
    token, child_token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
  begin
    self.acquire(token);
    begin
      require_alive_locked(self);
      witness.boundary := token.target;
      witness.generation := token.generation;
      witness.revision := self.layout_input_revision;
      witness.parent := self.parent;
      if witness.revision = Interfaces.Unsigned_64'Last then
        raise Program_Error with "Guiyom.Drag_Surface: terminal layout revision";
      end if;
      witness.child := Guiyom.Widget.Widget_Access(self.inner_label);
      witness.child_revision := 0;
      token.target.capture_theme_locked(theme, witness.theme_revision);
      token.target.capture_scales_locked(witness.scales);
      if witness.child /= null then
        Guiyom.Widget.try_acquire_on_boundary
          (witness.child.all, token.target, child_token, acquired);
        if not acquired then
          raise Program_Error with "Guiyom.Drag_Surface: Label boundary changed";
        end if;
        begin
          if witness.child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            witness.child.parent /= self'Unchecked_Access
          then
            raise Program_Error with "Guiyom.Drag_Surface: Label relationship changed";
          end if;
          witness.child_revision := witness.child.layout_input_revision;
          if witness.child_revision = Interfaces.Unsigned_64'Last then
            raise Program_Error with "Guiyom.Drag_Surface: terminal Label revision";
          end if;
        exception when others => Guiyom.Widget.release(child_token); raise; end;
        Guiyom.Widget.release(child_token);
      end if;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end capture_child;

  procedure require_current_child (self : in out Object; witness : Child_Witness) is
    token, child_token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    theme : Guiyom.Theme.Definition;
    theme_revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    -- Metadata proof precedes all receiver/child private reads after callbacks.
    Guiyom.Widget.try_acquire_on_boundary(self, witness.boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Drag_Surface: boundary changed during child work";
    end if;
    begin
      require_alive_locked(self);
      if token.generation /= witness.generation or else
        self.parent /= witness.parent or else
        self.layout_input_revision /= witness.revision or else
        Guiyom.Widget.Widget_Access(self.inner_label) /= witness.child
      then
        raise Program_Error with "Guiyom.Drag_Surface: child changed during layout";
      end if;
      token.target.capture_theme_locked(theme, theme_revision);
      token.target.capture_scales_locked(scales);
      if theme_revision /= witness.theme_revision or else scales /= witness.scales then
        raise Program_Error with "Guiyom.Drag_Surface: Theme changed during child work";
      end if;
      if self.inner_label /= null then
        -- Read the currently owned member, never dereference an old alias
        -- before its membership and exact authority have been re-established.
        Guiyom.Widget.try_acquire_on_boundary
          (self.inner_label.all, token.target, child_token, acquired);
        if not acquired then
          raise Program_Error with "Guiyom.Drag_Surface: Label boundary changed";
        end if;
        begin
          if Guiyom.Widget.Object(self.inner_label.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            Guiyom.Widget.Object(self.inner_label.all).parent /= self'Unchecked_Access or else
            Guiyom.Widget.Object(self.inner_label.all).layout_input_revision /= witness.child_revision
          then
            raise Program_Error with "Guiyom.Drag_Surface: Label changed during child work";
          end if;
        exception when others => Guiyom.Widget.release(child_token); raise; end;
        Guiyom.Widget.release(child_token);
      end if;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end require_current_child;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    theme : Guiyom.Theme.Definition;
    witness : Child_Witness;
    measured : Guiyom.Measure_Result := (minimum => (0, 0), preferred => (0, 0));
  begin
    self.prepared_mode := Invalid;
    capture_child(self, witness, theme);
    if witness.child /= null then
      witness.child.measure(child_constraints(theme.metrics, constraints));
      require_current_child(self, witness);
      measured := self.inner_label.get_measure_result;
    end if;
    return intrinsic_measurement(theme.metrics, measured);
  end on_measure;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect) is
  begin
    self.prepared_mode := Invalid;
    if self.inner_label /= null then
      self.inner_label.arrange
        (child_allocation(allocated_rect, self.inner_label.get_measure_result.preferred));
    end if;
  end on_arrange;

  overriding procedure on_draw
    (self : in out Object; batch : in out Guiyom.Render_Commands.Batch)
  is
    theme : Guiyom.Theme.Definition;
    witness : Child_Witness;
  begin
    capture_child(self, witness, theme);
    declare
    fill : constant Guiyom.Color_RGBA :=
      (if self.drag_over then theme.palette.Control_Bg(Guiyom.Theme.Hovered)
       else theme.palette.Control_Bg(Guiyom.Theme.Normal));
    border_width : constant Guiyom.Extent := Guiyom.Widget.border_paint_width
      (self.border_policy, Guiyom.Widget.resolve_border_width
         (self.border_policy,
          (if self.drag_over then theme.metrics.drag_surface_drag_over_border_width
           else theme.metrics.drag_surface_border_width)));
    radius : constant Guiyom.Extent := Guiyom.Extent'Min
      (theme.metrics.drag_surface_corner_radius,
       Guiyom.Extent'Min(Guiyom.Widget.to_extent(self.width),
                         Guiyom.Widget.to_extent(self.height)) / 2);
  begin
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx => 0, rry => 0, rrw => self.get_width, rrh => self.get_height,
          rr_radius => radius,
          rr_fill_color => fill,
          rr_border_color => Guiyom.Widget.resolve_border_color
            (self.border_policy, theme.palette.Border),
          rr_border_width => border_width));
    if self.inner_label /= null and then self.inner_label.is_visible then
      declare
        geometry : constant Guiyom.Rect := self.inner_label.get_geometry;
      begin
        batch.commands.append
          (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action => Guiyom.Render_Commands.Translate, tx => geometry.x, ty => geometry.y));
        self.inner_label.draw(batch);
        require_current_child(self, witness);
        batch.commands.append
          (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
      end;
    end if;
    end;
  end on_draw;
end Guiyom.Widget.Drag_Surface;
