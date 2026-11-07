-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Image_Button.Prepared is
  use type Guiyom.Widget.Image.Image_Access;
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function owned_image_member_locked (self : not null Image_Button_Access)
  return Boolean is
  begin
    -- Receiver fields only: membership is not authority to read the child.
    return Guiyom.Widget.Widget_Access(self).all'Tag = Object'Tag
      and then self.inner_image /= null
      and then Guiyom.Widget.Object(self.all).children.length = 1
      and then
      Guiyom.Widget.Object(self.all).children(1) =
        Guiyom.Widget.Widget_Access(self.inner_image);
  end owned_image_member_locked;

  function topology_supported_locked (self : not null Image_Button_Access)
  return Boolean is
  begin
    -- Caller has proved both nodes on the same uninterrupted exact boundary.
    return owned_image_member_locked (self) and then
      Guiyom.Widget.Widget_Access(self.inner_image).all'Tag =
        Guiyom.Widget.Image.Object'Tag
      and then
      Guiyom.Widget.Object(self.inner_image.all).children.is_empty;
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Image_Button_Access;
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
      raise Program_Error with "Guiyom.Image_Button.Prepared: nonempty candidate";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Image_Button.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Image_Button.Prepared: boundary changed";
    end if;
    begin
      if Guiyom.Widget.Object(self.all).parent /= expected_parent or else
        Guiyom.Widget.Object(self.all).layout_input_revision =
          Interfaces.Unsigned_64'Last
        or else
        not owned_image_member_locked (self) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with
          "Guiyom.Image_Button.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := Guiyom.Widget.Object(self.all).layout_input_revision;
      item.measurement_only := measurement_only;
      item.visible := measurement_only or else
        (ancestor_visible and then Guiyom.Widget.Object(self.all).is_visible);
      item.policy := Guiyom.Widget.Object(self.all).size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      item.parameters := resolve_layout_parameters
        (theme, item.scales, self.content_extent);
      declare
        image_token : Guiyom.Widget.Boundary_Lease;
        image_acquired : Boolean := False;
        child : constant Guiyom.Widget.Image.Image_Access := self.inner_image;
      begin
        Guiyom.Widget.try_acquire_on_boundary
          (child.all, boundary, image_token, image_acquired);
        if not image_acquired then
          raise Program_Error with
            "Guiyom.Image_Button.Prepared: Image boundary changed";
        end if;
        begin
          if not topology_supported_locked (self) or else
            Guiyom.Widget.Object(child.all).parent /=
            Guiyom.Widget.Widget_Access(self)
          or else
            Guiyom.Widget.Object(child.all).layout_input_revision =
              Interfaces.Unsigned_64'Last
            or else
            not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(child))
          then
            raise Program_Error with
              "Guiyom.Image_Button.Prepared: unsupported Image";
          end if;
          item.image := child;
          item.image_revision :=
            Guiyom.Widget.Object(child.all).layout_input_revision;
          item.image_generation := image_token.generation;
        exception
          when others => Guiyom.Widget.release (image_token); raise;
        end;
        Guiyom.Widget.release (image_token);
      end;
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
        "Guiyom.Image_Button.Prepared: invalid prepared state";
    end if;
  end require_prepared_unpublished;

  procedure prepare_stage
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints) is
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    if item.visible then
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic_measurement (item.parameters), item.policy, constraints);
    end if;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.attempted or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Image_Button.Prepared: invalid prepare";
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
        "Guiyom.Image_Button.Prepared: invalid measurement stage";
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
        "Guiyom.Image_Button.Prepared: invalid publication stage";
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
        "Guiyom.Image_Button.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with
        "Guiyom.Image_Button.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with
        "Guiyom.Image_Button.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    if item.visible then
      item.image_rect := image_allocation (item.parameters, allocation);
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function image_current_locked
    (image : not null Guiyom.Widget.Image.Image_Access;
     parent, boundary : not null Guiyom.Widget.Widget_Access;
     generation : Guiyom.Boundary_Lifetime.Generation;
     revision : Interfaces.Unsigned_64) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    current : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (image.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = generation and then
        Guiyom.Widget.Object(image.all).lifecycle_state =
          Guiyom.Protocol.Widget_Lifecycle.Alive
        and then
        not Guiyom.Widget.Object(image.all).reclaim_requested
        and then Guiyom.Widget.Object(image.all).parent = parent
        and then
        Guiyom.Widget.Object(image.all).layout_input_revision = revision
        and then
        revision /= Interfaces.Unsigned_64'Last;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end image_current_locked;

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
       item.widget = null or else item.image = null or else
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
        owned_image_member_locked (item.widget) and then
        item.widget.inner_image = item.image;
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        current := image_current_locked
          (item.image, Guiyom.Widget.Widget_Access(item.widget), item.boundary,
           item.image_generation, item.image_revision)
          and then topology_supported_locked (item.widget);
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
      raise Program_Error with
        "Guiyom.Image_Button.Prepared: allocation not assigned";
    end if;
    if item.visible then
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.image.all), item.image_rect);
      end if;
      Guiyom.Widget.Object(item.widget.all).measure_result := item.measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_image_revision := item.image_revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_image_generation := item.image_generation;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Image_Button_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean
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
        owned_image_member_locked (self);
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        current := image_current_locked
          (self.inner_image, Guiyom.Widget.Widget_Access(self), boundary,
           self.prepared_image_generation, self.prepared_image_revision)
          and then topology_supported_locked (self);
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
    if not item.image_release_attempted then
      item.image_release_attempted := True;
      if item.image /= null then
        item.image_release_failed := True;
        begin
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(item.image));
          item.image := null;
          item.image_release_failed := False;
        exception
          when error : others => remember (error);
        end;
      end if;
    end if;
    if item.image = null and then
       not item.image_release_failed and then not item.release_attempted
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
      raise Program_Error with "Guiyom.Image_Button.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then item.image = null and then
      not item.image_release_failed
      and then
      not item.release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with
        "Guiyom.Image_Button.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Image_Button.Prepared;
