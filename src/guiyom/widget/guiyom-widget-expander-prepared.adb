-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Column;
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Expander.Prepared is
  package Labels renames Guiyom.Widget.Label.Prepared;
  use type Labels.Candidate_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function members_supported_locked (self : not null Expander_Access)
    return Boolean is
  begin
    return self.all'Tag = Object'Tag and then
      self.title_label /= null and then self.content /= null and then
      Natural(self.children.length) = 2 and then
      self.children(1) = Guiyom.Widget.Widget_Access(self.title_label) and then
      self.children(2) = self.content;
  end members_supported_locked;

  function topology_supported_locked (self : not null Expander_Access)
    return Boolean is
  begin
    -- Whole-root authority precedes this capability query. Capture/current/cache
    -- additionally acquire each fresh owned child before private child reads.
    return members_supported_locked(self) and then
      not self.animation_active and then
      (if self.expanded then self.animation_value = ANIMATION_FULL
       else self.animation_value = 0) and then
      self.title_label.is_visible and then
      self.content.is_visible = self.expanded and then
      Guiyom.Widget.Widget_Access(self.title_label).all'Tag =
        Guiyom.Widget.Label.Object'Tag and then
      Guiyom.Widget.Object(self.title_label.all).children.is_empty and then
      self.content.all'Tag = Guiyom.Widget.Layout.Column.Object'Tag and then
      Natural(self.content.children.length) in 1 .. 8;
  end topology_supported_locked;

  function children_supported_locked
    (self : not null Expander_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    title_token, content_token : Guiyom.Widget.Boundary_Lease;
    title_acquired, content_acquired : Boolean := False;
    current : Boolean := False;
  begin
    if not members_supported_locked(self) then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.title_label.all, boundary, title_token, title_acquired);
    if not title_acquired then return False; end if;
    begin
      Guiyom.Widget.try_acquire_on_boundary
        (self.content.all, boundary, content_token, content_acquired);
      if content_acquired then
        begin
          current := topology_supported_locked(self) and then
            Guiyom.Widget.Object(self.title_label.all).parent =
              Guiyom.Widget.Widget_Access(self) and then
            self.content.parent = Guiyom.Widget.Widget_Access(self) and then
            Guiyom.Widget.Object(self.title_label.all).layout_input_revision /=
              Interfaces.Unsigned_64'Last and then
            self.content.layout_input_revision /= Interfaces.Unsigned_64'Last
            and then
            Guiyom.Widget.Object(self.title_label.all).text_layout_factory =
              self.text_layout_factory and then
            self.content.text_layout_factory = self.text_layout_factory;
        exception
          when others => Guiyom.Widget.release(content_token); raise;
        end;
        Guiyom.Widget.release(content_token);
      end if;
    exception
      when others => Guiyom.Widget.release(title_token); raise;
    end;
    Guiyom.Widget.release(title_token);
    return current;
  end children_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Expander_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    metrics : Guiyom.Theme.Metrics;
    horizontal_padding, indicator, gap, header_padding : Guiyom.Extent;
  begin
    if item.capture_attempted or else item.captured or else item.widget /= null or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Expander.Prepared: nonempty candidate";
    end if;
    item.capture_attempted := True;
    Guiyom.validate(constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Expander.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Expander.Prepared: changed boundary";
    end if;
    begin
      if not members_supported_locked(self) or else
        self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested or else
        self.text_layout_factory /= boundary.text_layout_factory or else
        not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Expander.Prepared: unsupported capture";
      end if;
      item.widget := self;
      if not children_supported_locked(self, boundary) then
        raise Program_Error with "Guiyom.Expander.Prepared: unsupported children";
      end if;
      item.ancestor_visible := ancestor_visible;
      item.measurement_only := measurement_only;
      item.visible := measurement_only or else (ancestor_visible and self.is_visible);
      item.expanded := self.expanded;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.title_revision := Guiyom.Widget.Object(self.title_label.all).layout_input_revision;
      item.content_revision := self.content.layout_input_revision;
      item.title := self.title_label;
      item.content := self.content;
      item.factory := self.text_layout_factory;
      item.policy := self.size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      boundary.capture_theme_locked(theme, item.theme_revision);
      boundary.capture_scales_locked(item.scales);
      metrics := theme.metrics;
      horizontal_padding := Guiyom.Widget.to_physical_extent
        (metrics.control_padding_horizontal, item.scales.display_scale);
      indicator := Guiyom.Widget.to_physical_extent
        (metrics.indicator_extent, item.scales.display_scale);
      gap := Guiyom.Widget.to_physical_extent
        (metrics.control_spacing, item.scales.display_scale);
      header_padding := Guiyom.Widget.to_physical_extent
        (metrics.expander_header_padding_vertical, item.scales.display_scale);
      item.vertical_padding := Guiyom.Widget.to_physical_extent
        (metrics.control_padding_vertical, item.scales.display_scale);
      item.indicator_extent := indicator;
      item.title_origin := Guiyom.Widget.saturating_add
        (horizontal_padding, Guiyom.Widget.saturating_add(indicator, gap));
      item.title_inset := Guiyom.Widget.saturating_add
        (item.title_origin, horizontal_padding);
      item.content_inset := Guiyom.Widget.saturating_add
        (indicator, horizontal_padding);
      item.header_padding_total := Guiyom.Widget.saturating_multiply
        (header_padding, 2);
      item.base_header_height := Guiyom.Widget.to_physical_extent
        (metrics.expander_header_minimum_height, item.scales.display_scale);
      if item.visible then
        item.title_candidate := Labels.create;
        Labels.capture_locked
          (item.title_candidate.all, item.title,
           Guiyom.Widget.Widget_Access(self), boundary, allocation,
           Guiyom.Widget.loose_constraints
             (constraints, horizontal_inset => item.title_inset));
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_locked;

  function content_participates (item : Candidate) return Boolean is
  begin
    if not item.captured or else item.settlement_started then
      raise Program_Error with "Guiyom.Expander.Prepared: participation unavailable";
    end if;
    return item.visible and item.expanded;
  end content_participates;

  procedure prepare_title (item : in out Candidate) is
  begin
    if not item.captured or else item.title_attempted or else
      item.publication_attempted or else item.settlement_started or else
      (item.visible and then item.title_candidate = null)
    then
      raise Program_Error with "Guiyom.Expander.Prepared: invalid title stage";
    end if;
    item.title_attempted := True;
    if not item.visible then
      item.title_prepared := True;
      return;
    end if;
    Labels.prepare(item.title_candidate.all);
    item.title_result := Labels.prepared_measurement(item.title_candidate.all);
    item.header_height := Guiyom.Extent'Max
      (item.base_header_height,
       Guiyom.Widget.saturating_add
         (Guiyom.Extent'Max
            (item.indicator_extent, item.title_result.preferred.height),
          item.header_padding_total));
    item.title_prepared := True;
  end prepare_title;

  function content_constraints (item : Candidate)
    return Guiyom.Measure_Constraints
  is
  begin
    if not item.title_prepared or else item.content_attempted or else
      item.publication_attempted or else item.settlement_started or else
      not content_participates(item)
    then
      raise Program_Error with "Guiyom.Expander.Prepared: no content constraints";
    end if;
    return Guiyom.Widget.loose_constraints
      (item.constraints,
       horizontal_inset => item.content_inset,
       vertical_inset => Guiyom.Widget.saturating_add
         (item.header_height, item.vertical_padding));
  end content_constraints;

  procedure supply_content_measure
    (item : in out Candidate; measured : Guiyom.Measure_Result)
  is
    minimum_header_height : constant Guiyom.Extent :=
      Guiyom.Extent'Max
        (item.base_header_height,
         Guiyom.Widget.saturating_add
           (Guiyom.Extent'Max
              (item.indicator_extent, item.title_result.minimum.height),
            item.header_padding_total));
    raw : Guiyom.Measure_Result;
  begin
    if not item.title_prepared or else item.content_attempted or else
      item.publication_attempted or else item.settlement_started or else
      item.content = null or else
      measured.minimum.width > measured.preferred.width or else
      measured.minimum.height > measured.preferred.height
    then
      raise Program_Error with "Guiyom.Expander.Prepared: invalid content handoff";
    end if;
    if not content_participates(item) and then
      measured /= (Guiyom.Measure_Result'(minimum => (0, 0), preferred => (0, 0)))
    then
      raise Program_Error with "Guiyom.Expander.Prepared: inactive content handoff";
    end if;
    item.content_attempted := True;
    if not item.visible then
      item.prepared := True;
      return;
    end if;
    if not item.expanded then
      raw :=
        (minimum =>
           (Guiyom.Widget.saturating_add
              (item.title_inset, item.title_result.minimum.width),
            minimum_header_height),
         preferred =>
           (Guiyom.Widget.saturating_add
              (item.title_inset, item.title_result.preferred.width),
            item.header_height));
      item.measurement := Guiyom.Widget.compose_measure_result
        (raw, item.policy, item.constraints);
      item.prepared := True;
      return;
    end if;
    raw.minimum :=
      (width => Guiyom.Extent'Max
         (Guiyom.Widget.saturating_add
            (item.title_inset, item.title_result.minimum.width),
          Guiyom.Widget.saturating_add
            (item.content_inset, measured.minimum.width)),
       height => Guiyom.Widget.saturating_add
         (minimum_header_height,
          Guiyom.Widget.saturating_add
            (measured.minimum.height, item.vertical_padding)));
    raw.preferred :=
      (width => Guiyom.Extent'Max
         (Guiyom.Widget.saturating_add
            (item.title_inset, item.title_result.preferred.width),
          Guiyom.Widget.saturating_add
            (item.content_inset, measured.preferred.width)),
       height => Guiyom.Widget.saturating_add
         (item.header_height,
          Guiyom.Widget.saturating_add
            (measured.preferred.height, item.vertical_padding)));
    item.measurement := Guiyom.Widget.compose_measure_result
      (raw, item.policy, item.constraints);
    item.content_rect.height := Guiyom.Coord(measured.preferred.height);
    item.prepared := True;
  end supply_content_measure;

  function prepared_measurement (item : Candidate)
    return Guiyom.Measure_Result is
  begin
    if not item.prepared or else item.settlement_started then
      raise Program_Error with "Guiyom.Expander.Prepared: measure not ready";
    end if;
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
    title_size : constant Guiyom.Size := item.title_result.preferred;
    title_y : constant Guiyom.Extent :=
      (if item.header_height > title_size.height
       then (item.header_height - title_size.height) / 2 else 0);
    width : Guiyom.Extent;
  begin
    if not item.prepared or else item.allocation_attempted or else
      item.publication_attempted or else item.settlement_started or else
      allocation.width < 0 or else allocation.height < 0
    then
      raise Program_Error with "Guiyom.Expander.Prepared: invalid allocation";
    end if;
    if item.measurement_only then
      raise Program_Error with "Guiyom.Expander.Prepared: intrinsic allocation";
    end if;
    item.allocation_attempted := True;
    if not item.visible then
      item.allocation := allocation;
      item.allocation_ready := True;
      return;
    end if;
    width := Guiyom.Widget.to_extent(allocation.width);
    Labels.set_allocation
      (item.title_candidate.all,
       (x => Guiyom.Coord(item.title_origin), y => Guiyom.Coord(title_y),
        width => title_size.width, height => title_size.height));
    item.content_rect.x := Guiyom.Coord(item.content_inset);
    item.content_rect.y := Guiyom.Coord(item.header_height);
    item.content_rect.width := Guiyom.Coord
      (width - Guiyom.Extent'Min(width, item.content_inset));
    item.allocation := allocation;
    item.allocation_ready := True;
  end set_allocation;

  function content_allocation (item : Candidate) return Guiyom.Rect is
  begin
    if not item.prepared or else not item.allocation_ready or else
      item.measurement_only or else not content_participates(item) or else
      item.publication_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Expander.Prepared: content rect unavailable";
    end if;
    return item.content_rect;
  end content_allocation;

  function is_current_locked (item : Candidate) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    theme_revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean;
  begin
    if not item.captured or else item.publication_attempted or else
      (item.title_attempted and not item.title_prepared) or else
      (item.content_attempted and not item.prepared) or else
      (item.allocation_attempted and not item.allocation_ready) or else
      item.settlement_started or else
      item.widget = null or else item.boundary = null then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.widget.title_label = item.title and then
        item.widget.content = item.content and then
        children_supported_locked(item.widget, item.boundary) and then
        item.widget.expanded = item.expanded and then
        item.visible = (item.measurement_only or else
          (item.ancestor_visible and item.widget.is_visible)) and then
        item.widget.parent = item.parent and then
        item.widget.layout_input_revision = item.revision and then
        item.widget.text_layout_factory = item.factory and then
        item.factory = item.boundary.text_layout_factory and then
        item.widget.size_policy = item.policy and then
        item.widget.title_label = item.title and then
        item.widget.content = item.content and then
        Guiyom.Widget.Object(item.title.all).layout_input_revision = item.title_revision and then
        item.content.layout_input_revision = item.content_revision and then
        Guiyom.Widget.Object(item.title.all).parent = Guiyom.Widget.Widget_Access(item.widget) and then
        item.content.parent = Guiyom.Widget.Widget_Access(item.widget) and then
        Guiyom.Widget.Object(item.title.all).text_layout_factory = item.factory and then
        item.content.text_layout_factory = item.factory and then
        (if item.visible then item.title_candidate /= null and then
           Labels.is_current_locked(item.title_candidate.all)
         else item.title_candidate = null);
      if current then
        item.boundary.capture_theme_locked(theme, theme_revision);
        item.boundary.capture_scales_locked(scales);
        current := theme_revision = item.theme_revision and then
          scales = item.scales;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    if not item.prepared or else
      (item.visible and not item.measurement_only and not item.allocation_ready)
      or else item.publication_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Expander.Prepared: invalid publication";
    end if;
    item.publication_attempted := True;
    item.widget.prepared_cache_valid := False;
    item.widget.prepared_measurement_only_valid := False;
    if item.visible then
      if item.measurement_only then
        Labels.publish_measurement_locked(item.title_candidate.all);
      else
        Labels.publish_locked(item.title_candidate.all);
        item.widget.header_h := Guiyom.Coord(item.header_height);
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
      item.widget.measure_result := item.measurement;
    end if;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_revision := item.revision;
    item.widget.prepared_title_revision := item.title_revision;
    item.widget.prepared_content_revision := item.content_revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_expanded := item.expanded;
    item.widget.prepared_participates := item.visible;
    item.widget.prepared_cache_valid := not item.measurement_only;
    item.widget.prepared_measurement_only_valid := item.measurement_only;
  end publish_locked;

  function cache_current_locked
    (self : not null Expander_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False)
    return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := (if measurement_only then self.prepared_measurement_only_valid
                  else self.prepared_cache_valid) and then
        children_supported_locked(self, boundary) and then
        self.prepared_expanded = self.expanded and then
        self.prepared_participates = (measurement_only or else
          (ancestor_visible and self.is_visible)) and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.text_layout_factory = boundary.text_layout_factory and then
        self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision = self.prepared_revision and then
        Guiyom.Widget.Object(self.title_label.all).layout_input_revision =
          self.prepared_title_revision and then
        self.content.layout_input_revision =
          self.prepared_content_revision and then
        Guiyom.Widget.Object(self.title_label.all).parent = Guiyom.Widget.Widget_Access(self) and then
        self.content.parent = Guiyom.Widget.Widget_Access(self) and then
        (not self.prepared_participates or else
         (if measurement_only then
            Labels.measurement_cache_current_locked(self.title_label)
          else Labels.cache_current_locked(self.title_label)));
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
  end cache_current_locked;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then item.title_candidate = null and then
      not item.release_failed;
  end is_settled;

  procedure settle (item : in out Candidate) is
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Expander.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    if item.title_candidate /= null then
      Labels.settle(item.title_candidate.all);
      if not Labels.is_settled(item.title_candidate.all) then
        raise Program_Error with "Guiyom.Expander.Prepared: title quarantined";
      end if;
      Labels.dispose(item.title_candidate);
    end if;
    if item.title_candidate = null and then not item.release_attempted
    then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.widget));
        item.widget := null;
        item.release_failed := False;
      end if;
    end if;
    if not is_settled(item) then
      raise Program_Error with "Guiyom.Expander.Prepared: cleanup quarantined";
    end if;
    item.title := null;
    item.content := null;
    item.factory := null;
  end settle;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Expander.Prepared: still owned";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Expander.Prepared;
