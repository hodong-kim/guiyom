-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Protocol.Widget_Lifecycle;

package body Guiyom.Widget.Tab_View.Prepared is
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Clair.Status.Code;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;
  use type Interfaces.Unsigned_64;

  -- Title ownership stays locally bounded when the enclosing tree grows.
  MAX_TAB_HEADERS : constant := 256;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked (self : not null Tab_View_Access)
    return Boolean is
  begin
    if self.all'Tag /= Object'Tag or else
      self.pages.length /= self.children.length or else
      self.pages.length > Ada.Containers.Count_Type
        (MAX_TAB_HEADERS) or else
      self.pending_page_valid or else self.pending_detach_page /= null
    then
      return False;
    end if;
    if self.pages.is_empty then
      return self.selected_index = 0;
    end if;
    if self.selected_index not in 1 .. Natural(self.pages.length) then
      return False;
    end if;
    for i in self.pages.first_index .. self.pages.last_index loop
      if self.pages(i).widget = null or else
        self.pages(i).widget /= self.children(i) or else
        self.pages(i).widget.is_visible /= (i = self.selected_index) or else
        Ada.Strings.Unbounded.length(self.pages(i).title) = 0 or else
        self.pages(i).header_cleanup_failed or else
        (if self.pages(i).header_layout = null then
           self.pages(i).layout_factory /= null
         else self.pages(i).layout_factory = null or else
           self.pages(i).layout_factory /= self.text_layout_factory)
      then
        return False;
      end if;
    end loop;
    return True;
  end topology_supported_locked;

  function pages_current_locked
    (self : not null Tab_View_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired, current : Boolean;
  begin
    if not topology_supported_locked(self) then return False; end if;
    for i in 1 .. Natural(self.pages.length) loop
      declare
        page : constant Guiyom.Widget.Widget_Access := self.pages(i).widget;
      begin
        Guiyom.Widget.try_acquire_on_boundary(page.all, boundary, token, acquired);
        if not acquired then return False; end if;
        begin
          current := page.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
            and then not page.reclaim_requested and then
            page.parent = Guiyom.Widget.Widget_Access(self) and then
            page.text_layout_factory = self.text_layout_factory and then
            page.layout_input_revision /= Interfaces.Unsigned_64'Last and then
            page.is_visible = (i = self.selected_index);
        exception
          when others => Guiyom.Widget.release(token); raise;
        end;
        Guiyom.Widget.release(token);
        if not current then return False; end if;
      end;
    end loop;
    return True;
  end pages_current_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Tab_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    theme : Guiyom.Theme.Definition;
  begin
    if item.capture_attempted or else item.hold.widget /= null or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: nonempty candidate";
    end if;
    item.capture_attempted := True;
    Guiyom.validate(constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Tab_View.Prepared: negative allocation";
    end if;
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Tab_View.Prepared: boundary changed";
    end if;
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested or else self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        self.text_layout_factory /= boundary.text_layout_factory or else
        not pages_current_locked(self, boundary)
      then
        raise Program_Error with "Guiyom.Tab_View.Prepared: unsupported capture";
      end if;
      -- Publish physical lifetime ownership before array or title allocation.
      Guiyom.Widget.acquire_live_hold_locked
        (Guiyom.Widget.Widget_Access(self), token, item.hold);
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.factory := self.text_layout_factory;
      item.policy := self.size_policy;
      item.count := Natural(self.pages.length);
      item.selected := self.selected_index;
      item.original_offset := self.header_offset;
      item.ancestor_visible := ancestor_visible;
      item.measurement_only := measurement_only;
      item.visible := self.is_visible and then (ancestor_visible or measurement_only);
      item.allocation_ready := measurement_only or else not item.visible;
      item.allocation := allocation;
      boundary.capture_theme_locked(theme, item.theme_revision);
      boundary.capture_scales_locked(item.scales);
      item.font := Guiyom.Fonts.scale_description
        (theme.typography.default_font, item.scales.text_scale_factor);
      item.color := theme.palette.control_fg(Guiyom.Theme.Normal);
      item.pad_x := Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_horizontal, item.scales.display_scale);
      item.pad_y := Guiyom.Widget.to_physical_extent
        (theme.metrics.control_padding_vertical, item.scales.display_scale);
      item.minimum := Guiyom.Widget.to_physical_extent(32, item.scales.display_scale);
      if item.count > 0 then
        item.headers := new Header_Array(1 .. item.count);
        for i in 1 .. item.count loop
          item.headers(i).page := self.pages(i).widget;
          item.headers(i).old_layout := self.pages(i).header_layout;
          item.headers(i).old_factory := self.pages(i).layout_factory;
          item.headers(i).title := self.pages(i).title;
        end loop;
        item.page := self.pages(item.selected).widget;
      end if;
      item.captured := True;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_locked;

  function page_participates (item : Candidate) return Boolean is
  begin
    return item.captured and then item.visible and then item.page /= null;
  end page_participates;

  function selected_page (item : Candidate) return Guiyom.Widget.Widget_Access is
  begin
    if not item.captured or else item.settlement_started then
      raise Program_Error with "Guiyom.Tab_View.Prepared: uncaptured page";
    end if;
    return item.page;
  end selected_page;

  procedure prepare_headers (item : in out Candidate)
  is
    status : Clair.Status.Code;
    size : Guiyom.Size;
  begin
    if not item.captured or else item.headers_attempted or else
      item.settlement_started or else item.publication_attempted
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: invalid header preparation";
    end if;
    item.headers_attempted := True;
    item.prepared := False;
    if item.visible then
      for i in 1 .. item.count loop
        declare
          slot : Header_Slot renames item.headers(i);
        begin
          if item.factory = null then
            size := (width => item.minimum, height => item.minimum);
          else
            slot.factory := item.factory;
            -- The durable slot owns every possible output before dispatch.
            status := item.factory.create_layout(slot.layout);
            if status /= Clair.Status.OK or else slot.layout = null then
              if status = Clair.Status.OUT_OF_MEMORY and then slot.layout = null then
                raise Storage_Error with "Guiyom.Tab_View.Prepared: title allocation";
              end if;
              raise Program_Error with "Guiyom.Tab_View.Prepared: title creation";
            end if;
            slot.layout.set_text(Ada.Strings.Unbounded.to_string(slot.title));
            slot.layout.set_font_description(item.font);
            slot.layout.set_max_width(-1);
            slot.layout.set_wrap_mode(Guiyom.Text_Layout.None);
            slot.layout.set_text_color(item.color);
            size := header_size
              (slot.layout.get_extents, item.pad_x, item.pad_y, item.minimum);
          end if;
          slot.width := size.width;
          slot.height := size.height;
          item.header_height := Guiyom.Extent'max(item.header_height, size.height);
          item.header_width := Guiyom.Widget.saturating_add(item.header_width, size.width);
        end;
      end loop;
    end if;
    item.headers_prepared := True;
  end prepare_headers;

  function page_constraints
    (item : Candidate; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints is
  begin
    if not item.headers_prepared or else item.settlement_started or else
      item.publication_attempted
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: headers unavailable";
    end if;
    Guiyom.validate(constraints);
    return selected_page_constraints(constraints, item.header_height);
  end page_constraints;

  procedure supply_page_measure
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints;
     measured : Guiyom.Measure_Result)
  is
    raw : Guiyom.Measure_Result := (minimum => (0, 0), preferred => (0, 0));
  begin
    if not item.headers_prepared or else item.settlement_started or else
      item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: invalid scalar stage";
    end if;
    item.prepared := False;
    Guiyom.validate(constraints);
    Guiyom.validate(measured);
    if page_participates(item) then
      raw := compose_measurement
        (item.headers(item.selected).width, item.header_height, measured);
    elsif measured /= raw then
      raise Program_Error with "Guiyom.Tab_View.Prepared: unexpected page measurement";
    end if;
    item.measurement :=
      (if item.visible then Guiyom.Widget.compose_measure_result
         (raw, item.policy, constraints) else raw);
    item.prepared := True;
  end supply_page_measure;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    if not item.prepared or else item.settlement_started then
      raise Program_Error with "Guiyom.Tab_View.Prepared: measurement unavailable";
    end if;
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
  begin
    if item.measurement_only or else not item.prepared or else
      item.allocation_attempted or else item.publication_attempted or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: invalid allocation";
    end if;
    item.allocation_attempted := True;
    item.allocation_ready := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Tab_View.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    item.page_rect := selected_page_allocation(allocation, item.header_height);
    item.allocation_ready := True;
  end set_allocation;

  function page_allocation (item : Candidate) return Guiyom.Rect is
  begin
    if item.measurement_only or else not item.allocation_ready or else
      not item.allocation_attempted or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Tab_View.Prepared: page allocation unavailable";
    end if;
    return item.page_rect;
  end page_allocation;

  function guarded_publication_ready (item : Candidate) return Boolean is
  begin
    return item.captured and then item.headers_prepared and then item.prepared
      and then item.widget /= null and then item.hold.widget /= null
      and then not item.publication_attempted and then not item.settlement_started
      and then (item.measurement_only or else not item.visible or else item.allocation_ready);
  end guarded_publication_ready;

  function is_current_locked (item : Candidate) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    current : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    if not guarded_publication_ready(item) or else item.parent = null or else
      item.boundary = null
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary(item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.widget.reclaim_requested and then item.widget.parent = item.parent
        and then item.widget.layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        item.widget.text_layout_factory = item.factory and then
        item.factory = item.boundary.text_layout_factory and then
        item.widget.size_policy = item.policy and then
        item.widget.selected_index = item.selected and then
        item.widget.pages.length = Ada.Containers.Count_Type(item.count) and then
        item.widget.header_offset = item.original_offset and then
        item.visible = (item.widget.is_visible and then
          (item.ancestor_visible or item.measurement_only)) and then
        pages_current_locked(item.widget, item.boundary);
      if current then
        for i in 1 .. item.count loop
          if item.widget.pages(i).widget /= item.headers(i).page or else
            item.widget.pages(i).header_layout /= item.headers(i).old_layout or else
            item.widget.pages(i).layout_factory /= item.headers(i).old_factory
          then current := False; exit; end if;
        end loop;
      end if;
      if current then
        item.boundary.capture_theme_locked(theme, revision);
        item.boundary.capture_scales_locked(scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate)
  is
    old_layout : Guiyom.Text_Layout.Layout_Access;
    old_factory : Guiyom.Text_Layout_Factory.Factory_Access;
  begin
    if not guarded_publication_ready(item) then
      raise Program_Error with "Guiyom.Tab_View.Prepared: invalid publication";
    end if;
    item.publication_attempted := True;
    item.widget.prepared_mode := Invalid_Cache;
    if item.visible then
      if not item.measurement_only then
        for i in 1 .. item.count loop
          -- Fieldwise exchanges only: never copy the Page_Entry title string.
          old_layout := item.widget.pages(i).header_layout;
          old_factory := item.widget.pages(i).layout_factory;
          item.widget.pages(i).header_layout := item.headers(i).layout;
          item.widget.pages(i).layout_factory :=
            (if item.headers(i).layout = null then null else item.headers(i).factory);
          item.headers(i).layout := old_layout;
          item.headers(i).factory := old_factory;
          item.widget.pages(i).header_width := item.headers(i).width;
          item.widget.pages(i).header_height := item.headers(i).height;
        end loop;
        item.widget.header_height := item.header_height;
        item.widget.header_content_width := item.header_width;
        item.widget.header_viewport_width := Guiyom.Widget.to_extent(item.allocation.width);
        ensure_selected_visible_locked(Object(item.widget.all));
        Guiyom.Widget.commit_geometry(Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
      item.widget.measure_result := item.measurement;
    end if;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_participates := item.visible;
    item.widget.prepared_mode :=
      (if item.measurement_only then Intrinsic_Cache else Ordinary_Cache);
  end publish_locked;

  function cache_current_locked
    (self : not null Tab_View_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    current : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then self.prepared_boundary = boundary
        and then token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_revision and then
        self.text_layout_factory = boundary.text_layout_factory and then
        self.prepared_mode = (if measurement_only then Intrinsic_Cache else Ordinary_Cache)
        and then self.prepared_participates =
          (self.is_visible and then (ancestor_visible or measurement_only)) and then
        pages_current_locked(self, boundary);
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

  procedure settle (item : in out Candidate)
  is
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    status : Clair.Status.Code;
    procedure free_headers is new Ada.Unchecked_Deallocation
      (Header_Array, Header_Array_Access);
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.save_occurrence(first_failure, error);
        failed := True;
      end if;
    end remember;
    headers_certain : Boolean := True;
  begin
    item.settlement_started := True;
    -- Array finalization/deallocation may have consumed storage before raising.
    -- Its pointer is not evidence of lifetime after that uncertain outcome.
    if item.headers_release_failed then
      raise Program_Error with "Guiyom.Tab_View.Prepared: header storage quarantined";
    end if;
    if item.headers /= null then
      for i in item.headers'Range loop
        declare
          slot : Header_Slot renames item.headers(i);
        begin
          if not slot.release_attempted then
            slot.release_attempted := True;
            slot.release_failed := True;
            begin
              if slot.layout /= null then
                if slot.factory = null then
                  raise Program_Error with "Guiyom.Tab_View.Prepared: ownerless title";
                end if;
                status := slot.factory.destroy_layout(slot.layout);
                if status /= Clair.Status.OK or else slot.layout /= null then
                  raise Program_Error with "Guiyom.Tab_View.Prepared: title destruction";
                end if;
              end if;
              slot.release_failed := False;
            exception
              when error : others => remember(error);
            end;
          end if;
          headers_certain := headers_certain and then not slot.release_failed;
        end;
      end loop;
    end if;
    if headers_certain and then not item.headers_release_attempted then
      item.headers_release_attempted := True;
      item.headers_release_failed := True;
      begin
        free_headers(item.headers);
        item.headers_release_failed := False;
      exception
        when error : others => remember(error);
      end;
    end if;
    if headers_certain and then not item.headers_release_failed and then
      not item.hold_release_attempted
    then
      item.hold_release_attempted := True;
      item.hold_release_failed := True;
      -- No private Widget read follows this possibly consuming release.
      item.widget := null;
      item.page := null;
      begin
        Guiyom.Widget.release_live_hold(item.hold);
        item.hold_release_failed := False;
      exception
        when error : others => remember(error);
      end;
    end if;
    if failed then
      Ada.Exceptions.reraise_occurrence(first_failure);
    elsif not is_settled(item) then
      raise Program_Error with "Guiyom.Tab_View.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.headers = null and then item.hold.widget = null and then
      item.widget = null and then not item.headers_release_failed and then
      not item.hold_release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation(Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Tab_View.Prepared: candidate still owns";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Tab_View.Prepared;
