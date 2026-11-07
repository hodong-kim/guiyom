-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Scroll_Bar.Prepared is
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
  use type Guiyom.Widget.Scroll.Context_Access;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked (self : not null Scroll_Bar_Access)
  return Boolean is
  begin
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag
      and then Guiyom.Widget.Object(self.all).children.is_empty;
  end topology_supported_locked;

  function targets_context_locked
    (self : not null Scroll_Bar_Access;
     context : Guiyom.Widget.Scroll.Context_Access) return Boolean is
  begin
    return self.orientation = Vertical and then context /= null and then
      Guiyom.Widget.Scroll.Prepared.same_context
        (self.scroll_lease, context.all);
  end targets_context_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Scroll_Bar_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Scroll_Bar.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Scroll_Bar.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Scroll_Bar.Prepared: boundary changed";
    end if;
    begin
      if Guiyom.Widget.Object(self.all).parent /= expected_parent or else
        Guiyom.Widget.Object(self.all).layout_input_revision =
          Interfaces.Unsigned_64'Last
        or else
        not topology_supported_locked (self) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with
          "Guiyom.Scroll_Bar.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.visible := ancestor_visible
      and then Guiyom.Widget.Object(self.all).is_visible;
      item.measurement_only := measurement_only;
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      item.orientation := self.orientation;
      item.thickness := Guiyom.Widget.to_physical_extent
        (theme.metrics.scroll_bar_extent, item.scales.display_scale);
      item.minimum_thumb := Guiyom.Widget.to_physical_extent
        (theme.metrics.scroll_bar_minimum_thumb_extent,
         item.scales.display_scale);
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
        "Guiyom.Scroll_Bar.Prepared: invalid prepared state";
    end if;
  end require_prepared_unpublished;

  procedure prepare_stage
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    if item.visible then
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic_measurement
           (item.orientation, item.thickness, item.minimum_thumb), item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Scroll_Bar.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    prepare_stage (item, item.constraints);
  end prepare;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if item.measurement_attempted or else item.publication_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: invalid measurement stage";
    end if;
    item.measurement_attempted := True;
    prepare_stage (item, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    require_prepared_unpublished (item);
    if not item.measurement_attempted or else item.publication_attempted or else
       item.allocation_attempted
    then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: invalid publication stage";
    end if;
    item.publication_attempted := True;
    prepare_stage (item, constraints);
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
        "Guiyom.Scroll_Bar.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Scroll_Bar.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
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
        topology_supported_locked (item.widget);
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  procedure publish_impl_locked
    (item : in out Candidate; measurement_only : Boolean)
  is
  begin
    require_prepared_unpublished (item);
    if item.measurement_only /= measurement_only then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: publication mode mismatch";
    end if;
    if item.visible and then not measurement_only and then
      not item.allocation_ready
    then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: allocation not assigned";
    end if;
    if item.visible then
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    -- A hidden measurement has no committed Geometry. Never let the
    -- ordinary cache claim a current arranged Bar from scalar values.
    item.widget.prepared_cache_valid := not measurement_only;
    item.widget.prepared_measurement_only_valid := measurement_only;
    item.published := True;
  end publish_impl_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    publish_impl_locked(item, measurement_only => False);
  end publish_locked;

  procedure publish_measurement_locked (item : in out Candidate) is
  begin
    publish_impl_locked(item, measurement_only => True);
  end publish_measurement_locked;

  function measurement_cache_current_locked
    (self : not null Scroll_Bar_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_measurement_only_valid and then
        not self.prepared_cache_valid and then
        Guiyom.Widget.Object(self.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not Guiyom.Widget.Object(self.all).reclaim_requested and then
        Guiyom.Widget.Object(self.all).parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        Guiyom.Widget.Object(self.all).layout_input_revision /=
          Interfaces.Unsigned_64'Last and then
        Guiyom.Widget.Object(self.all).layout_input_revision =
          self.prepared_input_revision and then
        topology_supported_locked(self);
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
  end measurement_cache_current_locked;

  function cache_current_locked
    (self : not null Scroll_Bar_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True) return Boolean
  is
    pragma Unreferenced (ancestor_visible);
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
        topology_supported_locked (self);
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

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
      raise Program_Error with "Guiyom.Scroll_Bar.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then not item.release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with
        "Guiyom.Scroll_Bar.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Scroll_Bar.Prepared;
