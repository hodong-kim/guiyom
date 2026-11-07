-- ============================================================================
-- guiyom-widget-label-prepared.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Clair.Status;

with Guiyom.Text_Layout.Numeric_Evidence;

package body Guiyom.Widget.Label.Prepared is

  use type Ada.Tags.Tag;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Wrap_Mode;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  procedure stage_binding_locked
    (self : not null Label_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, expected_boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Label.Prepared: staging boundary changed";
    end if;
    begin
      require_live_locked (self.all);
      require_layout_ownership_locked (self.all);
      if Guiyom.Widget.Object'class(self.all)'tag /= Object'tag or else
         self.parent /= expected_parent or else self.is_lock_boundary or else
         not self.children.is_empty or else
         self.layout_input_revision = Interfaces.Unsigned_64'last or else
         self.pending_layout /= null or else self.pending_layout_factory /= null or else
         self.text_layout_factory /= self.layout_factory
      then
        raise Program_Error with "Guiyom.Label.Prepared: unsupported binding row";
      end if;
      self.prepared_mode := True;
      self.prepared_cache_valid := False;
      self.prepared_measurement_only_valid := False;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end stage_binding_locked;

  procedure stage_detached_binding
    (self : not null Label_Access;
     text_factory : Guiyom.Text_Layout_Factory.Factory_Access;
     image_factory : Guiyom.Image_Resource_Factory.Factory_Access)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, Guiyom.Widget.Widget_Access(self), token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Label.Prepared: staging row is not detached";
    end if;
    begin
      require_live_locked (self.all);
      require_layout_ownership_locked (self.all);
      if Guiyom.Widget.Object'class(self.all)'tag /= Object'tag or else
         self.parent /= null or else self.is_lock_boundary or else
         not self.children.is_empty or else
         self.layout_input_revision = Interfaces.Unsigned_64'last or else
         self.layout /= null or else self.pending_layout /= null or else
         self.pending_layout_factory /= null or else
         not Guiyom.Render_Resources.is_null (self.prepared_paragraph)
      then
        raise Program_Error with "Guiyom.Label.Prepared: staging row owns resources";
      end if;
      Guiyom.Widget.advance_layout_revision_locked (self.all);
      self.text_layout_factory := text_factory;
      self.layout_factory := text_factory;
      self.image_resource_factory := image_factory;
      self.prepared_mode := True;
      self.prepared_cache_valid := False;
      self.prepared_measurement_only_valid := False;
      self.theme_cache_valid := False;
      self.theme_cache_boundary := null;
      self.legacy_text_dirty := True;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end stage_detached_binding;

  procedure capture_locked
    (item            : in out Candidate;
     self            : not null Label_Access;
     expected_parent : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     allocation      : Guiyom.Rect;
     constraints     : Guiyom.Measure_Constraints;
     color_override  : access constant Guiyom.Color_RGBA := null)
  is
    theme    : Guiyom.Theme.Definition;
    token    : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Label.Prepared: candidate is not empty";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Label.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, expected_boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Label.Prepared: boundary changed";
    end if;
    begin
      require_live_locked (self.all);
      require_layout_ownership_locked (self.all);
      if self.layout_input_revision = Interfaces.Unsigned_64'last or else
         self.parent /= expected_parent or else
         not self.children.is_empty or else self.pending_layout /= null or else
         self.pending_layout_factory /= null
      then
        raise Program_Error with "Guiyom.Label.Prepared: unsupported capture";
      end if;
      if not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self)) then
        raise Program_Error with "Guiyom.Label.Prepared: Label is not live";
      end if;
      -- Durable ownership precedes every fallible immutable input copy.
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := expected_boundary;
      item.generation := token.generation;
      item.input_revision := self.layout_input_revision;
      item.numeric_evidence_required := self.numeric_evidence_required;
      item.factory := self.text_layout_factory;
      if item.factory /= self.layout_factory then
        raise Program_Error with "Guiyom.Label.Prepared: factory mismatch";
      end if;
      expected_boundary.all.capture_theme_locked (theme, item.theme_revision);
      expected_boundary.all.capture_scales_locked (item.scales);
      item.text := self.text;
      item.font := configured_font_locked (self.all, theme, item.scales);
      item.color :=
        (if color_override = null then
           configured_text_color_locked (self.all, theme)
         else color_override.all);
      item.underline := self.underline;
      item.wrap_mode := self.wrap_mode;
      item.allocation := allocation;
      item.constraints := constraints;
      item.policy := self.size_policy;
      -- Reentrant setters during preparation mutate intent, never a layout
      -- currently being consumed by the provider outside the boundary.
      self.prepared_mode := True;
      item.captured := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  procedure prepare_stage
    (item        : in out Candidate;
     stage       : Stage_Kind;
     constraints : Guiyom.Measure_Constraints)
  is
    result : Stage_Result renames item.stages(stage);
    status : Clair.Status.Code;
    size   : Guiyom.Size := (0, 0);
    width  : Guiyom.Coord := -1;
  begin
    if result.attempted then
      raise Program_Error with "Guiyom.Label.Prepared: stage already attempted";
    end if;
    -- Close publication before any validation or provider operation can fail.
    item.prepared := False;
    result.attempted := True;
    Guiyom.validate (constraints);
    result.constraints := constraints;
    for earlier in Stage_Kind loop
      if earlier < stage and then item.stages(earlier).prepared and then
         item.stages(earlier).constraints = constraints
      then
        item.selected := earlier;
        item.prepared := True;
        return;
      end if;
    end loop;
    case constraints.horizontal.maximum.kind is
      when Guiyom.Finite =>
        width := Guiyom.Coord(constraints.horizontal.maximum.value);
      when Guiyom.Unbounded =>
        null;
    end case;
    if item.factory /= null then
      -- Each durable slot owns its output before create/configure can raise.
      status := item.factory.create_layout (result.layout);
      if status /= Clair.Status.OK or else result.layout = null then
        if status = Clair.Status.OUT_OF_MEMORY and then result.layout = null then
          raise Storage_Error with "Guiyom.Label.Prepared: allocation failed";
        end if;
        raise Program_Error with "Guiyom.Label.Prepared: creation failed";
      end if;
      Guiyom.Text_Layout.Numeric_Evidence.set_required
        (result.layout.all, item.numeric_evidence_required);
      result.layout.set_text (Ada.Strings.Unbounded.to_string (item.text));
      result.layout.set_font_description (item.font);
      result.layout.set_text_color (item.color);
      result.layout.set_underline (item.underline);
      result.layout.set_max_width (width);
      result.layout.set_wrap_mode (item.wrap_mode);
      result.extents := result.layout.get_extents;
      if result.extents.width < 0 or else result.extents.height < 0 then
        raise Program_Error with "Guiyom.Label.Prepared: negative extents";
      end if;
      result.layout.retain_paragraph_resource (result.paragraph);
      size := (Guiyom.Widget.to_extent (result.extents.width),
               Guiyom.Widget.to_extent (result.extents.height));
    end if;
    result.measurement := Guiyom.Widget.compose_measure_result
      ((minimum => size, preferred => size), item.policy, constraints);
    result.prepared := True;
    item.selected := stage;
    item.prepared := True;
  end prepare_stage;

  procedure prepare (item : in out Candidate) is
  begin
    if not item.captured or else item.prepare_attempted or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Label.Prepared: invalid prepare";
    end if;
    item.prepare_attempted := True;
    prepare_stage (item, Initial_Stage, item.constraints);
  end prepare;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.published or else item.widget = null
       or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Label.Prepared: invalid solver state";
    end if;
  end require_prepared_unpublished;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if item.measurement_attempted or else item.publication_attempted or else
       item.allocation_updated
    then
      raise Program_Error with "Guiyom.Label.Prepared: invalid measurement stage";
    end if;
    item.measurement_attempted := True;
    prepare_stage (item, Measurement_Stage, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if not item.measurement_attempted or else item.publication_attempted or else
       item.allocation_updated
    then
      raise Program_Error with "Guiyom.Label.Prepared: invalid publication stage";
    end if;
    item.publication_attempted := True;
    prepare_stage (item, Publication_Stage, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate)
  return Guiyom.Measure_Result is
  begin
    require_prepared_unpublished (item);
    return item.stages(item.selected).measurement;
  end prepared_measurement;

  procedure query_numeric_bound
    (item : Candidate; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents)
  is
    layout_extents : Guiyom.Text_Layout.Extents;
  begin
    require_prepared_unpublished(item);
    bound := -1;
    paragraph_extents := item.stages(item.selected).extents;
    if item.numeric_evidence_required and then item.stages(item.selected).layout /= null then
      Guiyom.Text_Layout.Numeric_Evidence.query_bound
        (item.stages(item.selected).layout.all, bound, layout_extents);
      if bound >= 0 and then
        (layout_extents.width /= paragraph_extents.width or else
         layout_extents.height /= paragraph_extents.height)
      then
        raise Program_Error with "Prepared numeric evidence does not match measured Layout";
      end if;
    end if;
  end query_numeric_bound;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
  begin
    require_prepared_unpublished (item);
    if item.allocation_updated then
      raise Program_Error with "Guiyom.Label.Prepared: allocation already set";
    end if;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Label.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    item.allocation_updated := True;
  end set_allocation;

  function is_current_locked (item : Candidate) return Boolean is
    token    : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
    current  : Boolean := False;
  begin
    if not item.prepared or else item.settlement_started or else
       item.widget = null or else item.parent = null or else
       item.boundary = null
    then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then
      return False;
    end if;
    begin
      if token.generation = item.generation and then
         item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
         and then not item.widget.reclaim_requested and then
         item.widget.parent = item.parent and then
         item.widget.layout_input_revision /= Interfaces.Unsigned_64'last
         and then item.widget.layout_input_revision = item.input_revision
         and then
         item.widget.numeric_evidence_required = item.numeric_evidence_required and then
         item.widget.wrap_mode = item.wrap_mode and then
         item.widget.text_layout_factory = item.factory and then
         item.widget.layout_factory = item.factory and then
         item.widget.pending_layout = null and then
         item.widget.pending_layout_factory = null and then
         not item.widget.layout_cleanup_failed and then
         not item.widget.pending_layout_cleanup_failed and then
         not item.widget.paragraph_cleanup_failed and then
         item.widget.children.is_empty and then
         (not item.published or else
          prepared_cache_current_locked (item.widget.all))
      then
        item.boundary.all.capture_theme_locked (theme, revision);
        item.boundary.all.capture_scales_locked (scales);
        current := revision = item.theme_revision and then
          scales = item.scales;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  procedure commit_prepared_locked
    (item : in out Candidate; presentation : Boolean) is
    previous : Guiyom.Text_Layout.Layout_Access;
    result   : Stage_Result renames item.stages(item.selected);
  begin
    -- The Window validates the complete pass immediately before this call,
    -- under the same root boundary. No fallible dispatch belongs below here.
    require_prepared_unpublished (item);
    previous := item.widget.layout;
    item.widget.layout := result.layout;
    result.layout := previous;
    Guiyom.Render_Resources.swap
      (item.widget.prepared_paragraph, result.paragraph);
    item.widget.prepared_extents := result.extents;
    item.widget.measure_result := result.measurement;
    if presentation then
      Guiyom.Widget.commit_geometry
        (Guiyom.Widget.Object(item.widget.all), item.allocation);
    end if;
    item.widget.theme_cache_boundary := item.boundary;
    item.widget.seen_theme_revision := item.theme_revision;
    item.widget.theme_cache_valid := True;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_input_revision := item.input_revision;
    item.widget.prepared_mode := presentation;
    item.widget.prepared_cache_valid := presentation;
    item.widget.prepared_measurement_only_valid := not presentation;
    item.widget.legacy_text_dirty := False;
    item.published := True;
  end commit_prepared_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    commit_prepared_locked (item, presentation => True);
  end publish_locked;

  procedure publish_measurement_locked (item : in out Candidate) is
  begin
    commit_prepared_locked (item, presentation => False);
  end publish_measurement_locked;

  function cache_current_locked (self : not null Label_Access)
  return Boolean is
  begin
    return prepared_cache_current_locked (self.all);
  end cache_current_locked;

  function measurement_cache_current_locked
    (self : not null Label_Access) return Boolean
  is
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    -- Capture can route reentrant setters to intent-only updates without
    -- changing a published intrinsic result. That routing flag is not receipt
    -- provenance; real input changes still invalidate the checks below.
    if not self.prepared_measurement_only_valid or else
      self.prepared_cache_valid or else
      self.legacy_text_dirty or else
      self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
      self.reclaim_requested or else not self.theme_cache_valid or else
      self.theme_cache_boundary = null or else
      self.cached_lock_target /= self.theme_cache_boundary or else
      self.cached_lock_generation /= self.prepared_generation or else
      self.layout_input_revision = Interfaces.Unsigned_64'Last or else
      self.layout_input_revision /= self.prepared_input_revision or else
      self.text_layout_factory /= self.layout_factory
    then
      return False;
    end if;
    self.theme_cache_boundary.capture_theme_locked(theme, revision);
    self.theme_cache_boundary.capture_scales_locked(scales);
    return revision = self.seen_theme_revision and then
      scales = self.prepared_scales;
  end measurement_cache_current_locked;

  procedure settle (item : in out Candidate) is
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failed        : Boolean := False;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.save_occurrence (first_failure, failure);
        failed := True;
      end if;
    end remember;
  begin
    item.settlement_started := True;
    for stage in Stage_Kind loop
      declare
        result : Stage_Result renames item.stages(stage);
      begin
        if not result.paragraph_release_attempted then
          result.paragraph_release_attempted := True;
          result.paragraph_release_failed := True;
          begin
            Guiyom.Render_Resources.clear (result.paragraph);
            result.paragraph_release_failed := False;
          exception
            when failure : others => remember (failure);
          end;
        end if;
        if not result.layout_release_attempted then
          result.layout_release_attempted := True;
          result.layout_release_failed := True;
          begin
            destroy_layout (item.factory, result.layout);
            result.layout_release_failed := False;
          exception
            when failure : others => remember (failure);
          end;
        end if;
      end;
    end loop;
    -- Every independent slot is attempted, but an uncertain release retains
    -- the Label hold and the owner's factory/runtime lifetime.
    if (for all stage in Stage_Kind =>
          not item.stages(stage).layout_release_failed and then
          not item.stages(stage).paragraph_release_failed) and then
       not item.hold_release_attempted
    then
      item.hold_release_attempted := True;
      if item.widget /= null then
        item.hold_release_failed := True;
        begin
          Guiyom.Widget.release_live
            (Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null;
          item.hold_release_failed := False;
        exception
          when failure : others => remember (failure);
        end;
      end if;
    end if;
    if failed then
      Ada.Exceptions.reraise_occurrence (first_failure);
    elsif not is_settled (item) then
      raise Program_Error with "Guiyom.Label.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then
      (for all stage in Stage_Kind =>
         item.stages(stage).layout = null and then
         Guiyom.Render_Resources.is_null (item.stages(stage).paragraph) and then
         not item.stages(stage).layout_release_failed and then
         not item.stages(stage).paragraph_release_failed) and then
      not item.hold_release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Label.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;

end Guiyom.Widget.Label.Prepared;
