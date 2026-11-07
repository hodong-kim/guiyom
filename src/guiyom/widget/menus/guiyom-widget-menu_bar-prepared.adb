-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Ada.Tags;
with Guiyom.Widget.Menu_Item_View;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Box;
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Menu_Bar.Prepared is
  package Bars renames Guiyom.Widget.Menu_Bar.Planning;
  package Items renames Guiyom.Widget.Menu_Item_View.Prepared;
  package Boxes renames Guiyom.Widget.Layout.Box.Planning;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Items.Candidate_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked
    (self : not null Menu_Bar_Access) return Boolean
  is
    bar : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(self);
    row : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access(self.inner_row);
  begin
    if bar.all'Tag /= Guiyom.Widget.Menu_Bar.Object'Tag or else
      row = null or else
      Natural(bar.children.length) /= 1 or else
      bar.children(1) /= row or else
      row.all'Tag /= Guiyom.Widget.Layout.Row.Object'Tag or else
      Natural(row.children.length) /= 3 or else
      not bar.is_visible or else not row.is_visible
    then
      return False;
    end if;
    for header of row.children loop
      if header = null or else
        header.all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag or else
        not header.is_visible or else
        Natural(header.children.length) /= 1 or else
        not Items.topology_supported_locked
          (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(header))
      then
        return False;
      end if;
      declare
        label : constant Guiyom.Widget.Widget_Access := header.children(1);
      begin
        if label = null or else
          label.all'Tag /= Guiyom.Widget.Label.Object'Tag or else
          not label.is_visible or else not label.children.is_empty
        then
          return False;
        end if;
      end;
    end loop;
    return True;
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Menu_Bar_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     defer_allocation : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    row : Guiyom.Widget.Widget_Access;
    header_constraints : Guiyom.Measure_Constraints;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: nonempty candidate";
    end if;
    Guiyom.validate(constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Menu_Bar.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: changed boundary";
    end if;
    begin
      if not topology_supported_locked(self) or else
        self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested or else not
          Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Menu_Bar.Prepared: invalid root";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.factory := self.text_layout_factory;
      item.bar_policy := self.size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      item.defer_allocation := defer_allocation;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      item.bar_parameters := Bars.resolve
        (theme, item.scales, self.border_policy);
      row := Guiyom.Widget.Widget_Access(self.inner_row);
      if row.parent /= Guiyom.Widget.Widget_Access(self) or else
        row.layout_input_revision = Interfaces.Unsigned_64'Last or else
        row.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        row.reclaim_requested or else
        row.text_layout_factory /= item.factory or else
        not Guiyom.Widget.retain_live(row)
      then
        raise Program_Error with "Guiyom.Menu_Bar.Prepared: Row retired";
      end if;
      item.row := row;
      item.row_revision := row.layout_input_revision;
      item.row_policy := row.size_policy;
      item.row_parameters := Boxes.capture_parameters_locked
        (Guiyom.Widget.Layout.Box.Object(row.all),
         Guiyom.Widget.Layout.Box.Horizontal);
      header_constraints := Boxes.child_constraints
        (item.row_parameters, Bars.row_constraints(item.bar_parameters, constraints));
      for i in item.headers'Range loop
        declare
          header : constant Guiyom.Widget.Widget_Access := row.children(i);
          label : constant Guiyom.Widget.Widget_Access := header.children(1);
        begin
          if header.parent /= row or else
            header.layout_input_revision = Interfaces.Unsigned_64'Last or else
            header.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            header.reclaim_requested or else
            header.text_layout_factory /= item.factory
          then
            raise Program_Error with
              "Guiyom.Menu_Bar.Prepared: header retired";
          end if;
          item.headers(i).header := header;
          item.headers(i).header_revision := header.layout_input_revision;
          item.headers(i).grow := Boxes.capture_grow_locked
            (Guiyom.Widget.Layout.Box.Object(row.all), i);
          if label.parent /= header or else
            label.layout_input_revision = Interfaces.Unsigned_64'Last or else
            label.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
            label.reclaim_requested or else label.text_layout_factory /= item.factory
          then
            raise Program_Error with
              "Guiyom.Menu_Bar.Prepared: Label retired";
          end if;
          item.headers(i).label :=
            Guiyom.Widget.Label.Label_Access(label);
          item.headers(i).label_revision := label.layout_input_revision;
          item.headers(i).item_stage := Items.create;
          Items.capture_locked
            (item.headers(i).item_stage.all,
             Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(header),
             expected_parent => row, boundary => boundary,
             allocation => allocation, constraints => header_constraints,
             ancestor_visible => True);
        end;
      end loop;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_locked;

  procedure prepare (item : in out Candidate) is
    inputs : Boxes.Child_Inputs (item.headers'Range);
  begin
    if not item.captured or else item.attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: invalid preparation";
    end if;
    item.attempted := True;
    for i in item.headers'Range loop
      Items.prepare(item.headers(i).item_stage.all);
      item.headers(i).measurement := Items.prepared_measurement
        (item.headers(i).item_stage.all);
      inputs(i) :=
        (measurement => item.headers(i).measurement,
         grow => item.headers(i).grow, visible => True);
    end loop;
    item.row_measure := Guiyom.Widget.compose_measure_result
      (Boxes.measure (item.row_parameters, inputs),
       item.row_policy,
       Bars.row_constraints(item.bar_parameters, item.constraints));
    item.bar_measure := Guiyom.Widget.compose_measure_result
      (Bars.measure(item.bar_parameters, item.constraints, item.row_measure),
       item.bar_policy, item.constraints);
    item.prepared := True;
    if not item.defer_allocation then
      set_allocation(item, item.allocation);
    end if;
  end prepare;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
    inputs : Boxes.Child_Inputs (item.headers'Range);
  begin
    if not item.prepared or else item.published or else
      item.settlement_started or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: invalid allocation";
    end if;
    item.allocation_attempted := True;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Menu_Bar.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    for i in item.headers'Range loop
      inputs(i) :=
        (measurement => item.headers(i).measurement,
         grow => item.headers(i).grow, visible => True);
    end loop;
    item.row_allocation := Bars.row_rectangle
      (item.bar_parameters, allocation, item.row_measure);
    declare
      rectangles : constant Boxes.Rectangles :=
        Boxes.arrange(item.row_parameters, inputs, item.row_allocation);
    begin
      for i in item.headers'Range loop
        Items.set_allocation(item.headers(i).item_stage.all, rectangles(i));
      end loop;
    end;
    item.allocation_ready := True;
  end set_allocation;

  function prepared_measurement
    (item : Candidate) return Guiyom.Measure_Result is
  begin
    if not item.prepared or else item.settlement_started then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: no measurement";
    end if;
    return item.bar_measure;
  end prepared_measurement;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not item.prepared or else not item.allocation_ready or else
      item.published or else item.publication_attempted or else
      item.settlement_started or else item.widget = null
    then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.widget.parent = item.parent and then
        item.widget.layout_input_revision = item.revision and then
        item.widget.text_layout_factory = item.factory and then
        item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
        and then not item.widget.reclaim_requested and then
        topology_supported_locked(item.widget) and then
        Guiyom.Widget.Widget_Access(item.widget.inner_row) = item.row and then
        item.row.layout_input_revision = item.row_revision and then
        item.row.text_layout_factory = item.factory and then
        item.row.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.row.reclaim_requested;
      if current then
        item.boundary.capture_theme_locked(theme, revision);
        item.boundary.capture_scales_locked(scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        for i in item.headers'Range loop
          declare
            header : constant Guiyom.Widget.Widget_Access :=
              item.headers(i).header;
          begin
            if item.row.children(i) /= header or else
              header.layout_input_revision /= item.headers(i).header_revision or else
              header.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
              header.reclaim_requested or else header.text_layout_factory /= item.factory
              or else header.children(1) /=
                Guiyom.Widget.Widget_Access(item.headers(i).label) or else
              Guiyom.Widget.Widget_Access(item.headers(i).label).layout_input_revision /=
                item.headers(i).label_revision or else
              not Items.is_current_locked(item.headers(i).item_stage.all)
            then
              current := False;
              exit;
            end if;
          end;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    if not item.prepared or else not item.allocation_ready or else
       item.published or else item.publication_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: invalid publication";
    end if;
    item.publication_attempted := True;
    for i in item.headers'Range loop
      Items.publish_locked(item.headers(i).item_stage.all);
    end loop;
    item.row.measure_result := item.row_measure;
    Guiyom.Widget.commit_geometry(item.row.all, item.row_allocation);
    item.widget.measure_result := item.bar_measure;
    Guiyom.Widget.commit_geometry
      (Guiyom.Widget.Object(item.widget.all), item.allocation);
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_revision := item.revision;
    item.widget.prepared_row := item.row;
    item.widget.prepared_row_revision := item.row_revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    for i in item.headers'Range loop
      item.widget.prepared_headers(i) :=
        (header => item.headers(i).header,
         label => Guiyom.Widget.Widget_Access(item.headers(i).label),
         header_revision => item.headers(i).header_revision,
         label_revision => item.headers(i).label_revision);
    end loop;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Menu_Bar_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    row : Guiyom.Widget.Widget_Access;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      row := Guiyom.Widget.Widget_Access(self.inner_row);
      current := self.prepared_cache_valid and then
        self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision = self.prepared_revision and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then
        self.text_layout_factory /= null and then
        self.prepared_row = row and then topology_supported_locked(self) and then
        row.parent = Guiyom.Widget.Widget_Access(self) and then
        row.layout_input_revision = self.prepared_row_revision and then
        row.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        row.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not row.reclaim_requested and then
        row.text_layout_factory = self.text_layout_factory;
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in self.prepared_headers'Range loop
          declare
            cache : constant Header_Cache := self.prepared_headers(i);
            header : constant Guiyom.Widget.Widget_Access := row.children(i);
          begin
            if cache.header /= header or else
              header.parent /= row or else
              header.layout_input_revision = Interfaces.Unsigned_64'Last or else
              header.layout_input_revision /= cache.header_revision or else
              header.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
              header.reclaim_requested or else
              header.text_layout_factory /= self.text_layout_factory or else
              cache.label /= header.children(1) or else
              cache.label.parent /= header or else
              cache.label.layout_input_revision /= cache.label_revision or else
              cache.label.lifecycle_state /=
                Guiyom.Protocol.Widget_Lifecycle.Alive or else
              cache.label.reclaim_requested or else
              cache.label.text_layout_factory /= self.text_layout_factory or else
              not Items.cache_current_locked
                (Guiyom.Widget.Menu_Item_View.Menu_Item_View_Access(header),
                 row, boundary)
            then
              current := False;
              exit;
            end if;
          end;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end cache_current_locked;

  function is_settled (item : Candidate) return Boolean is
  begin
    if item.widget /= null or else item.row /= null or else
      item.bar_release_failed or else item.row_release_failed
    then
      return False;
    end if;
    for slot of item.headers loop
      if slot.header /= null or else slot.item_stage /= null or else
        slot.dispose_failed
      then
        return False;
      end if;
    end loop;
    return True;
  end is_settled;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    child_uncertain : Boolean := False;
    procedure remember(error : Ada.Exceptions.Exception_Occurrence) is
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
    item.settlement_started := True;
    for i in item.headers'Range loop
      -- Failed deallocation leaves pointer validity uncertain. Never inspect
      -- that candidate again; retain Row/Bar until every child is certain.
      if item.headers(i).dispose_failed then
        child_uncertain := True;
      elsif item.headers(i).item_stage /= null then
        begin
          Items.settle(item.headers(i).item_stage.all);
          if not Items.is_settled(item.headers(i).item_stage.all) then
            raise Program_Error with "Guiyom.Menu_Bar.Prepared: Item quarantined";
          end if;
          item.headers(i).dispose_failed := True;
          Items.dispose(item.headers(i).item_stage);
          item.headers(i).dispose_failed := False;
        exception
          when error : others => remember(error);
        end;
      end if;
      if item.headers(i).item_stage /= null or else item.headers(i).dispose_failed then
        child_uncertain := True;
      else
        -- Item settlement consumed the only header/Label lifetime obligations.
        -- Failed creation/capture may also leave only these comparison aliases.
        item.headers(i).header := null;
        item.headers(i).label := null;
      end if;
    end loop;
    if child_uncertain then
      if failed then Ada.Exceptions.Reraise_Occurrence(first_error); end if;
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: Item pending";
    end if;
    release_owned
      (item.row, item.row_release_attempted, item.row_release_failed);
    if item.row = null and then not item.row_release_failed then
      declare
        bar : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(item.widget);
      begin
        release_owned
          (bar, item.bar_release_attempted, item.bar_release_failed);
        if bar = null then item.widget := null; end if;
      end;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence(first_error); end if;
    if not is_settled(item) then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: owner quarantined";
    end if;
    item.factory := null;
  end settle;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Menu_Bar.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Menu_Bar.Prepared;
