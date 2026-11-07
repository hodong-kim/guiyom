-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Containers;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Expander;
with Guiyom.Widget.Expander.Prepared;
with Guiyom.Widget.Button;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Stack;
with Guiyom.Widget.Split_Pane;
with Guiyom.Widget.Text_Field.Prepared;

package body Guiyom.Widget.Scroll_Viewport.Prepared is
  function content_projection_current_locked
    (self : Object'Class; content : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
    use type Ada.Containers.Count_Type;
  begin
    return self.content_projection = Projection_Active and then
      self.children.length = 1 and then self.children.first_element = content;
  end content_projection_current_locked;

  procedure configure_content_projection
    (self : in out Object'Class; content : not null Guiyom.Widget.Widget_Access)
  is
    use type Ada.Containers.Count_Type;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    token, child_token : Guiyom.Widget.Lock_Token;
    child_locked : Boolean := False;
  begin
    self.acquire(token);
    begin
      if token.target = null or else
         token.target.all in Guiyom.Widget.Root_Endpoint'Class or else
         token.target.parent /= null or else
         self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.content_projection /= Projection_Unconfigured or else
         self.children.length /= 1 or else self.children.first_element /= content
      then
        raise Program_Error with "Viewport projection requires unpublished sole content";
      end if;
      Guiyom.Widget.try_acquire_on_boundary
        (content.all, token.target, child_token, child_locked);
      if not child_locked then
        raise Program_Error with "Viewport projection content boundary mismatch";
      end if;
      if content.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         content.parent /= Guiyom.Widget.Widget_Access'(self'unchecked_access)
      then
        raise Program_Error with "Viewport projection content ownership mismatch";
      end if;
      self.content_projection := Projection_Active;
      child_locked := False;
      Guiyom.Widget.release(child_token);
    exception
      when others =>
        if child_locked then Guiyom.Widget.release(child_token); end if;
        Guiyom.Widget.release(token);
        raise;
    end;
    Guiyom.Widget.release(token);
  end configure_content_projection;

  procedure configure_manual_commit_locked
    (self : in out Object'Class;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     callback : not null Guiyom.Widget.Scroll.Prepared.Manual_Commit_Callback)
  is
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    lease : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self, expected_boundary, lease, acquired);
    if not acquired then
      raise Program_Error with "Manual scroll binding boundary mismatch";
    end if;
    begin
      if expected_boundary.lock_count < 2 or else
         expected_boundary.all in Guiyom.Widget.Root_Endpoint'Class or else
         expected_boundary.parent /= null or else
         self.parent /= expected_boundary or else
         self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.manual_commit /= null
      then
        raise Program_Error with "Manual scroll binding requires private construction";
      end if;
      self.manual_commit := Manual_Commit_Callback(callback);
    exception
      when others => Guiyom.Widget.release(lease); raise;
    end;
    Guiyom.Widget.release(lease);
  end configure_manual_commit_locked;

  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Widget.Scroll.Snapshot;
  use type Guiyom.Widget.Layout.Column.Column_Access;
  use type Guiyom.Widget.Layout.Grid.Grid_Access;
  use type Guiyom.Widget.Layout.Grid.Prepared.Candidate_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Widget.Label.Prepared.Candidate_Access;
  use type Guiyom.Widget.Layout.Form.Form_Access;
  use type Guiyom.Widget.Layout.Box.Prepared.Candidate_Access;
  use type Guiyom.Widget.Layout.Form.Prepared.Candidate_Access;
  package Grid_Stage renames Guiyom.Widget.Layout.Grid.Prepared;
  package Title_Stage renames Guiyom.Widget.Label.Prepared;
  package Box_Plan renames Guiyom.Widget.Layout.Box.Planning;
  package Box_Stage renames Guiyom.Widget.Layout.Box.Prepared;
  package Form_Stage renames Guiyom.Widget.Layout.Form.Prepared;
  use type Box_Plan.Parameters;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  function policy_supported_locked
    (self : not null Scroll_Viewport_Access;
     allow_generic_content : Boolean := False)
    return Boolean is
  begin
    if allow_generic_content then
      return self.all'Tag = Object'Tag and then
        self.vertical_policy = Scrollable and then
        Natural(self.children.length) = 1;
    end if;
    return self.all'tag = Object'tag and then
      self.vertical_policy = Scrollable and then
      Natural(self.children.length) = 1 and then
      self.children(1) /= null and then
      (if self.horizontal_policy = Constrained then
         self.children(1).all'Tag =
           Guiyom.Widget.Layout.Column.Object'Tag
       else self.children(1).all'Tag = Guiyom.Widget.Label.Object'Tag or else
         flat_labels_shape_locked(self.children(1)));
  end policy_supported_locked;

  function generic_form_position
    (column : not null Guiyom.Widget.Widget_Access) return Natural is
  begin
    for i in 1 .. Natural(column.children.length) loop
      if column.children(i).all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
        return i;
      end if;
    end loop;
    return 0;
  end generic_form_position;

  function generic_content_topology_supported_locked
    (column, boundary : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    -- Complete root metadata/member proof precedes all these logical reads.
    if column.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      not Box_Stage.stack_page_topology_supported_locked
        (Guiyom.Widget.Layout.Box.Box_Access(column), allow_flow => True,
         allow_direct_split => True, allow_direct_grid => True,
         allow_menu_page => Box_Stage.menu_page_shape_locked
           (Guiyom.Widget.Layout.Box.Box_Access(column)),
         allow_direct_stack => True, allow_external_form => True,
         allow_direct_expander => True, complete_root_qualified => True)
    then return False; end if;
    for child of column.children loop
      if child.all'Tag = Guiyom.Widget.Layout.Form.Object'Tag then
        if child.parent /= column then return False; end if;
        for cell of child.children loop
          if cell.parent /= child then return False; end if;
          for owned of cell.children loop
            if owned.parent /= cell then return False; end if;
          end loop;
          if cell.all'Tag = Guiyom.Widget.Text_Field.Object'Tag and then
            (not Guiyom.Widget.Text_Field.Prepared.supported_locked
               (Guiyom.Widget.Text_Field.Text_Field_Access(cell)) or else
             not Guiyom.Widget.Text_Field.Prepared.ancestry_supported_locked
               (Guiyom.Widget.Text_Field.Text_Field_Access(cell), boundary,
                complete_root_qualified => True))
          then return False; end if;
        end loop;
        if not Form_Stage.topology_supported_locked
          (Guiyom.Widget.Layout.Form.Form_Access(child), measurement_only => True)
        then return False; end if;
      end if;
    end loop;
    return True;
  end generic_content_topology_supported_locked;

  function generic_form_cache_current_locked
    (column, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
     return Boolean
  is
    position : constant Natural := generic_form_position(column);
  begin
    -- Capability/current tree is re-proved by the enclosing View first.
    return position = 0 or else not column.children(position).is_visible or else
      Form_Stage.cache_current_locked
        (Guiyom.Widget.Layout.Form.Form_Access(column.children(position)),
         column, boundary, measurement_only => measurement_only,
         complete_root_qualified => True,
         published_root_revision => published_root_revision);
  end generic_form_cache_current_locked;

  function generic_form_current_locked (item : Candidate) return Boolean is
    column : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(item.column);
  begin
    return generic_form_position(column) = item.form_position and then
      (if item.form_position = 0 then
         not item.form_active and then item.prepared_form = null
       else column.children(item.form_position) =
           Guiyom.Widget.Widget_Access(item.layouts_form) and then
         column.children(item.form_position).is_visible = item.form_active and then
         (if item.form_active then item.prepared_form /= null and then
            Form_Stage.is_current_locked(item.prepared_form.all)
          else item.prepared_form = null));
  end generic_form_current_locked;

  function layouts_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    return column.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      Natural(column.children.length) = 11 and then
      column.children(1).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      column.children(2).all'Tag = Guiyom.Widget.Frame.Object'Tag and then
      column.children(3).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
      column.children(4).all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      column.children(5).all'Tag = Guiyom.Widget.Layout.Form.Object'Tag and then
      column.children(6).all'Tag = Guiyom.Widget.Layout.Grid.Object'Tag and then
      column.children(7).all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
      column.children(8).all'Tag = Guiyom.Widget.Layout.Stack.Object'Tag and then
      column.children(9).all'Tag = Guiyom.Widget.Label.Object'Tag and then
      column.children(10).all'Tag = Guiyom.Widget.Split_Pane.Object'Tag and then
      column.children(11).all'Tag = Guiyom.Widget.Split_Pane.Object'Tag;
  end layouts_shape_locked;

  function navigation_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    count : constant Natural := Natural(column.children.length);
    expander, content : Guiyom.Widget.Widget_Access;
  begin
    if column.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
      count not in 2 .. 7 or else
      column.children(count) = null or else
      column.children(count).all'Tag /= Guiyom.Widget.Button.Object'Tag
    then return False; end if;
    for i in 1 .. count - 1 loop
      expander := column.children(i);
      if expander = null or else
        expander.all'Tag /= Guiyom.Widget.Expander.Object'Tag or else
        not expander.is_visible or else
        not Guiyom.Widget.Expander.Prepared.topology_supported_locked
          (Guiyom.Widget.Expander.Expander_Access(expander))
      then return False; end if;
      content := expander.children(2);
      for button of content.children loop
        if button = null or else
          button.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
          not button.is_visible
        then return False; end if;
      end loop;
    end loop;
    return True;
  end navigation_shape_locked;

  function flat_labels_shape_locked
    (column : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return Box_Stage.flat_labels_shape_locked(column);
  end flat_labels_shape_locked;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     measurement_only : Boolean := False;
     allow_generic_content : Boolean := False)
  is
    parent : constant Guiyom.Widget.Widget_Access :=
      (if expected_parent = null then boundary else expected_parent);
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    child : Guiyom.Widget.Widget_Access;
    grid_child : Guiyom.Widget.Widget_Access;
    title_child : Guiyom.Widget.Widget_Access;
    grid_position : Positive := 1;
    column_children : Natural := 0;
    effectively_visible : Boolean;
  begin
    if item.viewport /= null or else item.captured or else
      item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Scroll_Viewport.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Scroll_Viewport.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with
        "Guiyom.Scroll_Viewport.Prepared: changed boundary";
    end if;
    begin
      if (if allow_generic_content then
            self.all'Tag /= Object'Tag or else
            self.vertical_policy /= Scrollable or else
            Natural(self.children.length) /= 1
          else not policy_supported_locked(self)) or else
        (allow_generic_content and then expected_parent = null) or else
        self.parent /= parent or else
        parent_position > Natural(parent.children.length) or else
        parent.children(parent_position) /=
          Guiyom.Widget.Widget_Access(self) or else
        (expected_parent = null and then
         (parent_position /= 1 or else
          Natural(boundary.children.length) /= 1)) or else
        (expected_parent /= null and then
         (parent = boundary or else
          parent.lifecycle_state /=
            Guiyom.Protocol.Widget_Lifecycle.Alive or else
          parent.reclaim_requested or else
          (not parent.is_visible and then
           not (allow_generic_content and then measurement_only)) or else
          (measurement_only and then
           ((not allow_generic_content and then parent_position /= 1) or else
            not Guiyom.Widget.prepared_visibility_locked
              (self.all, boundary, token.generation,
               Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
            or else effectively_visible)) or else
          parent.text_layout_factory /= boundary.text_layout_factory or else
          parent.layout_input_revision = Interfaces.Unsigned_64'Last)) or else
        Natural(self.children.length) /= 1 or else
        boundary.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested or else
        (not self.is_visible and then
         not (allow_generic_content and then measurement_only)) or else
        self.text_layout_factory = null or else
        self.text_layout_factory /= boundary.text_layout_factory or else
        not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with
          "Guiyom.Scroll_Viewport.Prepared: unsupported root";
      end if;
      item.viewport := self;
      item.measurement_only := measurement_only;
      item.generic_content_mode := allow_generic_content;
      item.boundary := boundary;
      item.parent := parent;
      item.parent_position := parent_position;
      item.parent_revision := parent.layout_input_revision;
      item.nested_parent := expected_parent /= null;
      if item.nested_parent then
        if not Guiyom.Widget.retain_live(parent) then
          raise Program_Error with "Scroll prepared: nested parent retired";
        end if;
        item.parent_held := True;
      end if;
      item.generation := token.generation;
      item.boundary_revision := boundary.layout_input_revision;
      item.viewport_revision := self.layout_input_revision;
      item.viewport_visible := self.is_visible;
      item.viewport_policy := self.size_policy;
      item.factory := self.text_layout_factory;
      declare
        guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard;
        observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation;
      begin
        Guiyom.Widget.Scroll.Prepared.acquire_pair
          (self.h_scroll, self.v_scroll, guard);
        observed := Guiyom.Widget.Scroll.Prepared.observe_pair(guard);
        Guiyom.Widget.Scroll.Prepared.release_pair(guard);
        item.inputs :=
          (horizontal => self.horizontal_policy,
           vertical => self.vertical_policy,
           allocation => allocation, constraints => constraints,
           horizontal_scroll => observed.horizontal.value,
           vertical_scroll => observed.vertical.value,
           horizontal_revision => observed.horizontal.revision,
           vertical_revision => observed.vertical.revision);
      end;
      item.child_constraints :=
        (horizontal =>
           (if measurement_only then child_axis_constraints
              (self.horizontal_policy, constraints.horizontal,
               self.has_arranged_viewport, self.last_viewport_w)
            else exact_axis_constraints
              (self.horizontal_policy, Guiyom.Extent(allocation.width))),
         vertical =>
           (if measurement_only then child_axis_constraints
              (self.vertical_policy, constraints.vertical,
               self.has_arranged_viewport, self.last_viewport_h)
            else exact_axis_constraints
              (self.vertical_policy, Guiyom.Extent(allocation.height))));
      boundary.capture_theme_locked(theme, item.theme_revision);
      boundary.capture_scales_locked(item.scales);
      child := self.children(1);
      if child = null or else
        (child.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag and then
         child.all'Tag /= Guiyom.Widget.Label.Object'Tag) or else
        child.parent /= Guiyom.Widget.Widget_Access(self) or else
        child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        child.reclaim_requested or else not child.is_visible or else
        child.layout_input_revision = Interfaces.Unsigned_64'Last or else
        child.text_layout_factory /= item.factory or else
        (if allow_generic_content then
           child.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
           not generic_content_topology_supported_locked(child, boundary)
         elsif child.all'Tag = Guiyom.Widget.Label.Object'Tag then
           not child.children.is_empty or else
           item.inputs.horizontal /= Scrollable
         else
           Natural(child.children.length) not in 1 .. 2 and then
           not layouts_shape_locked(child) and then
           not navigation_shape_locked(child) and then
           not (item.inputs.horizontal = Scrollable and then
                flat_labels_shape_locked(child)))
      then
        raise Program_Error with
          "Guiyom.Scroll_Viewport.Prepared: unsupported content";
      end if;
      if measurement_only and then not allow_generic_content and then
        child.all'Tag /= Guiyom.Widget.Label.Object'Tag and then
        not (item.inputs.horizontal = Scrollable and then
             flat_labels_shape_locked(child))
      then
        raise Program_Error with "Scroll prepared: unsupported hidden content";
      end if;
      if child.all'Tag = Guiyom.Widget.Label.Object'Tag then
        -- The Label candidate alone retains the sole content child.
        -- The Viewport and its immediate parent remain Window-held.
        item.log_label_mode := True;
        item.log_label := Guiyom.Widget.Label.Label_Access(child);
        item.log_label_revision := child.layout_input_revision;
        item.prepared_log_label := Title_Stage.create;
        Title_Stage.capture_locked
          (item.prepared_log_label.all, item.log_label,
           expected_parent => Guiyom.Widget.Widget_Access(self),
           expected_boundary => boundary, allocation => allocation,
           constraints => (horizontal => (0, Guiyom.unbounded_limit),
                           vertical => (0, Guiyom.unbounded_limit)));
        item.captured := True;
        Guiyom.Widget.release(token);
        return;
      end if;
      item.layouts_mode := not allow_generic_content and then layouts_shape_locked(child);
      item.navigation_mode := not allow_generic_content and then navigation_shape_locked(child);
      item.flat_labels_mode := not allow_generic_content and then
        item.inputs.horizontal = Scrollable and then
        flat_labels_shape_locked(child);
      if not item.layouts_mode and then not item.navigation_mode and then
        not item.flat_labels_mode and then not item.generic_content_mode and then
        not Guiyom.Widget.retain_live(child)
      then
        raise Program_Error with
          "Guiyom.Scroll_Viewport.Prepared: Column retired";
      end if;
      item.column := Guiyom.Widget.Layout.Column.Column_Access(child);
      item.column_revision := child.layout_input_revision;
      item.column_visible := child.is_visible;
      column_children := Natural(child.children.length);
      if item.layouts_mode or else item.navigation_mode or else
        item.flat_labels_mode or else item.generic_content_mode then
        -- Scroll owns the outer Viewport. Its Box candidate retains Column
        -- and all supported descendants; its separate Form candidate uniquely
        -- retains Form/cells, exactly as the direct Window Box pipeline does.
        item.column_policy := child.size_policy;
        if item.layouts_mode then
          item.form_position := 5;
        elsif item.generic_content_mode then
          item.form_position := generic_form_position(child);
        end if;
        if item.form_position /= 0 then
          item.layouts_form := Guiyom.Widget.Layout.Form.Form_Access
            (child.children(item.form_position));
          item.form_active := item.layouts_mode or else
            child.children(item.form_position).is_visible;
        end if;
        declare
          exact_constraints : constant Guiyom.Measure_Constraints :=
            item.child_constraints;
        begin
          item.prepared_box := Box_Stage.create;
          Box_Stage.capture_scroll_content_locked
            (item.prepared_box.all,
             Guiyom.Widget.Layout.Box.Box_Access(child),
             viewport => Guiyom.Widget.Widget_Access(self),
             boundary => boundary, allocation => allocation,
             constraints => exact_constraints,
             allow_direct_expander => item.navigation_mode or else item.generic_content_mode,
              measurement_only => measurement_only,
              allow_generic_content => item.generic_content_mode,
              allow_external_form => item.generic_content_mode);
          if item.form_active then
            item.prepared_form := Form_Stage.create;
            Form_Stage.capture_locked
              (item.prepared_form.all, item.layouts_form,
               expected_parent => child, boundary => boundary,
               allocation => allocation,
               constraints => Box_Stage.external_form_constraints
                 (item.prepared_box.all,
                  Guiyom.Widget.Widget_Access(item.layouts_form)),
               measurement_only => measurement_only,
               complete_root_qualified => item.generic_content_mode);
          end if;
        end;
      else
        if column_children = 2 then
          title_child := child.children(1);
          if title_child = null or else
            title_child.all'tag /= Guiyom.Widget.Label.Object'tag or else
            title_child.parent /= child or else
            title_child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            title_child.reclaim_requested or else not title_child.is_visible or else
            title_child.layout_input_revision = Interfaces.Unsigned_64'Last or else
            title_child.text_layout_factory /= item.factory or else
            not title_child.children.is_empty
          then
            raise Program_Error with
              "Guiyom.Scroll_Viewport.Prepared: unsupported title";
          end if;
          item.title := Guiyom.Widget.Label.Label_Access(title_child);
          item.title_revision := title_child.layout_input_revision;
          grid_position := 2;
        end if;
        grid_child := child.children(grid_position);
        if grid_child = null or else
          grid_child.all'tag /= Guiyom.Widget.Layout.Grid.Object'tag or else
          grid_child.parent /= child or else
          grid_child.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
          grid_child.reclaim_requested or else not grid_child.is_visible or else
          grid_child.layout_input_revision = Interfaces.Unsigned_64'Last or else
          grid_child.text_layout_factory /= item.factory or else
          not Guiyom.Widget.Layout.Grid.Prepared.topology_supported_locked
            (Guiyom.Widget.Layout.Grid.Grid_Access(grid_child))
        then
          raise Program_Error with
            "Guiyom.Scroll_Viewport.Prepared: unsupported Grid";
        end if;
        item.grid := Guiyom.Widget.Layout.Grid.Grid_Access(grid_child);
        item.grid_revision := grid_child.layout_input_revision;
        item.grid_visible := grid_child.is_visible;
        item.column_parameters := Box_Plan.capture_parameters_locked
          (Guiyom.Widget.Layout.Box.Object(item.column.all),
           Guiyom.Widget.Layout.Box.Vertical);
        item.column_policy := child.size_policy;
        item.grid_grow := Box_Plan.capture_grow_locked
          (Guiyom.Widget.Layout.Box.Object(item.column.all), grid_position);
        if item.title /= null then
          item.title_grow := Box_Plan.capture_grow_locked
            (Guiyom.Widget.Layout.Box.Object(item.column.all), 1);
        end if;
        declare
          exact_constraints : constant Guiyom.Measure_Constraints :=
            (horizontal =>
               (minimum => 0, maximum =>
                  (if item.inputs.horizontal = Scrollable
                   then Guiyom.unbounded_limit
                   else Guiyom.finite_limit
                     (Guiyom.Extent(allocation.width)))),
             vertical =>
               (minimum => 0, maximum =>
                  (if item.inputs.vertical = Scrollable
                   then Guiyom.unbounded_limit
                   else Guiyom.finite_limit
                     (Guiyom.Extent(allocation.height)))));
        begin
          if item.title /= null then
            item.prepared_title := Title_Stage.create;
            Title_Stage.capture_locked
              (item.prepared_title.all, item.title, child, boundary,
               allocation, Box_Plan.child_constraints
                 (item.column_parameters, exact_constraints));
          end if;
          item.prepared_grid := Grid_Stage.create;
          Grid_Stage.capture_locked
            (item.prepared_grid.all, item.grid,
             expected_parent => child, boundary => boundary,
             allocation => allocation,
             constraints =>
               Box_Plan.child_constraints
                 (item.column_parameters, exact_constraints),
             ancestor_visible => True,
             position => grid_position, sibling_count => column_children);
        end;
      end if;  -- Previous title/Grid Scroll route or full Layouts Box.
      item.captured := True;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_locked;

  function frozen (item : Candidate) return Frozen_Inputs is
  begin
    if not item.captured or else item.settlement_started then
      raise Program_Error with
        "Guiyom.Scroll_Viewport.Prepared: inputs unavailable";
    end if;
    return item.inputs;
  end frozen;

  function project
    (values : Frozen_Inputs; measured_content : Guiyom.Size)
    return Projection
  is
    result : constant View_Projection :=
      project_view
        (values.horizontal, values.vertical, values.allocation,
         measured_content,
         values.horizontal_scroll, values.vertical_scroll);
  begin
    return
      (content => result.content, clip => result.clip,
       horizontal_scroll => result.horizontal,
       vertical_scroll => result.vertical);
  end project;

  procedure prepare_nested (item : in out Candidate) is
    grid_measurement : Guiyom.Measure_Result;
    input : Box_Plan.Child_Inputs
      (1 .. (if item.title = null then 1 else 2));
    exact_constraints : Guiyom.Measure_Constraints;
    rects : Box_Plan.Rectangles (input'Range);
    grid_position : constant Positive := input'Last;
  begin
    if not item.captured or else item.settlement_started or else
      item.nested_attempted or else
      (if item.log_label_mode then item.prepared_log_label = null
       elsif item.layouts_mode or else item.navigation_mode or else
         item.flat_labels_mode or else item.generic_content_mode then
         item.prepared_box = null or else
         (item.form_active and then item.prepared_form = null)
       else item.prepared_grid = null)
    then
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: invalid prepare";
    end if;
    item.nested_attempted := True;
    if item.log_label_mode then
      Title_Stage.prepare(item.prepared_log_label.all);
      item.column_measurement :=
        Title_Stage.prepared_measurement(item.prepared_log_label.all);
      item.projected := project
        (item.inputs, item.column_measurement.preferred);
      if not item.measurement_only then
        Title_Stage.set_allocation
          (item.prepared_log_label.all, item.projected.content);
      end if;
      item.nested_complete := True;
      return;
    end if;
    if item.layouts_mode or else item.navigation_mode or else
      item.flat_labels_mode or else item.generic_content_mode then
      if item.form_active then
        Form_Stage.prepare_measurement(item.prepared_form.all);
        Box_Stage.supply_external_form_measure
          (item.prepared_box.all, Guiyom.Widget.Widget_Access(item.layouts_form),
           Form_Stage.prepared_measurement(item.prepared_form.all));
      end if;
      Box_Stage.prepare(item.prepared_box.all);
      item.column_measurement :=
        Box_Stage.prepared_measurement(item.prepared_box.all);
      item.projected := project
        (item.inputs, item.column_measurement.preferred);
      if not item.measurement_only then
        Box_Stage.set_allocation
          (item.prepared_box.all, item.projected.content);
      end if;
      if item.form_active and then not item.measurement_only then
        Form_Stage.set_allocation
          (item.prepared_form.all,
           Box_Stage.external_form_allocation
             (item.prepared_box.all, Guiyom.Widget.Widget_Access(item.layouts_form)));
      end if;
      item.nested_complete := True;
      return;
    end if;
    if item.prepared_title /= null then
      Title_Stage.prepare(item.prepared_title.all);
      item.title_measurement :=
        Title_Stage.prepared_measurement(item.prepared_title.all);
      input(1) :=
        (measurement => item.title_measurement,
         grow => item.title_grow, visible => True);
    end if;
    Grid_Stage.prepare_child_measurements(item.prepared_grid.all);
    Grid_Stage.prepare_grid_measurement(item.prepared_grid.all);
    grid_measurement := Grid_Stage.measured_grid(item.prepared_grid.all);
    exact_constraints :=
      (horizontal =>
         (minimum => 0, maximum =>
           (if item.inputs.horizontal = Scrollable
            then Guiyom.unbounded_limit
            else Guiyom.finite_limit
              (Guiyom.Extent(item.inputs.allocation.width)))),
       vertical =>
         (minimum => 0, maximum =>
           (if item.inputs.vertical = Scrollable
            then Guiyom.unbounded_limit
            else Guiyom.finite_limit
              (Guiyom.Extent(item.inputs.allocation.height)))));
    input(grid_position) :=
      (measurement => grid_measurement,
       grow => item.grid_grow,
       visible => item.grid_visible);
    item.column_measurement := Guiyom.Widget.compose_measure_result
      (Box_Plan.measure(item.column_parameters, input),
       item.column_policy, exact_constraints);
    item.projected := project
      (item.inputs, item.column_measurement.preferred);
    rects := Box_Plan.arrange
      (item.column_parameters, input, item.projected.content);
    if item.prepared_title /= null then
      item.title_allocation := rects(1);
      Title_Stage.set_allocation
        (item.prepared_title.all, item.title_allocation);
    end if;
    item.grid_allocation := rects(grid_position);
    Grid_Stage.set_allocation
      (item.prepared_grid.all, item.grid_allocation);
    Grid_Stage.prepare_cell_allocations(item.prepared_grid.all);
    item.nested_complete := True;
  end prepare_nested;

  function nested_ready_locked (item : Candidate) return Boolean is
  begin
    return item.nested_complete and then not item.settlement_started and then
      (if item.log_label_mode then
         item.prepared_log_label /= null and then
         Title_Stage.is_current_locked(item.prepared_log_label.all)
       elsif item.layouts_mode or else item.navigation_mode or else
         item.flat_labels_mode or else item.generic_content_mode then
         item.prepared_box /= null and then
         (not item.form_active or else
          (item.prepared_form /= null and then
           Form_Stage.is_current_locked(item.prepared_form.all))) and then
         Box_Stage.is_current_locked(item.prepared_box.all) and then
         Box_Stage.guarded_publication_ready(item.prepared_box.all)
       else
         item.prepared_grid /= null and then
         (item.title = null or else
          (item.prepared_title /= null and then
           Title_Stage.is_current_locked(item.prepared_title.all))) and then
         Grid_Stage.is_publishable_locked(item.prepared_grid.all)) and then
      is_current_locked(item);
  end nested_ready_locked;

  function measured_column (item : Candidate) return Guiyom.Measure_Result is
  begin
    if not item.nested_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: no Column measure";
    end if;
    return item.column_measurement;
  end measured_column;

  function measured_viewport (item : Candidate)
    return Guiyom.Measure_Result is
    preferred : Guiyom.Size;
  begin
    if not item.nested_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: no measure";
    end if;
    -- Original Scroll_ViewPort.on_measure takes maximum_or for each axis,
    -- then the public Widget measurement composes its captured size policy.
    -- Never consult a live Widget, Context or Provider off root LCBS.
    preferred :=
      (width => Guiyom.Widget.maximum_or
         (item.inputs.constraints.horizontal,
          item.column_measurement.preferred.width),
       height => Guiyom.Widget.maximum_or
         (item.inputs.constraints.vertical,
          item.column_measurement.preferred.height));
    return Guiyom.Widget.compose_measure_result
      ((minimum => (0, 0), preferred => preferred),
       item.viewport_policy, item.inputs.constraints);
  end measured_viewport;

  function matches_allocation
    (item : Candidate; allocation : Guiyom.Rect) return Boolean is
  begin
    return item.nested_complete and then not item.settlement_started and then
      allocation = item.inputs.allocation;
  end matches_allocation;

  function nested_grid_allocation (item : Candidate) return Guiyom.Rect is
  begin
    if not item.nested_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: no Grid allocation";
    end if;
    return item.grid_allocation;
  end nested_grid_allocation;

  function prepared_projection (item : Candidate) return Projection is
  begin
    if not item.nested_complete or else item.settlement_started then
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: no projection";
    end if;
    return item.projected;
  end prepared_projection;

  function expected_axes (item : Candidate)
    return Guiyom.Widget.Scroll.Prepared.Pair_Observation is
  begin
    if not item.captured or else item.settlement_started then
      raise Program_Error with "Scroll prepared: unavailable axis snapshot";
    end if;
    return
      (horizontal =>
         (value => item.inputs.horizontal_scroll,
          revision => item.inputs.horizontal_revision),
       vertical =>
         (value => item.inputs.vertical_scroll,
          revision => item.inputs.vertical_revision));
  end expected_axes;

  function cached_axes_locked (self : not null Scroll_Viewport_Access)
    return Guiyom.Widget.Scroll.Prepared.Pair_Observation
  is
  begin
    if not self.prepared_cache_valid and then
      not self.prepared_measurement_only_valid
    then
      raise Program_Error with "Scroll prepared: no published axis cache";
    end if;
    return
      (horizontal =>
         (value => self.prepared_h_scroll,
          revision => self.prepared_h_revision),
       vertical =>
         (value => self.prepared_v_scroll,
          revision => self.prepared_v_revision));
  end cached_axes_locked;

  function can_publish_pair
    (item : Candidate; guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard)
    return Boolean is
  begin
    return item.nested_complete and then not item.published and then
      not item.settlement_started and then not item.nested_parent and then
      -- A nested candidate is captured/validated but has no Window-owned
      -- full-tree publication route yet. It must never independently write
      -- geometry or the paired Scroll Contexts.
      Guiyom.Widget.Scroll.Prepared.matches(guard, expected_axes(item)) and then
      Guiyom.Widget.Scroll.Prepared.geometry_pair_admissible
        (guard, item.inputs.allocation.width, item.projected.content.width,
         item.inputs.allocation.height, item.projected.content.height);
  end can_publish_pair;

  -- One callback-free Widget publication body shared by the existing
  -- direct pair guard and the exact nested multi-axis Window owner.
  -- Both callers preflight every scalar and axis revision before entering.
  procedure publish_widget_values_locked
    (item : in out Candidate;
     viewport_measure : Guiyom.Measure_Result;
     observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation)
  is
    size : constant Guiyom.Size :=
      (width => Guiyom.Extent(item.inputs.allocation.width),
       height => Guiyom.Extent(item.inputs.allocation.height));
  begin
    if item.log_label_mode then
      Title_Stage.publish_locked(item.prepared_log_label.all);
    elsif item.layouts_mode or else item.navigation_mode or else
      item.flat_labels_mode or else item.generic_content_mode then
      if item.form_active then
        Form_Stage.publish_locked(item.prepared_form.all);
      end if;
      Box_Stage.publish_locked(item.prepared_box.all);
    else
      if item.prepared_title /= null then
        Title_Stage.publish_locked(item.prepared_title.all);
      end if;
      Grid_Stage.publish_locked(item.prepared_grid.all);
      Guiyom.Widget.Object(item.column.all).measure_result :=
        item.column_measurement;
      Guiyom.Widget.commit_geometry
        (Guiyom.Widget.Object(item.column.all), item.projected.content);
    end if;
    item.viewport.measure_result := viewport_measure;
    Guiyom.Widget.commit_geometry
      (Guiyom.Widget.Object(item.viewport.all), item.inputs.allocation);
    commit_content_measurement
      (Object(item.viewport.all), item.column_measurement.preferred,
       item.child_constraints);
    item.viewport.has_arranged_viewport := True;
    item.viewport.last_viewport_w := size.width;
    item.viewport.last_viewport_h := size.height;

    item.viewport.prepared_layouts_mode := item.layouts_mode;
    item.viewport.prepared_navigation_mode := item.navigation_mode;
    item.viewport.prepared_flat_labels_mode := item.flat_labels_mode;
    item.viewport.prepared_generic_content_mode := item.generic_content_mode;
    item.viewport.prepared_log_label_mode := item.log_label_mode;
    item.viewport.prepared_boundary := item.boundary;
    item.viewport.prepared_generation := item.generation;
    item.viewport.prepared_revision := item.viewport_revision;
    item.viewport.prepared_column_revision :=
      (if item.log_label_mode then item.log_label_revision
       else item.column_revision);
    item.viewport.prepared_theme_revision := item.theme_revision;
    item.viewport.prepared_scales := item.scales;
    item.viewport.prepared_h_scroll := observed.horizontal.value;
    item.viewport.prepared_v_scroll := observed.vertical.value;
    item.viewport.prepared_h_revision := observed.horizontal.revision;
    item.viewport.prepared_v_revision := observed.vertical.revision;
    item.viewport.prepared_cache_valid := True;
    item.viewport.prepared_measurement_only_valid := False;
    item.published := True;
  end publish_widget_values_locked;

  procedure publish_locked
    (item : in out Candidate;
     guard : in out Guiyom.Widget.Scroll.Prepared.Pair_Guard)
  is
    viewport_measure : Guiyom.Measure_Result;
  begin
    if not can_publish_pair(item, guard) or else
      item.viewport = null or else
      (if item.log_label_mode then item.prepared_log_label = null
       elsif item.layouts_mode or else item.navigation_mode or else
         item.flat_labels_mode or else item.generic_content_mode then item.prepared_box = null or else
           (item.form_active and then item.prepared_form = null)
       else item.grid = null)
    then
      raise Program_Error with "Scroll prepared: invalid root publication";
    end if;
    viewport_measure := Guiyom.Widget.compose_measure_result
      ((minimum => (0, 0),
        preferred => (Guiyom.Extent(item.inputs.allocation.width),
                      Guiyom.Extent(item.inputs.allocation.height))),
       item.viewport_policy, item.inputs.constraints);
    Guiyom.Widget.Scroll.Prepared.set_geometry_pair
      (guard, item.inputs.allocation.width, item.projected.content.width,
       item.inputs.allocation.height, item.projected.content.height);
    publish_widget_values_locked
      (item, viewport_measure, Guiyom.Widget.Scroll.Prepared.observe_pair(guard));
  end publish_locked;

  function batch_nested_ready (item : Candidate) return Boolean is
  begin
    return item.nested_parent and then not item.measurement_only and then
      item.nested_complete and then
      not item.settlement_started and then not item.published and then
      item.viewport /= null and then
      -- Retained candidates were already validated under Window LCBS.
      -- Never acquire a Widget boundary with an axis mutex already held.
      (if item.log_label_mode then
         item.prepared_log_label /= null
       elsif item.layouts_mode or else item.navigation_mode or else
         item.flat_labels_mode or else item.generic_content_mode then
         item.prepared_box /= null and then
         (not item.form_active or else item.prepared_form /= null) and then
         Box_Stage.guarded_publication_ready(item.prepared_box.all)
       else item.prepared_grid /= null);
  end batch_nested_ready;

  function can_publish_nested
    (item : Candidate; guard : Guiyom.Widget.Scroll.Prepared.Multi_Guard)
    return Boolean
  is
    values : constant Guiyom.Widget.Scroll.Prepared.Pair_Geometries (1 .. 1) :=
      [1 => (h_viewport => item.inputs.allocation.width,
             h_content => item.projected.content.width,
             v_viewport => item.inputs.allocation.height,
             v_content => item.projected.content.height)];
    expected : constant Guiyom.Widget.Scroll.Prepared.Pair_Observations
      (1 .. 1) := [1 => expected_axes(item)];
  begin
    return batch_nested_ready(item) and then
      Guiyom.Widget.Scroll.Prepared.matches(guard, expected) and then
      Guiyom.Widget.Scroll.Prepared.geometries_admissible(guard, values);
  end can_publish_nested;

  procedure publish_nested_locked
    (item : in out Candidate;
     guard : in out Guiyom.Widget.Scroll.Prepared.Multi_Guard)
  is
    values : constant Guiyom.Widget.Scroll.Prepared.Pair_Geometries (1 .. 1) :=
      [1 => (h_viewport => item.inputs.allocation.width,
             h_content => item.projected.content.width,
             v_viewport => item.inputs.allocation.height,
             v_content => item.projected.content.height)];
  begin
    if not can_publish_nested(item, guard) then
      raise Program_Error with "Scroll prepared: invalid nested publication";
    end if;
    -- Single-Viewport path shares the exact same post-axis Widget writer.
    Guiyom.Widget.Scroll.Prepared.set_geometries(guard, values);
    publish_nested_after_axes_locked
      (item, Guiyom.Widget.Scroll.Prepared.observe_pair(guard, 1));
  end publish_nested_locked;

  -- The Window already performed a single revision/capacity preflight of
  -- every pair and committed their geometry under its held Multi_Guard.
  -- This callback-free path may write *only* the candidate's Widget values.
  procedure publish_nested_after_axes_locked
    (item : in out Candidate;
     observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation)
  is
  begin
    if not batch_nested_ready(item) then
      raise Program_Error with
        "Scroll prepared: invalid post-axis batch publication";
    end if;
    publish_widget_values_locked
      (item, measured_viewport(item), observed);
  end publish_nested_after_axes_locked;

  procedure publish_measurement_locked (item : in out Candidate) is
  begin
    if not item.measurement_only or else
      (not item.log_label_mode and then not item.flat_labels_mode and then
       not item.generic_content_mode) or else
      not item.nested_parent or else not item.nested_complete or else
      item.published or else item.settlement_started or else
      (if item.log_label_mode then item.prepared_log_label = null
       else item.prepared_box = null or else
         (item.form_active and then item.prepared_form = null) or else
         not Box_Stage.guarded_publication_ready(item.prepared_box.all))
    then
      raise Program_Error with "Scroll prepared: invalid hidden publication";
    end if;
    -- The Window has preflighted the entire root and all four axis revisions.
    -- Keep the last arranged Viewport, Label and both Contexts unchanged.
    if item.log_label_mode then
      Title_Stage.publish_measurement_locked(item.prepared_log_label.all);
    else
      if item.form_active then
        Form_Stage.publish_locked(item.prepared_form.all);
      end if;
      Box_Stage.publish_stack_measurement_locked(item.prepared_box.all);
    end if;
    item.viewport.measure_result := measured_viewport(item);
    commit_content_measurement
      (Object(item.viewport.all), item.column_measurement.preferred,
       item.child_constraints);
    item.viewport.prepared_layouts_mode := False;
    item.viewport.prepared_navigation_mode := False;
    item.viewport.prepared_flat_labels_mode := item.flat_labels_mode;
    item.viewport.prepared_generic_content_mode := item.generic_content_mode;
    item.viewport.prepared_log_label_mode := item.log_label_mode;
    item.viewport.prepared_boundary := item.boundary;
    item.viewport.prepared_generation := item.generation;
    item.viewport.prepared_revision := item.viewport_revision;
    item.viewport.prepared_column_revision :=
      (if item.log_label_mode then item.log_label_revision else item.column_revision);
    item.viewport.prepared_theme_revision := item.theme_revision;
    item.viewport.prepared_scales := item.scales;
    item.viewport.prepared_h_scroll := item.inputs.horizontal_scroll;
    item.viewport.prepared_v_scroll := item.inputs.vertical_scroll;
    item.viewport.prepared_h_revision := item.inputs.horizontal_revision;
    item.viewport.prepared_v_revision := item.inputs.vertical_revision;
    item.viewport.prepared_cache_valid := False;
    item.viewport.prepared_measurement_only_valid := True;
    item.published := True;
  end publish_measurement_locked;

  function measurement_cache_current_locked_impl
    (self : not null Scroll_Viewport_Access;
     boundary, expected_parent : not null Guiyom.Widget.Widget_Access;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    effectively_visible : Boolean;
  begin
    if published_root_revision /= null and then
      (published_root_revision.all = Interfaces.Unsigned_64'Last or else
       boundary.layout_input_revision = Interfaces.Unsigned_64'Last)
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_measurement_only_valid and then
        not self.prepared_cache_valid and then
        self.prepared_generic_content_mode = allow_generic_content and then
        (self.prepared_log_label_mode or else self.prepared_flat_labels_mode or else
         self.prepared_generic_content_mode)
        and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then
        self.parent = expected_parent and then
        Guiyom.Widget.prepared_visibility_locked
          (self.all, boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
        and then not effectively_visible and then
        expected_parent /= boundary and then
        parent_position <= Natural(expected_parent.children.length) and then
        expected_parent.children(parent_position) = Guiyom.Widget.Widget_Access(self)
        and then (allow_generic_content or else
          (parent_position = 1 and then expected_parent.is_visible and then
           Natural(expected_parent.children.length) = 2))
        and then self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_revision and then
        (allow_generic_content or else self.is_visible) and then
        (if allow_generic_content then self.all'Tag = Object'Tag and then
           self.vertical_policy = Scrollable
         else policy_supported_locked(self)) and then
        Natural(self.children.length) = 1 and then

        self.children(1).is_visible and then
        self.children(1).layout_input_revision = self.prepared_column_revision
        and then self.children(1).parent =
          Guiyom.Widget.Widget_Access(self) and then
        (if self.prepared_log_label_mode then
           self.children(1).all'Tag = Guiyom.Widget.Label.Object'Tag and then
           Title_Stage.measurement_cache_current_locked
             (Guiyom.Widget.Label.Label_Access(self.children(1)))
         elsif self.prepared_generic_content_mode then
           generic_content_topology_supported_locked(self.children(1), boundary)
           and then generic_form_cache_current_locked
             (self.children(1), boundary, measurement_only => True,
              published_root_revision => published_root_revision)
           and then Box_Stage.scroll_content_measurement_cache_current_locked
             (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
              Guiyom.Widget.Widget_Access(self), boundary,
              allow_generic_content => True, allow_external_form => True,
              allow_direct_expander => True,
              published_root_revision => published_root_revision)
         else self.horizontal_policy = Scrollable and then
           flat_labels_shape_locked(self.children(1)) and then
           Box_Stage.scroll_content_measurement_cache_current_locked
             (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
              Guiyom.Widget.Widget_Access(self), boundary,
              published_root_revision => published_root_revision));
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end measurement_cache_current_locked_impl;

  function measurement_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary, expected_parent : not null Guiyom.Widget.Widget_Access;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean
  is
  begin
    return measurement_cache_current_locked_impl
      (self, boundary, expected_parent, parent_position, allow_generic_content);
  end measurement_cache_current_locked;

  function geometry_measurement_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary, expected_parent : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean
  is
  begin
    return measurement_cache_current_locked_impl
      (self, boundary, expected_parent, parent_position, allow_generic_content,
       published_root_revision);
  end geometry_measurement_cache_current_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if item.layouts_mode or else item.navigation_mode or else
      item.flat_labels_mode or else item.generic_content_mode then
      if not item.published or else item.settlement_started then
        raise Program_Error with
          "Guiyom.Scroll_Viewport.Prepared: incomplete layout publication";
      end if;
      -- Never run post-publication callbacks while Window LCBS or either
      -- paired Scroll axis mutex is owned.
      if item.form_active then
        Form_Stage.complete_publication(item.prepared_form.all);
      end if;
      Box_Stage.complete_publication(item.prepared_box.all);
    end if;
  end complete_publication;

  function axis_geometry_matches
    (actual, expected : Guiyom.Widget.Scroll.Prepared.Observation) return Boolean is
  begin
    return actual.revision /= Interfaces.Unsigned_64'Last and then
      expected.revision /= Interfaces.Unsigned_64'Last and then
      actual.value.viewport_extent = expected.value.viewport_extent and then
      actual.value.content_extent = expected.value.content_extent and then
      actual.value.line_step = expected.value.line_step;
  end axis_geometry_matches;

  function cache_current_locked_impl
    (self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean
  is
    parent : constant Guiyom.Widget.Widget_Access :=
      (if expected_parent = null then boundary else expected_parent);
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if published_root_revision /= null and then
      (published_root_revision.all = Interfaces.Unsigned_64'Last or else
       boundary.layout_input_revision = Interfaces.Unsigned_64'Last)
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_cache_valid and then
        self.prepared_generic_content_mode = allow_generic_content and then
        (not allow_generic_content or else expected_parent /= null) and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then
        self.parent = parent and then
        (expected_parent = null or else
         (parent /= boundary and then
          (not allow_generic_content or else parent.is_visible) and then
          parent_position <= Natural(parent.children.length) and then
          parent.children(parent_position) = Guiyom.Widget.Widget_Access(self)
          and then (allow_generic_content or else
            (parent_position = 1 and then Natural(parent.children.length) = 2)))) and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision = self.prepared_revision and then
        self.is_visible and then Natural(self.children.length) = 1 and then
        (if self.prepared_log_label_mode then
           self.children(1).all'Tag = Guiyom.Widget.Label.Object'Tag and then
           self.children(1).children.is_empty and then
           self.children(1).is_visible and then
           Title_Stage.cache_current_locked
             (Guiyom.Widget.Label.Label_Access(self.children(1)))
         else
        self.children(1).all'tag =
          Guiyom.Widget.Layout.Column.Object'tag and then
        self.children(1).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.children(1).reclaim_requested and then
        self.children(1).layout_input_revision =
          self.prepared_column_revision and then
        self.children(1).is_visible and then
        (if self.prepared_layouts_mode then
           layouts_shape_locked (self.children(1))
         elsif self.prepared_navigation_mode then
           navigation_shape_locked(self.children(1))
         elsif self.prepared_generic_content_mode then
           self.vertical_policy = Scrollable and then
           generic_content_topology_supported_locked(self.children(1), boundary)
         elsif self.prepared_flat_labels_mode then
           self.horizontal_policy = Scrollable and then
           self.vertical_policy = Scrollable and then
           flat_labels_shape_locked(self.children(1))
         else
           Natural(self.children(1).children.length) in 1 .. 2 and then
           (Natural(self.children(1).children.length) = 1 or else
            (self.children(1).children(1).all'tag =
               Guiyom.Widget.Label.Object'tag and then
             self.children(1).children(1).is_visible and then
             self.children(1).children(1).children.is_empty and then
             Title_Stage.cache_current_locked
               (Guiyom.Widget.Label.Label_Access
                 (self.children(1).children(1))))) and then
           self.children(1).children
             (Natural(self.children(1).children.length)).all'tag =
               Guiyom.Widget.Layout.Grid.Object'tag));
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales and then
          (if self.prepared_log_label_mode then
             True
           elsif self.prepared_layouts_mode then
             Box_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
                expected_parent => Guiyom.Widget.Widget_Access(self),
                boundary => boundary, allow_direct_grid => True,
                allow_frame_box => True, allow_external_form => True,
                allow_direct_stack => True, allow_direct_split => True,
              published_root_revision => published_root_revision)
             and then Form_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Form.Form_Access
                  (self.children(1).children(5)),
                expected_parent => self.children(1), boundary => boundary,
                published_root_revision => published_root_revision)
           elsif self.prepared_navigation_mode then
             Box_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
                expected_parent => Guiyom.Widget.Widget_Access(self),
                boundary => boundary, allow_direct_expander => True,
                allow_nested_box => False,
              published_root_revision => published_root_revision)
           elsif self.prepared_generic_content_mode then
             Box_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
                expected_parent => Guiyom.Widget.Widget_Access(self),
                boundary => boundary, allow_nested_box => True,
                allow_frame_box => True, allow_flow => True, allow_direct_split => True,
                allow_menu_page => Box_Stage.menu_page_shape_locked
                  (Guiyom.Widget.Layout.Box.Box_Access(self.children(1))),
                allow_direct_grid => True, allow_direct_stack => True,
                allow_external_form => True, allow_direct_expander => True,
                complete_root_qualified => True,
              published_root_revision => published_root_revision) and then
             generic_form_cache_current_locked
               (self.children(1), boundary, measurement_only => False,
              published_root_revision => published_root_revision)
           elsif self.prepared_flat_labels_mode then
             Box_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Box.Box_Access(self.children(1)),
                expected_parent => Guiyom.Widget.Widget_Access(self),
                boundary => boundary, allow_nested_box => False,
              published_root_revision => published_root_revision)
           else
             Grid_Stage.cache_current_locked
               (Guiyom.Widget.Layout.Grid.Grid_Access
                  (self.children(1).children
                     (Natural(self.children(1).children.length))),
                expected_parent => self.children(1), boundary => boundary,
                position => Natural(self.children(1).children.length),
                sibling_count => Natural(self.children(1).children.length)));
      end if;
      if current then
        declare
          guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard;
          observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation;
        begin
          Guiyom.Widget.Scroll.Prepared.acquire_pair
            (self.h_scroll, self.v_scroll, guard);
          observed := Guiyom.Widget.Scroll.Prepared.observe_pair(guard);
          if published_root_revision = null then
            current :=
              observed.horizontal.value = self.prepared_h_scroll and then
              observed.vertical.value = self.prepared_v_scroll and then
              observed.horizontal.revision = self.prepared_h_revision and then
              observed.vertical.revision = self.prepared_v_revision;
          else
            -- Local non-offset proof is necessary but not sufficient: Window
            -- repeats all owner axes atomically before accepting the seed.
            current := axis_geometry_matches
              (observed.horizontal,
               (value => self.prepared_h_scroll, revision => self.prepared_h_revision))
              and then axis_geometry_matches
              (observed.vertical,
               (value => self.prepared_v_scroll, revision => self.prepared_v_revision));
          end if;
          Guiyom.Widget.Scroll.Prepared.release_pair(guard);
        end;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end cache_current_locked_impl;

  function cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean
  is
  begin
    return cache_current_locked_impl
      (self, boundary, expected_parent, parent_position, allow_generic_content);
  end cache_current_locked;

  function geometry_cache_current_locked
    (self : not null Scroll_Viewport_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64;
     expected_parent : Guiyom.Widget.Widget_Access := null;
     parent_position : Positive := 1;
     allow_generic_content : Boolean := False)
    return Boolean
  is
  begin
    return cache_current_locked_impl
      (self, boundary, expected_parent, parent_position, allow_generic_content,
       published_root_revision);
  end geometry_cache_current_locked;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    effectively_visible : Boolean;
  begin
    if not item.captured or else item.settlement_started or else
      item.viewport = null or else item.parent = null or else
      (if item.log_label_mode then
         item.log_label = null or else item.prepared_log_label = null
       elsif item.layouts_mode or else item.navigation_mode or else
         item.flat_labels_mode or else item.generic_content_mode then
         item.column = null or else
         item.prepared_box = null or else
         (item.form_active and then item.prepared_form = null)
       else item.grid = null) or else item.boundary = null
    then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.viewport.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.boundary.lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.boundary.reclaim_requested and then
        item.boundary.layout_input_revision = item.boundary_revision and then
        item.viewport.lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.viewport.reclaim_requested and then
        item.viewport.parent = item.parent and then
        item.parent_position <= Natural(item.parent.children.length) and then
        item.parent.children(item.parent_position) =
          Guiyom.Widget.Widget_Access(item.viewport) and then
        item.parent.layout_input_revision = item.parent_revision and then
        (if item.nested_parent then
           item.parent /= item.boundary and then
           item.parent.lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           not item.parent.reclaim_requested and then
           (item.parent.is_visible or else
            (item.generic_content_mode and then item.measurement_only)) and then
            (not item.measurement_only or else
             (Guiyom.Widget.prepared_visibility_locked
                (item.viewport.all, item.boundary, item.generation,
                 Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
              and then not effectively_visible)) and then
           item.parent.text_layout_factory = item.factory
         else
           item.parent = item.boundary and then
           item.parent_position = 1 and then
           Natural(item.boundary.children.length) = 1) and then
        item.viewport.layout_input_revision = item.viewport_revision and then
        item.viewport.is_visible = item.viewport_visible and then
        item.viewport.text_layout_factory = item.factory and then
        item.boundary.text_layout_factory = item.factory and then
        item.viewport.horizontal_policy = item.inputs.horizontal and then
        item.viewport.vertical_policy = item.inputs.vertical and then
        (not item.measurement_only or else
         (child_axis_constraints
            (item.inputs.horizontal, item.inputs.constraints.horizontal,
             item.viewport.has_arranged_viewport, item.viewport.last_viewport_w)
              = item.child_constraints.horizontal and then
          child_axis_constraints
            (item.inputs.vertical, item.inputs.constraints.vertical,
             item.viewport.has_arranged_viewport, item.viewport.last_viewport_h)
              = item.child_constraints.vertical)) and then
        Natural(item.viewport.children.length) = 1 and then
        (if item.log_label_mode then
           item.viewport.children(1) =
             Guiyom.Widget.Widget_Access(item.log_label) and then
           Guiyom.Widget.Widget_Access(item.log_label).all'Tag =
             Guiyom.Widget.Label.Object'Tag and then
           Guiyom.Widget.Object(item.log_label.all).parent =
             Guiyom.Widget.Widget_Access(item.viewport) and then
           Guiyom.Widget.Object(item.log_label.all).lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           not Guiyom.Widget.Object(item.log_label.all).reclaim_requested and then
           Guiyom.Widget.Object(item.log_label.all).is_visible and then
           Guiyom.Widget.Object(item.log_label.all).children.is_empty and then
           Guiyom.Widget.Object(item.log_label.all).layout_input_revision =
             item.log_label_revision and then
           Guiyom.Widget.Object(item.log_label.all).text_layout_factory =
             item.factory and then
           Title_Stage.is_current_locked(item.prepared_log_label.all)
         else
        item.viewport.children(1) =
          Guiyom.Widget.Widget_Access(item.column) and then
        Guiyom.Widget.Object(item.column.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not Guiyom.Widget.Object(item.column.all).reclaim_requested and then
        Guiyom.Widget.Object(item.column.all).parent = Guiyom.Widget.Widget_Access(item.viewport) and then
        Guiyom.Widget.Object(item.column.all).layout_input_revision = item.column_revision and then
        Guiyom.Widget.Object(item.column.all).is_visible = item.column_visible and then
        Guiyom.Widget.Object(item.column.all).text_layout_factory = item.factory and then
        Guiyom.Widget.Object(item.column.all).size_policy = item.column_policy and then
        (if item.layouts_mode then
           layouts_shape_locked
             (Guiyom.Widget.Widget_Access(item.column)) and then
           item.prepared_box /= null and then item.prepared_form /= null and then
           Guiyom.Widget.Object(item.column.all).children(5) =
             Guiyom.Widget.Widget_Access(item.layouts_form) and then
           Box_Stage.is_current_locked(item.prepared_box.all) and then
           Form_Stage.is_current_locked(item.prepared_form.all)
         elsif item.navigation_mode then
           navigation_shape_locked(Guiyom.Widget.Widget_Access(item.column)) and then
           item.prepared_box /= null and then
           Box_Stage.is_current_locked(item.prepared_box.all)
         elsif item.generic_content_mode then
           generic_content_topology_supported_locked
             (Guiyom.Widget.Widget_Access(item.column), item.boundary) and then
           generic_form_current_locked(item) and then
           item.prepared_box /= null and then
           Box_Stage.is_current_locked(item.prepared_box.all)
         elsif item.flat_labels_mode then
           item.inputs.horizontal = Scrollable and then
           flat_labels_shape_locked(Guiyom.Widget.Widget_Access(item.column))
           and then item.prepared_box /= null and then
           Box_Stage.is_current_locked(item.prepared_box.all)
         else
           Natural(Guiyom.Widget.Object(item.column.all).children.length) =
             (if item.title = null then 1 else 2) and then
           (item.title = null or else
             (Guiyom.Widget.Object(item.column.all).children(1) =
                Guiyom.Widget.Widget_Access(item.title) and then
              item.title.is_visible and then
              Guiyom.Widget.Object(item.title.all).layout_input_revision =
                item.title_revision and then
              item.prepared_title /= null and then
              Title_Stage.is_current_locked(item.prepared_title.all))) and then
           Box_Plan.capture_parameters_locked
             (Guiyom.Widget.Layout.Box.Object(item.column.all),
              Guiyom.Widget.Layout.Box.Vertical) = item.column_parameters and then
           (item.title = null or else
            Box_Plan.capture_grow_locked
              (Guiyom.Widget.Layout.Box.Object(item.column.all), 1) =
                item.title_grow) and then
           Box_Plan.capture_grow_locked
             (Guiyom.Widget.Layout.Box.Object(item.column.all),
              (if item.title = null then 1 else 2)) = item.grid_grow and then
           Guiyom.Widget.Object(item.column.all).children
             (if item.title = null then 1 else 2) =
               Guiyom.Widget.Widget_Access(item.grid) and then
           Guiyom.Widget.Object(item.grid.all).lifecycle_state =
             Guiyom.Protocol.Widget_Lifecycle.Alive and then
           not Guiyom.Widget.Object(item.grid.all).reclaim_requested and then
           Guiyom.Widget.Object(item.grid.all).parent =
             Guiyom.Widget.Widget_Access(item.column) and then
           Guiyom.Widget.Object(item.grid.all).layout_input_revision =
             item.grid_revision and then
           Guiyom.Widget.Object(item.grid.all).is_visible = item.grid_visible and then
           Guiyom.Widget.Object(item.grid.all).text_layout_factory =
             item.factory and then
           Guiyom.Widget.Layout.Grid.Prepared.topology_supported_locked(item.grid)));
      if current then
        declare
          guard : Guiyom.Widget.Scroll.Prepared.Pair_Guard;
          observed : Guiyom.Widget.Scroll.Prepared.Pair_Observation;
        begin
          Guiyom.Widget.Scroll.Prepared.acquire_pair
            (item.viewport.h_scroll, item.viewport.v_scroll, guard);
          observed := Guiyom.Widget.Scroll.Prepared.observe_pair(guard);
          current :=
            observed.horizontal.revision = item.inputs.horizontal_revision and then
            observed.vertical.revision = item.inputs.vertical_revision and then
            observed.horizontal.value = item.inputs.horizontal_scroll and then
            observed.vertical.value = item.inputs.vertical_scroll;
          Guiyom.Widget.Scroll.Prepared.release_pair(guard);
        end;
      end if;
      if current then
        item.boundary.capture_theme_locked(theme, revision);
        item.boundary.capture_scales_locked(scales);
        current := revision = item.theme_revision and then
          scales = item.scales;
      end if;
      if current then
        if not item.log_label_mode and then
          not item.layouts_mode and then not item.navigation_mode and then
          not item.flat_labels_mode and then not item.generic_content_mode
        then
          current := item.prepared_grid /= null and then
            Grid_Stage.is_current_locked(item.prepared_grid.all);
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.prepared_log_label = null and then
      item.log_label = null and then
      item.prepared_grid = null and then
      item.prepared_title = null and then
      item.prepared_box = null and then item.prepared_form = null and then
      item.layouts_form = null and then
      item.viewport = null and then item.column = null and then
      item.grid = null and then item.title = null and then
      not item.viewport_release_failed and then
      not item.column_release_failed and then
      not item.parent_held and then not item.parent_release_failed;
  end is_settled;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(first_error, error);
        failed := True;
      end if;
    end remember;
    procedure release_owned
      (slot : in out Guiyom.Widget.Widget_Access;
       attempted, release_failed : in out Boolean) is
    begin
      if slot /= null and then not attempted then
        attempted := True;
        release_failed := True;
        begin
          Guiyom.Widget.release_live(slot);
          slot := null;
          release_failed := False;
        exception
          when error : others => remember(error);
        end;
      end if;
    end release_owned;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    if item.log_label_mode then
      if item.prepared_log_label /= null then
        Title_Stage.settle(item.prepared_log_label.all);
        if not Title_Stage.is_settled(item.prepared_log_label.all) then
          raise Program_Error with
            "Guiyom.Scroll_Viewport.Prepared: log Label quarantined";
        end if;
        Title_Stage.dispose(item.prepared_log_label);
      end if;
      item.log_label := null;
    elsif item.layouts_mode or else item.navigation_mode or else
      item.flat_labels_mode or else item.generic_content_mode then
      -- The Box uniquely owns the complete Column/Expander/Buttons graph;
      -- for Layouts, the Form independently owns its cells.
      if item.prepared_form /= null then
        Form_Stage.settle(item.prepared_form.all);
        if not Form_Stage.is_settled(item.prepared_form.all) then
          raise Program_Error with
            "Guiyom.Scroll_Viewport.Prepared: Form quarantined";
        end if;
        Form_Stage.dispose(item.prepared_form);
      end if;
      item.layouts_form := null;
      if item.prepared_box /= null then
        Box_Stage.settle(item.prepared_box.all);
        if not Box_Stage.is_settled(item.prepared_box.all) then
          raise Program_Error with
            "Guiyom.Scroll_Viewport.Prepared: Column Box quarantined";
        end if;
        Box_Stage.dispose(item.prepared_box);
      end if;
      item.column := null; -- The Box held the only Column retain.
    else
      if item.prepared_grid /= null then
        Grid_Stage.settle(item.prepared_grid.all);
        if not Grid_Stage.is_settled(item.prepared_grid.all) then
          raise Program_Error with
            "Guiyom.Scroll_Viewport.Prepared: nested Grid quarantined";
        end if;
        Grid_Stage.dispose(item.prepared_grid);
      end if;
      -- The nested Grid owns its descendants. A separate Label candidate
      -- owns the optional title. Both must settle before ancestor holds.
      item.grid := null;
      if item.prepared_title /= null then
        Title_Stage.settle(item.prepared_title.all);
        if not Title_Stage.is_settled(item.prepared_title.all) then
          raise Program_Error with "Guiyom.Scroll_Viewport.Prepared: title quarantined";
        end if;
        Title_Stage.dispose(item.prepared_title);
      end if;
      item.title := null;
      declare
        column : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(item.column);
      begin
        release_owned
          (column, item.column_release_attempted, item.column_release_failed);
        if column = null then item.column := null; end if;
      end;
    end if; -- Previous Grid/title subtree uniquely owns the Column hold.
    if item.column = null and then not item.column_release_failed then
      declare
        viewport : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(item.viewport);
      begin
        release_owned
          (viewport, item.viewport_release_attempted,
           item.viewport_release_failed);
        if viewport = null then item.viewport := null; end if;
      end;
    end if;
    -- An uncertain Column/Grid/Viewport release must keep the parent Box
    -- alive. Once all descendants and the Viewport settle, its independent
    -- nested retain can be released exactly once.
    if item.viewport = null and then not item.viewport_release_failed and then
      item.parent_held
    then
      declare
        parent : Guiyom.Widget.Widget_Access := item.parent;
      begin
        release_owned
          (parent, item.parent_release_attempted,
           item.parent_release_failed);
        if parent = null then item.parent_held := False; end if;
      end;
    end if;
    if is_settled(item) then
      item.parent := null;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence(first_error);
    elsif not is_settled(item) then
      raise Program_Error with
        "Guiyom.Scroll_Viewport.Prepared: cleanup quarantined";
    end if;
  end settle;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with
        "Guiyom.Scroll_Viewport.Prepared: candidate still owns";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Scroll_Viewport.Prepared;
