-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Task_Identification;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Box.Prepared;
with Guiyom.Widget.Label;

package body Guiyom.Widget.Menu_View.Prepared is
  package Items renames Guiyom.Widget.Menu_Item_View.Prepared;
  package Boxes renames Guiyom.Widget.Layout.Box.Prepared;
  package Planning renames Guiyom.Widget.Layout.Box.Planning;
  use type Ada.Tags.Tag;
  use type Ada.Task_Identification.Task_Id;
  use type Ada.Containers.Count_Type;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Widget.Layout.Box.Box_Access;
  use type Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
  use type Items.Candidate_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;
  function is_compact_pane_locked
    (pane : Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    if boundary.lock_count = 0 or else
       boundary.lock_owner /= Ada.Task_Identification.Current_Task
    then
      raise Program_Error with "Menu_View.Prepared: exact held boundary required";
    end if;
    if pane = null or else pane.all'Tag /= Object'Tag or else
       pane.is_lock_boundary or else pane.cached_lock_target /= boundary
    then return False; end if;
    if pane.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       pane.parent /= boundary
    then return False; end if;
    declare view : Object renames Object(pane.all); begin
      if not view.compact or else not view.compact_child or else
         view.overflow /= Scroll_Overflow then return False; end if;
      require_content_locked(view);
    end;
    return True;
  end is_compact_pane_locked;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function member_locked (self : not null Menu_View_Access) return Boolean is
  begin
    -- Only receiver-owned fields precede the Column's independent authority.
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag and then
      self.overflow = Reject_Overflow and then not self.compact and then
      not self.compact_child and then not self.standalone and then
      self.popup_anchor = null and then self.scroll_area = null and then
      self.back_chrome = null and then self.inner_col /= null and then
      Guiyom.Widget.Object(self.all).children.length = 1 and then
      Guiyom.Widget.Object(self.all).children(1) =
        Guiyom.Widget.Widget_Access(self.inner_col);
  end member_locked;

  function column_shape_locked (self : not null Menu_View_Access) return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self.inner_col).all'Tag =
      Guiyom.Widget.Layout.Column.Object'Tag and then
      Guiyom.Widget.Object(self.inner_col.all).parent =
        Guiyom.Widget.Widget_Access(self) and then
      Natural(Guiyom.Widget.Object(self.inner_col.all).children.length) <= 253;
  end column_shape_locked;

  function row_shape_locked (row : not null Guiyom.Widget.Widget_Access)
    return Boolean is
  begin
    -- Caller has proved authority for row and its owned Label before this query.
    return is_separator_locked(row) or else
      (row.all'Tag = Guiyom.Widget.Menu_Item_View.Object'Tag and then
       Items.topology_supported_locked(Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row)));
  end row_shape_locked;

  function topology_supported_locked (self : not null Menu_View_Access)
    return Boolean is
    cost : Natural := 0;
  begin
    if not member_locked(self) or else not column_shape_locked(self) then
      return False;
    end if;
    for row of Guiyom.Widget.Object(self.inner_col.all).children loop
      if row.parent /= Guiyom.Widget.Widget_Access(self.inner_col) or else
        not row_shape_locked(row)
      then return False; end if;
      cost := cost + (if is_separator_locked(row) then 1 else 2);
      if cost > 253 then return False; end if;
    end loop;
    -- Necessary local bound only: the complete original root must still fit256.
    return True;
  end topology_supported_locked;

  function live_metadata
    (node, parent : not null Guiyom.Widget.Widget_Access;
     factory : Guiyom.Text_Layout_Factory.Factory_Access) return Boolean is
  begin
    return node.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
      not node.reclaim_requested and then node.parent = parent and then
      node.layout_input_revision /= Interfaces.Unsigned_64'Last and then
      node.text_layout_factory = factory;
  end live_metadata;

  function authorized_row_shape
    (row, parent, boundary : not null Guiyom.Widget.Widget_Access;
     factory : Guiyom.Text_Layout_Factory.Factory_Access) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    result : Boolean := False;
  begin
    -- Row authority is already held. Read only its generic membership first.
    if not live_metadata(row, parent, factory) then return False; end if;
    if is_separator_locked(row) then return True; end if;
    if row.all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag or else
      row.children.length /= 1 then return False; end if;
    declare label : constant Guiyom.Widget.Widget_Access := row.children(1); begin
      Guiyom.Widget.try_acquire_on_boundary(label.all, boundary, token, acquired);
      if not acquired then return False; end if;
      begin
        result := live_metadata(label, row, factory) and then
          label.all'Tag = Guiyom.Widget.Label.Object'Tag and then
          label.children.is_empty and then row_shape_locked(row);
      exception when others => Guiyom.Widget.release(token); raise; end;
      Guiyom.Widget.release(token);
    end;
    return result;
  end authorized_row_shape;

  procedure capture_locked
    (item : in out Candidate; self : not null Menu_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect; constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean; measurement_only : Boolean := False)
  is
    token, column_token : Guiyom.Widget.Boundary_Lease;
    acquired, column_acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    cost : Natural := 0;
  begin
    if item.capture_attempted or else item.widget /= null or else
      item.settlement_started then
      raise Program_Error with "Guiyom.Menu_View.Prepared: nonempty candidate";
    end if;
    item.capture_attempted := True;
    Guiyom.validate(constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Menu_View.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Menu_View.Prepared: boundary changed";
    end if;
    begin
      if not member_locked(self) or else
        not live_metadata(Guiyom.Widget.Widget_Access(self), expected_parent,
          Guiyom.Widget.Object(self.all).text_layout_factory) or else
        not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self))
      then raise Program_Error with "Guiyom.Menu_View.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent; item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.factory := Guiyom.Widget.Object(self.all).text_layout_factory;
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.measurement_only := measurement_only;
      item.visible := measurement_only or else
        (ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible);
      item.constraints := constraints; item.allocation := allocation;
      boundary.capture_theme_locked(theme, item.theme_revision);
      boundary.capture_scales_locked(item.scales);
      item.column_constraints := Guiyom.Widget.loose_constraints
        (constraints, ordinary_inset(item.scales), ordinary_inset(item.scales));
      Guiyom.Widget.try_acquire_on_boundary
        (self.inner_col.all, boundary, column_token, column_acquired);
      if not column_acquired then
        raise Program_Error with "Guiyom.Menu_View.Prepared: Column boundary changed";
      end if;
      begin
        if not column_shape_locked(self) or else
          not live_metadata(Guiyom.Widget.Widget_Access(self.inner_col),
            Guiyom.Widget.Widget_Access(self), item.factory) or else
          not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self.inner_col))
        then raise Program_Error with "Guiyom.Menu_View.Prepared: unsupported Column";
        end if;
        item.column := self.inner_col;
        item.column_generation := column_token.generation;
        item.column_revision := Guiyom.Widget.Object(item.column.all).layout_input_revision;
        item.column_policy := Guiyom.Widget.Object(item.column.all).size_policy;
        item.parameters := Planning.capture_parameters_locked
          (Guiyom.Widget.Layout.Box.Object(item.column.all), Guiyom.Widget.Layout.Box.Vertical);
        item.row_constraints := Planning.child_constraints(item.parameters, item.column_constraints);
        -- Both enclosing holds are durable before allocation. Counts remain zero
        -- until all default-null slots exist; no resize after child acquisition.
        item.rows.Reserve_Capacity(Guiyom.Widget.Object(item.column.all).children.length);
        item.rows.Set_Length(Guiyom.Widget.Object(item.column.all).children.length);
        item.count := Natural(item.rows.length);
        for i in 1 .. item.count loop
          declare
            row : constant Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Object(item.column.all).children(i);
            row_token : Guiyom.Widget.Boundary_Lease;
            row_acquired : Boolean := False;
            ref : constant Row_Vectors.Reference_Type := item.rows.Reference(i);
            slot : Row_Slot renames ref.Element.all;
          begin
            Guiyom.Widget.try_acquire_on_boundary(row.all, boundary, row_token, row_acquired);
            if not row_acquired then
              raise Program_Error with "Guiyom.Menu_View.Prepared: row boundary changed";
            end if;
            begin
              if not authorized_row_shape(row, Guiyom.Widget.Widget_Access(item.column),
                boundary, item.factory) or else not Guiyom.Widget.retain_live(row)
              then raise Program_Error with "Guiyom.Menu_View.Prepared: unsupported row";
              end if;
              slot.widget := row;
              slot.generation := row_token.generation;
              slot.revision := row.layout_input_revision;
              slot.visible := row.is_visible;
              slot.separator := is_separator_locked(row);
              slot.policy := row.size_policy;
              slot.input.visible := slot.visible;
              slot.input.grow := Planning.capture_grow_locked
                (Guiyom.Widget.Layout.Box.Object(item.column.all), i);
              cost := cost + (if slot.separator then 1 else 2);
              if cost > 253 then
                raise Program_Error with "Guiyom.Menu_View.Prepared: row node budget";
              end if;
              if item.visible and then slot.visible and then not slot.separator then
                slot.candidate := Items.create;
                Items.capture_locked(slot.candidate.all,
                  Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row),
                  Guiyom.Widget.Widget_Access(item.column), boundary, allocation,
                  item.row_constraints, ancestor_visible => True,
                  measurement_only => measurement_only);
              end if;
            exception when others => Guiyom.Widget.release(row_token); raise; end;
            Guiyom.Widget.release(row_token);
          end;
        end loop;
        item.captured := True;
      exception when others => Guiyom.Widget.release(column_token); raise; end;
      Guiyom.Widget.release(column_token);
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end capture_locked;

  procedure require_prepared (item : Candidate) is
  begin
    if not item.prepared or else item.publication_attempted or else
      item.published or else item.widget = null or else item.column = null or else
      item.settlement_started
    then raise Program_Error with "Guiyom.Menu_View.Prepared: invalid prepared state";
    end if;
  end require_prepared;

  procedure prepare (item : in out Candidate) is
    state : Planning.Measurement_State;
    inset : constant Guiyom.Extent := ordinary_inset(item.scales);
    intrinsic : Guiyom.Measure_Result;
  begin
    if not item.captured or else item.attempted or else item.settlement_started then
      raise Program_Error with "Guiyom.Menu_View.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    if item.visible then
      for i in 1 .. item.count loop
        declare
          ref : constant Row_Vectors.Reference_Type := item.rows.Reference(i);
          slot : Row_Slot renames ref.Element.all;
        begin
          if slot.visible then
            if slot.separator then
              slot.input.measurement := Guiyom.Widget.compose_measure_result
                (separator_measurement(item.scales), slot.policy, item.row_constraints);
            else
              Items.prepare(slot.candidate.all);
              slot.input.measurement := Items.prepared_measurement(slot.candidate.all);
            end if;
          end if;
          Planning.include_measurement(state, slot.input);
        end;
      end loop;
      item.column_measurement := Guiyom.Widget.compose_measure_result
        (Planning.finish_measurement(state, item.parameters),
         item.column_policy, item.column_constraints);
      intrinsic :=
        (minimum =>
          (Guiyom.Widget.saturating_add(item.column_measurement.minimum.width, inset),
           Guiyom.Widget.saturating_add(item.column_measurement.minimum.height, inset)),
         preferred =>
          (Guiyom.Widget.saturating_add(item.column_measurement.preferred.width, inset),
           Guiyom.Widget.saturating_add(item.column_measurement.preferred.height, inset)));
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic, item.policy, item.constraints);
    end if;
    item.prepared := True;
  end prepare;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared(item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    require_prepared(item);
    if item.measurement_only then
      raise Program_Error with "Guiyom.Menu_View.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Menu_View.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Menu_View.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    if item.visible then
      item.column_allocation := ordinary_column_rectangle(item.scales, allocation);
      declare
        inputs : Planning.Child_Inputs(1 .. item.count);
      begin
        for i in inputs'range loop inputs(i) := item.rows(i).input; end loop;
        declare
          rectangles : constant Planning.Rectangles :=
            Planning.arrange(item.parameters, inputs, item.column_allocation);
        begin
          -- Entire scalar plan succeeds before any child allocation attempt.
          for i in rectangles'range loop
            declare
              ref : constant Row_Vectors.Reference_Type := item.rows.Reference(i);
            begin ref.Element.all.allocation := rectangles(i); end;
          end loop;
        end;
      end;
      for i in 1 .. item.count loop
        if item.rows(i).candidate /= null then
          Items.set_allocation(item.rows(i).candidate.all, item.rows(i).allocation);
        end if;
      end loop;
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function is_current_locked (item : Candidate) return Boolean is
    token, column_token : Guiyom.Widget.Boundary_Lease;
    acquired, column_acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not item.prepared or else item.publication_attempted or else
      item.settlement_started or else item.widget = null or else item.column = null or else
      (item.visible and then not item.measurement_only and then not item.allocation_ready)
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary(item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        live_metadata(Guiyom.Widget.Widget_Access(item.widget), item.parent, item.factory)
        and then Guiyom.Widget.Object(item.widget.all).layout_input_revision = item.revision
        and then member_locked(item.widget) and then item.widget.inner_col = item.column;
      if current then
        item.boundary.capture_theme_locked(theme, revision);
        item.boundary.capture_scales_locked(scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        Guiyom.Widget.try_acquire_on_boundary(item.column.all, item.boundary,
          column_token, column_acquired);
        current := column_acquired;
        if column_acquired then
          begin
            current := column_token.generation = item.column_generation and then
              live_metadata(Guiyom.Widget.Widget_Access(item.column),
                Guiyom.Widget.Widget_Access(item.widget), item.factory) and then
              column_shape_locked(item.widget) and then
              Guiyom.Widget.Object(item.column.all).layout_input_revision = item.column_revision
              and then Natural(Guiyom.Widget.Object(item.column.all).children.length) = item.count;
            for i in 1 .. item.count loop
              exit when not current;
              declare
                ref : constant Row_Vectors.Constant_Reference_Type := item.rows.Constant_Reference(i);
                slot : Row_Slot renames ref.Element.all;
                row_token : Guiyom.Widget.Boundary_Lease;
                row_acquired : Boolean := False;
                row : constant Guiyom.Widget.Widget_Access :=
                  Guiyom.Widget.Object(item.column.all).children(i);
              begin
                -- Compare copied identity before dereferencing its old storage.
                current := row = slot.widget;
                if current then
                  Guiyom.Widget.try_acquire_on_boundary(row.all, item.boundary, row_token, row_acquired);
                  current := row_acquired;
                  if row_acquired then
                    begin
                      current := row_token.generation = slot.generation and then
                        authorized_row_shape(row, Guiyom.Widget.Widget_Access(item.column),
                          item.boundary, item.factory) and then
                        row.layout_input_revision = slot.revision and then
                        row.is_visible = slot.visible and then
                        is_separator_locked(row) = slot.separator;
                      if current and then slot.candidate /= null then
                        current := Items.is_current_locked(slot.candidate.all);
                      end if;
                    exception when others => Guiyom.Widget.release(row_token); raise; end;
                    Guiyom.Widget.release(row_token);
                  end if;
                end if;
              end;
            end loop;
          exception when others => Guiyom.Widget.release(column_token); raise; end;
          Guiyom.Widget.release(column_token);
        end if;
      end if;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    require_prepared(item);
    if item.visible and then not item.measurement_only and then not item.allocation_ready then
      raise Program_Error with "Guiyom.Menu_View.Prepared: allocation not assigned";
    end if;
    item.publication_attempted := True;
    item.widget.prepared_cache_valid := False;
    item.widget.prepared_measurement_only_valid := False;
    -- Inactive publication claims metadata only, never measurement/Geometry.
    -- It still invalidates old Box authority and records all row input stamps.
    Boxes.begin_menu_column_publication_locked(item.column,
      Guiyom.Widget.Widget_Access(item.widget));
    if item.visible then
      for i in 1 .. item.count loop
        declare
          ref : constant Row_Vectors.Constant_Reference_Type := item.rows.Constant_Reference(i);
          slot : Row_Slot renames ref.Element.all;
        begin
          if slot.candidate /= null then
            Items.publish_locked(slot.candidate.all);
          elsif slot.visible and then slot.separator then
            slot.widget.measure_result := slot.input.measurement;
            if not item.measurement_only then
              Guiyom.Widget.commit_geometry(slot.widget.all, slot.allocation);
            end if;
          end if;
        end;
      end loop;
      Guiyom.Widget.Object(item.column.all).measure_result := item.column_measurement;
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not item.measurement_only then
        -- Direct Legacy Menu allocation includes even a locally hidden Column.
        Guiyom.Widget.commit_geometry(Guiyom.Widget.Object(item.column.all), item.column_allocation);
        Guiyom.Widget.commit_geometry(Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    Boxes.claim_menu_column_publication_locked(item.column,
      Guiyom.Widget.Widget_Access(item.widget));
    item.widget.prepared_participates := item.visible;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_column_generation := item.column_generation;
    item.widget.prepared_cache_valid := not item.measurement_only;
    item.widget.prepared_measurement_only_valid := item.measurement_only;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Menu_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True; measurement_only : Boolean := False)
    return Boolean
  is
    token, column_token : Guiyom.Widget.Boundary_Lease;
    acquired, column_acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    participates : Boolean;
    cost : Natural := 0;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      participates := measurement_only or else
        (ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible);
      current := (if measurement_only then self.prepared_measurement_only_valid
                  else self.prepared_cache_valid) and then
        self.prepared_participates = participates and then
        live_metadata(Guiyom.Widget.Widget_Access(self), expected_parent,
          Guiyom.Widget.Object(self.all).text_layout_factory) and then
        self.prepared_parent = expected_parent and then self.prepared_boundary = boundary
        and then token.generation = self.prepared_generation and then
        Guiyom.Widget.Object(self.all).layout_input_revision = self.prepared_input_revision
        and then member_locked(self);
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then scales = self.prepared_scales;
      end if;
      if current then
        Guiyom.Widget.try_acquire_on_boundary(self.inner_col.all, boundary,
          column_token, column_acquired);
        current := column_acquired;
        if column_acquired then
          begin
            current := column_token.generation = self.prepared_column_generation and then
              live_metadata(Guiyom.Widget.Widget_Access(self.inner_col),
                Guiyom.Widget.Widget_Access(self), Guiyom.Widget.Object(self.all).text_layout_factory)
              and then column_shape_locked(self);
            if current then
              current := Boxes.menu_column_publication_current_locked
                (self.inner_col, Guiyom.Widget.Widget_Access(self));
            end if;
            if current then
              for i in 1 .. Natural(Guiyom.Widget.Object(self.inner_col.all).children.length) loop
                declare
                  row : constant Guiyom.Widget.Widget_Access :=
                    Guiyom.Widget.Object(self.inner_col.all).children(i);
                  row_token : Guiyom.Widget.Boundary_Lease;
                  row_acquired : Boolean := False;
                begin
                  Guiyom.Widget.try_acquire_on_boundary(row.all, boundary, row_token, row_acquired);
                  current := row_acquired;
                  if row_acquired then
                    begin
                      current := authorized_row_shape(row, Guiyom.Widget.Widget_Access(self.inner_col),
                        boundary, Guiyom.Widget.Object(self.all).text_layout_factory);
                      if current then
                        cost := cost + (if is_separator_locked(row) then 1 else 2);
                        current := cost <= 253;
                      end if;
                      if current then
                        current := Boxes.menu_column_row_current_locked(self.inner_col, i, row);
                        if current and then participates and then row.is_visible and then
                          not is_separator_locked(row) then
                          current := Items.cache_current_locked
                            (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(row),
                             Guiyom.Widget.Widget_Access(self.inner_col), boundary,
                             ancestor_visible => True, measurement_only => measurement_only);
                        end if;
                      end if;
                    exception when others => Guiyom.Widget.release(row_token); raise; end;
                    Guiyom.Widget.release(row_token);
                  end if;
                end;
                exit when not current;
              end loop;
            end if;
          exception when others => Guiyom.Widget.release(column_token); raise; end;
          Guiyom.Widget.release(column_token);
        end if;
      end if;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
    return current;
  end cache_current_locked;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    rows_clear : Boolean := True;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(first_error, error); failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Menu_View.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    for i in 1 .. item.count loop
      declare
        ref : constant Row_Vectors.Reference_Type := item.rows.Reference(i);
        slot : Row_Slot renames ref.Element.all;
      begin
        if slot.candidate /= null then
          begin
            Items.settle(slot.candidate.all);
            if Items.is_settled(slot.candidate.all) then Items.dispose(slot.candidate); end if;
          exception when error : others => remember(error); end;
        end if;
        if slot.candidate = null and then not slot.release_attempted then
          slot.release_attempted := True;
          if slot.widget /= null then
            slot.release_failed := True;
            begin
              Guiyom.Widget.release_live(slot.widget);
              slot.widget := null; slot.release_failed := False;
            exception when error : others => remember(error); end;
          end if;
        end if;
        if slot.widget /= null or else slot.candidate /= null or else slot.release_failed then
          rows_clear := False;
        end if;
      end;
    end loop;
    if rows_clear and then not item.column_release_attempted then
      item.column_release_attempted := True;
      if item.column /= null then
        item.column_release_failed := True;
        begin
          Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.column));
          item.column := null; item.column_release_failed := False;
        exception when error : others => remember(error); end;
      end if;
    end if;
    if rows_clear and then item.column = null and then not item.column_release_failed
      and then not item.release_attempted
    then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        begin
          Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null; item.release_failed := False;
        exception when error : others => remember(error); end;
      end if;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence(first_error);
    elsif not is_settled(item) then
      raise Program_Error with "Guiyom.Menu_View.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    if item.widget /= null or else item.column /= null or else
      item.release_failed or else item.column_release_failed then return False; end if;
    for i in 1 .. item.count loop
      if item.rows(i).widget /= null or else item.rows(i).candidate /= null or else
        item.rows(i).release_failed then return False; end if;
    end loop;
    return True;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation(Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Menu_View.Prepared: candidate still owns";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Menu_View.Prepared;
