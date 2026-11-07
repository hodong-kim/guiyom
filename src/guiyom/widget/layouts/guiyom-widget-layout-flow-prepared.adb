-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Ada.Unchecked_Deallocation;
with Guiyom.Widget.Layout.Column;
with Guiyom.Widget.Layout.Box.Prepared;
with Guiyom.Widget.Layout.Flow.Planning;

package body Guiyom.Widget.Layout.Flow.Prepared is
  package Boxes renames Guiyom.Widget.Layout.Box.Prepared;
  use type Ada.Containers.Count_Type;
  use type Ada.Tags.Tag;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Theme.Revision;

  -- Preserve the local arity contract independently of root census storage.
  MAX_FLOW_CHILDREN : constant := 256;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function topology_supported_locked
    (self : not null Flow_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean
  is
  begin
    -- Complete current tree authority precedes every borrowed child read.
    if self.all'Tag /= Object'Tag or else self.children.Length >
      Ada.Containers.Count_Type(MAX_FLOW_CHILDREN)
    then return False; end if;
    for child of self.children loop
      if child = null or else
        child.all'Tag /= Guiyom.Widget.Layout.Column.Object'Tag or else
        child.parent /= Guiyom.Widget.Widget_Access(self) or else
        not Boxes.shallow_content_topology_supported_locked
          (Guiyom.Widget.Layout.Box.Box_Access(child), boundary)
      then return False; end if;
    end loop;
    return True;
  end topology_supported_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Flow_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     constraints : Guiyom.Measure_Constraints;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired, effectively_visible : Boolean;
    theme : Guiyom.Theme.Definition;
  begin
    if item.widget /= null or else item.captured or else item.settlement_started then
      raise Program_Error with "Guiyom.Flow.Prepared: nonempty candidate";
    end if;
    Guiyom.validate(constraints);
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Flow.Prepared: boundary changed";
    end if;
    begin
      if self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        not topology_supported_locked(self, boundary) or else
        (measurement_only and then
         (not Guiyom.Widget.prepared_visibility_locked
            (self.all, boundary, token.generation,
             Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          or else effectively_visible)) or else
        not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access(self))
      then raise Program_Error with "Guiyom.Flow.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent; item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.spacing := self.spacing; item.padding := self.padding;
      item.policy := self.size_policy; item.constraints := constraints;
      item.measurement_only := measurement_only;
      item.ancestor_visible := ancestor_visible;
      item.visible := measurement_only or else (ancestor_visible and then self.is_visible);
      boundary.capture_theme_locked(theme, item.theme_revision);
      boundary.capture_scales_locked(item.scales);
      item.children.Reserve_Capacity(self.children.Length);
      item.children.Set_Length(self.children.Length);
      item.count := Natural(item.children.Length);
      for i in 1 .. item.count loop
        declare
          reference : constant Child_Vectors.Reference_Type := item.children.Reference(i);
          slot : Child_Slot renames reference.Element.all;
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
          child_token : Guiyom.Widget.Boundary_Lease;
          child_acquired, release_pending : Boolean := False;
        begin
          Guiyom.Widget.try_acquire_on_boundary
            (child.all, boundary, child_token, child_acquired);
          if not child_acquired then
            raise Program_Error with "Guiyom.Flow.Prepared: child boundary changed";
          end if;
          release_pending := True;
          begin
            slot.widget := child;
            slot.revision := child.layout_input_revision;
            slot.visible := child.is_visible;
            if item.visible and slot.visible then
              slot.box_candidate := Boxes.create;
              Boxes.capture_locked
                (slot.box_candidate.all,
                 Guiyom.Widget.Layout.Box.Box_Access(child),
                 Guiyom.Widget.Widget_Access(self), boundary,
                 Guiyom.Widget.Layout.Box.Vertical, (others => 0),
                 Guiyom.Widget.loose_constraints
                   (constraints, inset_total(item.padding.left, item.padding.right),
                    inset_total(item.padding.top, item.padding.bottom)),
                 ancestor_visible => True, allow_nested_box => False,
                 allow_frame_box => False,
                 measure_hidden_stack_page => measurement_only);
              item.active_count := item.active_count + 1;
            else
              if not Guiyom.Widget.retain_live(child) then
                raise Program_Error with "Guiyom.Flow.Prepared: inactive child retired";
              end if;
              slot.held := True;
            end if;
          exception
            when others =>
              release_pending := False;
              Guiyom.Widget.release(child_token);
              raise;
          end;
          release_pending := False;
          Guiyom.Widget.release(child_token);
        exception
          when others =>
            if release_pending then Guiyom.Widget.release(child_token); end if;
            raise;
        end;
      end loop;
      item.captured := True;
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end capture_locked;

  procedure require_prepared (item : Candidate) is
  begin
    if not item.prepared or else item.publication_attempted or else
      item.settlement_started
    then raise Program_Error with "Guiyom.Flow.Prepared: not prepared"; end if;
  end require_prepared;

  procedure prepare (item : in out Candidate) is
    minimum_pack, preferred_pack : Planning.Pack_State;
    horizontal_padding : constant Guiyom.Extent :=
      inset_total(item.padding.left, item.padding.right);
    vertical_padding : constant Guiyom.Extent :=
      inset_total(item.padding.top, item.padding.bottom);
    child_constraints : constant Guiyom.Measure_Constraints :=
      Guiyom.Widget.loose_constraints
        (item.constraints, horizontal_padding, vertical_padding);
    intrinsic : Guiyom.Measure_Result;
  begin
    if not item.captured or else item.attempted or else item.settlement_started then
      raise Program_Error with "Guiyom.Flow.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    for i in 1 .. item.count loop
      declare
        reference : constant Child_Vectors.Reference_Type := item.children.Reference(i);
        slot : Child_Slot renames reference.Element.all;
      begin
        if slot.box_candidate /= null then
          Boxes.prepare(slot.box_candidate.all);
          slot.measurement := Boxes.prepared_measurement(slot.box_candidate.all);
          Planning.add_to_pack(minimum_pack, slot.measurement.minimum,
            item.spacing, child_constraints.horizontal.maximum);
          Planning.add_to_pack(preferred_pack, slot.measurement.preferred,
            item.spacing, child_constraints.horizontal.maximum);
        end if;
      end;
    end loop;
    Planning.finish_row(minimum_pack, item.spacing);
    Planning.finish_row(preferred_pack, item.spacing);
    if item.visible then
      intrinsic.minimum :=
        (Guiyom.Widget.saturating_add(minimum_pack.max_width, horizontal_padding),
         Guiyom.Widget.saturating_add(minimum_pack.total_height, vertical_padding));
      intrinsic.preferred :=
        (Guiyom.Extent'Max(intrinsic.minimum.width,
           Guiyom.Widget.saturating_add(preferred_pack.max_width, horizontal_padding)),
         Guiyom.Extent'Max(intrinsic.minimum.height,
           Guiyom.Widget.saturating_add(preferred_pack.total_height, vertical_padding)));
      item.measurement := Guiyom.Widget.compose_measure_result
        (intrinsic, item.policy, item.constraints);
    end if;
    item.prepared := True;
  end prepare;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared(item); return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
    state : Planning.Allocation_State;
  begin
    require_prepared(item);
    if item.measurement_only then
      raise Program_Error with "Guiyom.Flow.Prepared: intrinsic-only allocation";
    end if;
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Flow.Prepared: allocation already attempted";
    end if;
    item.allocation_attempted := True; item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Flow.Prepared: negative allocation";
    end if;
    item.allocation := allocation;
    declare
      horizontal_axis : constant Inner_Axis := resolve_inner_axis
        (Guiyom.Extent(allocation.width), item.padding.left, item.padding.right);
      vertical_axis : constant Inner_Axis := resolve_inner_axis
        (Guiyom.Extent(allocation.height), item.padding.top, item.padding.bottom);
    begin
      for i in 1 .. item.count loop
        declare
          reference : constant Child_Vectors.Reference_Type := item.children.Reference(i);
          slot : Child_Slot renames reference.Element.all;
          step : Planning.Allocation_Step;
        begin
          if slot.box_candidate /= null then
            Planning.next_rectangle(state, slot.measurement.preferred,
              horizontal_axis.offset, horizontal_axis.extent,
              vertical_axis.offset, vertical_axis.extent, item.spacing,
              step, slot.allocation);
            Planning.advance_allocation(state, step);
          end if;
        end;
      end loop;
    end;
    -- All Flow rectangles are known before any child allocation/publication.
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null then
        Boxes.set_allocation(item.children(i).box_candidate.all,
          item.children(i).allocation);
      end if;
    end loop;
    item.allocation_ready := True; item.prepared := True;
  end set_allocation;

  function publication_ready (item : Candidate) return Boolean is
  begin
    if not item.prepared or else item.widget = null or else
      item.publication_attempted or else item.settlement_started or else
      (if item.measurement_only then item.allocation_attempted
       else item.visible and then not item.allocation_ready)
    then return False; end if;
    for i in 1 .. item.count loop
      if item.visible and then item.children(i).visible then
        if item.children(i).box_candidate = null or else
          not Boxes.guarded_publication_ready(item.children(i).box_candidate.all)
        then return False; end if;
      elsif item.children(i).box_candidate /= null then
        return False;
      end if;
    end loop;
    return True;
  end publication_ready;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired, effectively_visible : Boolean;
    current : Boolean;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    if not publication_ready(item) then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := item.widget.parent = item.parent and then
        token.generation = item.generation and then
        item.widget.layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        item.widget.spacing = item.spacing and then item.widget.padding = item.padding
        and then item.visible = (item.measurement_only or else
          (item.ancestor_visible and then item.widget.is_visible)) and then
        topology_supported_locked(item.widget, item.boundary) and then
        item.widget.children.Length = Ada.Containers.Count_Type(item.count);
      if current and then item.measurement_only then
        current := Guiyom.Widget.prepared_visibility_locked
          (item.widget.all, item.boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          and then not effectively_visible;
      end if;
      if current then
        item.boundary.capture_theme_locked(theme, revision);
        item.boundary.capture_scales_locked(scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        for i in 1 .. item.count loop
          declare
            reference : constant Child_Vectors.Constant_Reference_Type :=
              item.children.Constant_Reference(i);
            slot : Child_Slot renames reference.Element.all;
            child : constant Guiyom.Widget.Widget_Access := item.widget.children(i);
          begin
            if child /= slot.widget or else child.parent /=
              Guiyom.Widget.Widget_Access(item.widget) or else
              child.layout_input_revision /= slot.revision or else
              slot.revision = Interfaces.Unsigned_64'Last or else
              child.is_visible /= slot.visible or else
              (slot.box_candidate /= null and then
               not Boxes.is_current_locked(slot.box_candidate.all))
            then current := False; exit; end if;
          end;
        end loop;
      end if;
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end is_current_locked;

  function cache_current_locked
    (self : not null Flow_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     ancestor_visible : Boolean := True;
     measurement_only : Boolean := False) return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired, effectively_visible : Boolean;
    current, participating : Boolean;
    active_count : Natural := 0;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      participating := measurement_only or else (ancestor_visible and then self.is_visible);
      current := self.prepared_cache_valid and then
        self.prepared_measurement_only = measurement_only and then
        self.prepared_visible = participating and then
        self.parent = expected_parent and then self.prepared_boundary = boundary
        and then token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        self.children.Length = Ada.Containers.Count_Type(self.prepared_child_count)
        and then topology_supported_locked(self, boundary);
      if current and then measurement_only then
        current := Guiyom.Widget.prepared_visibility_locked
          (self.all, boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          and then not effectively_visible;
      end if;
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for child of self.children loop
          if participating and then child.is_visible then
            active_count := active_count + 1;
            if (if measurement_only then
                not Boxes.stack_measurement_cache_current_locked
                  (Guiyom.Widget.Layout.Box.Box_Access(child),
                   Guiyom.Widget.Widget_Access(self), boundary, root_hidden => False)
                else not Boxes.cache_current_locked
                  (Guiyom.Widget.Layout.Box.Box_Access(child),
                   Guiyom.Widget.Widget_Access(self), boundary,
                   ancestor_visible => True, allow_nested_box => False,
                   allow_frame_box => False))
            then current := False; exit; end if;
          end if;
        end loop;
        current := current and then active_count = self.prepared_active_count;
      end if;
    exception when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return current;
  end cache_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    if not publication_ready(item) then
      raise Program_Error with "Guiyom.Flow.Prepared: invalid publication";
    end if;
    item.publication_attempted := True;
    item.widget.prepared_cache_valid := False;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null then
        if item.measurement_only then
          Boxes.publish_stack_measurement_locked(item.children(i).box_candidate.all);
        else
          Boxes.publish_locked(item.children(i).box_candidate.all);
        end if;
      end if;
    end loop;
    if item.visible then
      item.widget.measure_result := item.measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_visible := item.visible;
    item.widget.prepared_child_count := item.count;
    item.widget.prepared_active_count := item.active_count;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if not item.published or else item.settlement_started then
      raise Program_Error with "Guiyom.Flow.Prepared: invalid completion";
    end if;
    for i in 1 .. item.count loop
      if item.children(i).box_candidate /= null then
        Boxes.complete_publication(item.children(i).box_candidate.all);
      end if;
    end loop;
  end complete_publication;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then not item.release_failed and then
      (for all i in 1 .. item.count =>
        item.children(i).box_candidate = null and then
        not item.children(i).held and then not item.children(i).release_failed);
  end is_settled;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(first_error, failure); failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Flow.Prepared: cleanup cannot be retried";
    end if;
    item.settlement_started := True;
    for i in 1 .. item.count loop
      declare
        reference : constant Child_Vectors.Reference_Type := item.children.Reference(i);
        slot : Child_Slot renames reference.Element.all;
      begin
        if slot.box_candidate /= null then
          begin
            declare
              owned : Boxes.Candidate_Access := Boxes.Candidate_Access(slot.box_candidate);
            begin
              Boxes.settle(owned.all);
              if Boxes.is_settled(owned.all) then
                Boxes.dispose(owned); slot.box_candidate := null;
              end if;
            end;
          exception when failure : others => remember(failure);
          end;
        end if;
        if slot.held and then not slot.release_attempted then
          slot.release_attempted := True; slot.release_failed := True;
          begin
            Guiyom.Widget.release_live(slot.widget);
            slot.held := False; slot.release_failed := False; slot.widget := null;
          exception when failure : others => remember(failure);
          end;
        end if;
      end;
    end loop;
    if (for all i in 1 .. item.count =>
      item.children(i).box_candidate = null and then not item.children(i).held
      and then not item.children(i).release_failed) and then not item.release_attempted
    then
      item.release_attempted := True;
      if item.widget /= null then
        item.release_failed := True;
        begin
          Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(item.widget));
          item.widget := null; item.release_failed := False;
        exception when failure : others => remember(failure);
        end;
      end if;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence(first_error);
    elsif not is_settled(item) then
      raise Program_Error with "Guiyom.Flow.Prepared: cleanup quarantined";
    end if;
  end settle;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation(Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled(item.all) then
      raise Program_Error with "Guiyom.Flow.Prepared: candidate still owns";
    end if;
    free(item);
  end dispose;
end Guiyom.Widget.Layout.Flow.Prepared;
