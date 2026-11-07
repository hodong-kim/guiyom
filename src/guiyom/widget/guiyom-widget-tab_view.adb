-- ============================================================================
-- guiyom-widget-tab_view.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Ada.Containers;
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Render_Resources;

package body Guiyom.Widget.Tab_View is

  use Ada.Strings.Unbounded;
  use type Ada.Containers.Count_Type;
  use type Clair.Status.Code;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Theme.Visual_State;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  HEADER_WHEEL_STEP : constant Guiyom.Extent := 96;

  function header_size
    (extents : Guiyom.Text_Layout.Extents;
     pad_x, pad_y, minimum : Guiyom.Extent) return Guiyom.Size
  is
    inset_x : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (pad_x, 2);
    inset_y : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (pad_y, 2);
  begin
    return
      (width => Guiyom.Extent'max
         (minimum, Guiyom.Widget.saturating_add
            (Guiyom.Widget.to_extent (extents.width), inset_x)),
       height => Guiyom.Extent'max
         (minimum, Guiyom.Widget.saturating_add
            (Guiyom.Widget.to_extent (extents.height), inset_y)));
  end header_size;

  function selected_page_constraints
    (constraints : Guiyom.Measure_Constraints;
     header_height : Guiyom.Extent) return Guiyom.Measure_Constraints is
  begin
    return Guiyom.Widget.loose_constraints
      (constraints, vertical_inset => header_height);
  end selected_page_constraints;

  function compose_measurement
    (selected_header_width, header_height : Guiyom.Extent;
     selected_page : Guiyom.Measure_Result) return Guiyom.Measure_Result is
  begin
    return
      (minimum =>
         (width => Guiyom.Extent'max
            (selected_header_width, selected_page.minimum.width),
          height => Guiyom.Widget.saturating_add
            (header_height, selected_page.minimum.height)),
       preferred =>
         (width => Guiyom.Extent'max
            (selected_header_width, selected_page.preferred.width),
          height => Guiyom.Widget.saturating_add
            (header_height, selected_page.preferred.height)));
  end compose_measurement;

  function selected_page_allocation
    (allocation : Guiyom.Rect;
     header_height : Guiyom.Extent) return Guiyom.Rect
  is
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    page_y : constant Guiyom.Extent :=
      Guiyom.Extent'min (header_height, allocated_height);
  begin
    return
      (x => 0, y => Guiyom.Coord(page_y), width => allocation.width,
       height => Guiyom.Coord(allocated_height - page_y));
  end selected_page_allocation;

  function saturating_add_coord_extent
    (left  : Guiyom.Coord;
     right : Guiyom.Extent) return Guiyom.Coord is
  begin
    if left > Guiyom.Coord'last - Guiyom.Coord(right) then
      return Guiyom.Coord'last;
    end if;
    return left + Guiyom.Coord(right);
  end saturating_add_coord_extent;

  function wheel_movement
    (wheel_delta : Guiyom.Coord; unit : Guiyom.Events.Scroll_Unit)
    return Guiyom.Extent
  is
    use type Guiyom.Events.Scroll_Unit;
    magnitude : Guiyom.Extent;
  begin
    if wheel_delta = 0 then
      return 0;
    elsif wheel_delta = Guiyom.Coord'first then
      magnitude := Guiyom.Extent'last;
    elsif wheel_delta < 0 then
      magnitude := Guiyom.Extent(-wheel_delta);
    else
      magnitude := Guiyom.Extent(wheel_delta);
    end if;

    if unit = Guiyom.Events.Logical_Distance then
      return magnitude;
    elsif magnitude > Guiyom.Extent'last / HEADER_WHEEL_STEP then
      return Guiyom.Extent'last;
    end if;
    return magnitude * HEADER_WHEEL_STEP;
  end wheel_movement;

  function maximum_header_offset_locked
    (self : Object) return Guiyom.Extent is
  begin
    if self.header_content_width <= self.header_viewport_width then
      return 0;
    end if;
    return self.header_content_width - self.header_viewport_width;
  end maximum_header_offset_locked;

  procedure recompute_visible_cursor_locked (self : in out Object)
  is
    start : Guiyom.Extent := 0;
    finish : Guiyom.Extent;
  begin
    if self.pages.is_empty then
      self.first_visible_index := 0;
      self.first_visible_start := 0;
      self.header_offset := 0;
      return;
    end if;

    if self.header_content_width = 0 then
      self.first_visible_index := Natural(self.pages.first_index);
      self.first_visible_start := 0;
      return;
    end if;

    for index in self.pages.first_index .. self.pages.last_index loop
      finish := Guiyom.Widget.saturating_add
        (start, self.pages(index).header_width);
      if finish > self.header_offset or else index = self.pages.last_index then
        self.first_visible_index := Natural(index);
        self.first_visible_start := start;
        return;
      end if;
      start := finish;
    end loop;
  end recompute_visible_cursor_locked;

  procedure clamp_header_offset_locked (self : in out Object) is
  begin
    self.header_offset := Guiyom.Extent'min
      (self.header_offset, maximum_header_offset_locked (self));
    recompute_visible_cursor_locked (self);
  end clamp_header_offset_locked;

  procedure ensure_selected_visible_locked (self : in out Object)
  is
    selected_start : Guiyom.Extent := 0;
    selected_end   : Guiyom.Extent;
    viewport_end   : Guiyom.Extent;
  begin
    if self.pages.is_empty or else self.selected_index = 0 then
      clamp_header_offset_locked (self);
      return;
    end if;

    if self.selected_index > 1 then
      for index in
        self.pages.first_index .. Positive(self.selected_index - 1)
      loop
        selected_start := Guiyom.Widget.saturating_add
          (selected_start, self.pages(index).header_width);
      end loop;
    end if;

    selected_end := Guiyom.Widget.saturating_add
      (selected_start, self.pages(self.selected_index).header_width);

    if self.header_viewport_width = 0 then
      clamp_header_offset_locked (self);
      return;
    end if;

    viewport_end := Guiyom.Widget.saturating_add
      (self.header_offset, self.header_viewport_width);
    if selected_start < self.header_offset then
      self.header_offset := selected_start;
    elsif selected_end > viewport_end then
      if self.pages(self.selected_index).header_width >=
         self.header_viewport_width
      then
        self.header_offset := selected_start;
      else
        self.header_offset := selected_end - self.header_viewport_width;
      end if;
    end if;

    clamp_header_offset_locked (self);
  end ensure_selected_visible_locked;

  function is_header_coordinate_locked
    (self : Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Boolean is
  begin
    return x >= 0 and then y >= 0 and then
      Guiyom.Extent(x) < self.header_viewport_width and then
      Guiyom.Extent(y) < self.header_height;
  end is_header_coordinate_locked;

  function header_index_at_locked
    (self : in out Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Natural
  is
    target : Guiyom.Extent;
    start  : Guiyom.Extent;
    finish : Guiyom.Extent;
    viewport_end : Guiyom.Extent;
  begin
    if not is_header_coordinate_locked (self, x, y) or else
       self.pages.is_empty
    then
      return 0;
    end if;

    if self.first_visible_index = 0 then
      recompute_visible_cursor_locked (self);
    end if;

    target := Guiyom.Widget.saturating_add
      (self.header_offset, Guiyom.Extent(x));
    start := self.first_visible_start;
    viewport_end := Guiyom.Widget.saturating_add
      (self.header_offset, self.header_viewport_width);

    for index in
      Positive(self.first_visible_index) .. self.pages.last_index
    loop
      exit when start >= viewport_end;
      finish := Guiyom.Widget.saturating_add
        (start, self.pages(index).header_width);
      if target < finish then
        return Natural(index);
      end if;
      start := finish;
    end loop;
    return 0;
  end header_index_at_locked;

  procedure destroy_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access)
  is
    status : Clair.Status.Code;
  begin
    if layout = null then
      return;
    end if;

    if factory = null then
      raise Program_Error with
        "Guiyom.Tab_View: header layout has no owning factory";
    end if;

    status := factory.destroy_layout (layout);
    if status /= Clair.Status.OK or else layout /= null then
      raise Program_Error with
        "Guiyom.Tab_View: header layout destruction failed";
    end if;
  end destroy_layout;

  procedure clear_header_layout_locked
    (self  : in out Object;
     index : Positive) is
  begin
    -- Detach preparation may discard this cache and subsequently fail before
    -- the page relationship/revision commits. Never bless the lost headers.
    self.prepared_mode := Invalid_Cache;
    if self.pages(index).header_cleanup_failed then
      raise Program_Error with
        "Guiyom.Tab_View: ambiguous header cleanup cannot be retried";
    end if;
    if self.pages(index).header_layout /= null then
      self.pages(index).header_cleanup_failed := True;
      destroy_layout
        (self.pages(index).layout_factory,
         self.pages(index).header_layout);
      self.pages(index).header_cleanup_failed := False;
    end if;
    self.pages(index).layout_factory := null;
    self.pages(index).header_width   := 0;
    self.pages(index).header_height  := 0;
  end clear_header_layout_locked;

  procedure synchronize_header_layout_locked
    (self    : in out Object;
     index   : Positive;
     theme   : Guiyom.Theme.Definition;
     font    : Guiyom.Fonts.Description;
     pad_x   : Guiyom.Extent;
     pad_y   : Guiyom.Extent;
     minimum : Guiyom.Extent)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      self.text_layout_factory;
    layout  : Guiyom.Text_Layout.Layout_Access :=
      self.pages(index).header_layout;
    status  : Clair.Status.Code;
    extents : Guiyom.Text_Layout.Extents;
    measured_header : Guiyom.Size;
  begin
    if self.pages(index).header_cleanup_failed then
      raise Program_Error with
        "Guiyom.Tab_View: header layout cleanup is quarantined";
    end if;
    if factory = null then
      if layout /= null or else self.pages(index).layout_factory /= null then
        raise Program_Error with
          "Guiyom.Tab_View: header layout survived factory removal";
      end if;
      self.pages(index).header_width  := minimum;
      self.pages(index).header_height := minimum;
      return;
    end if;

    if layout /= null and then self.pages(index).layout_factory /= factory then
      raise Program_Error with
        "Guiyom.Tab_View: header layout factory mismatch";
    end if;

    if layout = null then
      status := factory.create_layout (layout);
      if status /= Clair.Status.OK or else layout = null then
        raise Program_Error with
          "Guiyom.Tab_View: header layout creation failed";
      end if;

      -- Publish exact ownership immediately after successful creation.  Later
      -- text/font/layout computation may fail, but the cache then remains an
      -- owned retryable object instead of a local candidate that cleanup could
      -- lose if factory destruction also fails.
      self.pages(index).header_layout  := layout;
      self.pages(index).layout_factory := factory;
    end if;

    if layout.get_text /= To_String(self.pages(index).title) then
      layout.set_text (To_String(self.pages(index).title));
    end if;
    if layout.get_font_description /= font then
      layout.set_font_description (font);
    end if;
    layout.set_max_width (-1);
    layout.set_wrap_mode (Guiyom.Text_Layout.None);
    layout.set_text_color
      (
         (theme.palette.control_fg(Guiyom.Theme.Normal)));
    extents := layout.get_extents;

    measured_header := header_size (extents, pad_x, pad_y, minimum);
    self.pages(index).header_width := measured_header.width;
    self.pages(index).header_height := measured_header.height;
  end synchronize_header_layout_locked;

  procedure clear_pending_page_locked (self : in out Object) is
  begin
    self.pending_page :=
      (widget => null, title => Null_Unbounded_String, others => <>);
    self.pending_page_valid := False;
  end clear_pending_page_locked;

  procedure validate_pages_locked (self : Object) is
  begin
    if self.pages.length /= self.children.length then
      raise Program_Error with
        "Guiyom.Tab_View: page metadata is inconsistent with child order";
    end if;

    if not self.pages.is_empty then
      for index in self.pages.first_index .. self.pages.last_index loop
        if self.pages(index).widget = null or else
           self.pages(index).widget /= self.children(index)
        then
          raise Program_Error with
            "Guiyom.Tab_View: page child is inconsistent with child order";
        end if;
      end loop;
    end if;

    if self.pages.is_empty then
      if self.selected_index /= 0 then
        raise Program_Error with
          "Guiyom.Tab_View: empty page set has a selected index";
      end if;
    elsif self.selected_index not in
      self.pages.first_index .. self.pages.last_index
    then
      raise Program_Error with
        "Guiyom.Tab_View: selected index is outside the page range";
    end if;
  end validate_pages_locked;

  procedure require_alive_locked (self : Object) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Tab_View: operation requires an Alive Tab_View";
    end if;
  end require_alive_locked;

  procedure set_selection_changed_handler
    (self      : in out Object;
     handler   : Selection_Changed_Handler;
     user_data : System.Address := System.Null_Address)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_alive_locked (self);
      self.selection_handler := handler;
      self.selection_data := user_data;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_selection_changed_handler;

  procedure on_selection_changed (self : in out Object)
  is
    handler   : Selection_Changed_Handler;
    user_data : System.Address;
    token     : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_alive_locked (self);
      handler := self.selection_handler;
      user_data := self.selection_data;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if handler /= null then
      handler (self'unchecked_access, user_data);
    end if;
  end on_selection_changed;

  procedure notify_selection_changed (self : in out Object)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    if not Guiyom.Widget.retain_live (self_ref) then
      raise Program_Error with
        "Guiyom.Tab_View: selection notification requires an Alive Tab_View";
    end if;

    begin
      Guiyom.Widget.Tab_View.Object'class(self).on_selection_changed;
    exception
      when others =>
        Guiyom.Widget.release_live (self_ref);
        raise;
    end;

    Guiyom.Widget.release_live (self_ref);
  end notify_selection_changed;

  function create return Tab_View_Access
  is
    self : constant Tab_View_Access := new Object;
  begin
    -- The concrete control owns one focus target for its complete header strip.
    -- Derived callers that bypass create remain responsible for their own
    -- construction policy, as with other extensible Widget types.
    Guiyom.Widget.Object(self.all).is_focusable := True;
    return self;
  end create;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access) is
  begin
    if not self.pending_page_valid or else
       self.pending_page.widget /= child
    then
      raise Program_Error with
        "Guiyom.Tab_View: direct child attachment requires add_page";
    end if;
  end validate_child_attachment_locked;

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive) is
  begin
    if not self.pending_page_valid or else
       self.pending_page.widget /= child
    then
      raise Program_Error with
        "Guiyom.Tab_View: child attachment has no page metadata";
    end if;

    if Ada.Containers.Count_Type(index) /= self.children.length or else
       self.pages.length + 1 /= self.children.length
    then
      raise Program_Error with
        "Guiyom.Tab_View: child attach metadata index is inconsistent";
    end if;

    self.pages.reserve_capacity (self.children.length);
    self.pages.append (self.pending_page);
    -- Keep the pending token until attach_child_locked finishes the parent /
    -- factory transition.  If that last step fails, the detach hook recognizes
    -- the same token and rolls this metadata append back with the topology.
  end on_child_attached_locked;

  overriding procedure prepare_child_detachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    successor : Guiyom.Widget.Widget_Access := null;

    procedure prepare_visible (widget : Guiyom.Widget.Widget_Access) is
    begin
      if widget /= null and then not widget.is_visible then
        Guiyom.Widget.invalidate_pointer_local_locked
          (widget.all, Guiyom.Widget.Pointer_Input,
           invalidate_focus_receipt => False);
      end if;
    end prepare_visible;
  begin
    validate_pages_locked (self);
    if index not in
         self.children.first_index .. self.children.last_index or else
       self.children(index) /= child or else
       self.pages(index).widget /= child
    then
      raise Program_Error with
        "Guiyom.Tab_View: child detach metadata index is inconsistent";
    end if;

    if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       self.pending_detach_page /= child
    then
      raise Program_Error with
        "Guiyom.Tab_View: direct child removal requires detach_page";
    end if;

    -- A failed detach may discard a derived header cache, but its page,
    -- selection and admission token stay owned until the structural commit.
    clear_header_layout_locked (self, index);
    if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
      prepare_visible (child);
      if self.pages.length > 1 then
        if Natural(index) /= self.selected_index then
          successor := self.pages(self.selected_index).widget;
        elsif index < self.pages.last_index then
          successor := self.pages(index + 1).widget;
        else
          successor := self.pages(index - 1).widget;
        end if;
        prepare_visible (successor);
      end if;
    end if;
  end prepare_child_detachment_locked;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive)
  is
    explicit_detach : constant Boolean :=
      self.pending_detach_page = child;
    attach_rollback : constant Boolean :=
      self.pending_page_valid and then self.pending_page.widget = child;
    old_count     : Ada.Containers.Count_Type;
    old_selected  : Natural;
  begin
    -- attach_child_locked invokes the detach hook if its final parent/factory
    -- transition fails after on_child_attached_locked appended metadata.  This
    -- is an uncommitted add_page transaction: remove only that just-appended
    -- metadata and leave the externally visible selection untouched.
    if attach_rollback then
      if index not in
           self.children.first_index .. self.children.last_index or else
         self.children(index) /= child or else
         index not in self.pages.first_index .. self.pages.last_index or else
         self.pages(index).widget /= child
      then
        raise Program_Error with
          "Guiyom.Tab_View: attach rollback metadata is inconsistent";
      end if;
      self.pages.delete (index);
      return;
    end if;

    validate_pages_locked (self);

    if index not in
         self.children.first_index .. self.children.last_index or else
       self.children(index) /= child or else
       self.pages(index).widget /= child
    then
      raise Program_Error with
        "Guiyom.Tab_View: child detach metadata index is inconsistent";
    end if;

    -- Live structural mutation must use detach_page so selection semantics and
    -- ownership transfer remain explicit.  Lifecycle teardown remains owned by
    -- the ordinary Widget finalization path.
    if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       not explicit_detach
    then
      raise Program_Error with
        "Guiyom.Tab_View: direct child removal requires detach_page";
    end if;

    old_count    := self.pages.length;
    old_selected := self.selected_index;

    if explicit_detach then
      self.pending_detach_page := null;
    end if;

    if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
      -- Input retirement ran against the old attached boundary in preparation.
      -- This final relationship commit invokes no child callbacks.
      child.is_visible := True;
    end if;

    self.pages.delete (index);
    self.header_height := 0;

    if self.hovered_index = Natural(index) then
      self.hovered_index := 0;
    elsif self.hovered_index > Natural(index) then
      self.hovered_index := self.hovered_index - 1;
    end if;
    if self.pressed_index = Natural(index) then
      self.pressed_index := 0;
    elsif self.pressed_index > Natural(index) then
      self.pressed_index := self.pressed_index - 1;
    end if;

    if old_count = 1 then
      self.selected_index := 0;
    elsif Natural(index) < old_selected then
      self.selected_index := old_selected - 1;
    elsif Natural(index) = old_selected then
      if Ada.Containers.Count_Type(index) <= self.pages.length then
        self.selected_index := Natural(index);
      else
        self.selected_index := Natural(self.pages.length);
      end if;
    end if;

    self.header_content_width := 0;
    if not self.pages.is_empty then
      for page_index in self.pages.first_index .. self.pages.last_index loop
        self.header_content_width := Guiyom.Widget.saturating_add
          (self.header_content_width, self.pages(page_index).header_width);
      end loop;
    end if;
    ensure_selected_visible_locked (self);

    if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       self.selected_index /= 0
    then
      self.pages(self.selected_index).widget.is_visible := True;
    end if;
  end on_child_detached_locked;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access)
  is
    pragma unreferenced (current);
  begin
    self.prepared_mode := Invalid_Cache;
    if self.pages.is_empty then
      self.header_height         := 0;
      self.header_content_width  := 0;
      self.header_offset         := 0;
      self.first_visible_index   := 0;
      self.first_visible_start   := 0;
      return;
    end if;

    for index in self.pages.first_index .. self.pages.last_index loop
      if self.pages(index).header_layout /= null and then
         self.pages(index).layout_factory /= previous
      then
        raise Program_Error with
          "Guiyom.Tab_View: header layout owner does not match old factory";
      end if;
      clear_header_layout_locked (self, index);
    end loop;

    self.header_height         := 0;
    self.header_content_width  := 0;
    self.first_visible_index   := 0;
    self.first_visible_start   := 0;
    clamp_header_offset_locked (self);
  end on_text_layout_factory_changed;

  procedure add_page
    (self  : in out Object;
     title : String;
     page  : not null Guiyom.Widget.Widget_Access)
  is
    candidate : Page_Entry;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    parent         : Guiyom.Widget.Widget_Access := null;
    previous_image_factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    binding_prepared : Boolean := False;
    self_retained  : Boolean := False;
    page_retained  : Boolean := False;
    first_page     : Boolean := False;
    child_changed  : Boolean;
    token          : Guiyom.Widget.Lock_Token;
  begin
    if title'length = 0 then
      raise Constraint_Error with
        "Guiyom.Tab_View: page title must not be empty";
    end if;

    candidate :=
      (widget => page, title => To_Unbounded_String(title), others => <>);

    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Tab_View: add_page requires an Alive Tab_View";
    end if;

    page_retained := Guiyom.Widget.retain_live (page);
    if not page_retained then
      raise Program_Error with
        "Guiyom.Tab_View: add_page requires an Alive page";
    end if;

    parent := page.get_parent_retained;
    if parent /= null then
      Guiyom.Widget.release_live (parent);
      parent := null;
      raise Constraint_Error with
        "Guiyom.Tab_View: add_page requires an unattached page";
    end if;

    Guiyom.Widget.prepare_child_image_resource_binding
      (Guiyom.Widget.Object'class(self), page, previous_image_factory);
    binding_prepared := True;

    self.acquire (token);
    begin
      require_alive_locked (self);
      validate_pages_locked (self);

      if Guiyom.Widget.child_index_locked
           (Guiyom.Widget.Object(self), page) /= 0
      then
        raise Constraint_Error with
          "Guiyom.Tab_View: page is already attached";
      end if;

      self.children.reserve_capacity (self.children.length + 1);
      self.pages.reserve_capacity (self.pages.length + 1);
      self.pending_page       := candidate;
      self.pending_page_valid := True;

      begin
        Guiyom.Widget.attach_child_locked
          (Guiyom.Widget.Object(self), page);
      exception
        when others =>
          clear_pending_page_locked (self);
          raise;
      end;

      if not self.pending_page_valid or else
         self.pending_page.widget /= page
      then
        raise Program_Error with
          "Guiyom.Tab_View: page attachment lost its admission metadata";
      end if;
      clear_pending_page_locked (self);

      first_page := self.selected_index = 0;
      if first_page then
        self.selected_index := 1;
        Guiyom.Widget.set_visible_locked
          (Guiyom.Widget.Object(page.all), True, child_changed);
      else
        Guiyom.Widget.set_visible_locked
          (Guiyom.Widget.Object(page.all), False, child_changed);
      end if;

      validate_pages_locked (self);
    exception
      when others =>
        clear_pending_page_locked (self);
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    Guiyom.Widget.refresh_image_resource_factory_resources (page.all);
    binding_prepared := False;

    Guiyom.Widget.Object'class(self).invalidate_layout;
    if first_page then
      notify_selection_changed (self);
    end if;

    page_retained := False;
    Guiyom.Widget.release_live (page);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when failure : others =>
      declare
        primary_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_error  : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;

        procedure note_cleanup_failure
          (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.save_occurrence (cleanup_error, error);
            cleanup_failed := True;
          end if;
        end note_cleanup_failure;
      begin
        Ada.Exceptions.save_occurrence (primary_error, failure);

        if parent /= null then
          declare
            owned : constant Guiyom.Widget.Widget_Access := parent;
          begin
            parent := null;
            begin
              Guiyom.Widget.release_live (owned);
            exception
              when error : others => note_cleanup_failure (error);
            end;
          end;
        end if;

        if binding_prepared then
          begin
            if page.get_parent = null then
              Guiyom.Widget.bind_image_resource_factory
                (page.all, previous_image_factory);
            end if;
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if page_retained then
          page_retained := False;
          begin
            Guiyom.Widget.release_live (page);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;
        if self_retained then
          self_retained := False;
          begin
            Guiyom.Widget.release_live (self_ref);
          exception
            when error : others => note_cleanup_failure (error);
          end;
        end if;

        if cleanup_failed then
          Ada.Exceptions.raise_exception
            (Ada.Exceptions.exception_identity (primary_error),
             "Guiyom.Tab_View: add_page cleanup failed; primary=" &
             Ada.Exceptions.exception_name (primary_error) &
             ", cleanup=" & Ada.Exceptions.exception_name (cleanup_error));
        end if;
        Ada.Exceptions.reraise_occurrence (primary_error);
      end;
  end add_page;

  function detach_page
    (self  : in out Object;
     index : Positive) return Guiyom.Widget.Widget_Access
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    page                : Guiyom.Widget.Widget_Access := null;
    captured_to_release : Guiyom.Widget.Widget_Access := null;
    self_retained       : Boolean := False;
    page_retained       : Boolean := False;
    selection_changed   : Boolean := False;
    token               : Guiyom.Widget.Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Tab_View: detach_page requires an Alive Tab_View";
    end if;

    self.acquire (token);
    begin
      require_alive_locked (self);
      validate_pages_locked (self);
      if self.pages.is_empty or else
         index not in self.pages.first_index .. self.pages.last_index
      then
        raise Constraint_Error with
          "Guiyom.Tab_View: detached index is outside the page range";
      end if;

      page := self.pages(index).widget;
      if page = null or else not Guiyom.Widget.retain_live (page) then
        raise Program_Error with
          "Guiyom.Tab_View: detached page is not live";
      end if;
      page_retained := True;
      selection_changed := Natural(index) = self.selected_index;
      self.pending_detach_page := page;

      begin
        Guiyom.Widget.detach_child_locked
          (Guiyom.Widget.Object(self), page, captured_to_release,
           focus_transition, focus_fallback => self_ref);
      exception
        when others =>
          if self.pending_detach_page = page then
            self.pending_detach_page := null;
          end if;
          raise;
      end;

      if self.pending_detach_page = page then
        self.pending_detach_page := null;
        raise Program_Error with
          "Guiyom.Tab_View: page detachment did not consume admission state";
      end if;
      validate_pages_locked (self);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    Guiyom.Widget.complete_focus_transition (focus_transition);

    if captured_to_release /= null then
      Guiyom.Widget.release_live (captured_to_release);
      captured_to_release := null;
    end if;

    Guiyom.Widget.refresh_image_resource_factory_resources (page.all);
    Guiyom.Widget.Object'class(self).invalidate_layout;
    if selection_changed then
      notify_selection_changed (self);
    end if;

    page_retained := False;
    Guiyom.Widget.release_live (page);
    self_retained := False;
    Guiyom.Widget.release_live (self_ref);
    return page;
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      if captured_to_release /= null then
        Guiyom.Widget.release_live (captured_to_release);
      end if;
      if page_retained then
        Guiyom.Widget.release_live (page);
      end if;
      if self_retained then
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end detach_page;

  function get_page_count (self : in out Object) return Natural
  is
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      validate_pages_locked (self);
      result := Natural(self.pages.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end get_page_count;

  function get_selected_index (self : in out Object) return Natural
  is
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      validate_pages_locked (self);
      result := self.selected_index;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end get_selected_index;

  procedure apply_selection_request
    (self : in out Object;
     index : Positive;
     keyboard_context : Guiyom.Widget.Focus_Context :=
       Guiyom.Widget.NO_FOCUS_CONTEXT)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    self_retained : Boolean := False;
    changed       : Boolean := False;
    viewport_changed : Boolean := False;
    old_offset    : Guiyom.Extent;
    child_changed : Boolean;
    old_index     : Natural;
    old_page      : Guiyom.Widget.Widget_Access := null;
    token         : Guiyom.Widget.Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    indicator_transition : Guiyom.Widget.Focus_Transition;
    admitted : Boolean := False;
  begin
    self_retained := Guiyom.Widget.retain_live (self_ref);
    if not self_retained then
      raise Program_Error with
        "Guiyom.Tab_View: selection requires an Alive Tab_View";
    end if;

    self.acquire (token);
    begin
      require_alive_locked (self);
      validate_pages_locked (self);
      if keyboard_context.target = null or else
        (keyboard_context.focused and then
         Guiyom.Widget.focus_context_current_locked (self, keyboard_context)
         and then not self.pages.is_empty and then
         index in self.pages.first_index .. self.pages.last_index)
      then
        admitted := True;
        if self.pages.is_empty or else
           index not in self.pages.first_index .. self.pages.last_index
        then
          raise Constraint_Error with
            "Guiyom.Tab_View: selected index is outside the page range";
        end if;

        old_index := self.selected_index;
        changed   := old_index /= Natural(index);
        if changed then
          old_page := self.pages(old_index).widget;
          -- Reject a fallible fallback preflight before changing selection.
          -- Subsequent hiding may invalidate the old notification receipt, but
          -- its exact mandatory cleanup remains owned by this transition.
          Guiyom.Widget.redirect_focus_if_within_locked
            (Guiyom.Widget.Object(self), old_page, self_ref, focus_transition);
          Guiyom.Widget.set_visible_locked
            (Guiyom.Widget.Object(old_page.all), False, child_changed);
          Guiyom.Widget.set_visible_locked
            (Guiyom.Widget.Object(self.pages(index).widget.all),
             True,
             child_changed);
          Guiyom.Widget.advance_layout_revision_locked (self);
          self.selected_index := Natural(index);
        end if;
        if changed or else keyboard_context.target /= null then
          -- Accepted endpoint navigation also reveals a selection that wheel
          -- input moved offscreen, without publishing a selection change.
          old_offset := self.header_offset;
          ensure_selected_visible_locked (self);
          viewport_changed := old_offset /= self.header_offset;
        end if;
        if keyboard_context.target /= null then
          Guiyom.Widget.request_widget_focus_locked
            (self, self_ref, indicator_transition, only_if_current => True);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    Guiyom.Widget.complete_focus_transition (focus_transition);
    if admitted and then changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
      notify_selection_changed (self);
    elsif admitted and then viewport_changed then
      -- A visible indicator may already be requested, so its transition need
      -- not schedule paint for this viewport-only change.
      Guiyom.Widget.Object'class(self).repaint;
    end if;

    Guiyom.Widget.complete_focus_transition (indicator_transition);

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
          (focus_transition, suppress_failure => True);
        Guiyom.Widget.complete_focus_transition
          (indicator_transition, suppress_failure => True);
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
  end apply_selection_request;

  procedure set_selected_index
    (self : in out Object;
     index : Positive) is
  begin
    apply_selection_request (self, index);
  end set_selected_index;

  procedure set_page_title
    (self  : in out Object;
     index : Positive;
     title : String)
  is
    candidate : constant Unbounded_String := To_Unbounded_String(title);
    changed   : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
  begin
    if title'length = 0 then
      raise Constraint_Error with
        "Guiyom.Tab_View: page title must not be empty";
    end if;

    self.acquire (token);
    begin
      require_alive_locked (self);
      validate_pages_locked (self);
      if self.pages.is_empty or else
         index not in self.pages.first_index .. self.pages.last_index
      then
        raise Constraint_Error with
          "Guiyom.Tab_View: title index is outside the page range";
      end if;

      if self.pages(index).title /= candidate then
        declare
          replacement : Page_Entry := self.pages(index);
        begin
          replacement.title := candidate;
          Guiyom.Widget.advance_layout_revision_locked (self);
          self.pages.replace_element (index, replacement);
          changed := True;
        end;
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
  end set_page_title;

  function get_page_title
    (self  : in out Object;
     index : Positive) return String
  is
    result : Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      validate_pages_locked (self);
      if self.pages.is_empty or else
         index not in self.pages.first_index .. self.pages.last_index
      then
        raise Constraint_Error with
          "Guiyom.Tab_View: title index is outside the page range";
      end if;
      result := self.pages(index).title;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return To_String(result);
  end get_page_title;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    theme   : constant Guiyom.Theme.Definition := self.get_theme;
    metrics : constant Guiyom.Theme.Metrics := theme.metrics;
    scale   : constant Guiyom.Scale_Set := self.get_scales;
    font    : constant Guiyom.Fonts.Description :=
      Guiyom.Fonts.scale_description
        (theme.typography.default_font, scale.text_scale_factor);
    pad_x   : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, scale.display_scale);
    pad_y   : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_padding_vertical, scale.display_scale);
    minimum_target : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent (32, scale.display_scale);
    result : Guiyom.Measure_Result :=
      (minimum   => (width => 0, height => 0),
       preferred => (width => 0, height => 0));
    selected_result : Guiyom.Measure_Result := result;
    selected_header_width : Guiyom.Extent := 0;
  begin
    self.prepared_mode := Invalid_Cache;
    validate_pages_locked (self);
    self.header_height        := 0;
    self.header_content_width := 0;

    if self.pages.is_empty then
      return result;
    end if;

    for index in self.pages.first_index .. self.pages.last_index loop
      synchronize_header_layout_locked
        (self, index, theme, font, pad_x, pad_y, minimum_target);
      self.header_height := Guiyom.Extent'max
        (self.header_height, self.pages(index).header_height);
      self.header_content_width := Guiyom.Widget.saturating_add
        (self.header_content_width, self.pages(index).header_width);
    end loop;

    selected_header_width := self.pages(self.selected_index).header_width;
    self.pages(self.selected_index).widget.measure
      (selected_page_constraints (constraints, self.header_height));
    selected_result :=
      self.pages(self.selected_index).widget.get_measure_result;

    result := compose_measurement
      (selected_header_width, self.header_height, selected_result);
    ensure_selected_visible_locked (self);
    return result;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    page_rect : constant Guiyom.Rect :=
      selected_page_allocation (allocated_rect, self.header_height);
  begin
    self.prepared_mode := Invalid_Cache;
    validate_pages_locked (self);
    self.header_viewport_width :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    ensure_selected_visible_locked (self);
    if self.selected_index = 0 then
      return;
    end if;

    self.pages(self.selected_index).widget.arrange (page_rect);
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    theme   : constant Guiyom.Theme.Definition := self.get_theme;
    metrics : constant Guiyom.Theme.Metrics := theme.metrics;
    palette : constant Guiyom.Theme.Palette := theme.palette;
    scale   : constant Guiyom.Scale_Set := self.get_scales;
    geometry : constant Guiyom.Rect := self.get_geometry;
    width : constant Guiyom.Extent := Guiyom.Widget.to_extent (geometry.width);
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (geometry.height);
    header_h : constant Guiyom.Extent :=
      Guiyom.Extent'min (self.header_height, height);
    pad_x : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.control_padding_horizontal, scale.display_scale);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
      (metrics.control_corner_radius, scale.display_scale);
    border_width : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.control_border_width, scale.display_scale);
    enabled : constant Boolean := self.is_enabled;
    focus_width : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.focus_ring_width, scale.display_scale);
    focus_offset : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (metrics.focus_ring_offset, scale.display_scale);
    viewport_end : Guiyom.Extent;
    content_x : Guiyom.Extent;
    focus_pending : Boolean := False;
    focus_x       : Guiyom.Coord := 0;
    focus_y       : Guiyom.Coord := 0;
    focus_w       : Guiyom.Coord := 0;
    focus_h       : Guiyom.Coord := 0;
    focus_radius  : Guiyom.Coord := 0;
    focus_stroke  : Guiyom.Coord := 0;
  begin
    if not self.is_visible then
      return;
    end if;
    validate_pages_locked (self);
    if self.pages.is_empty or else width = 0 or else height = 0 then
      return;
    end if;

    if self.first_visible_index = 0 then
      recompute_visible_cursor_locked (self);
    end if;
    viewport_end := Guiyom.Widget.saturating_add (self.header_offset, width);

    if header_h /= 0 then
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Clip_Rect, cx => 0, cy => 0,
            cw => Guiyom.Coord(width), ch => Guiyom.Coord(header_h)));

      content_x := self.first_visible_start;
      for index in
      Positive(self.first_visible_index) .. self.pages.last_index
    loop
        exit when content_x >= viewport_end;
        declare
          tab_width : constant Guiyom.Extent := self.pages(index).header_width;
          tab_end : constant Guiyom.Extent :=
            Guiyom.Widget.saturating_add (content_x, tab_width);
          tab_x : constant Guiyom.Coord :=
            Guiyom.Coord(content_x) - Guiyom.Coord(self.header_offset);
          radius : constant Guiyom.Extent := Guiyom.Extent'min
            (requested_radius, Guiyom.Extent'min (tab_width, header_h) / 2);
          selected : constant Boolean := Natural(index) = self.selected_index;
          state : constant Guiyom.Theme.Visual_State :=
            (if not enabled then Guiyom.Theme.Disabled
             elsif Natural(index) = self.pressed_index then Guiyom.Theme.Pressed
             elsif Natural(index) = self.hovered_index then Guiyom.Theme.Hovered
             else Guiyom.Theme.Normal);
          fill : constant Guiyom.Color_RGBA :=
            (if not enabled then palette.control_bg(Guiyom.Theme.Disabled)
             elsif selected then palette.selection_bg
             else palette.control_bg(state));
          foreground : constant Guiyom.Color_RGBA :=
            (if not enabled then palette.control_fg(Guiyom.Theme.Disabled)
             elsif selected then palette.selection_fg
             else palette.control_fg(state));
          tab_border : constant Guiyom.Color_RGBA :=
            (if enabled and then selected and then state /= Guiyom.Theme.Normal
             then palette.control_bg(state) else palette.border);
          layout : constant Guiyom.Text_Layout.Layout_Access :=
            self.pages(index).header_layout;
        begin
          if self.pages(index).header_cleanup_failed then
            raise Program_Error with
              "Guiyom.Tab_View: header layout cleanup is quarantined";
          end if;
          if tab_end > self.header_offset then
            batch.commands.append
              (Guiyom.Render_Commands.Command'
                 (action => Guiyom.Render_Commands.Inset_Round_Rect,
                  rrx => tab_x, rry => 0,
                  rrw => Guiyom.Coord(tab_width), rrh => Guiyom.Coord(header_h),
                  rr_radius => Guiyom.Coord(radius),
                  rr_fill_color => fill,
                  rr_border_color => tab_border,
                  rr_border_width => Guiyom.Coord(border_width)));

            if enabled and then selected and then
               Guiyom.Widget.Object(self).is_focus_visible and then
               tab_width > 0 and then header_h > 0 and then focus_width > 0
            then
              declare
                ring : constant Guiyom.Rect :=
                  Guiyom.Widget.expand_focus_rectangle
                    ((tab_x, 0, tab_width, header_h), focus_offset);
                ring_half_minor : constant Guiyom.Extent :=
                  Guiyom.Extent'min (ring.width, ring.height) / 2;
                ring_radius : constant Guiyom.Extent := radius + focus_offset;
                stroke : constant Guiyom.Extent :=
                  Guiyom.Extent'min (focus_width, ring_half_minor);
              begin
                if stroke > 0 then
                  focus_pending := True;
                  focus_x := ring.x;
                  focus_y := ring.y;
                  focus_w := ring.width;
                  focus_h := ring.height;
                  focus_radius := Guiyom.Coord(ring_radius);
                  focus_stroke := Guiyom.Coord(stroke);
                end if;
              end;
            end if;

            if layout /= null then
              layout.set_text_color
                (foreground);
              declare
                extents : constant Guiyom.Text_Layout.Extents :=
                  layout.get_extents;
                text_height : constant Guiyom.Extent :=
                  Guiyom.Widget.to_extent (extents.height);
                text_y : constant Guiyom.Extent :=
                  (if header_h > text_height then
                     (header_h - text_height) / 2
                   else
                     0);
                resource : Guiyom.Render_Resources.Paragraph_Reference;
              begin
                layout.retain_paragraph_resource (resource);
                Guiyom.Render_Commands.append_draw_paragraph
                  (batch, resource, saturating_add_coord_extent (tab_x, pad_x),
                   Guiyom.Coord(text_y));
                Guiyom.Render_Resources.clear (resource);
              exception
                when others =>
                  Guiyom.Render_Resources.clear (resource);
                  raise;
              end;
            end if;
          end if;
          content_x := tab_end;
        end;
      end loop;

      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
      if border_width /= 0 then
        declare
          divider_height : constant Guiyom.Extent :=
            Guiyom.Extent'min (border_width, header_h);
        begin
          batch.commands.append
            (Guiyom.Render_Commands.Command'
               (action => Guiyom.Render_Commands.Rect, rx => 0,
                ry => Guiyom.Coord(header_h - divider_height),
                rw => Guiyom.Coord(width), rh => Guiyom.Coord(divider_height),
                r_fill_color => palette.divider,
                r_border_color => Guiyom.COLOR_TRANSPARENT, r_border_width => 0));
        end;
      end if;
      if focus_pending then
        batch.commands.append
          (Guiyom.Render_Commands.Command'
             (action          => Guiyom.Render_Commands.Round_Rect,
              rrx             => focus_x,
              rry             => focus_y,
              rrw             => focus_w,
              rrh             => focus_h,
              rr_radius       => focus_radius,
              rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
              rr_border_color => palette.focus_ring,
              rr_border_width => focus_stroke));
      end if;
    end if;

    declare
      page : constant Guiyom.Widget.Widget_Access :=
        self.pages(self.selected_index).widget;
      page_geometry : constant Guiyom.Rect := page.get_geometry;
    begin
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
      batch.commands.append
        (Guiyom.Render_Commands.Command'
           (action => Guiyom.Render_Commands.Translate,
            tx => page_geometry.x, ty => page_geometry.y));
      page.draw (batch);
      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
    end;
  end on_draw;


  procedure reset_header_pointer_state (self : in out Object; context : Guiyom.Widget.Pointer_Context)
  is
    changed : Boolean := False;
    current : Boolean;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context(self, context, token, current);
    if not current then return; end if;
    begin
      changed := self.hovered_index /= 0 or else self.pressed_index /= 0;
      self.hovered_index := 0;
      self.pressed_index := 0;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if changed then
      self.repaint;
    end if;
  end reset_header_pointer_state;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    self_ref         : constant Guiyom.Widget.Widget_Access
                     := Guiyom.Widget.Widget_Access'(self'unchecked_access);
    index            : Natural := 0;
    handled          : Boolean := False;
    changed          : Boolean := False;
    token            : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.on_button_press (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, pointer_current);
    if not pointer_current then return; end if;
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        index := header_index_at_locked (self, ev.button.x, ev.button.y);
        handled := index /= 0;
        if handled then
          changed := self.pressed_index /= index or else
            self.hovered_index /= index;
          self.pressed_index := index;
          self.hovered_index := index;
          if Guiyom.Widget.Object(self).is_focusable then
            Guiyom.Widget.request_widget_focus_locked
              (Guiyom.Widget.Object(self),
               self_ref,
               transition => focus_transition,
               indicator_policy => Guiyom.Widget.Hide_Indicator);
          end if;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if handled then
      Guiyom.Widget.complete_focus_transition (focus_transition);
      if changed then
        self.repaint;
      end if;
    else
      Guiyom.Widget.on_button_press (Guiyom.Widget.Object(self), ev, pointer_context);
    end if;
  exception
    when others =>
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
    index   : Natural := 0;
    pressed : Natural := 0;
    handled : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    if ev.button.which /= Guiyom.Events.Left then
      Guiyom.Widget.on_button_release (Guiyom.Widget.Object(self), ev, pointer_context);
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        pressed := self.pressed_index;
        handled := pressed /= 0;
        if handled then
          index := header_index_at_locked (self, ev.button.x, ev.button.y);
          self.pressed_index := 0;
          self.hovered_index := index;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if handled then
      -- Retire pressed feedback before a reentrant selection callback can run.
      self.repaint;
      if index /= 0 and then index = pressed then
        self.set_selected_index (Positive(index));
      end if;
    else
      Guiyom.Widget.on_button_release (Guiyom.Widget.Object(self), ev, pointer_context);
    end if;
  end on_button_release;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    index     : Natural := 0;
    in_header : Boolean := False;
    captured  : Boolean := False;
    changed   : Boolean := False;
    token     : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        in_header :=
          is_header_coordinate_locked (self, ev.motion.x, ev.motion.y);
        index := header_index_at_locked (self, ev.motion.x, ev.motion.y);
        captured := self.pressed_index /= 0;
        if self.hovered_index /= index then
          self.hovered_index := index;
          changed := True;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
    if not in_header and then not captured then
      Guiyom.Widget.on_mouse_motion (Guiyom.Widget.Object(self), ev, pointer_context);
    end if;
  end on_mouse_motion;

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    in_header : Boolean := False;
    changed   : Boolean := False;
    wheel_delta : Guiyom.Coord := 0;
    movement  : Guiyom.Extent := 0;
    maximum   : Guiyom.Extent := 0;
    target    : Guiyom.Extent := 0;
    token     : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive then
        in_header := is_header_coordinate_locked (self, ev.wheel.x, ev.wheel.y);
        if in_header then
          wheel_delta :=
            (if ev.wheel.delta_x /= 0 then ev.wheel.delta_x
             else ev.wheel.delta_y);
          movement := wheel_movement (wheel_delta, ev.wheel.unit);
          maximum := maximum_header_offset_locked (self);
          target := self.header_offset;
          if wheel_delta > 0 then
            target := Guiyom.Extent'min
              (maximum, Guiyom.Widget.saturating_add (target, movement));
          elsif wheel_delta < 0 then
            target := (if movement >= target then 0 else target - movement);
          end if;
          changed := target /= self.header_offset;
          if changed then
            self.header_offset := target;
            recompute_visible_cursor_locked (self);
          end if;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if in_header then
      if changed then
        self.repaint;
      end if;
    else
      Guiyom.Widget.on_mouse_wheel (Guiyom.Widget.Object(self), ev);
    end if;
  end on_mouse_wheel;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pragma unreferenced (ev);
  begin
    reset_header_pointer_state (self, pointer_context);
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

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    count  : Natural := 0;
    index  : Natural := 0;
    target : Natural := 0;
    token  : Guiyom.Widget.Lock_Token;
    context : Guiyom.Widget.Focus_Context;
  begin
    self.acquire (token);
    begin
      if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         Guiyom.Widget.Object(self).is_focused
      then
        count := Natural(self.pages.length);
        index := self.selected_index;
        context := (target => self'unchecked_access,
                    revision => Guiyom.Widget.Object(self).focus_revision,
                    focused => True);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if count = 0 then
      return;
    end if;

    target := index;
    case ev.key.logical_key.standard is
      when Guiyom.Events.Standard_Left =>
        if index > 1 then target := index - 1; end if;
      when Guiyom.Events.Standard_Right =>
        if index < count then target := index + 1; end if;
      when Guiyom.Events.Standard_Home =>
        target := 1;
      when Guiyom.Events.Standard_End =>
        target := count;
      when others =>
        return;
    end case;

    apply_selection_request
      (self, Positive(target), keyboard_context => context);
  end on_key_press;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    if not focused then
      effects.repaint := effects.repaint or self.pressed_index /= 0;
      self.pressed_index := 0;
    end if;
  end commit_focus_state_locked;

  overriding procedure on_destroying (self : in out Object) is
  begin
    self.prepared_mode := Invalid_Cache;
    self.hovered_index := 0;
    self.pressed_index := 0;
  end on_destroying;

end Guiyom.Widget.Tab_View;
