-- ============================================================================
-- guiyom-widget-combo_box.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Fonts;
with Guiyom.Session;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.List_View;
with Guiyom.Widget.List_View.Presentation;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Protocol.Indexed_Selection;

package body Guiyom.Widget.Combo_Box is

  use type Guiyom.Widget.List_View.List_View_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Ada.Containers.Count_Type;
  use type Clair.Status.Code;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Protocol.Indexed_Selection.Change_Kind;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Widget.Window.Handle;
  use type Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;

  POPUP_ITEM_HEIGHT : constant Guiyom.Coord := 32;
  POPUP_MAX_HEIGHT  : constant Guiyom.Coord := 200;
  POPUP_ITEM_HORIZONTAL_PADDING : constant Guiyom.Coord := 12;

  CONTROL_MIN_HEIGHT : constant Guiyom.Coord := 32;
  ARROW_AREA_WIDTH   : constant Guiyom.Coord := 24;
  INDICATOR_SIZE     : constant Guiyom.Coord := 8;
  INDICATOR_RADIUS   : constant Guiyom.Coord := 2;

  function clamped_radius
    (requested : Guiyom.Extent;
     width     : Guiyom.Extent;
     height    : Guiyom.Extent) return Guiyom.Extent
  is
    limit : constant Guiyom.Extent :=
      Guiyom.Extent'min (width, height) / 2;
  begin
    return Guiyom.Extent'min (requested, limit);
  end clamped_radius;

  type Combo_Item is new Guiyom.Widget.Object with record
    index : Positive := 1;
    owner : Combo_Box_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
  end record;

  overriding function on_measure
    (self        : in out Combo_Item;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Combo_Item;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Combo_Item;
     batch : in out Guiyom.Render_Commands.Batch);

  type Combo_Item_Access is access all Combo_Item'class;

  overriding function on_measure
    (self        : in out Combo_Item;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    pad_x      : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Extent(POPUP_ITEM_HORIZONTAL_PADDING),
         scale.display_scale);
    inset      : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (pad_x, 2);
    height : Guiyom.Extent;
    pad_y : constant Guiyom.Extent := self.get_theme.metrics.control_padding_vertical;
    label_result : Guiyom.Measure_Result;
    preferred_w  : Guiyom.Extent;
  begin
    self.label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, horizontal_inset => inset));
    label_result := self.label.get_measure_result;
    height := Guiyom.Extent'max
      (Guiyom.Extent(POPUP_ITEM_HEIGHT),
       Guiyom.Widget.saturating_add
         (label_result.preferred.height,
          Guiyom.Widget.saturating_multiply (pad_y, 2)));
    preferred_w  := Guiyom.Widget.maximum_or
      (constraints.horizontal,
       Guiyom.Widget.saturating_add
         (inset, label_result.preferred.width));

    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (inset, label_result.minimum.width),
          height => height),
       preferred =>
         (width => Guiyom.Extent'max
            (Guiyom.Widget.saturating_add
               (inset, label_result.minimum.width),
             preferred_w),
          height => height));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Combo_Item;
     allocated_rect : Guiyom.Rect)
  is
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    pad_x      : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Extent(POPUP_ITEM_HORIZONTAL_PADDING),
         scale.display_scale);
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (pad_x, 2);
    label_width : constant Guiyom.Extent :=
      allocated_width - Guiyom.Extent'min (allocated_width, inset);
  begin
    self.label.arrange
      ((x      => Guiyom.Coord(pad_x),
        y      => 0,
        width  => Guiyom.Coord(label_width),
        height => allocated_rect.height));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Combo_Item;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    parent : constant Guiyom.Widget.Widget_Access := self.get_parent;
    colors : Guiyom.Theme.Item_Colors;
  begin
    if parent = null or else
       parent.all not in Guiyom.Widget.List_View.Object'class
    then
      raise Program_Error with "Combo item has no containing List";
    end if;
    colors := Guiyom.Widget.List_View.Presentation.item_colors
      (Guiyom.Widget.List_View.Object'class(parent.all), self.index);
    Guiyom.Widget.Label.Presentation.set_owned_text_color
      (self.label.all, colors.foreground);
    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Translate,
          tx     => self.label.get_x,
          ty     => self.label.get_y));
    self.label.draw (batch);
    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end on_draw;

  type Preparation_Phase is (Pending, Prepared, Ready, Failed);

  -- Only measurement dependencies participate. Palette/display-only changes
  -- do not cause a new scan of all item text.
  type Preparation_Key is record
    boundary : Guiyom.Widget.Widget_Access := null;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    content_revision : Interfaces.Unsigned_64 := 0;
    count : Natural := 0;
    anchor_width : Guiyom.Coord := 0;
    minimum_width : Guiyom.Coord := 0;
    maximum_width : Guiyom.Coord := 0;
    horizontal_inset : Guiyom.Extent := 0;
    font : Guiyom.Fonts.Description;
    padding : Guiyom.Extent := 0;
  end record;

  type Preparation_Work;
  type Preparation_Work_Access is access all Preparation_Work;

  type Combo_Popup is new Guiyom.Widget.Object with record
    owner : Combo_Box_Access := null;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    placeholder : Guiyom.Widget.Label.Label_Access := null;
    -- Window supplies the anchor floor and client cap. Arranged popup width
    -- is a result, never a new preparation input.
    minimum_width : Guiyom.Coord := 0;
    maximum_width : Guiyom.Coord := 0;
    target_width : Guiyom.Coord := 0;
    target_height : Guiyom.Coord := POPUP_ITEM_HEIGHT;
    row_height : Guiyom.Coord := POPUP_ITEM_HEIGHT;
    phase : Preparation_Phase := Pending;
    key : Preparation_Key;
    key_valid : Boolean := False;
    demand : Interfaces.Unsigned_64 := 0;
    in_flight : Boolean := False;
    work_demand : Interfaces.Unsigned_64 := 0;
    -- Caller-owned until Session transfer. Failed local cleanup retains this
    -- exact slot; finalization never retries ambiguous destruction.
    unpublished_work : Preparation_Work_Access := null;
    unpublished_failed : Boolean := False;
  end record;

  type Combo_List_View is new Guiyom.Widget.List_View.Object with record
    owner : Combo_Box_Access := null;
  end record;

  type Combo_List_View_Access is access all Combo_List_View'class;

  overriding procedure on_item_activated
    (self  : in out Combo_List_View;
     index : Natural);

  overriding function on_measure
    (self        : in out Combo_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self           : in out Combo_Popup;
     allocated_rect : Guiyom.Rect);
  overriding procedure on_draw
    (self  : in out Combo_Popup;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_destroying (self : in out Combo_Popup);
  overriding function owned_resources_ready_for_finalize
    (self : in out Combo_Popup) return Boolean;

  type Combo_Popup_Access is access all Combo_Popup'class;

  procedure synchronize_preparation (self : in out Combo_Popup'Class);

  procedure popup_after_layout
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup, owner : not null Guiyom.Widget.Widget_Access;
     id : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision);

  type Measurement_Pass is (Natural_Width, Wrapped_Height);

  -- One current item, one scratch Layout and one provider share per admitted
  -- popup. Byte copying is resumable; a complete native shape is deliberately
  -- nonpreemptible and has no new string-size restriction.
  type Preparation_Work is limited new
    Guiyom.Session_Internals.Blocking_Work_Item with record
    context : Guiyom.Session.Context_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    popup : Combo_Popup_Access := null;
    owner : Combo_Box_Access := null;
    id : Guiyom.Widget.Window.Presentation.Overlay_Id :=
      Guiyom.Widget.Window.Presentation.NULL_OVERLAY_ID;
    revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    demand : Interfaces.Unsigned_64 := 0;
    key : Preparation_Key;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    provider_acquired : Boolean := False;
    layout : Guiyom.Text_Layout.Layout_Access := null;
    text : Ada.Strings.Unbounded.Unbounded_String;
    item_index : Positive := 1;
    copied : Natural := 0;
    pass : Measurement_Pass := Natural_Width;
    width : Guiyom.Coord := 0;
    height : Guiyom.Coord := POPUP_ITEM_HEIGHT;
    more : Boolean := False;
    uncertain : Boolean := False;
    uncertain_hold : Guiyom.Widget.Widget_Access := null;
    authority_uncertain : Boolean := False;
  end record;
  overriding procedure run_blocking (self : in out Preparation_Work);
  overriding procedure query_blocking_continuation
    (self : Preparation_Work; pending : in out Boolean);
  overriding procedure cancel_blocking_continuation
    (self : in out Preparation_Work);
  procedure Free_Preparation_Work is new Ada.Unchecked_Deallocation
    (Preparation_Work, Preparation_Work_Access);

  procedure require_ready_locked (self : in out Object'class) is
  begin
    Guiyom.Protocol.Widget_Initialization.require_initialized_locked
      (self.init_state);

    if Guiyom.Widget.Object(self).lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with "Combo_Box requires an Alive widget.";
    elsif self.items = null or else self.inner_label = null then
      raise Program_Error with
        "Combo_Box initialized resources are not published.";
    end if;
  end require_ready_locked;

  procedure notify_selection_changed (self : in out Object'class)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    if not Guiyom.Widget.retain_live (self_ref) then
      raise Program_Error with
        "Combo_Box selection notification requires an Alive widget.";
    end if;

    begin
      self.on_selection_changed;
    exception
      when others =>
        Guiyom.Widget.release_live (self_ref);
        raise;
    end;

    Guiyom.Widget.release_live (self_ref);
  end notify_selection_changed;

  procedure apply_popup_publication_state_locked
    (self    : in out Object'class;
     window  : Guiyom.Widget.Window.Handle;
     state   : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
     request : Interfaces.Unsigned_64;
     changed : out Boolean) is
  begin
    changed := False;

    if Guiyom.Widget.Object(self).lifecycle_state /=
         Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      return;
    end if;

    -- Within one Window, publication revision is authoritative regardless of
    -- caller scheduling.  Across reparenting, request order prevents a stale
    -- snapshot from the prior Window from overwriting a later reconciliation.
    if self.popup_window = window then
      if state.revision > self.popup_publication_revision or else
         (state.revision = self.popup_publication_revision and then
          not state.is_current_owner)
      then
        changed := self.is_expanded /= state.is_current_owner;
        if state.is_current_owner then
          self.popup_publication_revision := state.revision;
          self.is_expanded                := True;
        else
          self.popup_window               := Guiyom.Widget.Window.NULL_HANDLE;
          self.popup_publication_revision :=
            Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
          self.is_expanded := False;
        end if;
      end if;
    elsif request > self.popup_sync_applied then
      changed := self.is_expanded /= state.is_current_owner;
      if state.is_current_owner then
        self.popup_window               := window;
        self.popup_publication_revision := state.revision;
        self.is_expanded                := True;
      else
        self.popup_window               := Guiyom.Widget.Window.NULL_HANDLE;
        self.popup_publication_revision :=
          Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
        self.is_expanded := False;
      end if;
    end if;

    if request > self.popup_sync_applied then
      self.popup_sync_applied := request;
    end if;
  end apply_popup_publication_state_locked;

  procedure reconcile_popup_state_if_alive
    (self                     : in out Object'class;
     repaint                  : Boolean := False;
     publication_window       : Guiyom.Widget.Window.Handle :=
       Guiyom.Widget.Window.NULL_HANDLE;
     allow_unavailable_window : Boolean := False)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State :=
      (revision => Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION,
       is_current_owner => False);
    expected_revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    state_available : Boolean := True;
    token    : Guiyom.Widget.Lock_Token;
    request  : Interfaces.Unsigned_64 := 0;
    admitted : Boolean := False;
    changed  : Boolean := False;
    retained_for_repaint : Boolean := False;
  begin
    self.acquire (token);
    begin
      if Guiyom.Widget.Object(self).lifecycle_state =
           Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        if self.popup_sync_request = Interfaces.Unsigned_64'last then
          raise Program_Error with
            "Combo_Box popup reconciliation request space exhausted";
        end if;

        self.popup_sync_request := Interfaces.Unsigned_64'succ
          (self.popup_sync_request);
        request  := self.popup_sync_request;
        admitted := True;

        if not publication_window.is_null then
          window := publication_window;
          if self.popup_window = publication_window then
            expected_revision := self.popup_publication_revision;
          end if;
        elsif not self.popup_window.is_null then
          window            := self.popup_window;
          expected_revision := self.popup_publication_revision;
        end if;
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

    if window.is_null then
      window := Guiyom.Widget.Window.find_owning_window (self_ref);
    end if;
    if not window.is_null then
      if allow_unavailable_window then
        Guiyom.Widget.Window.Presentation.try_get_popup_publication_state
          (window, self_ref, state, state_available);
        if not state_available then
          -- An unavailable stored Window is already retiring.  Preserve the
          -- captured revision so a stale observation cannot clear a newer
          -- capability that raced this finalizer.
          state :=
            (revision         => expected_revision,
             is_current_owner => False);
        end if;
      else
        state := Guiyom.Widget.Window.Presentation.get_popup_publication_state
          (window, self_ref);
      end if;
    end if;

    self.acquire (token);
    begin
      apply_popup_publication_state_locked
        (self, window, state, request, changed);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if repaint and then changed then
      retained_for_repaint := Guiyom.Widget.retain_live (self_ref);
      if retained_for_repaint then
        begin
          self.repaint;
        exception
          when others =>
            Guiyom.Widget.release_live (self_ref);
            raise;
        end;
        Guiyom.Widget.release_live (self_ref);
      end if;
    end if;
  end reconcile_popup_state_if_alive;

  procedure reconcile_popup_owner_if_alive
    (owner                    : Combo_Box_Access;
     publication_may_retire  : Boolean := False) is
  begin
    if owner = null then
      return;
    end if;

    -- Window retains published popup-owner storage through popup cleanup, but
    -- retain_live does not extend logical Alive lifetime.  Reconciliation
    -- therefore performs no owner work after logical destruction.
    reconcile_popup_state_if_alive
      (owner.all,
       allow_unavailable_window => publication_may_retire);
  end reconcile_popup_owner_if_alive;

  procedure close_popup
    (self                   : in out Object'class;
     repaint                : Boolean := True;
     publication_may_retire : Boolean := False)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision :=
      Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if Guiyom.Widget.Object(self).lifecycle_state =
           Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (publication_may_retire and then
          Guiyom.Widget.Object(self).lifecycle_state =
            Guiyom.Protocol.Widget_Lifecycle.Destroying)
      then
        window   := self.popup_window;
        revision := self.popup_publication_revision;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not window.is_null and then
       revision /= Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION
    then
      if publication_may_retire then
        Guiyom.Widget.Window.Presentation.try_hide_popup_if_owned_by
          (window, self_ref, revision);
      else
        Guiyom.Widget.Window.Presentation.hide_popup_if_owned_by
          (window, self_ref, revision);
      end if;
    end if;

    reconcile_popup_state_if_alive
      (self,
       repaint                  => repaint,
       publication_window       => window,
       allow_unavailable_window => publication_may_retire);
  end close_popup;

  procedure apply_selection_request
    (self           : in out Object'class;
     index          : Natural;
     reject_invalid : Boolean;
     accepted       : out Boolean;
     notify_change  : Boolean := True;
     change_result  : access Boolean := null;
     keyboard_context : Guiyom.Widget.Focus_Context :=
       Guiyom.Widget.NO_FOCUS_CONTEXT);

  procedure activate_popup_item
    (self  : in out Object'class;
     index : Natural)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    activation_retained : Boolean := False;
    accepted            : Boolean := False;
    selection_changed   : aliased Boolean := False;

    procedure release_activation_hold
      (error  : out Ada.Exceptions.Exception_Occurrence;
       failed : out Boolean) is
    begin
      failed := False;

      if not activation_retained then
        return;
      end if;

      activation_retained := False;
      begin
        Guiyom.Widget.release_live (self_ref);
      exception
        when cleanup_error : others =>
          Ada.Exceptions.save_occurrence (error, cleanup_error);
          failed := True;
      end;
    end release_activation_hold;
  begin
    if index = 0 then
      return;
    end if;

    activation_retained := Guiyom.Widget.retain_live (self_ref);
    if not activation_retained then
      return;
    end if;

    begin
      begin
        apply_selection_request
          (self,
           index,
           reject_invalid   => False,
           accepted         => accepted,
           notify_change    => False,
           change_result    => selection_changed'access);
      exception
        when error : others =>
          declare
            primary_error : Ada.Exceptions.Exception_Occurrence;
            close_error   : Ada.Exceptions.Exception_Occurrence;
            release_error : Ada.Exceptions.Exception_Occurrence;
            close_failed   : Boolean := False;
            release_failed : Boolean := False;
          begin
            Ada.Exceptions.save_occurrence (primary_error, error);

            -- Selection scheduling may fail after the semantic selection has
            -- committed.  The old popup remains a known cleanup obligation,
            -- so dismiss it before propagating the first causative failure.
            begin
              close_popup (self, repaint => False);
            exception
              when cleanup_error : others =>
                Ada.Exceptions.save_occurrence (close_error, cleanup_error);
                close_failed := True;
            end;

            release_activation_hold (release_error, release_failed);

            if close_failed and then release_failed then
              Ada.Exceptions.raise_exception
                (Ada.Exceptions.exception_identity (primary_error),
                 "Combo_Box activation cleanup failed; primary=" &
                 Ada.Exceptions.exception_name (primary_error) &
                 ", close=" & Ada.Exceptions.exception_name (close_error) &
                 ", release=" &
                 Ada.Exceptions.exception_name (release_error));
            elsif close_failed then
              Ada.Exceptions.raise_exception
                (Ada.Exceptions.exception_identity (primary_error),
                 "Combo_Box activation cleanup failed; primary=" &
                 Ada.Exceptions.exception_name (primary_error) &
                 ", close=" & Ada.Exceptions.exception_name (close_error));
            elsif release_failed then
              Ada.Exceptions.raise_exception
                (Ada.Exceptions.exception_identity (primary_error),
                 "Combo_Box activation cleanup failed; primary=" &
                 Ada.Exceptions.exception_name (primary_error) &
                 ", release=" &
                 Ada.Exceptions.exception_name (release_error));
            end if;

            Ada.Exceptions.reraise_occurrence (primary_error);
          end;
      end;

      if not accepted then
        raise Program_Error with
          "Combo_Box popup activation rejected a validated item index.";
      end if;

      -- Internal state, layout/paint scheduling, and popup dismissal complete
      -- before the semantic callback.  Reentry from the callback therefore
      -- starts from the committed closed-popup state and is never followed by
      -- stale activation work.
      close_popup (self, repaint => False);

      if selection_changed then
        notify_selection_changed (self);
      end if;

      activation_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when error : others =>
        declare
          primary_error : Ada.Exceptions.Exception_Occurrence;
          release_error : Ada.Exceptions.Exception_Occurrence;
          release_failed : Boolean := False;
        begin
          Ada.Exceptions.save_occurrence (primary_error, error);
          release_activation_hold (release_error, release_failed);

          if release_failed then
            Ada.Exceptions.raise_exception
              (Ada.Exceptions.exception_identity (primary_error),
               "Combo_Box activation release failed; primary=" &
               Ada.Exceptions.exception_name (primary_error) &
               ", release=" &
               Ada.Exceptions.exception_name (release_error));
          end if;

          Ada.Exceptions.reraise_occurrence (primary_error);
        end;
    end;
  end activate_popup_item;

  procedure request_focus_from_window (self : in out Object'class)
  is
    window : Guiyom.Widget.Window.Handle;
  begin
    if self.is_focused then
      return;
    end if;

    window := Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access'(self'unchecked_access));
    if not window.is_null then
      window.request_widget_focus
        (Guiyom.Widget.Widget_Access'(self'unchecked_access));
    end if;
  end request_focus_from_window;

  function has_popup_items (self : in out Object'class) return Boolean
  is
    res : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_ready_locked (self);
      res := self.items.length > 0;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return res;
  end has_popup_items;

  function create_popup_list (self : in out Object'class)
  return Combo_List_View_Access
  is
    list : Combo_List_View_Access := null;
  begin
    list       := new Combo_List_View;
    list.owner := self'unchecked_access;
    list.initialize
      (adapter     => self.popup_adapter'unchecked_access,
       item_height => POPUP_ITEM_HEIGHT);
    -- Popup rows are pointer targets, but the Combo_Box remains the keyboard
    -- focus owner so Focus_Out cannot retire the popup before activation.
    list.set_focusable (False);

    return list;
  exception
    when others =>
      if list /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(list);
        begin
          Guiyom.Widget.destroy (widget);
          list := null;
        end;
      end if;

      raise;
  end create_popup_list;

  function create_popup_panel
    (self : in out Object'class;
     list : Combo_List_View_Access) return Combo_Popup_Access
  is
    list_owner : Guiyom.Widget.List_View.List_View_Access :=
      Guiyom.Widget.List_View.List_View_Access(list);
    panel : Combo_Popup_Access := null;
  begin
    panel                           := new Combo_Popup;
    panel.owner                     := self'unchecked_access;
    panel.list                      := list_owner;
    panel.placeholder := Guiyom.Widget.Label.create ("Loading...");
    panel.placeholder.set_hit_test_enabled (False);
    panel.placeholder.set_visible (True);
    panel.add_child (Guiyom.Widget.Widget_Access(panel.placeholder));
    list_owner.set_visible (False);
    panel.set_visible (True);
    panel.add_child (Guiyom.Widget.Widget_Access(list_owner));
    list_owner := null;

    return panel;
  exception
    when others =>
      if panel /= null then
        -- A partially built popup has not been published.  Suppress logical
        -- owner notification while rolling back its private construction.
        panel.owner := null;

        if panel.placeholder /= null then
          declare
            widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(panel.placeholder);
          begin
            Guiyom.Widget.destroy (widget);
            panel.placeholder := Guiyom.Widget.Label.Label_Access(widget);
          end;
        end if;
        if panel.list /= null then
          Guiyom.Widget.List_View.destroy (panel.list);
          list_owner := null;
        end if;

        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(panel);
        begin
          Guiyom.Widget.destroy (widget);
          panel := null;
        end;
      elsif list_owner /= null then
        Guiyom.Widget.List_View.destroy (list_owner);
      end if;

      raise;
  end create_popup_panel;

  function build_popup (self : in out Object'class) return Combo_Popup_Access is
  begin
    return create_popup_panel (self, create_popup_list (self));
  end build_popup;

  procedure show_popup_panel
    (self              : in out Object'class;
     panel             : Combo_Popup_Access;
     publishing_window : in out Guiyom.Widget.Window.Handle)
  is
  begin
    publishing_window :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access'(self'unchecked_access));

    if panel = null then
      raise Program_Error with "Combo_Box popup panel is null.";
    elsif publishing_window.is_null then
      raise Program_Error with "Combo_Box popup requires an owning Window.";
    end if;

    Guiyom.Widget.Window.Presentation.show_popup
      (publishing_window,
       Guiyom.Widget.Widget_Access(panel),
       0,
       0,
       Guiyom.Widget.Widget_Access'(self'unchecked_access),
       follow_owner_layout => True,
       after_layout => popup_after_layout'access);
  end show_popup_panel;

  procedure open_popup_owned (self : in out Object'class)
  is
    popup_panel : Combo_Popup_Access;
    publishing_window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
  begin
    if not has_popup_items (self) then
      return;
    end if;

    request_focus_from_window (self);

    popup_panel := build_popup (self);

    begin
      show_popup_panel (self, popup_panel, publishing_window);
      -- show_popup has returned after the Window ownership linearization.
      -- Drop the construction authority before any fallible mirror/repaint.
      popup_panel := null;
      reconcile_popup_state_if_alive
        (self,
         repaint            => True,
         publication_window => publishing_window);
    exception
      when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
        -- Window has already consumed the panel ownership.  Do not touch the
        -- Window-owned popup through this stale construction access value.
        popup_panel := null;

        -- Preserve the first causative failure.  A later authority query can
        -- reconcile the local mirror without masking this Window failure.
        raise;

      when others =>
        if popup_panel /= null then
          declare
            widget : Guiyom.Widget.Widget_Access
                   := Guiyom.Widget.Widget_Access(popup_panel);
          begin
            popup_panel.owner := null;
            Guiyom.Widget.destroy (widget);
          end;
        end if;

        raise;
    end;
  end open_popup_owned;

  procedure open_popup (self : in out Object'class) is
    owner : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := Guiyom.Widget.retain_live (owner);
  begin
    if not retained then return; end if;
    Guiyom.Widget.settle_pending_input_cleanup (self);
    open_popup_owned (self);
    retained := False;
    Guiyom.Widget.release_live (owner);
  exception
    when failure : others =>
      declare
        saved : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (saved, failure);
        if retained then
          retained := False;
          begin
            Guiyom.Widget.release_live (owner);
          exception
            when others => null;
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (saved);
      end;
  end open_popup;

  overriding procedure on_item_activated
    (self  : in out Combo_List_View;
     index : Natural)
  is
    token : Guiyom.Widget.Lock_Token;
    admitted : Boolean := False;
  begin
    if self.owner = null or else index = 0 then return; end if;
    self.acquire (token);
    begin
      if Guiyom.Widget.Object(self).parent /= null and then Guiyom.Widget.Object(self).parent.all in Combo_Popup'Class then
        declare
          panel : constant Combo_Popup_Access := Combo_Popup_Access(Guiyom.Widget.Object(self).parent);
        begin
          synchronize_preparation (panel.all);
          admitted := panel.phase = Ready and then self.is_visible;
        end;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if admitted then self.owner.activate_popup_item (index); end if;
  end on_item_activated;

  function capture_preparation_key
    (self : in out Combo_Popup'Class;
     key : out Preparation_Key) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    if self.owner = null or else self.cached_lock_target = null then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.owner.all, self.cached_lock_target, token, acquired);
    if not acquired then return False; end if;
    begin
      if Guiyom.Widget.Object(self.owner.all).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
        or else self.owner.items = null
      then
        Guiyom.Widget.release (token);
        return False;
      end if;
      key :=
        (boundary => token.target,
         factory => self.get_text_layout_factory,
         content_revision => self.owner.content_revision,
         count => Natural(self.owner.items.Length),
         anchor_width => self.owner.get_width,
         minimum_width => self.minimum_width,
         maximum_width => self.maximum_width,
         horizontal_inset =>
           2 * Guiyom.Extent(POPUP_ITEM_HORIZONTAL_PADDING),
         font => Guiyom.Fonts.scale_description
           (self.get_theme.typography.default_font,
            self.get_scales.text_scale_factor),
         padding => self.get_theme.metrics.control_padding_vertical);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return True;
  end capture_preparation_key;

  procedure hide_prepared_rows (self : in out Combo_Popup'Class) is
    changed : Boolean;
  begin
    Guiyom.Widget.set_visible_locked
      (Guiyom.Widget.Object(self.list.all), False, changed);
    Guiyom.Widget.set_visible_locked
      (Guiyom.Widget.Object(self.placeholder.all), True, changed);
  end hide_prepared_rows;

  procedure synchronize_preparation (self : in out Combo_Popup'Class)
  is
    key : Preparation_Key;
  begin
    if self.unpublished_failed then
      self.phase := Failed;
      hide_prepared_rows (self);
      return;
    end if;
    if not capture_preparation_key (self, key) then
      self.key_valid := False;
      self.phase := Pending;
      hide_prepared_rows (self);
    elsif not self.key_valid or else self.key /= key then
      if self.demand = Interfaces.Unsigned_64'Last then
        raise Program_Error with "Combo_Box preparation demand exhausted";
      end if;
      self.demand := self.demand + 1;
      self.key := key;
      self.key_valid := True;
      self.phase := Pending;
      self.target_width := self.minimum_width;
      self.target_height := POPUP_ITEM_HEIGHT;
      hide_prepared_rows (self);
      self.placeholder.set_text ("Loading...");
    end if;
  end synchronize_preparation;

  procedure release_work_boundary
    (self : in out Preparation_Work; token : in out Guiyom.Widget.Lock_Token) is
  begin
    self.authority_uncertain := True;
    Guiyom.Widget.release (token);
    self.authority_uncertain := False;
  end release_work_boundary;

  procedure release_work_window
    (self : in out Preparation_Work;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease) is
  begin
    self.authority_uncertain := True;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    self.authority_uncertain := False;
  end release_work_window;

  function publication_current
    (self : Preparation_Work;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     token : Guiyom.Widget.Lock_Token) return Boolean is
  begin
    return Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
      (lease, token, Guiyom.Widget.Widget_Access(self.popup),
       Guiyom.Widget.Widget_Access(self.owner), self.id, self.revision);
  end publication_current;

  function demand_current
    (self : in out Preparation_Work;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     token : Guiyom.Widget.Lock_Token) return Boolean
  is
    key : Preparation_Key;
    constraints : Guiyom.Axis_Constraints;
    current : Boolean;
  begin
    -- Workers observe committed Window geometry, never the old root geometry
    -- while its incoming arrange hook is still in progress.
    Guiyom.Widget.Window.Presentation.capture_root_popup_width_locked
      (lease, token, Guiyom.Widget.Widget_Access(self.popup),
       Guiyom.Widget.Widget_Access(self.owner), self.id, self.revision,
       constraints, current);
    return current and then
      constraints.minimum = Guiyom.Extent(self.key.minimum_width)
      and then constraints.maximum.kind = Guiyom.Finite
      and then constraints.maximum.value =
        Guiyom.Extent(self.key.maximum_width)
      and then self.popup.key_valid and then self.popup.demand = self.demand
      and then self.popup.key = self.key
      and then capture_preparation_key (self.popup.all, key)
      and then key = self.key;
  end demand_current;

  procedure release_measurement (self : in out Preparation_Work) is
    status : Clair.Status.Code;
  begin
    if self.uncertain then
      raise Program_Error with "Combo_Box preparation cleanup is quarantined";
    end if;
    if self.layout /= null then
      self.uncertain := True;
      status := self.key.factory.destroy_layout (self.layout);
      if status /= Clair.Status.OK or else self.layout /= null then
        raise Program_Error with "Combo_Box scratch Layout cleanup failed";
      end if;
      self.uncertain := False;
    end if;
    if self.provider_acquired then
      self.uncertain := True;
      status := self.provider.release;
      if status /= Clair.Status.OK then
        raise Program_Error with "Combo_Box preparation provider release failed";
      end if;
      self.provider_acquired := False;
      self.uncertain := False;
    end if;
    self.text := Ada.Strings.Unbounded.Null_Unbounded_String;
  end release_measurement;

  procedure settle_preparation
    (self : in out Preparation_Work; succeeded : Boolean)
  is
    window : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token, popup_token : Guiyom.Widget.Lock_Token;
    popup_locked : Boolean := False;
    leased, locked : Boolean := False;
    schedule : Boolean := False;
    ignored : Boolean;
  begin
    self.more := False;
    if self.authority_uncertain then
      raise Program_Error with "Combo_Box preparation authority is quarantined";
    end if;
    if self.popup = null or else self.owner = null then return; end if;
    leased := Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (self.context.all, self.identity, window, lease);
    if leased then
      window.acquire (token);
      locked := True;
      -- Work ownership settles independently of result authority. Owner
      -- migration may invalidate publication while this live popup survives.
      Guiyom.Widget.try_acquire_on_boundary
        (self.popup.all, window, popup_token, popup_locked);
      if popup_locked and then not self.authority_uncertain then
        if self.popup.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
          and then self.popup.in_flight
          and then self.popup.work_demand = self.demand
        then
          self.popup.in_flight := False;
          schedule := publication_current (self, lease, token);
        end if;
        popup_locked := False;
        release_work_boundary (self, popup_token);
      end if;
      if schedule then
        if demand_current (self, lease, token) then
          if succeeded then
            self.popup.target_width := self.width;
            self.popup.row_height := self.height;
            self.popup.target_height := Guiyom.Coord'Min
              (POPUP_MAX_HEIGHT, self.height * Guiyom.Coord(self.key.count));
            self.popup.phase := Prepared;
          else
            self.popup.phase := Failed;
            hide_prepared_rows (self.popup.all);
            self.popup.placeholder.set_text ("Items unavailable.");
          end if;
        end if;
      end if;
      locked := False;
      release_work_boundary (self, token);
      if schedule then self.popup.invalidate_layout; end if;
      leased := False;
      release_work_window (self, lease);
    end if;
    if schedule then
      ignored := Guiyom.Session.Widget_Bridge.request_window_visual_opportunity
        (self.context.all, self.identity);
    end if;
  exception
    when failure : others =>
      if popup_locked and then not self.authority_uncertain then
        popup_locked := False;
        begin release_work_boundary (self, popup_token); exception when others => null; end;
      end if;
      if locked and then not self.authority_uncertain then
        locked := False;
        begin release_work_boundary (self, token); exception when others => null; end;
      end if;
      if leased and then not self.authority_uncertain then
        leased := False;
        begin
          release_work_window (self, lease);
        exception when others => null; end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end settle_preparation;

  procedure release_preparation_holds (self : in out Preparation_Work) is
  begin
    if self.uncertain or else self.authority_uncertain then
      raise Program_Error with "Combo_Box preparation retains uncertain ownership";
    end if;
    if self.popup /= null then
      self.uncertain_hold := Guiyom.Widget.Widget_Access(self.popup);
      self.popup := null;
      self.uncertain := True;
      Guiyom.Widget.release_live (self.uncertain_hold);
      self.uncertain_hold := null;
      self.uncertain := False;
    end if;
    if self.owner /= null then
      self.uncertain_hold := Guiyom.Widget.Widget_Access(self.owner);
      self.owner := null;
      self.uncertain := True;
      Guiyom.Widget.release_live (self.uncertain_hold);
      self.uncertain_hold := null;
      self.uncertain := False;
    end if;
  end release_preparation_holds;

  overriding procedure query_blocking_continuation
    (self : Preparation_Work; pending : in out Boolean) is
  begin
    pending := self.more;
  end query_blocking_continuation;

  procedure note_preparation_cleanup_failure (self : Preparation_Work) is
  begin
    Guiyom.Session.Widget_Bridge.note_lifecycle_failure
      (self.context.all, Clair.Status.INTERNAL_ERROR);
  exception
    when others => null; -- Preserve the already captured causative exception.
  end note_preparation_cleanup_failure;

  overriding procedure cancel_blocking_continuation
    (self : in out Preparation_Work)
  is
    failed : Boolean := False;
    primary : Ada.Exceptions.Exception_Occurrence;

    procedure preserve (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if failed then
        note_preparation_cleanup_failure (self);
      else
        Ada.Exceptions.Save_Occurrence (primary, failure);
        failed := True;
      end if;
    end preserve;
  begin
    self.more := False;
    begin release_measurement (self);
    exception when failure : others => preserve (failure); end;
    begin settle_preparation (self, succeeded => False);
    exception when failure : others => preserve (failure); end;
    if not self.uncertain and then not self.authority_uncertain then
      begin release_preparation_holds (self);
      exception when failure : others => preserve (failure); end;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence (primary); end if;
  end cancel_blocking_continuation;

  overriding procedure run_blocking (self : in out Preparation_Work) is
    window : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    leased, locked : Boolean := False;
    current, complete : Boolean := False;
    chunk : String (1 .. 4_096);
    used : Natural := 0;
    status : Clair.Status.Code;
  begin
    self.more := False;
    leased := Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (self.context.all, self.identity, window, lease);
    if leased then
      window.acquire (token);
      locked := True;
      current := publication_current (self, lease, token)
        and then demand_current (self, lease, token);
      if current then
        if not self.provider_acquired then
          if self.key.factory = null then
            raise Program_Error with "Combo_Box preparation has no Layout factory";
          end if;
          self.provider := Guiyom.Text_Layout_Provider.Provider_Access(self.key.factory);
          status := self.provider.acquire;
          if status = Clair.Status.OUT_OF_MEMORY then
            raise Storage_Error with "Combo_Box preparation provider allocation failed";
          elsif status /= Clair.Status.OK then
            raise Program_Error with "Combo_Box preparation provider acquire failed";
          end if;
          self.provider_acquired := True;
        end if;
        declare
          reference : constant String_Vectors.Constant_Reference_Type :=
            self.owner.items.Constant_Reference (self.item_index);
          length : constant Natural :=
            Ada.Strings.Unbounded.Length (reference.Element.all);
        begin
          used := Natural'Min (chunk'Length, length - self.copied);
          if used > 0 then
            chunk (1 .. used) := Ada.Strings.Unbounded.Slice
              (reference.Element.all, self.copied + 1, self.copied + used);
          end if;
          complete := self.copied + used = length;
        end; -- Release container reference before the boundary.
      end if;
      locked := False;
      release_work_boundary (self, token);
      leased := False;
      release_work_window (self, lease);
    end if;
    if not current then
      release_measurement (self);
      settle_preparation (self, succeeded => False);
      release_preparation_holds (self);
      return;
    end if;

    Ada.Strings.Unbounded.Append (self.text, chunk (1 .. used));
    self.copied := self.copied + used;
    if not complete then self.more := True; return; end if;
    if self.layout = null then
      status := self.key.factory.create_layout (self.layout);
      if status = Clair.Status.OUT_OF_MEMORY then
        raise Storage_Error with "Combo_Box scratch Layout allocation failed";
      elsif status /= Clair.Status.OK or else self.layout = null then
        raise Program_Error with "Combo_Box scratch Layout creation failed";
      end if;
      self.layout.set_font_description (self.key.font);
      if self.pass = Natural_Width then
        self.layout.set_max_width (-1);
        self.layout.set_wrap_mode (Guiyom.Text_Layout.None);
      else
        self.layout.set_max_width
          (self.width - Guiyom.Coord(Guiyom.Extent'Min
             (Guiyom.Extent(self.width), self.key.horizontal_inset)));
        self.layout.set_wrap_mode (Guiyom.Text_Layout.Word);
      end if;
    end if;
    self.layout.set_text (Ada.Strings.Unbounded.To_String (self.text));
    declare
      extents : constant Guiyom.Text_Layout.Extents := self.layout.get_extents;
      height : Guiyom.Extent;
    begin
      if extents.width < 0 or else extents.height < 0 then
        raise Program_Error with "Combo_Box text Layout returned negative extents";
      end if;
      if self.pass = Natural_Width then
        -- Only this aggregate may saturate. Provider intrinsic conversion
        -- failures remain failures and never become an anchor-width fallback.
        self.width := Guiyom.Coord'Max
          (self.width,
           Guiyom.Coord(Guiyom.Extent'Min
             (Guiyom.Extent(self.key.maximum_width),
              Guiyom.Widget.saturating_add
                (Guiyom.Extent(extents.width), self.key.horizontal_inset))));
      else
        if self.key.padding >
          (Guiyom.Extent'Last - Guiyom.Extent(extents.height)) / 2
        then
          raise Constraint_Error with
            "Combo_Box row height exceeds logical range";
        end if;
        height := Guiyom.Extent(extents.height) + 2 * self.key.padding;
        self.height := Guiyom.Coord'Max (self.height, Guiyom.Coord(height));
      end if;
    end;
    self.text := Ada.Strings.Unbounded.Null_Unbounded_String;
    self.copied := 0;
    if self.pass = Natural_Width and then
      (self.width = self.key.maximum_width or else
       self.item_index = self.key.count)
    then
      -- Width is now final for this demand. Reuse the same scratch Layout
      -- and start a finite second pass; no per-item result is retained.
      self.pass := Wrapped_Height;
      self.item_index := 1;
      self.layout.set_max_width
        (self.width - Guiyom.Coord(Guiyom.Extent'Min
           (Guiyom.Extent(self.width), self.key.horizontal_inset)));
      self.layout.set_wrap_mode (Guiyom.Text_Layout.Word);
      self.more := True;
      return;
    end if;
    if self.item_index < self.key.count then
      self.item_index := self.item_index + 1;
      self.more := True;
      return;
    end if;
    if Guiyom.Extent(self.key.count) >
      Guiyom.Extent'Last / Guiyom.Extent(self.height)
    then
      raise Constraint_Error with "Combo_Box content height exceeds logical range";
    end if;
    release_measurement (self);
    settle_preparation (self, succeeded => True);
    release_preparation_holds (self);
  exception
    when failure : others =>
      if locked and then not self.authority_uncertain then
        locked := False;
        begin release_work_boundary (self, token); exception when others => null; end;
      end if;
      if leased and then not self.authority_uncertain then
        leased := False;
        begin
          release_work_window (self, lease);
        exception when others => null; end;
      end if;
      if self.authority_uncertain then
        Ada.Exceptions.Reraise_Occurrence (failure);
      end if;
      -- Preserve the shaping/admission cause; a destructive cleanup failure
      -- marks exact ownership uncertain for the Session quarantine path.
      begin settle_preparation (self, succeeded => False);
      exception when others => note_preparation_cleanup_failure (self); end;
      begin release_measurement (self);
      exception when others => note_preparation_cleanup_failure (self); end;
      if not self.uncertain and then not self.authority_uncertain then
        begin release_preparation_holds (self);
        exception when others => note_preparation_cleanup_failure (self); end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end run_blocking;

  procedure popup_after_layout
    (context : not null Guiyom.Session.Context_Access;
     identity : Guiyom.Window_Identity;
     popup, owner : not null Guiyom.Widget.Widget_Access;
     id : Guiyom.Widget.Window.Presentation.Overlay_Id;
     revision : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
  is
    panel : constant Combo_Popup_Access := Combo_Popup_Access(popup);
    window : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    leased, locked, accepted : Boolean := False;
    work : Preparation_Work_Access := null;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access;
    status : Clair.Status.Code;
    cleanup_started : Boolean := False;
    transferred : Boolean := False;
    authority_uncertain : Boolean := False;

    procedure release_callback_boundary
      (boundary : in out Guiyom.Widget.Lock_Token) is
    begin
      authority_uncertain := True;
      if work /= null and then not transferred then
        work.authority_uncertain := True;
      end if;
      Guiyom.Widget.release (boundary);
      if work /= null and then not transferred then
        work.authority_uncertain := False;
      end if;
      authority_uncertain := False;
    end release_callback_boundary;

    procedure release_callback_window is
    begin
      authority_uncertain := True;
      if work /= null and then not transferred then
        work.authority_uncertain := True;
      end if;
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      if work /= null and then not transferred then
        work.authority_uncertain := False;
      end if;
      authority_uncertain := False;
    end release_callback_window;

    procedure clear_unpublished_slot is
      boundary : Guiyom.Widget.Lock_Token;
    begin
      panel.acquire (boundary);
      begin
        if panel.unpublished_work /= work then
          raise Program_Error with "Combo_Box unpublished Work ownership mismatch";
        end if;
        panel.unpublished_work := null;
      exception
        when others => release_callback_boundary (boundary); raise;
      end;
      release_callback_boundary (boundary);
    end clear_unpublished_slot;

    procedure dispose_unsubmitted is
    begin
      cleanup_started := True;
      cancel_blocking_continuation (work.all);
      -- The callback independently retains popup storage while these holds
      -- drain. The slot remains authoritative through all fallible cleanup.
      clear_unpublished_slot;
      Free_Preparation_Work (work);
    end dispose_unsubmitted;

    procedure report_unpublished_failure is
      boundary : Guiyom.Widget.Lock_Token;
    begin
      Guiyom.Session.Widget_Bridge.note_lifecycle_failure
        (context.all, Clair.Status.INVALID_STATE);
      if authority_uncertain or else
        (work /= null and then not transferred and then work.authority_uncertain)
      then
        return;
      end if;
      panel.acquire (boundary);
      begin
        panel.unpublished_failed := True;
        if panel.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
          panel.phase := Failed;
          hide_prepared_rows (panel.all);
          panel.placeholder.set_text ("Items unavailable.");
        end if;
      exception
        when others => release_callback_boundary (boundary); raise;
      end;
      release_callback_boundary (boundary);
    end report_unpublished_failure;
  begin
    leased := Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (context.all, identity, window, lease);
    if not leased then return; end if;
    window.acquire (token);
    locked := True;
    if Guiyom.Widget.Window.Presentation.popup_publication_is_current_locked
      (lease, token, popup, owner, id, revision)
    then
      synchronize_preparation (panel.all);
      -- Zero client width has no usable row surface. A later positive-width
      -- layout changes demand and supplies the ordinary admission opportunity.
      if panel.key_valid and then panel.key.count > 0 and then
        panel.key.maximum_width > 0 and then panel.phase = Pending and then
        not panel.in_flight and then
        panel.unpublished_work = null and then not panel.unpublished_failed
      then
        begin
          work := new Preparation_Work;
          panel.unpublished_work := work;
        exception
          when Storage_Error =>
            panel.phase := Failed;
            panel.placeholder.set_text ("Items unavailable.");
            raise;
        end;
        work.context := context;
        work.identity := identity;
        work.id := id;
        work.revision := revision;
        work.key := panel.key;
        work.width := work.key.minimum_width;
        if work.width = work.key.maximum_width then
          work.pass := Wrapped_Height;
        end if;
        work.demand := panel.demand;
        if not Guiyom.Widget.retain_live_locked (popup, token) then
          raise Program_Error with "Combo_Box popup retain failed";
        end if;
        work.popup := panel;
        if not Guiyom.Widget.retain_live_locked (owner, token) then
          raise Program_Error with "Combo_Box owner retain failed";
        end if;
        work.owner := Combo_Box_Access(owner);
        panel.in_flight := True;
        panel.work_demand := work.demand;

      end if;
    end if;
    locked := False;
    release_callback_boundary (token);
    -- Submission is never nested in measure, arrange or show_popup LCBS.
    if work /= null then
      item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (context.all, item, accepted);
      if status = Clair.Status.OK and then accepted then
        -- Session guarantees nonraising return after this transfer. The
        -- worker may already have completed: do not dereference work here.
        transferred := True;
        clear_unpublished_slot;
        work := null;
      else
        dispose_unsubmitted;
      end if;
    end if;
    leased := False;
    release_callback_window;
  exception
    when failure : others =>
      if locked and then not authority_uncertain then
        locked := False;
        begin release_callback_boundary (token); exception when others => null; end;
      end if;
      if work /= null then
        if not transferred and then not cleanup_started and then
          not authority_uncertain and then not work.authority_uncertain
        then
          begin
            dispose_unsubmitted;
          exception
            when others =>
              begin report_unpublished_failure;
              exception when others => null; end;
          end;
        else
          -- Never retry failed cleanup or reclaim a transferred allocation.
          begin report_unpublished_failure;
          exception when others => null; end;
        end if;
      end if;
      if leased and then not authority_uncertain and then
        (work = null or else transferred or else not work.authority_uncertain)
      then
        leased := False;
        begin
          release_callback_window;
        exception when others => null; end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end popup_after_layout;

  overriding function on_measure
    (self        : in out Combo_Popup;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    width : Guiyom.Extent;
    horizontal : Guiyom.Axis_Constraints;
  begin
    if self.list = null or else self.placeholder = null then
      raise Program_Error with "Combo_Box popup children are unavailable";
    end if;
    if constraints.horizontal.maximum.kind /= Guiyom.Finite then
      raise Program_Error with "Combo_Box popup requires a finite client width";
    end if;
    self.minimum_width := Guiyom.Coord(constraints.horizontal.minimum);
    self.maximum_width := Guiyom.Coord(constraints.horizontal.maximum.value);
    synchronize_preparation (self);
    width := Guiyom.Extent(self.target_width);
    horizontal := (minimum => width, maximum => Guiyom.finite_limit (width));
    if self.phase = Prepared or else self.phase = Ready then
      self.list.measure
        ((horizontal => horizontal,
          vertical =>
            (minimum => Guiyom.Extent(self.target_height),
             maximum => Guiyom.finite_limit (Guiyom.Extent(self.target_height)))));
    else
      self.placeholder.measure
        (Guiyom.Widget.loose_constraints
          ((horizontal => horizontal,
            vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
           horizontal_inset => 2 * Guiyom.Extent(POPUP_ITEM_HORIZONTAL_PADDING)));
      self.target_height := Guiyom.Coord'Min
        (POPUP_MAX_HEIGHT,
         Guiyom.Coord(Guiyom.Extent'Max
           (Guiyom.Extent(POPUP_ITEM_HEIGHT),
            Guiyom.Widget.saturating_add
              (self.placeholder.get_measure_result.preferred.height,
               Guiyom.Widget.saturating_multiply
                 (self.get_theme.metrics.control_padding_vertical, 2)))));
    end if;
    return (minimum => (width => 0, height => Guiyom.Extent(self.target_height)),
            preferred => (width => width, height => Guiyom.Extent(self.target_height)));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Combo_Popup;
     allocated_rect : Guiyom.Rect)
  is
    scroll_before : Guiyom.Coord;
    epoch : Interfaces.Unsigned_64;
    changed : Boolean;
  begin
    if self.list = null or else self.placeholder = null then
      raise Program_Error with "Combo_Box popup children are unavailable";
    end if;
    synchronize_preparation (self);
    epoch := self.demand;
    if self.phase = Prepared or else self.phase = Ready then
      self.list.set_item_height (self.row_height);
      self.list.arrange ((0, 0, allocated_rect.width, allocated_rect.height));
      scroll_before := Guiyom.Widget.Scroll.get_offset
        (self.list.get_vertical_scroll_context.all);
      self.list.set_selected_index (self.owner.selected_index);
      if Guiyom.Widget.Scroll.get_offset
        (self.list.get_vertical_scroll_context.all) /= scroll_before
      then
        self.list.arrange ((0, 0, allocated_rect.width, allocated_rect.height));
      end if;
      synchronize_preparation (self);
      if self.demand = epoch and then
        (self.phase = Prepared or else self.phase = Ready)
      then
        if allocated_rect.width > 0 and then allocated_rect.height > 0 then
          Guiyom.Widget.set_visible_locked
            (Guiyom.Widget.Object(self.list.all), True, changed);
          Guiyom.Widget.set_visible_locked
            (Guiyom.Widget.Object(self.placeholder.all), False, changed);
          self.phase := Ready;
        else
          -- A zero-area viewport retains prepared metrics and pending
          -- selection visibility, but exposes no interactive rows.
          self.phase := Prepared;
          hide_prepared_rows (self);
        end if;
      end if;
    else
      self.placeholder.arrange
        ((POPUP_ITEM_HORIZONTAL_PADDING, 0,
          Guiyom.Coord'Max
            (0, allocated_rect.width - 2 * POPUP_ITEM_HORIZONTAL_PADDING),
          allocated_rect.height));
    end if;
  exception
    when failure : others =>
      -- Partial child geometry is not a successful row frame.
      if self.phase = Ready then self.phase := Prepared; end if;
      begin hide_prepared_rows (self); exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Combo_Popup;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    width      : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_width);
    height     : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_height);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    radius : constant Guiyom.Extent :=
      clamped_radius (requested_radius, width, height);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_border_width, scale.display_scale);
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if self.list = null then
      raise Program_Error with "Combo_Box popup list is null.";
    end if;

    synchronize_preparation (self);
    if width = 0 or else height = 0 then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx             => 0,
          rry             => 0,
          rrw             => Guiyom.Coord(width),
          rrh             => Guiyom.Coord(height),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   =>

              (palette.Control_Bg(Guiyom.Theme.Normal)),
          rr_border_color => palette.Border,
          rr_border_width => Guiyom.Coord(border_width)));

    if self.phase = Ready then
      self.list.draw (batch);
    else
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
      batch.commands.append
        (Guiyom.Render_Commands.Command'
          (action => Guiyom.Render_Commands.Translate,
           tx => self.placeholder.get_x, ty => self.placeholder.get_y));
      self.placeholder.draw (batch);
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
    end if;
  end on_draw;

  overriding function owned_resources_ready_for_finalize
    (self : in out Combo_Popup) return Boolean is
  begin
    if self.unpublished_failed then
      raise Program_Error with "Combo_Box unpublished Work cleanup is quarantined";
    end if;
    return self.unpublished_work = null;
  end owned_resources_ready_for_finalize;

  overriding procedure on_destroying (self : in out Combo_Popup)
  is
    owner_snapshot : constant Combo_Box_Access := self.owner;
    list_snapshot  : constant Guiyom.Widget.List_View.List_View_Access :=
      self.list;
  begin
    self.owner := null;
    self.list  := null;

    begin
      reconcile_popup_owner_if_alive
        (owner_snapshot, publication_may_retire => True);
    exception
      when others =>
        self.owner := owner_snapshot;
        self.list  := list_snapshot;
        raise;
    end;

  end on_destroying;

  overriding procedure retain (self : in out Combo_Adapter)
  is
    owner : constant Combo_Box_Access := self.owner;
  begin
    if owner = null then
      raise Program_Error with "Combo_Box adapter owner is null.";
    end if;

    if not Guiyom.Widget.retain_live
      (Guiyom.Widget.Widget_Access(owner))
    then
      raise Program_Error with "Combo_Box adapter owner is not Alive.";
    end if;
  end retain;

  overriding procedure release (self : in out Combo_Adapter)
  is
    owner : constant Combo_Box_Access := self.owner;
  begin
    if owner = null then
      raise Program_Error with "Combo_Box adapter owner is null.";
    end if;

    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
  end release;

  overriding function get_item_count (self : Combo_Adapter) return Natural
  is
    owner : constant Combo_Box_Access := self.owner;
    count : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    if owner = null then
      raise Program_Error with "Combo_Box adapter owner is null.";
    end if;

    owner.acquire (token);
    begin
      require_ready_locked (owner.all);
      count := Natural(owner.items.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return count;
  end get_item_count;

  overriding function create_widget (self : Combo_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    item : Combo_Item_Access := null;
  begin
    item       := new Combo_Item;
    item.owner := self.owner;
    item.label := Guiyom.Widget.Label.create ("");
    item.set_focusable (False);
    item.set_hit_test_enabled (False);
    item.label.set_hit_test_enabled (False);
    item.set_visible (True);
    item.add_child (Guiyom.Widget.Widget_Access(item.label));
    return Guiyom.Widget.Widget_Access(item);
  exception
    when others =>
      if item /= null then
        if item.label /= null then
          declare
            label_widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(item.label);
          begin
            Guiyom.Widget.destroy (label_widget);
            item.label := null;
          end;
        end if;

        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(item);
        begin
          Guiyom.Widget.destroy (widget);
          item := null;
        end;
      end if;

      raise;
  end create_widget;

  overriding procedure bind_widget
    (self   : Combo_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    owner : constant Combo_Box_Access  := self.owner;
    item  : constant Combo_Item_Access := Combo_Item_Access(widget);
    text  : Ada.Strings.Unbounded.Unbounded_String;
    token : Guiyom.Widget.Lock_Token;
  begin
    if owner = null then
      raise Program_Error with "Combo_Box adapter owner is null.";
    end if;

    owner.acquire (token);
    begin
      require_ready_locked (owner.all);
      text := owner.items.element (index);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    item.index := index;
    item.label.set_text (Ada.Strings.Unbounded.to_string (text));
  end bind_widget;

  procedure initialize (self : in out Object'class) is
  begin
    Guiyom.Protocol.Widget_Initialization.begin_initialize_locked
      (self.init_state);

    begin
      self.items       := new String_Vectors.Vector;
      self.inner_label := Guiyom.Widget.Label.create ("");
      self.inner_label.set_visible (True);
      self.inner_label.set_hit_test_enabled (False);
      self.popup_adapter.owner := self'unchecked_access;
      self.set_focusable (True);
      self.set_visible (True);
      self.add_child (Guiyom.Widget.Widget_Access(self.inner_label));

      Guiyom.Protocol.Widget_Initialization.commit_initialize_locked
        (self.init_state);
    exception
      when others =>
        Guiyom.Protocol.Widget_Initialization.fail_initialize_locked
          (self.init_state);
        raise;
    end;
  end initialize;

  function create return Combo_Box_Access
  is
    self : Combo_Box_Access := null;
  begin
    self := new Object;
    begin
      self.initialize;
    exception
      when others =>
        destroy (self);
        raise;
    end;

    return self;
  end create;

  procedure destroy (self : in out Combo_Box_Access)
  is
    widget : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(self);
  begin
    Guiyom.Widget.destroy (widget);
    self := Combo_Box_Access(widget);
  end destroy;

  procedure add_item
    (self : in out Object;
     text : String)
  is
    use Ada.Strings.Unbounded;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained     : Boolean := False;
    selection_changed : Boolean := False;
    token             : Guiyom.Widget.Lock_Token;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Combo_Box item insertion requires an Alive widget.";
    end if;

    begin
      self.acquire (token);
      begin
        require_ready_locked (self);
        if self.content_revision = Interfaces.Unsigned_64'Last then
          raise Program_Error with "Combo_Box content revision exhausted";
        end if;
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.items.append (To_Unbounded_String (text));
        self.content_revision := self.content_revision + 1;

        if self.selected_index = 0 then
          self.selected_index := 1;
          selection_changed   := True;
          self.inner_label.set_text (text);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      self.invalidate_layout;
      self.repaint;

      if selection_changed then
        notify_selection_changed (self);
      end if;

      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when others =>
        if self_retained then
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        end if;
        raise;
    end;
  end add_item;

  procedure clear_items (self : in out Object)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained     : Boolean := False;
    selection_changed : Boolean := False;
    token             : Guiyom.Widget.Lock_Token;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Combo_Box item clearing requires an Alive widget.";
    end if;

    begin
      self.acquire (token);
      begin
        require_ready_locked (self);
        selection_changed := self.selected_index /= 0;
        if self.content_revision = Interfaces.Unsigned_64'Last then
          raise Program_Error with "Combo_Box content revision exhausted";
        end if;
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.items.clear;
        self.content_revision := self.content_revision + 1;
        self.selected_index := 0;
        self.inner_label.set_text ("");
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      self.invalidate_layout;
      self.repaint;
      close_popup (self, repaint => False);

      if selection_changed then
        notify_selection_changed (self);
      end if;

      self_retained := False;
      Guiyom.Widget.release_live (self_ref);
    exception
      when others =>
        if self_retained then
          self_retained := False;
          Guiyom.Widget.release_live (self_ref);
        end if;
        raise;
    end;
  end clear_items;

  procedure apply_selection_request
    (self           : in out Object'class;
     index          : Natural;
     reject_invalid : Boolean;
     accepted       : out Boolean;
     notify_change  : Boolean := True;
     change_result  : access Boolean := null;
     keyboard_context : Guiyom.Widget.Focus_Context :=
       Guiyom.Widget.NO_FOCUS_CONTEXT)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained    : Boolean := False;
    semantic_changed : Boolean := False;
    selected         : Natural;
    count            : Natural;
    selection_change : Guiyom.Protocol.Indexed_Selection.Change_Kind;
    token            : Guiyom.Widget.Lock_Token;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    accepted := False;

    if change_result /= null then
      change_result.all := False;
    end if;

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Combo_Box selection requires an Alive widget.";
    end if;

    begin
      self.acquire (token);
      begin
        require_ready_locked (self);
        count    := Natural(self.items.length);
        selected := self.selected_index;
        if keyboard_context.target /= null and then
          (not keyboard_context.focused or else count = 0 or else
           not Guiyom.Widget.focus_context_current_locked
             (self, keyboard_context))
        then
          selection_change := Guiyom.Protocol.Indexed_Selection.No_Change;
        elsif reject_invalid and then index > count then
          selection_change := Guiyom.Protocol.Indexed_Selection.No_Change;
        else
          Guiyom.Protocol.Indexed_Selection.commit_request_locked
            (selection  => selected,
             item_count => count,
             requested  => index,
             change     => selection_change);
          accepted := True;
        end if;

        if accepted then
          if keyboard_context.target /= null then
            Guiyom.Widget.request_widget_focus_locked
              (self, self_ref, transition, only_if_current => True);
          end if;
          semantic_changed := selection_change =
            Guiyom.Protocol.Indexed_Selection.Semantic_Change;
          if semantic_changed then
            Guiyom.Widget.advance_layout_revision_locked (self);
            self.selected_index := selected;
          end if;
          -- Commit selection and indication before fallible label projection.
          if semantic_changed then
            if selected > 0 then
              self.inner_label.set_text
                (Ada.Strings.Unbounded.to_string
                   (self.items.element (selected)));
            else
              self.inner_label.set_text ("");
            end if;
          end if;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if not accepted then
        self_retained := False;
        Guiyom.Widget.release_live (self_ref);
        return;
      end if;

      if semantic_changed then
        self.invalidate_layout;
        self.repaint;
      end if;

      if change_result /= null then
        change_result.all := semantic_changed;
      end if;

      if semantic_changed and then notify_change then
        notify_selection_changed (self);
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
      (self,
       index,
       reject_invalid => False,
       accepted       => accepted);
  end set_selected_index;

  function try_set_selected_index
    (self  : in out Object;
     index : Natural)
  return Boolean
  is
    accepted : Boolean;
  begin
    apply_selection_request
      (self,
       index,
       reject_invalid => True,
       accepted       => accepted);
    return accepted;
  end try_set_selected_index;

  function get_selected_index (self : in out Object) return Natural
  is
    res : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_ready_locked (self);
      res := self.selected_index;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return res;
  end get_selected_index;

  function get_selected_text (self : in out Object) return String
  is
    use Ada.Strings.Unbounded;
    result : Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_ready_locked (self);
      if self.selected_index > 0 and then
         self.selected_index <= Natural(self.items.length)
      then
        result := self.items.element (self.selected_index);
      else
        result := Null_Unbounded_String;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return to_string (result);
  end get_selected_text;

  function get_item_count (self : in out Object) return Natural
  is
    res : Natural;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_ready_locked (self);
      res := Natural(self.items.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return res;
  end get_item_count;

  function is_expanded (self : in out Object) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    res      : Boolean;
    token    : Guiyom.Widget.Lock_Token;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with "Combo_Box requires an Alive widget.";
    end if;

    begin
      reconcile_popup_state_if_alive (self);

      self.acquire (token);
      begin
        require_ready_locked (self);
        res := self.is_expanded;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return res;
    exception
      when others =>
        if retained then
          retained := False;
          Guiyom.Widget.release_live (self_ref);
        end if;
        raise;
    end;
  end is_expanded;

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Layout_Parameters
  is
    metrics : constant Guiyom.Theme.Metrics := definition.metrics;
    arrow_area : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (Guiyom.Extent(ARROW_AREA_WIDTH), scales.display_scale);
    pad_x : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.control_padding_horizontal, scales.display_scale);
    pad_y : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.control_padding_vertical, scales.display_scale);
  begin
    return
      (padding_horizontal => pad_x,
       horizontal_inset => Guiyom.Widget.saturating_add
         (arrow_area, Guiyom.Widget.saturating_multiply (pad_x, 2)),
       vertical_inset => Guiyom.Widget.saturating_multiply (pad_y, 2),
       minimum_height => Guiyom.Widget.to_physical_extent
         (Guiyom.Extent(CONTROL_MIN_HEIGHT), scales.display_scale));
  end resolve_layout_parameters;

  function intrinsic_measurement
    (parameters : Layout_Parameters;
     label_result : Guiyom.Measure_Result) return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (parameters.horizontal_inset, label_result.minimum.width),
          height => Guiyom.Extent'max
            (parameters.minimum_height, Guiyom.Widget.saturating_add
               (label_result.minimum.height, parameters.vertical_inset))),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (parameters.horizontal_inset, label_result.preferred.width),
          height => Guiyom.Extent'max
            (parameters.minimum_height, Guiyom.Widget.saturating_add
               (label_result.preferred.height, parameters.vertical_inset))));
  end intrinsic_measurement;

  function label_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect;
     label_size : Guiyom.Size) return Guiyom.Rect
  is
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    label_width : constant Guiyom.Extent := allocated_width -
      Guiyom.Extent'min (allocated_width, parameters.horizontal_inset);
    label_y : constant Guiyom.Extent :=
      (if allocated_height > label_size.height
       then (allocated_height - label_size.height) / 2 else 0);
  begin
    return
      (x => Guiyom.Coord(parameters.padding_horizontal),
       y => Guiyom.Coord(label_y),
       width => Guiyom.Coord(label_width),
       height => label_size.height);
  end label_allocation;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    scale : constant Guiyom.Scale_Set := self.get_scales;
    parameters : constant Layout_Parameters :=
      resolve_layout_parameters (definition, scale);
  begin
    self.inner_label.measure
      (Guiyom.Widget.loose_constraints
         (constraints, parameters.horizontal_inset, parameters.vertical_inset));
    return intrinsic_measurement
      (parameters, self.inner_label.get_measure_result);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    scale : constant Guiyom.Scale_Set := self.get_scales;
    parameters : constant Layout_Parameters :=
      resolve_layout_parameters (definition, scale);
    label_size : constant Guiyom.Size :=
      self.inner_label.get_measure_result.preferred;
  begin
    self.inner_label.arrange
      (label_allocation (parameters, allocated_rect, label_size));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    control_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_width);
    control_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.get_height);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    radius : constant Guiyom.Extent :=
      clamped_radius (requested_radius, control_width, control_height);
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
    arrow_area : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Extent(ARROW_AREA_WIDTH), scale.display_scale);
    arrow_slot : constant Guiyom.Extent :=
      Guiyom.Extent'min (arrow_area, control_width);
    requested_indicator_size : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Extent(INDICATOR_SIZE), scale.display_scale);
    indicator_size : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (requested_indicator_size,
         Guiyom.Extent'min (arrow_slot, control_height));
    requested_indicator_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Extent(INDICATOR_RADIUS), scale.display_scale);
    indicator_radius : constant Guiyom.Extent :=
      clamped_radius
        (requested_indicator_radius, indicator_size, indicator_size);
    indicator_x : constant Guiyom.Extent :=
      control_width - arrow_slot + (arrow_slot - indicator_size) / 2;
    indicator_y : constant Guiyom.Extent :=
      (control_height - indicator_size) / 2;
    enabled  : constant Boolean := self.is_enabled;
    expanded : constant Boolean := enabled and then self.is_expanded;
    focus_visible : constant Boolean := enabled and then self.is_focus_visible;
    state : constant Guiyom.Theme.Visual_State :=
      (if not enabled then Guiyom.Theme.Disabled
       elsif self.is_pressed or expanded then Guiyom.Theme.Pressed
       elsif self.is_hovered then Guiyom.Theme.Hovered
       else Guiyom.Theme.Normal);
    bg_color : constant Guiyom.Color_RGBA :=
       (palette.Control_Bg(state));
    border_color : constant Guiyom.Color_RGBA :=
      Guiyom.Widget.resolve_border_color
      (Guiyom.Widget.Object(self).border_policy, palette.Border);
    indicator_color : constant Guiyom.Color_RGBA :=

        (if not enabled
         then palette.Control_Fg(Guiyom.Theme.Disabled)
         elsif expanded
         then palette.Primary_Bg(Guiyom.Theme.Normal)
         else palette.Text_Muted);
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if not self.is_visible then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Inset_Round_Rect,
          rrx             => 0,
          rry             => 0,
          rrw             => Guiyom.Coord(control_width),
          rrh             => Guiyom.Coord(control_height),
          rr_radius       => Guiyom.Coord(radius),
          rr_fill_color   => bg_color,
          rr_border_color => border_color,
          rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width
               (Guiyom.Widget.Object(self).border_policy, border_width))));

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action          => Guiyom.Render_Commands.Round_Rect,
          rrx             => Guiyom.Coord(indicator_x),
          rry             => Guiyom.Coord(indicator_y),
          rrw             => Guiyom.Coord(indicator_size),
          rrh             => Guiyom.Coord(indicator_size),
          rr_radius       => Guiyom.Coord(indicator_radius),
          rr_fill_color   => indicator_color,
          rr_border_color => Guiyom.COLOR_TRANSPARENT,
          rr_border_width => 0));

    if focus_visible and then
       control_width > 0 and then
       control_height > 0 and then
       focus_width > 0
    then
      declare
        ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
          ((0, 0, control_width, control_height), focus_offset);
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
                rr_border_color => palette.Focus_Ring,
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
        (Guiyom.Render_Commands.Command'(
          action => Guiyom.Render_Commands.Translate,
          tx     => geometry.x,
          ty     => geometry.y));
    end;

    self.inner_label.draw (batch);
    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
  end on_draw;

  overriding procedure on_clicked (self : in out Object) is
  begin
    if Guiyom.Widget.Combo_Box.is_expanded (self) then
      close_popup (self);
    else
      open_popup (self);
    end if;
  end on_clicked;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    new_index : Natural := 0;
    admitted : Boolean := False;
    accepted : Boolean;
    context : Guiyom.Widget.Focus_Context;
    token : Guiyom.Widget.Lock_Token;
  begin
    if ev.key.logical_key.standard in Guiyom.Events.Standard_Space |
      Guiyom.Events.Standard_Enter
    then
      Guiyom.Widget.Button_Base.Object(self).on_key_press (ev);
      return;
    elsif ev.key.logical_key.standard not in Guiyom.Events.Standard_Up |
      Guiyom.Events.Standard_Down
    then
      return;
    end if;
    self.acquire (token);
    begin
      require_ready_locked (self);
      admitted := Guiyom.Widget.Object(self).is_focused and then
        not self.items.is_empty;
      if admitted then
        context := (target => self'unchecked_access,
                    revision => Guiyom.Widget.Object(self).focus_revision,
                    focused => True);
        new_index := self.selected_index;
        if Guiyom.Events.is_standard_key
          (ev.key, Guiyom.Events.Standard_Up)
        then
          if new_index > 1 then new_index := new_index - 1; end if;
        elsif new_index < Natural(self.items.length) then
          new_index := new_index + 1;
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if admitted then
      apply_selection_request
        (self, new_index, reject_invalid => True, accepted => accepted,
         keyboard_context => context);
    end if;
  end on_key_press;

  overriding procedure capture_input_cleanup_locked
    (self : in out Object; cleanup : in out Guiyom.Widget.Input_Retirement_Cleanup)
  is
    candidate : constant Guiyom.Widget.Input_Retirement_Cleanup :=
      Guiyom.Widget.Window.Presentation.capture_input_cleanup
        (self.popup_window, self.popup_publication_revision);
  begin
    if cleanup = Guiyom.Widget.NO_INPUT_CLEANUP then
      cleanup := candidate;
    elsif candidate /= Guiyom.Widget.NO_INPUT_CLEANUP and then candidate /= cleanup then
      raise Program_Error with "Combo_Box: unsettled input cleanup capability";
    end if;
  end capture_input_cleanup_locked;

  overriding procedure settle_input_cleanup
    (self : in out Object; cleanup : Guiyom.Widget.Input_Retirement_Cleanup)
  is
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.Presentation.cleanup_window (cleanup);
    token : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    if not window.is_null and then cleanup.revision /= 0 then
      Guiyom.Widget.Window.Presentation.try_hide_popup_if_owned_by
        (window, Guiyom.Widget.Widget_Access'(self'unchecked_access),
         Guiyom.Widget.Window.Presentation.Popup_Publication_Revision(cleanup.revision));
      self.acquire (token);
      begin
        if Guiyom.Widget.Object(self).lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           self.popup_window = window and then
           Interfaces.Unsigned_64(self.popup_publication_revision) = cleanup.revision
        then
          -- Fence every already issued observation without consuming another
          -- revision: cleanup must remain possible at counter exhaustion.
          self.popup_sync_applied := self.popup_sync_request;
          self.popup_window := Guiyom.Widget.Window.NULL_HANDLE;
          self.popup_publication_revision :=
            Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
          changed := self.is_expanded;
          self.is_expanded := False;
        end if;
      exception
        when others => Guiyom.Widget.release (token); raise;
      end;
      Guiyom.Widget.release (token);
      if changed then self.repaint; end if;
    end if;
  end settle_input_cleanup;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    Guiyom.Widget.Button_Base.commit_focus_state_locked
      (Guiyom.Widget.Button_Base.Object(self), focused, effects);
    if not focused then
      self.capture_input_cleanup_locked (effects.popup);
    end if;
  end commit_focus_state_locked;

  overriding procedure on_destroying (self : in out Object)
  is
    token          : Guiyom.Widget.Lock_Token;
    label_snapshot : Guiyom.Widget.Label.Label_Access := null;
  begin
    Guiyom.Widget.settle_pending_input_cleanup (self);
    close_popup (self, repaint => False, publication_may_retire => True);
    self.acquire (token);
    begin
      -- Keep the embedded Adapter's owner pointer stable until Object storage
      -- is reclaimed.  Outstanding Adapter retains may need it to release the
      -- matching physical lifetime hold after logical finalization.
      self.popup_window               := Guiyom.Widget.Window.NULL_HANDLE;
      self.popup_publication_revision :=
        Guiyom.Widget.Window.Presentation.INITIAL_POPUP_PUBLICATION_REVISION;
      self.popup_sync_request := 0;
      self.popup_sync_applied := 0;
      self.is_expanded        := False;

      label_snapshot   := self.inner_label;
      self.inner_label := null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      if label_snapshot /= null then
        if label_snapshot.get_parent = null then
          declare
            widget : Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(label_snapshot);
          begin
            Guiyom.Widget.destroy (widget);
            if widget /= null then
              raise Program_Error with
                "Guiyom.Widget.Combo_Box: detached label finalization " &
                "incomplete";
            end if;
            label_snapshot := null;
          end;
        else
          -- Parent child ownership completes this label after the pre-child
          -- hook returns.
          label_snapshot := null;
        end if;
      end if;
    exception
      when others =>
        if label_snapshot /= null then
          self.acquire (token);
          begin
            self.inner_label := label_snapshot;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
  end on_destroying;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    procedure free_items is new Ada.Unchecked_Deallocation
      (String_Vectors.Vector, String_Vectors_Access);
    token          : Guiyom.Widget.Lock_Token;
    items_snapshot : String_Vectors_Access := null;
  begin
    self.acquire (token);
    begin
      items_snapshot := self.items;
      self.items     := null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    begin
      if items_snapshot /= null then
        free_items (items_snapshot);
      end if;
    exception
      when others =>
        if items_snapshot /= null then
          self.acquire (token);
          begin
            self.items := items_snapshot;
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

end Guiyom.Widget.Combo_Box;
