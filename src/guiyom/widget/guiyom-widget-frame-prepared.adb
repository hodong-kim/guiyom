-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Column;

package body Guiyom.Widget.Frame.Prepared is
  package Labels renames Guiyom.Widget.Label.Prepared;
  use type Labels.Candidate_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function child_membership_supported_locked
    (self : not null Frame_Access) return Boolean is
  begin
    -- Receiver fields only, not authority to inspect the child itself.
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag and then
      (Guiyom.Widget.Object(self.all).children.is_empty or else
       (Guiyom.Widget.Object(self.all).children.length = 1 and then
        Guiyom.Widget.Object(self.all).children(1) /= null));
  end child_membership_supported_locked;

  function topology_supported_locked
    (self : not null Frame_Access; allow_box_child : Boolean := False)
  return Boolean is
  begin
    -- Caller has proved every borrowed child on the uninterrupted boundary.
    return child_membership_supported_locked (self)
      and then (Guiyom.Widget.Object(self.all).children.is_empty or else
        (Guiyom.Widget.Object(self.all).children.length = 1 and then
         Guiyom.Widget.Object(self.all).children(1).all'Tag =
           Guiyom.Widget.Label.Object'Tag and then
         Guiyom.Widget.Object
           (Guiyom.Widget.Object(self.all).children(1).all).children.is_empty)
        or else
        (allow_box_child and then
         Guiyom.Widget.Object(self.all).children.length = 1 and then
         (Guiyom.Widget.Object(self.all).children(1).all'Tag =
            Guiyom.Widget.Layout.Row.Object'Tag or else
          Guiyom.Widget.Object(self.all).children(1).all'Tag =
            Guiyom.Widget.Layout.Column.Object'Tag)));
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Frame_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     allow_box_child : Boolean := False;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Frame.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Frame.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Frame.Prepared: boundary changed";
    end if;
    begin
      if Guiyom.Widget.Object(self.all).parent /= expected_parent or else
        Guiyom.Widget.Object(self.all).layout_input_revision =
          Interfaces.Unsigned_64'Last
        or else
        not child_membership_supported_locked (self) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Frame.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.measurement_only := measurement_only;
      item.visible := measurement_only or else
        (ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible);
      item.factory := Guiyom.Widget.Object(self.all).text_layout_factory;
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      item.parameters := resolve_layout_parameters
        (theme, self.border_policy, self.full_bounds_child);
      if not Guiyom.Widget.Object(self.all).children.is_empty then
        declare
          child : constant Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Object(self.all).children(1);
          child_token : Guiyom.Widget.Boundary_Lease;
          child_acquired : Boolean := False;
        begin
          -- Acquire the generic Widget before reading its tag or converting it.
          Guiyom.Widget.try_acquire_on_boundary
            (child.all, boundary, child_token, child_acquired);
          if not child_acquired then
            raise Program_Error with
              "Guiyom.Frame.Prepared: child boundary changed";
          end if;
          begin
            if not topology_supported_locked (self, allow_box_child) or else
              child.parent /= Guiyom.Widget.Widget_Access(self) or else
              child.layout_input_revision = Interfaces.Unsigned_64'Last or else
              child.text_layout_factory /= item.factory
            then
              raise Program_Error with "Guiyom.Frame.Prepared: unsupported child";
            end if;
            if child.all'Tag = Guiyom.Widget.Label.Object'Tag then
              if not Guiyom.Widget.retain_live (child) then
                raise Program_Error with
                  "Guiyom.Frame.Prepared: unsupported Label";
              end if;
              item.label := Guiyom.Widget.Label.Label_Access(child);
              item.label_revision := child.layout_input_revision;
              item.label_generation := child_token.generation;
            else
              if not item.visible or else not child.is_visible or else
                not Guiyom.Widget.retain_live (child)
              then
                raise Program_Error with
                  "Guiyom.Frame.Prepared: unsupported visible Box child";
              end if;
              item.box_child := child;
              item.box_revision := child.layout_input_revision;
              item.box_generation := child_token.generation;
            end if;
          exception
            when others =>
              Guiyom.Widget.release (child_token);
              raise;
          end;
          Guiyom.Widget.release (child_token);
        end;
      end if;
      if item.visible and then item.label /= null and then
        Guiyom.Widget.Object(item.label.all).is_visible
      then
        -- Hidden children retain freshness witnesses but perform no shaping.
        item.label_candidate := Labels.create;
        Labels.capture_locked
          (item.label_candidate.all, item.label,
           Guiyom.Widget.Widget_Access(self), boundary, allocation,
           Guiyom.Widget.loose_constraints
             (constraints, item.parameters.inset,
              item.parameters.inset));
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  function box_child_constraints
    (item : Candidate; constraints : Guiyom.Measure_Constraints)
      return Guiyom.Measure_Constraints
  is
  begin
    if not item.captured or else item.box_child = null or else
      item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Frame.Prepared: unavailable Box constraints";
    end if;
    return Guiyom.Widget.loose_constraints
      (constraints, item.parameters.inset, item.parameters.inset);
  end box_child_constraints;

  procedure prepare_box_child
    (item : in out Candidate;
     child_measurement : Guiyom.Measure_Result;
     constraints : Guiyom.Measure_Constraints)
  is
  begin
    if not item.captured or else item.attempted or else
      item.settlement_started or else item.box_child = null or else
      not item.visible
    then
      raise Program_Error with "Guiyom.Frame.Prepared: invalid Box measurement";
    end if;
    item.attempted := True;
    Guiyom.validate (constraints);
    item.measurement := Guiyom.Widget.compose_measure_result
      (intrinsic_measurement (item.parameters, child_measurement),
       item.policy, constraints);
    item.prepared := True;
  end prepare_box_child;

  function allocated_box_child (item : Candidate) return Guiyom.Rect is
  begin
    if item.measurement_only then
      raise Program_Error with
        "Guiyom.Frame.Prepared: intrinsic-only Box allocation";
    end if;
    if item.box_child = null or else not item.allocation_ready or else
      not item.prepared or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Frame.Prepared: Box not allocated";
    end if;
    return child_allocation (item.parameters, item.allocation);
  end allocated_box_child;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.published or else
       item.widget = null or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Frame.Prepared: invalid prepared state";
    end if;
  end require_prepared_unpublished;

  type Preparation_Stage is
    (Initial_Stage, Measurement_Stage, Publication_Stage);

  procedure prepare_stage
    (item : in out Candidate;
     stage : Preparation_Stage;
     constraints : Guiyom.Measure_Constraints)
  is
    child_constraints : Guiyom.Measure_Constraints;
    child_measurement : Guiyom.Measure_Result :=
      (minimum => (0, 0), preferred => (0, 0));
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    child_constraints := Guiyom.Widget.loose_constraints
      (constraints, item.parameters.inset, item.parameters.inset);
    if item.label_candidate /= null then
      case stage is
        when Initial_Stage => Labels.prepare (item.label_candidate.all);
        when Measurement_Stage =>
          Labels.prepare_measurement
            (item.label_candidate.all, child_constraints);
        when Publication_Stage =>
          Labels.prepare_publication
            (item.label_candidate.all, child_constraints);
      end case;
      child_measurement :=
        Labels.prepared_measurement (item.label_candidate.all);
    end if;
    if item.visible then
      -- Empty and hidden-child Frames still recompose border and policy at
      -- every parent constraint stage, without creating a Label resource.
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic_measurement (item.parameters, child_measurement),
         item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else
       item.settlement_started or else item.box_child /= null
    then
      raise Program_Error with "Guiyom.Frame.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    prepare_stage (item, Initial_Stage, item.constraints);
  end prepare;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if item.measurement_attempted or else item.publication_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with
        "Guiyom.Frame.Prepared: invalid measurement stage";
    end if;
    item.measurement_attempted := True;
    prepare_stage (item, Measurement_Stage, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if not item.measurement_attempted or else item.publication_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with
        "Guiyom.Frame.Prepared: invalid publication stage";
    end if;
    item.publication_attempted := True;
    prepare_stage (item, Publication_Stage, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate)
  return Guiyom.Measure_Result is
  begin
    require_prepared_unpublished (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    require_prepared_unpublished (item);
    if item.measurement_only then
      raise Program_Error with
        "Guiyom.Frame.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with
        "Guiyom.Frame.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Frame.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    if item.label_candidate /= null then
      Labels.set_allocation
        (item.label_candidate.all,
         child_allocation
           (item.parameters, allocation));
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function child_current_locked
    (label : not null Guiyom.Widget.Widget_Access;
     parent, boundary : not null Guiyom.Widget.Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     revision : Interfaces.Unsigned_64;
     factory : Guiyom.Text_Layout_Factory.Factory_Access) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    current : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (label.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = generation and then
        Guiyom.Widget.Object(label.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive
        and then
        not Guiyom.Widget.Object(label.all).reclaim_requested
        and then Guiyom.Widget.Object(label.all).parent = parent
        and then
        Guiyom.Widget.Object(label.all).layout_input_revision = revision
        and then
        revision /= Interfaces.Unsigned_64'Last and then
        Guiyom.Widget.Object(label.all).text_layout_factory = factory;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end child_current_locked;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not item.prepared or else
       (item.visible and then not item.measurement_only and then
        not item.allocation_ready) or else
       item.widget = null or else
       item.settlement_started
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        Guiyom.Widget.Object(item.widget.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive
        and then
        not Guiyom.Widget.Object(item.widget.all).reclaim_requested and then
        Guiyom.Widget.Object(item.widget.all).parent = item.parent

        and then Guiyom.Widget.Object(item.widget.all).layout_input_revision =
          item.revision
        and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        Guiyom.Widget.Object(item.widget.all).text_layout_factory = item.factory
        and then
        child_membership_supported_locked (item.widget) and then
        ((item.label = null and then item.box_child = null and then
          Guiyom.Widget.Object(item.widget.all).children.is_empty) or else
         (item.label /= null and then
          Guiyom.Widget.Object(item.widget.all).children.length = 1 and then
          Guiyom.Widget.Object(item.widget.all).children(1) =
            Guiyom.Widget.Widget_Access(item.label)) or else
         (item.box_child /= null and then
          Guiyom.Widget.Object(item.widget.all).children.length = 1 and then
          Guiyom.Widget.Object(item.widget.all).children(1) =
            item.box_child));
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current and then item.box_child /= null then
        current := child_current_locked
          (item.box_child, Guiyom.Widget.Widget_Access(item.widget),
           item.boundary, item.box_generation, item.box_revision,
           item.factory);
      end if;
      if current and then item.label /= null then
        current := child_current_locked
          (Guiyom.Widget.Widget_Access(item.label),
           Guiyom.Widget.Widget_Access(item.widget), item.boundary,
           item.label_generation, item.label_revision, item.factory);
      end if;
      if current then
        current := topology_supported_locked
          (item.widget, allow_box_child => item.box_child /= null);
      end if;
      if current and then item.label_candidate /= null then
        current := Labels.is_current_locked (item.label_candidate.all);
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    require_prepared_unpublished (item);
    if item.visible and then not item.measurement_only and then
       not item.allocation_ready
    then
      raise Program_Error with "Guiyom.Frame.Prepared: allocation not assigned";
    end if;
    if item.label_candidate /= null then
      if item.measurement_only then
        Labels.publish_measurement_locked (item.label_candidate.all);
      else
        Labels.publish_locked (item.label_candidate.all);
      end if;
    end if;
    if item.visible then
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_child_revision :=
      (if item.box_child /= null then item.box_revision else item.label_revision);
    item.widget.prepared_child :=
      (if item.box_child /= null then item.box_child
       else Guiyom.Widget.Widget_Access(item.label));
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_child_generation :=
      (if item.box_child /= null then item.box_generation
       else item.label_generation);
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Frame_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     allow_box_child : Boolean := False;
     measurement_only : Boolean := False) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_cache_valid and then
        self.prepared_measurement_only = measurement_only and then
        Guiyom.Widget.Object(self.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive
        and then
        not Guiyom.Widget.Object(self.all).reclaim_requested
        and then Guiyom.Widget.Object(self.all).parent = expected_parent
        and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        Guiyom.Widget.Object(self.all).layout_input_revision /=
          Interfaces.Unsigned_64'Last
        and then
        Guiyom.Widget.Object(self.all).layout_input_revision =
          self.prepared_input_revision
        and then
        child_membership_supported_locked (self) and then
        ((self.prepared_child = null and then
          Guiyom.Widget.Object(self.all).children.is_empty) or else
         (self.prepared_child /= null and then
          Guiyom.Widget.Object(self.all).children.length = 1 and then
          Guiyom.Widget.Object(self.all).children(1) = self.prepared_child));
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current and then self.prepared_child /= null then
        current := child_current_locked
          (self.prepared_child,
           Guiyom.Widget.Widget_Access(self), boundary,
           self.prepared_child_generation, self.prepared_child_revision,
           Guiyom.Widget.Object(self.all).text_layout_factory);
      end if;
      if current then
        current := topology_supported_locked (self, allow_box_child);
      end if;
      if current
      and then (measurement_only or else
        (ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible))
      and then self.prepared_child /= null
      and then self.prepared_child.all'Tag = Guiyom.Widget.Label.Object'Tag
      and then Guiyom.Widget.Object(self.prepared_child.all).is_visible then
        if measurement_only then
          current := Labels.measurement_cache_current_locked
            (Guiyom.Widget.Label.Label_Access(self.prepared_child));
        else
          current := Labels.cache_current_locked
            (Guiyom.Widget.Label.Label_Access(self.prepared_child));
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, error);
        failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled (item) then return; end if;
      raise Program_Error with "Guiyom.Frame.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    if item.label_candidate /= null then
      begin
        Labels.settle (item.label_candidate.all);
        if Labels.is_settled (item.label_candidate.all) then
          Labels.dispose (item.label_candidate);
        end if;
      exception
        when error : others => remember (error);
      end;
    end if;
    if item.label_candidate = null and then not item.label_release_attempted
    then
      item.label_release_attempted := True;
      if item.label /= null then
        item.label_release_failed := True;
        begin
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(item.label));
          item.label := null;
          item.label_release_failed := False;
        exception
          when error : others => remember (error);
        end;
      end if;
    end if;
    if item.box_child /= null and then not item.box_release_attempted then
      item.box_release_attempted := True;
      item.box_release_failed := True;
      begin
        Guiyom.Widget.release_live (item.box_child);
        item.box_child := null;
        item.box_release_failed := False;
      exception
        when error : others => remember (error);
      end;
    end if;
    if item.label_candidate = null and then item.label = null and then
       item.box_child = null and then not item.label_release_failed and then
       not item.box_release_failed and then not item.release_attempted
    then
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
      raise Program_Error with "Guiyom.Frame.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then item.label = null and then
      item.box_child = null and then item.label_candidate = null and then
      not item.label_release_failed and then not item.box_release_failed
      and then
      not item.release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Frame.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Frame.Prepared;
