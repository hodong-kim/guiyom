-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Text_Editor.Prepared is
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked (self : not null Text_Editor_Access)
    return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag and then
      Guiyom.Widget.Object(self.all).children.is_empty;
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Text_Editor_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else item.settlement_started then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Text_Editor.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: boundary changed";
    end if;
    begin
      if Guiyom.Widget.Object(self.all).parent /= expected_parent or else
         Guiyom.Widget.Object(self.all).layout_input_revision = Interfaces.Unsigned_64'Last or else
         self.staging_faulted or else self.layout_factory = null or else
         self.layout_factory /= boundary.get_text_layout_factory or else
         not topology_supported_locked (self) or else
         not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Text_Editor.Prepared: unsupported capture";
      end if;
      -- Publish the physical obligation before any subsequent fallible capture.
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.factory := self.layout_factory;
      item.local_visible := Guiyom.Widget.Object(self.all).is_visible;
      item.visible := ancestor_visible and then item.local_visible;
      item.measurement_only := measurement_only;
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.constraints := constraints;
      item.allocation := allocation;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      if item.visible then
        item.intrinsic := layout_intrinsic_locked (self.all, item.scales.text_scale_factor);
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.publication_attempted or else
       item.widget = null or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid prepared state";
    end if;
  end require_prepared_unpublished;

  procedure prepare_stage
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    if item.visible then
      item.measurement := Guiyom.Widget.compose_measure_result
        (item.intrinsic, item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else item.settlement_started then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    prepare_stage (item, item.constraints);
  end prepare;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if item.measurement_attempted or else item.publication_stage_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid measurement stage";
    end if;
    item.measurement_attempted := True;
    prepare_stage (item, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if not item.measurement_attempted or else item.publication_stage_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid publication stage";
    end if;
    item.publication_stage_attempted := True;
    prepare_stage (item, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared_unpublished (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    require_prepared_unpublished (item);
    if item.measurement_only or else item.allocation_attempted then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid allocation mode or repeat";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Text_Editor.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function guarded_publication_ready (item : Candidate) return Boolean is
  begin
    return item.captured and then item.prepared and then item.widget /= null and then
      not item.publication_attempted and then not item.settlement_started and then
      (not item.visible or else item.measurement_only or else item.allocation_ready);
  end guarded_publication_ready;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    if not guarded_publication_ready (item) then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        Guiyom.Widget.Object(item.widget.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not Guiyom.Widget.Object(item.widget.all).reclaim_requested and then
        Guiyom.Widget.Object(item.widget.all).parent = item.parent and then
        Guiyom.Widget.Object(item.widget.all).layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        Guiyom.Widget.Object(item.widget.all).is_visible = item.local_visible and then
        not item.widget.staging_faulted and then item.widget.layout_factory = item.factory and then
        item.boundary.get_text_layout_factory = item.factory and then
        topology_supported_locked (item.widget);
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current and then item.visible then
        current := layout_intrinsic_locked (item.widget.all, scales.text_scale_factor) = item.intrinsic;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  procedure publish_impl_locked (item : in out Candidate; measurement_only : Boolean) is
  begin
    if not guarded_publication_ready (item) or else item.measurement_only /= measurement_only then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: invalid publication";
    end if;
    -- The caller already proved all candidates current under this uninterrupted
    -- root LCBS. Failed publication cannot be retried even after partial writes.
    item.publication_attempted := True;
    if item.visible then
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not measurement_only then
        Guiyom.Widget.commit_geometry (Guiyom.Widget.Object(item.widget.all), item.allocation);
        apply_layout_allocation_locked (item.widget.all, item.allocation);
      end if;
      item.widget.prepared_layout_intrinsic := item.intrinsic;
      item.widget.prepared_layout_measurement := item.measurement;
    end if;
  end publish_impl_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    publish_impl_locked (item, measurement_only => False);
  end publish_locked;

  procedure publish_measurement_locked (item : in out Candidate) is
  begin
    publish_impl_locked (item, measurement_only => True);
  end publish_measurement_locked;

  function layout_postcondition_current_locked
    (self : not null Text_Editor_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := Guiyom.Widget.Object(self.all).lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not Guiyom.Widget.Object(self.all).reclaim_requested and then
        Guiyom.Widget.Object(self.all).parent = expected_parent and then
        Guiyom.Widget.Object(self.all).layout_input_revision /= Interfaces.Unsigned_64'Last and then
        not self.staging_faulted and then self.layout_factory /= null and then
        self.layout_factory = boundary.get_text_layout_factory and then topology_supported_locked (self);
      if current and then ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible then
        boundary.capture_scales_locked (scales);
        current := layout_intrinsic_locked (self.all, scales.text_scale_factor) = self.prepared_layout_intrinsic and then
          Guiyom.Widget.Object(self.all).measure_result = self.prepared_layout_measurement;
        if current and then not measurement_only then
          current := self.viewport_width = Guiyom.Widget.to_extent (Guiyom.Widget.Object(self.all).width) and then
            self.viewport_height = Guiyom.Widget.to_extent (Guiyom.Widget.Object(self.all).height);
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end layout_postcondition_current_locked;

  procedure settle (item : in out Candidate) is
  begin
    item.settlement_started := True;
    if not item.release_attempted then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(item.widget));
        item.widget := null;
        item.release_failed := False;
      end if;
    end if;
    if not is_settled (item) then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then not item.release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Text_Editor.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Text_Editor.Prepared;
