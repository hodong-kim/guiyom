-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Hyperlink.Prepared is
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

  function label_member_locked
    (self : not null Hyperlink_Access; expected_tag : Ada.Tags.Tag)
    return Boolean is
  begin
    -- Only receiver-owned membership is read before the Label's exact lease.
    return Guiyom.Widget.Widget_Access(self).all'Tag = expected_tag
      and then self.inner_label /= null
      and then Guiyom.Widget.Object(self.all).children.length = 1
      and then Guiyom.Widget.Object(self.all).children(1) =
        Guiyom.Widget.Widget_Access(self.inner_label);
  end label_member_locked;

  function measurement_topology_supported_locked
    (self : not null Hyperlink_Access; expected_tag : Ada.Tags.Tag)
  return Boolean is
  begin
    -- Caller has already proved authority for both receiver and owned Label.
    return label_member_locked(self, expected_tag)
      and then Guiyom.Widget.Widget_Access(self.inner_label).all'Tag =
        Guiyom.Widget.Label.Object'Tag
      and then Guiyom.Widget.Object(self.inner_label.all).children.is_empty;
  end measurement_topology_supported_locked;

  function topology_supported_locked (self : not null Hyperlink_Access)
  return Boolean is
  begin
    return measurement_topology_supported_locked (self, Object'Tag);
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Hyperlink_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False;
     expected_tag : Ada.Tags.Tag := Object'Tag)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Hyperlink.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Hyperlink.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Hyperlink.Prepared: boundary changed";
    end if;
    begin
      if Guiyom.Widget.Object(self.all).parent /= expected_parent or else
        Guiyom.Widget.Object(self.all).layout_input_revision =
          Interfaces.Unsigned_64'Last
        or else
        not label_member_locked
          (self, (if measurement_only then expected_tag else Object'Tag)) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with
          "Guiyom.Hyperlink.Prepared: unsupported capture";
      end if;
      item.expected_tag := expected_tag;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.measurement_only := measurement_only;
      item.visible := measurement_only or else (ancestor_visible
        and then Guiyom.Widget.Object(self.all).is_visible);
      item.factory := Guiyom.Widget.Object(self.all).text_layout_factory;
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      item.parameters := resolve_layout_parameters (item.scales);
      item.color := theme.palette.link_fg(link_state_locked (self.all));
      declare
        label_token : Guiyom.Widget.Boundary_Lease;
        label_acquired : Boolean := False;
        child : constant Guiyom.Widget.Label.Label_Access := self.inner_label;
      begin
        Guiyom.Widget.try_acquire_on_boundary
          (child.all, boundary, label_token, label_acquired);
        if not label_acquired then
          raise Program_Error with
            "Guiyom.Hyperlink.Prepared: Label boundary changed";
        end if;
        begin
          if not measurement_topology_supported_locked
              (self, (if measurement_only then expected_tag else Object'Tag)) or else
            Guiyom.Widget.Object(child.all).parent /=
            Guiyom.Widget.Widget_Access(self)
          or else
            Guiyom.Widget.Object(child.all).layout_input_revision =
              Interfaces.Unsigned_64'Last
            or else
            Guiyom.Widget.Object(child.all).text_layout_factory /= item.factory
            or else
            not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(child))
          then
            raise Program_Error with
              "Guiyom.Hyperlink.Prepared: unsupported Label";
          end if;
          item.label := child;
          item.label_revision :=
            Guiyom.Widget.Object(child.all).layout_input_revision;
          item.label_generation := label_token.generation;
        exception
          when others => Guiyom.Widget.release (label_token); raise;
        end;
        Guiyom.Widget.release (label_token);
      end;
      if item.visible then
        -- Legacy Hyperlink measures its owned Label even when that
        -- Label is hidden.
        -- Hyperlink/ancestor visibility alone suppresses this
        -- composition's work.
        item.label_candidate := Labels.create;
        Labels.capture_locked
          (item.label_candidate.all, item.label,
           Guiyom.Widget.Widget_Access(self), boundary, allocation,
           constraints, color_override => item.color'access);
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.published or else
       item.widget = null or else
       item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Hyperlink.Prepared: invalid prepared state";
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
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    child_constraints := constraints;
    if item.visible then
      case stage is
        when Initial_Stage => Labels.prepare (item.label_candidate.all);
        when Measurement_Stage =>
          Labels.prepare_measurement
            (item.label_candidate.all, child_constraints);
        when Publication_Stage =>
          Labels.prepare_publication
            (item.label_candidate.all, child_constraints);
      end case;
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic_measurement
           (item.parameters,
            Labels.prepared_measurement (item.label_candidate.all)),
         item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Hyperlink.Prepared: invalid prepare";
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
        "Guiyom.Hyperlink.Prepared: invalid measurement stage";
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
        "Guiyom.Hyperlink.Prepared: invalid publication stage";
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
      raise Program_Error with "Guiyom.Hyperlink.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with
        "Guiyom.Hyperlink.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Hyperlink.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    if item.visible then
      Labels.set_allocation
        (item.label_candidate.all,
         label_allocation
           (allocation,
            Labels.prepared_measurement (item.label_candidate.all).preferred));
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function label_current_locked
    (label : not null Guiyom.Widget.Label.Label_Access;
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
  end label_current_locked;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not item.prepared or else
       (item.visible and then not item.measurement_only and then not item.allocation_ready) or else
       item.widget = null or else item.label = null or else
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
        label_member_locked
          (item.widget, (if item.measurement_only then item.expected_tag
                         else Object'Tag)) and then
        item.widget.inner_label = item.label;
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales
          and then theme.palette.link_fg(link_state_locked (item.widget.all))
            = item.color;
      end if;
      if current then
        current := label_current_locked
          (item.label, Guiyom.Widget.Widget_Access(item.widget), item.boundary,
           item.label_generation, item.label_revision, item.factory) and then
          (if item.measurement_only then
             measurement_topology_supported_locked(item.widget, item.expected_tag)
           else topology_supported_locked(item.widget));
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
    if item.visible and then not item.measurement_only and then not item.allocation_ready then
      raise Program_Error with
        "Guiyom.Hyperlink.Prepared: allocation not assigned";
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
    item.widget.prepared_color := item.color;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_label_revision := item.label_revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_label_generation := item.label_generation;
    item.widget.prepared_cache_valid := not item.measurement_only;
    item.widget.prepared_measurement_only_valid := item.measurement_only;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Hyperlink_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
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
      current := (if measurement_only then
                    self.prepared_measurement_only_valid
                  else self.prepared_cache_valid) and then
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
        label_member_locked(self, Object'Tag);
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales and then
          theme.palette.link_fg(link_state_locked (self.all)) =
            self.prepared_color;
      end if;
      if current then
        current := label_current_locked
          (self.inner_label, Guiyom.Widget.Widget_Access(self), boundary,
           self.prepared_label_generation, self.prepared_label_revision,
           Guiyom.Widget.Object(self.all).text_layout_factory) and then
          topology_supported_locked(self);
      end if;
      if current then
        if measurement_only then
          current := Labels.measurement_cache_current_locked(self.inner_label);
        elsif ancestor_visible and then
          Guiyom.Widget.Object(self.all).is_visible
        then
          current := Labels.cache_current_locked(self.inner_label);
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
    if item.label_candidate = null and then item.label = null and then
       not item.label_release_failed and then not item.release_attempted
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
      raise Program_Error with "Guiyom.Hyperlink.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then item.label = null and then
      item.label_candidate = null and then not item.label_release_failed
      and then
      not item.release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with
        "Guiyom.Hyperlink.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Hyperlink.Prepared;
