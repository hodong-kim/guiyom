-- ============================================================================
-- guiyom-widget-about_dialog.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Ada.Strings.Unbounded;
with Clair.Desktop;
with Clair.Errno;
with Clair.Log;
with Clair.Status;
with Guiyom.Render_Commands;
with Guiyom.Fonts;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Widget.Window.Construction;
with Guiyom.Widget.Window_Impl;
with Guiyom.Widget.Layout.Box.Planning;
with Guiyom.Widget.Button;
with Guiyom.Widget.Hyperlink;
with Guiyom.Widget.Hyperlink.Internal;
with Guiyom.Widget.Image;
with Guiyom.Widget.Label;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Area;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Frame;
with System;

package body Guiyom.Widget.About_Dialog is

  use type Clair.Status.Code;
  use type Clair.Log.Destination_Mask;
  use type Guiyom.Session.Context_Access;
  use type Guiyom.Widget.Button.Button_Access;
  use type Guiyom.Widget.Image.Image_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Layout.Column.Column_Access;

  type Website_Hyperlink is new Guiyom.Widget.Hyperlink.Object with record
    uri : Ada.Strings.Unbounded.Unbounded_String :=
      Ada.Strings.Unbounded.Null_Unbounded_String;
    session : Guiyom.Session.Context_Access := null;
  end record;

  type Website_Hyperlink_Access is access all Website_Hyperlink;

  overriding procedure on_clicked (self : in out Website_Hyperlink);

  procedure log_website_handoff_failure (status : Clair.Status.Code);

  type Website_Work is new Guiyom.Session_Internals.Blocking_Work_Item
    with record
      uri : Ada.Strings.Unbounded.Unbounded_String;
    end record;
  type Website_Work_Access is access all Website_Work;

  overriding procedure run_blocking (self : in out Website_Work);

  procedure Free_Website_Work is new Ada.Unchecked_Deallocation
    (Object => Website_Work, Name => Website_Work_Access);



  LOGO_EXTENT : constant Guiyom.Extent := 96;

  type Logo_Row is new Guiyom.Widget.Object with record
    image : Guiyom.Widget.Image.Image_Access := null;
  end record;

  type Logo_Row_Access is access all Logo_Row'class;

  overriding function on_measure
    (self        : in out Logo_Row;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Logo_Row;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Logo_Row;
     batch : in out Guiyom.Render_Commands.Batch);


  type About_Root is new Guiyom.Widget.Layout.Column.Object with record
    normal_body    : Guiyom.Widget.Widget_Access := null;
    license_body   : Guiyom.Widget.Widget_Access := null;
    license_button : Guiyom.Widget.Button.Button_Access := null;
    back_button    : Guiyom.Widget.Button.Button_Access := null;
    license_mode   : Boolean := False;
    pending_child  : Guiyom.Widget.Widget_Access := null;
    pending_parent : Guiyom.Widget.Widget_Access := null;
    cleanup_uncertain : Boolean := False;
  end record;

  type About_Root_Access is access all About_Root;
  overriding procedure on_destroying (self : in out About_Root);


  procedure toggle_license_view (root : Guiyom.Widget.Widget_Access);

  type Action_Row is new Guiyom.Widget.Object with record
    left_primary   : Guiyom.Widget.Widget_Access := null;
    left_alternate : Guiyom.Widget.Widget_Access := null;
    right_action   : Guiyom.Widget.Widget_Access := null;
  end record;

  overriding function on_measure
    (self        : in out Action_Row;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Action_Row;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Action_Row;
     batch : in out Guiyom.Render_Commands.Batch);

  type Action_Row_Access is access all Action_Row'class;

  ACTION_GAP : constant Guiyom.Extent := 12;


  overriding function on_measure
    (self        : in out Logo_Row;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (self, constraints);
    size : constant Guiyom.Size :=
      (width => LOGO_EXTENT, height => LOGO_EXTENT);
  begin
    return (minimum => size, preferred => size);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Logo_Row;
     allocated_rect : Guiyom.Rect)
  is
    width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
    extent : constant Guiyom.Extent :=
      Guiyom.Extent'min (LOGO_EXTENT, Guiyom.Extent'min (width, height));
    x : constant Guiyom.Extent := (width - extent) / 2;
    y : constant Guiyom.Extent := (height - extent) / 2;
  begin
    self.image.arrange
      ((x      => Guiyom.Coord(x),
        y      => Guiyom.Coord(y),
        width  => Guiyom.Coord(extent),
        height => Guiyom.Coord(extent)));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Logo_Row;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;





  overriding procedure on_destroying (self : in out About_Root) is
    parent : Guiyom.Widget.Widget_Access;
    child : Guiyom.Widget.Widget_Access;
  begin
    if self.cleanup_uncertain then
      raise Program_Error with "About construction cleanup is quarantined";
    end if;
    if self.pending_child = null then return; end if;
    self.cleanup_uncertain := True;
    parent := self.pending_child.get_parent;
    if parent /= null and then parent = self.pending_parent then
      self.pending_child := null; -- Existing child tree owns finalization.
    elsif parent = null then
      child := self.pending_child;
      Guiyom.Widget.destroy (child); -- One destructive attempt only.
      self.pending_child := child;
      if child /= null then
        -- This closed private construction subtree has only synchronous
        -- finalization hooks and has not exposed a child to another owner.
        -- Ordinary physical retains are handled by Widget's deferred reclaim.
        raise Program_Error with "About private child finalization invariant failed";
      end if;
    else
      raise Program_Error with "About pending child has a foreign parent";
    end if;
    self.pending_parent := null;
    self.cleanup_uncertain := False;
  end on_destroying;

  function action_measurement
    (primary_result, alternate_result, right_result : Guiyom.Measure_Result;
     paired : Boolean) return Guiyom.Measure_Result
  is
    gap : constant Guiyom.Extent := (if paired then ACTION_GAP else 0);
    left_min_width   : Guiyom.Extent := 0;
    left_pref_width  : Guiyom.Extent := 0;
    left_min_height  : Guiyom.Extent := 0;
    left_pref_height : Guiyom.Extent := 0;
  begin
    left_min_width := Guiyom.Extent'max
      (primary_result.minimum.width, alternate_result.minimum.width);
    left_pref_width := Guiyom.Extent'max
      (primary_result.preferred.width, alternate_result.preferred.width);
    left_min_height := Guiyom.Extent'max
      (primary_result.minimum.height, alternate_result.minimum.height);
    left_pref_height := Guiyom.Extent'max
      (primary_result.preferred.height, alternate_result.preferred.height);

    if paired then
      --  Reserve the widest of all three actions on both sides. The
      --  hidden Back action must retain the same rectangle as License.
      left_min_width := Guiyom.Extent'max
        (left_min_width, right_result.minimum.width);
      left_pref_width := Guiyom.Extent'max
        (left_pref_width, right_result.preferred.width);
    end if;

    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (left_min_width,
                (if paired then left_min_width else right_result.minimum.width)),
             gap),
          height => Guiyom.Extent'max
            (left_min_height, right_result.minimum.height)),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (Guiyom.Widget.saturating_add
               (left_pref_width,
                (if paired then left_pref_width else right_result.preferred.width)),
             gap),
          height => Guiyom.Extent'max
            (left_pref_height, right_result.preferred.height)));
  end action_measurement;

  function paired_action_width (available : Guiyom.Extent) return Guiyom.Extent is
    (if available > ACTION_GAP then (available - ACTION_GAP) / 2 else 0);

  function action_constraints
    (constraints : Guiyom.Measure_Constraints; paired : Boolean)
  return Guiyom.Measure_Constraints
  is
    result : Guiyom.Measure_Constraints := Guiyom.Widget.loose_constraints(constraints);
  begin
    if paired and then result.horizontal.maximum.kind = Guiyom.Finite then
      result.horizontal.maximum.value :=
        paired_action_width(result.horizontal.maximum.value);
    end if;
    return result;
  end action_constraints;

  overriding function on_measure
    (self        : in out Action_Row;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    primary_result   : Guiyom.Measure_Result := (others => (others => 0));
    alternate_result : Guiyom.Measure_Result := (others => (others => 0));
    right_result     : Guiyom.Measure_Result := (others => (others => 0));
    has_left : constant Boolean :=
      self.left_primary /= null or else self.left_alternate /= null;
    paired : constant Boolean := has_left and then self.right_action /= null;
    child_constraints : constant Guiyom.Measure_Constraints :=
      action_constraints(constraints, paired);
  begin
    if self.left_primary /= null then
      self.left_primary.measure (child_constraints);
      primary_result := self.left_primary.get_measure_result;
    end if;

    if self.left_alternate /= null then
      self.left_alternate.measure (child_constraints);
      alternate_result := self.left_alternate.get_measure_result;
    end if;

    if self.right_action /= null then
      self.right_action.measure (child_constraints);
      right_result := self.right_action.get_measure_result;
    end if;

    return action_measurement
      (primary_result, alternate_result, right_result, paired);
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Action_Row;
     allocated_rect : Guiyom.Rect)
  is
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
    primary_preferred : constant Guiyom.Size :=
      (if self.left_primary /= null
       then self.left_primary.get_measure_result.preferred
       else (0, 0));
    alternate_preferred : constant Guiyom.Size :=
      (if self.left_alternate /= null
       then self.left_alternate.get_measure_result.preferred
       else (0, 0));
    right_preferred : constant Guiyom.Size :=
      (if self.right_action /= null
       then self.right_action.get_measure_result.preferred
       else (0, 0));
    has_left : constant Boolean :=
      self.left_primary /= null or else self.left_alternate /= null;
    paired : constant Boolean := has_left and then self.right_action /= null;
    left_preferred_width : constant Guiyom.Extent :=
      Guiyom.Extent'max
        (primary_preferred.width, alternate_preferred.width);
    shared_width : constant Guiyom.Extent :=
      (if paired then
         Guiyom.Extent'min
           (Guiyom.Extent'max (left_preferred_width, right_preferred.width),
            paired_action_width(allocated_width))
       else 0);
    right_width : constant Guiyom.Extent :=
      (if paired then shared_width
       else Guiyom.Extent'min (right_preferred.width, allocated_width));
    left_width : constant Guiyom.Extent :=
      (if paired then shared_width
       else Guiyom.Extent'min
         (left_preferred_width, allocated_width - right_width));
    left_preferred_height : constant Guiyom.Extent :=
      Guiyom.Extent'max
        (primary_preferred.height, alternate_preferred.height);
    left_height : constant Guiyom.Extent :=
      Guiyom.Extent'min (left_preferred_height, allocated_height);
    right_height : constant Guiyom.Extent :=
      Guiyom.Extent'min (right_preferred.height, allocated_height);

    procedure arrange_left (widget : Guiyom.Widget.Widget_Access) is
    begin
      if widget /= null then
        widget.arrange
          ((x      => 0,
            y      => Guiyom.Coord((allocated_height - left_height) / 2),
            width  => Guiyom.Coord(left_width),
            height => Guiyom.Coord(left_height)));
      end if;
    end arrange_left;
  begin
    arrange_left (self.left_primary);
    arrange_left (self.left_alternate);

    if self.right_action /= null then
      self.right_action.arrange
        ((x      => Guiyom.Coord(allocated_width - right_width),
          y      => Guiyom.Coord((allocated_height - right_height) / 2),
          width  => Guiyom.Coord(right_width),
          height => Guiyom.Coord(right_height)));
    end if;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Action_Row;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;

  INITIAL_WIDTH : constant Guiyom.Extent := 420;
  APPLICATION_NAME_FONT_SIZE : constant Guiyom.Coord := 20;

  procedure log_website_handoff_failure (status : Clair.Status.Code) is
  begin
    if status /= Clair.Status.OK then
      -- A failed launcher may still have handed the URI to the browser.
      -- Never retry or include the URL/query data in logs.
      Clair.Log.warning
        ("Guiyom.About_Dialog: website handoff failed with status=" &
         Clair.Status.Code'image (status),
         destinations => Clair.Log.Native or Clair.Log.Standard_Error);
    end if;
  end log_website_handoff_failure;

  overriding procedure run_blocking (self : in out Website_Work) is
  begin
    -- Only the owned URI reaches the worker. No Widget, Window, Session or
    -- caller callback is retained by a possibly late external handoff.
    log_website_handoff_failure
      (Clair.Desktop.open_web_uri
         (Ada.Strings.Unbounded.To_String (self.uri)));
  end run_blocking;

  overriding procedure on_clicked (self : in out Website_Hyperlink)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    work     : Website_Work_Access := null;
    item     : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean := False;
    status   : Clair.Status.Code := Clair.Status.OK;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      return;
    end if;

    if not self.is_enabled then
      retained := False;
      Guiyom.Widget.release_live (self_ref);
      return;
    end if;

    if self.session = null then
      raise Program_Error with "About website has no Session owner";
    end if;

    -- Session owns every accepted Work item and joins it at finalization.
    -- A URI is copied before admission; execution never blocks UI dispatch.
    work := new Website_Work'(uri => self.uri);
    item := Guiyom.Session_Internals.Blocking_Work_Item_Access (work);
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work
      (self.session.all, item, accepted);
    if status = Clair.Status.OK and then accepted then
      work := null;
    else
      Free_Website_Work (work);
      if status = Clair.Status.OK then
        status := Clair.Status.from_errno (Clair.Errno.EAGAIN);
      end if;
      log_website_handoff_failure (status);
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if work /= null then
        Free_Website_Work (work);
      end if;
      if retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end on_clicked;


  procedure toggle_license_view (root : Guiyom.Widget.Widget_Access)
  is
    token           : Guiyom.Widget.Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    acquired        : Boolean := False;
    next_mode       : Boolean;
    normal_changed  : Boolean := False;
    license_changed : Boolean := False;
    action_changed  : Boolean := False;
    back_changed    : Boolean := False;
    focus_target    : Guiyom.Widget.Widget_Access := null;
  begin
    if root = null or else root.all not in About_Root'class then
      return;
    end if;

    declare
      self : About_Root renames About_Root(root.all);
    begin
      self.try_acquire (token, acquired);
      if not acquired then
        return;
      end if;

      begin
        if self.normal_body = null or else
           self.license_body = null or else
           self.license_button = null or else
           self.back_button = null
        then
          Guiyom.Widget.release (token);
          return;
        end if;

        next_mode := not self.license_mode;

        focus_target :=
          (if next_mode
           then Guiyom.Widget.Widget_Access(self.back_button)
           else Guiyom.Widget.Widget_Access(self.license_button));
        self.request_widget_focus_locked
          (focus_target, focus_transition,
           indicator_policy => Guiyom.Widget.Preserve_Current_Indicator);

        Guiyom.Widget.set_visible_locked
          (self.normal_body.all, not next_mode, normal_changed);
        Guiyom.Widget.set_visible_locked
          (self.license_body.all, next_mode, license_changed);
        Guiyom.Widget.set_visible_locked
          (Guiyom.Widget.Object(self.license_button.all),
           not next_mode,
           action_changed);
        Guiyom.Widget.set_visible_locked
          (Guiyom.Widget.Object(self.back_button.all),
           next_mode,
           back_changed);

        self.license_mode := next_mode;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if normal_changed or else license_changed or else
         action_changed or else back_changed
      then
        self.invalidate_layout;
      end if;
    end;
    Guiyom.Widget.complete_focus_transition (focus_transition);
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end toggle_license_view;

  procedure on_license_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (user_data);
    action_row : Guiyom.Widget.Widget_Access := null;
    root       : Guiyom.Widget.Widget_Access := null;
  begin
    action_row := Guiyom.Widget.Object'class(sender.all).get_parent_retained;
    if action_row = null then
      return;
    end if;

    root := action_row.get_parent_retained;
    Guiyom.Widget.release_live (action_row);
    action_row := null;

    if root = null then
      return;
    end if;

    toggle_license_view (root);

    Guiyom.Widget.release_live (root);
    root := null;
  exception
    when others =>
      if action_row /= null then
        Guiyom.Widget.release_live (action_row);
      end if;
      if root /= null then
        Guiyom.Widget.release_live (root);
      end if;
      raise;
  end on_license_clicked;

  procedure close_owning_window (widget : Guiyom.Widget.Widget_Access)
  is
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window (widget);
  begin
    if not window.is_null then
      window.request_close;
    end if;
  end close_owning_window;

  procedure on_close_clicked
    (sender    : access Guiyom.Widget.Button.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (user_data);
  begin
    close_owning_window (Guiyom.Widget.Widget_Access(sender));
  end on_close_clicked;


  function create
    (context          : Guiyom.Session.Context_Access;
     application_name : String;
     transient_for    : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     modal            : Boolean := True;
     logo_path        : String := "";
     version          : String := "";
     description      : String := "";
     copyright_notice : String := "";
     license_text     : String := "";
     website_text     : String := "";
     website_uri      : String := "";
     dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy :=
                          Guiyom.Widget.Window.Destroy_On_Close;
     show_initial_focus_indicator : Boolean := False)
  return Guiyom.Widget.Window.Handle
  is
    root : About_Root_Access := null;
    body_column : Guiyom.Widget.Layout.Column.Column_Access;
    actions : Action_Row_Access;
    close_button : Guiyom.Widget.Button.Button_Access;
    dialog : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root_attached : Boolean := False;
    root_ownership_known : Boolean := True;
    construction_token : Guiyom.Widget.Lock_Token;
    construction_held : Boolean := False;
    boundary_uncertain : Boolean := False;
    window_object : Guiyom.Widget.Widget_Access := null;


    procedure note_cleanup_failure is
    begin
      if context /= null then
        Guiyom.Session.Widget_Bridge.note_lifecycle_failure
          (context.all, Clair.Status.INTERNAL_ERROR);
      end if;
    exception
      when others => null;
    end note_cleanup_failure;

    procedure begin_step is
    begin
      Guiyom.Widget.try_acquire(root.all, construction_token, construction_held);
      if not construction_held then
        raise Program_Error with "About construction owner retired";
      end if;
      construction_held := True;
    end begin_step;

    procedure end_step is
    begin
      construction_held := False;
      boundary_uncertain := True;
      Guiyom.Widget.release(construction_token);
      boundary_uncertain := False;
    end end_step;

    procedure adopt_pending (parent : not null Guiyom.Widget.Widget_Access) is
      child : constant Guiyom.Widget.Widget_Access := root.pending_child;
    begin
      root.pending_parent := parent;
      -- The exact Registry construction owner protects the subtree while
      -- add_child performs its own off-LCBS provider staging.
      end_step;
      parent.add_child(child);
      begin_step;
      root.pending_child := null;
      root.pending_parent := null;
    end adopt_pending;

    -- Scroll_Area adopts content through its internal Scroll_Viewport. The
    -- actual parent is captured after the out-of-LCBS ownership transition,
    -- including on failure, so About's cleanup cannot destroy an adopted
    -- child as though it were still detached.
    procedure adopt_scroll_content
      (area : not null Guiyom.Widget.Scroll_Area.Scroll_Area_Access)
    is
      child : constant Guiyom.Widget.Widget_Access := root.pending_child;

      procedure capture_content_parent is
        parent : constant Guiyom.Widget.Widget_Access := child.get_parent;
      begin
        if parent /= null then
          if parent.get_parent /=
               Guiyom.Widget.Widget_Access(area)
          then
            root.cleanup_uncertain := True;
            raise Program_Error with "About scroll content parent mismatch";
          end if;
          root.pending_parent := parent;
        end if;
      exception
        when others =>
          root.cleanup_uncertain := True;
          raise;
      end capture_content_parent;
    begin
      root.pending_parent := null;
      end_step;
      begin
        area.set_content (child);
      exception
        when failure : others =>
          declare
            primary : Ada.Exceptions.Exception_Occurrence;
          begin
            Ada.Exceptions.Save_Occurrence (primary, failure);
            begin
              capture_content_parent;
            exception
              when others => null;
            end;
            Ada.Exceptions.Reraise_Occurrence (primary);
          end;
      end;
      capture_content_parent;
      if root.pending_parent = null then
        root.cleanup_uncertain := True;
        raise Program_Error with "About scroll content was not adopted";
      end if;
      begin_step;
      root.pending_child := null;
      root.pending_parent := null;
    end adopt_scroll_content;

    procedure add_logo (path : String) is
      row : Logo_Row_Access;
      image : Guiyom.Widget.Image.Image_Access;
    begin
      begin_step;
      root.pending_child := new Logo_Row;
      row := Logo_Row_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(body_column));
      root.pending_child := Guiyom.Widget.Widget_Access(Guiyom.Widget.Image.create(path));
      image := Guiyom.Widget.Image.Image_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(row));
      row.image := image;
      image.set_scaling_mode(Guiyom.Widget.Image.Aspect_Fit);
      image.set_hit_test_enabled(False);
      image.set_visible(True);
      row.set_visible(True);
      end_step;
    end add_logo;

    procedure add_license_body (text : String) is
      page          : Guiyom.Widget.Layout.Column.Column_Access;
      title         : Guiyom.Widget.Label.Label_Access;
      frame         : Guiyom.Widget.Frame.Frame_Access;
      scroll_area   : Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
      text_column   : Guiyom.Widget.Layout.Column.Column_Access;
      label         : Guiyom.Widget.Label.Label_Access;
    begin
      begin_step;
      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Layout.Column.create);
      page := Guiyom.Widget.Layout.Column.Column_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(root));
      root.license_body := Guiyom.Widget.Widget_Access(page);
      root.set_child_grow_weight(root.license_body, 1);
      page.set_spacing(8);
      page.set_visible(False);

      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create("License"));
      title := Guiyom.Widget.Label.Label_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(page));
      title.set_font_size(Guiyom.Fonts.Large);
      title.set_font_weight(Guiyom.Fonts.Bold);
      title.set_horizontal_alignment(Guiyom.Widget.Label.Leading);
      title.set_hit_test_enabled(False);

      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Frame.create (full_bounds_child => True));
      frame := Guiyom.Widget.Frame.Frame_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(page));
      page.set_child_grow_weight(Guiyom.Widget.Widget_Access(frame), 1);

      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Scroll_Area.create
          (horizontal_policy => Guiyom.Widget.Scroll_Area.Never,
           vertical_policy => Guiyom.Widget.Scroll_Area.Automatic,
           horizontal_axis => Guiyom.Widget.Scroll_Viewport.Constrained,
           vertical_axis => Guiyom.Widget.Scroll_Viewport.Scrollable,
           scroll_bar_spacing => 4,
           vertical_track_side_rails =>
             Guiyom.Widget.Scroll_Bar.Frame_Shared_Trailing_Contour));
      scroll_area := Guiyom.Widget.Scroll_Area.Scroll_Area_Access
        (root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(frame));

      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Layout.Column.create);
      text_column := Guiyom.Widget.Layout.Column.Column_Access(root.pending_child);
      adopt_scroll_content(scroll_area);
      text_column.set_padding
        ((left => 12, top => 8, right => 12, bottom => 8));

      root.pending_child := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create(text));
      label := Guiyom.Widget.Label.Label_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(text_column));
      label.set_horizontal_alignment(Guiyom.Widget.Label.Leading);
      label.set_hit_test_enabled(False);
      label.set_visible(True);

      end_step;
    end add_license_body;

    procedure add_label (text : String; prominent : Boolean := False) is
      label : Guiyom.Widget.Label.Label_Access;
    begin
      begin_step;
      root.pending_child := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create(text));
      label := Guiyom.Widget.Label.Label_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(body_column));
      label.set_horizontal_alignment(Guiyom.Widget.Label.Center);
      if prominent then
        label.set_font_size(APPLICATION_NAME_FONT_SIZE);
        label.set_font_weight(Guiyom.Fonts.Bold);
      end if;
      end_step;
    end add_label;

    function add_action (text : String; license_action : Boolean)
      return Guiyom.Widget.Button.Button_Access
    is
      button : Guiyom.Widget.Button.Button_Access;
    begin
      root.pending_child := Guiyom.Widget.Widget_Access(Guiyom.Widget.Button.create(text));
      button := Guiyom.Widget.Button.Button_Access(root.pending_child);
      adopt_pending(Guiyom.Widget.Widget_Access(actions));
      button.set_click_handler
        ((if license_action then on_license_clicked'access else on_close_clicked'access));
      return button;
    end add_action;
    procedure compose_about
      (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
    begin
      window_object := owner;
    root := new About_Root;
    root.set_visible(False);
    begin
      window_object.add_child(Guiyom.Widget.Widget_Access(root));
      root_attached := True;
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          root_ownership_known := False;
          begin
            root_attached := root.get_parent /= null;
            root_ownership_known := True;
          exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end;
    begin_step;
    root.set_spacing(12);
    root.set_padding((left => 12, top => 12, right => 12, bottom => 12));
    root.pending_child := Guiyom.Widget.Widget_Access(Guiyom.Widget.Layout.Column.create);
    body_column := Guiyom.Widget.Layout.Column.Column_Access(root.pending_child);
    adopt_pending(Guiyom.Widget.Widget_Access(root));
    body_column.set_spacing(12);
    root.set_child_grow_weight(Guiyom.Widget.Widget_Access(body_column), 1);
    root.normal_body := Guiyom.Widget.Widget_Access(body_column);
    end_step;
    if license_text'length > 0 then add_license_body(license_text); end if;
    if logo_path'length > 0 then add_logo(logo_path); end if;
    add_label(application_name, prominent => True);
    if version'length > 0 then add_label(version); end if;
    if description'length > 0 then add_label(description); end if;
    if website_text'length > 0 then
      begin_step;
      root.pending_child := new Website_Hyperlink;
      declare
        link : constant Website_Hyperlink_Access := Website_Hyperlink_Access(root.pending_child);
      begin
        adopt_pending(Guiyom.Widget.Widget_Access(body_column));
        link.uri := Ada.Strings.Unbounded.To_Unbounded_String(website_uri);
        link.session := context;
        Guiyom.Widget.Hyperlink.Internal.initialize(link.all, website_text);
      end;
      end_step;
    end if;
    if copyright_notice'length > 0 then add_label(copyright_notice); end if;
    begin_step;
    root.pending_child := new Action_Row;
    actions := Action_Row_Access(root.pending_child);
    adopt_pending(Guiyom.Widget.Widget_Access(root));
    if license_text'length > 0 then
      root.license_button := add_action("License", True);
      actions.left_primary := Guiyom.Widget.Widget_Access(root.license_button);
      root.back_button := add_action("Back", True);
      actions.left_alternate := Guiyom.Widget.Widget_Access(root.back_button);
      root.back_button.set_visible(False);
    end if;
    close_button := add_action("Close", False);
    actions.right_action := Guiyom.Widget.Widget_Access(close_button);
    actions.set_visible(True);
    root.set_visible(True);
    end_step;

      declare
        package Planning renames Guiyom.Widget.Layout.Box.Planning;
        package WI renames Guiyom.Widget.Window_Impl;
        root_parameters, body_parameters : Planning.Parameters;
        outer_constraints, body_constraints, row_constraints : Guiyom.Measure_Constraints;
        items : WI.Initial_Measurement_Items(1 .. 8);
        count : Natural := 0;
        body_count : Natural := 0;
        body_values : Planning.Child_Inputs(1 .. 6);
        body_item_indices : array (1 .. 6) of Natural := [others => 0];
        primary_index, alternate_index, right_index : Natural := 0;
        paired : constant Boolean := actions.left_primary /= null;

        procedure add_item
          (node, parent : Guiyom.Widget.Widget_Access;
           kind : WI.Initial_Measurement_Kind;
           constraints : Guiyom.Measure_Constraints;
           index : out Natural) is
        begin
          count := count + 1;
          index := count;
          items(count) := (kind => kind, widget => node, parent => parent,
            expected_tag => node.all'Tag, constraints => constraints,
            measurement => (others => (others => 0)), others => <>);
        end add_item;

        function assemble(values : WI.Initial_Measurement_Items) return Guiyom.Size is
          body_result, actions_result, root_result : Guiyom.Measure_Result;
          empty : constant Guiyom.Measure_Result := (others => (others => 0));
        begin
          for i in 1 .. body_count loop
            if body_item_indices(i) /= 0 then
              body_values(i).measurement := values(body_item_indices(i)).measurement;
            end if;
          end loop;
          body_result := Planning.measure(body_parameters, body_values(1 .. body_count));
          actions_result := action_measurement
            ((if primary_index = 0 then empty else values(primary_index).measurement),
             (if alternate_index = 0 then empty else values(alternate_index).measurement),
             values(right_index).measurement, paired);
          root_result := Planning.measure
            (root_parameters,
             [(measurement => body_result, grow => 1, visible => True),
              (measurement => actions_result, grow => 0, visible => True)]);
          return (INITIAL_WIDTH, root_result.preferred.height);
        end assemble;
      begin
        begin_step;
        root_parameters := Planning.capture_parameters_locked
          (Guiyom.Widget.Layout.Box.Object(root.all), Guiyom.Widget.Layout.Box.Vertical);
        body_parameters := Planning.capture_parameters_locked
          (Guiyom.Widget.Layout.Box.Object(body_column.all), Guiyom.Widget.Layout.Box.Vertical);
        outer_constraints :=
          (horizontal => (minimum => 0, maximum => Guiyom.finite_limit(INITIAL_WIDTH)),
           vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
        row_constraints := Planning.child_constraints(root_parameters, outer_constraints);
        body_constraints := Planning.child_constraints(body_parameters, row_constraints);
        for child of Guiyom.Widget.Object(body_column.all).children loop
          if child.is_visible then
            body_count := body_count + 1;
            body_values(body_count) := (others => <>);
            body_values(body_count).visible := True;
            if child.all in Logo_Row'Class then
              body_values(body_count).measurement :=
                on_measure(Logo_Row(child.all), body_constraints);
            elsif child.all in Website_Hyperlink'Class then
              add_item(child, Guiyom.Widget.Widget_Access(body_column),
                WI.Initial_Website, body_constraints, body_item_indices(body_count));
            else
              add_item(child, Guiyom.Widget.Widget_Access(body_column),
                WI.Initial_Label, body_constraints, body_item_indices(body_count));
            end if;
          end if;
        end loop;
        if paired then
          add_item(actions.left_primary, Guiyom.Widget.Widget_Access(actions),
            WI.Initial_Action, action_constraints(row_constraints, True), primary_index);
          add_item(actions.left_alternate, Guiyom.Widget.Widget_Access(actions),
            WI.Initial_Action, action_constraints(row_constraints, True), alternate_index);
        end if;
        add_item(actions.right_action, Guiyom.Widget.Widget_Access(actions),
          WI.Initial_Action, action_constraints(row_constraints, paired), right_index);
        end_step;
        WI.prepare_about_measurements
          (WI.from_widget(owner), items(1 .. count), assemble'access, size);
      end;
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
          detached : Guiyom.Widget.Widget_Access;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          if construction_held then
            begin end_step; exception when others => null; end;
          end if;
          if boundary_uncertain or else not root_ownership_known then
            Guiyom.Widget.Window_Impl.quarantine_about_construction
              (Guiyom.Widget.Window_Impl.from_widget(owner));
          elsif root /= null and then not root_attached then
            detached := Guiyom.Widget.Widget_Access(root);
            root := null;
            begin Guiyom.Widget.destroy(detached);
            exception when others => note_cleanup_failure; end;
          end if;
          root := null; -- Attached storage remains with the constructor owner.
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end compose_about;
  begin
    if application_name'length = 0 then
      raise Constraint_Error with "Guiyom.Widget.About_Dialog: application name must not be empty";
    end if;
    if (website_text'length = 0) /= (website_uri'length = 0) then
      raise Constraint_Error with "Guiyom.Widget.About_Dialog: website text and URI must be paired";
    end if;
    begin
      dialog := Guiyom.Widget.Window.Construction.create_about
        (context, INITIAL_WIDTH, "About " & application_name, transient_for,
         dismissal_policy, compose_about'access);
    exception
      when Guiyom.Session.Widget_Bridge.Initial_Fixed_Size_Unsupported =>
        raise Unsupported_Fixed_Size with "About fixed-size control unavailable";
    end;
    if not dialog.set_resizable(False) then
      raise Unsupported_Fixed_Size with "About fixed-size control became unavailable";
    end if;
    dialog.set_modal(modal);
    dialog.request_widget_focus
      (Guiyom.Widget.Widget_Access(close_button),
       show_indicator => show_initial_focus_indicator);
    dialog.set_visible(True);
    root := null;
    return dialog;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if not dialog.is_null then
          begin Guiyom.Widget.Window.destroy(dialog);
          exception when others => note_cleanup_failure; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end create;

end Guiyom.Widget.About_Dialog;
