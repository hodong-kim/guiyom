-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Menu_Item_View;
with Ada.Exceptions;
with Ada.Tags;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Form;
with Guiyom.Widget.Menu_Bar;
with Guiyom.Widget.Menu_View;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Tab_View;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.List_View;
with Guiyom.Widget.List_View.Prepared;
with Guiyom.Widget.Split_Pane;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Layout.Box.Prepared is
  package Lists renames Guiyom.Widget.List_View.Prepared;
  package Labels renames Guiyom.Widget.Label.Prepared;
  package Grids renames Guiyom.Widget.Layout.Grid.Prepared;
  package Stacks renames Guiyom.Widget.Layout.Stack.Prepared;
  package Splits renames Guiyom.Widget.Split_Pane.Prepared;
  package Hyperlinks renames Guiyom.Widget.Hyperlink.Prepared;
  package Image_Buttons renames Guiyom.Widget.Image_Button.Prepared;
  package Images renames Guiyom.Widget.Image.Prepared;
  package Flows renames Guiyom.Widget.Layout.Flow.Prepared;
  package Scroll_Bars renames Guiyom.Widget.Scroll_Bar.Prepared;
  package Progress_Bars renames Guiyom.Widget.Progress_Bar.Prepared;
  package Switches renames Guiyom.Widget.Switch.Prepared;
  package Buttons renames Guiyom.Widget.Button.Prepared;
  package Drag_Surfaces renames Guiyom.Widget.Drag_Surface.Prepared;
  package Frames renames Guiyom.Widget.Frame.Prepared;
  package Expanders renames Guiyom.Widget.Expander.Prepared;
  package Tabs renames Guiyom.Widget.Tab_View.Prepared;
  use type Tabs.Candidate_Access;
  package Check_Boxes renames Guiyom.Widget.Check_Box.Prepared;
  package Radio_Buttons renames Guiyom.Widget.Radio_Button.Prepared;
  package Combos renames Guiyom.Widget.Combo_Box.Prepared;
  package Fields renames Guiyom.Widget.Text_Field.Prepared;
  package Editors renames Guiyom.Widget.Text_Editor.Prepared;
  use type Editors.Candidate_Access;
  use type Fields.Candidate_Access;
  use type Hyperlinks.Candidate_Access;
  use type Image_Buttons.Candidate_Access;
  use type Images.Candidate_Access;
  use type Flows.Candidate_Access;
  use type Scroll_Bars.Candidate_Access;
  use type Progress_Bars.Candidate_Access;
  use type Switches.Candidate_Access;
  use type Buttons.Candidate_Access;
  use type Drag_Surfaces.Candidate_Access;
  use type Frames.Candidate_Access;
  use type Expanders.Candidate_Access;
  use type Check_Boxes.Candidate_Access;
  use type Radio_Buttons.Candidate_Access;
  use type Combos.Candidate_Access;
  use type Labels.Candidate_Access;
  use type Grids.Candidate_Access;
  use type Stacks.Candidate_Access;
  package Menu_Items renames Guiyom.Widget.Menu_Item_View.Prepared;
  package Menu_Views renames Guiyom.Widget.Menu_View.Prepared;
  use type Menu_Items.Candidate_Access;
  use type Menu_Views.Candidate_Access;
  use type Splits.Candidate_Access;
  use type Ada.Tags.Tag;
  use type Ada.Containers.Count_Type;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;

  function child_count_supported_locked
    (self : not null Box_Access) return Boolean is
  begin
    return self.children.length <=
      Ada.Containers.Count_Type(MAX_PREPARED_CHILDREN);
  end child_count_supported_locked;

  function exact_menu_column
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access)
    return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self).all'Tag =
      Guiyom.Widget.Layout.Column.Object'Tag and then
      owner.all'Tag = Guiyom.Widget.Menu_View.Object'Tag and then
      self.parent = owner and then owner.children.length = 1 and then
      owner.children(1) = Guiyom.Widget.Widget_Access(self) and then
      Natural(self.children.length) <= MAX_PREPARED_CHILDREN;
  end exact_menu_column;

  procedure begin_menu_column_publication_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access) is
  begin
    if not exact_menu_column(self, owner) then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Menu Column owner";
    end if;
    self.menu_column_publication_valid := False;
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
  end begin_menu_column_publication_locked;

  procedure claim_menu_column_publication_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access) is
  begin
    if not exact_menu_column(self, owner) or else
      self.prepared_cache_valid or else self.prepared_measurement_only_valid
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Menu Column claim";
    end if;
    self.menu_column_publication_valid := False;
    -- Reuse existing scalar stamps, not a second registry or ownership array.
    -- The enclosing Menu currentness proof and unique publisher rule dominate.
    self.prepared_input_revision := self.layout_input_revision;
    self.prepared_child_count := Natural(self.children.length);
    for i in 1 .. self.prepared_child_count loop
      self.prepared_child_revisions(i) := self.children(i).layout_input_revision;
    end loop;
    self.menu_column_publication_valid := True;
  end claim_menu_column_publication_locked;

  function menu_column_publication_current_locked
    (self : not null Box_Access; owner : not null Guiyom.Widget.Widget_Access)
    return Boolean is
  begin
    return exact_menu_column(self, owner) and then
      self.menu_column_publication_valid and then
      not self.prepared_cache_valid and then not self.prepared_measurement_only_valid
      and then self.layout_input_revision /= Interfaces.Unsigned_64'Last
      and then self.prepared_input_revision = self.layout_input_revision
      and then self.prepared_child_count = Natural(self.children.length);
  end menu_column_publication_current_locked;

  function menu_column_row_current_locked
    (self : not null Box_Access; index : Positive;
     row : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return self.menu_column_publication_valid and then
      index <= self.prepared_child_count and then index <= Natural(self.children.length)
      and then self.children(index) = row and then
      row.layout_input_revision /= Interfaces.Unsigned_64'Last and then
      row.layout_input_revision = self.prepared_child_revisions(index);
  end menu_column_row_current_locked;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function menu_preview_row_shape_locked (row : not null Box_Access)
    return Boolean
  is
    pane, column : Guiyom.Widget.Widget_Access;
  begin
    if row.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
      Natural(row.children.length) /= 1 then return False; end if;
    pane := row.children(1);
    if pane = null or else pane.parent /= Guiyom.Widget.Widget_Access(row) or else
      pane.all'Tag /= Guiyom.Widget.Menu_View.Object'Tag or else
      not Menu_Views.topology_supported_locked
        (Guiyom.Widget.Menu_View.Menu_View_Access(pane))
    then return False; end if;
    column := pane.children(1);
    return Natural(column.children.length) = 3 and then
      column.children(1).all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag and then
      column.children(2).all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag and then
      column.children(3).all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag;
  end menu_preview_row_shape_locked;

  function menu_page_shape_locked (self : not null Box_Access) return Boolean is
  begin
    if self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      self.parent = null or else
      self.parent.all'Tag /= Guiyom.Widget.Scroll_Viewport.Object'Tag or else
      Natural(self.parent.children.length) /= 1 or else
      self.parent.children(1) /= Guiyom.Widget.Widget_Access(self) or else
      Natural(self.children.length) /= 10 then return False; end if;
    for i in 1 .. 10 loop
      declare child : constant Guiyom.Widget.Widget_Access := self.children(i); begin
        if child = null or else child.parent /= Guiyom.Widget.Widget_Access(self)
        then return False; end if;
        case i is
          when 1 | 2 | 3 | 8 | 10 =>
            if child.all'Tag /= Guiyom.Widget.Label.Object'Tag or else
              not child.children.is_empty then return False; end if;
          when 4 =>
            if child.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
              not menu_preview_row_shape_locked(Box_Access(child))
            then return False; end if;
          when 5 =>
            if child.all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag or else
              not Menu_Items.topology_supported_locked
                (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(child))
            then return False; end if;
          when 6 | 7 =>
            if child.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
              not Buttons.topology_supported_locked(Guiyom.Widget.Button.Button_Access(child))
            then return False; end if;
          when 9 =>
            if child.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
              Natural(child.children.length) /= 3 then return False; end if;
            for button of child.children loop
              if button = null or else button.parent /= child or else
                button.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
                not Buttons.topology_supported_locked(Guiyom.Widget.Button.Button_Access(button))
              then return False; end if;
            end loop;
        end case;
      end;
    end loop;
    return True;
  end menu_page_shape_locked;

  function menu_scope_supported_locked (self : not null Box_Access) return Boolean is
  begin
    if self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag then
      return menu_page_shape_locked(self);
    end if;
    return self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
      self.parent /= null and then
      self.parent.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      menu_page_shape_locked(Box_Access(self.parent)) and then
      self.parent.children(4) = Guiyom.Widget.Widget_Access(self);
  end menu_scope_supported_locked;

  -- Mode capability only, not whole-tree admission. The caller has already
  -- proved this child's exact original-root authority before reading its tag.
  -- Existing Window/Stack predicates retain their complete logical grammar.
  function text_editor_content_shape_locked
    (self : not null Box_Access) return Boolean is
  begin
    return self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      self.children.length = 1 and then self.children(1) /= null and then
      self.children(1).parent = Guiyom.Widget.Widget_Access(self) and then
      self.children(1).all'Tag = Guiyom.Widget.Text_Editor.Object'Tag and then
      Editors.topology_supported_locked
        (Guiyom.Widget.Text_Editor.Text_Editor_Access(self.children(1)));
  end text_editor_content_shape_locked;

  -- Requested permission is checked before participation shortcuts. It grants
  -- only this exact owned island, never an external owner or nesting reset.
  function editor_scope_supported_locked
    (self : not null Box_Access; child : not null Guiyom.Widget.Widget_Access;
     allow_editor_frame, allow_text_editor : Boolean) return Boolean is
  begin
    if child.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
      return allow_text_editor and then text_editor_content_shape_locked(self);
    elsif child.all'Tag = Guiyom.Widget.Frame.Object'Tag and then
      child.children.length = 1 and then child.children(1) /= null and then
      child.children(1).all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      child.children(1).children.length = 1 and then
      child.children(1).children(1) /= null and then
      child.children(1).children(1).all'Tag = Guiyom.Widget.Text_Editor.Object'Tag
    then
      return allow_editor_frame and then
        text_editor_content_shape_locked(Box_Access(child.children(1)));
    end if;
    return True;
  end editor_scope_supported_locked;

  function list_frame_row_shape_locked (self : not null Box_Access)
    return Boolean is
  begin
    return self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
      self.is_visible and then self.parent /= null and then
      self.parent.all'Tag = Guiyom.Widget.Frame.Object'Tag and then
      self.parent.is_visible and then self.parent.children.length = 1 and then
      self.parent.children(1) = Guiyom.Widget.Widget_Access(self) and then
      self.children.length = 2 and then
      self.children(1) /= null and then self.children(2) /= null and then
      self.children(1).all'Tag = Guiyom.Widget.List_View.Object'Tag and then
      self.children(2).all'Tag = Guiyom.Widget.Scroll_Bar.Object'Tag and then
      self.children(2).is_visible and then
      Lists.topology_supported_locked
        (Guiyom.Widget.List_View.List_View_Access(self.children(1))) and then
      Scroll_Bars.topology_supported_locked
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(self.children(2)));
  end list_frame_row_shape_locked;

  -- Scope is checked before participation, including inactive Frame slots.
  -- Window separately proves the exact vertical Bar lease on this List.
  function list_scope_supported_locked
    (self : not null Box_Access; child : not null Guiyom.Widget.Widget_Access;
     allowed : Boolean) return Boolean is
  begin
    if child.all'Tag = Guiyom.Widget.List_View.Object'Tag then
      return allowed and then list_frame_row_shape_locked(self);
    elsif child.all'Tag = Guiyom.Widget.Frame.Object'Tag and then
      child.children.length = 1 and then child.children(1) /= null and then
      (child.children(1).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
       child.children(1).all'Tag = Guiyom.Widget.Layout.Column.Object'Tag)
    then
      if child.children(1).children.length >
        Ada.Containers.Count_Type(MAX_PREPARED_CHILDREN)
      then return False; end if;
      for leaf of child.children(1).children loop
        if leaf /= null and then leaf.all'Tag = Guiyom.Widget.List_View.Object'Tag then
          return allowed and then
            list_frame_row_shape_locked(Box_Access(child.children(1)));
        end if;
      end loop;
    end if;
    return True;
  end list_scope_supported_locked;

  function intrinsic_child_kind_supported_locked
    (child : not null Guiyom.Widget.Widget_Access;
     allow_nested_box, allow_external_scroll : Boolean;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False) return Boolean is
  begin
    return (allow_text_editor and then child.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag) or else
      child.all'Tag = Guiyom.Widget.Label.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Button.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Hyperlink.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Text_Field.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Progress_Bar.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Scroll_Bar.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Combo_Box.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Check_Box.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Radio_Button.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Switch.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Image.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Image_Button.Object'Tag or else
      child.all'Tag = Guiyom.Widget.Frame.Object'Tag or else
      (allow_menu_page and then
       (child.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag or else
        child.all'Tag = Guiyom.Widget.Menu_View.Object'Tag)) or else
      (allow_direct_tab and then
       child.all'Tag = Guiyom.Widget.Tab_View.Object'Tag) or else
      (allow_direct_expander and then
       child.all'Tag = Guiyom.Widget.Expander.Object'Tag) or else
      (allow_external_form and then
       child.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag) or else
      (allow_direct_stack and then
       child.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag) or else
      (allow_direct_grid and then
       child.all'Tag = Guiyom.Widget.Layout.Grid.Object'Tag) or else
      (allow_direct_split and then
       child.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag) or else
      (allow_flow and then allow_nested_box and then
       child.all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag) or else
      (allow_nested_box and then
       (child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
        child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag)) or else
      -- A separate existing visible external View exception requires its
      -- exact paired-row/owner proof at the call sites.
      (allow_external_scroll and then
       ((child.is_visible and then
         child.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag) or else
        child.all'Tag = Guiyom.Widget.List_View.Object'Tag));
  end intrinsic_child_kind_supported_locked;

  -- Shared exact bounded shape check; the enclosing Window owns LCBS.
  function menu_main_area_shape_locked
    (self : not null Box_Access) return Boolean
  is
  begin
    if not self.is_visible or else
      self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      Natural(self.children.length) /= 2 or else
      self.children(1) = null or else self.children(2) = null or else
      self.children(1).all'Tag /= Guiyom.Widget.Menu_Bar.Object'Tag or else
      self.children(2).all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag
    then
      return False;
    end if;
    declare
      main : constant Guiyom.Widget.Widget_Access := self.children(2);
    begin
      if not main.is_visible or else
        Natural(main.children.length) /= 2 or else
        main.children(1) = null or else main.children(2) = null or else
        main.children(1).all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag
        or else main.children(2).all'Tag /=
          Guiyom.Widget.Layout.Stack.Object'Tag
      then
        return False;
      end if;
      declare
        shell : constant Guiyom.Widget.Widget_Access := main.children(1);
      begin
        return shell.is_visible and then main.children(2).is_visible
          and then Natural(shell.children.length) = 2
          and then shell.children(1) /= null
          and then shell.children(2) /= null;
      end;
    end;
  end menu_main_area_shape_locked;

  function menu_sidebar_scroll_shape_locked
    (self : not null Box_Access) return Boolean
  is
  begin
    if not menu_main_area_shape_locked(self) then return False; end if;
    declare
      shell : constant Guiyom.Widget.Widget_Access :=
        self.children(2).children(1);
    begin
      return shell.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
        shell.children(1).all'Tag =
          Guiyom.Widget.Scroll_Viewport.Object'Tag and then
        shell.children(2).all'Tag =
          Guiyom.Widget.Scroll_Bar.Object'Tag and then
        shell.children(1).is_visible and then
        shell.children(2).is_visible;
    end;
  end menu_sidebar_scroll_shape_locked;

  function progress_scroll_page_shape_locked
    (self : not null Box_Access; allow_hidden : Boolean := False)
    return Boolean
  is
    page : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(self);
    function row_shape
      (position : Positive; first_tag, second_tag : Ada.Tags.Tag)
      return Boolean
    is
      row : constant Guiyom.Widget.Widget_Access := page.children(position);
    begin
      return row.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
        Natural(row.children.length) = 2 and then
        row.children(1) /= null and then row.children(2) /= null and then
        row.children(1).is_visible and then row.children(2).is_visible and then
        row.children(1).all'Tag = first_tag and then
        row.children(2).all'Tag = second_tag;
    end row_shape;
  begin
    if self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      (not allow_hidden and then not self.is_visible) or else
      Natural(self.children.length) /= 8
    then return False; end if;
    for child of self.children loop
      if child = null or else not child.is_visible then return False; end if;
    end loop;
    return self.children(1).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      self.children(2).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      self.children(3).all'Tag = Guiyom.Widget.Progress_Bar.Object'Tag and then
      row_shape(4, Guiyom.Widget.Button.Object'Tag,
                   Guiyom.Widget.Button.Object'Tag) and then
      self.children(5).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      row_shape(6, Guiyom.Widget.Scroll_Bar.Object'Tag,
                   Guiyom.Widget.Button.Object'Tag) and then
      self.children(7).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      row_shape(8, Guiyom.Widget.Scroll_Viewport.Object'Tag,
                   Guiyom.Widget.Scroll_Bar.Object'Tag);
  end progress_scroll_page_shape_locked;

  function direct_stack_scroll_shape_locked
    (self : not null Box_Access) return Boolean is
  begin
    return self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      self.is_visible and then Natural(self.children.length) = 1 and then
      self.children(1) /= null and then self.children(1).is_visible and then
      self.children(1).all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag;
  end direct_stack_scroll_shape_locked;

  function captured_guarded_shape (item : Candidate) return Boolean is
    list_frame_seen : Boolean := False;
  begin
    if item.count = 1 and then item.children(1).stack_candidate /= null and then
      direct_stack_scroll_shape_locked(item.widget)
    then return True; end if;
    if item.widget.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag then
      for slot of item.children loop
        if slot.frame_box_candidate /= null and then
          has_external_scroll(slot.frame_box_candidate.all)
        then
          if slot.frame_candidate = null or else
            not list_frame_row_shape_locked(slot.frame_box_candidate.widget)
          then return False; end if;
          list_frame_seen := True;
        end if;
      end loop;
      if list_frame_seen then return True; end if;
    end if;
      return item.count in 2 | 8 | 11 and then
          ((item.widget.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
            and then item.children(1).external_scroll and then
            item.children(2).scroll_bar_candidate /= null)
           or else
           (item.widget.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
            and then item.children(1).box_candidate /= null and then
            item.children(2).stack_candidate /= null and then
            has_external_scroll(item.children(1).box_candidate.all))
           or else
           (item.widget.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
            and then item.count = 8 and then
            progress_scroll_page_shape_locked(item.widget, allow_hidden => item.measurement_only) and then
            item.children(8).box_candidate /= null and then
            has_external_scroll(item.children(8).box_candidate.all))
           or else
           (item.widget.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
            and then item.count = 11 and then
            item.children(11).box_candidate /= null and then
            has_external_scroll(item.children(11).box_candidate.all))
           or else
           (item.widget.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
            and then item.children(1).external_menu and then
            item.children(2).box_candidate /= null and then
            has_external_scroll(item.children(2).box_candidate.all)));
  end captured_guarded_shape;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     orientation : Orientation_Kind;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_menu_sidebar_scroll : Boolean := False;
     allow_progress_scroll : Boolean := False;
     allow_stack_scroll : Boolean := False)
  is
  begin
    if allow_stack_scroll and then
      (allow_menu_sidebar_scroll or else allow_progress_scroll or else
       not direct_stack_scroll_shape_locked(self))
    then
      raise Program_Error with "Guiyom.Box.Prepared: unsupported direct Stack root";
    end if;
    if allow_progress_scroll and then
      (allow_menu_sidebar_scroll or else
       not progress_scroll_page_shape_locked(self))
    then
      raise Program_Error with "Guiyom.Box.Prepared: unsupported Progress page";
    end if;
    if allow_menu_sidebar_scroll and then
      not menu_sidebar_scroll_shape_locked(self)
    then
      raise Program_Error with
        "Guiyom.Box.Prepared: unsupported main-area Scroll topology";
    end if;
    capture_locked
      (item, self, boundary, boundary, orientation, allocation, constraints,
       ancestor_visible => True, allow_direct_grid => True,
       allow_frame_box => True, allow_external_form => True,
       allow_direct_stack => True, allow_direct_split => True,
       allow_external_menu => True,
       allow_external_scroll =>
         allow_menu_sidebar_scroll or else allow_progress_scroll or else
         allow_stack_scroll);
    item.staged := False;
  end capture_locked;

  function flat_labels_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    if column.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      not column.is_visible or else Natural(column.children.length) /= 30
    then return False; end if;
    for child of column.children loop
      if child = null or else child.all'Tag /= Guiyom.Widget.Label.Object'Tag
        or else not child.is_visible or else not child.children.is_empty
      then return False; end if;
    end loop;
    return True;
  end flat_labels_shape_locked;

  procedure capture_scroll_content_locked
    (item : in out Candidate;
     self : not null Box_Access;
     viewport, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_direct_expander : Boolean := False;
     measurement_only : Boolean := False;
     allow_generic_content : Boolean := False;
     allow_external_form : Boolean := False)
  is
  begin
    if allow_generic_content then
      if item.widget /= null or else item.captured or else item.settlement_started then
        raise Program_Error with "Guiyom.Box.Prepared: nonempty generic Scroll candidate";
      end if;
      if not self.is_visible or else
        not stack_page_topology_supported_locked(self, allow_flow => True, allow_direct_split => True, allow_menu_page => menu_page_shape_locked(self), allow_direct_grid => True, allow_direct_stack => True, allow_external_form => allow_external_form, allow_direct_expander => allow_direct_expander, complete_root_qualified => True)
      then
        raise Program_Error with "Guiyom.Box.Prepared: generic Scroll content shape";
      end if;
      item.intrinsic_field_values_allowed := measurement_only;
      capture_locked
        (item, self, viewport, boundary, Vertical, allocation, constraints,
         ancestor_visible => True, allow_nested_box => True, allow_flow => True, allow_direct_split => True, allow_menu_page => menu_page_shape_locked(self), allow_direct_grid => True, allow_direct_stack => True,
         allow_frame_box => True, allow_external_form => allow_external_form,
         allow_direct_expander => allow_direct_expander,
         complete_root_qualified => True,
         measure_hidden_stack_page => measurement_only);
      item.staged := False;
      item.defer_allocation := True;
      return;
    end if;
    if measurement_only and then
      not flat_labels_shape_locked(Guiyom.Widget.Widget_Access(self))
    then
      raise Program_Error with "Guiyom.Box.Prepared: hidden Scroll content shape";
    end if;
    capture_locked
      (item, self, viewport, boundary, Vertical, allocation, constraints,
       ancestor_visible => True, allow_direct_grid => True,
       allow_frame_box => True, allow_external_form => True,
       allow_direct_stack => True, allow_direct_split => True,
       allow_direct_expander => allow_direct_expander,
       measure_hidden_stack_page => measurement_only);
    item.staged := False;
    item.defer_allocation := True;
  end capture_scroll_content_locked;

  function basics_log_row_shape_locked
    (row : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    if row.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
      not row.is_visible or else Natural(row.children.length) /= 2 or else
      row.children(1) = null or else row.children(2) = null or else
      row.children(1).all'Tag /=
        Guiyom.Widget.Scroll_Viewport.Object'Tag or else
      row.children(2).all'Tag /= Guiyom.Widget.Scroll_Bar.Object'Tag or else
      not row.children(1).is_visible or else
      not row.children(2).is_visible or else
      Natural(row.children(1).children.length) /= 1 or else
      row.children(1).children(1) = null or else
      row.children(1).children(1).all'Tag /=
        Guiyom.Widget.Label.Object'Tag or else
      not row.children(1).children(1).is_visible or else
      not row.children(1).children(1).children.is_empty
    then return False; end if;
    declare
      viewport : constant
        Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
          Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access
            (row.children(1));
    begin
      return Scroll_Bars.targets_context_locked
        (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(row.children(2)),
         viewport.get_vertical_scroll_context);
    end;
  end basics_log_row_shape_locked;

  -- Preserve the existing external Scroll bridge grammar. Generic page
  -- capability below never admits a Viewport or invents an axis owner.
  function known_scroll_page_topology_supported_locked
    (self : not null Box_Access) return Boolean
  is
    count : constant Ada.Containers.Count_Type := self.children.length;
  begin
    if self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag then
      return False;
    elsif progress_scroll_page_shape_locked(self, allow_hidden => True) then
      return True;
    elsif count /= 11 or else self.children(11) = null or else
      not basics_log_row_shape_locked(self.children(11))
    then
      return False;
    end if;
    for i in 1 .. 10 loop
      declare
        child : constant Guiyom.Widget.Widget_Access := self.children(i);
      begin
        if child = null or else not child.is_visible then
          return False;
        elsif i = 3 then
          if child.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
            Natural(child.children.length) /= 2
          then return False; end if;
          for button of child.children loop
            if button = null or else not button.is_visible or else
              button.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
              not Buttons.topology_supported_locked
                (Guiyom.Widget.Button.Button_Access(button))
            then return False; end if;
          end loop;
        elsif i = 6 or else i = 8 then
          if child.all'Tag /= Guiyom.Widget.Text_Field.Object'Tag or else
            not Fields.supported_locked
              (Guiyom.Widget.Text_Field.Text_Field_Access(child))
          then return False; end if;
        elsif i = 9 then
          if child.all'Tag /= Guiyom.Widget.Hyperlink.Object'Tag or else
            not Hyperlinks.topology_supported_locked
              (Guiyom.Widget.Hyperlink.Hyperlink_Access(child))
          then return False; end if;
        elsif child.all'Tag /= Guiyom.Widget.Label.Object'Tag or else
          not child.children.is_empty
        then return False;
        end if;
      end;
    end loop;
    return True;
  end known_scroll_page_topology_supported_locked;

  -- The complete current subtree has already been proved on the original
  -- root LCBS. This is capability, including inactive descendants, not a
  -- participation decision or a second tree-budget/ownership pass.
  function intrinsic_page_children_supported_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allow_nested_box : Boolean;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_list_frame : Boolean := False;
     allow_list_row : Boolean := False;
     allow_direct_tab : Boolean := False) return Boolean
  is
    sibling_field_scope : constant Boolean :=
      complete_root_qualified and then not allow_direct_tab;
    form_count : Natural := 0;
  begin
    if allow_menu_page and then not menu_scope_supported_locked(self)
    then return False; end if;
    if self.children.length > Ada.Containers.Count_Type(MAX_PREPARED_CHILDREN)
    then return False; end if;
    for child of self.children loop
      if child = null or else
        not intrinsic_child_kind_supported_locked
          (child, allow_nested_box, allow_external_scroll => allow_list_row,
           allow_flow => allow_flow, allow_direct_split => allow_direct_split, allow_menu_page => allow_menu_page,
         allow_direct_grid => allow_direct_grid, allow_direct_stack => allow_direct_stack,
           allow_external_form => allow_external_form,
           allow_direct_expander => allow_direct_expander, allow_text_editor => allow_text_editor,
           allow_direct_tab => allow_direct_tab)
      then
        return False;
      elsif child.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag then
        if not allow_menu_page or else not menu_page_shape_locked(self) or else
          not Menu_Items.topology_supported_locked
            (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Menu_View.Object'Tag then
        if not allow_menu_page or else not menu_preview_row_shape_locked(self)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
        -- Complete flat Form capability belongs to the external View owner.
        form_count := form_count + 1;
        if form_count > 1 then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Tab_View.Object'Tag then
        if not allow_direct_tab or else
          not tab_content_topology_supported_locked
            (child, boundary, complete_root_qualified)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Expander.Object'Tag then
        if not Expanders.topology_supported_locked
          (Guiyom.Widget.Expander.Expander_Access(child)) or else
          not shallow_content_topology_supported_locked
            (Box_Access(child.children(2)), boundary, sibling_field_scope)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.List_View.Object'Tag then
        if not allow_list_row or else not list_frame_row_shape_locked(self)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
        if not allow_text_editor or else not text_editor_content_shape_locked(self)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Label.Object'Tag then
        if not child.children.is_empty then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Button.Object'Tag then
        if not Buttons.topology_supported_locked
          (Guiyom.Widget.Button.Button_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag then
        if not Drag_Surfaces.topology_supported_locked
          (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Hyperlink.Object'Tag then
        if not Hyperlinks.topology_supported_locked
          (Guiyom.Widget.Hyperlink.Hyperlink_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Combo_Box.Object'Tag then
        if not Combos.topology_supported_locked
          (Guiyom.Widget.Combo_Box.Combo_Box_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Check_Box.Object'Tag then
        if not Check_Boxes.topology_supported_locked
          (Guiyom.Widget.Check_Box.Check_Box_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Radio_Button.Object'Tag then
        if not Radio_Buttons.topology_supported_locked
          (Guiyom.Widget.Radio_Button.Radio_Button_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Switch.Object'Tag then
        if not Switches.topology_supported_locked
          (Guiyom.Widget.Switch.Switch_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Image.Object'Tag then
        if not Images.topology_supported_locked
          (Guiyom.Widget.Image.Image_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Image_Button.Object'Tag then
        if not Image_Buttons.topology_supported_locked
          (Guiyom.Widget.Image_Button.Image_Button_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag then
        -- Selected and hidden generic pages share the Button-only grammar.
        if not Stacks.topology_supported_locked
          (Guiyom.Widget.Layout.Stack.Stack_Access(child), measurement_only => True)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Layout.Grid.Object'Tag then
        if not Grids.topology_supported_locked
          (Guiyom.Widget.Layout.Grid.Grid_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag then
        if not Splits.topology_supported_locked
          (Guiyom.Widget.Split_Pane.Split_Pane_Access(child), measurement_only => True)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag then
        if not Flows.topology_supported_locked
          (Guiyom.Widget.Layout.Flow.Flow_Access(child), boundary)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Frame.Object'Tag then
        if not Frames.topology_supported_locked
          (Guiyom.Widget.Frame.Frame_Access(child),
           allow_box_child => allow_nested_box)
        then return False; end if;
        if not child.children.is_empty and then
          child.children(1).all'Tag /= Guiyom.Widget.Label.Object'Tag
        then
          -- A Frame-owned Box consumes the same single nested Box allowance.
          -- Inactive Frame slots are omitted later, never a capability bypass.
          if not child.children(1).is_visible or else
            not intrinsic_page_children_supported_locked
              (Box_Access(child.children(1)), boundary,
               allow_nested_box => False, allow_flow => False, allow_direct_split => False, allow_direct_grid => False, allow_direct_stack => False, allow_external_form => False,
               complete_root_qualified => sibling_field_scope,
               allow_text_editor => allow_editor_frame and then
                 text_editor_content_shape_locked(Box_Access(child.children(1))),
               allow_list_row => allow_list_frame and then
                 list_frame_row_shape_locked(Box_Access(child.children(1))))
          then return False; end if;
        end if;
      elsif child.all'Tag = Guiyom.Widget.Text_Field.Object'Tag then
        if not Fields.supported_locked
          (Guiyom.Widget.Text_Field.Text_Field_Access(child)) or else
          not Fields.ancestry_supported_locked
            (Guiyom.Widget.Text_Field.Text_Field_Access(child), boundary,
             sibling_field_scope)
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Progress_Bar.Object'Tag then
        if not Progress_Bars.topology_supported_locked
          (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child))
        then return False; end if;
      elsif child.all'Tag = Guiyom.Widget.Scroll_Bar.Object'Tag then
        if not Scroll_Bars.topology_supported_locked
          (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child))
        then return False; end if;
      else
        -- The shared exact-kind predicate leaves only Row/Column here.
        if not intrinsic_page_children_supported_locked
          (Box_Access(child), boundary, allow_nested_box => False, allow_flow => False,
           allow_menu_page => allow_menu_page and then
             child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
             menu_preview_row_shape_locked(Box_Access(child)),
           allow_direct_split => False, allow_direct_grid => False,
           allow_direct_stack => False, allow_external_form => False,
           complete_root_qualified => sibling_field_scope)
        then return False; end if;
      end if;
    end loop;
    return True;
  end intrinsic_page_children_supported_locked;

  function shallow_content_topology_supported_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean
  is
  begin
    return (self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
            self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag) and then
      intrinsic_page_children_supported_locked
        (self, boundary, allow_nested_box => False, allow_flow => False, allow_direct_split => False, allow_direct_grid => False, allow_direct_stack => False,
         complete_root_qualified => complete_root_qualified);
  end shallow_content_topology_supported_locked;

  function tab_content_topology_supported_locked
    (self, boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean is
  begin
    if self.all'Tag /= Guiyom.Widget.Tab_View.Object'Tag or else
      not Tabs.topology_supported_locked(Guiyom.Widget.Tab_View.Tab_View_Access(self))
    then return False; end if;
    for page of self.children loop
      if page = null or else page.parent /= self or else
        page.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
        not shallow_content_topology_supported_locked
          (Box_Access(page), boundary, complete_root_qualified)
      then return False; end if;
    end loop;
    return True;
  end tab_content_topology_supported_locked;

  -- This is a requested Field-scope check, not a second topology predicate.
  -- Caller has proved this exact Box and every child on the original root.
  -- The owning path already consumed its nested allowance: only direct
  -- Fields are relevant here. The special Menu main-area's sidebar has its
  -- separately proved fixed Button grammar; Stack/View/Form/Flow ownership
  -- is external and is never traversed or qualified by this helper.
  function shallow_field_scope_supported_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean) return Boolean
  is
  begin
    if self.children.length > Ada.Containers.Count_Type(MAX_PREPARED_CHILDREN)
    then return False; end if;
    for child of self.children loop
      if child = null then return False; end if;
      if child.all'Tag = Guiyom.Widget.Text_Field.Object'Tag and then
        not Fields.ancestry_supported_locked
          (Guiyom.Widget.Text_Field.Text_Field_Access(child), boundary,
           complete_root_qualified)
      then return False; end if;
    end loop;
    return True;
  end shallow_field_scope_supported_locked;

  -- Complete original-root membership/authority precedes these reads. Active
  -- owned Boxes recurse through their normal candidate/cache paths. A skipped
  -- owned Box needs only the bounded scope check, not intrinsic-family
  -- admission: known Menu/main-area and View/Bar Rows retain their grammar.
  function child_field_scope_supported_locked
    (child : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     inactive, allow_nested_box, allow_frame_box, allow_direct_expander,
     complete_root_qualified : Boolean) return Boolean
  is
  begin
    if child.all'Tag = Guiyom.Widget.Text_Field.Object'Tag then
      return Fields.ancestry_supported_locked
        (Guiyom.Widget.Text_Field.Text_Field_Access(child), boundary,
         complete_root_qualified);
    elsif inactive and then allow_nested_box and then
      (child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
       child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag)
    then
      return shallow_field_scope_supported_locked
        (Box_Access(child), boundary, complete_root_qualified);
    elsif inactive and then allow_frame_box and then
      child.all'Tag = Guiyom.Widget.Frame.Object'Tag
    then
      if not Frames.topology_supported_locked
        (Guiyom.Widget.Frame.Frame_Access(child), allow_box_child => True)
      then return False; end if;
      if Natural(child.children.length) = 1 and then
        (child.children(1).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
         child.children(1).all'Tag = Guiyom.Widget.Layout.Column.Object'Tag)
      then
        return shallow_field_scope_supported_locked
          (Box_Access(child.children(1)), boundary, complete_root_qualified);
      end if;
    elsif allow_direct_expander and then
      child.all'Tag = Guiyom.Widget.Expander.Object'Tag
    then
      if not Expanders.topology_supported_locked
        (Guiyom.Widget.Expander.Expander_Access(child))
      then return False; end if;
      if inactive or else
        not Guiyom.Widget.Expander.Expander_Access(child).is_expanded
      then
        return shallow_field_scope_supported_locked
          (Box_Access(child.children(2)), boundary, complete_root_qualified);
      end if;
    end if;
    return True;
  end child_field_scope_supported_locked;

  -- Only the outer Stack page grant admits this Row. Complete root metadata
  -- proof precedes these reads; Window separately proves the View's generic
  -- content and the Bar's live lease on that View's vertical Context.
  function stack_scroll_row_shape_locked (self : not null Box_Access)
    return Boolean is
  begin
    return self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
      Natural(self.children.length) = 2 and then
      self.children(1) /= null and then self.children(2) /= null and then
      self.children(1).all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag and then
      self.children(2).all'Tag = Guiyom.Widget.Scroll_Bar.Object'Tag and then
      self.children(1).is_visible and then self.children(2).is_visible;
  end stack_scroll_row_shape_locked;

  function stack_page_topology_supported_locked
    (self : not null Box_Access;
     allow_page_scroll : Boolean := False;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_tab : Boolean := False) return Boolean
  is
  begin
    if self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag then
      return allow_page_scroll and then stack_scroll_row_shape_locked(self);
    elsif self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      self.children.is_empty or else
      self.children.length > Ada.Containers.Count_Type(MAX_PREPARED_CHILDREN)
    then
      return False;
    elsif allow_menu_page and then not menu_page_shape_locked(self) then
      return False;
    elsif allow_page_scroll and then
      known_scroll_page_topology_supported_locked(self)
    then
      return True;
    end if;
    -- Root identity/generation and all current descendants were admitted
    -- before this read. No boundary is acquired, changed or rediscovered.
    if self.cached_lock_target = null then return False; end if;
    return intrinsic_page_children_supported_locked
      (self, self.cached_lock_target, allow_nested_box => True,
         allow_flow => allow_flow, allow_direct_split => allow_direct_split, allow_menu_page => allow_menu_page,
         allow_direct_grid => allow_direct_grid, allow_direct_stack => allow_direct_stack,
       allow_external_form => allow_external_form,
       allow_direct_expander => allow_direct_expander,
       complete_root_qualified => complete_root_qualified,
       allow_editor_frame => allow_editor_frame,
       allow_list_frame => allow_page_scroll,
       allow_direct_tab => allow_direct_tab);
  end stack_page_topology_supported_locked;

  function page_scroll_row_locked (self : not null Box_Access)
    return Guiyom.Widget.Widget_Access is
  begin
    if progress_scroll_page_shape_locked(self, allow_hidden => True) then
      return self.children(8);
    elsif Natural(self.children.length) = 11 and then
      stack_page_topology_supported_locked(self, allow_page_scroll => True, allow_flow => False, allow_direct_split => False, allow_direct_grid => False, allow_direct_stack => False)
      and then basics_log_row_shape_locked(self.children(11))
    then
      return self.children(11);
    end if;
    return null;
  end page_scroll_row_locked;

  procedure capture_stack_page_locked
    (item : in out Candidate;
     self : not null Box_Access;
     stack, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean;
     allow_page_scroll : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_direct_tab : Boolean := False;
     complete_root_qualified : Boolean := False)
  is
  begin
    if not stack_page_topology_supported_locked
      (self, allow_page_scroll => allow_page_scroll, allow_flow => True, allow_direct_split => True, allow_direct_grid => True, allow_direct_stack => True, allow_editor_frame => allow_editor_frame,
       allow_direct_expander => allow_direct_expander,
       allow_direct_tab => allow_direct_tab,
       complete_root_qualified => complete_root_qualified)
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Stack page";
    end if;
    if self.is_visible = measurement_only then
      raise Program_Error with "Guiyom.Box.Prepared: Stack page visibility";
    end if;
    declare
      paired_row : constant Boolean :=
        self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag;
    begin
      capture_locked
        (item, self, stack, boundary,
         (if paired_row then Horizontal else Vertical), (others => 0), constraints,
         ancestor_visible => True,
         allow_nested_box => not paired_row, allow_flow => not paired_row,
         allow_direct_split => not paired_row, allow_direct_grid => not paired_row,
         allow_direct_stack => not paired_row, allow_frame_box => not paired_row,
         allow_external_scroll => allow_page_scroll,
         allow_editor_frame => not paired_row and then allow_editor_frame,
         allow_direct_expander => not paired_row and then allow_direct_expander,
         measure_hidden_stack_page => measurement_only,
         allow_direct_tab => not paired_row and then allow_direct_tab,
         complete_root_qualified => complete_root_qualified);
    end;
    item.staged := False;
    item.defer_allocation := True;
  end capture_stack_page_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Box_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     orientation : Orientation_Kind;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     allow_nested_box : Boolean := True;
     allow_direct_grid : Boolean := False;
     allow_frame_box : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_external_menu : Boolean := False;
     allow_external_scroll : Boolean := False;
     allow_direct_expander : Boolean := False;
     measure_hidden_stack_page : Boolean := False;
     allow_flow : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False)
  is
    allow_intrinsic_field_values : constant Boolean := item.intrinsic_field_values_allowed;
    sibling_field_scope : constant Boolean :=
      complete_root_qualified and then not allow_direct_tab;
    effectively_visible : Boolean;
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Box.Prepared: nonempty candidate";
    end if;
    -- Consume the private pending opt-in before any fallible admission.
    -- An empty failed capture cannot grant it to a later public call.
    item.intrinsic_field_values_allowed := False;
    if allow_intrinsic_field_values and then
      (not measure_hidden_stack_page or else not sibling_field_scope)
    then
      raise Program_Error with "Guiyom.Box.Prepared: intrinsic Field scope";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Box.Prepared: boundary changed";
    end if;
    begin
      if self.parent /= expected_parent or else
        (allow_menu_page and then not menu_scope_supported_locked(self)) or else
        (measure_hidden_stack_page and then
         (not Guiyom.Widget.prepared_visibility_locked
            (self.all, boundary, token.generation,
             Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          or else effectively_visible)) or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        Natural(self.children.length) > MAX_PREPARED_CHILDREN or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Box.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.intrinsic_field_values_allowed := allow_intrinsic_field_values;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.measurement_only := measure_hidden_stack_page;
      item.menu_page_scope := allow_menu_page;
      item.visible := ancestor_visible and then
        (self.is_visible or else measure_hidden_stack_page);
      item.policy := self.size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      item.parameters := Planning.capture_parameters_locked
        (Object(self.all), orientation);
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      -- Parent ownership is already durable; no child is retained yet.
      -- Size default-null slots once, and publish count only after success.
      item.children.Reserve_Capacity(self.children.length);
      item.children.Set_Length(self.children.length);
      item.count := Natural(item.children.Length);
      for i in 1 .. item.count loop
        declare
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
          slot_reference : constant Child_Slot_Vectors.Reference_Type :=
            item.children.Reference(i);
          slot : Child_Slot renames slot_reference.Element.all;
          child_token : Guiyom.Widget.Boundary_Lease;
          child_acquired : Boolean := False;
          child_release_pending : Boolean := False;
          procedure release_child is
          begin
            -- Never retry a release that itself reports an invariant failure.
            child_release_pending := False;
            Guiyom.Widget.release(child_token);
          end release_child;
        begin
          if not Guiyom.Widget.retain_live (child) then
            raise Program_Error with "Guiyom.Box.Prepared: child retired";
          end if;
          -- The durable slot owns this hold before any further fallible work.
          slot.widget := child;
          Guiyom.Widget.try_acquire_on_boundary
            (child.all, boundary, child_token, child_acquired);
          if not child_acquired then
            raise Program_Error with "Guiyom.Box.Prepared: child boundary changed";
          end if;
          child_release_pending := True;
          slot.revision := child.layout_input_revision;
          slot.visible := child.is_visible;
          slot.grow :=
            Planning.capture_grow_locked (Object(self.all), i);
          -- Reject default-narrow Menu slots under the already acquired child
          -- authority, even when the later participation check skips them.
          -- Every closed root has direct Item5; its preview Row has direct View1.
          if not allow_menu_page and then
            (child.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag or else
             child.all'Tag = Guiyom.Widget.Menu_View.Object'Tag)
          then
            raise Program_Error with "Guiyom.Box.Prepared: Menu page scope required";
          end if;
          if not allow_direct_expander and then
            child.all'Tag = Guiyom.Widget.Expander.Object'Tag
          then
            raise Program_Error with "Guiyom.Box.Prepared: Expander scope required";
          end if;
          if child.all'Tag = Guiyom.Widget.Tab_View.Object'Tag and then
            (not allow_direct_tab or else
             not tab_content_topology_supported_locked(child, boundary, complete_root_qualified))
          then
            raise Program_Error with "Guiyom.Box.Prepared: Tab scope required";
          end if;
          if not list_scope_supported_locked(self, child, allow_external_scroll) then
            raise Program_Error with "Guiyom.Box.Prepared: List Frame scope required";
          end if;
          if not editor_scope_supported_locked(self, child, allow_editor_frame, allow_text_editor) then
            raise Program_Error with "Guiyom.Box.Prepared: Editor scope required";
          end if;
          if not child_field_scope_supported_locked
            (child, boundary, not (item.visible and then slot.visible),
             allow_nested_box, allow_frame_box, allow_direct_expander,
             sibling_field_scope)
          then
            raise Program_Error with "Guiyom.Box.Prepared: Field ancestry unsupported";
          end if;
          -- The new leaf's complete owned-child shape is required even when
          -- local participation skips its candidate. Root metadata is already proved.
          if child.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag and then
            not Drag_Surfaces.topology_supported_locked
              (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(child))
          then
            raise Program_Error with "Guiyom.Box.Prepared: unsupported Drag_Surface";
          end if;
          -- The original root and this Box capture lease remain held, so the
          -- proved child authority survives returning this nested lease.
          release_child;
          if item.measurement_only and then
            not intrinsic_child_kind_supported_locked
              (child, allow_nested_box, allow_external_scroll, allow_flow, allow_direct_split, allow_menu_page, allow_direct_grid, allow_direct_stack, allow_external_form, allow_direct_expander, allow_text_editor, allow_direct_tab)
          then
            raise Program_Error with
              "Guiyom.Box.Prepared: unsupported intrinsic child kind";
          end if;
          if child.all'Tag = Guiyom.Widget.List_View.Object'Tag then
            -- Retain the scalar role even for a locally inactive List. Window
            -- owns its no-op/intrinsic candidate and never fabricates axes.
            slot.external_scroll := True;
          elsif not (item.visible and then slot.visible) then
            -- Only the hidden page root is force-measured. Local-inactive
            -- descendants keep their old presentation/cache/scalar state in
            -- both modes, including an entire inactive nested Box subtree.
            null;
          elsif child.all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag then
            if not allow_flow or else not allow_nested_box then
              raise Program_Error with "Guiyom.Box.Prepared: Flow capability";
            end if;
            slot.flow_candidate := Flows.create;
            Flows.capture_locked
              (slot.flow_candidate.all,
               Guiyom.Widget.Layout.Flow.Flow_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
             child.all'tag = Guiyom.Widget.Layout.Column.Object'tag
          then
            if not allow_nested_box then
              raise Program_Error with
                "Guiyom.Box.Prepared: nested Box depth unsupported";
            end if;
            declare
              main_area : constant Boolean :=
                allow_external_menu and then i = 2 and then
                menu_main_area_shape_locked (self);
            begin
              slot.box_candidate := create;
              slot.box_candidate.intrinsic_field_values_allowed := allow_intrinsic_field_values;
            capture_locked
              (slot.box_candidate.all,
               Box_Access(child), Guiyom.Widget.Widget_Access(self),
               boundary,
               (if child.all'tag = Guiyom.Widget.Layout.Row.Object'tag
                then Horizontal else Vertical),
               allocation, Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible, allow_nested_box => main_area, allow_flow => False,
               allow_direct_grid => False, allow_frame_box => False,
               allow_external_form => False,
               allow_menu_page => allow_menu_page and then i = 4 and then
                 child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
                 menu_preview_row_shape_locked(Box_Access(child)),
               allow_direct_stack => main_area, allow_direct_split => False,
               allow_external_scroll =>
                 (if main_area then allow_external_scroll
                  else allow_external_scroll and then
                    ((i = 8 and then
                      progress_scroll_page_shape_locked
                        (self, allow_hidden => measure_hidden_stack_page)) or else
                     (i = 11 and then
                      self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
                      and then item.count = 11 and then
                      basics_log_row_shape_locked(child))
                     or else
                     (i = 1 and then
                      self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
                      item.count = 2 and then
                      self.children(2).all'Tag =
                        Guiyom.Widget.Layout.Stack.Object'Tag))),
               measure_hidden_stack_page => measure_hidden_stack_page,
               complete_root_qualified => sibling_field_scope);
              if slot.box_candidate.menu_page_scope then
                slot.box_candidate.staged := False;
                slot.box_candidate.defer_allocation := True;
              end if;
            end;
          elsif child.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag then
            if not allow_menu_page or else not menu_page_shape_locked(self) then
              raise Program_Error with "Guiyom.Box.Prepared: Menu page scope required";
            end if;
            slot.menu_item_candidate := Menu_Items.create;
            Menu_Items.capture_locked
              (slot.menu_item_candidate.all, Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'Tag = Guiyom.Widget.Menu_View.Object'Tag then
            if not allow_menu_page or else not menu_preview_row_shape_locked(self) then
              raise Program_Error with "Guiyom.Box.Prepared: Menu page scope required";
            end if;
            slot.menu_view_candidate := Menu_Views.create;
            Menu_Views.capture_locked
              (slot.menu_view_candidate.all, Guiyom.Widget.Menu_View.Menu_View_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Layout.Grid.Object'tag then
            if not allow_direct_grid or else not item.visible or else
              not child.is_visible
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: nested Grid owner unsupported";
            end if;
            slot.grid_candidate := Grids.create;
            Grids.capture_locked
              (slot.grid_candidate.all,
               Guiyom.Widget.Layout.Grid.Grid_Access(child),
               expected_parent => Guiyom.Widget.Widget_Access(self),
               boundary => boundary, allocation => allocation,
               constraints =>
                 Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible, position => i,
               sibling_count => item.count,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag then
            if not allow_direct_split or else
              not item.visible or else not child.is_visible
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: nested Split_Pane unsupported";
            end if;
            slot.split_candidate := Splits.create;
            Splits.capture_locked
              (slot.split_candidate.all,
               Guiyom.Widget.Split_Pane.Split_Pane_Access(child),
               expected_parent => Guiyom.Widget.Widget_Access(self),
               boundary => boundary, allocation => allocation,
               constraints =>
                 Planning.child_constraints (item.parameters, constraints),
               measurement_only => measure_hidden_stack_page);
          elsif child.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag then
            if not allow_direct_stack or else
              not item.visible or else not child.is_visible
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: nested Stack unsupported";
            end if;
            slot.stack_candidate := Stacks.create;
            Stacks.capture_locked
              (slot.stack_candidate.all,
               Guiyom.Widget.Layout.Stack.Stack_Access(child),
               expected_parent => Guiyom.Widget.Widget_Access(self),
               boundary => boundary, allocation => allocation,
               constraints =>
                 Planning.child_constraints (item.parameters, constraints),
               -- Inner intrinsic Button pages own no external axis bridge.
               -- Preserve the broader established ordinary Stack permission.
               allow_page_scroll => allow_external_scroll and then not measure_hidden_stack_page,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'Tag =
            Guiyom.Widget.Scroll_Viewport.Object'Tag
          then
            -- The Window still owns the Scroll candidate. This Box only
            -- retains its ordinary child and accepts one borrowed scalar
            -- measurement; no independent Scroll geometry may be published.
            if not allow_external_scroll or else i /= 1 or else
              item.count /= 2 or else
              self.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
              not item.visible or else not child.is_visible or else
              self.children(2) = null or else
              self.children(2).all'Tag /=
                Guiyom.Widget.Scroll_Bar.Object'Tag or else
              not self.children(2).is_visible
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: external Scroll requires exact Row";
            end if;
            slot.external_scroll := True;
          elsif child.all'Tag = Guiyom.Widget.Menu_Bar.Object'Tag then
            if not allow_external_menu or else i /= 1 or else
              item.count not in 1 .. 2 or else
              self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
              not item.visible or else not child.is_visible
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: external Menu_Bar child unsupported";
            end if;
            slot.external_menu := True;
          elsif child.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
            if not allow_external_form or else not item.visible or else
              not child.is_visible or else
              (for some j in 1 .. i - 1 =>
                 item.children(j).external_form)
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: external Form child unsupported";
            end if;
            slot.external_form := True;
          elsif child.all'Tag = Guiyom.Widget.Tab_View.Object'Tag then
            slot.tab_candidate := Tabs.create;
            Tabs.capture_locked
              (slot.tab_candidate.all, Guiyom.Widget.Tab_View.Tab_View_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible, measurement_only => item.measurement_only);
            if Tabs.page_participates(slot.tab_candidate.all) then
              slot.tab_box_candidate := create;
              capture_locked
                (slot.tab_box_candidate.all, Box_Access(Tabs.selected_page(slot.tab_candidate.all)),
                 expected_parent => child, boundary => boundary,
                 orientation => Vertical, allocation => allocation,
                 constraints => Planning.child_constraints(item.parameters, constraints),
                 ancestor_visible => True, allow_nested_box => False,
                 measure_hidden_stack_page => item.measurement_only,
                 complete_root_qualified => complete_root_qualified);
            end if;
          elsif child.all'Tag = Guiyom.Widget.Expander.Object'Tag then
            if not allow_direct_expander or else
              not item.visible or else not child.is_visible or else
              not Expanders.topology_supported_locked
                (Guiyom.Widget.Expander.Expander_Access(child))
            then
              raise Program_Error with
                "Guiyom.Box.Prepared: Expander content unsupported";
            end if;
            slot.expander_candidate := Expanders.create;
            Expanders.capture_locked
              (slot.expander_candidate.all,
               Guiyom.Widget.Expander.Expander_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => item.measurement_only);
            if Expanders.content_participates(slot.expander_candidate.all) then
              slot.expander_box_candidate := create;
              capture_locked
                (slot.expander_box_candidate.all,
                 Box_Access(child.children(2)),
                 expected_parent => child, boundary => boundary,
                 orientation => Vertical, allocation => allocation,
                 constraints =>
                   Planning.child_constraints(item.parameters, constraints),
                 ancestor_visible => True, allow_nested_box => False, allow_flow => False,
                 allow_direct_grid => False,
                 measure_hidden_stack_page => item.measurement_only,
                 complete_root_qualified => sibling_field_scope);
            end if;
          elsif child.all'tag = Guiyom.Widget.Hyperlink.Object'tag then
            slot.hyperlink_candidate := Hyperlinks.create;
            Hyperlinks.capture_locked
              (slot.hyperlink_candidate.all,
               Guiyom.Widget.Hyperlink.Hyperlink_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Image_Button.Object'tag then
            slot.image_button_candidate := Image_Buttons.create;
            Image_Buttons.capture_locked
              (slot.image_button_candidate.all,
               Guiyom.Widget.Image_Button.Image_Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Image.Object'tag then
            slot.image_candidate := Images.create;
            Images.capture_locked
              (slot.image_candidate.all,
               Guiyom.Widget.Image.Image_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
            slot.scroll_bar_candidate := Scroll_Bars.create;
            Scroll_Bars.capture_locked
              (slot.scroll_bar_candidate.all,
               Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
            slot.progress_bar_candidate := Progress_Bars.create;
            Progress_Bars.capture_locked
              (slot.progress_bar_candidate.all,
               Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Switch.Object'tag then
            slot.switch_candidate := Switches.create;
            Switches.capture_locked
              (slot.switch_candidate.all,
               Guiyom.Widget.Switch.Switch_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Button.Object'tag then
            slot.button_candidate := Buttons.create;
            Buttons.capture_locked
              (slot.button_candidate.all,
               Guiyom.Widget.Button.Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Drag_Surface.Object'tag then
            slot.drag_surface_candidate := Drag_Surfaces.create;
            Drag_Surfaces.capture_locked
              (slot.drag_surface_candidate.all,
               Guiyom.Widget.Drag_Surface.Drag_Surface_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Frame.Object'tag then
            declare
              nested_box : constant Boolean :=
                Natural(child.children.length) = 1 and then
                (child.children(1).all'Tag =
                   Guiyom.Widget.Layout.Row.Object'Tag or else
                 child.children(1).all'Tag =
                   Guiyom.Widget.Layout.Column.Object'Tag);
            begin
              slot.frame_candidate := Frames.create;
              Frames.capture_locked
                (slot.frame_candidate.all,
                 Guiyom.Widget.Frame.Frame_Access(child),
                 Guiyom.Widget.Widget_Access(self), boundary, allocation,
                 Planning.child_constraints (item.parameters, constraints),
                 ancestor_visible => item.visible,
                 allow_box_child => nested_box and allow_frame_box,
                 measurement_only => measure_hidden_stack_page);
              if nested_box then
                if not allow_frame_box or else not item.visible or else
                  not child.is_visible or else not child.children(1).is_visible
                then
                  raise Program_Error with
                    "Guiyom.Box.Prepared: Frame Box child unsupported";
                end if;
                slot.frame_box_candidate := create;
                capture_locked
                  (slot.frame_box_candidate.all,
                   Box_Access(child.children(1)), expected_parent => child,
                   boundary => boundary,
                   orientation =>
                     (if child.children(1).all'Tag =
                           Guiyom.Widget.Layout.Row.Object'Tag
                      then Horizontal else Vertical),
                   allocation => allocation,
                   constraints => Frames.box_child_constraints
                     (slot.frame_candidate.all,
                      Planning.child_constraints
                        (item.parameters, constraints)),
                   ancestor_visible => item.visible and child.is_visible,
                   allow_nested_box => False, allow_flow => False, allow_direct_grid => False,
                   allow_frame_box => False,
                   allow_external_scroll => allow_external_scroll and then
                     list_frame_row_shape_locked(Box_Access(child.children(1))),
                   measure_hidden_stack_page => measure_hidden_stack_page,
                   complete_root_qualified => sibling_field_scope,
                   allow_text_editor => allow_editor_frame and then
                     text_editor_content_shape_locked(Box_Access(child.children(1))));
                if has_external_scroll(slot.frame_box_candidate.all) then
                  slot.frame_box_candidate.staged := False;
                  slot.frame_box_candidate.defer_allocation := True;
                end if;
              end if;
            end;
          elsif child.all'tag = Guiyom.Widget.Check_Box.Object'tag then
            slot.check_box_candidate := Check_Boxes.create;
            Check_Boxes.capture_locked
              (slot.check_box_candidate.all,
               Guiyom.Widget.Check_Box.Check_Box_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Radio_Button.Object'tag then
            slot.radio_button_candidate := Radio_Buttons.create;
            Radio_Buttons.capture_locked
              (slot.radio_button_candidate.all,
               Guiyom.Widget.Radio_Button.Radio_Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Combo_Box.Object'tag then
            slot.combo_candidate := Combos.create;
            Combos.capture_locked
              (slot.combo_candidate.all,
               Guiyom.Widget.Combo_Box.Combo_Box_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
            slot.editor_candidate := Editors.create;
            Editors.capture_locked
              (slot.editor_candidate.all,
               Guiyom.Widget.Text_Editor.Text_Editor_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints(item.parameters, constraints),
               ancestor_visible => item.visible,
               measurement_only => measure_hidden_stack_page);
          elsif child.all'tag = Guiyom.Widget.Text_Field.Object'tag then
            slot.field_candidate := Fields.create;
            Fields.capture_locked
              (slot.field_candidate.all,
               Guiyom.Widget.Text_Field.Text_Field_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints),
               ancestor_visible => item.visible, staged => True,
               measurement_only => measure_hidden_stack_page,
               complete_root_qualified => sibling_field_scope,
               reuse_hidden_intrinsic => allow_intrinsic_field_values);
          elsif item.visible and then child.is_visible then
            slot.candidate := Labels.create;
            Labels.capture_locked
              (slot.candidate.all,
               Guiyom.Widget.Label.Label_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               Planning.child_constraints (item.parameters, constraints));
          end if;
        exception
          when others =>
            if child_release_pending then release_child; end if;
            raise;
        end;
      end loop;
      item.captured := True;
      if has_external_scroll(item) then
        item.guarded_shape := captured_guarded_shape(item);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  function form_slot
    (item : Candidate; form : not null Guiyom.Widget.Widget_Access)
    return Natural is
  begin
    for i in 1 .. item.count loop
      if item.children(i).external_form and then
        item.children(i).widget = form
      then
        return i;
      end if;
    end loop;
    return 0;
  end form_slot;

  function external_form_constraints
    (item : Candidate; form : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Constraints
  is
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started or else form_slot(item, form) = 0
    then
      raise Program_Error with "Guiyom.Box.Prepared: Form constraints unavailable";
    end if;
    return Planning.child_constraints (item.parameters, item.constraints);
  end external_form_constraints;

  procedure supply_external_form_measure
    (item : in out Candidate;
     form : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result)
  is
    index : constant Natural := form_slot (item, form);
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started or else index = 0
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Form measurement";
    end if;
    if item.children(index).form_measure_ready then
      raise Program_Error with "Guiyom.Box.Prepared: Form measured twice";
    end if;
    item.children(index).form_measure := measured;
    item.children(index).form_measure_ready := True;
  end supply_external_form_measure;

  function external_form_allocation
    (item : Candidate; form : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect
  is
    index : constant Natural := form_slot (item, form);
  begin
    if not item.prepared or else not item.allocation_ready or else
      index = 0 or else not item.children(index).form_allocation_ready
    then
      raise Program_Error with "Guiyom.Box.Prepared: Form allocation unavailable";
    end if;
    return item.children(index).form_allocation;
  end external_form_allocation;

  function menu_slot
    (item : Candidate; bar : not null Guiyom.Widget.Widget_Access)
    return Natural is
  begin
    for i in 1 .. item.count loop
      if item.children(i).external_menu and then item.children(i).widget = bar
      then return i; end if;
    end loop;
    return 0;
  end menu_slot;

  function external_menu_constraints
    (item : Candidate; bar : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Constraints is
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started or else menu_slot(item, bar) = 0
    then
      raise Program_Error with "Guiyom.Box.Prepared: Menu constraints unavailable";
    end if;
    return Planning.child_constraints(item.parameters, item.constraints);
  end external_menu_constraints;

  procedure supply_external_menu_measure
    (item : in out Candidate;
     bar : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result)
  is
    index : constant Natural := menu_slot(item, bar);
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started or else index = 0 or else
      item.children(index).menu_measure_ready
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Menu measurement";
    end if;
    item.children(index).menu_measure := measured;
    item.children(index).menu_measure_ready := True;
  end supply_external_menu_measure;

  function external_menu_allocation
    (item : Candidate; bar : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect is
    index : constant Natural := menu_slot(item, bar);
  begin
    if not item.prepared or else not item.allocation_ready or else
      index = 0 or else not item.children(index).menu_allocation_ready
    then
      raise Program_Error with "Guiyom.Box.Prepared: Menu allocation unavailable";
    end if;
    return item.children(index).menu_allocation;
  end external_menu_allocation;

  function scroll_slot
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Natural is
  begin
    for i in 1 .. item.count loop
      if item.children(i).external_scroll and then
        item.children(i).widget = viewport
      then return i; end if;
    end loop;
    return 0;
  end scroll_slot;

  function contains_scroll_slot
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
  begin
    if scroll_slot(item, viewport) /= 0 then return True; end if;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null and then
        contains_scroll_slot(item.children(i).box_candidate.all, viewport)
      then
        return True;
      end if;
      if item.children(i).frame_box_candidate /= null and then
        contains_scroll_slot(item.children(i).frame_box_candidate.all, viewport)
      then
        return True;
      end if;
      if item.children(i).stack_candidate /= null and then
        Stacks.contains_external_scroll
          (item.children(i).stack_candidate.all, viewport)
      then
        return True;
      end if;
    end loop;
    return False;
  end contains_scroll_slot;

  function contains_external_scroll
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return item.captured and then not item.settlement_started and then
      contains_scroll_slot(item, viewport);
  end contains_external_scroll;

  function external_scroll_constraints
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     parent_constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints
  is
  begin
    if not item.captured or else item.settlement_started or else
      item.allocation_attempted
    then
      raise Program_Error with
        "Guiyom.Box.Prepared: Scroll constraints unavailable";
    end if;
    Guiyom.validate(parent_constraints);
    declare
      child_limits : constant Guiyom.Measure_Constraints :=
        Planning.child_constraints(item.parameters, parent_constraints);
    begin
      if scroll_slot(item, viewport) /= 0 then
        return child_limits;
      end if;
      for i in 1 .. item.count loop
        if item.children(i).box_candidate /= null and then
          contains_scroll_slot(item.children(i).box_candidate.all, viewport)
        then
          return external_scroll_constraints
            (item.children(i).box_candidate.all, viewport, child_limits);
        elsif item.children(i).frame_box_candidate /= null and then
          contains_scroll_slot(item.children(i).frame_box_candidate.all, viewport)
        then
          return external_scroll_constraints
            (item.children(i).frame_box_candidate.all, viewport,
             Frames.box_child_constraints
               (item.children(i).frame_candidate.all, child_limits));
        elsif item.children(i).stack_candidate /= null and then
          Stacks.contains_external_scroll
            (item.children(i).stack_candidate.all, viewport)
        then
          return Stacks.external_scroll_constraints
            (item.children(i).stack_candidate.all, viewport, child_limits);
        end if;
      end loop;
    end;
    raise Program_Error with
      "Guiyom.Box.Prepared: Scroll not in captured Box tree";
  end external_scroll_constraints;

  procedure supply_external_scroll_measure
    (item : in out Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result;
     measured_constraints : Guiyom.Measure_Constraints)
  is
    index : constant Natural := scroll_slot(item, viewport);
  begin
    if not item.captured or else item.settlement_started or else
      item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Scroll measurement";
    end if;
    if index = 0 then
      for i in 1 .. item.count loop
        if item.children(i).box_candidate /= null and then
          contains_scroll_slot(item.children(i).box_candidate.all, viewport)
        then
          supply_external_scroll_measure
            (item.children(i).box_candidate.all, viewport,
             measured, measured_constraints);
          return;
        elsif item.children(i).frame_box_candidate /= null and then
          contains_scroll_slot(item.children(i).frame_box_candidate.all, viewport)
        then
          supply_external_scroll_measure
            (item.children(i).frame_box_candidate.all, viewport,
             measured, measured_constraints);
          return;
        elsif item.children(i).stack_candidate /= null and then
          Stacks.contains_external_scroll
            (item.children(i).stack_candidate.all, viewport)
        then
          Stacks.supply_external_scroll_measure
            (item.children(i).stack_candidate.all, viewport,
             measured, measured_constraints);
          return;
        end if;
      end loop;
      raise Program_Error with
        "Guiyom.Box.Prepared: external Scroll not in Box tree";
    end if;
    if item.children(index).scroll_measure_ready then
      raise Program_Error with
        "Guiyom.Box.Prepared: duplicate Scroll measurement";
    end if;
    Guiyom.validate(measured_constraints);
    if measured.minimum.width > measured.preferred.width or else
      measured.minimum.height > measured.preferred.height
    then
      raise Constraint_Error with "Guiyom.Box.Prepared: invalid Scroll measure";
    end if;
    -- No Widget pointer is returned or dereferenced after this handoff.
    item.children(index).scroll_measure := measured;
    item.children(index).scroll_constraints := measured_constraints;
    item.children(index).scroll_measure_ready := True;
  end supply_external_scroll_measure;

  function external_scroll_allocation
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect
  is
    index : constant Natural := scroll_slot(item, viewport);
  begin
    if not item.prepared or else not item.allocation_ready then
      raise Program_Error with "Guiyom.Box.Prepared: Scroll allocation unavailable";
    end if;
    if index /= 0 then
      if not item.children(index).scroll_allocation_ready then
        raise Program_Error with
          "Guiyom.Box.Prepared: direct Scroll allocation unavailable";
      end if;
      return item.children(index).scroll_allocation;
    end if;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null and then
        contains_scroll_slot(item.children(i).box_candidate.all, viewport)
      then
        return external_scroll_allocation
          (item.children(i).box_candidate.all, viewport);
      elsif item.children(i).frame_box_candidate /= null and then
        contains_scroll_slot(item.children(i).frame_box_candidate.all, viewport)
      then
        return external_scroll_allocation
          (item.children(i).frame_box_candidate.all, viewport);
      elsif item.children(i).stack_candidate /= null and then
        Stacks.contains_external_scroll
          (item.children(i).stack_candidate.all, viewport)
      then
        return Stacks.external_scroll_allocation
          (item.children(i).stack_candidate.all, viewport);
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Box.Prepared: external Scroll not in Box tree";
  end external_scroll_allocation;

  function external_scroll_measurement
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Result
  is
    index : constant Natural := scroll_slot(item, viewport);
  begin
    if not item.prepared or else item.settlement_started then
      raise Program_Error with "Guiyom.Box.Prepared: Scroll measure unavailable";
    end if;
    if index /= 0 then
      if not item.children(index).scroll_measure_ready then
        raise Program_Error with
          "Guiyom.Box.Prepared: direct Scroll measurement unavailable";
      end if;
      return item.children(index).scroll_measure;
    end if;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null and then
        contains_scroll_slot(item.children(i).box_candidate.all, viewport)
      then
        return external_scroll_measurement
          (item.children(i).box_candidate.all, viewport);
      elsif item.children(i).frame_box_candidate /= null and then
        contains_scroll_slot(item.children(i).frame_box_candidate.all, viewport)
      then
        return external_scroll_measurement
          (item.children(i).frame_box_candidate.all, viewport);
      elsif item.children(i).stack_candidate /= null and then
        Stacks.contains_external_scroll
          (item.children(i).stack_candidate.all, viewport)
      then
        return Stacks.external_scroll_measurement
          (item.children(i).stack_candidate.all, viewport);
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Box.Prepared: external Scroll not in Box tree";
  end external_scroll_measurement;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid prepared state";
    end if;
  end require_prepared_unpublished;

  type Preparation_Stage is (Initial_Stage, Measurement_Stage, Publication_Stage);

  procedure prepare_stage
    (item : in out Candidate;
     stage : Preparation_Stage;
     constraints : Guiyom.Measure_Constraints)
  is
    inputs : Planning.Child_Inputs (1 .. item.count);
    child_constraints : Guiyom.Measure_Constraints;
  begin
    if item.menu_page_scope and then (item.staged or else stage /= Initial_Stage) then
      raise Program_Error with "Guiyom.Box.Prepared: invalid Menu page stage";
    end if;
    item.prepared := False;
    Guiyom.validate (constraints);
    child_constraints := Planning.child_constraints (item.parameters, constraints);
    for i in inputs'Range loop
      inputs(i) :=
        (measurement => (minimum => (0, 0), preferred => (0, 0)),
         grow => item.children(i).grow,
         visible => item.visible and then item.children(i).visible);
      if item.children(i).box_candidate /= null then
        if item.children(i).box_candidate.menu_page_scope then
          if stage /= Initial_Stage or else item.staged then
            raise Program_Error with "Guiyom.Box.Prepared: invalid Menu preview stage";
          end if;
          prepare(item.children(i).box_candidate.all);
        elsif stage = Initial_Stage then
          prepare (item.children(i).box_candidate.all);
          -- A direct Window Box has one preparation stage; complete its
          -- nested staged child using the same captured constraints.
          if not item.staged and then inputs(i).visible then
            prepare_measurement
              (item.children(i).box_candidate.all, child_constraints);
            prepare_publication
              (item.children(i).box_candidate.all, child_constraints);
          end if;
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              prepare_measurement
                (item.children(i).box_candidate.all, child_constraints);
            when Publication_Stage =>
              prepare_publication
                (item.children(i).box_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            prepared_measurement (item.children(i).box_candidate.all);
        end if;
      elsif item.children(i).flow_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else
          not item.defer_allocation or else not inputs(i).visible
        then
          raise Program_Error with "Guiyom.Box.Prepared: invalid Flow stage";
        end if;
        Flows.prepare(item.children(i).flow_candidate.all);
        inputs(i).measurement :=
          Flows.prepared_measurement(item.children(i).flow_candidate.all);
      elsif item.children(i).menu_item_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else not inputs(i).visible then
          raise Program_Error with "Guiyom.Box.Prepared: invalid Menu child stage";
        end if;
        Menu_Items.prepare(item.children(i).menu_item_candidate.all);
        inputs(i).measurement := Menu_Items.prepared_measurement(item.children(i).menu_item_candidate.all);
      elsif item.children(i).menu_view_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else not inputs(i).visible then
          raise Program_Error with "Guiyom.Box.Prepared: invalid Menu child stage";
        end if;
        Menu_Views.prepare(item.children(i).menu_view_candidate.all);
        inputs(i).measurement := Menu_Views.prepared_measurement(item.children(i).menu_view_candidate.all);
      elsif item.children(i).split_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else
          not inputs(i).visible
        then
          raise Program_Error with
            "Guiyom.Box.Prepared: invalid Split_Pane stage";
        end if;
        Splits.prepare (item.children(i).split_candidate.all);
        inputs(i).measurement :=
          Splits.prepared_measurement (item.children(i).split_candidate.all);
      elsif item.children(i).stack_candidate /= null then
        if item.measurement_only and then
          (stage /= Initial_Stage or else item.staged)
        then
          raise Program_Error with "Guiyom.Box.Prepared: invalid intrinsic Stack stage";
        end if;
        if not inputs(i).visible then
          raise Program_Error with
            "Guiyom.Box.Prepared: invisible Stack stage";
        end if;
        if stage = Initial_Stage then
          Stacks.prepare (item.children(i).stack_candidate.all);
        elsif item.staged then
          Stacks.recompose_measurement
            (item.children(i).stack_candidate.all, child_constraints);
        else
          raise Program_Error with
            "Guiyom.Box.Prepared: unexpected Stack stage";
        end if;
        inputs(i).measurement :=
          Stacks.prepared_measurement (item.children(i).stack_candidate.all);
      elsif item.children(i).external_scroll then
        -- Staged Box capture may run an initial intrinsic pass before the
        -- enclosing owner knows the Scroll measurement. Every *effective*
        -- measurement pass requires an exact constraints witness; otherwise
        -- a narrower final viewport silently reuses root-width typography.
        if not inputs(i).visible then
          -- Only the exact List role can be captured locally inactive. Its
          -- zero participation needs no owner measurement or axis/Geometry.
          null;
        elsif stage /= Initial_Stage or else not item.staged then
          if not item.children(i).scroll_measure_ready or else
            item.children(i).scroll_constraints /= child_constraints
          then
            raise Program_Error with
              "Guiyom.Box.Prepared: Scroll child measurement constraints differ";
          end if;
          inputs(i).measurement := item.children(i).scroll_measure;
        end if;
      elsif item.children(i).external_menu then
        if stage /= Initial_Stage or else item.staged or else
          not inputs(i).visible or else
          not item.children(i).menu_measure_ready
        then
          raise Program_Error with
            "Guiyom.Box.Prepared: Menu measurement must precede root Box";
        end if;
        inputs(i).measurement := item.children(i).menu_measure;
      elsif item.children(i).external_form then
        if stage /= Initial_Stage or else item.staged or else
          not item.children(i).form_measure_ready
        then
          raise Program_Error with
            "Guiyom.Box.Prepared: Form measurement must precede root Box";
        end if;
        inputs(i).measurement := item.children(i).form_measure;
      elsif item.children(i).grid_candidate /= null then
        -- Ordinary Grid keeps its established staged measurement reuse.
        -- Only intrinsic page composition is confined to the one-stage lane.
        if item.measurement_only and then
          (stage /= Initial_Stage or else item.staged)
        then
          raise Program_Error with "Guiyom.Box.Prepared: invalid intrinsic Grid stage";
        end if;
        if stage = Initial_Stage then
          Grids.prepare_child_measurements
            (item.children(i).grid_candidate.all);
          Grids.prepare_grid_measurement
            (item.children(i).grid_candidate.all);
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Grids.measured_grid (item.children(i).grid_candidate.all);
        end if;
      elsif item.children(i).hyperlink_candidate /= null then
        if stage = Initial_Stage then
          Hyperlinks.prepare (item.children(i).hyperlink_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Hyperlinks.prepare_measurement
                (item.children(i).hyperlink_candidate.all, child_constraints);
            when Publication_Stage =>
              Hyperlinks.prepare_publication
                (item.children(i).hyperlink_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Hyperlinks.prepared_measurement
              (item.children(i).hyperlink_candidate.all);
        end if;
      elsif item.children(i).image_button_candidate /= null then
        if stage = Initial_Stage then
          Image_Buttons.prepare (item.children(i).image_button_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Image_Buttons.prepare_measurement
                (item.children(i).image_button_candidate.all, child_constraints);
            when Publication_Stage =>
              Image_Buttons.prepare_publication
                (item.children(i).image_button_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Image_Buttons.prepared_measurement (item.children(i).image_button_candidate.all);
        end if;
      elsif item.children(i).image_candidate /= null then
        if stage = Initial_Stage then
          Images.prepare (item.children(i).image_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Images.prepare_measurement
                (item.children(i).image_candidate.all, child_constraints);
            when Publication_Stage =>
              Images.prepare_publication
                (item.children(i).image_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Images.prepared_measurement (item.children(i).image_candidate.all);
        end if;
      elsif item.children(i).scroll_bar_candidate /= null then
        if stage = Initial_Stage then
          Scroll_Bars.prepare (item.children(i).scroll_bar_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Scroll_Bars.prepare_measurement
                (item.children(i).scroll_bar_candidate.all, child_constraints);
            when Publication_Stage =>
              Scroll_Bars.prepare_publication
                (item.children(i).scroll_bar_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Scroll_Bars.prepared_measurement (item.children(i).scroll_bar_candidate.all);
        end if;
      elsif item.children(i).progress_bar_candidate /= null then
        if stage = Initial_Stage then
          Progress_Bars.prepare (item.children(i).progress_bar_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Progress_Bars.prepare_measurement
                (item.children(i).progress_bar_candidate.all, child_constraints);
            when Publication_Stage =>
              Progress_Bars.prepare_publication
                (item.children(i).progress_bar_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Progress_Bars.prepared_measurement (item.children(i).progress_bar_candidate.all);
        end if;
      elsif item.children(i).switch_candidate /= null then
        if stage = Initial_Stage then
          Switches.prepare (item.children(i).switch_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Switches.prepare_measurement
                (item.children(i).switch_candidate.all, child_constraints);
            when Publication_Stage =>
              Switches.prepare_publication
                (item.children(i).switch_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Switches.prepared_measurement (item.children(i).switch_candidate.all);
        end if;
      elsif item.children(i).button_candidate /= null then
        if stage = Initial_Stage then
          Buttons.prepare (item.children(i).button_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Buttons.prepare_measurement
                (item.children(i).button_candidate.all, child_constraints);
            when Publication_Stage =>
              Buttons.prepare_publication
                (item.children(i).button_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Buttons.prepared_measurement (item.children(i).button_candidate.all);
        end if;
      elsif item.children(i).drag_surface_candidate /= null then
        if stage = Initial_Stage then
          Drag_Surfaces.prepare (item.children(i).drag_surface_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Drag_Surfaces.prepare_measurement
                (item.children(i).drag_surface_candidate.all, child_constraints);
            when Publication_Stage =>
              Drag_Surfaces.prepare_publication
                (item.children(i).drag_surface_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Drag_Surfaces.prepared_measurement (item.children(i).drag_surface_candidate.all);
        end if;
      elsif item.children(i).tab_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else not inputs(i).visible or else
          Tabs.page_participates(item.children(i).tab_candidate.all) /=
            (item.children(i).tab_box_candidate /= null)
        then raise Program_Error with "Guiyom.Box.Prepared: invalid Tab stage"; end if;
        Tabs.prepare_headers(item.children(i).tab_candidate.all);
        if item.children(i).tab_box_candidate /= null then
          prepare(item.children(i).tab_box_candidate.all);
          declare
            page_limits : constant Guiyom.Measure_Constraints :=
              Tabs.page_constraints(item.children(i).tab_candidate.all, child_constraints);
          begin
            prepare_measurement(item.children(i).tab_box_candidate.all, page_limits);
            prepare_publication(item.children(i).tab_box_candidate.all, page_limits);
          end;
          Tabs.supply_page_measure(item.children(i).tab_candidate.all, child_constraints,
            prepared_measurement(item.children(i).tab_box_candidate.all));
        else
          Tabs.supply_page_measure(item.children(i).tab_candidate.all, child_constraints,
            (minimum => (0, 0), preferred => (0, 0)));
        end if;
        inputs(i).measurement := Tabs.prepared_measurement(item.children(i).tab_candidate.all);
      elsif item.children(i).expander_candidate /= null then
        if stage /= Initial_Stage or else item.staged or else
          not inputs(i).visible or else
          Expanders.content_participates(item.children(i).expander_candidate.all) /=
            (item.children(i).expander_box_candidate /= null)
        then
          raise Program_Error with
            "Guiyom.Box.Prepared: invalid expanded navigation stage";
        end if;
        Expanders.prepare_title(item.children(i).expander_candidate.all);
        if item.children(i).expander_box_candidate /= null then
          prepare(item.children(i).expander_box_candidate.all);
          declare
            nested_constraints : constant Guiyom.Measure_Constraints :=
              Expanders.content_constraints
                (item.children(i).expander_candidate.all);
          begin
            prepare_measurement
              (item.children(i).expander_box_candidate.all, nested_constraints);
            prepare_publication
              (item.children(i).expander_box_candidate.all, nested_constraints);
          end;
          Expanders.supply_content_measure
            (item.children(i).expander_candidate.all,
             prepared_measurement(item.children(i).expander_box_candidate.all));
        else
          Expanders.supply_content_measure
            (item.children(i).expander_candidate.all,
             (minimum => (0, 0), preferred => (0, 0)));
        end if;
        inputs(i).measurement := Expanders.prepared_measurement
          (item.children(i).expander_candidate.all);
      elsif item.children(i).frame_candidate /= null then
        if item.children(i).frame_box_candidate /= null then
          if stage /= Initial_Stage or else item.staged or else
            not inputs(i).visible
          then
            raise Program_Error with
              "Guiyom.Box.Prepared: invalid Frame/Box stage";
          end if;
          prepare (item.children(i).frame_box_candidate.all);
          if not has_external_scroll(item.children(i).frame_box_candidate.all) then
            declare
              nested_constraints : constant Guiyom.Measure_Constraints :=
                Frames.box_child_constraints
                  (item.children(i).frame_candidate.all, child_constraints);
            begin
              prepare_measurement
                (item.children(i).frame_box_candidate.all, nested_constraints);
              prepare_publication
                (item.children(i).frame_box_candidate.all, nested_constraints);
            end;
          end if;
          Frames.prepare_box_child
            (item.children(i).frame_candidate.all,
             prepared_measurement
               (item.children(i).frame_box_candidate.all),
             child_constraints);
        elsif stage = Initial_Stage then
          Frames.prepare (item.children(i).frame_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Frames.prepare_measurement
                (item.children(i).frame_candidate.all, child_constraints);
            when Publication_Stage =>
              Frames.prepare_publication
                (item.children(i).frame_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Frames.prepared_measurement (item.children(i).frame_candidate.all);
        end if;
      elsif item.children(i).check_box_candidate /= null then
        if stage = Initial_Stage then
          Check_Boxes.prepare (item.children(i).check_box_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Check_Boxes.prepare_measurement
                (item.children(i).check_box_candidate.all, child_constraints);
            when Publication_Stage =>
              Check_Boxes.prepare_publication
                (item.children(i).check_box_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Check_Boxes.prepared_measurement (item.children(i).check_box_candidate.all);
        end if;
      elsif item.children(i).radio_button_candidate /= null then
        if stage = Initial_Stage then
          Radio_Buttons.prepare (item.children(i).radio_button_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Radio_Buttons.prepare_measurement
                (item.children(i).radio_button_candidate.all, child_constraints);
            when Publication_Stage =>
              Radio_Buttons.prepare_publication
                (item.children(i).radio_button_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Radio_Buttons.prepared_measurement (item.children(i).radio_button_candidate.all);
        end if;
      elsif item.children(i).combo_candidate /= null then
        if stage = Initial_Stage then
          Combos.prepare (item.children(i).combo_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Combos.prepare_measurement
                (item.children(i).combo_candidate.all, child_constraints);
            when Publication_Stage =>
              Combos.prepare_publication
                (item.children(i).combo_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Combos.prepared_measurement (item.children(i).combo_candidate.all);
        end if;
      elsif item.children(i).editor_candidate /= null then
        if stage = Initial_Stage then
          Editors.prepare (item.children(i).editor_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Editors.prepare_measurement
                (item.children(i).editor_candidate.all, child_constraints);
            when Publication_Stage =>
              Editors.prepare_publication
                (item.children(i).editor_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Editors.prepared_measurement (item.children(i).editor_candidate.all);
        end if;
      elsif item.children(i).field_candidate /= null then
        if stage = Initial_Stage then
          Fields.prepare (item.children(i).field_candidate.all);
        elsif inputs(i).visible then
          case stage is
            when Initial_Stage => null;
            when Measurement_Stage =>
              Fields.prepare_measurement
                (item.children(i).field_candidate.all, child_constraints);
            when Publication_Stage =>
              Fields.prepare_publication
                (item.children(i).field_candidate.all, child_constraints);
          end case;
        end if;
        if inputs(i).visible then
          inputs(i).measurement :=
            Fields.prepared_measurement (item.children(i).field_candidate.all);
        end if;
      elsif inputs(i).visible then
        case stage is
          when Initial_Stage =>
            Labels.prepare (item.children(i).candidate.all);
          when Measurement_Stage =>
            Labels.prepare_measurement
              (item.children(i).candidate.all, child_constraints);
          when Publication_Stage =>
            Labels.prepare_publication
              (item.children(i).candidate.all, child_constraints);
        end case;
        inputs(i).measurement :=
          Labels.prepared_measurement (item.children(i).candidate.all);
      end if;
    end loop;
    if item.visible then
      item.measurement := Guiyom.Widget.compose_measure_result
        (Planning.measure (item.parameters, inputs), item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else item.settlement_started then
      raise Program_Error with "Guiyom.Box.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    prepare_stage (item, Initial_Stage, item.constraints);
    if not item.staged and then not item.defer_allocation then
      set_allocation (item, item.allocation);
    end if;
  end prepare;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if not item.staged or else item.measurement_attempted or else
       item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid measurement stage";
    end if;
    item.measurement_attempted := True;
    prepare_stage (item, Measurement_Stage, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if not item.staged or else not item.measurement_attempted or else
       item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid publication stage";
    end if;
    item.publication_attempted := True;
    prepare_stage (item, Publication_Stage, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared_unpublished (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
    inputs : Planning.Child_Inputs (1 .. item.count);
  begin
    require_prepared_unpublished (item);
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Box.Prepared: allocation already attempted";
    end if;
    if item.measurement_only then
      raise Program_Error with "Guiyom.Box.Prepared: hidden page allocation";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Box.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    if item.visible then
      for i in inputs'Range loop
        inputs(i) :=
          (measurement => (minimum => (0, 0), preferred => (0, 0)),
           grow => item.children(i).grow, visible => item.children(i).visible);
        if inputs(i).visible then
          if item.children(i).box_candidate /= null then
            inputs(i).measurement :=
              prepared_measurement (item.children(i).box_candidate.all);
          elsif item.children(i).menu_item_candidate /= null then
            inputs(i).measurement := Menu_Items.prepared_measurement
              (item.children(i).menu_item_candidate.all);
          elsif item.children(i).menu_view_candidate /= null then
            inputs(i).measurement := Menu_Views.prepared_measurement
              (item.children(i).menu_view_candidate.all);
          elsif item.children(i).split_candidate /= null then
            inputs(i).measurement := Splits.prepared_measurement
              (item.children(i).split_candidate.all);
          elsif item.children(i).stack_candidate /= null then
            inputs(i).measurement := Stacks.prepared_measurement
              (item.children(i).stack_candidate.all);
          elsif item.children(i).external_scroll then
            if not item.children(i).scroll_measure_ready then
              raise Program_Error with "Guiyom.Box.Prepared: Scroll not measured";
            end if;
            inputs(i).measurement := item.children(i).scroll_measure;
          elsif item.children(i).external_menu then
            if not item.children(i).menu_measure_ready then
              raise Program_Error with "Guiyom.Box.Prepared: Menu not measured";
            end if;
            inputs(i).measurement := item.children(i).menu_measure;
          elsif item.children(i).external_form then
            if not item.children(i).form_measure_ready then
              raise Program_Error with "Guiyom.Box.Prepared: Form not measured";
            end if;
            inputs(i).measurement := item.children(i).form_measure;
          elsif item.children(i).grid_candidate /= null then
            inputs(i).measurement :=
              Grids.measured_grid (item.children(i).grid_candidate.all);
          elsif item.children(i).hyperlink_candidate /= null then
            inputs(i).measurement := Hyperlinks.prepared_measurement
              (item.children(i).hyperlink_candidate.all);
          elsif item.children(i).image_button_candidate /= null then
            inputs(i).measurement := Image_Buttons.prepared_measurement
              (item.children(i).image_button_candidate.all);
          elsif item.children(i).image_candidate /= null then
            inputs(i).measurement := Images.prepared_measurement
              (item.children(i).image_candidate.all);
          elsif item.children(i).flow_candidate /= null then
            inputs(i).measurement := Flows.prepared_measurement
              (item.children(i).flow_candidate.all);
          elsif item.children(i).scroll_bar_candidate /= null then
            inputs(i).measurement := Scroll_Bars.prepared_measurement
              (item.children(i).scroll_bar_candidate.all);
          elsif item.children(i).progress_bar_candidate /= null then
            inputs(i).measurement := Progress_Bars.prepared_measurement
              (item.children(i).progress_bar_candidate.all);
          elsif item.children(i).switch_candidate /= null then
            inputs(i).measurement := Switches.prepared_measurement
              (item.children(i).switch_candidate.all);
          elsif item.children(i).button_candidate /= null then
            inputs(i).measurement := Buttons.prepared_measurement
              (item.children(i).button_candidate.all);
          elsif item.children(i).drag_surface_candidate /= null then
            inputs(i).measurement := Drag_Surfaces.prepared_measurement
              (item.children(i).drag_surface_candidate.all);
          elsif item.children(i).tab_candidate /= null then
            inputs(i).measurement := Tabs.prepared_measurement
              (item.children(i).tab_candidate.all);
          elsif item.children(i).expander_candidate /= null then
            inputs(i).measurement := Expanders.prepared_measurement
              (item.children(i).expander_candidate.all);
          elsif item.children(i).frame_candidate /= null then
            inputs(i).measurement := Frames.prepared_measurement
              (item.children(i).frame_candidate.all);
          elsif item.children(i).check_box_candidate /= null then
            inputs(i).measurement := Check_Boxes.prepared_measurement
              (item.children(i).check_box_candidate.all);
          elsif item.children(i).radio_button_candidate /= null then
            inputs(i).measurement := Radio_Buttons.prepared_measurement
              (item.children(i).radio_button_candidate.all);
          elsif item.children(i).combo_candidate /= null then
            inputs(i).measurement := Combos.prepared_measurement
              (item.children(i).combo_candidate.all);
          elsif item.children(i).editor_candidate /= null then
            inputs(i).measurement := Editors.prepared_measurement
              (item.children(i).editor_candidate.all);
          elsif item.children(i).field_candidate /= null then
            inputs(i).measurement := Fields.prepared_measurement
              (item.children(i).field_candidate.all);
          else
            inputs(i).measurement :=
              Labels.prepared_measurement (item.children(i).candidate.all);
          end if;
        end if;
      end loop;
      declare
        rectangles : constant Planning.Rectangles :=
          Planning.arrange (item.parameters, inputs, allocation);
      begin
        for i in inputs'Range loop
          if inputs(i).visible then
            if item.children(i).box_candidate /= null then
              set_allocation
                (item.children(i).box_candidate.all, rectangles(i));
            elsif item.children(i).menu_item_candidate /= null then
              Menu_Items.set_allocation
                (item.children(i).menu_item_candidate.all, rectangles(i));
            elsif item.children(i).menu_view_candidate /= null then
              Menu_Views.set_allocation
                (item.children(i).menu_view_candidate.all, rectangles(i));
            elsif item.children(i).split_candidate /= null then
              Splits.set_allocation
                (item.children(i).split_candidate.all, rectangles(i));
            elsif item.children(i).stack_candidate /= null then
              Stacks.set_allocation
                (item.children(i).stack_candidate.all, rectangles(i));
            elsif item.children(i).external_scroll then
              item.children(i).scroll_allocation := rectangles(i);
              item.children(i).scroll_allocation_ready := True;
            elsif item.children(i).external_menu then
              item.children(i).menu_allocation := rectangles(i);
              item.children(i).menu_allocation_ready := True;
            elsif item.children(i).external_form then
              item.children(i).form_allocation := rectangles(i);
              item.children(i).form_allocation_ready := True;
            elsif item.children(i).grid_candidate /= null then
              Grids.set_allocation
                (item.children(i).grid_candidate.all, rectangles(i));
              Grids.prepare_cell_allocations
                (item.children(i).grid_candidate.all);
            elsif item.children(i).hyperlink_candidate /= null then
              Hyperlinks.set_allocation
                (item.children(i).hyperlink_candidate.all, rectangles(i));
            elsif item.children(i).image_button_candidate /= null then
              Image_Buttons.set_allocation
                (item.children(i).image_button_candidate.all, rectangles(i));
            elsif item.children(i).image_candidate /= null then
              Images.set_allocation
                (item.children(i).image_candidate.all, rectangles(i));
            elsif item.children(i).flow_candidate /= null then
              Flows.set_allocation
                (item.children(i).flow_candidate.all, rectangles(i));
            elsif item.children(i).scroll_bar_candidate /= null then
              Scroll_Bars.set_allocation
                (item.children(i).scroll_bar_candidate.all, rectangles(i));
            elsif item.children(i).progress_bar_candidate /= null then
              Progress_Bars.set_allocation
                (item.children(i).progress_bar_candidate.all, rectangles(i));
            elsif item.children(i).switch_candidate /= null then
              Switches.set_allocation
                (item.children(i).switch_candidate.all, rectangles(i));
            elsif item.children(i).button_candidate /= null then
              Buttons.set_allocation
                (item.children(i).button_candidate.all, rectangles(i));
            elsif item.children(i).drag_surface_candidate /= null then
              Drag_Surfaces.set_allocation
                (item.children(i).drag_surface_candidate.all, rectangles(i));
            elsif item.children(i).tab_candidate /= null then
              Tabs.set_allocation
                (item.children(i).tab_candidate.all, rectangles(i));
              if item.children(i).tab_box_candidate /= null then
                set_allocation
                  (item.children(i).tab_box_candidate.all,
                   Tabs.page_allocation
                     (item.children(i).tab_candidate.all));
              end if;
            elsif item.children(i).expander_candidate /= null then
              Expanders.set_allocation
                (item.children(i).expander_candidate.all, rectangles(i));
              if item.children(i).expander_box_candidate /= null then
                set_allocation
                  (item.children(i).expander_box_candidate.all,
                   Expanders.content_allocation
                     (item.children(i).expander_candidate.all));
              end if;
            elsif item.children(i).frame_candidate /= null then
              Frames.set_allocation
                (item.children(i).frame_candidate.all, rectangles(i));
              if item.children(i).frame_box_candidate /= null then
                set_allocation
                  (item.children(i).frame_box_candidate.all,
                   Frames.allocated_box_child
                     (item.children(i).frame_candidate.all));
              end if;
            elsif item.children(i).check_box_candidate /= null then
              Check_Boxes.set_allocation
                (item.children(i).check_box_candidate.all, rectangles(i));
            elsif item.children(i).radio_button_candidate /= null then
              Radio_Buttons.set_allocation
                (item.children(i).radio_button_candidate.all, rectangles(i));
            elsif item.children(i).combo_candidate /= null then
              Combos.set_allocation
                (item.children(i).combo_candidate.all, rectangles(i));
            elsif item.children(i).editor_candidate /= null then
              Editors.set_allocation
                (item.children(i).editor_candidate.all, rectangles(i));
            elsif item.children(i).field_candidate /= null then
              Fields.set_allocation
                (item.children(i).field_candidate.all, rectangles(i));
            else
              Labels.set_allocation
                (item.children(i).candidate.all, rectangles(i));
            end if;
          end if;
        end loop;
      end;
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    effectively_visible : Boolean;
  begin
    if not item.prepared or else item.widget = null or else
       item.settlement_started
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.widget.reclaim_requested and then
        item.widget.parent = item.parent and then
        item.widget.layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        (not item.menu_page_scope or else menu_scope_supported_locked(item.widget)) and then
        (not item.measurement_only or else
         (Guiyom.Widget.prepared_visibility_locked
            (item.widget.all, item.boundary, item.generation,
             Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          and then not effectively_visible))
        and then Natural(item.widget.children.length) = item.count;
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        for i in 1 .. item.count loop
          if item.widget.children(i) /= item.children(i).widget or else
            item.children(i).widget.layout_input_revision /=
              item.children(i).revision or else
            item.children(i).revision = Interfaces.Unsigned_64'Last or else
            item.children(i).widget.lifecycle_state /=
              Guiyom.Protocol.Widget_Lifecycle.Alive or else
            item.children(i).widget.reclaim_requested or else
            item.children(i).widget.parent /=
              Guiyom.Widget.Widget_Access(item.widget)
          then
            current := False;
            exit;
          end if;
          if item.children(i).box_candidate /= null and then
            not is_current_locked (item.children(i).box_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).menu_item_candidate /= null and then
            not Menu_Items.is_current_locked
              (item.children(i).menu_item_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).menu_view_candidate /= null and then
            not Menu_Views.is_current_locked
              (item.children(i).menu_view_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).split_candidate /= null and then
            not Splits.is_current_locked
              (item.children(i).split_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).stack_candidate /= null and then
            not Stacks.is_current_locked
              (item.children(i).stack_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).external_scroll and then
            (not item.children(i).scroll_measure_ready or else
             (not item.measurement_only and then
              not item.children(i).scroll_allocation_ready))
          then
            current := False;
            exit;
          end if;
          if item.children(i).external_menu and then
            (not item.children(i).menu_measure_ready or else
             not item.children(i).menu_allocation_ready)
          then
            current := False;
            exit;
          end if;
          if item.children(i).external_form and then
            (not item.children(i).form_measure_ready or else
             (if item.measurement_only then item.children(i).form_allocation_ready
              else not item.children(i).form_allocation_ready))
          then
            current := False;
            exit;
          end if;
          if item.children(i).grid_candidate /= null and then
            not Grids.is_publishable_locked
              (item.children(i).grid_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).hyperlink_candidate /= null and then
            not Hyperlinks.is_current_locked
              (item.children(i).hyperlink_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).image_button_candidate /= null and then
            not Image_Buttons.is_current_locked (item.children(i).image_button_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).image_candidate /= null and then
            not Images.is_current_locked (item.children(i).image_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).flow_candidate /= null and then
            not Flows.is_current_locked (item.children(i).flow_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).scroll_bar_candidate /= null and then
            not Scroll_Bars.is_current_locked (item.children(i).scroll_bar_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).progress_bar_candidate /= null and then
            not Progress_Bars.is_current_locked (item.children(i).progress_bar_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).switch_candidate /= null and then
            not Switches.is_current_locked (item.children(i).switch_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).button_candidate /= null and then
            not Buttons.is_current_locked (item.children(i).button_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).drag_surface_candidate /= null and then
            not Drag_Surfaces.is_current_locked (item.children(i).drag_surface_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).tab_candidate /= null and then
            (not Tabs.is_current_locked
               (item.children(i).tab_candidate.all) or else
             Tabs.page_participates(item.children(i).tab_candidate.all) /=
               (item.children(i).tab_box_candidate /= null) or else
             (item.children(i).tab_box_candidate /= null and then
              not is_current_locked
                (item.children(i).tab_box_candidate.all)))
          then
            current := False;
            exit;
          end if;
          if item.children(i).expander_candidate /= null and then
            (not Expanders.is_current_locked
               (item.children(i).expander_candidate.all) or else
             Expanders.content_participates(item.children(i).expander_candidate.all) /=
               (item.children(i).expander_box_candidate /= null) or else
             (item.children(i).expander_box_candidate /= null and then
              not is_current_locked
                (item.children(i).expander_box_candidate.all)))
          then
            current := False;
            exit;
          end if;
          if item.children(i).frame_candidate /= null and then
            (not Frames.is_current_locked
               (item.children(i).frame_candidate.all) or else
             (item.children(i).frame_box_candidate /= null and then
              not is_current_locked
                (item.children(i).frame_box_candidate.all)))
          then
            current := False;
            exit;
          end if;
          if item.children(i).check_box_candidate /= null and then
            not Check_Boxes.is_current_locked (item.children(i).check_box_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).radio_button_candidate /= null and then
            not Radio_Buttons.is_current_locked (item.children(i).radio_button_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).combo_candidate /= null and then
            not Combos.is_current_locked (item.children(i).combo_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).editor_candidate /= null and then
            not Editors.is_current_locked (item.children(i).editor_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).field_candidate /= null and then
            not Fields.is_current_locked (item.children(i).field_candidate.all)
          then
            current := False;
            exit;
          end if;
          if item.children(i).candidate /= null and then
            not Labels.is_current_locked (item.children(i).candidate.all)
          then
            current := False;
            exit;
          end if;
        end loop;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  function has_external_scroll (item : Candidate) return Boolean is
  begin
    for i in 1 .. item.count loop
      if item.children(i).external_scroll or else
        (item.children(i).box_candidate /= null and then
         has_external_scroll(item.children(i).box_candidate.all)) or else
        (item.children(i).frame_box_candidate /= null and then
         has_external_scroll(item.children(i).frame_box_candidate.all)) or else
        (item.children(i).stack_candidate /= null and then
         Stacks.has_external_scroll(item.children(i).stack_candidate.all))
      then
        return True;
      end if;
    end loop;
    return False;
  end has_external_scroll;

  function guarded_publication_ready (item : Candidate) return Boolean is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
      item.settlement_started or else
      (if item.measurement_only then item.allocation_attempted
       else item.visible and then not item.allocation_ready) or else
      (has_external_scroll(item) and then not item.guarded_shape)
    then return False; end if;
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if not (item.visible and then slot.visible) then
          null;
        elsif slot.box_candidate /= null then
          if not guarded_publication_ready(slot.box_candidate.all) then
            return False;
          end if;
        elsif slot.stack_candidate /= null then
          if (item.measurement_only and then item.staged) or else
            not Stacks.guarded_publication_ready(slot.stack_candidate.all)
          then
            return False;
          end if;
        elsif slot.grid_candidate /= null then
          -- Full pre-axis currentness already checked Grid.is_publishable.
          -- Never acquire child authority from this scalar guarded path.
          if item.measurement_only and then item.staged then return False; end if;
        elsif slot.menu_item_candidate /= null or else slot.menu_view_candidate /= null then
          -- Full child currentness before axes proves prepared/unpublished and
          -- ordinary allocation. Private unique ownership preserves that proof.
          -- Do not acquire Menu/Label authority from this scalar guarded path.
          if item.staged then return False; end if;
        elsif slot.tab_candidate /= null then
          if item.staged or else not Tabs.guarded_publication_ready(slot.tab_candidate.all)
          then return False; end if;
        elsif slot.expander_candidate /= null then
          -- Full owner currentness preceded the axis guard. This path reads
          -- only private scalar readiness, never child authority or callbacks.
          if item.staged then return False; end if;
        elsif slot.split_candidate /= null then
          -- Split preparation succeeds only in Initial, non-staged mode.
          -- Full currentness and parent allocation precede this scalar check.
          if item.staged then return False; end if;
        elsif slot.flow_candidate /= null then
          if item.staged or else not item.defer_allocation or else
            not Flows.publication_ready(slot.flow_candidate.all)
          then return False; end if;
        elsif slot.drag_surface_candidate /= null then
          if not Drag_Surfaces.guarded_publication_ready(slot.drag_surface_candidate.all)
          then return False; end if;
        elsif slot.editor_candidate /= null then
          if not Editors.guarded_publication_ready(slot.editor_candidate.all)
          then return False; end if;
        elsif slot.external_form then
          if item.staged or else not slot.form_measure_ready or else
            (if item.measurement_only then slot.form_allocation_ready
             else not slot.form_allocation_ready)
          then return False; end if;
        elsif slot.external_scroll then
          if not slot.scroll_measure_ready then return False; end if;
        elsif item.measurement_only and then
          slot.scroll_bar_candidate = null and then
          slot.progress_bar_candidate = null and then
          slot.button_candidate = null and then
          slot.drag_surface_candidate = null and then
          slot.hyperlink_candidate = null and then
          slot.combo_candidate = null and then
          slot.check_box_candidate = null and then
          slot.radio_button_candidate = null and then
          slot.switch_candidate = null and then
          slot.image_candidate = null and then
          slot.flow_candidate = null and then
          slot.image_button_candidate = null and then
          slot.frame_candidate = null and then
          slot.field_candidate = null and then slot.editor_candidate = null and then slot.candidate = null
        then return False;
        end if;
        if slot.frame_box_candidate /= null and then
          not guarded_publication_ready(slot.frame_box_candidate.all)
        then return False; end if;
        if slot.tab_box_candidate /= null and then
          not guarded_publication_ready(slot.tab_box_candidate.all)
        then return False; end if;
        if slot.expander_box_candidate /= null and then
          not guarded_publication_ready(slot.expander_box_candidate.all)
        then return False; end if;
      end;
    end loop;
    return True;
  end guarded_publication_ready;

  procedure publish_impl_locked
    (item : in out Candidate; guarded_scroll : Boolean) is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
       item.measurement_only or else
       (item.visible and then not item.allocation_ready) or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid publication";
    end if;
    -- This borrowed scalar slot does not authorize partial root commits.
    -- The Window must first own and validate Scroll, its axis batch, and all
    -- sibling candidates; the ordinary Box publisher must refuse *before*
    -- writing even its first child.
    if guarded_scroll then
      if not guarded_publication_ready(item) then
        raise Program_Error with
          "Guiyom.Box.Prepared: invalid guarded Scroll ancestor";
      end if;
    elsif has_external_scroll(item) then
      raise Program_Error with
        "Guiyom.Box.Prepared: nested Scroll awaits Window root commit";
    end if;
    item.widget.menu_column_publication_valid := False;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null then
        publish_impl_locked
          (item.children(i).box_candidate.all,
           guarded_scroll and then
             has_external_scroll(item.children(i).box_candidate.all));
      end if;
      if item.children(i).grid_candidate /= null then
        Grids.publish_locked (item.children(i).grid_candidate.all);
      end if;
      if item.children(i).stack_candidate /= null then
        if guarded_scroll and then Stacks.has_external_scroll
          (item.children(i).stack_candidate.all)
        then
          Stacks.publish_guarded_scroll_row_locked
            (item.children(i).stack_candidate.all);
        else
          Stacks.publish_locked (item.children(i).stack_candidate.all);
        end if;
      end if;
      if item.children(i).menu_item_candidate /= null then
        Menu_Items.publish_locked (item.children(i).menu_item_candidate.all);
      end if;
      if item.children(i).menu_view_candidate /= null then
        Menu_Views.publish_locked (item.children(i).menu_view_candidate.all);
      end if;
      if item.children(i).split_candidate /= null then
        Splits.publish_locked (item.children(i).split_candidate.all);
      end if;
      if item.children(i).candidate /= null then
        Labels.publish_locked (item.children(i).candidate.all);
      end if;
      if item.children(i).hyperlink_candidate /= null then
        Hyperlinks.publish_locked (item.children(i).hyperlink_candidate.all);
      end if;
      if item.children(i).image_button_candidate /= null then
        Image_Buttons.publish_locked (item.children(i).image_button_candidate.all);
      end if;
      if item.children(i).image_candidate /= null then
        Images.publish_locked (item.children(i).image_candidate.all);
      end if;
      if item.children(i).flow_candidate /= null then
        Flows.publish_locked (item.children(i).flow_candidate.all);
      end if;
      if item.children(i).scroll_bar_candidate /= null then
        Scroll_Bars.publish_locked (item.children(i).scroll_bar_candidate.all);
      end if;
      if item.children(i).progress_bar_candidate /= null then
        Progress_Bars.publish_locked (item.children(i).progress_bar_candidate.all);
      end if;
      if item.children(i).switch_candidate /= null then
        Switches.publish_locked (item.children(i).switch_candidate.all);
      end if;
      if item.children(i).button_candidate /= null then
        Buttons.publish_locked (item.children(i).button_candidate.all);
      end if;
      if item.children(i).drag_surface_candidate /= null then
        Drag_Surfaces.publish_locked (item.children(i).drag_surface_candidate.all);
      end if;
      if item.children(i).tab_candidate /= null then
        if item.children(i).tab_box_candidate /= null then
          publish_locked(item.children(i).tab_box_candidate.all);
        end if;
        Tabs.publish_locked(item.children(i).tab_candidate.all);
      end if;
      if item.children(i).expander_candidate /= null then
        if item.children(i).expander_box_candidate /= null then
          publish_locked(item.children(i).expander_box_candidate.all);
        end if;
        Expanders.publish_locked(item.children(i).expander_candidate.all);
      end if;
      if item.children(i).frame_candidate /= null then
        if item.children(i).frame_box_candidate /= null then
          publish_impl_locked
            (item.children(i).frame_box_candidate.all,
             guarded_scroll and then
               has_external_scroll(item.children(i).frame_box_candidate.all));
        end if;
        Frames.publish_locked (item.children(i).frame_candidate.all);
      end if;
      if item.children(i).check_box_candidate /= null then
        Check_Boxes.publish_locked (item.children(i).check_box_candidate.all);
      end if;
      if item.children(i).radio_button_candidate /= null then
        Radio_Buttons.publish_locked (item.children(i).radio_button_candidate.all);
      end if;
      if item.children(i).combo_candidate /= null then
        Combos.publish_locked (item.children(i).combo_candidate.all);
      end if;
      if item.children(i).editor_candidate /= null then
        Editors.publish_locked (item.children(i).editor_candidate.all);
      end if;
      if item.children(i).field_candidate /= null then
        Fields.publish_locked (item.children(i).field_candidate.all);
      end if;
      item.widget.prepared_child_revisions(i) := item.children(i).revision;
    end loop;
    if item.visible then
      item.widget.measure_result := item.measurement;
      Guiyom.Widget.commit_geometry
        (Guiyom.Widget.Object(item.widget.all), item.allocation);
    end if;
    item.widget.prepared_child_count := item.count;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_cache_valid := True;
    item.widget.prepared_measurement_only_valid := False;
    item.published := True;
  end publish_impl_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    publish_impl_locked (item, False);
  end publish_locked;

  procedure publish_stack_measurement_impl_locked
    (item : in out Candidate; guarded_scroll : Boolean)
  is
  begin
    if not item.prepared or else not item.measurement_only or else
      item.published or else item.widget = null or else
      item.allocation_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Box.Prepared: invalid hidden Stack page";
    end if;
    if guarded_scroll and then not guarded_publication_ready(item) then
      raise Program_Error with "Guiyom.Box.Prepared: hidden Scroll not ready";
    end if;
    if has_external_scroll(item) and then not guarded_scroll then
      raise Program_Error with
        "Guiyom.Box.Prepared: hidden Scroll awaits Window axis batch";
    end if;
    item.widget.menu_column_publication_valid := False;
    for i in 1 .. item.count loop
      if not (item.visible and then item.children(i).visible) then
        -- This slot deliberately owns no child candidate. Preserve its old
        -- child state while still recording the direct revision below.
        null;
      elsif item.children(i).box_candidate /= null then
        publish_stack_measurement_impl_locked
          (item.children(i).box_candidate.all, guarded_scroll);
      elsif item.children(i).external_form then
        -- View already published its uniquely owned Form measurement.
        null;
      elsif item.children(i).external_scroll and then guarded_scroll then
        -- Window publishes the hidden Viewport/Label measurement separately.
        -- This borrowed slot may never change Geometry or Context axes.
        null;
      elsif item.children(i).scroll_bar_candidate /= null then
        -- Intrinsic Bar publication never configures a Context. Only an
        -- actual external View bridge requires the enclosing axis batch.
        Scroll_Bars.publish_measurement_locked
          (item.children(i).scroll_bar_candidate.all);
      elsif item.children(i).progress_bar_candidate /= null then
        Progress_Bars.publish_measurement_locked
          (item.children(i).progress_bar_candidate.all);
      elsif item.children(i).button_candidate /= null then
        Buttons.publish_locked(item.children(i).button_candidate.all);
      elsif item.children(i).drag_surface_candidate /= null then
        Drag_Surfaces.publish_locked(item.children(i).drag_surface_candidate.all);
      elsif item.children(i).hyperlink_candidate /= null then
        Hyperlinks.publish_locked(item.children(i).hyperlink_candidate.all);
      elsif item.children(i).combo_candidate /= null then
        Combos.publish_locked(item.children(i).combo_candidate.all);
      elsif item.children(i).check_box_candidate /= null then
        Check_Boxes.publish_locked(item.children(i).check_box_candidate.all);
      elsif item.children(i).radio_button_candidate /= null then
        Radio_Buttons.publish_locked(item.children(i).radio_button_candidate.all);
      elsif item.children(i).switch_candidate /= null then
        Switches.publish_locked(item.children(i).switch_candidate.all);
      elsif item.children(i).image_candidate /= null then
        Images.publish_locked(item.children(i).image_candidate.all);
      elsif item.children(i).stack_candidate /= null then
        Stacks.publish_locked(item.children(i).stack_candidate.all);
      elsif item.children(i).grid_candidate /= null then
        Grids.publish_locked(item.children(i).grid_candidate.all);
      elsif item.children(i).menu_item_candidate /= null then
        Menu_Items.publish_locked(item.children(i).menu_item_candidate.all);
      elsif item.children(i).menu_view_candidate /= null then
        Menu_Views.publish_locked(item.children(i).menu_view_candidate.all);
      elsif item.children(i).split_candidate /= null then
        Splits.publish_locked(item.children(i).split_candidate.all);
      elsif item.children(i).flow_candidate /= null then
        Flows.publish_locked(item.children(i).flow_candidate.all);
      elsif item.children(i).image_button_candidate /= null then
        Image_Buttons.publish_locked(item.children(i).image_button_candidate.all);
      elsif item.children(i).tab_candidate /= null then
        if item.children(i).tab_box_candidate /= null then
          publish_stack_measurement_impl_locked
            (item.children(i).tab_box_candidate.all, guarded_scroll => False);
        end if;
        Tabs.publish_locked(item.children(i).tab_candidate.all);
      elsif item.children(i).expander_candidate /= null then
        if item.children(i).expander_box_candidate /= null then
          publish_stack_measurement_impl_locked
            (item.children(i).expander_box_candidate.all, guarded_scroll => False);
        end if;
        Expanders.publish_locked(item.children(i).expander_candidate.all);
      elsif item.children(i).frame_candidate /= null then
        if item.children(i).frame_box_candidate /= null then
          -- Window validated the borrowed external owner before this batch.
          publish_stack_measurement_impl_locked
            (item.children(i).frame_box_candidate.all,
             guarded_scroll => guarded_scroll and then
               has_external_scroll(item.children(i).frame_box_candidate.all));
        end if;
        Frames.publish_locked(item.children(i).frame_candidate.all);
      elsif item.children(i).editor_candidate /= null then
        Editors.publish_measurement_locked(item.children(i).editor_candidate.all);
      elsif item.children(i).field_candidate /= null then
        Fields.publish_locked(item.children(i).field_candidate.all);
      elsif item.children(i).candidate /= null then
        Labels.publish_measurement_locked(item.children(i).candidate.all);
      else
        raise Program_Error with
          "Guiyom.Box.Prepared: missing hidden Stack descendant";
      end if;
      item.widget.prepared_child_revisions(i) := item.children(i).revision;
    end loop;
    item.widget.measure_result := item.measurement;
    item.widget.prepared_child_count := item.count;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_cache_valid := False;
    item.widget.prepared_measurement_only_valid := True;
    item.published := True;
  end publish_stack_measurement_impl_locked;

  procedure publish_stack_measurement_locked (item : in out Candidate) is
  begin
    publish_stack_measurement_impl_locked(item, guarded_scroll => False);
  end publish_stack_measurement_locked;

  procedure publish_guarded_stack_measurement_locked
    (item : in out Candidate) is
  begin
    publish_stack_measurement_impl_locked(item, guarded_scroll => True);
  end publish_guarded_stack_measurement_locked;

  function intrinsic_cache_current_locked
    (self : not null Box_Access;
     stack, boundary : not null Guiyom.Widget.Widget_Access;
     root_hidden, allow_nested_box, allow_page_scroll : Boolean;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean
  is
    sibling_field_scope : constant Boolean :=
      complete_root_qualified and then not allow_direct_tab;
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    effectively_visible : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_measurement_only_valid and then
        not self.prepared_cache_valid and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then
        Guiyom.Widget.prepared_visibility_locked
          (self.all, boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
        and then not effectively_visible and then
        (if root_hidden then not self.is_visible else self.is_visible) and then
        self.parent = stack and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        self.prepared_child_count <= MAX_PREPARED_CHILDREN and then
        self.children.length =
          Ada.Containers.Count_Type(self.prepared_child_count) and then
        (self.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
         self.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag) and then
        (not allow_menu_page or else menu_scope_supported_locked(self));
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. self.prepared_child_count loop
          declare
            leaf : constant Guiyom.Widget.Widget_Access := self.children(i);
          begin
            if leaf = null or else
              leaf.parent /= Guiyom.Widget.Widget_Access(self) or else
              leaf.layout_input_revision = Interfaces.Unsigned_64'Last or else
              leaf.layout_input_revision /= self.prepared_child_revisions(i)
            then current := False; exit; end if;
            if leaf.all'Tag = Guiyom.Widget.Tab_View.Object'Tag and then
              (not allow_direct_tab or else not tab_content_topology_supported_locked
                (leaf, boundary, complete_root_qualified))
            then current := False; exit; end if;
            if not editor_scope_supported_locked(self, leaf, allow_editor_frame, allow_text_editor)
            then current := False; exit; end if;
            if not list_scope_supported_locked(self, leaf, allow_page_scroll)
            then current := False; exit; end if;
            if not child_field_scope_supported_locked
              (leaf, boundary, not leaf.is_visible, allow_nested_box,
               allow_nested_box, allow_direct_expander,
               sibling_field_scope)
            then current := False; exit; end if;
            if leaf.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag and then
              not Drag_Surfaces.topology_supported_locked
                (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(leaf))
            then current := False; exit; end if;
            if not intrinsic_child_kind_supported_locked
              (leaf, allow_nested_box, allow_page_scroll, allow_flow, allow_direct_split, allow_menu_page, allow_direct_grid, allow_direct_stack, allow_external_form, allow_direct_expander, allow_text_editor, allow_direct_tab)
            then current := False; exit;
            elsif not leaf.is_visible then
              -- Fresh whole-tree admission still covers inactive descendants;
              -- no child intrinsic cache was published for this direct slot.
              null;
            elsif leaf.all'Tag = Guiyom.Widget.Tab_View.Object'Tag then
              if not Tabs.cache_current_locked
                (Guiyom.Widget.Tab_View.Tab_View_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => True, measurement_only => True)
              then current := False; exit; end if;
              declare
                selected : constant Natural :=
                  Guiyom.Widget.Tab_View.Tab_View_Access(leaf).get_selected_index;
              begin
                if selected /= 0 and then not intrinsic_cache_current_locked
                  (Box_Access(leaf.children(selected)), leaf, boundary,
                   root_hidden => False, allow_nested_box => False,
                   allow_page_scroll => False,
                   complete_root_qualified => complete_root_qualified,
                   published_root_revision => published_root_revision)
                then current := False; exit; end if;
              end;
            elsif leaf.all'Tag = Guiyom.Widget.Expander.Object'Tag then
              if not Expanders.cache_current_locked
                (Guiyom.Widget.Expander.Expander_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True) or else
                (Guiyom.Widget.Expander.Expander_Access(leaf).is_expanded and then
                 not intrinsic_cache_current_locked
                   (Box_Access(leaf.children(2)), leaf, boundary,
                    root_hidden => False, allow_nested_box => False,
                    allow_page_scroll => False,
                    complete_root_qualified => sibling_field_scope,
                    published_root_revision => published_root_revision))
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
              -- External owner separately proves its complete mode cache.
              null;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag then
              if not Stacks.cache_current_locked
                (Guiyom.Widget.Layout.Stack.Stack_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 allow_page_scroll => False, measurement_only => True,
                 published_root_revision => published_root_revision)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Grid.Object'Tag then
              if not Grids.cache_current_locked
                (Guiyom.Widget.Layout.Grid.Grid_Access(leaf),
                 expected_parent => Guiyom.Widget.Widget_Access(self),
                 boundary => boundary, position => i,
                 sibling_count => self.prepared_child_count,
                 measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag then
              if not allow_menu_page or else not Menu_Items.cache_current_locked
                (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Menu_View.Object'Tag then
              if not allow_menu_page or else not Menu_Views.cache_current_locked
                (Guiyom.Widget.Menu_View.Menu_View_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Split_Pane.Object'Tag then
              if not Splits.cache_current_locked
                (Guiyom.Widget.Split_Pane.Split_Pane_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Button.Object'Tag then
              if not Buttons.cache_current_locked
                (Guiyom.Widget.Button.Button_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag then
              if not Drag_Surfaces.cache_current_locked
                (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag or else
              leaf.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag
            then
              if not intrinsic_cache_current_locked
                (Box_Access(leaf), Guiyom.Widget.Widget_Access(self),
                 boundary, root_hidden => False, allow_nested_box => False, allow_flow => False,
                 allow_menu_page => allow_menu_page and then
                   leaf.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
                   menu_preview_row_shape_locked(Box_Access(leaf)),
                 allow_direct_split => False, allow_direct_grid => False, allow_direct_stack => False,
                 allow_page_scroll => allow_page_scroll,
                    complete_root_qualified => sibling_field_scope,
                    published_root_revision => published_root_revision)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.List_View.Object'Tag then
              if not Lists.cache_current_locked
                (Guiyom.Widget.List_View.List_View_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => True, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
              -- Window independently validates the Viewport, Label and axes.
              if not allow_page_scroll or else i /= 1
                or else self.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag
                or else self.prepared_child_count /= 2
                or else (root_hidden and then not stack_scroll_row_shape_locked(self))
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Scroll_Bar.Object'Tag then
              if not Scroll_Bars.measurement_cache_current_locked
                  (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(leaf),
                   Guiyom.Widget.Widget_Access(self), boundary)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Progress_Bar.Object'Tag then
              if not Progress_Bars.measurement_cache_current_locked
                  (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(leaf),
                   Guiyom.Widget.Widget_Access(self), boundary)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Combo_Box.Object'Tag then
              if not Combos.cache_current_locked
                (Guiyom.Widget.Combo_Box.Combo_Box_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Check_Box.Object'Tag then
              if not Check_Boxes.cache_current_locked
                (Guiyom.Widget.Check_Box.Check_Box_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Radio_Button.Object'Tag then
              if not Radio_Buttons.cache_current_locked
                (Guiyom.Widget.Radio_Button.Radio_Button_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Switch.Object'Tag then
              if not Switches.cache_current_locked
                (Guiyom.Widget.Switch.Switch_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag then
              if not Flows.cache_current_locked
                (Guiyom.Widget.Layout.Flow.Flow_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Image.Object'Tag then
              if not Images.cache_current_locked
                (Guiyom.Widget.Image.Image_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Image_Button.Object'Tag then
              if not Image_Buttons.cache_current_locked
                (Guiyom.Widget.Image_Button.Image_Button_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Frame.Object'Tag then
              declare
                has_box : constant Boolean :=
                  leaf.children.length = 1 and then
                  (leaf.children(1).all'Tag =
                     Guiyom.Widget.Layout.Row.Object'Tag or else
                   leaf.children(1).all'Tag =
                     Guiyom.Widget.Layout.Column.Object'Tag);
              begin
                if (has_box and then not allow_nested_box) or else
                  not Frames.cache_current_locked
                    (Guiyom.Widget.Frame.Frame_Access(leaf),
                     Guiyom.Widget.Widget_Access(self), boundary,
                     ancestor_visible => False, allow_box_child => has_box,
                     measurement_only => True) or else
                  (has_box and then
                   not intrinsic_cache_current_locked
                     (Box_Access(leaf.children(1)), leaf, boundary,
                      root_hidden => False, allow_nested_box => False, allow_flow => False, allow_direct_split => False, allow_direct_grid => False, allow_direct_stack => False,
                      allow_page_scroll => allow_page_scroll and then
                        list_frame_row_shape_locked(Box_Access(leaf.children(1))),
                    complete_root_qualified => sibling_field_scope,
                      allow_text_editor => allow_editor_frame and then
                        text_editor_content_shape_locked(Box_Access(leaf.children(1))),
                      published_root_revision => published_root_revision))
                then current := False; exit; end if;
              end;
            elsif leaf.all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
              if not Editors.layout_postcondition_current_locked
                (Guiyom.Widget.Text_Editor.Text_Editor_Access(leaf),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => True, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Text_Field.Object'Tag then
              if not (if published_root_revision = null then
                  Fields.cache_current_locked (Guiyom.Widget.Text_Field.Text_Field_Access(leaf))
                else
                  Fields.geometry_cache_current_locked
                    (Guiyom.Widget.Text_Field.Text_Field_Access(leaf), boundary,
                     published_root_revision))
              then current := False; exit; end if;
            elsif leaf.all'Tag = Guiyom.Widget.Hyperlink.Object'Tag then
              if not Hyperlinks.cache_current_locked
                  (Guiyom.Widget.Hyperlink.Hyperlink_Access(leaf),
                   Guiyom.Widget.Widget_Access(self), boundary,
                   ancestor_visible => False, measurement_only => True)
              then current := False; exit; end if;
            elsif leaf.all'Tag /= Guiyom.Widget.Label.Object'Tag or else
              not leaf.children.is_empty or else
              not Labels.measurement_cache_current_locked
                (Guiyom.Widget.Label.Label_Access(leaf))
            then current := False; exit;
            end if;
          end;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end intrinsic_cache_current_locked;

  function stack_measurement_cache_current_locked
    (self : not null Box_Access;
     stack, boundary : not null Guiyom.Widget.Widget_Access;
     root_hidden : Boolean := True;
     allow_page_scroll : Boolean := False;
     allow_flow : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_direct_grid : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_direct_tab : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean
  is
  begin
    -- The existing Stack caller has already checked its known-page topology
    -- under this uninterrupted root LCBS. Direct owners owe the same fresh
    -- bounded intrinsic-subtree admission; this cache does not admit a page.
    return intrinsic_cache_current_locked
      (self, stack, boundary, root_hidden,
       allow_nested_box => root_hidden, allow_page_scroll => allow_page_scroll,
       allow_flow => allow_flow, allow_direct_split => allow_direct_split,
         allow_direct_grid => allow_direct_grid, allow_direct_stack => allow_direct_stack,
       allow_editor_frame => allow_editor_frame,
       allow_direct_expander => allow_direct_expander,
       allow_direct_tab => allow_direct_tab,
       complete_root_qualified => complete_root_qualified,
       published_root_revision => published_root_revision);
  end stack_measurement_cache_current_locked;

  function scroll_content_measurement_cache_current_locked
    (self : not null Box_Access;
     viewport, boundary : not null Guiyom.Widget.Widget_Access;
     allow_generic_content : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_expander : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    effectively_visible : Boolean;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if allow_generic_content then
      -- Complete current subtree authority and capability precede this call;
      -- unlike the Stack root wrapper, this visible content permits one Box.
      return self.is_visible and then
        stack_page_topology_supported_locked(self, allow_flow => True, allow_direct_split => True, allow_menu_page => menu_page_shape_locked(self), allow_direct_grid => True, allow_direct_stack => True, allow_external_form => allow_external_form, allow_direct_expander => allow_direct_expander, complete_root_qualified => True) and then
        intrinsic_cache_current_locked
          (self, viewport, boundary, root_hidden => False,
           allow_nested_box => True, allow_page_scroll => False, allow_flow => True, allow_direct_split => True, allow_menu_page => menu_page_shape_locked(self), allow_direct_grid => True, allow_direct_stack => True, allow_external_form => allow_external_form, allow_direct_expander => allow_direct_expander, complete_root_qualified => True,
              published_root_revision => published_root_revision);
    end if;
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_measurement_only_valid and then
        not self.prepared_cache_valid and then
        self.parent = viewport and then self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        flat_labels_shape_locked(Guiyom.Widget.Widget_Access(self)) and then
        Natural(self.children.length) = self.prepared_child_count and then
        Guiyom.Widget.prepared_visibility_locked
          (self.all, boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
        and then not effectively_visible;
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. self.prepared_child_count loop
          if self.children(i).parent /= Guiyom.Widget.Widget_Access(self) or else
            self.children(i).layout_input_revision /= self.prepared_child_revisions(i)
            or else not Labels.measurement_cache_current_locked
              (Guiyom.Widget.Label.Label_Access(self.children(i)))
          then current := False; exit; end if;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end scroll_content_measurement_cache_current_locked;

  procedure publish_guarded_scroll_row_locked
    (item : in out Candidate) is
  begin
    publish_impl_locked (item, True);
  end publish_guarded_scroll_row_locked;

  function cache_current_locked
    (self : not null Box_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean
  is
  begin
    return cache_current_locked
      (self, boundary, boundary, ancestor_visible => True,
       allow_direct_grid => True, allow_frame_box => True,
       allow_external_form => True, allow_direct_stack => True,
       allow_direct_split => True, allow_external_menu => True,
       published_root_revision => published_root_revision);
  end cache_current_locked;

  function cache_current_locked
    (self : not null Box_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     allow_nested_box : Boolean := True;
     allow_direct_grid : Boolean := False;
     allow_frame_box : Boolean := False;
     allow_external_form : Boolean := False;
     allow_direct_stack : Boolean := False;
     allow_direct_split : Boolean := False;
     allow_menu_page : Boolean := False;
     allow_external_menu : Boolean := False;
     allow_external_scroll : Boolean := False;
     allow_direct_expander : Boolean := False;
     allow_progress_scroll : Boolean := False;
     allow_flow : Boolean := False;
     complete_root_qualified : Boolean := False;
     allow_editor_frame : Boolean := False;
     allow_text_editor : Boolean := False;
     allow_direct_tab : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null) return Boolean
  is
    sibling_field_scope : constant Boolean :=
      complete_root_qualified and then not allow_direct_tab;
    external_scroll_allowed : constant Boolean :=
      allow_external_scroll or else allow_progress_scroll;
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := (not allow_progress_scroll or else
        progress_scroll_page_shape_locked(self)) and then
        self.prepared_cache_valid and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then self.parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        Natural(self.children.length) = self.prepared_child_count and then
        (not allow_menu_page or else menu_scope_supported_locked(self));
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. self.prepared_child_count loop
          if self.children(i).layout_input_revision /=
            self.prepared_child_revisions(i) or else
            self.children(i).layout_input_revision = Interfaces.Unsigned_64'Last
          then
            current := False;
            exit;
          end if;
          -- This existing authority-proved row loop also rejects a default
          -- caller's previous Menu-qualified stamp before inactive skipping.
          -- No preliminary child/grandchild sweep is needed.
          if not allow_menu_page and then
            (self.children(i).all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag or else
             self.children(i).all'Tag = Guiyom.Widget.Menu_View.Object'Tag)
          then current := False; exit; end if;
          if not allow_direct_expander and then
            self.children(i).all'Tag = Guiyom.Widget.Expander.Object'Tag
          then current := False; exit; end if;
          if self.children(i).all'Tag = Guiyom.Widget.Tab_View.Object'Tag and then
            (not allow_direct_tab or else not tab_content_topology_supported_locked
              (self.children(i), boundary, complete_root_qualified))
          then current := False; exit; end if;
          if not list_scope_supported_locked
            (self, self.children(i), external_scroll_allowed)
          then current := False; exit; end if;
          if not editor_scope_supported_locked
            (self, self.children(i), allow_editor_frame, allow_text_editor)
          then current := False; exit; end if;
          if not child_field_scope_supported_locked
            (self.children(i), boundary,
             not (ancestor_visible and then self.is_visible and then
                  self.children(i).is_visible),
             allow_nested_box, allow_frame_box, allow_direct_expander,
             sibling_field_scope)
          then current := False; exit; end if;
          if self.children(i).all'Tag = Guiyom.Widget.Drag_Surface.Object'Tag and then
            not Drag_Surfaces.topology_supported_locked
              (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(self.children(i)))
          then current := False; exit; end if;
          -- Whole-root admission has already revalidated ALL descendants,
          -- including this inactive subtree, under the same original LCBS.
          -- No inactive child Candidate/cache was published by this Box.
          if not (ancestor_visible and then self.is_visible and then
                  self.children(i).is_visible)
          then
            null;
          elsif self.children(i).all'tag = Guiyom.Widget.Layout.Row.Object'tag
            or else self.children(i).all'tag =
              Guiyom.Widget.Layout.Column.Object'tag
          then
            if not allow_nested_box or else
              not cache_current_locked
                (Box_Access(self.children(i)),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => ancestor_visible and then self.is_visible,
                 allow_menu_page => allow_menu_page and then i = 4 and then
                   self.children(i).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
                   menu_preview_row_shape_locked(Box_Access(self.children(i))),
                 allow_nested_box =>
                   allow_external_menu and then i = 2 and then
                   menu_main_area_shape_locked (self),
                 allow_direct_grid => False,
                 allow_direct_stack =>
                   allow_external_menu and then i = 2 and then
                   menu_main_area_shape_locked (self),
                 allow_external_scroll =>
                   (if allow_external_menu and then i = 2 and then
                       menu_main_area_shape_locked (self)
                    then external_scroll_allowed
                    else (external_scroll_allowed and then
                      ((i = 8 and then
                        progress_scroll_page_shape_locked(self)) or else
                       (i = 11 and then
                        self.all'Tag =
                          Guiyom.Widget.Layout.Column.Object'Tag and then
                        self.prepared_child_count = 11 and then
                        basics_log_row_shape_locked(self.children(i))) or else
                       (i = 1 and then
                        self.all'Tag =
                          Guiyom.Widget.Layout.Row.Object'Tag and then
                        self.prepared_child_count = 2 and then
                        self.children(2).all'Tag =
                          Guiyom.Widget.Layout.Stack.Object'Tag)))),
                    complete_root_qualified => sibling_field_scope,
                    published_root_revision => published_root_revision)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag then
            if not allow_menu_page or else not Menu_Items.cache_current_locked
              (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then current := False; exit; end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Menu_View.Object'Tag then
            if not allow_menu_page or else not Menu_Views.cache_current_locked
              (Guiyom.Widget.Menu_View.Menu_View_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then current := False; exit; end if;
          elsif self.children(i).all'Tag =
            Guiyom.Widget.Split_Pane.Object'Tag
          then
            if not allow_direct_split or else not self.is_visible or else
              not self.children(i).is_visible or else
              not Splits.cache_current_locked
                (Guiyom.Widget.Split_Pane.Split_Pane_Access(self.children(i)),
                 Guiyom.Widget.Widget_Access(self), boundary)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag =
            Guiyom.Widget.Layout.Stack.Object'Tag
          then
            if not allow_direct_stack or else not self.is_visible or else
              not self.children(i).is_visible or else
              not Stacks.cache_current_locked
                (Guiyom.Widget.Layout.Stack.Stack_Access(self.children(i)),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 allow_page_scroll => external_scroll_allowed,
                 published_root_revision => published_root_revision)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Menu_Bar.Object'Tag
          then
            if not allow_external_menu or else i /= 1 or else
              self.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
              self.prepared_child_count not in 1 .. 2 or else
              not self.is_visible or else not self.children(i).is_visible
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.List_View.Object'Tag then
            if not Lists.cache_current_locked
              (Guiyom.Widget.List_View.List_View_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then current := False; exit; end if;
          elsif self.children(i).all'Tag =
            Guiyom.Widget.Scroll_Viewport.Object'Tag
          then
            -- This Box only witnesses its original immutable child slot.
            -- Window independently checks the complete Scroll subtree,
            -- context revisions and the actual sibling Bar lease.
            if not external_scroll_allowed or else
              self.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
              i /= 1 or else self.prepared_child_count /= 2 or else
              self.children(2).all'Tag /=
                Guiyom.Widget.Scroll_Bar.Object'Tag
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag =
            Guiyom.Widget.Layout.Form.Object'Tag
          then
            if not allow_external_form or else not self.is_visible or else
              not self.children(i).is_visible
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Layout.Grid.Object'tag
          then
            if not allow_direct_grid or else
              not self.is_visible or else
              not self.children(i).is_visible or else
              not Grids.cache_current_locked
                (Guiyom.Widget.Layout.Grid.Grid_Access(self.children(i)),
                 expected_parent => Guiyom.Widget.Widget_Access(self),
                 boundary => boundary, position => i,
                 sibling_count => self.prepared_child_count)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Hyperlink.Object'tag then
            if not Hyperlinks.cache_current_locked
              (Guiyom.Widget.Hyperlink.Hyperlink_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Image_Button.Object'tag then
            if not Image_Buttons.cache_current_locked
              (Guiyom.Widget.Image_Button.Image_Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Layout.Flow.Object'Tag then
            if not allow_flow or else not allow_nested_box or else
              not Flows.cache_current_locked
                (Guiyom.Widget.Layout.Flow.Flow_Access(self.children(i)),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 ancestor_visible => ancestor_visible and then self.is_visible)
            then current := False; exit; end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Image.Object'tag then
            if not Images.cache_current_locked
              (Guiyom.Widget.Image.Image_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
            if not Scroll_Bars.cache_current_locked
              (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
            if not Progress_Bars.cache_current_locked
              (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Switch.Object'tag then
            if not Switches.cache_current_locked
              (Guiyom.Widget.Switch.Switch_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Button.Object'tag then
            if not Buttons.cache_current_locked
              (Guiyom.Widget.Button.Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Drag_Surface.Object'tag then
            if not Drag_Surfaces.cache_current_locked
              (Guiyom.Widget.Drag_Surface.Drag_Surface_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Tab_View.Object'Tag then
            if not Tabs.cache_current_locked
              (Guiyom.Widget.Tab_View.Tab_View_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary)
            then current := False; exit; end if;
            declare
              selected : constant Natural :=
                Guiyom.Widget.Tab_View.Tab_View_Access(self.children(i)).get_selected_index;
            begin
              if selected /= 0 and then not cache_current_locked
                (Box_Access(self.children(i).children(selected)), self.children(i), boundary,
                 allow_nested_box => False, complete_root_qualified => complete_root_qualified,
                 published_root_revision => published_root_revision)
              then current := False; exit; end if;
            end;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Expander.Object'tag
          then
            if not allow_direct_expander or else
              not Expanders.cache_current_locked
                (Guiyom.Widget.Expander.Expander_Access(self.children(i)),
                 Guiyom.Widget.Widget_Access(self), boundary) or else
              (Guiyom.Widget.Expander.Expander_Access(self.children(i)).is_expanded
               and then not cache_current_locked
                 (Box_Access(self.children(i).children(2)),
                  expected_parent => self.children(i), boundary => boundary,
                  allow_nested_box => False, allow_flow => False,
                    complete_root_qualified => sibling_field_scope,
                    published_root_revision => published_root_revision))
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Frame.Object'tag then
            declare
              frame : constant Guiyom.Widget.Widget_Access := self.children(i);
              has_box : constant Boolean :=
                Natural(frame.children.length) = 1 and then
                (frame.children(1).all'Tag =
                   Guiyom.Widget.Layout.Row.Object'Tag or else
                 frame.children(1).all'Tag =
                   Guiyom.Widget.Layout.Column.Object'Tag);
            begin
              if (has_box and not allow_frame_box) or else
                not Frames.cache_current_locked
                  (Guiyom.Widget.Frame.Frame_Access(frame),
                   Guiyom.Widget.Widget_Access(self), boundary,
                   ancestor_visible => ancestor_visible and self.is_visible,
                   allow_box_child => has_box) or else
                (has_box and then
                 not cache_current_locked
                   (Box_Access(frame.children(1)), frame, boundary,
                    ancestor_visible => ancestor_visible and
                      self.is_visible and frame.is_visible,
                    allow_nested_box => False, allow_flow => False, allow_direct_grid => False,
                    allow_frame_box => False,
                    allow_external_scroll => external_scroll_allowed and then
                      list_frame_row_shape_locked(Box_Access(frame.children(1))),
                    complete_root_qualified => sibling_field_scope,
                    allow_text_editor => allow_editor_frame and then
                      text_editor_content_shape_locked(Box_Access(frame.children(1))),
                    published_root_revision => published_root_revision))
              then
                current := False;
                exit;
              end if;
            end;
          elsif self.children(i).all'tag = Guiyom.Widget.Check_Box.Object'tag then
            if not Check_Boxes.cache_current_locked
              (Guiyom.Widget.Check_Box.Check_Box_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Radio_Button.Object'tag then
            if not Radio_Buttons.cache_current_locked
              (Guiyom.Widget.Radio_Button.Radio_Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag = Guiyom.Widget.Combo_Box.Object'tag then
            if not Combos.cache_current_locked
              (Guiyom.Widget.Combo_Box.Combo_Box_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Text_Editor.Object'Tag then
            if not Editors.layout_postcondition_current_locked
              (Guiyom.Widget.Text_Editor.Text_Editor_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => ancestor_visible and then self.is_visible)
            then current := False; exit; end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Text_Field.Object'tag
          then
            if not (if published_root_revision = null then
                  Fields.cache_current_locked (Guiyom.Widget.Text_Field.Text_Field_Access(self.children(i)))
                else
                  Fields.geometry_cache_current_locked
                    (Guiyom.Widget.Text_Field.Text_Field_Access(self.children(i)), boundary,
                     published_root_revision))
            then
              current := False;
              exit;
            end if;
          elsif ancestor_visible and then self.is_visible and then
            self.children(i).is_visible and then
            not Labels.cache_current_locked
              (Guiyom.Widget.Label.Label_Access(self.children(i)))
          then
            current := False;
            exit;
          end if;
        end loop;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if not item.published then
      raise Program_Error with "Guiyom.Box.Prepared: unpublished completion";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null then
        complete_publication (item.children(i).box_candidate.all);
      end if;
      if item.children(i).frame_box_candidate /= null then
        complete_publication (item.children(i).frame_box_candidate.all);
      end if;
      if item.children(i).tab_box_candidate /= null then
        complete_publication (item.children(i).tab_box_candidate.all);
      end if;
      if item.children(i).expander_box_candidate /= null then
        complete_publication (item.children(i).expander_box_candidate.all);
      end if;
      if item.children(i).flow_candidate /= null then
        Flows.complete_publication(item.children(i).flow_candidate.all);
      end if;
      if item.children(i).field_candidate /= null then
        Fields.complete_publication (item.children(i).field_candidate.all);
      end if;
    end loop;
  end complete_publication;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    children_settled : Boolean := True;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, error);
        failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Box.Prepared: cleanup cannot be retried";
    end if;
    item.settlement_started := True;
    for i in 1 .. item.count loop
      declare
        -- Keep the same durable element across every child release and its
        -- ownership/attempt update; no fresh indexing can intervene there.
        slot_reference : constant Child_Slot_Vectors.Reference_Type :=
          item.children.Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.box_candidate /= null then
          begin
            settle (slot.box_candidate.all);
            if is_settled (slot.box_candidate.all) then
              dispose (slot.box_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.frame_box_candidate /= null then
          begin
            settle (slot.frame_box_candidate.all);
            if is_settled (slot.frame_box_candidate.all) then
              dispose (slot.frame_box_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.tab_box_candidate /= null then
          begin
            settle(slot.tab_box_candidate.all);
            if is_settled(slot.tab_box_candidate.all) then
              dispose(slot.tab_box_candidate);
            end if;
          exception
            when error : others => remember(error);
          end;
        end if;
        if slot.tab_box_candidate = null and then
          slot.tab_candidate /= null
        then
          begin
            Tabs.settle(slot.tab_candidate.all);
            if Tabs.is_settled(slot.tab_candidate.all) then
              Tabs.dispose(slot.tab_candidate);
            end if;
          exception
            when error : others => remember(error);
          end;
        end if;
        if slot.expander_box_candidate /= null then
          begin
            settle(slot.expander_box_candidate.all);
            if is_settled(slot.expander_box_candidate.all) then
              dispose(slot.expander_box_candidate);
            end if;
          exception
            when error : others => remember(error);
          end;
        end if;
        if slot.expander_box_candidate = null and then
          slot.expander_candidate /= null
        then
          begin
            Expanders.settle(slot.expander_candidate.all);
            if Expanders.is_settled(slot.expander_candidate.all) then
              Expanders.dispose(slot.expander_candidate);
            end if;
          exception
            when error : others => remember(error);
          end;
        end if;
        if slot.menu_item_candidate /= null then
          begin
            Menu_Items.settle (slot.menu_item_candidate.all);
            if Menu_Items.is_settled (slot.menu_item_candidate.all) then
              Menu_Items.dispose (slot.menu_item_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.menu_view_candidate /= null then
          begin
            Menu_Views.settle (slot.menu_view_candidate.all);
            if Menu_Views.is_settled (slot.menu_view_candidate.all) then
              Menu_Views.dispose (slot.menu_view_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.split_candidate /= null then
          begin
            Splits.settle (slot.split_candidate.all);
            if Splits.is_settled (slot.split_candidate.all) then
              Splits.dispose (slot.split_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.stack_candidate /= null then
          begin
            Stacks.settle (slot.stack_candidate.all);
            if Stacks.is_settled (slot.stack_candidate.all) then
              Stacks.dispose (slot.stack_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.grid_candidate /= null then
          begin
            Grids.settle (slot.grid_candidate.all);
            if Grids.is_settled (slot.grid_candidate.all) then
              Grids.dispose (slot.grid_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.candidate /= null then
          begin
            Labels.settle (slot.candidate.all);
            if Labels.is_settled (slot.candidate.all) then
              Labels.dispose (slot.candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.hyperlink_candidate /= null then
          begin
            Hyperlinks.settle (slot.hyperlink_candidate.all);
            if Hyperlinks.is_settled
              (slot.hyperlink_candidate.all) then
              Hyperlinks.dispose (slot.hyperlink_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.image_button_candidate /= null then
          begin
            Image_Buttons.settle (slot.image_button_candidate.all);
            if Image_Buttons.is_settled (slot.image_button_candidate.all) then
              Image_Buttons.dispose (slot.image_button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.image_candidate /= null then
          begin
            Images.settle (slot.image_candidate.all);
            if Images.is_settled (slot.image_candidate.all) then
              Images.dispose (slot.image_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.flow_candidate /= null then
          begin
            Flows.settle (slot.flow_candidate.all);
            if Flows.is_settled (slot.flow_candidate.all) then
              Flows.dispose (slot.flow_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.scroll_bar_candidate /= null then
          begin
            Scroll_Bars.settle (slot.scroll_bar_candidate.all);
            if Scroll_Bars.is_settled (slot.scroll_bar_candidate.all) then
              Scroll_Bars.dispose (slot.scroll_bar_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.progress_bar_candidate /= null then
          begin
            Progress_Bars.settle (slot.progress_bar_candidate.all);
            if Progress_Bars.is_settled (slot.progress_bar_candidate.all) then
              Progress_Bars.dispose (slot.progress_bar_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.switch_candidate /= null then
          begin
            Switches.settle (slot.switch_candidate.all);
            if Switches.is_settled (slot.switch_candidate.all) then
              Switches.dispose (slot.switch_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.button_candidate /= null then
          begin
            Buttons.settle (slot.button_candidate.all);
            if Buttons.is_settled (slot.button_candidate.all) then
              Buttons.dispose (slot.button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.drag_surface_candidate /= null then
          begin
            Drag_Surfaces.settle (slot.drag_surface_candidate.all);
            if Drag_Surfaces.is_settled (slot.drag_surface_candidate.all) then
              Drag_Surfaces.dispose (slot.drag_surface_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.frame_candidate /= null then
          begin
            Frames.settle (slot.frame_candidate.all);
            if Frames.is_settled (slot.frame_candidate.all) then
              Frames.dispose (slot.frame_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.check_box_candidate /= null then
          begin
            Check_Boxes.settle (slot.check_box_candidate.all);
            if Check_Boxes.is_settled (slot.check_box_candidate.all) then
              Check_Boxes.dispose (slot.check_box_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.radio_button_candidate /= null then
          begin
            Radio_Buttons.settle (slot.radio_button_candidate.all);
            if Radio_Buttons.is_settled (slot.radio_button_candidate.all) then
              Radio_Buttons.dispose (slot.radio_button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.combo_candidate /= null then
          begin
            Combos.settle (slot.combo_candidate.all);
            if Combos.is_settled (slot.combo_candidate.all) then
              Combos.dispose (slot.combo_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.editor_candidate /= null then
          begin
            Editors.settle (slot.editor_candidate.all);
            if Editors.is_settled (slot.editor_candidate.all) then
              Editors.dispose (slot.editor_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.field_candidate /= null then
          begin
            Fields.settle (slot.field_candidate.all);
            if Fields.is_settled (slot.field_candidate.all) then
              Fields.dispose (slot.field_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.candidate = null and then
          slot.box_candidate = null and then
          slot.grid_candidate = null and then
          slot.stack_candidate = null and then
          slot.menu_item_candidate = null and then
          slot.menu_view_candidate = null and then
          slot.split_candidate = null and then
          slot.frame_box_candidate = null and then
          slot.tab_candidate = null and then
          slot.tab_box_candidate = null and then
          slot.expander_candidate = null and then
          slot.expander_box_candidate = null and then
          slot.hyperlink_candidate = null and then
          slot.image_button_candidate = null and then
          slot.image_candidate = null and then
          slot.flow_candidate = null and then
          slot.scroll_bar_candidate = null and then
          slot.progress_bar_candidate = null and then
          slot.switch_candidate = null and then
          slot.button_candidate = null and then
          slot.drag_surface_candidate = null and then
          slot.frame_candidate = null and then
          slot.check_box_candidate = null and then
          slot.radio_button_candidate = null and then
          slot.combo_candidate = null and then
          slot.field_candidate = null and then
          slot.editor_candidate = null and then
          not slot.release_attempted
        then
          slot.release_attempted := True;
          if slot.widget /= null then
            slot.release_failed := True;
            begin
              Guiyom.Widget.release_live (slot.widget);
              slot.widget := null;
              slot.release_failed := False;
            exception
              when error : others => remember (error);
            end;
          end if;
        end if;
        children_settled := children_settled and then
          slot.box_candidate = null and then
          slot.grid_candidate = null and then
          slot.stack_candidate = null and then
          slot.menu_item_candidate = null and then
          slot.menu_view_candidate = null and then
          slot.split_candidate = null and then
          slot.frame_box_candidate = null and then
          slot.tab_candidate = null and then
          slot.tab_box_candidate = null and then
          slot.expander_candidate = null and then
          slot.expander_box_candidate = null and then
          slot.hyperlink_candidate = null and then
          slot.image_button_candidate = null and then
          slot.image_candidate = null and then
          slot.flow_candidate = null and then
          slot.scroll_bar_candidate = null and then
          slot.progress_bar_candidate = null and then
          slot.switch_candidate = null and then
          slot.button_candidate = null and then
          slot.drag_surface_candidate = null and then
          slot.frame_candidate = null and then
          slot.check_box_candidate = null and then
          slot.radio_button_candidate = null and then
          slot.combo_candidate = null and then
          slot.field_candidate = null and then
          slot.editor_candidate = null and then
          slot.candidate = null and then
          slot.widget = null and then
          not slot.release_failed;
      end;
    end loop;
    if children_settled and then not item.release_attempted then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        begin
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null;
          item.release_failed := False;
        exception
          when error : others => remember (error);
        end;
      end if;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    elsif not is_settled (item) then
      raise Program_Error with "Guiyom.Box.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    if item.widget /= null or else item.release_failed then return False; end if;
    for i in 1 .. item.count loop
      if item.children(i).widget /= null or else
        item.children(i).box_candidate /= null or else
        item.children(i).grid_candidate /= null or else
        item.children(i).stack_candidate /= null or else
        item.children(i).menu_item_candidate /= null or else
        item.children(i).menu_view_candidate /= null or else
        item.children(i).split_candidate /= null or else
        item.children(i).frame_box_candidate /= null or else
        item.children(i).tab_candidate /= null or else
        item.children(i).tab_box_candidate /= null or else
        item.children(i).expander_candidate /= null or else
        item.children(i).expander_box_candidate /= null or else
        item.children(i).hyperlink_candidate /= null or else
        item.children(i).image_button_candidate /= null or else
        item.children(i).image_candidate /= null or else
        item.children(i).flow_candidate /= null or else
        item.children(i).scroll_bar_candidate /= null or else
        item.children(i).progress_bar_candidate /= null or else
        item.children(i).switch_candidate /= null or else
        item.children(i).button_candidate /= null or else
        item.children(i).drag_surface_candidate /= null or else
        item.children(i).frame_candidate /= null or else
        item.children(i).check_box_candidate /= null or else
        item.children(i).radio_button_candidate /= null or else
        item.children(i).combo_candidate /= null or else
        item.children(i).field_candidate /= null or else
        item.children(i).editor_candidate /= null or else
        item.children(i).candidate /= null or else item.children(i).release_failed
      then
        return False;
      end if;
    end loop;
    return True;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Box.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Layout.Box.Prepared;
