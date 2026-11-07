-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Button;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Layout.Box.Prepared;

package body Guiyom.Widget.Layout.Stack.Prepared is
  package Buttons renames Guiyom.Widget.Button.Prepared;
  package Boxes renames Guiyom.Widget.Layout.Box.Prepared;
  use type Buttons.Candidate_Access;
  use type Boxes.Candidate_Access;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  -- Receiver-owned identities only; child/private topology follows authority.
  function receiver_members_supported_locked
    (self : not null Stack_Access) return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag and then
      Natural(self.children.length) in 2 .. MAX_PREPARED_PAGES and then
      self.active_child /= null and then
      (for all child of self.children => child /= null) and then
      (for some child of self.children => child = self.active_child);
  end receiver_members_supported_locked;

  function child_authority_locked
    (child, parent, boundary : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired, current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary(child.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := child.parent = parent and then
        child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not child.reclaim_requested;
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    -- The caller's uninterrupted original-root hold preserves this proof.
    return current;
  end child_authority_locked;

  function topology_supported_locked
    (self : not null Stack_Access;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False) return Boolean
  is
    selected_count : Natural := 0;
  begin
    if not receiver_members_supported_locked(self) or else
      (measurement_only and then allow_page_scroll)
    then
      return False;
    end if;
    for child of self.children loop
      if child = null then return False; end if;
      if measurement_only and then
        child.all'Tag /= Guiyom.Widget.Button.Object'Tag
      then return False; end if;
      if child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag or else
        child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
      then
        -- Only ordinary Stack pages reach this branch; intrinsic Stack
        -- remains Button-only. Box consumes Expander/Tab scope only for Column
        -- pages and never forwards it to arbitrary nested owners.
        if not Boxes.stack_page_topology_supported_locked
            (Guiyom.Widget.Layout.Box.Box_Access(child),
             allow_page_scroll => allow_page_scroll, allow_flow => True, allow_direct_split => True, allow_direct_grid => True, allow_direct_stack => True, allow_editor_frame => True,
             allow_direct_expander => True, allow_direct_tab => True,
                       complete_root_qualified => True)
        then return False; end if;
      elsif allow_page_scroll and then
        child.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag
      then
        -- Capability and exact root authority are proved by the enclosing
        -- Window plan. No View.Prepared dependency or duplicated content walk.
        null;
      elsif child.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
        not Buttons.topology_supported_locked
          (Guiyom.Widget.Button.Button_Access(child))
      then return False;
      end if;
      if child = self.active_child then
        selected_count := selected_count + 1;
        if not child.is_visible then return False; end if;
      elsif child.is_visible then
        return False;
      end if;
    end loop;
    return selected_count = 1;
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Stack_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.captured or else item.widget /= null or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Stack.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Stack.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Stack.Prepared: boundary changed";
    end if;
    begin
      if self.parent /= expected_parent or else
        (not measurement_only and then not self.is_visible) or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        not receiver_members_supported_locked(self) or else
        (measurement_only and then allow_page_scroll) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Stack.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.selected := self.active_child;
      item.policy := self.size_policy;
      item.count := Natural(self.children.length);
      item.allow_page_scroll := allow_page_scroll;
      item.measurement_only := measurement_only;
      item.constraints := constraints;
      item.allocation := allocation;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      for i in 1 .. item.count loop
        declare
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
        begin
          if not child_authority_locked
            (child, Guiyom.Widget.Widget_Access(self), boundary)
          then
            raise Program_Error with "Guiyom.Stack.Prepared: child boundary changed";
          end if;
          if measurement_only and then child.all'Tag /= Guiyom.Widget.Button.Object'Tag then
            raise Program_Error with "Guiyom.Stack.Prepared: intrinsic Button pages required";
          end if;
          item.children(i).widget := child;
          item.children(i).revision := child.layout_input_revision;
          item.children(i).visible := child.is_visible;
          if child.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
            if not allow_page_scroll then
              raise Program_Error with "Guiyom.Stack.Prepared: unsupported Scroll page";
            end if;
            item.children(i).direct_scroll := True;
            if not Guiyom.Widget.retain_live(child) then
              raise Program_Error with "Guiyom.Stack.Prepared: page retired";
            end if;
            -- No fallible operation between retain and durable obligation.
            item.children(i).page_hold := True;
          elsif child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag or else
            child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
          then
            -- The existing Box slot owns either a Column or the exact
            -- paired Row shell; Window retains its borrowed View owner.
            -- A hidden page receives its measurement without any Geometry.
            item.children(i).column_candidate := Boxes.create;
            Boxes.capture_stack_page_locked
              (item.children(i).column_candidate.all,
               Guiyom.Widget.Layout.Box.Box_Access(child),
               stack => Guiyom.Widget.Widget_Access(self),
               boundary => boundary,
               constraints => Guiyom.Widget.loose_constraints(constraints),
               measurement_only => not child.is_visible,
               allow_page_scroll => allow_page_scroll, allow_editor_frame => True,
               allow_direct_expander => True, allow_direct_tab => True,
                       complete_root_qualified => True);
          else
            if child.all'Tag /= Guiyom.Widget.Button.Object'Tag then
              raise Program_Error with "Guiyom.Stack.Prepared: unsupported Button page";
            end if;
            item.children(i).candidate := Buttons.create;
            Buttons.capture_locked
              (item.children(i).candidate.all,
               Guiyom.Widget.Button.Button_Access(child),
               expected_parent => Guiyom.Widget.Widget_Access(self),
               boundary => boundary, allocation => (others => 0),
               constraints => Guiyom.Widget.loose_constraints(constraints),
               ancestor_visible => True,
               measurement_only => measurement_only or else not child.is_visible);
            -- Button capture proved its exact owned Label on this root.
            item.children(i).label_revision :=
              child.children(1).layout_input_revision;
          end if;
        end;
      end loop;
      if not topology_supported_locked
        (self, allow_page_scroll => allow_page_scroll,
         measurement_only => measurement_only)
      then
        raise Program_Error with "Guiyom.Stack.Prepared: unsupported capture";
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  function contains_external_scroll
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    if not item.captured or else item.settlement_started then
      return False;
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        item.children(i).widget = viewport
      then return True; end if;
      if item.children(i).column_candidate /= null and then
        Boxes.contains_external_scroll
          (item.children(i).column_candidate.all, viewport)
      then
        return True;
      end if;
    end loop;
    return False;
  end contains_external_scroll;

  function has_external_scroll (item : Candidate) return Boolean is
  begin
    if not item.captured or else item.settlement_started then
      return False;
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll then return True; end if;
      if item.children(i).column_candidate /= null and then
        Boxes.has_external_scroll(item.children(i).column_candidate.all)
      then
        return True;
      end if;
    end loop;
    return False;
  end has_external_scroll;

  function external_scroll_constraints
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     parent_constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints
  is
  begin
    Guiyom.validate(parent_constraints);
    if not item.captured or else item.attempted or else
      item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Stack.Prepared: Scroll constraints unavailable";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        item.children(i).widget = viewport
      then return Guiyom.Widget.loose_constraints(parent_constraints); end if;
      if item.children(i).column_candidate /= null and then
        Boxes.contains_external_scroll
          (item.children(i).column_candidate.all, viewport)
      then
        return Boxes.external_scroll_constraints
          (item.children(i).column_candidate.all, viewport,
           Guiyom.Widget.loose_constraints(parent_constraints));
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Stack.Prepared: missing borrowed Scroll slot";
  end external_scroll_constraints;

  procedure supply_external_scroll_measure
    (item : in out Candidate;
     viewport : not null Guiyom.Widget.Widget_Access;
     measured : Guiyom.Measure_Result;
     constraints : Guiyom.Measure_Constraints)
  is
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Stack.Prepared: invalid borrowed Scroll measurement";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        item.children(i).widget = viewport
      then
        if item.children(i).scroll_measure_ready then
          raise Program_Error with "Guiyom.Stack.Prepared: duplicate Scroll measure";
        end if;
        Guiyom.validate(constraints);
        if measured.minimum.width > measured.preferred.width or else
          measured.minimum.height > measured.preferred.height
        then
          raise Constraint_Error with "Guiyom.Stack.Prepared: invalid Scroll measure";
        end if;
        item.children(i).scroll_measurement := measured;
        item.children(i).scroll_constraints := constraints;
        item.children(i).scroll_measure_ready := True;
        return;
      end if;
      if item.children(i).column_candidate /= null and then
        Boxes.contains_external_scroll
          (item.children(i).column_candidate.all, viewport)
      then
        Boxes.supply_external_scroll_measure
          (item.children(i).column_candidate.all, viewport,
           measured, constraints);
        return;
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Stack.Prepared: borrowed Scroll not captured";
  end supply_external_scroll_measure;

  function external_scroll_allocation
    (item : Candidate;
     viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Rect
  is
  begin
    if not item.allocation_ready or else item.settlement_started then
      raise Program_Error with
        "Guiyom.Stack.Prepared: Scroll allocation unavailable";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        item.children(i).widget = viewport
      then
        if not item.children(i).visible then
          raise Program_Error with "Guiyom.Stack.Prepared: hidden Scroll allocation";
        end if;
        return (0, 0, item.allocation.width, item.allocation.height);
      end if;
      if item.children(i).column_candidate /= null and then
        Boxes.contains_external_scroll
          (item.children(i).column_candidate.all, viewport)
      then
        return Boxes.external_scroll_allocation
          (item.children(i).column_candidate.all, viewport);
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Stack.Prepared: borrowed Scroll allocation missing";
  end external_scroll_allocation;

  function external_scroll_measurement
    (item : Candidate; viewport : not null Guiyom.Widget.Widget_Access)
    return Guiyom.Measure_Result
  is
  begin
    if not item.prepared or else item.settlement_started then
      raise Program_Error with
        "Guiyom.Stack.Prepared: borrowed Scroll measurement unavailable";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        item.children(i).widget = viewport
      then return item.children(i).scroll_measurement; end if;
      if item.children(i).column_candidate /= null and then
        Boxes.contains_external_scroll
          (item.children(i).column_candidate.all, viewport)
      then
        return Boxes.external_scroll_measurement
          (item.children(i).column_candidate.all, viewport);
      end if;
    end loop;
    raise Program_Error with
      "Guiyom.Stack.Prepared: borrowed Scroll measurement missing";
  end external_scroll_measurement;

  procedure require_prepared (item : Candidate) is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Stack.Prepared: invalid prepared state";
    end if;
  end require_prepared;

  procedure prepare (item : in out Candidate) is
    result : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
    measured : Guiyom.Measure_Result;
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Stack.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll then
        if not item.children(i).scroll_measure_ready or else
          item.children(i).scroll_constraints /=
            Guiyom.Widget.loose_constraints(item.constraints)
        then
          raise Program_Error with "Guiyom.Stack.Prepared: Scroll constraints differ";
        end if;
        measured := item.children(i).scroll_measurement;
      elsif item.children(i).column_candidate /= null then
        Boxes.prepare(item.children(i).column_candidate.all);
        measured := Boxes.prepared_measurement
          (item.children(i).column_candidate.all);
      else
        Buttons.prepare(item.children(i).candidate.all);
        measured := Buttons.prepared_measurement
          (item.children(i).candidate.all);
      end if;
      result.minimum.width :=
        Guiyom.Extent'Max (result.minimum.width, measured.minimum.width);
      result.minimum.height :=
        Guiyom.Extent'Max (result.minimum.height, measured.minimum.height);
      result.preferred.width :=
        Guiyom.Extent'Max (result.preferred.width, measured.preferred.width);
      result.preferred.height :=
        Guiyom.Extent'Max (result.preferred.height, measured.preferred.height);
    end loop;
    item.intrinsic := result;
    item.measurement := Guiyom.Widget.compose_measure_result
      (item.intrinsic, item.policy, item.constraints);
    item.prepared := True;
  end prepare;

  procedure recompose_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared(item);
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Stack.Prepared: measurement after allocation";
    end if;
    Guiyom.validate(constraints);
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll and then
        (not item.children(i).scroll_measure_ready or else
         item.children(i).scroll_constraints /= Guiyom.Widget.loose_constraints(constraints))
      then
        raise Program_Error with "Guiyom.Stack.Prepared: Scroll recomposition constraints differ";
      end if;
    end loop;
    item.measurement := Guiyom.Widget.compose_measure_result
      (item.intrinsic, item.policy, constraints);
    item.constraints := constraints;
  end recompose_measurement;

  function prepared_measurement (item : Candidate)
    return Guiyom.Measure_Result is
  begin
    require_prepared (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
  begin
    require_prepared (item);
    if item.measurement_only then
      raise Program_Error with "Guiyom.Stack.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Stack.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Stack.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    for i in 1 .. item.count loop
      if item.children(i).visible then
        if item.children(i).column_candidate /= null then
          Boxes.set_allocation
            (item.children(i).column_candidate.all,
             (0, 0, allocation.width, allocation.height));
        elsif not item.children(i).direct_scroll then
          Buttons.set_allocation
            (item.children(i).candidate.all,
             (0, 0, allocation.width, allocation.height));
        end if;
      end if;
    end loop;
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
  begin
    if not item.prepared or else
      (not item.measurement_only and then not item.allocation_ready) or else
      item.widget = null or else item.settlement_started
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
        (item.measurement_only or else item.widget.is_visible) and then
        item.widget.active_child = item.selected and then
        Natural(item.widget.children.length) = item.count and then
        receiver_members_supported_locked(item.widget);
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then
          scales = item.scales;
      end if;
      if current then
        for i in 1 .. item.count loop
          if item.widget.children(i) /= item.children(i).widget or else
            not child_authority_locked
              (item.widget.children(i), Guiyom.Widget.Widget_Access(item.widget), item.boundary) or else
            item.children(i).widget.parent /=
              Guiyom.Widget.Widget_Access(item.widget) or else
            item.children(i).widget.layout_input_revision /=
              item.children(i).revision or else
            item.children(i).widget.is_visible /= item.children(i).visible or else
            (item.children(i).column_candidate /= null and then
             not Boxes.is_current_locked
               (item.children(i).column_candidate.all)) or else
            (item.children(i).direct_scroll and then
             (not item.children(i).page_hold or else
              not item.children(i).scroll_measure_ready or else
              item.children(i).scroll_constraints /=
                Guiyom.Widget.loose_constraints(item.constraints))) or else
            (item.children(i).column_candidate = null and then
             not item.children(i).direct_scroll and then
             (not Buttons.is_current_locked(item.children(i).candidate.all) or else
              item.children(i).widget.children(1).layout_input_revision /=
                item.children(i).label_revision))
          then
            current := False;
            exit;
          end if;
        end loop;
      end if;
      if current then
        current := topology_supported_locked
          (item.widget, item.allow_page_scroll, item.measurement_only);
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  function cache_current_locked
    (self : not null Stack_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allow_page_scroll : Boolean := False;
     measurement_only : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_cache_valid and then
        self.prepared_measurement_only = measurement_only and then
        not (measurement_only and then allow_page_scroll) and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then (measurement_only or else self.is_visible) and then
        self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        self.active_child = self.prepared_selected and then
        Natural(self.children.length) = self.prepared_child_count and then
        receiver_members_supported_locked(self);
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. self.prepared_child_count loop
          declare
            child : constant Guiyom.Widget.Widget_Access := self.children(i);
          begin
            if not child_authority_locked
              (child, Guiyom.Widget.Widget_Access(self), boundary) or else
              child.layout_input_revision /= self.prepared_child_revisions(i) or else
              child.layout_input_revision = Interfaces.Unsigned_64'Last or else
              (measurement_only and then child.all'Tag /= Guiyom.Widget.Button.Object'Tag)
            then
              current := False;
              exit;
            end if;
            -- Only the selected page has committed Geometry. Hidden
            -- Button/Box pages retain measurement-only witnesses; their
            -- inner Labels must not acquire an ordinary Geometry cache.
            if child.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag or else
              child.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag
            then
              if (if child = self.active_child then
                    not Boxes.cache_current_locked
                      (Guiyom.Widget.Layout.Box.Box_Access(child),
                       Guiyom.Widget.Widget_Access(self), boundary,
                       allow_nested_box => True, allow_flow => True, allow_direct_split => True, allow_direct_grid => True, allow_direct_stack => True,
                       allow_frame_box => True,
                       allow_external_scroll => allow_page_scroll, allow_editor_frame => True,
                       allow_direct_expander => True, allow_direct_tab => True,
                       complete_root_qualified => True,
                       published_root_revision => published_root_revision)
                  else
                    not Boxes.stack_measurement_cache_current_locked
                      (Guiyom.Widget.Layout.Box.Box_Access(child),
                       Guiyom.Widget.Widget_Access(self), boundary,
                       allow_page_scroll => allow_page_scroll,
                       allow_flow => True, allow_direct_split => True, allow_direct_grid => True, allow_direct_stack => True, allow_editor_frame => True,
                       allow_direct_expander => True, allow_direct_tab => True,
                       complete_root_qualified => True,
                       published_root_revision => published_root_revision))
              then current := False; exit; end if;
            elsif child.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
              -- The Window checks the matching View mode/cache and axes after
              -- this local Stack witness, before any guarded publication.
              null;
            elsif child.all'Tag /= Guiyom.Widget.Button.Object'Tag then
              current := False; exit;
            elsif not Buttons.cache_current_locked
              (Guiyom.Widget.Button.Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary,
               measurement_only => measurement_only or else child /= self.active_child)
              or else child.children(1).layout_input_revision /= self.prepared_label_revisions(i)
            then current := False; exit;
            end if;
          end;
        end loop;
      end if;
      if current then
        current := topology_supported_locked(self, allow_page_scroll, measurement_only);
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

  function guarded_publication_ready (item : Candidate) return Boolean is
  begin
    if not item.prepared or else item.published or else
      (if item.measurement_only then item.allocation_attempted
       else not item.allocation_ready) or else item.widget = null or else
      item.settlement_started or else
      (has_external_scroll(item) and then not item.allow_page_scroll) or else
      item.selected = null
    then return False; end if;
    for i in 1 .. item.count loop
      if item.children(i).direct_scroll then
        if not item.children(i).page_hold or else
          not item.children(i).scroll_measure_ready or else
          item.children(i).scroll_constraints /=
            Guiyom.Widget.loose_constraints(item.constraints) or else
          item.children(i).page_release_attempted or else
          item.children(i).widget = null
        then return False; end if;
      elsif item.children(i).column_candidate /= null then
        if not Boxes.guarded_publication_ready(item.children(i).column_candidate.all)
        then return False; end if;
      elsif item.children(i).candidate = null then
        return False;
      end if;
    end loop;
    return True;
  end guarded_publication_ready;

  procedure publish_impl_locked
    (item : in out Candidate; guarded_scroll : Boolean)
  is
  begin
    require_prepared (item);
    if has_external_scroll(item) and then
      (not guarded_scroll or else not guarded_publication_ready(item))
    then
      raise Program_Error with
        "Guiyom.Stack.Prepared: nested Scroll awaits Window axis batch";
    end if;
    if not item.measurement_only and then not item.allocation_ready then
      raise Program_Error with "Guiyom.Stack.Prepared: allocation not assigned";
    end if;
    if item.measurement_only and then not guarded_publication_ready(item) then
      raise Program_Error with "Guiyom.Stack.Prepared: invalid intrinsic publication";
    end if;
    item.widget.prepared_cache_valid := False;
    for i in 1 .. item.count loop
      if item.children(i).column_candidate /= null then
        if item.children(i).visible then
          if guarded_scroll and then Boxes.has_external_scroll
            (item.children(i).column_candidate.all)
          then
            Boxes.publish_guarded_scroll_row_locked
              (item.children(i).column_candidate.all);
          else
            Boxes.publish_locked(item.children(i).column_candidate.all);
          end if;
        else
          if guarded_scroll and then Boxes.has_external_scroll
            (item.children(i).column_candidate.all)
          then
            Boxes.publish_guarded_stack_measurement_locked
              (item.children(i).column_candidate.all);
          else
            Boxes.publish_stack_measurement_locked
              (item.children(i).column_candidate.all);
          end if;
        end if;
      elsif not item.children(i).direct_scroll then
        Buttons.publish_locked (item.children(i).candidate.all);
      end if;
      item.widget.prepared_child_revisions(i) := item.children(i).revision;
      item.widget.prepared_label_revisions(i) := item.children(i).label_revision;
    end loop;
    item.widget.measure_result := item.measurement;
    if not item.measurement_only then
      Guiyom.Widget.commit_geometry
        (Guiyom.Widget.Object(item.widget.all), item.allocation);
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_child_count := item.count;
    item.widget.prepared_selected := item.selected;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_impl_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    publish_impl_locked(item, guarded_scroll => False);
  end publish_locked;

  procedure publish_guarded_scroll_row_locked (item : in out Candidate) is
  begin
    publish_impl_locked(item, guarded_scroll => True);
  end publish_guarded_scroll_row_locked;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      raise Program_Error with "Guiyom.Stack.Prepared: cleanup cannot be retried";
    end if;
    item.settlement_started := True;
    for i in 1 .. item.count loop
      if item.children(i).page_hold and then
        not item.children(i).page_release_attempted
      then
        item.children(i).page_release_attempted := True;
        item.children(i).page_release_failed := True;
        begin
          Guiyom.Widget.release_live(item.children(i).widget);
          item.children(i).page_hold := False;
          item.children(i).page_release_failed := False;
          item.children(i).widget := null;
        exception when failure : others => remember(failure);
        end;
      end if;
      if item.children(i).column_candidate /= null then
        begin
          declare
            slot : Boxes.Candidate_Access :=
              Boxes.Candidate_Access(item.children(i).column_candidate);
          begin
            Boxes.settle(slot.all);
            if Boxes.is_settled(slot.all) then
              Boxes.dispose(slot);
              item.children(i).column_candidate := null;
            end if;
          end;
        exception when failure : others => remember(failure);
        end;
      end if;
      if item.children(i).candidate /= null then
        begin
          Buttons.settle (item.children(i).candidate.all);
          if Buttons.is_settled (item.children(i).candidate.all) then
            Buttons.dispose (item.children(i).candidate);
          end if;
        exception
          when failure : others => remember (failure);
        end;
      end if;
    end loop;
    if (for all i in 1 .. item.count =>
          item.children(i).candidate = null and then
          item.children(i).column_candidate = null and then
          not item.children(i).page_hold and then
          not item.children(i).page_release_failed) and then
      not item.release_attempted
    then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        begin
          Guiyom.Widget.release_live
            (Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null;
          item.release_failed := False;
        exception
          when failure : others => remember (failure);
        end;
      end if;
    end if;
    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_error);
    elsif not is_settled (item) then
      raise Program_Error with "Guiyom.Stack.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then not item.release_failed and then
      (for all i in 1 .. item.count =>
         item.children(i).candidate = null and then
         item.children(i).column_candidate = null and then
         not item.children(i).page_hold and then
         not item.children(i).page_release_failed);
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Stack.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Layout.Stack.Prepared;
