with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Box.Planning;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Numeric_Admission;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Widget.Menu_View.Compact_Back;
with Guiyom.Widget.Menu_View.Construction;
with Guiyom.Widget.Window.Construction;
-- ============================================================================
-- guiyom-widget-menu_view.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Containers;
with Ada.Containers.Vectors;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Widget.Window_Impl;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Viewport.Prepared;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Scroll_Area.Prepared;
with Guiyom.Protocol.Window_Control;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Window.Presentation;
with Guiyom.Events;
with Guiyom.Actions;
with System;
with System.Storage_Elements;

package body Guiyom.Widget.Menu_View is

  use type Guiyom.Widget.Label.Horizontal_Alignment;
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
  use type Guiyom.Widget.Layout.Box.Box_Access;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Menus.Item_Kind;
  use type Guiyom.Widget.Window.Presentation.Popup_Publication_Revision;
  use type Guiyom.Actions.Action_Access;
  use type System.Storage_Elements.Integer_Address;

  procedure release_hold
    (value : in out Guiyom.Widget.Widget_Access) is
  begin
    if value /= null then
      declare held : constant Guiyom.Widget.Widget_Access := value; begin
        value := null;
        Guiyom.Widget.release_live (held);
      end;
    end if;
  end release_hold;

  type Separator_View is new Guiyom.Widget.Object with null record;

  overriding function on_measure
    (self        : in out Separator_View;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_draw
    (self  : in out Separator_View;
     batch : in out Guiyom.Render_Commands.Batch);

  type Separator_View_Access is access all Separator_View'class;

  function create_separator return Separator_View_Access is
    self : constant Separator_View_Access := new Separator_View;
  begin
    self.set_hit_test_enabled (False);
    self.set_visible (True);
    return self;
  end create_separator;

  function is_separator_locked (row : not null Guiyom.Widget.Widget_Access)
    return Boolean is
  begin
    return row.all'Tag = Separator_View'Tag and then row.children.is_empty;
  end is_separator_locked;

  function separator_measurement (scales : Guiyom.Scale_Set)
    return Guiyom.Measure_Result is
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent(9, scales.display_scale);
  begin
    return (minimum => (0, height), preferred => (0, height));
  end separator_measurement;

  function ordinary_inset (scales : Guiyom.Scale_Set) return Guiyom.Extent is
  begin
    return Guiyom.Widget.saturating_multiply
      (Guiyom.Widget.to_physical_extent(4, scales.display_scale), 2);
  end ordinary_inset;

  function ordinary_column_rectangle
    (scales : Guiyom.Scale_Set; allocation : Guiyom.Rect) return Guiyom.Rect is
    pad : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent(4, scales.display_scale);
    inset : constant Guiyom.Extent := ordinary_inset(scales);
    width : constant Guiyom.Extent := Guiyom.Widget.to_extent(allocation.width);
    height : constant Guiyom.Extent := Guiyom.Widget.to_extent(allocation.height);
  begin
    return (Guiyom.Coord(Guiyom.Extent'min(pad, width)),
            Guiyom.Coord(Guiyom.Extent'min(pad, height)),
            Guiyom.Coord(width - Guiyom.Extent'min(inset, width)),
            Guiyom.Coord(height - Guiyom.Extent'min(inset, height)));
  end ordinary_column_rectangle;



  overriding function on_measure
    (self        : in out Separator_View;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
    scale : constant Guiyom.Scale_Set := self.get_scales;
  begin
    return separator_measurement(scale);
  end on_measure;

  overriding procedure on_draw
    (self  : in out Separator_View;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    geometry   : constant Guiyom.Rect := self.get_geometry;
    width      : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (geometry.width);
    height     : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (geometry.height);
    requested_inset : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent (4, scale.display_scale);
    inset : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_inset, width / 2);
    line_width : constant Guiyom.Extent := width - inset * 2;
    line_height : constant Guiyom.Extent :=
      Guiyom.Extent'min
        (Guiyom.Widget.to_physical_extent (1, scale.display_scale), height);
    line_y : constant Guiyom.Extent :=
      (if height > line_height then (height - line_height) / 2 else 0);
  begin
    if not self.is_visible or else line_width = 0 or else line_height = 0 then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action         => Guiyom.Render_Commands.Rect,
          rx             => Guiyom.Coord(inset),
          ry             => Guiyom.Coord(line_y),
          rw             => Guiyom.Coord(line_width),
          rh             => Guiyom.Coord(line_height),
          r_fill_color   => palette.Divider,
          r_border_color => Guiyom.COLOR_TRANSPARENT,
          r_border_width => 0));
  end on_draw;

  -- Scroll-only exact composition cache. The array is allocated once at
  -- construction at the admitted snapshot row count; no semantic model, Action,
  -- native resource or Widget hold is duplicated here.
  type Scroll_Row_Witness is record
    row, label : Guiyom.Widget.Widget_Access := null;
    row_revision, label_measurement_revision : Interfaces.Unsigned_64 := 0;
    row_visible, label_visible : Boolean := False;
    row_measure, label_measure : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    row_bounds, label_bounds : Guiyom.Rect := (others => 0);
  end record;
  type Scroll_Row_Witnesses is array (Positive range <>) of Scroll_Row_Witness;
  type Scroll_Row_Witnesses_Access is access Scroll_Row_Witnesses;
  procedure free_witnesses is new Ada.Unchecked_Deallocation
    (Scroll_Row_Witnesses, Scroll_Row_Witnesses_Access);

  type Scroll_Content is new Guiyom.Widget.Layout.Column.Object with record
    witnesses : Scroll_Row_Witnesses_Access := null;
    measure_valid, arrange_valid : Boolean := False;
    observed_boundary : Guiyom.Widget.Widget_Access := null;
    observed_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    observed_revision : Interfaces.Unsigned_64 := 0;
    observed_theme : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    observed_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    measured_constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    measured : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    arranged_extent : Guiyom.Size := (0, 0);
  end record;
  type Scroll_Content_Access is access all Scroll_Content;

  overriding function on_measure
    (self : in out Scroll_Content; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Scroll_Content; allocated_rect : Guiyom.Rect);
  overriding procedure on_draw
    (self : in out Scroll_Content; batch : in out Guiyom.Render_Commands.Batch);
  overriding procedure on_finalize_owned_resources (self : in out Scroll_Content);

  procedure reraise_scroll_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence; has_secondary : Boolean)
    with No_Return;

  procedure reraise_scroll_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence; has_secondary : Boolean)
  is
    use type Ada.Exceptions.Exception_Id;
    raising_primary : Boolean := False;
    function clipped (value : String; maximum : Positive) return String is
      (value(value'First .. value'First + Natural'min(value'Length, maximum) - 1));
  begin
    if has_secondary then
      -- Keep the initiating identity with bounded primary/secondary messages.
      -- No reconstructed traceback is claimed. If building the
      -- additional evidence itself fails (notably after Storage_Error), retain
      -- the initiating occurrence instead of replacing it with formatting work.
      declare
        message : constant String := clipped(Ada.Exceptions.Exception_Message(primary), 512) & ASCII.LF &
          "Secondary Scroll menu cleanup failure: " &
          clipped(Ada.Exceptions.Exception_Name(secondary), 128) & ": " &
          clipped(Ada.Exceptions.Exception_Message(secondary), 256);
      begin
        raising_primary := True;
        Ada.Exceptions.Raise_Exception(Ada.Exceptions.Exception_Identity(primary), message);
      end;
    end if;
    raising_primary := True;
    Ada.Exceptions.Reraise_Occurrence(primary);
  exception
    when failure : others =>
      if not raising_primary or else Ada.Exceptions.Exception_Identity(failure) /=
        Ada.Exceptions.Exception_Identity(primary)
      then
        Ada.Exceptions.Reraise_Occurrence(primary);
      else
        raise;
      end if;
  end reraise_scroll_failure;

  function create_scroll_content (count : Natural)
    return Guiyom.Widget.Widget_Access
  is
    content : Scroll_Content_Access := null;
    owned : Guiyom.Widget.Widget_Access := null;
  begin
    if count > Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN then
      raise Program_Error with "Menu_View: scroll witness row bound exceeded";
    end if;
    content := new Scroll_Content;
    owned := Guiyom.Widget.Widget_Access(content);
    content.witnesses := new Scroll_Row_Witnesses(1 .. count);
    content.set_visible(True);
    return owned;
  exception
    when failure : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if owned /= null then
          begin Guiyom.Widget.destroy(owned);
          exception when cleanup : others =>
            Ada.Exceptions.Save_Occurrence(secondary, cleanup);
            cleanup_failed := True;
          end;
        end if;
        reraise_scroll_failure(primary, secondary, cleanup_failed);
      end;
  end create_scroll_content;

  function exact_scroll_row
    (self : in out Scroll_Content; row : not null Guiyom.Widget.Widget_Access;
     label : out Guiyom.Widget.Widget_Access) return Boolean
  is
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if Guiyom.Widget.Object(self).is_lock_boundary or else Guiyom.Widget.Object(self).cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else Guiyom.Widget.Object(self).cached_lock_target);
  begin
    label := null;
    -- row comes from the current owned child vector, never a cached pointer.
    if row.is_lock_boundary or else row.cached_lock_target /= boundary or else
       row.parent /= Guiyom.Widget.Widget_Access'(self'Unchecked_Access) or else
       row.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       row.reclaim_requested or else
       row.text_layout_factory /= Guiyom.Widget.Object(self).text_layout_factory
    then return False; end if;
    if row.all'Tag = Separator_View'Tag then
      return row.children.is_empty;
    elsif row.all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag or else row.children.length /= 1 then
      return False;
    end if;
    label := Guiyom.Widget.Menu_Item_View.Planning.owned_label_locked
      (Guiyom.Widget.Menu_Item_View.Object(row.all));
    return not label.is_lock_boundary and then label.cached_lock_target = boundary and then
      label.all'Tag = Guiyom.Widget.Label.Object'Tag and then
      label.parent = row and then label.children.is_empty and then
      label.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      not label.reclaim_requested and then
      label.text_layout_factory = Guiyom.Widget.Object(self).text_layout_factory;
  end exact_scroll_row;

  function bounds (widget : Guiyom.Widget.Widget_Access) return Guiyom.Rect is
    (if widget = null then (others => 0) else
       (widget.x, widget.y, widget.width, widget.height));

  function rows_current (self : in out Scroll_Content; geometry : Boolean;
    results : Boolean := True)
    return Boolean
  is
    definition : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if Guiyom.Widget.Object(self).is_lock_boundary or else Guiyom.Widget.Object(self).cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else Guiyom.Widget.Object(self).cached_lock_target);
  begin
    if self.witnesses = null or else Guiyom.Widget.Object(self).children.length /=
       Ada.Containers.Count_Type(self.witnesses'Length) or else
       Guiyom.Widget.Object(self).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       Guiyom.Widget.Object(self).reclaim_requested or else Guiyom.Widget.Object(self).layout_input_revision = Interfaces.Unsigned_64'Last or else
       Guiyom.Widget.Object(self).layout_input_revision /= self.observed_revision or else
       boundary /= self.observed_boundary or else
       Guiyom.Widget.Object(self).cached_lock_generation /= self.observed_generation
    then return False; end if;
    boundary.capture_theme_locked(definition, revision);
    boundary.capture_scales_locked(scales);
    if revision /= self.observed_theme or else scales /= self.observed_scales then
      return False;
    end if;
    for index in self.witnesses'Range loop
      declare
        row : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Object(self).children(index);
        label : Guiyom.Widget.Widget_Access;
        witness : Scroll_Row_Witness renames self.witnesses(index);
      begin
        if not exact_scroll_row(self, row, label) or else
           row /= witness.row or else label /= witness.label or else
           row.layout_input_revision = Interfaces.Unsigned_64'Last or else
           row.layout_input_revision /= witness.row_revision or else
           row.is_visible /= witness.row_visible or else
           (results and then row.measure_result /= witness.row_measure) or else
           (geometry and then bounds(row) /= witness.row_bounds)
        then return False; end if;
        if label /= null and then
           (label.layout_input_revision = Interfaces.Unsigned_64'Last or else
            Guiyom.Widget.Label.Presentation.measurement_revision_locked
              (Guiyom.Widget.Label.Object(label.all)) /= witness.label_measurement_revision or else
            label.is_visible /= witness.label_visible or else
            (results and then label.measure_result /= witness.label_measure) or else
            (geometry and then bounds(label) /= witness.label_bounds))
        then return False; end if;
      end;
    end loop;
    return True;
  end rows_current;

  function capture_rows (self : in out Scroll_Content) return Boolean is
    definition : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if Guiyom.Widget.Object(self).is_lock_boundary or else Guiyom.Widget.Object(self).cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else Guiyom.Widget.Object(self).cached_lock_target);
  begin
    if self.witnesses = null or else Guiyom.Widget.Object(self).children.length /=
       Ada.Containers.Count_Type(self.witnesses'Length) or else
       Guiyom.Widget.Object(self).layout_input_revision = Interfaces.Unsigned_64'Last or else
       Guiyom.Widget.Object(self).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else Guiyom.Widget.Object(self).reclaim_requested
    then return False; end if;
    for index in self.witnesses'Range loop
      declare
        row : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Object(self).children(index);
        label : Guiyom.Widget.Widget_Access;
        value : Scroll_Row_Witness;
      begin
        if not exact_scroll_row(self, row, label) or else
           row.layout_input_revision = Interfaces.Unsigned_64'Last or else
           (label /= null and then label.layout_input_revision = Interfaces.Unsigned_64'Last)
        then return False; end if;
        value.row := row;
        value.label := label;
        value.row_revision := row.layout_input_revision;
        value.row_visible := row.is_visible;
        value.row_measure := row.measure_result;
        value.row_bounds := bounds(row);
        if label /= null then
          value.label_measurement_revision :=
            Guiyom.Widget.Label.Presentation.measurement_revision_locked
              (Guiyom.Widget.Label.Object(label.all));
          value.label_visible := label.is_visible;
          value.label_measure := label.measure_result;
          value.label_bounds := bounds(label);
        end if;
        self.witnesses(index) := value;
      end;
    end loop;
    boundary.capture_theme_locked(definition, revision);
    self.observed_theme := revision;
    boundary.capture_scales_locked(self.observed_scales);
    self.observed_revision := Guiyom.Widget.Object(self).layout_input_revision;
    self.observed_boundary :=
      (if Guiyom.Widget.Object(self).is_lock_boundary or else Guiyom.Widget.Object(self).cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else Guiyom.Widget.Object(self).cached_lock_target);
    self.observed_generation := Guiyom.Widget.Object(self).cached_lock_generation;
    return True;
  end capture_rows;

  procedure require_scroll_rows (self : in out Scroll_Content) is
    label : Guiyom.Widget.Widget_Access;
  begin
    if Guiyom.Widget.Object(self).children.length > Ada.Containers.Count_Type(Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN) then
      raise Program_Error with "Menu_View: scrolling row bound exceeded";
    end if;
    for row of Guiyom.Widget.Object(self).children loop
      if not exact_scroll_row(self, row, label) then
        raise Program_Error with "Menu_View: unsupported scrolling row topology or revision";
      end if;
    end loop;
  end require_scroll_rows;

  overriding function on_measure
    (self : in out Scroll_Content; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    result : Guiyom.Measure_Result;
    captured : Boolean;
  begin
    require_scroll_rows(self);
    if self.measure_valid and then constraints = self.measured_constraints and then
       rows_current(self, geometry => False)
    then return self.measured; end if;
    self.measure_valid := False;
    self.arrange_valid := False;
    captured := capture_rows(self);
    result := Guiyom.Widget.Layout.Box.on_measure
      (Guiyom.Widget.Layout.Box.Object(self), constraints);
    if captured and then rows_current(self, geometry => False, results => False) and then
       capture_rows(self)
    then
      self.measured := result;
      self.measured_constraints := constraints;
      self.measure_valid := True;
    end if;
    return result;
  end on_measure;

  overriding procedure on_arrange
    (self : in out Scroll_Content; allocated_rect : Guiyom.Rect)
  is
    extent : constant Guiyom.Size :=
      (Guiyom.Extent(allocated_rect.width), Guiyom.Extent(allocated_rect.height));
    captured : Boolean;
    measured_current : Boolean;
  begin
    require_scroll_rows(self);
    if self.arrange_valid and then extent = self.arranged_extent and then
       rows_current(self, geometry => True)
    then
      -- Widget.arrange still commits this Column's projected x/y after return.
      -- Descendant coordinates are Column-local and remain unchanged.
      return;
    end if;
    measured_current := self.measure_valid and then rows_current(self, geometry => False);
    self.measure_valid := False;
    self.arrange_valid := False;
    captured := capture_rows(self);
    Guiyom.Widget.Layout.Box.on_arrange
      (Guiyom.Widget.Layout.Box.Object(self), allocated_rect);
    if captured and then rows_current(self, geometry => False) and then capture_rows(self) then
      self.arranged_extent := extent;
      self.measure_valid := measured_current;
      self.arrange_valid := True;
    end if;
  end on_arrange;

  overriding procedure on_draw
    (self : in out Scroll_Content; batch : in out Guiyom.Render_Commands.Batch)
  is
    type Visible_Row is record
      widget : Guiyom.Widget.Widget_Access;
      position : Positive;
    end record;
    package Visible_Row_Vectors is new Ada.Containers.Vectors
      (Index_Type => Positive, Element_Type => Visible_Row);
    snapshot : Visible_Row_Vectors.Vector;
    viewport : Guiyom.Widget.Widget_Access := null;
    viewport_token : Guiyom.Widget.Lock_Token;
    viewport_locked : Boolean := False;
    label : Guiyom.Widget.Widget_Access;
    clip : Guiyom.Rect;
    content_x, content_y : Guiyom.Coord;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if Guiyom.Widget.Object(self).is_lock_boundary or else Guiyom.Widget.Object(self).cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else Guiyom.Widget.Object(self).cached_lock_target);
    procedure settle is
      held : Guiyom.Widget.Widget_Access;
      failed : Boolean := False;
      primary : Ada.Exceptions.Exception_Occurrence;
    begin
      while not snapshot.is_empty loop
        held := snapshot.last_element.widget;
        snapshot.delete_last;
        begin Guiyom.Widget.release_live(held);
        exception
          when failure : others =>
            if not failed then
              Ada.Exceptions.Save_Occurrence(primary, failure);
              failed := True;
            end if;
        end;
      end loop;
      if failed then Ada.Exceptions.Reraise_Occurrence(primary); end if;
    end settle;
    function axis_intersects (a, a_extent, b, b_extent : Guiyom.Coord) return Boolean is
    begin
      if a_extent <= 0 or else b_extent <= 0 then return False; end if;
      if a <= b then
        -- A gap larger than Coord'Last cannot fit any representable extent.
        if a < 0 and then b > Guiyom.Coord'Last + a then return False; end if;
        return b - a < a_extent;
      else
        if b < 0 and then a > Guiyom.Coord'Last + b then return False; end if;
        return a - b < b_extent;
      end if;
    end axis_intersects;
    function intersects (row : Guiyom.Rect) return Boolean is
      (axis_intersects(row.x, row.width, clip.x, clip.width) and then
       axis_intersects(row.y, row.height, clip.y, clip.height));
    function projected_axis (origin, offset : Guiyom.Coord) return Guiyom.Coord is
    begin
      if (offset > 0 and then origin > Guiyom.Coord'Last - offset) or else
         (offset < 0 and then origin < Guiyom.Coord'First - offset)
      then
        raise Constraint_Error with "Menu_View: row projection outside representable range";
      end if;
      return origin + offset;
    end projected_axis;
  begin
    require_scroll_rows(self);
    if Guiyom.Widget.Object(self).is_lock_boundary or else
       Guiyom.Widget.Object(self).cached_lock_target = null or else
       Guiyom.Widget.Object(self).parent = null
    then
      raise Program_Error with "Menu_View: scrolling paint requires its shared parent boundary";
    end if;
    viewport := self.get_parent_retained;
    if viewport = null then
      raise Program_Error with "Menu_View: scrolling viewport retired before paint";
    end if;
    Guiyom.Widget.try_acquire_on_boundary(viewport.all, boundary, viewport_token, viewport_locked);
    if not viewport_locked then
      release_hold(viewport);
      raise Program_Error with "Menu_View: scrolling viewport changed boundary";
    end if;
    if viewport.all'Tag /= Guiyom.Widget.Scroll_Viewport.Object'Tag or else
       viewport.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       viewport.children.length /= 1 or else viewport.children.first_element /=
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access)
    then
      raise Program_Error with "Menu_View: scrolling viewport ownership changed";
    end if;
    if not Guiyom.Widget.Scroll_Viewport.Prepared.content_projection_current_locked
      (Guiyom.Widget.Scroll_Viewport.Object(viewport.all),
       Guiyom.Widget.Widget_Access'(self'Unchecked_Access))
    then
      raise Program_Error with "Menu_View: scrolling viewport projection changed";
    end if;
    -- Full natural row allocation, not the narrower viewport, contains each
    -- built-in row's ink in Scroll mode. Reject/ordinary widgets are unchanged.
    if Guiyom.Widget.Object(self).x = Guiyom.Coord'First or else
       Guiyom.Widget.Object(self).y = Guiyom.Coord'First
    then
      raise Constraint_Error with "Menu_View: scrolling projection outside representable range";
    end if;
    content_x := Guiyom.Widget.Object(self).x;
    content_y := Guiyom.Widget.Object(self).y;
    clip := (-content_x, -content_y, viewport.width, viewport.height);
    viewport_locked := False;
    Guiyom.Widget.release(viewport_token);
    release_hold(viewport);
    for index in Guiyom.Widget.Object(self).children.first_index ..
                 Guiyom.Widget.Object(self).children.last_index
    loop
      declare row : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Object(self).children(index);
      begin
        if row.is_visible and then intersects(bounds(row)) and then Guiyom.Widget.retain_live(row) then
          begin snapshot.append(Visible_Row'(widget => row, position => Positive(index)));
          exception when failure : others =>
            declare
              primary, secondary : Ada.Exceptions.Exception_Occurrence;
              cleanup_failed : Boolean := False;
            begin
              Ada.Exceptions.Save_Occurrence(primary, failure);
              begin Guiyom.Widget.release_live(row);
              exception when cleanup : others =>
                Ada.Exceptions.Save_Occurrence(secondary, cleanup);
                cleanup_failed := True;
              end;
              reraise_scroll_failure(primary, secondary, cleanup_failed);
            end;
          end;
        end if;
      end;
    end loop;
    for item of snapshot loop
      declare
        row : constant Guiyom.Widget.Widget_Access := item.widget;
        token : Guiyom.Widget.Lock_Token;
        acquired : Boolean := False;
      begin
        -- A retained snapshot is storage, not current tree authority after a
        -- previous draw reenters. Never read a reparented row under old LCBS.
        if item.position <= Natural(Guiyom.Widget.Object(self).children.length) and then
           Guiyom.Widget.Object(self).children(item.position) = row
        then
          Guiyom.Widget.try_acquire_on_boundary(row.all, boundary, token, acquired);
        end if;
        if acquired then
          begin
            if row.parent = Guiyom.Widget.Widget_Access'(self'Unchecked_Access) and then
               exact_scroll_row(self, row, label) and then row.is_visible
            then
              declare rectangle : constant Guiyom.Rect := bounds(row); begin
                if intersects(rectangle) then
                  batch.commands.append(Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
                  batch.commands.append(Guiyom.Render_Commands.Command'
                    -- Cancel cumulative scrolling in integer geometry before
                    -- the renderer converts the small visible origin to Float.
                    (action => Guiyom.Render_Commands.Translate,
                     tx => projected_axis(rectangle.x, content_x),
                     ty => projected_axis(rectangle.y, content_y)));
                  batch.commands.append(Guiyom.Render_Commands.Command'
                    (action => Guiyom.Render_Commands.Clip_Rect, cx => 0, cy => 0,
                     cw => rectangle.width, ch => rectangle.height));
                  row.draw(batch);
                  batch.commands.append(Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
                end if;
              end;
            end if;
          exception
            when others => Guiyom.Widget.release(token); raise;
          end;
          Guiyom.Widget.release(token);
        end if;
      end;
    end loop;
    settle;
  exception
    when failure : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
        procedure remember (cleanup : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence(secondary, cleanup);
            cleanup_failed := True;
          end if;
        end remember;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if viewport_locked then
          viewport_locked := False;
          begin Guiyom.Widget.release(viewport_token);
          exception when cleanup : others => remember(cleanup); end;
        end if;
        begin release_hold(viewport);
        exception when cleanup : others => remember(cleanup); end;
        begin settle;
        exception when cleanup : others => remember(cleanup); end;
        reraise_scroll_failure(primary, secondary, cleanup_failed);
      end;
  end on_draw;

  overriding procedure on_finalize_owned_resources (self : in out Scroll_Content) is
  begin
    self.measure_valid := False;
    self.arrange_valid := False;
    free_witnesses(self.witnesses);
    Guiyom.Widget.Layout.Column.on_finalize_owned_resources
      (Guiyom.Widget.Layout.Column.Object(self));
  end on_finalize_owned_resources;

  function to_position (value : System.Address) return Positive
  is
    raw : constant System.Storage_Elements.Integer_Address :=
      System.Storage_Elements.to_integer (value);
  begin
    if raw = 0 or else
       raw > System.Storage_Elements.Integer_Address(Positive'last)
    then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: invalid menu item position";
    end if;

    return Positive(raw);
  end to_position;

  function to_address (position : Positive) return System.Address is
  begin
    return System.Storage_Elements.to_address
      (System.Storage_Elements.Integer_Address(position));
  end to_address;

  procedure require_content_locked (self : in out Object) is
    column : constant Guiyom.Widget.Widget_Access := self.column_hold.widget;
    owner : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'Unchecked_Access);
    area, viewport : Guiyom.Widget.Widget_Access;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if self.is_lock_boundary or else self.cached_lock_target = null then
         owner else self.cached_lock_target);
    function same_boundary (item : not null Guiyom.Widget.Widget_Access) return Boolean is
      ((if item.is_lock_boundary or else item.cached_lock_target = null then
          item else item.cached_lock_target) = boundary);
  begin
    -- The hold is storage/identity only. Establish top-down ownership before
    -- reading any mutable field of a potentially detached/reparented column.
    if column = null or else column /= Guiyom.Widget.Widget_Access(self.inner_col) or else
       self.children.is_empty
    then
      raise Program_Error with "Menu_View: content identity is no longer live";
    end if;
    if self.overflow = Reject_Overflow then
      if self.children.first_element /= column then
        raise Program_Error with "Menu_View: detached content column";
      end if;
      if column.parent /= owner or else
         column.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with "Menu_View: retired content column";
      end if;
    else
      if self.children.length /= (if self.compact then 2 else 1) then
        raise Program_Error with "Menu_View: scrolling composition has extra roots";
      end if;
      if self.compact then
        if self.back_chrome = null or else self.children.element(2) /= self.back_chrome or else
           not same_boundary(self.back_chrome) or else self.back_chrome.parent /= owner or else
           self.back_chrome.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
        then
          raise Program_Error with "Menu_View: detached compact Back chrome";
        end if;
        if not self.back_chrome.is_visible or else
           self.back_chrome.enabled /= self.compact_child or else
           self.back_chrome.is_focusable or else not self.back_chrome.hit_test_enabled
        then
          raise Program_Error with "Menu_View: mandatory compact Back policy changed";
        end if;
      end if;
      area := self.children.first_element;
      if self.scroll_area = null or else area /= Guiyom.Widget.Widget_Access(self.scroll_area) then
        raise Program_Error with "Menu_View: detached Scroll_Area";
      end if;
      if not same_boundary(area) then
        raise Program_Error with "Menu_View: foreign scrolling Area boundary";
      end if;
      if area.parent /= owner or else area.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         area.children.length /= 3
      then
        raise Program_Error with "Menu_View: incomplete Scroll_Area";
      end if;
      viewport := area.children.first_element;
      if not same_boundary(viewport) then
        raise Program_Error with "Menu_View: foreign scrolling Viewport boundary";
      end if;
      if viewport.all'Tag /= Guiyom.Widget.Scroll_Viewport.Object'Tag or else
         viewport.parent /= area or else
         viewport.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         viewport.children.length /= 1 or else viewport.children.first_element /= column
      then
        raise Program_Error with "Menu_View: invalid scrolling content provenance";
      end if;
      if not same_boundary(column) then
        raise Program_Error with "Menu_View: foreign scrolling Column boundary";
      end if;
      if not Guiyom.Widget.Scroll_Viewport.Prepared.content_projection_current_locked
        (Guiyom.Widget.Scroll_Viewport.Object(viewport.all), column)
      then
        raise Program_Error with "Menu_View: scrolling viewport projection changed";
      end if;
      for index in 2 .. 3 loop
        declare bar : constant Guiyom.Widget.Widget_Access := area.children.element(index); begin
          if not same_boundary(bar) then
            raise Program_Error with "Menu_View: foreign scrolling Bar boundary";
          end if;
          if bar.all'Tag /= Guiyom.Widget.Scroll_Bar.Object'Tag or else
             bar.parent /= area or else
             bar.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
          then
            raise Program_Error with "Menu_View: invalid scrolling bar provenance";
          end if;
        end;
      end loop;
      if column.parent /= viewport or else
         column.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with "Menu_View: retired scrolling content";
      end if;
    end if;
  end require_content_locked;

  procedure query_scroll_cache_for_test
    (self : in out Object; measurement_current, arrangement_current : out Boolean;
     witness_bytes : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    measurement_current := False;
    arrangement_current := False;
    witness_bytes := 0;
    self.acquire(token);
    begin
      require_content_locked(self);
      if self.overflow = Scroll_Overflow and then self.inner_col.all'Tag = Scroll_Content'Tag then
        declare content : Scroll_Content renames Scroll_Content(self.inner_col.all); begin
          measurement_current := content.measure_valid and then rows_current(content, geometry => False);
          arrangement_current := content.arrange_valid and then rows_current(content, geometry => True);
          if content.witnesses /= null then
            witness_bytes := content.witnesses.all'Size / System.Storage_Unit;
          end if;
        end;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end query_scroll_cache_for_test;

  function observe_bar_locked
    (self : in out Object; index : Positive) return Bar_Witness
  is
    area : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self.scroll_area);
    viewport : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
      Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(area.children.first_element);
    bar : constant Guiyom.Widget.Widget_Access := area.children.element(index + 1);
    context : constant Guiyom.Widget.Scroll.Context_Access :=
      (if index = 1 then viewport.get_horizontal_scroll_context else viewport.get_vertical_scroll_context);
    state : constant Guiyom.Widget.Scroll.Snapshot := context.get_snapshot;
  begin
    -- Caller holds the exact root and proved the fixed owned topology. The
    -- bounded root -> Scroll snapshot follows the existing prepared lock order;
    -- no observer is dispatched while either owner is held.
    return (valid => True,
      area => (area.x, area.y, area.width, area.height),
      bounds => (bar.x, bar.y, bar.width, bar.height), visible => bar.is_visible,
      viewport_extent => state.viewport_extent, content_extent => state.content_extent,
      metrics => bar.get_theme.metrics, scales => bar.get_scales);
  end observe_bar_locked;

  procedure retire_changed_bars_locked (self : in out Object; publish : Boolean) is
    current : Bar_Witness;
    ignored : Guiyom.Widget.Pointer_Context;
  begin
    for index in self.bar_witness'Range loop
      current := observe_bar_locked(self, index);
      if self.bar_witness(index).valid and then current /= self.bar_witness(index) and then
         not self.pending_bar_reset(index)
      then
        self.pending_bar_reset(index) := True;
        Guiyom.Widget.prepare_input_reset_locked
          (Guiyom.Widget.Object(self.scroll_area.all).children.element(index + 1).all,
           Guiyom.Widget.Pointer_Input, ignored);
      end if;
      if publish then self.bar_witness(index) := current; end if;
    end loop;
  end retire_changed_bars_locked;

  -- Immutable built-in manual movement hook. The source transaction holds its
  -- exact root throughout scalar offset commit and this acknowledgment. No
  -- borrowed identity escapes; no lock, retain, provider work or observer runs.
  function acknowledge_manual_scroll_locked
    (source : not null Guiyom.Widget.Widget_Access;
     commit : Boolean) return Boolean
  is
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if source.is_lock_boundary or else source.cached_lock_target = null
       then source else source.cached_lock_target);
    area_widget, view_widget, viewport, column, focused : Guiyom.Widget.Widget_Access;
    view : Menu_View_Access;
    generation : Guiyom.Widget.Focus.Focus_Generation;
    source_is_member : Boolean := False;
    function on_boundary (item : Guiyom.Widget.Widget_Access) return Boolean is
      (item /= null and then
       (if item.is_lock_boundary or else item.cached_lock_target = null
        then item = boundary else item.cached_lock_target = boundary));
  begin
    if source.all in Guiyom.Widget.Scroll_Area.Object'Class then
      area_widget := source;
    else
      area_widget := source.parent;
    end if;
    if not on_boundary(area_widget) or else
       area_widget.all not in Guiyom.Widget.Scroll_Area.Object'Class or else
       area_widget.children.length /= 3
    then return False; end if;
    if area_widget = source then source_is_member := True; end if;
    for index in 1 .. 3 loop
      if area_widget.children.element(index) = source then source_is_member := True; end if;
    end loop;
    if not source_is_member then return False; end if;
    view_widget := area_widget.parent;
    if not on_boundary(view_widget) or else view_widget.all not in Object'Class or else
       view_widget.parent /= boundary or else
       view_widget.children.length /= (if Menu_View_Access(view_widget).compact then 2 else 1) or else
       view_widget.children.first_element /= area_widget
    then return False; end if;
    view := Menu_View_Access(view_widget);
    if view.overflow /= Scroll_Overflow or else
       Guiyom.Widget.Widget_Access(view.scroll_area) /= area_widget or else
       view.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
    then return False; end if;
    viewport := area_widget.children.first_element;
    if not on_boundary(viewport) or else viewport.children.length /= 1 or else
       viewport.children.first_element /= view.column_hold.widget
    then return False; end if;
    column := viewport.children.first_element;
    if not on_boundary(column) or else
       column /= Guiyom.Widget.Widget_Access(view.inner_col) or else
       column.parent /= viewport or else viewport.parent /= area_widget or else
       not Guiyom.Widget.Window_Impl.observe_menu_focus_locked
         (boundary, view_widget, focused, generation)
    then return False; end if;
    if not commit then return True; end if;
    -- Window detachment retires its Focus before changing parent ownership.
    -- Its existing current hold therefore qualifies row state at this boundary.
    view.reveal_inflight := False;
    if focused /= null and then focused.parent = column and then
       focused.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       focused.is_focused and then focused.is_visible
    then
      view.reveal_valid := True;
      view.reveal_generation := generation;
      view.reveal_row := (focused.x, focused.y, focused.width, focused.height);
      view.reveal_viewport := (viewport.width, viewport.height);
    else
      view.reveal_valid := False;
    end if;
    return True;
  end acknowledge_manual_scroll_locked;

  function retire_scroll_layout_locked
    (root : not null Guiyom.Widget.Widget_Access;
     focused : Guiyom.Widget.Widget_Access) return Boolean
  is
    view : constant Menu_View_Access := Menu_View_Access(root);
    ignored : Guiyom.Widget.Pointer_Context;
    focus_token : Guiyom.Widget.Lock_Token;
    focus_locked : Boolean := False;
  begin
    if view.overflow /= Scroll_Overflow then return False; end if;
    require_content_locked(Object(view.all));
    -- Only the captured content path and the exact focused built-in row can
    -- carry admitted input. Focus replacement already clears the old row's
    -- keyboard press. No O(item count) mutation is needed on a wheel tick.
    if not view.pending_content_reset then
      view.pending_content_reset := True;
      Guiyom.Widget.prepare_input_reset_locked
        (view.column_hold.widget.all, Guiyom.Widget.Pointer_Input, ignored);
    end if;
    if view.compact and then not view.pending_back_reset then
      view.pending_back_reset := True;
      Guiyom.Widget.prepare_input_reset_locked
        (view.back_chrome.all, Guiyom.Widget.Pointer_Input, ignored);
    end if;
    if focused /= null then
      Guiyom.Widget.try_acquire_on_boundary
        (focused.all, root.cached_lock_target, focus_token, focus_locked);
      if focus_locked then
        begin
          if focused.parent = view.column_hold.widget and then
             focused.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
             focused.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag
          then
            -- Preserve the old receipt invalidation as well as mandatory key
            -- state cleanup. This exact built-in leaf owns no input resources.
            Guiyom.Widget.invalidate_pointer_local_locked
              (focused.all, Guiyom.Widget.Keyboard_Input);
          end if;
        exception
          when others => Guiyom.Widget.release(focus_token); raise;
        end;
        Guiyom.Widget.release(focus_token);
      end if;
    end if;
    -- Check every invalidation, including an already dirty pass. A theme,
    -- scale or range change must revoke a bar before a private temporal or
    -- held-motion continuation can act on mixed observations.
    retire_changed_bars_locked(Object(view.all), publish => False);
    return True;
  end retire_scroll_layout_locked;

  procedure retain_owner
    (sender : access Guiyom.Widget.Object'class;
     owner : out Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    column, cursor : Guiyom.Widget.Widget_Access;
  begin
    owner := null;
    sender.acquire(token); locked := True;
    column := sender.parent;
    cursor := column;
    while cursor /= null and then cursor.all not in Object'class loop
      if (if cursor.is_lock_boundary or else cursor.cached_lock_target = null then cursor
          else cursor.cached_lock_target) /= token.target or else
         cursor.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
      then
        raise Program_Error with "Menu_View: stale item ancestry";
      end if;
      cursor := cursor.parent;
    end loop;
    if cursor = null or else (if cursor.is_lock_boundary or else cursor.cached_lock_target = null then cursor
          else cursor.cached_lock_target) /= token.target or else
       cursor.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
    then
      raise Program_Error with "Menu_View: invalid menu item owner";
    end if;
    require_content_locked(Object(cursor.all));
    if column /= Guiyom.Widget.Widget_Access(Object(cursor.all).inner_col) or else
       not Guiyom.Widget.retain_live_locked(cursor, token)
    then
      raise Program_Error with "Menu_View: item is outside its exact content column";
    end if;
    owner := cursor;
    locked := False; Guiyom.Widget.release(token);
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence;
        held : constant Guiyom.Widget.Widget_Access := owner;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        owner := null;
        if locked then
          locked := False;
          begin Guiyom.Widget.release(token); exception when others => null; end;
        end if;
        if held /= null then
          begin Guiyom.Widget.release_live(held); exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end retain_owner;

  function on_action_entered
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean;

  function activate_action_at
    (sender    : access Guiyom.Widget.Menu_Item_View.Object'class;
     user_data : System.Address;
     expected : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     expected_root : Guiyom.Widget.Widget_Access := null;
     expected_pane : Guiyom.Widget.Widget_Access := null;
     expected_publication :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
     return Boolean
  is
    position : constant Positive := to_position (user_data);
    owner    : Guiyom.Widget.Widget_Access := null;
    action   : Guiyom.Actions.Action_Access := null;
    standalone : Boolean := False;
    root : Guiyom.Widget.Widget_Access := null;
    object : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    revision : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    hidden : Boolean := False;
    scope : Guiyom.Widget.Widget_Access := null;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
    token : Guiyom.Widget.Lock_Token;
    lease_settled : Boolean := False;
    win      : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));
  begin
    retain_owner (sender, owner);
    -- A retained row is a lifetime hold, not authority to activate another
    -- Window after reparenting. Semantic navigation keeps its original owner.
    if expected /= 0 then
      if expected_root = null or else
        owner /= (if expected_pane = null then expected_root else expected_pane) or else
        expected_window.is_null
      then
        release_hold (owner);
        return False;
      end if;
      win := expected_window;
    end if;
    standalone := Menu_View_Access(owner).standalone;
    Guiyom.Menus.Snapshots.retain_action_at
      (Menu_View_Access(owner).snapshot, position, action);
    if standalone and then
      (action = null or else not Guiyom.Actions.is_enabled (action.all))
    then
      Guiyom.Actions.release (action);
      release_hold (owner);
      return False;
    end if;
    -- The callback owns an Action hold before popup retirement can destroy this
    -- Menu_View and release its retained Snapshot.
    if standalone then
      if Guiyom.Widget.Window.Presentation.try_acquire_window
        (win, object, lease)
      then
        object.acquire (token);
        begin
          if object.children.length = 1 and then
             object.children.first_element.all in Guiyom.Widget.Menu_View.Object'Class and then
             Menu_View_Access(object.children.first_element).standalone and then
             (expected_root = null or else object.children.first_element = expected_root)
          then
            if Guiyom.Widget.retain_live (object.children.first_element) then
              root := object.children.first_element;
            end if;
          end if;
        exception when others => Guiyom.Widget.release (token); raise; end;
        Guiyom.Widget.release (token);
        if root /= null then
          Guiyom.Widget.Window_Impl.capture_menu_scope
            (Guiyom.Widget.Window_Impl.from_widget (object), lease, root,
             scope, revision, publication);
          release_hold (scope);
          if expected = 0 or else
             (revision = expected and then publication = expected_publication)
          then
            hidden := Guiyom.Widget.Window_Impl.hide_at_revision
              (Guiyom.Widget.Window_Impl.from_widget (object), lease, revision,
               root, (if expected = 0 then null else Guiyom.Widget.Widget_Access(sender)),
               owner, publication, selection_origin => True);
          end if;
        end if;
        release_hold (root);
        lease_settled := True;
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
      end if;
      if not hidden then
        Guiyom.Actions.release (action);
        release_hold (owner);
        return False;
      end if;
    elsif not win.is_null then
      Guiyom.Widget.Window.Presentation.hide_popup (win);
    end if;

    release_hold (owner);
    if action /= null and then Guiyom.Actions.is_enabled (action.all) then
      Guiyom.Actions.execute (action.all);
    end if;

    Guiyom.Actions.release (action);
    return True;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if not lease_settled then
          lease_settled := True;
          begin Guiyom.Session.Widget_Bridge.release_window_call (lease);
          exception when others => null; end;
        end if;
        begin release_hold (scope); exception when others => null; end;
        begin release_hold (root); exception when others => null; end;
        begin release_hold (owner); exception when others => null; end;
        begin Guiyom.Actions.release (action); exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end activate_action_at;

  procedure activate_action
    (sender : access Guiyom.Widget.Menu_Item_View.Object'class;
     user_data : System.Address)
  is
    accepted : Boolean;
    pragma Unreferenced (accepted);
  begin
    accepted := activate_action_at (sender, user_data);
  end activate_action;

  procedure set_popup_anchor
    (self     : in out Object'class;
     anchor   : not null Guiyom.Widget.Widget_Access;
     position : Positive)
  is
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
  begin
    if anchor.all not in Guiyom.Widget.Menu_Item_View.Object'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: popup anchor is not a Menu_Item_View";
    end if;

    retained := Guiyom.Widget.retain_live (anchor);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: popup anchor is not alive";
    end if;

    self.acquire (token);
    begin
      if self.popup_anchor /= null or else self.popup_position /= 0 then
        raise Program_Error with
          "Guiyom.Widget.Menu_View: popup anchor already published";
      end if;
      self.popup_anchor := anchor;
      self.popup_position := position;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    retained := False;
  exception
    when others =>
      if retained then
        Guiyom.Widget.release_live (anchor);
      end if;
      raise;
  end set_popup_anchor;

  function popup_position_of
    (self : in out Object'class) return Natural
  is
    position : Natural;
    token    : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      position := self.popup_position;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return position;
  end popup_position_of;

  procedure retain_popup_anchor
    (self   : in out Object'class;
     anchor : out Guiyom.Widget.Widget_Access)
  is
    candidate : Guiyom.Widget.Widget_Access := null;
    position  : Natural := 0;
    token     : Guiyom.Widget.Lock_Token;
  begin
    anchor := null;
    self.acquire (token);
    begin
      candidate := self.popup_anchor;
      position  := self.popup_position;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if (candidate = null) /= (position = 0) then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: popup anchor provenance is inconsistent";
    end if;

    if candidate /= null then
      if not Guiyom.Widget.retain_live (candidate) then
        raise Program_Error with
          "Guiyom.Widget.Menu_View: popup anchor is not retainable";
      end if;
      anchor := candidate;
    end if;
  end retain_popup_anchor;

  procedure retain_popup_host
    (self         : in out Object'class;
     self_ref     : not null Guiyom.Widget.Widget_Access;
     window       : in out Guiyom.Widget.Window.Handle;
     host         : out Guiyom.Widget.Widget_Access;
     host_is_self : out Boolean)
  is
    parent : Guiyom.Widget.Widget_Access := null;
  begin
    host := null;
    host_is_self := False;

    -- Context-menu and nested Menu_View roots can themselves be active popup
    -- nodes. Menu_Bar's root Menu_View is instead a child of Root_Popup, so
    -- its parent is the chain node. A standalone Menu_View may be neither.
    if Guiyom.Widget.Window.Presentation.popup_chain_depth_of
         (window, self_ref) /= 0
    then
      host := self_ref;
      host_is_self := True;
      return;
    end if;

    parent := self.get_parent_retained;
    if parent = null then
      return;
    end if;

    begin
      if Guiyom.Widget.Window.Presentation.popup_chain_depth_of
           (window, parent) /= 0
      then
        host := parent;
        parent := null;
      end if;
    exception
      when others =>
        Guiyom.Widget.release_live (parent);
        raise;
    end;

    if parent /= null then
      Guiyom.Widget.release_live (parent);
    end if;
  end retain_popup_host;

  function on_action_entered
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (ev, user_data);
    owner : Guiyom.Widget.Widget_Access := null;
    host  : Guiyom.Widget.Widget_Access := null;
    host_is_owner : Boolean := False;
    win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));
  begin
    retain_owner (sender, owner);

    if win.is_null then
      Guiyom.Widget.release_live (owner);
      return False;
    end if;

    retain_popup_host
      (Menu_View_Access(owner).all, owner, win, host, host_is_owner);

    if host /= null then
      Guiyom.Widget.Window.Presentation.hide_child_popups (win, host);
    elsif Menu_View_Access(owner).standalone then
      Guiyom.Widget.Window.Presentation.hide_popup (win);
    end if;

    if not host_is_owner and then host /= null then
      Guiyom.Widget.release_live (host);
      host := null;
    end if;
    Guiyom.Widget.release_live (owner);
    owner := null;
    return True;
  exception
    when others =>
      if not host_is_owner and then host /= null then
        Guiyom.Widget.release_live (host);
      end if;
      if owner /= null then
        Guiyom.Widget.release_live (owner);
      end if;
      raise;
  end on_action_entered;

  procedure set_anchor_open
    (anchor : not null Guiyom.Widget.Widget_Access;
     state  : Boolean) is
  begin
    if anchor.all not in Guiyom.Widget.Menu_Item_View.Object'class then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: submenu anchor identity is invalid";
    end if;

    Guiyom.Widget.Menu_Item_View.set_open_state
      (Guiyom.Widget.Menu_Item_View.Object'class(anchor.all), state);
  end set_anchor_open;

  function create_compact_child
    (snapshot : Guiyom.Menus.Snapshots.Snapshot; parent_position : Natural;
     maximum : Guiyom.Size) return Menu_View_Access;

  procedure activate_submenu
    (sender    : access Guiyom.Widget.Object'class;
     user_data : System.Address;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     expected_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     expected_pane : Guiyom.Widget.Widget_Access := null)
  is
    position : constant Positive := to_position (user_data);
    owner    : Guiyom.Widget.Widget_Access := null;
    host     : Guiyom.Widget.Widget_Access := null;
    host_is_owner : Boolean := False;
    child    : Guiyom.Widget.Widget_Access := null;
    menu     : Menu_View_Access := null;
    abs_x    : Guiyom.Coord;
    abs_y    : Guiyom.Coord;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    win      : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));
  begin
    retain_owner (sender, owner);
    if expected_control /= 0 then
      if expected_window.is_null or else owner /= expected_pane then
        raise Guiyom.Widget.Window.Presentation.Popup_Not_Admitted;
      end if;
      win := expected_window;
    end if;

    if win.is_null then
      Guiyom.Widget.release_live (owner);
      owner := null;
      raise Program_Error with "Menu_View submenu requires an owning Window.";
    end if;

    retain_popup_host
      (Menu_View_Access(owner).all, owner, win, host, host_is_owner);

    if host /= null then
      Guiyom.Widget.Window.Presentation.retain_child_popup
        (win, host, child);
    elsif Menu_View_Access(owner).standalone then
      Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
        (win, Guiyom.Widget.Widget_Access(sender), child, publication);
    end if;

    if child /= null then
      if child.all not in Object'class then
        raise Program_Error with
          "Guiyom.Widget.Menu_View: active child popup has invalid type";
      end if;

      if expected_control = 0 and then
         popup_position_of (Object'class(child.all)) = position
      then
        Guiyom.Widget.release_live (child);
        child := null;
        if not host_is_owner then
          Guiyom.Widget.release_live (host);
          host := null;
        end if;
        Guiyom.Widget.release_live (owner);
        owner := null;
        return;
      end if;

      Guiyom.Widget.release_live (child);
      child := null;
    end if;

    if Menu_View_Access(owner).compact then
      declare allocation : constant Guiyom.Rect := owner.get_geometry; begin
        menu := create_compact_child
          (Menu_View_Access(owner).snapshot, position, (allocation.width, allocation.height));
      end;
    else
      menu := create (Menu_View_Access(owner).snapshot, position);
    end if;
    menu.standalone := Menu_View_Access(owner).standalone;
    set_popup_anchor
      (menu.all, Guiyom.Widget.Widget_Access(sender), position);
    sender.get_absolute_position (abs_x, abs_y);

    if host = null then
      -- Preserve the existing standalone Menu_View contract: when the view is
      -- not itself hosted in the active popup chain, its submenu becomes the
      -- authoritative root popup.
      Guiyom.Widget.Window.Presentation.show_popup
        (win,
         popup               => Guiyom.Widget.Widget_Access(menu),
         x                   => (if menu.compact then 0 else abs_x + sender.get_width),
         y                   => abs_y,
         owner               => Guiyom.Widget.Widget_Access(sender),
         -- Hover may already have opened this column before the same physical
         -- click reaches its parent row. A standalone parent click enters;
         -- it does not toggle the whole child chain closed.
         dismiss_on_owner_press => not menu.standalone,
         trap_tab            => True,
         restore_focus       => True,
         focus_return_target => Guiyom.Widget.Widget_Access(sender),
         expected_control => expected_control,
         expected_publication => expected_publication);
    else
      Guiyom.Widget.Window.Presentation.show_child_popup
        (win,
         parent_popup => host,
         popup        => Guiyom.Widget.Widget_Access(menu),
         x            => (if menu.compact then 0 else abs_x + sender.get_width),
         y            => abs_y,
         opening_row  => (if menu.standalone then
           Guiyom.Widget.Widget_Access(sender) else null),
         expected_control => expected_control,
         expected_publication => expected_publication);
    end if;
    menu := null;

    -- Publication has transferred. If repaint fails after this state commit,
    -- report a post-publication failure; Window remains authoritative.
    begin
      set_anchor_open (Guiyom.Widget.Widget_Access(sender), True);
    exception
      when others =>
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Menu_View: child popup published before anchor state failed";
    end;

    if not host_is_owner then
      Guiyom.Widget.release_live (host);
      host := null;
    end if;
    Guiyom.Widget.release_live (owner);
    owner := null;
  exception
    when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
      -- Window ownership transferred even when post-publication cleanup or
      -- repaint failed. Repair the semantic anchor state without attempting
      -- to reclaim the Window-owned child.
      if menu /= null then
        begin
          set_anchor_open (Guiyom.Widget.Widget_Access(sender), True);
        exception
          when others =>
            null;
        end;
      end if;
      if child /= null then
        Guiyom.Widget.release_live (child);
      end if;
      if not host_is_owner and then host /= null then
        Guiyom.Widget.release_live (host);
      end if;
      if owner /= null then
        Guiyom.Widget.release_live (owner);
      end if;
      menu := null;
      raise;

    when others =>
      if child /= null then
        Guiyom.Widget.release_live (child);
      end if;
      if not host_is_owner and then host /= null then
        Guiyom.Widget.release_live (host);
      end if;
      if owner /= null then
        Guiyom.Widget.release_live (owner);
      end if;
      if menu /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(menu);
        begin
          begin
            Guiyom.Widget.destroy (widget);
          exception
            when others =>
              null;
          end;
        end;
      end if;
      raise;
  end activate_submenu;

  function focus_submenu_child
    (sender    : access Guiyom.Widget.Object'class;
     user_data : System.Address;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     expected_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     expected_root : Guiyom.Widget.Widget_Access := null;
     expected_pane : Guiyom.Widget.Widget_Access := null) return Boolean;

  procedure activate_submenu_item
    (sender    : access Guiyom.Widget.Menu_Item_View.Object'class;
     user_data : System.Address)
  is
    owner : Guiyom.Widget.Widget_Access := null;
    compact : Boolean;
    accepted : Boolean;
    pragma Unreferenced(accepted);
  begin
    retain_owner(sender, owner);
    -- Immutable construction policy, read while exact owner storage is held.
    compact := Menu_View_Access(owner).compact;
    release_hold(owner);
    if compact then
      accepted := focus_submenu_child(sender, user_data);
    else
      activate_submenu(sender, user_data);
    end if;
  exception
    when Guiyom.Widget.Window.Presentation.Popup_Not_Admitted =>
      release_hold(owner);
    when failure : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        begin release_hold(owner);
        exception when error : others =>
          Ada.Exceptions.Save_Occurrence(secondary, error);
          cleanup_failed := True;
        end;
        reraise_scroll_failure(primary, secondary, cleanup_failed);
      end;
  end activate_submenu_item;

  function on_submenu_entered
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    pragma Unreferenced (ev);
  begin
    activate_submenu (sender, user_data);
    return True;
  exception
    when Guiyom.Widget.Window.Presentation.Popup_Not_Admitted => return False;
  end on_submenu_entered;

  function focus_submenu_child
    (sender    : access Guiyom.Widget.Object'class;
     user_data : System.Address;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication :
       Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
     expected_window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
     expected_root : Guiyom.Widget.Widget_Access := null;
     expected_pane : Guiyom.Widget.Widget_Access := null) return Boolean
  is
    position : constant Positive := to_position (user_data);
    owner    : Guiyom.Widget.Widget_Access := null;
    host     : Guiyom.Widget.Widget_Access := null;
    child    : Guiyom.Widget.Widget_Access := null;
    host_is_owner : Boolean := False;
    object, current_scope : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    lease_settled : Boolean := False;
    current_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    current_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
    accepted : Boolean := False;
    publication :
      Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));

    procedure capture_child is
    begin
      if child /= null then
        return;
      end if;

      if host /= null then
        Guiyom.Widget.Window.Presentation.retain_child_popup
          (win, host, child);
      else
        Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
          (win,
           Guiyom.Widget.Widget_Access(sender),
           child,
           publication);
      end if;
    end capture_child;

    procedure release_holds is
      first_failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence (first_failure, error);
          failed := True;
        end if;
      end remember;
    begin
      begin release_hold (current_scope);
      exception when error : others => remember (error); end;
      begin release_hold (child);
      exception when error : others => remember (error); end;
      if not host_is_owner then
        begin release_hold (host);
        exception when error : others => remember (error); end;
      end if;
      begin release_hold (owner);
      exception when error : others => remember (error); end;
      if not lease_settled then
        lease_settled := True;
        begin Guiyom.Session.Widget_Bridge.release_window_call (lease);
        exception when error : others => remember (error); end;
      end if;
      if failed then Ada.Exceptions.Reraise_Occurrence (first_failure); end if;
    end release_holds;
  begin
    retain_owner (sender, owner);
    if expected_control /= 0 then
      if expected_window.is_null or else expected_root = null or else
         owner /= expected_pane or else
         not Guiyom.Widget.Window.Presentation.try_acquire_window
           (expected_window, object, lease)
      then
        release_holds;
        return False;
      end if;
      win := expected_window;
      Guiyom.Widget.Window_Impl.capture_menu_scope
        (Guiyom.Widget.Window_Impl.from_widget (object), lease, expected_root,
         current_scope, current_control, current_publication);
      accepted := current_scope = owner and then current_control = expected_control and then
        current_publication = expected_publication;
      release_hold (current_scope);
      if not accepted or else
         expected_publication = Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'Last
      then release_holds; return False; end if;
    end if;
    if Guiyom.Menus.Snapshots.kind_at
         (Menu_View_Access(owner).snapshot, position) /= Guiyom.Menus.Submenu
    then
      release_holds;
      return False;
    end if;

    if win.is_null then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: submenu keyboard entry requires an owning Window";
    end if;

    retain_popup_host
      (Menu_View_Access(owner).all, owner, win, host, host_is_owner);

    begin
      activate_submenu
        (sender, user_data, expected_control, expected_publication,
         expected_window, expected_pane);
    exception
      when Guiyom.Widget.Window.Presentation.Popup_Published_Failure =>
        -- Publication is already authoritative. Best-effort focus convergence
        -- keeps the keyboard level aligned with the committed child.
        begin
          capture_child;
          if child /= null and then expected_control = 0 and then
             not Menu_View_Access(owner).compact then
            Guiyom.Widget.Window.Presentation.advance_focus_within
              (win, child, Guiyom.Widget.Focus.First);
          end if;
        exception
          when others =>
            null;
        end;
        -- The outer handler settles every hold while preserving this primary.
        raise;
    end;

    if Menu_View_Access(owner).compact then
      -- Successful publication handled the command even if an off-lock callback
      -- superseded that pane. Current-tip layout owns focus/reveal convergence;
      -- no trailing acknowledgment lookup can turn the accepted command into a
      -- retryable rejection, and no stale postpublication effect is attempted.
      release_holds;
      return True;
    end if;

    capture_child;
    if child = null then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: submenu activation produced no authoritative child";
    end if;

    if expected_control /= 0 then
      Guiyom.Widget.Window_Impl.capture_menu_scope
        (Guiyom.Widget.Window_Impl.from_widget (object), lease, expected_root,
         current_scope, current_control, current_publication);
      accepted := current_scope = child and then current_control = expected_control and then
        current_publication =
          Guiyom.Widget.Window.Presentation.Popup_Publication_Revision'Succ(expected_publication);
      release_hold (current_scope);
      if accepted then
        accepted := Guiyom.Widget.Window_Impl.advance_focus_at_revision
          (Guiyom.Widget.Window_Impl.from_widget (object), lease, child,
           Guiyom.Widget.Focus.First, expected_control, expected_root, current_publication);
      end if;
      release_holds;
      return accepted;
    end if;
    begin
      Guiyom.Widget.Window.Presentation.advance_focus_within
        (win, child, Guiyom.Widget.Focus.First);
    exception
      when failure : others =>
        raise Guiyom.Widget.Window.Presentation.Popup_Published_Failure with
          "Guiyom.Widget.Menu_View: child popup authoritative before "
          & "first-item focus failed: "
          & Ada.Exceptions.exception_message (failure);
    end;

    release_holds;
    return True;
  exception
    when Guiyom.Widget.Window.Presentation.Popup_Not_Admitted =>
      release_holds;
      return False;
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin release_holds; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end focus_submenu_child;

  function close_keyboard_level
    (sender     : access Guiyom.Widget.Object'class;
     close_root : Boolean) return Boolean
  is
    owner       : Guiyom.Widget.Widget_Access := null;
    host        : Guiyom.Widget.Widget_Access := null;
    child       : Guiyom.Widget.Widget_Access := null;
    anchor      : Guiyom.Widget.Widget_Access := null;
    parent_owner : Guiyom.Widget.Widget_Access := null;
    parent_host  : Guiyom.Widget.Widget_Access := null;
    host_is_owner        : Boolean := False;
    parent_host_is_owner : Boolean := False;
    win : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access(sender));

    procedure release_holds is
    begin
      release_hold (child);
      if not parent_host_is_owner then
        release_hold (parent_host);
      end if;
      release_hold (parent_owner);
      release_hold (anchor);
      if not host_is_owner then
        release_hold (host);
      end if;
      release_hold (owner);
    end release_holds;
  begin
    if win.is_null then
      return False;
    end if;

    retain_owner (sender, owner);
    retain_popup_host
      (Menu_View_Access(owner).all, owner, win, host, host_is_owner);
    if host = null then
      release_holds;
      return False;
    end if;

    Guiyom.Widget.Window.Presentation.retain_child_popup
      (win, host, child);
    if child /= null then
      Guiyom.Widget.Window.Presentation.hide_child_popups (win, host);
      release_holds;
      return True;
    end if;

    retain_popup_anchor (Menu_View_Access(owner).all, anchor);
    if anchor /= null then
      retain_owner (anchor, parent_owner);
      retain_popup_host
        (Menu_View_Access(parent_owner).all,
         parent_owner,
         win,
         parent_host,
         parent_host_is_owner);
      if parent_host = null then
        if not Menu_View_Access(parent_owner).standalone then
          raise Program_Error with
            "Guiyom.Widget.Menu_View: nested keyboard close has no parent popup host";
        end if;
        Guiyom.Widget.Window.Presentation.hide_popup (win);
      else
        Guiyom.Widget.Window.Presentation.hide_child_popups (win, parent_host);
      end if;
      win.request_widget_focus (anchor);
      release_holds;
      return True;
    end if;

    if not close_root then
      release_holds;
      return False;
    end if;

    Guiyom.Widget.Window.Presentation.hide_popup (win);
    release_holds;
    return True;
  exception
    when others =>
      release_holds;
      raise;
  end close_keyboard_level;

  function on_item_key_pressed
    (sender    : access Guiyom.Widget.Object'class;
     ev        : access constant Guiyom.Events.Event;
     user_data : System.Address)
  return Boolean
  is
    key    : constant Guiyom.Events.Standard_Key := ev.key.logical_key.standard;
    dir    : Guiyom.Widget.Focus.Direction;
    owner  : Guiyom.Widget.Widget_Access := null;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
  begin
    if not sender.is_focused then
      return False;
    end if;

    case key is
      when Guiyom.Events.Standard_Right =>
        return focus_submenu_child (sender, user_data);

      when Guiyom.Events.Standard_Left =>
        return close_keyboard_level (sender, close_root => False);

      when Guiyom.Events.Standard_Escape =>
        return close_keyboard_level (sender, close_root => True);

      when Guiyom.Events.Standard_Up =>
        dir := Guiyom.Widget.Focus.Previous;

      when Guiyom.Events.Standard_Down =>
        dir := Guiyom.Widget.Focus.Next;

      when Guiyom.Events.Standard_Home =>
        dir := Guiyom.Widget.Focus.First;

      when Guiyom.Events.Standard_End =>
        dir := Guiyom.Widget.Focus.Last;

      when others =>
        return False;
    end case;

    retain_owner (sender, owner);
    window := Guiyom.Widget.Window.find_owning_window (owner);
    if window.is_null then
      raise Program_Error with
        "Guiyom.Widget.Menu_View: focused row has no owning Window";
    end if;

    Guiyom.Widget.Window.Presentation.advance_focus_within
      (window, owner, dir);

    Guiyom.Widget.release_live (owner);
    owner := null;
    return True;
  exception
    when others =>
      if owner /= null then
        Guiyom.Widget.release_live (owner);
      end if;
      raise;
  end on_item_key_pressed;

  procedure build_direct_items
    (self            : in out Object;
     parent_position : Natural)
  is
    pending : Guiyom.Widget.Widget_Access := null;
    item_count : constant Natural :=
      Guiyom.Menus.Snapshots.direct_child_count
        (self.snapshot, parent_position);

    procedure configure_row (row : Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access) is
      token : Guiyom.Widget.Lock_Token;
      label_node : Guiyom.Widget.Widget_Access;
    begin
      if self.overflow /= Scroll_Overflow then return; end if;
      row.acquire(token);
      begin
        label_node := Guiyom.Widget.Menu_Item_View.Planning.owned_label_locked
          (Guiyom.Widget.Menu_Item_View.Object(row.all));
      exception
        when others => Guiyom.Widget.release(token); raise;
      end;
      Guiyom.Widget.release(token);
      -- The unpublished pending row still owns its sole Label; no external
      -- callback or publication occurs between observation and configuration.
      Guiyom.Widget.Label.Presentation.configure_numeric_evidence
        (Guiyom.Widget.Label.Object(label_node.all));
    end configure_row;
  begin
    if self.overflow = Scroll_Overflow then
      pending := Guiyom.Widget.Widget_Access(Guiyom.Widget.Scroll_Area.create);
      Guiyom.Widget.Scroll_Area.Prepared.configure_manual_commit
        (Guiyom.Widget.Scroll_Area.Scroll_Area_Access(pending).all,
         acknowledge_manual_scroll_locked'Access);
      self.add_child(pending);
      self.scroll_area := Guiyom.Widget.Scroll_Area.Scroll_Area_Access(pending);
      pending := null;
    end if;
    pending :=
      (if self.overflow = Scroll_Overflow then create_scroll_content(item_count)
       else Guiyom.Widget.Widget_Access(Guiyom.Widget.Layout.Column.create));
    self.inner_col := Guiyom.Widget.Layout.Box.Box_Access(pending);
    if not Guiyom.Widget.retain_live(pending) then
      raise Program_Error with "Menu_View: lost new content column";
    end if;
    self.column_hold.widget := pending;
    if self.overflow = Scroll_Overflow then
      self.scroll_area.set_content(pending);
      Guiyom.Widget.Scroll_Area.Prepared.configure_content_projection
        (self.scroll_area.all, pending);
    else
      self.add_child(pending);
    end if;
    pending := null;
    self.inner_col.set_spacing(0);
    self.inner_col.set_visible(True);

    if self.compact then
      pending := Guiyom.Widget.Menu_View.Compact_Back.create(self.compact_child);
      self.add_child(pending);
      self.back_chrome := pending;
      pending := null;
    end if;

    for child_ordinal in 1 .. item_count loop
      declare
        index : constant Positive :=
          Guiyom.Menus.Snapshots.direct_child_position_at
            (self.snapshot, parent_position, Positive(child_ordinal));
      begin
        case Guiyom.Menus.Snapshots.kind_at (self.snapshot, index) is
            when Guiyom.Menus.Action_Item =>
              declare
                activation_enabled : constant Boolean :=
                  Guiyom.Menus.Snapshots.enabled_at (self.snapshot, index);
                item_view : constant
                  Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access :=
                    Guiyom.Widget.Menu_Item_View.create
                      (Guiyom.Menus.Snapshots.label_at (self.snapshot, index),
                       activation_enabled => activation_enabled);
              begin
                pending := Guiyom.Widget.Widget_Access(item_view);
                configure_row(item_view);
                self.inner_col.add_child(pending);
                pending := null;
                if not self.compact then
                item_view.add_listener
                  (Guiyom.Events.Mouse_Enter,
                   on_action_entered'unrestricted_access,
                   to_address (index));
                end if;
                if activation_enabled then
                  item_view.set_activation_handler
                    (activate_action'unrestricted_access, to_address (index));
                  item_view.add_listener
                    (Guiyom.Events.Key_Press,
                     on_item_key_pressed'unrestricted_access,
                     to_address (index));
                end if;
              end;

            when Guiyom.Menus.Separator =>
              pending := Guiyom.Widget.Widget_Access(create_separator);
              self.inner_col.add_child(pending);
              pending := null;

            when Guiyom.Menus.Submenu =>
              declare
                item_view : constant
                  Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access :=
                    Guiyom.Widget.Menu_Item_View.create
                      (Guiyom.Menus.Snapshots.label_at (self.snapshot, index) &
                       "  >");
              begin
                pending := Guiyom.Widget.Widget_Access(item_view);
                configure_row(item_view);
                self.inner_col.add_child(pending);
                pending := null;
                item_view.set_activation_handler
                  (activate_submenu_item'unrestricted_access,
                   to_address (index));
                if not self.compact then
                item_view.add_listener
                  (Guiyom.Events.Mouse_Enter,
                   on_submenu_entered'unrestricted_access,
                   to_address (index));
                end if;
                item_view.add_listener
                  (Guiyom.Events.Key_Press,
                   on_item_key_pressed'unrestricted_access,
                   to_address (index));
              end;
        end case;
      end;
    end loop;

    self.set_visible (True);
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if pending /= null then
          begin
            -- A failed attachment may already have transferred ownership.
            if pending.get_parent = null then Guiyom.Widget.destroy(pending); end if;
          exception
            when cleanup : others =>
              Ada.Exceptions.Raise_Exception(Ada.Exceptions.Exception_Identity(primary),
                Ada.Exceptions.Exception_Message(primary) & "; pending cleanup: " &
                Ada.Exceptions.Exception_Information(cleanup));
          end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end build_direct_items;

  procedure cleanup_failed_create (self : Menu_View_Access)
  is
    owned : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(self);
  begin
    begin
      Guiyom.Widget.destroy (owned);
    exception
      when others =>
        null;
    end;
  end cleanup_failed_create;

  function compact_snapshot (snapshot : Guiyom.Menus.Snapshots.Snapshot) return Boolean is
    type Frame is record
      parent : Natural := 0;
      next_child : Positive := 1;
    end record;
    stack : array (Positive range 1 .. 16) of Frame;
    depth : Positive := 1;
    hierarchical : Boolean := False;
  begin
    loop
      if stack(depth).next_child >
        Guiyom.Menus.Snapshots.direct_child_count(snapshot, stack(depth).parent)
      then
        exit when depth = 1;
        depth := depth - 1;
      else
        declare
          position : constant Positive := Guiyom.Menus.Snapshots.direct_child_position_at
            (snapshot, stack(depth).parent, stack(depth).next_child);
        begin
          stack(depth).next_child := stack(depth).next_child + 1;
          if Guiyom.Menus.Snapshots.kind_at(snapshot, position) = Guiyom.Menus.Submenu then
            hierarchical := True;
            if depth = stack'Last then
              raise Constraint_Error with "Menu_View: compact hierarchy exceeds 16 panes";
            end if;
            depth := depth + 1;
            stack(depth) := (parent => position, next_child => 1);
          end if;
        end;
      end if;
    end loop;
    return hierarchical;
  end compact_snapshot;

  function create_internal
    (model : not null Guiyom.Menus.Menu_Model_Access;
     overflow : Overflow_Policy;
     maximum : Guiyom.Size) return Menu_View_Access
  is
    self : constant Menu_View_Access := new Object;
  begin
    self.overflow := overflow;
    self.maximum_client_extent := maximum;
    Guiyom.Menus.Snapshots.capture(self.snapshot, model);
    if overflow = Scroll_Overflow then self.compact := compact_snapshot(self.snapshot); end if;
    build_direct_items(Object(self.all), 0);
    return self;
  exception
    when others => cleanup_failed_create(self); raise;
  end create_internal;

  function create (model : not null Guiyom.Menus.Menu_Model_Access)
    return Menu_View_Access is
  begin
    return create_internal(model, Reject_Overflow, (0, 0));
  end create;

  function create
    (snapshot        : Guiyom.Menus.Snapshots.Snapshot;
     parent_position : Natural := 0) return Menu_View_Access
  is
    self : constant Menu_View_Access := new Object;
  begin
    Guiyom.Menus.Snapshots.copy_subtree
      (self.snapshot, snapshot, parent_position);
    build_direct_items (Object(self.all), 0);
    return self;
  exception
    when others =>
      cleanup_failed_create (self);
      raise;
  end create;

  function create_compact_child
    (snapshot : Guiyom.Menus.Snapshots.Snapshot; parent_position : Natural;
     maximum : Guiyom.Size) return Menu_View_Access
  is
    self : constant Menu_View_Access := new Object;
  begin
    self.compact := True;
    self.compact_child := True;
    self.overflow := Scroll_Overflow;
    self.maximum_client_extent := maximum;
    Guiyom.Menus.Snapshots.copy_subtree(self.snapshot, snapshot, parent_position);
    build_direct_items(Object(self.all), 0);
    return self;
  exception
    when others => cleanup_failed_create(self); raise;
  end create_compact_child;

  function create_standalone_flat_root
    (model : not null Guiyom.Menus.Menu_Model_Access) return Menu_View_Access
  is
    view : Menu_View_Access := null;
  begin
    view := create (model);
    for position in 1 .. Guiyom.Menus.Snapshots.length (view.snapshot) loop
      if Guiyom.Menus.Snapshots.kind_at (view.snapshot, position) =
        Guiyom.Menus.Submenu
      then
        raise Constraint_Error with "Menu_View: standalone cascades are unsupported";
      end if;
    end loop;
    view.standalone := True;
    return view;
  exception
    when others =>
      if view /= null then cleanup_failed_create (view); end if;
      raise;
  end create_standalone_flat_root;

  procedure require_fresh_flat_scroll_root
    (root : not null Menu_View_Access; client_extent : Guiyom.Size)
  is
    label_node : Guiyom.Widget.Widget_Access;
  begin
    -- Exclusive unpublished construction ownership permits this bounded
    -- inspection without publishing a new lock/retain or callback boundary.
    if client_extent.width = 0 or else client_extent.height = 0 or else
       client_extent.width = Guiyom.Extent(Guiyom.Coord'Last) or else
       client_extent.height = Guiyom.Extent(Guiyom.Coord'Last)
    then
      raise Constraint_Error with "Menu_View: positive finite exact client required";
    end if;
    if root.all'Tag /= Object'Tag or else root.parent /= null or else
       root.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       root.reclaim_requested or else root.lock_count /= 0 or else
       not root.standalone or else root.overflow /= Scroll_Overflow or else
       root.compact or else root.compact_child or else
       root.maximum_client_extent /= client_extent
    then
      raise Program_Error with "Menu_View: fresh exact flat Scroll root required";
    end if;
    require_content_locked(Object(root.all));
    if root.inner_col.all'Tag /= Scroll_Content'Tag or else
       Natural(Guiyom.Widget.Object(root.inner_col.all).children.length) >
         Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN or else
       Natural(Guiyom.Widget.Object(root.inner_col.all).children.length) /=
         Guiyom.Menus.Snapshots.length(root.snapshot)
    then
      raise Program_Error with "Menu_View: exact flat Scroll row topology required";
    end if;
    for position in 1 .. Guiyom.Menus.Snapshots.length(root.snapshot) loop
      if Guiyom.Menus.Snapshots.kind_at(root.snapshot, position) = Guiyom.Menus.Submenu then
        raise Constraint_Error with "Menu_View: standalone cascades are unsupported";
      end if;
    end loop;
    for row of Guiyom.Widget.Object(root.inner_col.all).children loop
      if row = null or else
         not exact_scroll_row(Scroll_Content(root.inner_col.all), row, label_node)
      then
        raise Program_Error with "Menu_View: fresh flat Scroll row changed";
      end if;
    end loop;
  end require_fresh_flat_scroll_root;

  function create_standalone_flat_scroll_root
    (model : not null Guiyom.Menus.Menu_Model_Access;
     client_extent : Guiyom.Size) return Menu_View_Access
  is
    view : Menu_View_Access := null;
  begin
    if client_extent.width = 0 or else client_extent.height = 0 or else
       client_extent.width = Guiyom.Extent(Guiyom.Coord'Last) or else
       client_extent.height = Guiyom.Extent(Guiyom.Coord'Last)
    then
      raise Constraint_Error with "Menu_View: positive finite exact client required";
    end if;
    view := create_internal(model, Scroll_Overflow, client_extent);
    for position in 1 .. Guiyom.Menus.Snapshots.length(view.snapshot) loop
      if Guiyom.Menus.Snapshots.kind_at(view.snapshot, position) = Guiyom.Menus.Submenu then
        raise Constraint_Error with "Menu_View: standalone cascades are unsupported";
      end if;
    end loop;
    view.standalone := True;
    require_fresh_flat_scroll_root(view, client_extent);
    return view;
  exception
    when others =>
      if view /= null then cleanup_failed_create(view); end if;
      raise;
  end create_standalone_flat_scroll_root;

  procedure require_menu_policy
    (policy : Guiyom.Window_Creation_Policy; qualified : Boolean := False) is
  begin
    if policy.role = Guiyom.Ordinary_Window or else
       (qualified and then policy.role /= Guiyom.Non_Activating_Auxiliary_Window)
    then
      raise Constraint_Error with "Menu_View: incompatible Window presentation policy";
    end if;
  end require_menu_policy;

  function create_menu_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     initial_client_size : Guiyom.Size;
     root_pane_extent : Guiyom.Size;
     hierarchical : Boolean;
     title : String := "";
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window))
    return Guiyom.Widget.Window.Handle
  is
    view : Menu_View_Access := null;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    held : Boolean := False;
    detached : Guiyom.Widget.Widget_Access := null;
    object : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    lease_settled : Boolean := False;
    accepted : Boolean;
  begin
    require_menu_policy (policy);
    if initial_client_size.width = 0 or else initial_client_size.height = 0 then
      raise Constraint_Error with "Menu_View: finite positive client size required";
    end if;
    if hierarchical and then
      (root_pane_extent.width = 0 or else root_pane_extent.height = 0 or else
       root_pane_extent.width > initial_client_size.width or else
       root_pane_extent.height > initial_client_size.height)
    then
      raise Constraint_Error with "Menu_View: root pane must fit the client";
    end if;
    if hierarchical then
      view := create (model);
      view.standalone := True;
    else
      view := create_standalone_flat_root (model);
    end if;
    window := Guiyom.Widget.Window.create
      (context, initial_client_size, title,
       policy => policy,
       dismissal_policy => Guiyom.Widget.Window.Hide_On_Close);
    held := Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(view));
    if not held then raise Program_Error with "Menu_View construction lost root"; end if;
    window.add_child (Guiyom.Widget.Widget_Access(view));
    if hierarchical then
      if not Guiyom.Widget.Window.Presentation.try_acquire_window
        (window, object, lease)
      then raise Program_Error with "Menu_View: construction lost Window"; end if;
      accepted := Guiyom.Widget.Window_Impl.configure_strict_root
        (Guiyom.Widget.Window_Impl.from_widget (object), lease,
         Guiyom.Widget.Widget_Access(view), root_pane_extent);
      lease_settled := True;
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      if not accepted then
        raise Constraint_Error with "Menu_View: complete root content does not fit";
      end if;
    end if;
    held := False;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(view));
    view := null;
    return window;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if not lease_settled then
          lease_settled := True;
          begin Guiyom.Session.Widget_Bridge.release_window_call (lease);
          exception when others => null; end;
        end if;
        -- A failed add may already have transferred the child. Resolve its
        -- actual parent while the construction hold keeps storage alive.
        if view /= null then
          begin
            if view.get_parent = null then
              detached := Guiyom.Widget.Widget_Access(view);
              Guiyom.Widget.destroy (detached);
            end if;
          exception when others => null; end;
        end if;
        if not window.is_null then
          begin Guiyom.Widget.Window.destroy (window);
          exception when others => null; end;
        end if;
        if held then
          held := False;
          begin Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(view));
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end create_menu_window;

  function create_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     initial_client_size : Guiyom.Size;
     title : String := "";
     overflow : Overflow_Policy := Reject_Overflow;
     qualification : access Guiyom.Widget.Window.Creation_Qualification'Class := null;
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window))
    return Guiyom.Widget.Window.Handle
  is
    root : aliased Menu_View_Access := null;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;

    procedure compose
      (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) is
    begin
      size := initial_client_size;
      if overflow = Scroll_Overflow then
        Construction.attach_initial_scroll(owner, root, initial_client_size);
      else
        Construction.attach_initial(owner, root);
      end if;
    end compose;
  begin
    require_menu_policy (policy, qualification /= null);
    -- Preserve the established caller-sized unqualified flat path unchanged.
    if qualification = null and then overflow = Reject_Overflow then
      return create_menu_window
        (context, model, initial_client_size, initial_client_size, False, title, policy);
    end if;
    if initial_client_size.width = 0 or else initial_client_size.height = 0 or else
       initial_client_size.width = Guiyom.Extent(Guiyom.Coord'Last) or else
       initial_client_size.height = Guiyom.Extent(Guiyom.Coord'Last)
    then
      raise Constraint_Error with "Menu_View: positive finite client extent required";
    end if;
    if overflow = Scroll_Overflow then
      root := Construction.create_flat_scroll_root(model, initial_client_size);
    else
      root := Construction.create_flat_root(model);
    end if;
    if qualification /= null then
      window := Guiyom.Widget.Window.Construction.create_qualified
        (qualification.all, context, initial_client_size, title,
         policy, compose'Access);
    else
      begin
        window := Guiyom.Widget.Window.Construction.create_measured
          (context, title, policy, compose'Access);
      exception
        when Guiyom.Session.Widget_Bridge.Initial_Fixed_Size_Unsupported =>
          raise Unsupported_Fixed_Size with "Exact Menu fixed-size control unavailable";
        when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
          raise Unsupported_Fixed_Size with "Exact Menu backend numeric geometry unsupported";
      end;
      if not window.set_resizable(False) then
        raise Unsupported_Fixed_Size with "Exact Menu fixed-size control became unavailable";
      end if;
    end if;
    return window;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
        detached : Guiyom.Widget.Widget_Access;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        -- Aliased consuming attachment clears root before possible transfer,
        -- including exceptional return. Never inspect or reclaim a null receipt.
        if root /= null then
          detached := Guiyom.Widget.Widget_Access(root);
          begin Guiyom.Widget.destroy(detached); exception when others => null; end;
        end if;
        if not window.is_null then
          begin Guiyom.Widget.Window.destroy(window); exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end create_window;

  function create_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     initial_client_size : Guiyom.Size;
     root_pane_extent : Guiyom.Size;
     title : String := "";
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window)) return Guiyom.Widget.Window.Handle is
  begin
    return create_menu_window
      (context, model, initial_client_size, root_pane_extent, True, title, policy);
  end create_window;

  function natural_measurement_representable (value : Guiyom.Measure_Result)
    return Boolean is
    (value.minimum.width < Guiyom.Extent(Guiyom.Coord'Last) and then
     value.minimum.height < Guiyom.Extent(Guiyom.Coord'Last) and then
     value.preferred.width < Guiyom.Extent(Guiyom.Coord'Last) and then
     value.preferred.height < Guiyom.Extent(Guiyom.Coord'Last));


  function numeric_chrome_supported
    (client : Guiyom.Size;
     inset, bar_length, thickness : Guiyom.Extent;
     limits : Guiyom.Widget.Layout.Numeric_Admission.Prepared_Limits) return Boolean
  is
    package Numeric renames Guiyom.Widget.Layout.Numeric_Admission;
  begin
    -- The fixed Menu/Area/Viewport and scrollbar placement/primitive path
    -- is bounded independently of row presence. Explicit metric terms also
    -- cover unclamped minima; no cumulative Column extent is included.
    return Numeric.supported
      ([client.width, client.width, client.width, inset, bar_length, thickness], 0, limits)
      and then Numeric.supported
      ([client.height, client.height, client.height, inset, bar_length, thickness], 0, limits);
  end numeric_chrome_supported;

  function numeric_row_supported
    (row_size, label_size, client : Guiyom.Size;
     column_width, row_surplus, pad_x : Guiyom.Extent;
     paragraph : Guiyom.Text_Layout.Extents;
     alignment : Guiyom.Widget.Label.Horizontal_Alignment;
     native_bound : Guiyom.Coord;
     limits : Guiyom.Widget.Layout.Numeric_Admission.Prepared_Limits) return Boolean
  is
    package Numeric renames Guiyom.Widget.Layout.Numeric_Admission;
    row_width : constant Guiyom.Extent :=
      Guiyom.Extent'Max(client.width, Guiyom.Extent'Max(column_width, row_size.width));
    row_height : constant Guiyom.Extent := Guiyom.Widget.saturating_add
      (row_size.height, row_surplus);
    paragraph_x, paragraph_y, label_y : Guiyom.Extent := 0;
  begin
    if native_bound < 0 or else
       row_size.height > Guiyom.Extent(Guiyom.Coord'Last) - row_surplus
    then return False; end if;
    if paragraph.width < 0 or else paragraph.height < 0 then
      raise Program_Error with "Menu_View: negative numeric paragraph extents";
    end if;
    if alignment /= Guiyom.Widget.Label.Leading and then
       label_size.width > Guiyom.Extent(paragraph.width)
    then
      paragraph_x := label_size.width - Guiyom.Extent(paragraph.width);
      if alignment = Guiyom.Widget.Label.Center then
        paragraph_x := paragraph_x / 2;
      end if;
    end if;
    if label_size.height >= Guiyom.Extent(paragraph.height) then
      paragraph_y := (label_size.height - Guiyom.Extent(paragraph.height)) / 2;
    else
      paragraph_y := (Guiyom.Extent(paragraph.height) - label_size.height) / 2;
    end if;
    if row_height > label_size.height then
      label_y := (row_height - label_size.height) / 2;
    end if;
    -- Fixed built-in path: root/Area/Viewport placements, integer-rebased
    -- row, owned Label, paragraph origin, native point. The three client
    -- terms conservatively cover ancestor placements. The audited path has
    -- fixed zero Window/Menu and Area/Viewport origins; per-term
    -- scale/cast/affine depth is at most 16.
    -- Visible row origin is bounded by its extent plus viewport, not by the
    -- cumulative Column height. Row and Label extents are distinct: public
    -- size policy can allocate a row smaller than its preferred Label.
    return Numeric.supported
      ([client.width, client.width, client.width, row_width, pad_x,
        paragraph_x, Guiyom.Extent'Max(row_width, Guiyom.Extent(native_bound))],
       native_bound, limits)
      and then Numeric.supported
      ([client.height, client.height, client.height, row_height, label_y,
        paragraph_y, Guiyom.Extent'Max(row_height, Guiyom.Extent(native_bound))],
       native_bound, limits);
  end numeric_row_supported;

  function scroll_measurement
    (natural : Guiyom.Size; tallest_row, row_minimum_width, inset, bar_length : Guiyom.Extent;
     definition : Guiyom.Theme.Definition; scales : Guiyom.Scale_Set;
     maximum : Guiyom.Size;
     extent_rule : Initial_Extent_Rule := Within_Maximum) return Guiyom.Measure_Result
  is
    thickness : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (definition.metrics.scroll_bar_extent, scales.display_scale);
    content_w : constant Guiyom.Extent := natural.width - Guiyom.Extent'min(natural.width, inset);
    content_h : constant Guiyom.Extent := natural.height - Guiyom.Extent'min(natural.height, inset);
  begin
    for bits in 0 .. 3 loop
      declare
        horizontal : constant Boolean := bits mod 2 = 1;
        vertical : constant Boolean := bits / 2 = 1;
        width : constant Guiyom.Extent :=
          (if extent_rule = Exact_Client then maximum.width else
           Guiyom.Extent'min(maximum.width,
             Guiyom.Widget.saturating_add(natural.width, (if vertical then thickness else 0))));
        height : constant Guiyom.Extent :=
          (if extent_rule = Exact_Client then maximum.height else
           Guiyom.Extent'min(maximum.height,
             Guiyom.Widget.saturating_add(natural.height, (if horizontal then thickness else 0))));
        inner_w : constant Guiyom.Extent := width - Guiyom.Extent'min(width, inset);
        inner_h : constant Guiyom.Extent := height - Guiyom.Extent'min(height, inset);
        viewport_w : constant Guiyom.Extent := inner_w -
          (if vertical then Guiyom.Extent'min(inner_w, thickness) else 0);
        viewport_h : constant Guiyom.Extent := inner_h -
          (if horizontal then Guiyom.Extent'min(inner_h, thickness) else 0);
        minimum_w : constant Guiyom.Extent := Guiyom.Widget.saturating_add(inset,
          Guiyom.Widget.saturating_add((if vertical then thickness else 0),
            Guiyom.Extent'max(row_minimum_width,
              (if horizontal then bar_length else 1))));
        minimum_h : constant Guiyom.Extent := Guiyom.Widget.saturating_add(inset,
          Guiyom.Widget.saturating_add((if horizontal then thickness else 0),
            Guiyom.Extent'max(tallest_row,
              (if vertical then bar_length else 1))));
      begin
        if (content_w > viewport_w) = horizontal and then
           (content_h > viewport_h) = vertical
        then
          if extent_rule = Exact_Client then
            if viewport_w = 0 or else viewport_h = 0 or else
               width < minimum_w or else height < minimum_h
            then
              raise Constraint_Error with "Menu_View: exact client is below scrolling minimum";
            end if;
            return (minimum => (minimum_w, minimum_h), preferred => (width, height));
          end if;
          return (minimum => (minimum_w, minimum_h),
            preferred => (Guiyom.Extent'max(width, minimum_w),
                          Guiyom.Extent'max(height, minimum_h)));
        end if;
      end;
    end loop;
    raise Program_Error with "Menu_View: no stable finite scrollbar geometry";
  end scroll_measurement;

  function compact_measurement
    (natural : Guiyom.Size; back : Guiyom.Measure_Result;
     inset, bar_length : Guiyom.Extent;
     definition : Guiyom.Theme.Definition; scales : Guiyom.Scale_Set;
     maximum : Guiyom.Size) return Guiyom.Measure_Result
  is
    thickness : constant Guiyom.Extent := Guiyom.Widget.to_physical_extent
      (definition.metrics.scroll_bar_extent, scales.display_scale);
    -- Both possible strips are reserved regardless of this pane's current
    -- content. A later child can need either axis without losing its Back or
    -- positive interactive viewport. Natural row geometry remains untouched.
    viewport_floor : constant Guiyom.Extent :=
      Guiyom.Extent'Max(1, Guiyom.Extent'Max(back.preferred.height, bar_length));
    floor : constant Guiyom.Size :=
      (Guiyom.Widget.saturating_add(inset,
         Guiyom.Widget.saturating_add(thickness,
           Guiyom.Extent'Max(back.preferred.width, Guiyom.Extent'Max(1, bar_length)))),
       Guiyom.Widget.saturating_add(inset,
         Guiyom.Widget.saturating_add(back.preferred.height,
           Guiyom.Widget.saturating_add(thickness, viewport_floor))));
  begin
    if back.preferred.width = 0 or else back.preferred.height = 0 then
      raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
        "Menu Back has no positive interactive extent";
    end if;
    return (minimum => floor, preferred =>
      (Guiyom.Extent'Max(floor.width, Guiyom.Extent'Min(maximum.width,
         Guiyom.Widget.saturating_add(natural.width, thickness))),
       Guiyom.Extent'Max(floor.height, Guiyom.Extent'Min(maximum.height,
         Guiyom.Widget.saturating_add(natural.height,
           Guiyom.Widget.saturating_add(back.preferred.height, thickness))))));
  end compact_measurement;

  procedure after_scroll_layout
    (root, focused, boundary : Guiyom.Widget.Widget_Access;
     generation : Guiyom.Widget.Focus.Focus_Generation;
     current : not null access function return Boolean)
  is
    view : constant Menu_View_Access := Menu_View_Access(root);
    token, focus_token : Guiyom.Widget.Lock_Token;
    locked, focus_locked : Boolean := False;
    area_hold, content_hold, back_hold : Guiyom.Widget.Live_Hold;
    type Bar_Hold_Array is array (Positive range 1 .. 2) of Guiyom.Widget.Live_Hold;
    type Bar_Ticket_Array is array (Positive range 1 .. 2) of Guiyom.Widget.Pointer_Context;
    bar_holds : Bar_Hold_Array;
    bar_tickets : Bar_Ticket_Array := [others => Guiyom.Widget.NO_POINTER_CONTEXT];
    area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access := null;
    ticket, back_ticket : Guiyom.Widget.Pointer_Context := Guiyom.Widget.NO_POINTER_CONTEXT;
    reset_event : aliased Guiyom.Events.Event := (kind => Guiyom.Events.Input_Reset, others => <>);
    reveal : Boolean := False;
    accepted : Boolean;
    settled : Boolean := False;
    function reveal_current return Boolean is
    begin
      return current.all and then view.reveal_inflight and then view.reveal_valid;
    end reveal_current;
    procedure unlock is
    begin
      locked := False; Guiyom.Widget.release(token);
    end unlock;
    procedure settle is
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then Ada.Exceptions.Save_Occurrence(failure, error); failed := True; end if;
      end remember;
    begin
      if settled then return; end if;
      settled := True;
      if focus_locked then
        focus_locked := False;
        begin Guiyom.Widget.release(focus_token); exception when e : others => remember(e); end;
      end if;
      if locked then
        locked := False;
        begin Guiyom.Widget.release(token); exception when e : others => remember(e); end;
      end if;
      begin Guiyom.Widget.release_live_hold(content_hold); exception when e : others => remember(e); end;
      begin Guiyom.Widget.release_live_hold(back_hold); exception when e : others => remember(e); end;
      for index in bar_holds'Range loop
        begin Guiyom.Widget.release_live_hold(bar_holds(index)); exception when e : others => remember(e); end;
      end loop;
      begin Guiyom.Widget.release_live_hold(area_hold); exception when e : others => remember(e); end;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end settle;
  begin
    Guiyom.Widget.try_acquire_on_boundary(root.all, boundary, token, locked);
    if not locked then settle; return; end if;
    if view.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       token.target /= boundary or else view.parent /= boundary or else
       view.overflow /= Scroll_Overflow
    then
      settle; return;
    end if;
    require_content_locked(Object(view.all));
    area := view.scroll_area;
    Guiyom.Widget.acquire_live_hold_locked(Guiyom.Widget.Widget_Access(area), token, area_hold);
    if view.pending_content_reset then
      Guiyom.Widget.acquire_live_hold_locked(view.column_hold.widget, token, content_hold);
      ticket := view.column_hold.widget.retired_pointer_context;
      view.pending_content_reset := False;
    end if;
    if view.pending_back_reset then
      Guiyom.Widget.acquire_live_hold_locked(view.back_chrome, token, back_hold);
      back_ticket := view.back_chrome.retired_pointer_context;
      view.pending_back_reset := False;
    end if;
    for index in bar_holds'Range loop
      if view.pending_bar_reset(index) then
        declare bar : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Object(area.all).children.element(index + 1);
        begin
          Guiyom.Widget.acquire_live_hold_locked(bar, token, bar_holds(index));
          bar_tickets(index) := bar.retired_pointer_context;
          view.pending_bar_reset(index) := False;
        end;
      end if;
    end loop;
    unlock;
    declare
      failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure deliver (held : Guiyom.Widget.Widget_Access; expected : Guiyom.Widget.Pointer_Context) is
      begin
        if held /= null then
          Guiyom.Widget.deliver_prepared_input_reset(held.all, reset_event'Access, expected);
        end if;
      exception
        when error : others =>
          if not failed then Ada.Exceptions.Save_Occurrence(failure, error); failed := True; end if;
      end deliver;
    begin
      -- Every exact reset obligation is attempted even if an earlier listener
      -- raises, destroys the menu, or replaces focus. Local holds pin storage,
      -- while the Widget ticket itself qualifies notification authority.
      deliver(content_hold.widget, ticket);
      deliver(back_hold.widget, back_ticket);
      for index in bar_holds'Range loop deliver(bar_holds(index).widget, bar_tickets(index)); end loop;
      if failed then Ada.Exceptions.Reraise_Occurrence(failure); end if;
    end;
    -- Reset listeners may destroy, reparent, hide/reopen, or replace focus.
    -- Re-enter the exact live root before observing any reveal state.
    Guiyom.Widget.try_acquire_on_boundary(root.all, boundary, token, locked);
    if not locked then settle; return; end if;
    if view.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       token.target /= boundary or else view.parent /= boundary or else
       not current.all
    then
      settle; return;
    end if;
    require_content_locked(Object(view.all));
    if view.scroll_area /= area then settle; return; end if;
    if focused /= null then
      Guiyom.Widget.try_acquire_on_boundary(focused.all, token.target, focus_token, focus_locked);
      if focus_locked and then focused.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         focused.is_focused and then focused.is_visible and then focused.parent = view.column_hold.widget
      then
        declare
          row : constant Guiyom.Rect := (focused.x, focused.y, focused.width, focused.height);
          viewport : constant Guiyom.Widget.Widget_Access := view.column_hold.widget.parent;
          extent : constant Guiyom.Size := (viewport.width, viewport.height);
        begin
          reveal := not view.reveal_valid or else view.reveal_generation /= generation or else
            view.reveal_row /= row or else view.reveal_viewport /= extent;
          -- Consume this geometry observation before any observer can reenter.
          -- Offset-only layout changes do not change this content-relative witness.
          view.reveal_valid := True;
          view.reveal_generation := generation;
          view.reveal_row := row;
          view.reveal_viewport := extent;
        end;
      else
        view.reveal_valid := False;
      end if;
    else
      view.reveal_valid := False;
    end if;
    view.reveal_inflight := reveal;
    if focus_locked then focus_locked := False; Guiyom.Widget.release(focus_token); end if;
    unlock;
    if reveal then
      accepted := Guiyom.Widget.Scroll_Area.Prepared.ensure_visible
        (area.all, focused, only_if_focused => True,
         expected_boundary => boundary, current => reveal_current'Access);
      -- Session visual delivery is serialized: only this operation can own the
      -- armed receipt. A later manual commit clears it before its observers,
      -- so rejected old work must not invalidate that newer geometry witness.
      Guiyom.Widget.try_acquire_on_boundary(root.all, boundary, token, locked);
      if not locked then settle; return; end if;
      if view.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
         token.target = boundary and then view.parent = boundary and then
         view.reveal_inflight
      then
        if not accepted then view.reveal_valid := False; end if;
        view.reveal_inflight := False;
      end if;
      unlock;
    end if;
    settle;
  exception
    when failure : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
        procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence(secondary, error);
            cleanup_failed := True;
          end if;
        end remember;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        -- Only this serialized visual operation arms the receipt. Settle it
        -- on failure without changing a newer manual/focus geometry witness.
        begin
          if not locked then
            Guiyom.Widget.try_acquire_on_boundary(root.all, boundary, token, locked);
          end if;
          if locked and then
             view.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
             token.target = boundary and then view.parent = boundary
          then
            view.reveal_inflight := False;
          end if;
        exception when error : others => remember(error); end;
        begin settle; exception when error : others => remember(error); end;
        reraise_scroll_failure(primary, secondary, cleanup_failed);
      end;
  end after_scroll_layout;

  procedure prepare_initial_menu_measurements
    (owner : not null Guiyom.Widget.Widget_Access;
     view : not null Menu_View_Access;
     maximum_client_extent : Guiyom.Size;
     extent_rule : Initial_Extent_Rule;
     size : in out Guiyom.Size)
  is
    package WI renames Guiyom.Widget.Window_Impl;
    package Items renames Guiyom.Widget.Menu_Item_View.Planning;
    package Boxes renames Guiyom.Widget.Layout.Box.Planning;
    overflow : constant Overflow_Policy := view.overflow;
    count : Natural := 0;
    type Row_Parameter_Array is array (Positive range <>) of Items.Parameters;
    type Row_Policy_Array is array (Positive range <>) of Guiyom.Size_Policy;
    type Label_Index_Array is array (Positive range <>) of Natural;
    -- One bounded heap allocation avoids imposing a 4096-row automatic frame
    -- on an embedding caller's stack. These are values/borrowed identities;
    -- every Provider resource remains in the Window's durable candidate slots.
    type Measurement_Plan (length, capacity : Natural) is record
      values : WI.Initial_Measurement_Items(1 .. capacity);
      row_inputs : Boxes.Child_Inputs(1 .. length);
      row_parameters : Row_Parameter_Array(1 .. length);
      row_policies : Row_Policy_Array(1 .. length);
      label_indices : Label_Index_Array(1 .. length) := [others => 0];
    end record;
    type Plan_Access is access Measurement_Plan;
    procedure free_plan is new Ada.Unchecked_Deallocation(Measurement_Plan, Plan_Access);
    plan : Plan_Access := null;
    label_count : Natural := 0;
    back_index : Natural := 0;
    back_parameters : Items.Parameters;
    back_policy : Guiyom.Size_Policy;
    column_parameters : Boxes.Parameters;
    root_policy, column_policy : Guiyom.Size_Policy;
    inset : Guiyom.Extent;
    bar_length : Guiyom.Extent := 0;
    outer_constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0,
         maximum => (if overflow = Scroll_Overflow then Guiyom.unbounded_limit else
           Guiyom.finite_limit(Guiyom.Extent(Guiyom.Coord'Last)))),
       vertical => (minimum => 0,
         maximum => (if overflow = Scroll_Overflow then Guiyom.unbounded_limit else
           Guiyom.finite_limit(Guiyom.Extent(Guiyom.Coord'Last)))));
    column_constraints, row_constraints : Guiyom.Measure_Constraints;
    captured_layout : Interfaces.Unsigned_64;
    captured_theme : Guiyom.Theme.Revision;
    captured_scales : Guiyom.Scale_Set;
    definition : Guiyom.Theme.Definition;
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    uncertain : Boolean := False;

    procedure unlock is
    begin
      locked := False;
      uncertain := True;
      Guiyom.Widget.release(token);
      uncertain := False;
    end unlock;

    function assemble
      (prepared : WI.Initial_Measurement_Items) return Guiyom.Size
    is
      column_result, natural_column_result, root_result : Guiyom.Measure_Result;
      back_result : Guiyom.Measure_Result := (others => (0, 0));
      tallest : Guiyom.Extent := 0;
      row_minimum : Guiyom.Extent := 1;
      row_surplus : Guiyom.Extent := 0;
      numeric_limits : Guiyom.Widget.Layout.Numeric_Admission.Prepared_Limits;
    begin
      for i in plan.row_inputs'Range loop
        if plan.label_indices(i) /= 0 then
          plan.row_inputs(i).measurement := Guiyom.Widget.compose_measure_result
            (Items.measure(plan.row_parameters(i),
               prepared(plan.label_indices(i)).measurement),
             plan.row_policies(i), row_constraints);
        end if;
      end loop;
      natural_column_result := Boxes.measure(column_parameters, plan.row_inputs);
      column_result := Guiyom.Widget.compose_measure_result
        (natural_column_result,
         column_policy, column_constraints);
      root_result := Guiyom.Widget.compose_measure_result
        ((minimum =>
           (Guiyom.Widget.saturating_add(column_result.minimum.width, inset),
            Guiyom.Widget.saturating_add(column_result.minimum.height, inset)),
          preferred =>
           (Guiyom.Widget.saturating_add(column_result.preferred.width, inset),
            Guiyom.Widget.saturating_add(column_result.preferred.height, inset))),
         root_policy, outer_constraints);
      if not natural_measurement_representable(root_result) then
        raise Constraint_Error with "Menu_View: natural content extent is saturated";
      end if;
      if overflow = Scroll_Overflow then
        for i in plan.row_inputs'Range loop
          tallest := Guiyom.Extent'max(tallest, plan.row_inputs(i).measurement.preferred.height);
          if plan.label_indices(i) /= 0 then
            row_minimum := Guiyom.Extent'max(row_minimum,
              Guiyom.Widget.saturating_add(1,
                Guiyom.Widget.saturating_multiply(plan.row_parameters(i).pad_x, 2)));
          end if;
        end loop;
        if view.compact then
          back_result := Guiyom.Widget.compose_measure_result
            (Items.measure(back_parameters, prepared(back_index).measurement),
             back_policy, row_constraints);
          root_result := compact_measurement(root_result.preferred, back_result,
            inset, bar_length, definition, captured_scales, maximum_client_extent);
        else
        root_result := scroll_measurement(root_result.preferred, tallest, row_minimum,
          inset, bar_length, definition, captured_scales, maximum_client_extent, extent_rule);
        end if;
      end if;
      -- Coord'Last is also the saturation boundary: never interpret it as a
      -- proof of complete content. No reduction to the caller's maximum.
      if root_result.minimum.width = Guiyom.Extent(Guiyom.Coord'Last) or else
         root_result.minimum.height = Guiyom.Extent(Guiyom.Coord'Last) or else
         root_result.preferred.width = Guiyom.Extent(Guiyom.Coord'Last) or else
         root_result.preferred.height = Guiyom.Extent(Guiyom.Coord'Last) or else
         root_result.preferred.width > maximum_client_extent.width or else
         root_result.preferred.height > maximum_client_extent.height
      then
        raise Constraint_Error with "Menu_View: complete content exceeds finite budget";
      end if;
      if overflow = Scroll_Overflow then
        numeric_limits := Guiyom.Widget.Layout.Numeric_Admission.prepare
          (captured_scales.display_scale);
        if not numeric_chrome_supported
          (root_result.preferred, inset, bar_length,
           Guiyom.Widget.to_physical_extent
             (definition.metrics.scroll_bar_extent, captured_scales.display_scale),
           numeric_limits)
        then
          raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
            "Measured Menu backend numeric chrome unsupported";
        end if;
        if view.compact and then not numeric_row_supported
          (back_result.preferred, prepared(back_index).measurement.preferred,
           root_result.preferred, root_result.preferred.width, 0, back_parameters.pad_x,
           prepared(back_index).paragraph_extents, Guiyom.Widget.Label.Leading,
           prepared(back_index).numeric_bound, numeric_limits)
        then
          raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
            "Measured Menu Back numeric geometry unsupported";
        end if;
        row_surplus := Guiyom.Extent'Max(column_result.preferred.height, root_result.preferred.height);
        row_surplus := row_surplus - Guiyom.Extent'Min(row_surplus, natural_column_result.preferred.height);
        for i in plan.row_inputs'Range loop
          declare
            index : constant Natural := plan.label_indices(i);
            supported : Boolean;
          begin
            if index = 0 then
              supported := numeric_row_supported
                (plan.row_inputs(i).measurement.preferred, (0, 0), root_result.preferred,
                 column_result.preferred.width, row_surplus, 0, (0, 0),
                 Guiyom.Widget.Label.Leading, 0, numeric_limits);
            else
              supported := numeric_row_supported
                (plan.row_inputs(i).measurement.preferred,
                 prepared(index).measurement.preferred, root_result.preferred,
                 column_result.preferred.width, row_surplus, plan.row_parameters(i).pad_x,
                 prepared(index).paragraph_extents, Guiyom.Widget.Label.Leading,
                 prepared(index).numeric_bound, numeric_limits);
            end if;
            if not supported then
              raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
                "Measured Menu backend numeric geometry unsupported";
            end if;
          end;
        end loop;
      end if;
      return root_result.preferred;
    end assemble;
  begin
    WI.require_initial_composition(WI.from_widget(owner));
    if extent_rule = Exact_Client and then
       (maximum_client_extent.width = 0 or else maximum_client_extent.height = 0 or else
        maximum_client_extent.width = Guiyom.Extent(Guiyom.Coord'Last) or else
        maximum_client_extent.height = Guiyom.Extent(Guiyom.Coord'Last))
    then
      raise Constraint_Error with "Menu_View: positive finite initial client required";
    end if;
    if owner.children.length /= 1 or else
       owner.children.first_element /= Guiyom.Widget.Widget_Access(view) or else
       view.parent /= owner or else view.inner_col = null or else
       view.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       (extent_rule = Exact_Client and then
        (overflow /= Scroll_Overflow or else view.compact or else
         view.maximum_client_extent /= maximum_client_extent))
    then
      raise Program_Error with "Menu_View: exact attached initial root required";
    end if;
    count := Natural(Guiyom.Widget.Object(view.inner_col.all).children.length);
    if count > Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN then
      raise Constraint_Error with "Measured Menu row bound exceeded";
    end if;
    -- Known attached ownership precedes this bounded plan allocation. The
    -- enclosing unpublished Window constructor owns rollback on failure.
    plan := new Measurement_Plan(count, count + 1);
    owner.acquire(token);
    locked := True;
    require_content_locked(Object(view.all));
    captured_layout := owner.layout_input_revision;
    owner.capture_theme_locked(definition, captured_theme);
    owner.capture_scales_locked(captured_scales);
    inset := Guiyom.Widget.saturating_multiply
      (Guiyom.Widget.to_physical_extent(4, view.get_scales.display_scale), 2);
    column_parameters := Boxes.capture_parameters_locked
      (Guiyom.Widget.Layout.Box.Object(view.inner_col.all),
       Guiyom.Widget.Layout.Box.Vertical);
    if overflow = Scroll_Overflow then
      bar_length := Guiyom.Extent'max(
        Guiyom.Widget.on_measure(Guiyom.Widget.Object(view.scroll_area.all).children.element(2).all, outer_constraints).minimum.width,
        Guiyom.Widget.on_measure(Guiyom.Widget.Object(view.scroll_area.all).children.element(3).all, outer_constraints).minimum.height);
    end if;
    root_policy := view.size_policy;
    column_policy := Guiyom.Widget.Object(view.inner_col.all).size_policy;
    column_constraints := Guiyom.Widget.loose_constraints
      (outer_constraints, inset, inset);
    row_constraints := Boxes.child_constraints(column_parameters, column_constraints);
    for i in 1 .. count loop
      declare
        row : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Object(view.inner_col.all).children(i);
      begin
        plan.row_inputs(i) := (measurement => (others => (others => 0)),
                          grow => 0, visible => True);
        plan.row_policies(i) := row.size_policy;
        if row.all'Tag = Separator_View'Tag then
          plan.row_inputs(i).measurement := Guiyom.Widget.compose_measure_result
            (on_measure(Separator_View(row.all), row_constraints),
             row.size_policy, row_constraints);
        elsif row.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag and then
          row.children.length = 1 and then
          row.children.first_element.all'Tag = Guiyom.Widget.Label.Object'Tag
        then
          plan.row_parameters(i) := Items.resolve(row.get_theme, row.get_scales);
          label_count := label_count + 1;
          plan.label_indices(i) := label_count;
          plan.values(label_count) :=
            (kind => WI.Initial_Label, widget => row.children.first_element,
             parent => row, expected_tag => Guiyom.Widget.Label.Object'Tag,
             constraints => Items.child_constraints(plan.row_parameters(i), row_constraints),
             measurement => (others => (others => 0)), others => <>);
        else
          raise Program_Error with "Menu_View: unexpected measured flat topology";
        end if;
      end;
    end loop;
    if view.compact then
      declare
        back : constant Guiyom.Widget.Widget_Access := view.back_chrome;
        label_node : constant Guiyom.Widget.Widget_Access :=
          Items.owned_label_locked(Guiyom.Widget.Menu_Item_View.Object(back.all));
      begin
        back_parameters := Items.resolve(back.get_theme, back.get_scales);
        back_policy := back.size_policy;
        label_count := label_count + 1;
        back_index := label_count;
        plan.values(back_index) :=
          (kind => WI.Initial_Label, widget => label_node,
           parent => back, expected_tag => Guiyom.Widget.Label.Object'Tag,
           constraints => Items.child_constraints(back_parameters, row_constraints),
           measurement => (others => (others => 0)), others => <>);
      end;
    end if;
    unlock;
    WI.prepare_menu_measurements
      (WI.from_widget(owner), Guiyom.Widget.Widget_Access(view),
       Guiyom.Widget.Widget_Access(view.inner_col), captured_layout, captured_theme, captured_scales,
       plan.values(1 .. label_count), assemble'access, size,
       after_layout => (if overflow = Scroll_Overflow then after_scroll_layout'Access else null),
       invalidate_layout => (if overflow = Scroll_Overflow then retire_scroll_layout_locked'Access else null),
       compact => view.compact);
    free_plan(plan);
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if locked then begin unlock; exception when others => null; end; end if;
        if uncertain then
          WI.quarantine_about_construction(WI.from_widget(owner));
        end if;
        free_plan(plan);
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end prepare_initial_menu_measurements;

  function create_measured_window
    (context : not null Guiyom.Session.Context_Access;
     model : not null Guiyom.Menus.Menu_Model_Access;
     maximum_client_extent : Guiyom.Size;
     title : String := "";
     overflow : Overflow_Policy := Reject_Overflow;
     policy : Guiyom.Window_Creation_Policy :=
       (role => Guiyom.Non_Activating_Auxiliary_Window)) return Guiyom.Widget.Window.Handle
  is
    package WI renames Guiyom.Widget.Window_Impl;
    view : Menu_View_Access := null;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root_hold : Guiyom.Widget.Live_Hold;
    attached : Boolean := False;
    ownership_known : Boolean := True;

    procedure compose
      (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size)
    is
      count : constant Natural := Natural(Guiyom.Widget.Object(view.inner_col.all).children.length);
    begin
      -- Keep the public constructor's row admission before root transfer.
      if count > Guiyom.Menus.Snapshots.MAX_DIRECT_CHILDREN then
        raise Constraint_Error with "Measured Menu row bound exceeded";
      end if;
      begin
        owner.add_child(Guiyom.Widget.Widget_Access(view));
        attached := True;
      exception
        when failure : others =>
          declare primary : Ada.Exceptions.Exception_Occurrence; begin
            Ada.Exceptions.Save_Occurrence(primary, failure);
            -- Do not reacquire a boundary whose failed add may have released
            -- ambiguously. Transfer the exact extra retain to its terminal owner.
            ownership_known := False;
            WI.quarantine_initial_child_hold(WI.from_widget(owner), root_hold.widget);
            Ada.Exceptions.Reraise_Occurrence(primary);
          end;
      end;
      -- The attached root is now the Window's responsibility. No external
      -- construction retain may survive into provider work or uncertain unlock.
      begin
        Guiyom.Widget.release_live_hold(root_hold);
      exception when others =>
        if root_hold.widget /= null then
          WI.quarantine_initial_child_hold(WI.from_widget(owner), root_hold.widget);
        else
          WI.quarantine_about_construction(WI.from_widget(owner));
        end if;
        raise;
      end;
      prepare_initial_menu_measurements
        (owner, view, maximum_client_extent, Within_Maximum, size);
    end compose;
  begin
    require_menu_policy (policy);
    if maximum_client_extent.width = 0 or else maximum_client_extent.height = 0 or else
       maximum_client_extent.width = Guiyom.Extent(Guiyom.Coord'Last) or else
       maximum_client_extent.height = Guiyom.Extent(Guiyom.Coord'Last)
    then
      raise Constraint_Error with "Menu_View: positive finite client budget required";
    end if;
    view := create_internal(model, overflow, maximum_client_extent);
    for position in 1 .. Guiyom.Menus.Snapshots.length(view.snapshot) loop
      if not view.compact and then Guiyom.Menus.Snapshots.kind_at(view.snapshot, position) = Guiyom.Menus.Submenu then
        raise Constraint_Error with "Menu_View: measured cascades are unsupported";
      end if;
    end loop;
    view.standalone := True;
    if not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(view)) then
      raise Program_Error with "Measured Menu lost root";
    end if;
    root_hold.widget := Guiyom.Widget.Widget_Access(view);
    begin
      window := Guiyom.Widget.Window.Construction.create_measured
        (context, title, policy, compose'access);
    exception
      when Guiyom.Session.Widget_Bridge.Initial_Fixed_Size_Unsupported =>
        raise Unsupported_Fixed_Size with "Measured Menu fixed-size control unavailable";
      when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
        raise Unsupported_Fixed_Size with "Measured Menu backend numeric geometry unsupported";
    end;
    if not window.set_resizable(False) then
      raise Unsupported_Fixed_Size with "Measured Menu fixed-size control became unavailable";
    end if;
    view := null;
    return window;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence;
        detached : Guiyom.Widget.Widget_Access;
      begin
        Ada.Exceptions.Save_Occurrence(primary, failure);
        if view /= null and then ownership_known and then not attached then
          detached := Guiyom.Widget.Widget_Access(view);
          begin Guiyom.Widget.destroy(detached); exception when others => null; end;
        end if;
        if not window.is_null then
          begin Guiyom.Widget.Window.destroy(window); exception when others => null; end;
        end if;
        if root_hold.widget /= null then
          begin Guiyom.Widget.release_live_hold(root_hold);
          exception when others => null; end;
        end if;
        Ada.Exceptions.Reraise_Occurrence(primary);
      end;
  end create_measured_window;

  function navigate
    (window : in out Guiyom.Widget.Window.Handle;
     command : Navigation_Command) return Boolean
  is
    window_object : Guiyom.Widget.Widget_Access := null;
    view : Menu_View_Access := null;
    root : Guiyom.Widget.Widget_Access := null;
    scope : Guiyom.Widget.Widget_Access := null;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
    row : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    lease_settled : Boolean := False;
    revision : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    position : Natural := 0;
    ordinal : Natural := 0;
    direction : Guiyom.Widget.Focus.Direction;
    result : Boolean := False;

    function move_viewport_page return Boolean is
      area_hold : Guiyom.Widget.Live_Hold;
      area : Guiyom.Widget.Scroll_Area.Scroll_Area_Access := null;
      horizontal, vertical : Guiyom.Coord := 0;
      accepted : Boolean := False;

      procedure committed is
      begin
        if not acknowledge_manual_scroll_locked
          (Guiyom.Widget.Widget_Access(area), True)
        then
          raise Program_Error with "Menu_View: manual commit lost admitted owner";
        end if;
      end committed;

      function current return Boolean is
      begin
        return Guiyom.Widget.Window_Impl.menu_scope_is_current_locked
          (Guiyom.Widget.Window_Impl.from_widget(window_object), lease,
           root, Guiyom.Widget.Widget_Access(view), revision, publication)
          and then view.scroll_area = area and then
          view.children.length = (if view.compact then 2 else 1) and then
          view.children.first_element = Guiyom.Widget.Widget_Access(area) and then
          Guiyom.Widget.Object(area.all).parent = Guiyom.Widget.Widget_Access(view) and then
          Guiyom.Widget.Object(area.all).children.length = 3 and then
          Guiyom.Widget.Object(area.all).children.first_element.children.length = 1 and then
          Guiyom.Widget.Object(area.all).children.first_element.children.first_element = view.column_hold.widget and then
          view.column_hold.widget = Guiyom.Widget.Widget_Access(view.inner_col) and then
          view.column_hold.widget.parent = Guiyom.Widget.Object(area.all).children.first_element and then
          acknowledge_manual_scroll_locked(Guiyom.Widget.Widget_Access(area), False);
      end current;
    begin
      Guiyom.Widget.try_acquire_on_boundary
        (view.all, window_object, token, locked);
      if not locked then return False; end if;
      if not Guiyom.Widget.Window_Impl.menu_scope_is_current_locked
        (Guiyom.Widget.Window_Impl.from_widget(window_object), lease,
         root, Guiyom.Widget.Widget_Access(view), revision, publication)
        or else view.overflow /= Scroll_Overflow
      then
        locked := False;
        Guiyom.Widget.release(token);
        return False;
      end if;
      require_content_locked(Object(view.all));
      area := view.scroll_area;
      Guiyom.Widget.acquire_live_hold_locked
        (Guiyom.Widget.Widget_Access(area), token, area_hold);
      locked := False;
      Guiyom.Widget.release(token);
      case command is
        when Scroll_Page_Up => vertical := -1;
        when Scroll_Page_Down => vertical := 1;
        when Scroll_Page_Left => horizontal := -1;
        when Scroll_Page_Right => horizontal := 1;
        when others => raise Program_Error with "Menu_View: invalid page command";
      end case;
      accepted := Guiyom.Widget.Scroll_Area.Prepared.move_pages
        (area.all, horizontal, vertical, window_object, current'Access,
         committed'Access);
      Guiyom.Widget.release_live_hold(area_hold);
      return accepted;
    exception
      when failure : others =>
        declare
          primary, secondary : Ada.Exceptions.Exception_Occurrence;
          cleanup_failed : Boolean := False;
          procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
          begin
            if not cleanup_failed then
              Ada.Exceptions.Save_Occurrence(secondary, error);
              cleanup_failed := True;
            end if;
          end remember;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          if locked then
            locked := False;
            begin Guiyom.Widget.release(token);
            exception when error : others => remember(error); end;
          end if;
          begin Guiyom.Widget.release_live_hold(area_hold);
          exception when error : others => remember(error); end;
          reraise_scroll_failure(primary, secondary, cleanup_failed);
        end;
    end move_viewport_page;

    procedure settle is
      first_failure : Ada.Exceptions.Exception_Occurrence;
      failed : Boolean := False;
      procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence (first_failure, failure);
          failed := True;
        end if;
      end remember;
      root_hold : constant Guiyom.Widget.Widget_Access := root;
      row_hold : constant Guiyom.Widget.Widget_Access := row;
      view_hold : constant Guiyom.Widget.Widget_Access :=
        Guiyom.Widget.Widget_Access(view);
    begin
      row := null;
      view := null;
      root := null;
      if locked then
        locked := False;
        begin Guiyom.Widget.release (token);
        exception when failure : others => remember (failure); end;
      end if;
      if row_hold /= null then
        begin Guiyom.Widget.release_live (row_hold);
        exception when failure : others => remember (failure); end;
      end if;
      if view_hold /= null then
        begin Guiyom.Widget.release_live (view_hold);
        exception when failure : others => remember (failure); end;
      end if;
      if root_hold /= null then
        begin Guiyom.Widget.release_live (root_hold);
        exception when failure : others => remember (failure); end;
      end if;
      if not lease_settled then
        lease_settled := True;
        begin Guiyom.Session.Widget_Bridge.release_window_call (lease);
        exception when failure : others => remember (failure); end;
      end if;
      if failed then Ada.Exceptions.Reraise_Occurrence (first_failure); end if;
    end settle;
  begin
    if not Guiyom.Widget.Window.Presentation.try_acquire_window
      (window, window_object, lease)
    then
      raise Program_Error with "Menu_View: stale standalone Window";
    end if;
    window_object.acquire (token);
    locked := True;
    if window_object.children.length /= 1 or else
      window_object.children.first_element.all not in Object'Class or else
      not Menu_View_Access(window_object.children.first_element).standalone
    then
      raise Program_Error with "Menu_View: Window is not a standalone menu";
    end if;
    if not Guiyom.Widget.retain_live (window_object.children.first_element) then
      raise Program_Error with "Menu_View: standalone root is closing";
    end if;
    root := window_object.children.first_element;
    locked := False;
    Guiyom.Widget.release (token);
    Guiyom.Widget.Window_Impl.capture_menu_scope
      (Guiyom.Widget.Window_Impl.from_widget (window_object), lease,
       root, scope, revision, publication, allow_cancellation => command = Dismiss);
    if scope /= null then
      if scope.all not in Object'Class then
        release_hold (scope);
        raise Program_Error with "Menu_View: active pane has wrong type";
      end if;
      view := Menu_View_Access(scope);
      scope := null;
    end if;
    if revision = 0 then settle; return False; end if;

    case command is
      when Previous_Item => direction := Guiyom.Widget.Focus.Previous;
      when Next_Item => direction := Guiyom.Widget.Focus.Next;
      when First_Item => direction := Guiyom.Widget.Focus.First;
      when Last_Item => direction := Guiyom.Widget.Focus.Last;
      when Dismiss =>
        result := Guiyom.Widget.Window_Impl.hide_at_revision
          (Guiyom.Widget.Window_Impl.from_widget (window_object), lease, revision,
           root, pane => Guiyom.Widget.Widget_Access(view), publication => publication);
        settle;
        return result;
      when Leave_Submenu =>
        result := Guiyom.Widget.Window_Impl.leave_menu_scope
          (Guiyom.Widget.Window_Impl.from_widget (window_object), lease,
           root, Guiyom.Widget.Widget_Access(view), revision, publication);
        settle;
        return result;
      when Scroll_Page_Up | Scroll_Page_Down | Scroll_Page_Left | Scroll_Page_Right =>
        result := move_viewport_page;
        settle;
        return result;
      when Activate_Current | Enter_Submenu =>
        view.acquire (token);
        locked := True;
        require_content_locked(Object(view.all));
        for child of Guiyom.Widget.Object(view.inner_col.all).children loop
          ordinal := ordinal + 1;
          if child.is_focused and then
            child.all in Guiyom.Widget.Menu_Item_View.Object'Class
          then
            position := Guiyom.Menus.Snapshots.direct_child_position_at
              (view.snapshot, 0, ordinal);
            if (Guiyom.Menus.Snapshots.kind_at (view.snapshot, position) =
                  Guiyom.Menus.Submenu or else
                (Guiyom.Menus.Snapshots.kind_at (view.snapshot, position) =
                   Guiyom.Menus.Action_Item and then
                 Guiyom.Menus.Snapshots.enabled_at (view.snapshot, position))) and then
              Guiyom.Widget.retain_live (child)
            then
              row := child;
            end if;
            exit;
          end if;
        end loop;
        locked := False;
        Guiyom.Widget.release (token);
        if row /= null then
          if Guiyom.Menus.Snapshots.kind_at (view.snapshot, position) =
             Guiyom.Menus.Submenu
          then
            result := focus_submenu_child
              (row, to_address (position), revision, publication,
               window, root, Guiyom.Widget.Widget_Access(view));
          elsif command = Activate_Current then
            result := activate_action_at
              (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row),
               to_address (position), revision, window, root,
               Guiyom.Widget.Widget_Access(view), publication);
          end if;
        end if;
        settle;
        return result;
    end case;
    result := Guiyom.Widget.Window_Impl.advance_focus_at_revision
      (Guiyom.Widget.Window_Impl.from_widget (window_object), lease,
       Guiyom.Widget.Widget_Access(view), direction, revision, root, publication,
       reveal_witness => (if view.overflow = Scroll_Overflow then view.reveal_valid'Access else null));
    if result then
      result := Guiyom.Widget.Window.Presentation.focus_is_within
        (window, Guiyom.Widget.Widget_Access(view));
    end if;
    settle;
    return result;
  exception
    when failure : others =>
      declare primary : Ada.Exceptions.Exception_Occurrence; begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin settle; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end navigate;

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    scale : constant Guiyom.Scale_Set := self.get_scales;
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    inset : constant Guiyom.Extent := ordinary_inset(scale);
    child_result, result : Guiyom.Measure_Result;
    back_result : Guiyom.Measure_Result := (others => (0, 0));
    tallest : Guiyom.Extent := 0;
    row_minimum : Guiyom.Extent := 1;
    bar_length : Guiyom.Extent := 0;
    allocation_measure : Guiyom.Widget.Layout.Box.Planning.Measurement_State;
    column_parameters : Guiyom.Widget.Layout.Box.Planning.Parameters;
    natural_column : Guiyom.Measure_Result;
    client : Guiyom.Size;
    row_surplus : Guiyom.Extent;
    numeric_limits : Guiyom.Widget.Layout.Numeric_Admission.Prepared_Limits;
    row_parameters : Guiyom.Widget.Menu_Item_View.Planning.Parameters;
    label_node : Guiyom.Widget.Widget_Access;
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    require_content_locked(self);
    self.inner_col.measure
      ((if self.overflow = Scroll_Overflow then
         (horizontal => (0, Guiyom.unbounded_limit), vertical => (0, Guiyom.unbounded_limit))
        else Guiyom.Widget.loose_constraints(constraints, inset, inset)));
    -- Measurement may run fallible/provider work. Re-establish current owned
    -- composition before borrowing child observations on the held boundary.
    require_content_locked(self);
    child_result := self.inner_col.get_measure_result;
    if self.compact then
      self.back_chrome.measure
        ((horizontal => (0, Guiyom.unbounded_limit), vertical => (0, Guiyom.unbounded_limit)));
      require_content_locked(self);
      back_result := self.back_chrome.measure_result;
    end if;
    result :=
      (minimum => (Guiyom.Widget.saturating_add(child_result.minimum.width, inset),
                   Guiyom.Widget.saturating_add(child_result.minimum.height, inset)),
       preferred => (Guiyom.Widget.saturating_add(child_result.preferred.width, inset),
                     Guiyom.Widget.saturating_add(child_result.preferred.height, inset)));
    if not natural_measurement_representable(result) then return result; end if;
    if self.overflow = Scroll_Overflow then
      numeric_limits := Guiyom.Widget.Layout.Numeric_Admission.prepare(scale.display_scale);
      row_parameters := Guiyom.Widget.Menu_Item_View.Planning.resolve(definition, scale);
      column_parameters := Guiyom.Widget.Layout.Box.Planning.capture_parameters_locked
        (Guiyom.Widget.Layout.Box.Object(self.inner_col.all), Guiyom.Widget.Layout.Box.Vertical);
      for row of Guiyom.Widget.Object(self.inner_col.all).children loop
        -- Current owned children are qualified under this uninterrupted
        -- boundary before copying scalar observations. Public getters would
        -- acquire/release the same boundary repeatedly for every row.
        if not exact_scroll_row(Scroll_Content(self.inner_col.all), row, label_node) then
          raise Program_Error with "Menu_View: unsupported numeric row topology";
        end if;
        Guiyom.Widget.Layout.Box.Planning.include_measurement
          (allocation_measure, (measurement => row.measure_result, grow => 0,
            visible => Guiyom.Widget.Object(row.all).is_visible));
        if Guiyom.Widget.Object(row.all).is_visible then
          tallest := Guiyom.Extent'max(tallest, row.measure_result.preferred.height);
          if label_node /= null then
            row_minimum := Guiyom.Extent'max(row_minimum,
              Guiyom.Widget.saturating_add(1,
                Guiyom.Widget.saturating_multiply(row_parameters.pad_x, 2)));
          end if;
        end if;
      end loop;
      bar_length := Guiyom.Extent'max(
        Guiyom.Widget.on_measure(Guiyom.Widget.Object(self.scroll_area.all).children.element(2).all, constraints).minimum.width,
        Guiyom.Widget.on_measure(Guiyom.Widget.Object(self.scroll_area.all).children.element(3).all, constraints).minimum.height);
      if self.compact then
        result := compact_measurement(result.preferred, back_result, inset, bar_length,
          definition, scale, self.maximum_client_extent);
      else
      result := scroll_measurement(result.preferred, tallest, row_minimum, inset, bar_length,
        definition, scale, self.maximum_client_extent);
      end if;
      client := (Guiyom.Extent'Max(result.preferred.width, Guiyom.Widget.to_extent(self.width)),
                 Guiyom.Extent'Max(result.preferred.height, Guiyom.Widget.to_extent(self.height)));
      if self.cached_lock_target /= null and then
         self.cached_lock_target.all in Guiyom.Widget.Root_Endpoint'Class
      then
        client.width := Guiyom.Extent'Max(client.width,
          Guiyom.Widget.to_extent(self.cached_lock_target.width));
        client.height := Guiyom.Extent'Max(client.height,
          Guiyom.Widget.to_extent(self.cached_lock_target.height));
      end if;
      if not numeric_chrome_supported
        (client, inset, bar_length,
         Guiyom.Widget.to_physical_extent
           (definition.metrics.scroll_bar_extent, scale.display_scale),
         numeric_limits)
      then
        raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
          "Menu backend numeric chrome unsupported";
      end if;
      if self.compact then
        declare
          label_node : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Menu_Item_View.Planning.owned_label_locked
              (Guiyom.Widget.Menu_Item_View.Object(self.back_chrome.all));
          bound : Guiyom.Coord;
          paragraph : Guiyom.Text_Layout.Extents;
          alignment : Guiyom.Widget.Label.Horizontal_Alignment;
        begin
          Guiyom.Widget.Label.Presentation.query_numeric_bound_locked
            (Guiyom.Widget.Label.Object(label_node.all), bound, paragraph, alignment);
          if not numeric_row_supported
            (back_result.preferred, label_node.measure_result.preferred, client,
             client.width, 0, row_parameters.pad_x, paragraph, alignment, bound, numeric_limits)
          then
            raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
              "Menu Back numeric geometry unsupported";
          end if;
        end;
      end if;
      natural_column := Guiyom.Widget.Layout.Box.Planning.finish_measurement
        (allocation_measure, column_parameters);
      row_surplus := Guiyom.Extent'Max(child_result.preferred.height, client.height);
      row_surplus := row_surplus - Guiyom.Extent'Min(row_surplus, natural_column.preferred.height);
      -- Box assigns at most all positive surplus to one row, regardless of
      -- grow weights; compression cannot exceed its preferred height. This
      -- includes a caller-changed Column policy without bounding list span.
      for row of Guiyom.Widget.Object(self.inner_col.all).children loop
        if not exact_scroll_row(Scroll_Content(self.inner_col.all), row, label_node) then
          raise Program_Error with "Menu_View: unsupported numeric row topology";
        end if;
        if Guiyom.Widget.Object(row.all).is_visible then
          declare
            bound : Guiyom.Coord := 0;
            paragraph : Guiyom.Text_Layout.Extents := (0, 0);
            label_size : Guiyom.Size := (0, 0);
            alignment : Guiyom.Widget.Label.Horizontal_Alignment := Guiyom.Widget.Label.Leading;
          begin
            if label_node /= null then
              if Guiyom.Widget.Object(label_node.all).is_visible then
                Guiyom.Widget.Label.Presentation.query_numeric_bound_locked
                  (Guiyom.Widget.Label.Object(label_node.all), bound, paragraph, alignment);
                label_size := label_node.measure_result.preferred;
              end if;
            end if;
            if not numeric_row_supported
              (row.measure_result.preferred, label_size, client,
               child_result.preferred.width, row_surplus, row_parameters.pad_x, paragraph,
               alignment, bound, numeric_limits)
            then
              -- The existing strict Window owner consumes this explicit
              -- outcome before arrange/readiness. No invented metrics escape.
              raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
                "Menu backend numeric geometry unsupported";
            end if;
          end;
        end if;
      end loop;
      return result;
    end if;
    return result;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    scale : constant Guiyom.Scale_Set := self.get_scales;
    pad   : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent (4, scale.display_scale);
    inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (pad, 2);
    allocated_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
    inner_x : constant Guiyom.Extent :=
      Guiyom.Extent'min (pad, allocated_width);
    inner_y : constant Guiyom.Extent :=
      Guiyom.Extent'min (pad, allocated_height);
    inner_width : constant Guiyom.Extent := allocated_width -
      Guiyom.Extent'min (inset, allocated_width);
    inner_height : constant Guiyom.Extent := allocated_height -
      Guiyom.Extent'min (inset, allocated_height);
    back_height : Guiyom.Extent := 0;
    before : Guiyom.Rect;
    boundary : constant Guiyom.Widget.Widget_Access :=
      (if self.is_lock_boundary or else self.cached_lock_target = null then
         Guiyom.Widget.Widget_Access'(self'Unchecked_Access) else self.cached_lock_target);
    procedure retire_moved_content is
      ignored : Guiyom.Widget.Pointer_Context;
      current : constant Guiyom.Rect := self.inner_col.get_geometry;
    begin
      if current /= before or else self.pointer_layout_revision /= boundary.layout_input_revision then
        Guiyom.Widget.prepare_input_reset_locked(self.inner_col.all, Guiyom.Widget.Pointer_Input, ignored);
        self.pending_content_reset := True;
      end if;
      self.pointer_layout_revision := boundary.layout_input_revision;
      retire_changed_bars_locked(self, publish => True);
    end retire_moved_content;
  begin
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    require_content_locked(self);
    if self.overflow = Scroll_Overflow then
      before := self.inner_col.get_geometry;
      begin
        if self.compact then
          back_height := self.back_chrome.measure_result.preferred.height;
          if back_height >= inner_height then
            raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
              "Menu Back leaves no compact viewport";
          end if;
          self.back_chrome.arrange
            ((Guiyom.Coord(inner_x), Guiyom.Coord(inner_y), inner_width, back_height));
        end if;
        self.scroll_area.measure
          ((horizontal => (0, Guiyom.finite_limit(inner_width)),
            vertical => (0, Guiyom.finite_limit(inner_height - back_height))));
        self.scroll_area.arrange
          ((Guiyom.Coord(inner_x), Guiyom.Coord(inner_y + back_height),
            inner_width, inner_height - back_height));
      exception
        when failure : others =>
          declare primary : Ada.Exceptions.Exception_Occurrence; begin
            Ada.Exceptions.Save_Occurrence(primary, failure);
            -- Partial descendant arrangement is not an atomic tree rollback.
            -- Retire changed hit authority under the still-held logical boundary.
            begin retire_moved_content; exception when others => null; end;
            Ada.Exceptions.Reraise_Occurrence(primary);
          end;
      end;
      retire_moved_content;
      return;
    end if;
    self.inner_col.arrange(ordinary_column_rectangle(scale, allocated_rect));
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    definition : constant Guiyom.Theme.Definition := self.get_theme;
    metrics    : constant Guiyom.Theme.Metrics := definition.metrics;
    palette    : constant Guiyom.Theme.Palette := definition.palette;
    scale      : constant Guiyom.Scale_Set := self.get_scales;
    width      : constant Guiyom.Extent := Guiyom.Widget.to_extent (self.width);
    height     : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (self.height);
    requested_radius : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (metrics.control_corner_radius, scale.display_scale);
    radius_limit : constant Guiyom.Extent :=
      Guiyom.Extent'min (width, height) / 2;
    radius : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_radius, radius_limit);
    border_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (Guiyom.Widget.resolve_border_width
           (self.border_policy,
            Guiyom.Extent'min (metrics.control_border_width, 1)),
         scale.display_scale);
  begin
    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if not self.is_visible then return; end if;
    if self.prepared_measurement_only_valid then
      raise Program_Error with "Guiyom.Menu_View: intrinsic presentation cannot be drawn";
    end if;
    if self.prepared_cache_valid and then
      (not self.prepared_participates or else
       Guiyom.Widget.Object(self).layout_input_revision /= self.prepared_input_revision)
    then
      raise Program_Error with "Guiyom.Menu_View: stale or inactive prepared presentation";
    end if;

    batch.commands.append (Guiyom.Render_Commands.Command'(
       action          => Guiyom.Render_Commands.Inset_Round_Rect,
       rrx             => 0,
       rry             => 0,
       rrw             => Guiyom.Coord(width),
       rrh             => Guiyom.Coord(height),
       rr_radius       => Guiyom.Coord(radius),
       rr_fill_color   => palette.Background,
       rr_border_color => Guiyom.Widget.resolve_border_color
         (self.border_policy, palette.Border),
       rr_border_width => Guiyom.Coord
         (Guiyom.Widget.border_paint_width
            (self.border_policy, border_width))));

    self.draw_visible_children (batch);
  end on_draw;

  overriding procedure on_destroying (self : in out Object)
  is
    anchor : Guiyom.Widget.Widget_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      anchor := self.popup_anchor;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if anchor /= null and then Guiyom.Widget.retain_live (anchor) then
      begin
        set_anchor_open (anchor, False);
      exception
        when others =>
          Guiyom.Widget.release_live (anchor);
          raise;
      end;
      Guiyom.Widget.release_live (anchor);
    end if;
  end on_destroying;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    anchor : Guiyom.Widget.Widget_Access := null;
    column : Guiyom.Widget.Widget_Access := null;
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failure_seen  : Boolean := False;
    token : Guiyom.Widget.Lock_Token;

    procedure remember_failure
      (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failure_seen then
        Ada.Exceptions.save_occurrence (first_failure, error);
        failure_seen := True;
      end if;
    end remember_failure;
  begin
    self.acquire (token);
    begin
      anchor := self.popup_anchor;
      self.popup_anchor := null;
      self.popup_position := 0;
      column := self.column_hold.widget;
      self.column_hold.widget := null;
      self.inner_col := null;
      self.scroll_area := null;
      self.pending_content_reset := False;
      self.pending_bar_reset := [others => False];
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if anchor /= null then
      begin
        Guiyom.Widget.release_live (anchor);
      exception
        when error : others =>
          remember_failure (error);
      end;
    end if;

    begin
      release_hold(column);
    exception when error : others => remember_failure(error); end;

    begin
      Guiyom.Menus.Snapshots.clear (self.snapshot);
    exception
      when error : others =>
        remember_failure (error);
    end;

    if failure_seen then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end on_finalize_owned_resources;

  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access; index : Positive)
  is
    pragma Unreferenced(index);
  begin
    if child = self.back_chrome then
      self.back_chrome := null;
      self.pending_back_reset := False;
    end if;
    if child = Guiyom.Widget.Widget_Access(self.scroll_area) then self.scroll_area := null; end if;
    if child = Guiyom.Widget.Widget_Access(self.inner_col) then self.inner_col := null; end if;
    self.reveal_valid := False;
    self.pending_content_reset := False;
    self.pending_bar_reset := [others => False];
  end on_child_detached_locked;

end Guiyom.Widget.Menu_View;
