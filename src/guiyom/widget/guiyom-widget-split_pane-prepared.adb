-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Button;

package body Guiyom.Widget.Split_Pane.Prepared is
  package Buttons renames Guiyom.Widget.Button.Prepared;
  package Planning renames Guiyom.Widget.Split_Pane.Planning;
  use type Ada.Tags.Tag;
  use type Buttons.Candidate_Access;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;
  use type Interfaces.Unsigned_64;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  -- Receiver fields only. Child authority is established separately before
  -- tag conversion or owned-Label topology/private revision reads.
  function membership_supported_locked
    (self : not null Split_Pane_Access;
     measurement_only : Boolean) return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag and then
      Natural(self.children.length) = 2 and then
      (measurement_only or else self.is_visible);
  end membership_supported_locked;

  function topology_supported_locked
    (self : not null Split_Pane_Access;
     measurement_only : Boolean := False) return Boolean
  is
  begin
    if not membership_supported_locked(self, measurement_only) then
      return False;
    end if;
    -- Complete current subtree authority is the caller's precondition here.
    for child of self.children loop
      if child = null or else not child.is_visible or else
        child.all'Tag /= Guiyom.Widget.Button.Object'Tag or else
        not Buttons.topology_supported_locked
          (Guiyom.Widget.Button.Button_Access(child))
      then return False; end if;
    end loop;
    return True;
  end topology_supported_locked;

  function button_cache_current_locked
    (child, parent, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary(child.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := child.parent = parent and then child.is_visible and then
        child.all'Tag = Guiyom.Widget.Button.Object'Tag and then
        Buttons.cache_current_locked
          (Guiyom.Widget.Button.Button_Access(child), parent, boundary,
           ancestor_visible => True, measurement_only => measurement_only);
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end button_cache_current_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Split_Pane_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Split_Pane.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: boundary changed";
    end if;
    begin
      if self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        not membership_supported_locked(self, measurement_only) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Split_Pane.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.orientation := self.orientation;
      item.preferred_split := self.preferred_split;
      item.policy := self.size_policy;
      item.constraints := constraints;
      item.measurement_only := measurement_only;
      item.allocation := allocation;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      for i in item.children'Range loop
        declare
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
          child_token : Guiyom.Widget.Boundary_Lease;
          child_acquired, release_pending : Boolean := False;
          procedure release_child is
          begin
            release_pending := False;
            Guiyom.Widget.release(child_token);
          end release_child;
        begin
          if child = null then
            raise Program_Error with "Guiyom.Split_Pane.Prepared: missing child";
          end if;
          Guiyom.Widget.try_acquire_on_boundary
            (child.all, boundary, child_token, child_acquired);
          if not child_acquired then
            raise Program_Error with "Guiyom.Split_Pane.Prepared: child boundary changed";
          end if;
          release_pending := True;
          begin
            if child.parent /= Guiyom.Widget.Widget_Access(self) or else
              not child.is_visible or else
              child.all'Tag /= Guiyom.Widget.Button.Object'Tag
            then
              raise Program_Error with "Guiyom.Split_Pane.Prepared: unsupported child";
            end if;
            item.children(i).candidate := Buttons.create;
            Buttons.capture_locked
              (item.children(i).candidate.all,
               Guiyom.Widget.Button.Button_Access(child),
               expected_parent => Guiyom.Widget.Widget_Access(self),
               boundary => boundary, allocation => (others => 0),
               constraints => Guiyom.Widget.loose_constraints(constraints),
               ancestor_visible => True, measurement_only => measurement_only);
            -- Button capture proved the exact owned Label before these reads.
            item.children(i).widget := child;
            item.children(i).revision := child.layout_input_revision;
            item.children(i).label_revision := child.children(1).layout_input_revision;
          exception when others =>
            if release_pending then release_child; end if;
            raise;
          end;
          release_child;
        end;
      end loop;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  procedure require_prepared (item : Candidate) is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: invalid prepared state";
    end if;
  end require_prepared;

  procedure prepare (item : in out Candidate) is
    divider : constant Guiyom.Extent :=
      Guiyom.Widget.to_physical_extent
        (DIVIDER_EXTENT, item.scales.display_scale);
  begin
    if not item.captured or else item.attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    for child of item.children loop
      Buttons.prepare (child.candidate.all);
    end loop;
    item.measurement := Guiyom.Widget.compose_measure_result
      (Planning.measure_two
         (item.orientation, item.preferred_split, divider,
          Buttons.prepared_measurement (item.children(1).candidate.all),
          Buttons.prepared_measurement (item.children(2).candidate.all)),
       item.policy, item.constraints);
    item.prepared := True;
  end prepare;

  function prepared_measurement
    (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
  begin
    if item.measurement_only then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: intrinsic-only allocation";
    end if;
    require_prepared (item);
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: allocation attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Split_Pane.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    item.plan := Planning.arrange_two
      (item.orientation, item.preferred_split, item.scales, allocation,
       Buttons.prepared_measurement (item.children(1).candidate.all),
       Buttons.prepared_measurement (item.children(2).candidate.all));
    Buttons.set_allocation
      (item.children(1).candidate.all, item.plan.leading);
    Buttons.set_allocation
      (item.children(2).candidate.all, item.plan.trailing);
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
      (if item.measurement_only then item.allocation_attempted
       else not item.allocation_ready) or else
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
        item.widget.orientation = item.orientation and then
        item.widget.preferred_split = item.preferred_split and then
        membership_supported_locked(item.widget, item.measurement_only);
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        for i in item.children'Range loop
          if not Buttons.is_current_locked(item.children(i).candidate.all) or else
            item.widget.children(i) /= item.children(i).widget or else
            item.children(i).widget.parent /=
              Guiyom.Widget.Widget_Access(item.widget) or else
            item.children(i).widget.layout_input_revision /=
              item.children(i).revision or else
            item.children(i).widget.children(1).layout_input_revision /=
              item.children(i).label_revision
          then
            current := False;
            exit;
          end if;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  function cache_current_locked
    (self : not null Split_Pane_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False) return Boolean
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
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_revision and then
        membership_supported_locked(self, measurement_only);
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in self.prepared_child_revisions'Range loop
          declare
            child : constant Guiyom.Widget.Widget_Access := self.children(i);
          begin
            if child = null or else not button_cache_current_locked
                (child, Guiyom.Widget.Widget_Access(self), boundary, measurement_only)
              or else child.layout_input_revision /= self.prepared_child_revisions(i)
              or else child.layout_input_revision = Interfaces.Unsigned_64'Last
              or else child.children(1).layout_input_revision /=
                self.prepared_label_revisions(i)
            then
              current := False;
              exit;
            end if;
          end;
        end loop;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    require_prepared (item);
    if (if item.measurement_only then item.allocation_attempted
        else not item.allocation_ready) then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: missing allocation";
    end if;
    item.widget.prepared_cache_valid := False;
    for i in item.children'Range loop
      Buttons.publish_locked (item.children(i).candidate.all);
      item.widget.prepared_child_revisions(i) := item.children(i).revision;
      item.widget.prepared_label_revisions(i) := item.children(i).label_revision;
    end loop;
    if not item.measurement_only then
      item.widget.actual_split := item.plan.actual;
      item.widget.minimum_split := item.plan.minimum;
      item.widget.maximum_split := item.plan.maximum;
      item.widget.divider_geometry := item.plan.divider;
      item.widget.divider_hit_geometry := item.plan.hit;
      item.widget.divider_active := item.plan.active;
      if not item.plan.active then
        item.widget.divider_hovered := False;
        item.widget.divider_dragging := False;
        item.widget.drag_start_split := 0;
        item.widget.drag_start_pointer := 0;
      end if;
    end if;
    item.widget.measure_result := item.measurement;
    if not item.measurement_only then
      Guiyom.Widget.commit_geometry
        (Guiyom.Widget.Object(item.widget.all), item.allocation);
    end if;
    item.widget.prepared_revision := item.revision;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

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
      raise Program_Error with "Guiyom.Split_Pane.Prepared: settlement already started";
    end if;
    item.settlement_started := True;
    for i in item.children'Range loop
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
    if (for all child of item.children => child.candidate = null) and then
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
      raise Program_Error with "Guiyom.Split_Pane.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then not item.release_failed and then
      (for all child of item.children => child.candidate = null);
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Split_Pane.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Split_Pane.Prepared;
