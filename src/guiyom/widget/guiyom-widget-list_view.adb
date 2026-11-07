-- ============================================================================
-- guiyom-widget-list_view.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Protocol.Indexed_Items;
with Guiyom.Protocol.Indexed_Selection;

package body Guiyom.Widget.List_View is

  use type Guiyom.Adapters.List_Adapter_Access;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Protocol.Indexed_Selection.Change_Kind;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  procedure apply_selection_request
    (self           : in out Object;
     index          : Natural;
     reject_invalid : Boolean;
     accepted       : out Boolean;
     keyboard_context : Guiyom.Widget.Focus_Context :=
       Guiyom.Widget.NO_FOCUS_CONTEXT);

  procedure require_valid_adapter (self : in out Object) is
  begin
    if self.adapter = null then
      raise Program_Error with "List_View adapter is null.";
    end if;
  end require_valid_adapter;

  procedure retain_adapter_snapshot
    (self     : in out Object;
     adapter  : out Guiyom.Adapters.List_Adapter_Access;
     retained : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    adapter  := null;
    retained := False;

    self.acquire (token);
    begin
      Guiyom.Protocol.Widget_Initialization.require_initialized_locked
        (self.init_state);

      -- The common finalization NVI closes Alive admission before child or
      -- Adapter teardown.  The Adapter may intentionally remain owned while
      -- children finalize, so lifecycle state is the admission authority;
      -- an already detached Adapter is closed as well.
      if self.lifecycle_state =
           Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.adapter /= null
      then
        adapter := self.adapter;

        -- This narrow retain is the lifetime handoff.  Potentially blocking
        -- Adapter operations themselves execute after the LCBS boundary is
        -- released.
        adapter.all.retain;
        retained := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end retain_adapter_snapshot;

  procedure release_adapter_snapshot
    (adapter  : in out Guiyom.Adapters.List_Adapter_Access;
     retained : not null access Boolean)
  is
    owned : constant Guiyom.Adapters.List_Adapter_Access := adapter;
  begin
    if not retained.all then
      adapter := null;
      return;
    end if;

    if owned = null then
      retained.all := False;
      raise Program_Error with
        "List_View Adapter lifetime hold has no Adapter.";
    end if;

    -- Update the caller-visible ownership token before the external release.
    -- If release raises, cleanup must not retry an ambiguously completed
    -- Adapter release.
    retained.all := False;
    adapter      := null;
    owned.all.release;
  end release_adapter_snapshot;

  procedure require_positive_item_height (phys_h : Guiyom.Coord) is
  begin
    if phys_h <= 0 then
      raise Program_Error with
        "List_View item height must be positive.";
    end if;
  end require_positive_item_height;

  function effective_item_height_locked (self : in out Object)
    return Guiyom.Coord
  is
    height : Guiyom.Coord;
    padding : Guiyom.Extent;
  begin
    if self.item_height > 0 then return self.item_height; end if;
    height := Guiyom.Widget.default_line_height_locked (self);
    if height = 0 then return 0; end if;
    require_positive_item_height (height);
    padding := self.get_theme.metrics.list_row_padding_vertical;
    if padding > (Guiyom.Extent'Last - Guiyom.Extent(height)) / 2 then
      raise Constraint_Error with "List_View automatic row height overflow";
    end if;
    return height + Guiyom.Coord(2 * padding);
  end effective_item_height_locked;

  function checked_content_height
    (item_height : Guiyom.Coord;
     item_count  : Natural)
  return Guiyom.Coord
  is
    height : constant Guiyom.Extent := Guiyom.Extent(item_height);
    count  : constant Guiyom.Extent := Guiyom.Extent(item_count);
  begin
    if item_count /= 0 and then
       count > Guiyom.Extent'last / height
    then
      raise Constraint_Error with
        "List_View content height exceeds logical coordinate range.";
    end if;

    return Guiyom.Coord(height * count);
  end checked_content_height;

  function saturating_multiply_extents
    (left  : Guiyom.Extent;
     right : Guiyom.Extent)
  return Guiyom.Extent is
  begin
    if left = 0 or else right = 0 then
      return 0;
    elsif right > Guiyom.Extent'last / left then
      return Guiyom.Extent'last;
    end if;

    return left * right;
  end saturating_multiply_extents;

  function row_top
    (index       : Natural;
     item_height : Guiyom.Coord)
  return Guiyom.Extent is
  begin
    if index = 0 then
      return 0;
    end if;

    return Guiyom.Widget.saturating_multiply
      (Guiyom.Extent(item_height), index - 1);
  end row_top;

  function viewport_row_y
    (index           : Natural;
     item_height     : Guiyom.Coord;
     scroll_y        : Guiyom.Coord;
     viewport_height : Guiyom.Coord;
     y               : out Guiyom.Coord)
  return Boolean
  is
    top      : constant Guiyom.Extent := row_top (index, item_height);
    scroll   : constant Guiyom.Extent := Guiyom.Extent(scroll_y);
    height   : constant Guiyom.Extent := Guiyom.Extent(viewport_height);
    distance : Guiyom.Extent;
  begin
    y := 0;

    if index = 0 or else height = 0 then
      return False;
    end if;

    if top >= scroll then
      distance := top - scroll;
      if distance >= height then
        return False;
      end if;

      y := Guiyom.Coord(distance);
      return True;
    end if;

    distance := scroll - top;
    if distance >= Guiyom.Extent(item_height) then
      return False;
    end if;

    y := -Guiyom.Coord(distance);
    return True;
  end viewport_row_y;

  function wheel_line_count (wheel_delta : Guiyom.Coord) return Guiyom.Coord
  is
    LINES_PER_WHEEL_UNIT : constant Guiyom.Extent := 3;
    magnitude : Guiyom.Extent;
    scaled    : Guiyom.Extent;
  begin
    if wheel_delta = 0 then
      return 0;
    elsif wheel_delta = Guiyom.Coord'First then
      magnitude := Guiyom.Extent'Last;
    elsif wheel_delta < 0 then
      magnitude := Guiyom.Extent(-wheel_delta);
    else
      magnitude := Guiyom.Extent(wheel_delta);
    end if;

    scaled := saturating_multiply_extents (magnitude, LINES_PER_WHEEL_UNIT);
    if wheel_delta > 0 then
      return Guiyom.Coord(scaled);
    end if;

    return -Guiyom.Coord(scaled);
  end wheel_line_count;

  procedure notify_selection_changed (self : in out Object)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    if not Guiyom.Widget.retain_live (self_ref) then
      raise Program_Error with
        "List_View selection notification requires an Alive widget.";
    end if;

    begin
      Guiyom.Widget.List_View.Object'class(self).on_selection_changed;
    exception
      when others =>
        Guiyom.Widget.release_live (self_ref);
        raise;
    end;

    Guiyom.Widget.release_live (self_ref);
  end notify_selection_changed;

  procedure adopt_pool_widget
    (self   : in out Object;
     widget : in out Guiyom.Widget.Widget_Access)
  is
    appended        : Boolean := False;
    primary_error   : Ada.Exceptions.Exception_Occurrence;
    rollback_error  : Ada.Exceptions.Exception_Occurrence;
    rollback_failed : Boolean := False;
  begin
    if widget = null then
      raise Program_Error with
        "List_View adapter returned a null row widget.";
    end if;

    begin
      self.pool.append (widget);
      appended := True;
      Guiyom.Widget.Object(self).add_child (widget);
    exception
      when error : others =>
        Ada.Exceptions.save_occurrence (primary_error, error);

        if appended then
          begin
            self.pool.delete_last;
          exception
            when cleanup_error : others =>
              Ada.Exceptions.save_occurrence (rollback_error, cleanup_error);
              rollback_failed := True;
          end;
        end if;

        if not rollback_failed then
          begin
            Guiyom.Widget.destroy (widget);
          exception
            when cleanup_error : others =>
              Ada.Exceptions.save_occurrence (rollback_error, cleanup_error);
              rollback_failed := True;
          end;
        end if;

        if rollback_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "List_View row adoption rollback failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", rollback=" &
             Ada.Exceptions.exception_name (rollback_error));
        end if;

        Ada.Exceptions.reraise_occurrence (primary_error);
    end;

    widget := null;
  end adopt_pool_widget;

  function item_index_at_viewport_y
    (self : in out Object;
     y    : Guiyom.Coord) return Natural
  is
    token            : Guiyom.Widget.Lock_Token;
    adapter          : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    admitted         : Boolean := False;
    height           : Guiyom.Coord := 0;
    item_h           : Guiyom.Coord := 0;
    phys_h           : Guiyom.Coord;
    scroll_y         : Guiyom.Coord := 0;
    count            : Natural := 0;
    index            : Natural;
    result           : Natural := 0;
    logical_y        : Guiyom.Extent;
    row_offset       : Guiyom.Extent;
  begin
    -- Pointer dispatch already owns the Widget storage retain.  Capture the
    -- Adapter lifetime and all List_View state needed after dropping LCBS in one
    -- boundary transaction so mouse-motion does not acquire another self hold.
    self.acquire (token);
    begin
      Guiyom.Protocol.Widget_Initialization.require_initialized_locked
        (self.init_state);

      if self.lifecycle_state =
           Guiyom.Protocol.Widget_Lifecycle.Alive and then
         self.adapter /= null and then self.arrangement_available
      then
        adapter := self.adapter;
        adapter.all.retain;
        adapter_retained := True;

        height   := self.height;
        item_h   := self.arranged_item_height;
        scroll_y := self.v_scroll.get_offset;
        admitted := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        release_adapter_snapshot (adapter, adapter_retained'access);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not admitted then
      return 0;
    end if;

    begin
      phys_h := item_h;
      require_positive_item_height (phys_h);

      if y >= 0 and then y < height then
        count := adapter.get_item_count;

        if count /= 0 then
          logical_y := Guiyom.Widget.saturating_add
            (Guiyom.Extent(y), Guiyom.Extent(scroll_y));
          row_offset := logical_y / Guiyom.Extent(phys_h);

          if row_offset < Guiyom.Extent(count) then
            index := Natural(row_offset) + 1;

            if index <= count then
              result := index;
            end if;
          end if;
        end if;
      end if;
    exception
      when others =>
        release_adapter_snapshot (adapter, adapter_retained'access);
        raise;
    end;

    release_adapter_snapshot (adapter, adapter_retained'access);
    return result;
  end item_index_at_viewport_y;

  procedure ensure_visible
    (self        : in out Object;
     index       : Natural;
     item_height : Guiyom.Coord);

  procedure initialize
    (self        : in out Object'class;
     adapter     : not null access Guiyom.Adapters.List_Adapter'class;
     item_height : Guiyom.Coord := AUTO_ITEM_HEIGHT;
     preferred_visible_rows : Natural := 0)
  is
    adapter_ref : Guiyom.Adapters.List_Adapter_Access := null;
  begin
    if item_height < 0 then
      raise Program_Error with "List_View item height must be automatic or positive.";
    end if;

    Guiyom.Protocol.Widget_Initialization.begin_initialize_locked
      (self.init_state);
    begin
      adapter_ref := Guiyom.Adapters.List_Adapter_Access(adapter);

      self.item_height := item_height;
      self.preferred_visible_rows := preferred_visible_rows;
      self.arranged_item_height := item_height;
      self.arrangement_available := item_height > 0;
      if item_height > 0 then self.v_scroll.set_line_step (item_height); end if;
      self.set_focusable (True);
      self.set_visible (True);
      self.v_scroll.attach
        (Guiyom.Widget.Widget_Access'(self'unchecked_access));

      -- Acquire the external adapter reference last.  All preceding setup may
      -- fail without owning an adapter reference, while no fallible operation
      -- follows a successful retain before ownership is published in self.
      adapter_ref.all.retain;
      self.adapter := adapter_ref;
      Guiyom.Protocol.Widget_Initialization.commit_initialize_locked
        (self.init_state);
    exception
      when others =>
        Guiyom.Protocol.Widget_Initialization.fail_initialize_locked
          (self.init_state);
        raise;
    end;
  end initialize;

  function create
    (adapter     : not null access Guiyom.Adapters.List_Adapter'class;
     item_height : Guiyom.Coord := AUTO_ITEM_HEIGHT;
     preferred_visible_rows : Natural := 0) return List_View_Access
  is
    self : List_View_Access := null;
  begin
    -- Reject an invalid contract argument before allocating heap storage.
    if item_height < 0 then
      raise Program_Error with "List_View item height must be automatic or positive.";
    end if;

    self := new Object;
    begin
      self.initialize (adapter, item_height, preferred_visible_rows);
    exception
      when others =>
        destroy (self);
        raise;
    end;

    return self;
  end create;

  procedure destroy (self : in out Guiyom.Widget.List_View.List_View_Access)
  is
    widget : Guiyom.Widget.Widget_Access
           := Guiyom.Widget.Widget_Access(self);
  begin
    Guiyom.Widget.destroy (widget);
    self := Guiyom.Widget.List_View.List_View_Access(widget);
  end destroy;

  procedure set_item_height
    (self : in out Object; item_height : Guiyom.Coord)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    adapter          : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    self_retained    : Boolean := False;
    locked           : Boolean := False;
    changed          : Boolean := False;
    count            : Natural;
    token            : Guiyom.Widget.Lock_Token;

    procedure release_boundary is
    begin
      if locked then
        locked := False;
        Guiyom.Widget.release (token);
      end if;
    end release_boundary;

    procedure require_live_initialized is
    begin
      Guiyom.Protocol.Widget_Initialization.require_initialized_locked
        (self.init_state);
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
        raise Program_Error with
          "List_View item height requires an Alive widget.";
      end if;
      require_valid_adapter (self);
    end require_live_initialized;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "List_View item height requires an Alive widget.";
    end if;

    self.acquire (token);
    locked := True;
    require_live_initialized;
    if item_height < 0 then
      raise Program_Error with "List_View item height must be automatic or positive.";
    end if;
    if self.item_height /= item_height then
      adapter := self.adapter;
      adapter.all.retain;
      adapter_retained := True;
    end if;
    release_boundary;

    if adapter_retained then
      -- The Adapter count is one lifetime-protected snapshot, as for selection.
      -- Arbitrary Adapter work runs outside LCBS; arrange validates again before
      -- using a later count. Equal assignments never call the Adapter.
      count := (if item_height = AUTO_ITEM_HEIGHT then 0
                else adapter.get_item_count);
      declare
        content_height : constant Guiyom.Coord :=
          (if item_height = AUTO_ITEM_HEIGHT then 0
           else checked_content_height (item_height, count));
        pragma Unreferenced (content_height);
      begin
        self.acquire (token);
        locked := True;
        require_live_initialized;
        if self.adapter /= adapter then
          raise Program_Error with
            "List_View Adapter changed during item-height update.";
        end if;
        if self.item_height /= item_height then
          -- Retire the existing pointer receipt as well as the row indices:
          -- a suspended press/hit-test callback must not republish old geometry.
          Guiyom.Widget.invalidate_pointer_local_locked
            (self, Guiyom.Widget.Pointer_Input,
             invalidate_focus_receipt => False);
          Guiyom.Widget.advance_layout_revision_locked (self);
          self.item_height := item_height;
          self.pressed_index := 0;
          self.hovered_index := 0;
          self.selection_visibility_pending := True;
          changed := True;
        end if;
        release_boundary;
      end;

      if changed then
        self.invalidate_layout;
        self.repaint;
      end if;
      release_adapter_snapshot (adapter, adapter_retained'access);
    end if;

    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
        end remember;
      begin
        Ada.Exceptions.Save_Occurrence (primary_error, failure);
        begin
          release_boundary;
        exception
          when error : others => remember (error);
        end;
        if adapter_retained then
          begin
            release_adapter_snapshot (adapter, adapter_retained'access);
          exception
            when error : others => remember (error);
          end;
        end if;
        if self_retained then
          self_retained := False;
          begin
            Guiyom.Widget.release_live (self_ref);
          exception
            when error : others => remember (error);
          end;
        end if;
        if cleanup_failed then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity (primary_error),
             Ada.Exceptions.Exception_Message (primary_error) &
             "; List_View item-height cleanup=" &
             Ada.Exceptions.Exception_Name (cleanup_error));
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary_error);
      end;
  end set_item_height;

  function get_item_height (self : in out Object) return Guiyom.Coord
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    locked   : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
    result   : Guiyom.Coord;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "List_View item height requires an Alive widget.";
    end if;
    self.acquire (token);
    locked := True;
    Guiyom.Protocol.Widget_Initialization.require_initialized_locked
      (self.init_state);
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "List_View item height requires an Alive widget.";
    end if;
    result := effective_item_height_locked (self);
    if result = 0 then
      raise Program_Error with "List_View automatic height is not prepared";
    end if;
    locked := False;
    Guiyom.Widget.release (token);
    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return result;
  exception
    when failure : others =>
      declare
        primary_error : Ada.Exceptions.Exception_Occurrence;
        cleanup_error : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
      begin
        Ada.Exceptions.Save_Occurrence (primary_error, failure);
        if locked then
          locked := False;
          begin
            Guiyom.Widget.release (token);
          exception
            when error : others =>
              Ada.Exceptions.Save_Occurrence (cleanup_error, error);
              cleanup_failed := True;
          end;
        end if;
        if retained then
          retained := False;
          begin
            Guiyom.Widget.release_live (self_ref);
          exception
            when error : others =>
              if not cleanup_failed then
                Ada.Exceptions.Save_Occurrence (cleanup_error, error);
                cleanup_failed := True;
              end if;
          end;
        end if;
        if cleanup_failed then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity (primary_error),
             Ada.Exceptions.Exception_Message (primary_error) &
             "; List_View item-height observation cleanup=" &
             Ada.Exceptions.Exception_Name (cleanup_error));
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary_error);
      end;
  end get_item_height;

  function get_vertical_scroll_context (self : in out Object)
  return Guiyom.Widget.Scroll.Context_Access is
  begin
    return self.v_scroll'unchecked_access;
  end get_vertical_scroll_context;

  function layout_intrinsic_locked
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    width  : constant Guiyom.Extent := Guiyom.Widget.maximum_or
      (constraints.horizontal, 0);
    height : Guiyom.Extent := Guiyom.Widget.maximum_or
      (constraints.vertical, 0);
    item_h : constant Guiyom.Coord := effective_item_height_locked (self);
  begin
    if self.preferred_visible_rows > 0 then
      height := (if item_h = 0 then 0 else
        Guiyom.Extent(checked_content_height
          (item_h, self.preferred_visible_rows)));
    end if;
    return (minimum   => (width => 0, height => 0),
            preferred => (width => width, height => height));
  end layout_intrinsic_locked;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result is
  begin
    return layout_intrinsic_locked (self, constraints);
  end on_measure;

  --------------------------------------------------------------------------
  -- Core Virtualization Engine
  -- Computes the visible indices and reuses widget shells from the pool.
  --------------------------------------------------------------------------
  procedure arrange_impl
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    phys_h : constant Guiyom.Coord := effective_item_height_locked (self);
    viewport_width  : constant Guiyom.Extent
                    := Guiyom.Widget.to_extent (allocated_rect.width);
    viewport_height : constant Guiyom.Extent
                    := Guiyom.Widget.to_extent (allocated_rect.height);
    scroll_y    : Guiyom.Coord;
    total_items : Natural := 0;
    total_h     : Guiyom.Coord := 0;
    visibility_pending : constant Boolean :=
      (self.selection_visibility_pending or else
        self.arranged_item_height /= phys_h) and then viewport_height > 0;

    procedure set_row_visibility
      (row : not null Guiyom.Widget.Widget_Access; state : Boolean)
    is
      token : Guiyom.Widget.Lock_Token;
      changed : Boolean;
    begin
      -- Adapter rows may own distinct boundaries. Visibility belongs to this
      -- arrange pass, while the existing locked helper still retires input.
      row.acquire (token);
      begin
        Guiyom.Widget.set_visible_locked
          (Guiyom.Widget.Object(row.all), state, changed);
      exception
        when failure : others =>
          declare
            primary_error : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.Save_Occurrence (primary_error, failure);
            begin
              Guiyom.Widget.release (token);
            exception
              when cleanup_error : others =>
                Ada.Exceptions.Raise_Exception
                  (Ada.Exceptions.Exception_Identity (primary_error),
                   Ada.Exceptions.Exception_Message (primary_error) &
                   "; List_View row visibility release=" &
                   Ada.Exceptions.Exception_Name (cleanup_error));
            end;
            Ada.Exceptions.Reraise_Occurrence (primary_error);
          end;
      end;
      Guiyom.Widget.release (token);
    end set_row_visibility;

    procedure commit_arranged_height is
    begin
      if self.arranged_item_height /= phys_h then
        -- A press admitted after the request still belongs to the old frame.
        Guiyom.Widget.invalidate_pointer_local_locked
          (self, Guiyom.Widget.Pointer_Input,
           invalidate_focus_receipt => False);
      end if;
      Guiyom.Widget.advance_layout_revision_locked (self);
      self.v_scroll.set_line_step (phys_h);
      self.arranged_item_height := phys_h;
      self.arrangement_available := True;
      if effective_item_height_locked (self) /= phys_h then
        self.selection_visibility_pending := True;
      end if;
    end commit_arranged_height;
  begin
    Guiyom.Widget.advance_layout_revision_locked (self);
    self.prepared_valid := False;
    -- Consume only this pass's visibility work before the first callback. Any
    -- reentrant setter publishes newer intent without changing this pass's rows.
    if visibility_pending then
      self.selection_visibility_pending := False;
    end if;
    require_valid_adapter (self);
    if phys_h = 0 then
      self.arrangement_available := False;
      self.selection_visibility_pending := True;
      Guiyom.Widget.invalidate_pointer_local_locked
        (self, Guiyom.Widget.Pointer_Input, invalidate_focus_receipt => False);
      for c of self.pool loop set_row_visibility (c, False); end loop;
      -- Preserve the last coherent Scroll geometry/offset while metrics wait.
      return;
    end if;
    require_positive_item_height (phys_h);

    total_items := self.adapter.get_item_count;
    total_h     := checked_content_height (phys_h, total_items);

    self.v_scroll.set_geometry
      (viewport_extent => allocated_rect.height,
       content_extent => total_h);

    if visibility_pending then
      -- Scroll already has this pass's viewport; self.height still names the
      -- previous Geometry. Use the captured height even if the callback below
      -- requests another height before this pass completes.
      ensure_visible (self, self.selected_index, phys_h);
    end if;

    if total_items = 0 or else viewport_height = 0 then
      for c of self.pool loop
        set_row_visibility (c, False);
      end loop;
      commit_arranged_height;
      return;
    end if;

    scroll_y := self.v_scroll.get_offset;

    declare
      scroll_rows : constant Guiyom.Coord := scroll_y / phys_h;
      viewport_rows : constant Guiyom.Coord
                    := allocated_rect.height / phys_h;
      first_visible_idx : Positive;
      last_visible_idx  : Positive;
      rows_available    : Natural;
      rows_needed       : Natural;
      w                 : Guiyom.Widget.Widget_Access;
      pool_idx          : Positive := 1;
      row_y             : Guiyom.Coord := -(scroll_y rem phys_h);
    begin
      if scroll_rows >= Guiyom.Coord(total_items) then
        first_visible_idx := Positive(total_items);
      else
        first_visible_idx := Positive(Natural(scroll_rows) + 1);
      end if;

      rows_available := total_items - Natural(first_visible_idx) + 1;
      if viewport_rows >= Guiyom.Coord(rows_available - 1) then
        rows_needed := rows_available;
      else
        -- The comparison above proves this conversion and +2 stay within the
        -- remaining item range even when viewport_height exceeds Integer'Last.
        rows_needed := Natural(viewport_rows) + 2;
      end if;

      last_visible_idx :=
        Positive(Natural(first_visible_idx) + (rows_needed - 1));

      while Natural(self.pool.length) < rows_needed loop
        w := self.adapter.create_widget;
        adopt_pool_widget (self, w);
      end loop;

      for c of self.pool loop
        set_row_visibility (c, False);
      end loop;

      for i in first_visible_idx .. last_visible_idx loop
        w := self.pool.element (pool_idx);

        self.adapter.bind_widget (w, i);
        set_row_visibility (w, True);

        declare
          c_rect : constant Guiyom.Rect :=
            (x      => 0,
             y      => row_y,
             width  => allocated_rect.width,
             height => phys_h);
        begin
          w.measure
            ((horizontal =>
                (minimum => 0,
                 maximum => Guiyom.finite_limit (viewport_width)),
              vertical =>
                (minimum => 0,
                 maximum => Guiyom.finite_limit
                   (Guiyom.Extent(phys_h)))));
          w.arrange (c_rect);
        end;

        if i < last_visible_idx then
          row_y    := row_y + phys_h;
          pool_idx := pool_idx + 1;
        end if;
      end loop;
    end;
    commit_arranged_height;
  exception
    when failure : others =>
      declare
        primary_error : Ada.Exceptions.Exception_Occurrence;
        retirement_error : Ada.Exceptions.Exception_Occurrence;
        retirement_failed : Boolean := False;
      begin
        Ada.Exceptions.Save_Occurrence (primary_error, failure);
        Guiyom.Widget.advance_layout_revision_locked (self);
        -- Children and Scroll may have advanced before failure; there is no
        -- rollback claim. Close presentation/input until a complete pass
        -- supplies coherent rows, and preserve newer visibility obligations.
        self.arrangement_available := False;
        self.selection_visibility_pending :=
          self.selection_visibility_pending or visibility_pending;
        begin
          Guiyom.Widget.invalidate_pointer_local_locked
            (self, Guiyom.Widget.Pointer_Input,
             invalidate_focus_receipt => False);
        exception
          when error : others =>
            Ada.Exceptions.Save_Occurrence (retirement_error, error);
            retirement_failed := True;
        end;
        if retirement_failed then
          Ada.Exceptions.Raise_Exception
            (Ada.Exceptions.Exception_Identity (primary_error),
             Ada.Exceptions.Exception_Message (primary_error) &
             "; List_View input retirement=" &
             Ada.Exceptions.Exception_Name (retirement_error));
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary_error);
      end;
  end arrange_impl;

  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect) is
  begin
    if self.prepared_staging then
      raise Program_Error with "List_View Prepared staging owns the row pool";
    end if;
    if self.legacy_arrange_depth = Natural'Last then
      raise Program_Error with "List_View Legacy arrange depth exhausted";
    end if;
    self.legacy_arrange_depth := self.legacy_arrange_depth + 1;
    begin
      arrange_impl(self, allocated_rect);
    exception
      when others =>
        self.legacy_arrange_depth := self.legacy_arrange_depth - 1;
        raise;
    end;
    self.legacy_arrange_depth := self.legacy_arrange_depth - 1;
  end on_arrange;

  --------------------------------------------------------------------------
  -- Applies a clipping rectangle to mask pixels drawn outside the viewport.
  --------------------------------------------------------------------------
  function item_colors_locked
    (self : in out Object; index : Positive; palette : Guiyom.Theme.Palette)
  return Guiyom.Theme.Item_Colors is
    state : constant Guiyom.Theme.Visual_State :=
      (if not self.is_enabled then Guiyom.Theme.Disabled
       elsif index = self.pressed_index then Guiyom.Theme.Pressed
       elsif index = self.hovered_index then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
  begin
    return Guiyom.Theme.resolve_item_colors
      (palette, state, index = self.selected_index);
  end item_colors_locked;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    phys_h      : constant Guiyom.Coord := self.arranged_item_height;
    scroll_y    : Guiyom.Coord;
    definition  : Guiyom.Theme.Definition;
    theme       : Guiyom.Theme.Palette;
    scale       : Guiyom.Scale_Set;
    selected    : Natural;
    pressed     : Natural;
    hovered     : Natural;
    enabled     : Boolean;
    focus_visible : Boolean;

    procedure draw_item_background (index : Natural) is
      y : Guiyom.Coord;
      surface : constant Guiyom.Widget.Item_Surface_Geometry :=
        Guiyom.Widget.resolve_item_surface
          (Guiyom.Extent(self.width), Guiyom.Extent(phys_h),
           definition.metrics);
      colors : Guiyom.Theme.Item_Colors;
    begin
      if not viewport_row_y (index, phys_h, scroll_y, self.height, y) or else
         surface.bounds.width = 0 or else surface.bounds.height = 0
      then
        return;
      end if;
      colors := item_colors_locked (self, Positive(index), theme);
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Round_Rect,
            rrx => surface.bounds.x, rry => y + surface.bounds.y,
            rrw => surface.bounds.width, rrh => surface.bounds.height,
            rr_radius => Guiyom.Coord(surface.radius),
            rr_fill_color => colors.background,
            rr_border_color => Guiyom.COLOR_TRANSPARENT,
            rr_border_width => 0));
    end draw_item_background;
  begin
    if not self.arrangement_available or else not self.is_visible then
      return;
    end if;

    require_positive_item_height (phys_h);

    scroll_y   := self.v_scroll.get_offset;
    definition := self.get_theme;
    theme      := definition.palette;
    scale      := self.get_scales;

    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    selected := self.selected_index;
    enabled  := self.is_enabled;
    pressed  := (if enabled then self.pressed_index else 0);
    hovered  := (if enabled then self.hovered_index else 0);
    focus_visible :=
      enabled and then Guiyom.Widget.Object(self).is_focus_visible;

    -- One bounded, opaque viewport fill; rows add only transient surfaces.
    if self.width > 0 and then self.height > 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action         => Guiyom.Render_Commands.Rect,
            rx             => 0, ry => 0,
            rw             => self.width, rh => self.height,
            r_fill_color   => theme.view_background,
            r_border_color => Guiyom.COLOR_TRANSPARENT,
            r_border_width => 0));
    end if;

    if focus_visible then
      declare
        requested_ring_stroke : constant Guiyom.Extent :=
          Guiyom.Widget.to_physical_extent
            (definition.metrics.focus_ring_width, scale.display_scale);
      begin
        if self.width > 0 and then
           self.height > 0 and then
           requested_ring_stroke > 0
        then
          declare
            ring_offset : constant Guiyom.Extent :=
              Guiyom.Widget.to_physical_extent
                (definition.metrics.focus_ring_offset, scale.display_scale);
            ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
              ((0, 0, self.width, self.height), ring_offset);
            half_minor : constant Guiyom.Extent :=
              Guiyom.Extent'min (ring.width, ring.height) / 2;
            ring_radius : constant Guiyom.Extent :=
              0;
            ring_stroke : constant Guiyom.Extent :=
              Guiyom.Extent'min (requested_ring_stroke, half_minor);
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
      end;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Clip_Rect,
          cx     => 0,
          cy     => 0,
          cw     => self.width,
          ch     => self.height));

    if hovered /= selected and then hovered /= pressed then
      draw_item_background (hovered);
    end if;
    draw_item_background (selected);
    if pressed /= selected then
      draw_item_background (pressed);
    end if;

    -- Renders solely the localized components marked as visible.
    self.draw_visible_children (batch, clip_to_allocation => True);

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end on_draw;

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    token : Guiyom.Widget.Lock_Token;
    admitted : Boolean;
  begin
    self.acquire (token);
    begin
      admitted :=
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.arrangement_available;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if not admitted then return; end if;

    if ev.wheel.delta_y /= 0 then
      -- Discrete wheel lines preserve the three-row policy. Precise native
      -- distance already uses Widget coordinates and must not be scaled again.
      case ev.wheel.unit is
        when Guiyom.Events.Scroll_Lines =>
          self.v_scroll.move_lines (wheel_line_count (ev.wheel.delta_y));
        when Guiyom.Events.Logical_Distance =>
          self.v_scroll.move_distance (ev.wheel.delta_y);
      end case;
    end if;
  end on_mouse_wheel;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    index   : constant Natural :=
      item_index_at_viewport_y (self, ev.motion.y);
    changed : Boolean := False;
    admitted : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      admitted :=
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.adapter /= null and then self.arrangement_available;
      if admitted and then self.hovered_index /= index then
        self.hovered_index := index;
        changed            := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if admitted and then changed then
      self.repaint;
    end if;
  end on_mouse_motion;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    locked           : Boolean := False;
    index            : Natural;
    admitted         : Boolean := False;
    token            : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      return;
    end if;

    index := item_index_at_viewport_y (self, ev.button.y);

    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, pointer_current);
    locked := pointer_current;
    if not pointer_current then return; end if;
    begin
      if not self.arrangement_available then
        locked := False;
        Guiyom.Widget.release (token);
        return;
      end if;
      if self.is_focusable then
        Guiyom.Widget.request_widget_focus_locked
          (self, self'unchecked_access,
           transition => focus_transition,
           indicator_policy => Guiyom.Widget.Hide_Indicator);
      end if;
      locked := False;
      Guiyom.Widget.release (token);
      Guiyom.Widget.complete_focus_transition (focus_transition);
      Guiyom.Widget.acquire_pointer_context
        (self, pointer_context, token, pointer_current);
      locked := pointer_current;
      if not pointer_current then return; end if;
      admitted :=
        Guiyom.Widget.pointer_context_current_locked
          (self, pointer_context) and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.adapter /= null and then self.arrangement_available;
      if admitted then
        self.pressed_index := index;
      end if;
    exception
      when others =>
        if locked then
          locked := False;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
    if locked then
      locked := False;
      Guiyom.Widget.release (token);
    end if;

    if admitted then
      self.repaint;
    end if;
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others => null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    index    : Natural;
    pressed  : Natural := 0;
    admitted : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      return;
    end if;

    index := item_index_at_viewport_y (self, ev.button.y);

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      admitted :=
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        self.adapter /= null and then self.arrangement_available;
      if admitted then
        pressed            := self.pressed_index;
        self.pressed_index := 0;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not admitted then
      return;
    end if;

    if index /= 0 and then index = pressed then
      self.set_selected_index (index);

      -- Selection notification is explicitly reentrant and may destroy the
      -- List_View.  Activation is a new logical callback admission, so a fresh
      -- retain_live must succeed after the selection callback returns.
      if Guiyom.Widget.retain_live (self_ref) then
        begin
          -- Selection callbacks may retire the original release claim without
          -- destroying this retained List_View, or leave arrangement unavailable.
          -- Activation still belongs to that exact incoming pointer context.
          self.acquire (token);
          begin
            admitted :=
              self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
              self.arrangement_available and then
              Guiyom.Widget.pointer_context_current_locked
                (self, pointer_context);
          exception
            when others => Guiyom.Widget.release (token); raise;
          end;
          Guiyom.Widget.release (token);
          if admitted then
            Guiyom.Widget.List_View.Object'class(self).on_item_activated (index);
          end if;
        exception
          when others =>
            Guiyom.Widget.release_live (self_ref);
            raise;
        end;

        Guiyom.Widget.release_live (self_ref);
      end if;
    else
      self.repaint;
    end if;
  end on_button_release;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    adapter : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    count : Natural := 0;
    index : Natural := 0;
    admitted : Boolean := False;
    accepted : Boolean;
    token : Guiyom.Widget.Lock_Token;
    context : Guiyom.Widget.Focus_Context;
  begin
    if ev.key.logical_key.standard not in Guiyom.Events.Standard_Up |
      Guiyom.Events.Standard_Down | Guiyom.Events.Standard_Home |
      Guiyom.Events.Standard_End
    then
      return;
    end if;
    self.acquire (token);
    begin
      admitted := self.arrangement_available;
      context := (target => self'unchecked_access,
                  revision => Guiyom.Widget.Object(self).focus_revision,
                  focused => Guiyom.Widget.Object(self).is_focused);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if not admitted or else not context.focused then return; end if;

    retain_adapter_snapshot (self, adapter, adapter_retained);
    if not adapter_retained then return; end if;
    begin
      count := adapter.get_item_count;
      self.acquire (token);
      begin
        admitted := self.adapter = adapter and then
          self.arrangement_available and then
          Guiyom.Widget.focus_context_current_locked (self, context);
        if admitted then index := self.selected_index; end if;
      exception
        when others => Guiyom.Widget.release (token); raise;
      end;
      Guiyom.Widget.release (token);
    exception
      when others =>
        release_adapter_snapshot (adapter, adapter_retained'access);
        raise;
    end;
    release_adapter_snapshot (adapter, adapter_retained'access);
    if not admitted or else count = 0 then return; end if;

    case ev.key.logical_key.standard is
      when Guiyom.Events.Standard_Up =>
        if index > 1 then index := index - 1;
        elsif index = 0 then index := 1; end if;
      when Guiyom.Events.Standard_Down =>
        if index = 0 then index := 1;
        elsif index < count then index := index + 1; end if;
      when Guiyom.Events.Standard_Home => index := 1;
      when Guiyom.Events.Standard_End => index := count;
      when others => null;
    end case;
    apply_selection_request
      (self, index, reject_invalid => True, accepted => accepted,
       keyboard_context => context);
  end on_key_press;

  procedure reset_pointer_state (self : in out Object; context : Guiyom.Widget.Pointer_Context)
  is
    changed : Boolean := False;
    current : Boolean;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context(self, context, token, current);
    if not current then return; end if;
    begin
      changed := self.pressed_index /= 0 or else self.hovered_index /= 0;
      self.pressed_index := 0;
      self.hovered_index := 0;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end reset_pointer_state;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pragma unreferenced (ev);
  begin
    reset_pointer_state (self, pointer_context);
  end on_mouse_leave;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.pressed_index /= 0 or self.hovered_index /= 0;
      self.pressed_index := 0;
      self.hovered_index := 0;
    end if;
  end on_input_retired_locked;

  overriding procedure on_destroying (self : in out Object)
  is
    result : Guiyom.Widget.Scroll.Close_Result;
  begin
    self.v_scroll.close_observers (result);
  end on_destroying;

  overriding function owned_resources_ready_for_finalize
    (self : in out Object) return Boolean
  is
    use type Guiyom.Widget.Scroll.Close_Result;
    result : Guiyom.Widget.Scroll.Close_Result;
  begin
    self.v_scroll.close_observers (result);
    return result = Guiyom.Widget.Scroll.Completed;
  end owned_resources_ready_for_finalize;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    token   : Guiyom.Widget.Lock_Token;
    adapter : Guiyom.Adapters.List_Adapter_Access := null;
  begin
    self.acquire (token);
    begin
      adapter      := self.adapter;
      self.adapter := null;
      self.pool.clear;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      if adapter /= null then
        adapter.all.release;
        adapter := null;
      end if;
    exception
      when others =>
        if adapter /= null then
          self.acquire (token);
          begin
            self.adapter := adapter;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
  end on_finalize_owned_resources;

  -- Selection API
  procedure apply_selection_request
    (self           : in out Object;
     index          : Natural;
     reject_invalid : Boolean;
     accepted       : out Boolean;
     keyboard_context : Guiyom.Widget.Focus_Context :=
       Guiyom.Widget.NO_FOCUS_CONTEXT)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    adapter          : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    self_retained    : Boolean := False;
    committed_index  : Natural := 0;
    visibility_height : Guiyom.Coord := 1;
    visibility_state  : Guiyom.Widget.Scroll.Snapshot;
    visibility_admitted : Boolean := False;
    changed          : Boolean := False;
    admitted         : Boolean := False;
    count            : Natural := 0;
    selection_change : Guiyom.Protocol.Indexed_Selection.Change_Kind;
    token            : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;

    function selection_target_live return Boolean is
      live : Boolean;
      lease : Guiyom.Widget.Lock_Token;
    begin
      self.acquire (lease);
      begin
        live := self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
      exception
        when others => Guiyom.Widget.release (lease); raise;
      end;
      Guiyom.Widget.release (lease);
      return live;
    end selection_target_live;
  begin
    accepted := False;
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "List_View selection requires an Alive widget.";
    end if;

    begin
      retain_adapter_snapshot (self, adapter, adapter_retained);
      if not adapter_retained then
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
        return;
      end if;

      count := adapter.get_item_count;
      if reject_invalid and then index > count then
        release_adapter_snapshot (adapter, adapter_retained'access);
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
        return;
      end if;

      self.acquire (token);
      begin
        admitted :=
          self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          self.adapter = adapter and then
          (keyboard_context.target = null or else
           (self.arrangement_available and then
            keyboard_context.focused and then count > 0 and then
            Guiyom.Widget.focus_context_current_locked
              (self, keyboard_context)));
        if admitted then
          declare
            selected : Natural := self.selected_index;
          begin
            Guiyom.Protocol.Indexed_Selection.commit_request_locked
              (selection  => selected,
               item_count => count,
               requested  => index,
               change     => selection_change);
            if keyboard_context.target /= null then
              Guiyom.Widget.request_widget_focus_locked
                (self, self_ref, transition, only_if_current => True);
            end if;
            if self.selected_index /= selected then
              Guiyom.Widget.advance_layout_revision_locked (self);
            end if;
            self.selected_index := selected;
            committed_index     := selected;
            changed             :=
              selection_change =
                Guiyom.Protocol.Indexed_Selection.Semantic_Change;
            if changed then
              self.selection_visibility_pending := True;
            end if;
            accepted := True;
          end;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      release_adapter_snapshot (adapter, adapter_retained'access);

      if admitted and then changed then
        -- Adapter.release is a virtual callback too. Revalidate after it and
        -- capture active row height plus Scroll geometry under one exact LCBS.
        self.acquire (token);
        begin
          admitted :=
            self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
          visibility_admitted :=
            admitted and then self.arrangement_available and then
            self.selected_index = committed_index;
          if visibility_admitted then
            visibility_height := self.arranged_item_height;
            visibility_state  := self.v_scroll.get_snapshot;
          end if;
        exception
          when others => Guiyom.Widget.release (token); raise;
        end;
        Guiyom.Widget.release (token);

        if visibility_admitted then
          -- Compute from immutable values and notify Scroll observers outside
          -- this operation's boundary. A racing arrange may supersede them.
          declare
            target : constant Guiyom.Coord := visible_offset
              (committed_index, visibility_height, visibility_state);
          begin
            if target /= Guiyom.Coord(visibility_state.offset) then
              self.v_scroll.set_offset (target);
            end if;
          end;

          self.acquire (token);
          begin
            admitted :=
              self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
            if admitted then
              declare
                current : constant Guiyom.Widget.Scroll.Snapshot :=
                  self.v_scroll.get_snapshot;
                requested_height : constant Guiyom.Coord :=
                  effective_item_height_locked (self);
              begin
                Guiyom.Widget.advance_layout_revision_locked (self);
                self.selection_visibility_pending :=
                  not self.arrangement_available or else
                  self.selected_index /= committed_index or else
                  self.arranged_item_height /= visibility_height or else
                  requested_height /= self.arranged_item_height or else
                  current.viewport_extent /= visibility_state.viewport_extent or else
                  current.content_extent /= visibility_state.content_extent or else
                  current.viewport_extent = 0;
                -- Offset-only changes are deliberately excluded: a newer wheel
                -- gesture must not be replaced by another selection scroll.
              end;
            end if;
          exception
            when others => Guiyom.Widget.release (token); raise;
          end;
          Guiyom.Widget.release (token);
        end if;

        if admitted then
          self.invalidate_layout;
          if selection_target_live then
            self.repaint;
          end if;
          if selection_target_live then
            notify_selection_changed (self);
          end if;
        end if;
      end if;

      Guiyom.Widget.complete_focus_transition (transition);

      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when failure : others =>
        declare
          saved : Ada.Exceptions.Exception_Occurrence;
          cleanup_failures : Guiyom.Widget.Focus_Failure_Summary;
        begin
          Ada.Exceptions.Save_Occurrence (saved, failure);
          Guiyom.Widget.complete_focus_transition
            (transition, suppress_failure => True);
          if adapter_retained then
            begin
              release_adapter_snapshot (adapter, adapter_retained'access);
            exception
              when cleanup_failure : others =>
                Guiyom.Widget.note_focus_failure
                  (cleanup_failures, Guiyom.Widget.Focus_Hold_Release,
                   cleanup_failure);
            end;
          end if;
          if self_retained then
            self_retained := False;
            begin
              Guiyom.Widget.release_live (self_ref);
            exception
              when cleanup_failure : others =>
                Guiyom.Widget.note_focus_failure
                  (cleanup_failures, Guiyom.Widget.Focus_Hold_Release,
                   cleanup_failure);
            end;
          end if;
          Guiyom.Widget.report_focus_failures (cleanup_failures);
          Ada.Exceptions.Reraise_Occurrence (saved);
        end;
    end;
  end apply_selection_request;

  procedure set_selected_index
    (self  : in out Object;
     index : Natural)
  is
    accepted : Boolean;
  begin
    apply_selection_request
      (self, index, reject_invalid => False, accepted => accepted);
  end set_selected_index;

  function try_set_selected_index
    (self  : in out Object;
     index : Natural) return Boolean
  is
    accepted : Boolean;
  begin
    apply_selection_request
      (self, index, reject_invalid => True, accepted => accepted);
    return accepted;
  end try_set_selected_index;

  function get_selected_index (self : in out Object) return Natural
  is
    index : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      index := self.selected_index;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return index;
  end get_selected_index;

  function visible_offset
    (index       : Natural;
     item_height : Guiyom.Coord;
     state       : Guiyom.Widget.Scroll.Snapshot) return Guiyom.Coord
  is
    item_top    : Guiyom.Extent;
    item_bottom : Guiyom.Extent;
    page_bottom : Guiyom.Extent;
  begin
    require_positive_item_height (item_height);
    if index = 0 or else state.viewport_extent = 0 then
      return Guiyom.Coord(state.offset);
    end if;

    item_top    := row_top (index, item_height);
    item_bottom := Guiyom.Widget.saturating_add
      (item_top, Guiyom.Extent(item_height));
    page_bottom := Guiyom.Widget.saturating_add
      (state.offset, state.viewport_extent);

    if Guiyom.Extent(item_height) > state.viewport_extent then
      -- A tall selected row cannot fit. Align its leading edge once instead of
      -- alternating between its top and bottom on repeated visibility requests.
      -- Ordinary wheel scrolling remains free to expose the remainder.
      return Guiyom.Coord(item_top);
    elsif item_top < state.offset then
      return Guiyom.Coord(item_top);
    elsif item_bottom > page_bottom then
      return Guiyom.Coord(item_bottom - state.viewport_extent);
    end if;
    return Guiyom.Coord(state.offset);
  end visible_offset;

  procedure ensure_visible
    (self        : in out Object;
     index       : Natural;
     item_height : Guiyom.Coord)
  is
    state : constant Guiyom.Widget.Scroll.Snapshot :=
      self.v_scroll.get_snapshot;
    target : constant Guiyom.Coord := visible_offset (index, item_height, state);
  begin
    -- A no-op computed from a snapshot must not overwrite newer scrolling.
    if target /= Guiyom.Coord(state.offset) then
      self.v_scroll.set_offset (target);
    end if;
  end ensure_visible;

  procedure reload (self : in out Object)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    adapter          : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    self_retained    : Boolean := False;
    count             : Natural := 0;
    selection_changed : Boolean := False;
    admitted          : Boolean := False;
    selection_change  : Guiyom.Protocol.Indexed_Selection.Change_Kind;
    token             : Guiyom.Widget.Lock_Token;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "List_View reload requires an Alive widget.";
    end if;

    begin
      retain_adapter_snapshot (self, adapter, adapter_retained);
      if not adapter_retained then
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
        return;
      end if;

      count := adapter.get_item_count;

      self.acquire (token);
      begin
        admitted :=
          self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          self.adapter = adapter;
        if admitted then
          declare
            selected : Natural := self.selected_index;
          begin
            Guiyom.Protocol.Indexed_Selection.commit_revalidate_locked
              (selection  => selected,
               item_count => count,
               change     => selection_change);
            Guiyom.Widget.advance_layout_revision_locked (self);
            self.selected_index := selected;
            selection_changed   :=
              selection_change =
                Guiyom.Protocol.Indexed_Selection.Semantic_Change;
            self.pressed_index := 0;
            self.hovered_index := 0;
          end;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      release_adapter_snapshot (adapter, adapter_retained'access);

      if admitted then
        self.invalidate_layout;
        self.repaint;

        if selection_changed then
          notify_selection_changed (self);
        end if;
      end if;

      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when others =>
        if adapter_retained then
          release_adapter_snapshot (adapter, adapter_retained'access);
        end if;

        if self_retained then
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        end if;
        raise;
    end;
  end reload;

  procedure items_changed
    (self     : in out Object;
     position : Positive;
     removed  : Natural;
     added    : Natural)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    adapter          : Guiyom.Adapters.List_Adapter_Access := null;
    adapter_retained : aliased Boolean := False;
    self_retained    : Boolean := False;
    count             : Natural := 0;
    splice            : Guiyom.Protocol.Indexed_Items.Splice;
    selection_changed : Boolean := False;
    admitted          : Boolean := False;
    token             : Guiyom.Widget.Lock_Token;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "List_View items_changed requires an Alive widget.";
    end if;

    begin
      retain_adapter_snapshot (self, adapter, adapter_retained);
      if not adapter_retained then
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
        return;
      end if;

      count  := adapter.get_item_count;
      splice := Guiyom.Protocol.Indexed_Items.make_splice
        (after_count   => count,
         position      => position,
         removed_count => removed,
         added_count   => added);

      self.acquire (token);
      begin
        admitted :=
          self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
          self.adapter = adapter;
        if admitted then
          declare
            selected : Natural := self.selected_index;
            selection_change :
              Guiyom.Protocol.Indexed_Selection.Change_Kind;
          begin
            Guiyom.Protocol.Indexed_Selection.commit_splice_locked
              (selection => selected,
               splice    => splice,
               change    => selection_change);

            declare
              pressed : constant
                Guiyom.Protocol.Indexed_Items.Rebase_Result :=
                  Guiyom.Protocol.Indexed_Items.rebase_index
                    (self.pressed_index, splice);
              hovered : constant
                Guiyom.Protocol.Indexed_Items.Rebase_Result :=
                  Guiyom.Protocol.Indexed_Items.rebase_index
                    (self.hovered_index, splice);
            begin
              Guiyom.Widget.advance_layout_revision_locked (self);
              self.selected_index := selected;
              self.pressed_index  := pressed.index;
              self.hovered_index  := hovered.index;
              selection_changed   :=
                selection_change =
                  Guiyom.Protocol.Indexed_Selection.Semantic_Change;
            end;
          end;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      release_adapter_snapshot (adapter, adapter_retained'access);

      if admitted then
        self.invalidate_layout;
        self.repaint;

        if selection_changed then
          notify_selection_changed (self);
        end if;
      end if;

      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when others =>
        if adapter_retained then
          release_adapter_snapshot (adapter, adapter_retained'access);
        end if;

        if self_retained then
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        end if;
        raise;
    end;
  end items_changed;

end Guiyom.Widget.List_View;
