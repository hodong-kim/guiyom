-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Tags;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Layout.Column;
with Ada.Unchecked_Deallocation;

package body Guiyom.Widget.Layout.Form.Prepared is
  package Labels renames Guiyom.Widget.Label.Prepared;
  package Hyperlinks renames Guiyom.Widget.Hyperlink.Prepared;
  package Image_Buttons renames Guiyom.Widget.Image_Button.Prepared;
  package Images renames Guiyom.Widget.Image.Prepared;
  package Scroll_Bars renames Guiyom.Widget.Scroll_Bar.Prepared;
  package Progress_Bars renames Guiyom.Widget.Progress_Bar.Prepared;
  package Switches renames Guiyom.Widget.Switch.Prepared;
  package Buttons renames Guiyom.Widget.Button.Prepared;
  package Frames renames Guiyom.Widget.Frame.Prepared;
  package Check_Boxes renames Guiyom.Widget.Check_Box.Prepared;
  package Radio_Buttons renames Guiyom.Widget.Radio_Button.Prepared;
  package Combos renames Guiyom.Widget.Combo_Box.Prepared;
  package Fields renames Guiyom.Widget.Text_Field.Prepared;
  use type Fields.Candidate_Access;
  use type Hyperlinks.Candidate_Access;
  use type Image_Buttons.Candidate_Access;
  use type Images.Candidate_Access;
  use type Scroll_Bars.Candidate_Access;
  use type Progress_Bars.Candidate_Access;
  use type Switches.Candidate_Access;
  use type Buttons.Candidate_Access;
  use type Frames.Candidate_Access;
  use type Check_Boxes.Candidate_Access;
  use type Radio_Buttons.Candidate_Access;
  use type Combos.Candidate_Access;
  package Boxes renames Guiyom.Widget.Layout.Box.Prepared;
  use type Boxes.Candidate_Access;
  use type Ada.Tags.Tag;
  use type Labels.Candidate_Access;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function member_topology_supported_locked (self : not null Form_Access)
  return Boolean is
    occupied : Natural := 0;
    matches : Natural;
  begin
    if Guiyom.Widget.Widget_Access(self).all'Tag /= Object'Tag or else
      Natural(self.rows.length) > 256 or else
      Natural(self.children.length) > 256 or else self.pending_child /= null
    then
      return False;
    end if;
    for row of self.rows loop
      for role in Cell_Role loop
        if row(role) /= null then
          occupied := occupied + 1;
          matches := 0;
          for child of self.children loop
            if child = row(role) then matches := matches + 1; end if;
          end loop;
          if matches /= 1 then return False; end if;
        end if;
      end loop;
    end loop;
    if occupied /= Natural(self.children.length) then return False; end if;
    for child of self.children loop
      matches := 0;
      for row of self.rows loop
        for role in Cell_Role loop
          if row(role) = child then matches := matches + 1; end if;
        end loop;
      end loop;
      if matches /= 1 then return False; end if;
    end loop;
    return True;
  end member_topology_supported_locked;

  function topology_supported_locked
    (self : not null Form_Access; measurement_only : Boolean := False)
     return Boolean is
  begin
    -- Full current-tree authority is an explicit caller premise for this
    -- topology-only API. Capture/current/cache establish child authority too.
    if not member_topology_supported_locked(self) then return False; end if;
    if measurement_only then
      for child of self.children loop
        if child.all'Tag = Guiyom.Widget.Combo_Box.Object'Tag then
          if not Combos.topology_supported_locked
            (Guiyom.Widget.Combo_Box.Combo_Box_Access(child))
          then return False; end if;
        elsif child.all'Tag = Guiyom.Widget.Label.Object'Tag or else
          child.all'Tag = Guiyom.Widget.Text_Field.Object'Tag
        then
          if not child.children.is_empty then return False; end if;
        else
          return False;
        end if;
      end loop;
    end if;
    return True;
  end topology_supported_locked;

  function child_authority_locked
    (child, parent, boundary : not null Guiyom.Widget.Widget_Access)
     return Boolean
  is
    token, label_token : Guiyom.Widget.Boundary_Lease;
    acquired, label_acquired : Boolean := False;
    current : Boolean := False;
  begin
    Guiyom.Widget.try_acquire_on_boundary(child.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := child.parent = parent and then
        child.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not child.reclaim_requested;
      if current and then child.all'Tag = Guiyom.Widget.Combo_Box.Object'Tag then
        -- Prove the generic owned child before Combo's private Label topology.
        current := Natural(child.children.length) = 1;
        if current then
          declare
            label : constant Guiyom.Widget.Widget_Access := child.children(1);
          begin
            Guiyom.Widget.try_acquire_on_boundary
              (label.all, boundary, label_token, label_acquired);
            current := label_acquired;
            if current then
              current := label.parent = child and then
                label.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
                and then not label.reclaim_requested;
            end if;
          end;
        end if;
      end if;
    exception
      when others =>
        if label_acquired then Guiyom.Widget.release(label_token); end if;
        Guiyom.Widget.release(token);
        raise;
    end;
    if label_acquired then Guiyom.Widget.release(label_token); end if;
    Guiyom.Widget.release(token);
    return current;
  end child_authority_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Form_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False)
  is
  begin
    capture_locked
      (item, self, boundary, boundary, allocation, constraints, measurement_only,
       complete_root_qualified);
  end capture_locked;

  procedure capture_locked
    (item : in out Candidate;
     self : not null Form_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     allocation : Guiyom.Rect;
     constraints : Guiyom.Measure_Constraints;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False)
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    effectively_visible : Boolean;
  begin
    if item.widget /= null or else item.captured or else item.settlement_started then
      raise Program_Error with "Guiyom.Form.Prepared: nonempty candidate";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Form.Prepared: boundary changed";
    end if;
    begin
      if not member_topology_supported_locked (self) or else
        self.parent /= expected_parent or else
        self.layout_input_revision = Interfaces.Unsigned_64'Last or else
        Natural(self.children.length) > MAX_PREPARED_CHILDREN or else
        (measurement_only and then
         (not Guiyom.Widget.prepared_visibility_locked
            (self.all, boundary, token.generation,
             Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible) or else
          effectively_visible)) or else
        not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self))
      then
        raise Program_Error with "Guiyom.Form.Prepared: unsupported capture";
      end if;
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := boundary;
      item.generation := token.generation;
      item.revision := self.layout_input_revision;
      item.local_visible := self.is_visible;
      item.measurement_only := measurement_only;
      item.complete_root_qualified := complete_root_qualified;
      item.visible := measurement_only or else self.is_visible;
      item.policy := self.size_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      item.spacing := self.spacing;
      item.padding := self.padding;
      boundary.capture_theme_locked (theme, item.theme_revision);
      boundary.capture_scales_locked (item.scales);
      -- The Form hold is durable and no child is retained yet. Default-null
      -- storage may fail independently; counts remain zero until both buffers
      -- are initialized. Sparse empty rows retain their original indices.
      item.children.Reserve_Capacity(self.children.length);
      item.children.Set_Length(self.children.length);
      item.rows.Reserve_Capacity(self.rows.length);
      item.rows.Set_Length(self.rows.length);
      item.count := Natural(item.children.Length);
      item.row_count := Natural(item.rows.Length);
      for i in 1 .. item.count loop
        declare
          child : constant Guiyom.Widget.Widget_Access := self.children(i);
          slot_reference : constant Child_Slot_Vectors.Reference_Type :=
            item.children.Reference(i);
          slot : Child_Slot renames slot_reference.Element.all;
        begin
          if not child_authority_locked
            (child, Guiyom.Widget.Widget_Access(self), boundary)
          then
            raise Program_Error with "Guiyom.Form.Prepared: child boundary changed";
          end if;
          if not Guiyom.Widget.retain_live (child) then
            raise Program_Error with "Guiyom.Form.Prepared: child retired";
          end if;
          -- The durable slot owns this hold before any further fallible work.
          slot.widget := child;
          slot.revision := child.layout_input_revision;
          slot.visible := child.is_visible;
          declare
            found : Boolean := False;
          begin
            for row in 1 .. item.row_count loop
              for role in Cell_Role loop
                if self.rows(row)(role) = child then
                  if found then
                    raise Program_Error with "Guiyom.Form.Prepared: duplicate cell";
                  end if;
                  found := True;
                  slot.row := row;
                  slot.role := role;
                  item.rows(row).indices(role) := i;
                end if;
              end loop;
            end loop;
            if not found then
              raise Program_Error with "Guiyom.Form.Prepared: missing cell";
            end if;
          end;
          if measurement_only and then
            child.all'Tag /= Guiyom.Widget.Label.Object'Tag and then
            child.all'Tag /= Guiyom.Widget.Combo_Box.Object'Tag and then
            child.all'Tag /= Guiyom.Widget.Text_Field.Object'Tag
          then
            raise Program_Error with "Guiyom.Form.Prepared: intrinsic flat cells required";
          end if;
          if child.all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
            child.all'tag = Guiyom.Widget.Layout.Column.Object'tag
          then
            -- Hidden composites still own every descendant witness. Their
            -- effective visibility suppresses all provider work and geometry.
            slot.box_candidate := Boxes.create;
            Boxes.capture_locked
              (slot.box_candidate.all,
               Guiyom.Widget.Layout.Box.Box_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary,
               (if child.all'tag = Guiyom.Widget.Layout.Row.Object'tag
                then Guiyom.Widget.Layout.Box.Horizontal
                else Guiyom.Widget.Layout.Box.Vertical),
               allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Hyperlink.Object'tag then
            slot.hyperlink_candidate := Hyperlinks.create;
            Hyperlinks.capture_locked
              (slot.hyperlink_candidate.all,
               Guiyom.Widget.Hyperlink.Hyperlink_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Image_Button.Object'tag then
            slot.image_button_candidate := Image_Buttons.create;
            Image_Buttons.capture_locked
              (slot.image_button_candidate.all,
               Guiyom.Widget.Image_Button.Image_Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Image.Object'tag then
            slot.image_candidate := Images.create;
            Images.capture_locked
              (slot.image_candidate.all,
               Guiyom.Widget.Image.Image_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Scroll_Bar.Object'tag then
            slot.scroll_bar_candidate := Scroll_Bars.create;
            Scroll_Bars.capture_locked
              (slot.scroll_bar_candidate.all,
               Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Progress_Bar.Object'tag then
            slot.progress_bar_candidate := Progress_Bars.create;
            Progress_Bars.capture_locked
              (slot.progress_bar_candidate.all,
               Guiyom.Widget.Progress_Bar.Progress_Bar_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Switch.Object'tag then
            slot.switch_candidate := Switches.create;
            Switches.capture_locked
              (slot.switch_candidate.all,
               Guiyom.Widget.Switch.Switch_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Button.Object'tag then
            slot.button_candidate := Buttons.create;
            Buttons.capture_locked
              (slot.button_candidate.all,
               Guiyom.Widget.Button.Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Frame.Object'tag then
            slot.frame_candidate := Frames.create;
            Frames.capture_locked
              (slot.frame_candidate.all,
               Guiyom.Widget.Frame.Frame_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Check_Box.Object'tag then
            slot.check_box_candidate := Check_Boxes.create;
            Check_Boxes.capture_locked
              (slot.check_box_candidate.all,
               Guiyom.Widget.Check_Box.Check_Box_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Radio_Button.Object'tag then
            slot.radio_button_candidate := Radio_Buttons.create;
            Radio_Buttons.capture_locked
              (slot.radio_button_candidate.all,
               Guiyom.Widget.Radio_Button.Radio_Button_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible);
          elsif child.all'tag = Guiyom.Widget.Combo_Box.Object'tag then
            slot.combo_candidate := Combos.create;
            Combos.capture_locked
              (slot.combo_candidate.all,
               Guiyom.Widget.Combo_Box.Combo_Box_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible,
               measurement_only => measurement_only and then slot.visible);
          elsif child.all'tag = Guiyom.Widget.Text_Field.Object'tag then
            slot.field_candidate := Fields.create;
            Fields.capture_locked
              (slot.field_candidate.all,
               Guiyom.Widget.Text_Field.Text_Field_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)),
               ancestor_visible => item.visible, staged => True,
               measurement_only => measurement_only and then slot.visible,
               complete_root_qualified => complete_root_qualified);
          elsif child.all'tag /= Guiyom.Widget.Label.Object'tag then
            raise Program_Error with "Guiyom.Form.Prepared: unsupported cell";
          elsif item.visible and then child.is_visible then
            slot.candidate := Labels.create;
            Labels.capture_locked
              (slot.candidate.all,
               Guiyom.Widget.Label.Label_Access(child),
               Guiyom.Widget.Widget_Access(self), boundary, allocation,
               (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
                vertical => (minimum => 0, maximum => Guiyom.unbounded_limit)));
          end if;
        end;
      end loop;
      if not topology_supported_locked(self, measurement_only) then
        raise Program_Error with "Guiyom.Form.Prepared: unsupported topology";
      end if;
      item.captured := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  -- Shared immutable candidate measurements; the Form retains all cell
  -- resources, while a Window-owned Box only sees Form scalar results.
    function participates (item : Candidate; index : Positive) return Boolean is
      slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
        item.children.Constant_Reference(index);
    begin
      return item.visible and then slot_reference.Element.visible;
    end participates;

    function measurement (item : Candidate; index : Positive) return Guiyom.Measure_Result is
      slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
        item.children.Constant_Reference(index);
      slot : Child_Slot renames slot_reference.Element.all;
    begin
      if slot.box_candidate /= null then
        return Boxes.prepared_measurement
          (slot.box_candidate.all);
      end if;
      if slot.hyperlink_candidate /= null then
        return Hyperlinks.prepared_measurement
          (slot.hyperlink_candidate.all);
      end if;
      if slot.image_button_candidate /= null then
        return Image_Buttons.prepared_measurement
          (slot.image_button_candidate.all);
      end if;
      if slot.image_candidate /= null then
        return Images.prepared_measurement
          (slot.image_candidate.all);
      end if;
      if slot.scroll_bar_candidate /= null then
        return Scroll_Bars.prepared_measurement
          (slot.scroll_bar_candidate.all);
      end if;
      if slot.progress_bar_candidate /= null then
        return Progress_Bars.prepared_measurement
          (slot.progress_bar_candidate.all);
      end if;
      if slot.switch_candidate /= null then
        return Switches.prepared_measurement
          (slot.switch_candidate.all);
      end if;
      if slot.button_candidate /= null then
        return Buttons.prepared_measurement
          (slot.button_candidate.all);
      end if;
      if slot.frame_candidate /= null then
        return Frames.prepared_measurement
          (slot.frame_candidate.all);
      end if;
      if slot.check_box_candidate /= null then
        return Check_Boxes.prepared_measurement
          (slot.check_box_candidate.all);
      end if;
      if slot.radio_button_candidate /= null then
        return Radio_Buttons.prepared_measurement
          (slot.radio_button_candidate.all);
      end if;
      if slot.combo_candidate /= null then
        return Combos.prepared_measurement
          (slot.combo_candidate.all);
      end if;
      if slot.field_candidate /= null then
        return Fields.prepared_measurement
          (slot.field_candidate.all);
      end if;
      return Labels.prepared_measurement (slot.candidate.all);
    end measurement;

    procedure collect_row
      (item : Candidate; row : Positive; present : out Planning.Column_Presence;
       measured : out Planning.Row_Measures) is
      index : Natural;
    begin
      for role in Cell_Role loop
        index := item.rows(row).indices(role);
        present(role) := index /= 0 and then participates (item, index);
        measured(role) := (minimum => (0, 0), preferred => (0, 0));
        if present(role) then
          measured(role) := measurement (item, index);
        end if;
      end loop;
    end collect_row;
  procedure prepare_measurement (item : in out Candidate) is
    natural_columns : Planning.Columns;
    measure_columns : Planning.Columns;
    accumulator : Planning.Measure_Accumulator;
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
    measured : Planning.Row_Measures;
    present : Planning.Column_Presence;


  begin
    if not item.captured or else item.attempted or else item.settlement_started then
      raise Program_Error with "Guiyom.Form.Prepared: invalid prepare";
    end if;
    item.attempted := True;
    -- Establish witness-only prepared state for hidden Boxes as well. Their
    -- capture-time effective visibility prevents provider preparation.
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.box_candidate /= null then
          Boxes.prepare (slot.box_candidate.all);
        elsif slot.hyperlink_candidate /= null then
          Hyperlinks.prepare (slot.hyperlink_candidate.all);
        elsif slot.image_button_candidate /= null then
          Image_Buttons.prepare (slot.image_button_candidate.all);
        elsif slot.image_candidate /= null then
          Images.prepare (slot.image_candidate.all);
        elsif slot.scroll_bar_candidate /= null then
          Scroll_Bars.prepare (slot.scroll_bar_candidate.all);
        elsif slot.progress_bar_candidate /= null then
          Progress_Bars.prepare (slot.progress_bar_candidate.all);
        elsif slot.switch_candidate /= null then
          Switches.prepare (slot.switch_candidate.all);
        elsif slot.button_candidate /= null then
          Buttons.prepare (slot.button_candidate.all);
        elsif slot.frame_candidate /= null then
          Frames.prepare (slot.frame_candidate.all);
        elsif slot.check_box_candidate /= null then
          Check_Boxes.prepare (slot.check_box_candidate.all);
        elsif slot.radio_button_candidate /= null then
          Radio_Buttons.prepare (slot.radio_button_candidate.all);
        elsif slot.combo_candidate /= null then
          Combos.prepare (slot.combo_candidate.all);
        elsif slot.field_candidate /= null then
          Fields.prepare (slot.field_candidate.all);
        elsif slot.candidate /= null then
          Labels.prepare (slot.candidate.all);
        end if;
      end;
    end loop;
    if item.visible then
      -- Stage 1: natural requests, once per participating cell.
      for i in 1 .. item.count loop
        declare
          slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
            item.children.Constant_Reference(i);
          slot : Child_Slot renames slot_reference.Element.all;
        begin
          if participates (item, i) then
            Planning.include_natural
              (natural_columns, slot.role, measurement (item, i));
          end if;
        end;
      end loop;
      measure_columns := Planning.resolve_columns
        (natural_columns, item.constraints.horizontal, item.policy.horizontal,
         item.padding, item.spacing, use_policy => True);
      -- Stage 2 preserves the Form result independently of final allocation.
      for i in 1 .. item.count loop
        declare
          slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
            item.children.Constant_Reference(i);
          slot : Child_Slot renames slot_reference.Element.all;
        begin
          if participates (item, i) then
            constraints.horizontal.maximum :=
              Guiyom.finite_limit (measure_columns.width(slot.role));
            if slot.box_candidate /= null then
              Boxes.prepare_measurement
                (slot.box_candidate.all, constraints);
            elsif slot.hyperlink_candidate /= null then
              Hyperlinks.prepare_measurement
                (slot.hyperlink_candidate.all, constraints);
            elsif slot.image_button_candidate /= null then
              Image_Buttons.prepare_measurement
                (slot.image_button_candidate.all, constraints);
            elsif slot.image_candidate /= null then
              Images.prepare_measurement
                (slot.image_candidate.all, constraints);
            elsif slot.scroll_bar_candidate /= null then
              Scroll_Bars.prepare_measurement
                (slot.scroll_bar_candidate.all, constraints);
            elsif slot.progress_bar_candidate /= null then
              Progress_Bars.prepare_measurement
                (slot.progress_bar_candidate.all, constraints);
            elsif slot.switch_candidate /= null then
              Switches.prepare_measurement
                (slot.switch_candidate.all, constraints);
            elsif slot.button_candidate /= null then
              Buttons.prepare_measurement
                (slot.button_candidate.all, constraints);
            elsif slot.frame_candidate /= null then
              Frames.prepare_measurement
                (slot.frame_candidate.all, constraints);
            elsif slot.check_box_candidate /= null then
              Check_Boxes.prepare_measurement
                (slot.check_box_candidate.all, constraints);
            elsif slot.radio_button_candidate /= null then
              Radio_Buttons.prepare_measurement
                (slot.radio_button_candidate.all, constraints);
            elsif slot.combo_candidate /= null then
              Combos.prepare_measurement
                (slot.combo_candidate.all, constraints);
            elsif slot.field_candidate /= null then
              Fields.prepare_measurement
                (slot.field_candidate.all, constraints);
            else
              Labels.prepare_measurement
                (slot.candidate.all, constraints);
            end if;
          end if;
        end;
      end loop;
      for row in 1 .. item.row_count loop
        collect_row (item, row, present, measured);
        Planning.include_row
          (accumulator, measured, present, measure_columns, item.spacing);
      end loop;
      item.measurement := Guiyom.Widget.compose_measure_result
        (Planning.finish_measure (accumulator, measure_columns, item.padding),
         item.policy, item.constraints);
      item.natural_columns := natural_columns;
    end if;
    item.measurement_ready := True;
    item.prepared := item.measurement_only;
  end prepare_measurement;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    if not item.measurement_ready or else item.published or else
      item.settlement_started
    then
      raise Program_Error with "Guiyom.Form.Prepared: measurement unavailable";
    end if;
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation (item : in out Candidate; allocation : Guiyom.Rect) is
    natural_columns : constant Planning.Columns := item.natural_columns;
    allocation_columns : Planning.Columns;
    cursor : Planning.Arrangement_Cursor :=
      Planning.initialize (allocation, item.padding);
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
    measured : Planning.Row_Measures;
    present : Planning.Column_Presence;
    rectangles : Planning.Cell_Rectangles;
  begin
    if item.measurement_only then
      raise Program_Error with "Guiyom.Form.Prepared: intrinsic-only allocation";
    end if;
    if not item.measurement_ready or else item.allocation_attempted or else
      item.published or else item.widget = null or else item.settlement_started
    then
      raise Program_Error with "Guiyom.Form.Prepared: invalid allocation";
    end if;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Form.Prepared: negative allocation";
    end if;
    item.allocation_attempted := True;
    item.allocation := allocation;
    if item.visible then
      allocation_columns := Planning.resolve_columns
        (natural_columns,
         (minimum => 0,
          maximum => Guiyom.finite_limit (Guiyom.Extent(allocation.width))),
         item.policy.horizontal, item.padding, item.spacing, use_policy => False);
      -- Stage 3 selects final cell measurements; identical constraints reuse
      -- owned results. No natural request or virtual callback is replayed.
      for i in 1 .. item.count loop
        declare
          slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
            item.children.Constant_Reference(i);
          slot : Child_Slot renames slot_reference.Element.all;
        begin
          if participates (item, i) then
            constraints.horizontal.maximum :=
              Guiyom.finite_limit (allocation_columns.width(slot.role));
            if slot.box_candidate /= null then
              Boxes.prepare_publication
                (slot.box_candidate.all, constraints);
            elsif slot.hyperlink_candidate /= null then
              Hyperlinks.prepare_publication
                (slot.hyperlink_candidate.all, constraints);
            elsif slot.image_button_candidate /= null then
              Image_Buttons.prepare_publication
                (slot.image_button_candidate.all, constraints);
            elsif slot.image_candidate /= null then
              Images.prepare_publication
                (slot.image_candidate.all, constraints);
            elsif slot.scroll_bar_candidate /= null then
              Scroll_Bars.prepare_publication
                (slot.scroll_bar_candidate.all, constraints);
            elsif slot.progress_bar_candidate /= null then
              Progress_Bars.prepare_publication
                (slot.progress_bar_candidate.all, constraints);
            elsif slot.switch_candidate /= null then
              Switches.prepare_publication
                (slot.switch_candidate.all, constraints);
            elsif slot.button_candidate /= null then
              Buttons.prepare_publication
                (slot.button_candidate.all, constraints);
            elsif slot.frame_candidate /= null then
              Frames.prepare_publication
                (slot.frame_candidate.all, constraints);
            elsif slot.check_box_candidate /= null then
              Check_Boxes.prepare_publication
                (slot.check_box_candidate.all, constraints);
            elsif slot.radio_button_candidate /= null then
              Radio_Buttons.prepare_publication
                (slot.radio_button_candidate.all, constraints);
            elsif slot.combo_candidate /= null then
              Combos.prepare_publication
                (slot.combo_candidate.all, constraints);
            elsif slot.field_candidate /= null then
              Fields.prepare_publication
                (slot.field_candidate.all, constraints);
            else
              Labels.prepare_publication
                (slot.candidate.all, constraints);
            end if;
          end if;
        end;
      end loop;
      for row in 1 .. item.row_count loop
        collect_row (item, row, present, measured);
        rectangles := Planning.arrange_row
          (cursor, measured, present, allocation_columns, item.spacing);
        for role in Cell_Role loop
          if present(role) then
            declare
              index : constant Positive := item.rows(row).indices(role);
              slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
                item.children.Constant_Reference(index);
              slot : Child_Slot renames slot_reference.Element.all;
            begin
              if slot.box_candidate /= null then
                Boxes.set_allocation
                  (slot.box_candidate.all, rectangles(role));
              elsif slot.hyperlink_candidate /= null then
                Hyperlinks.set_allocation
                  (slot.hyperlink_candidate.all,
                   rectangles(role));
              elsif slot.image_button_candidate /= null then
                Image_Buttons.set_allocation
                  (slot.image_button_candidate.all, rectangles(role));
              elsif slot.image_candidate /= null then
                Images.set_allocation
                  (slot.image_candidate.all, rectangles(role));
              elsif slot.scroll_bar_candidate /= null then
                Scroll_Bars.set_allocation
                  (slot.scroll_bar_candidate.all, rectangles(role));
              elsif slot.progress_bar_candidate /= null then
                Progress_Bars.set_allocation
                  (slot.progress_bar_candidate.all, rectangles(role));
              elsif slot.switch_candidate /= null then
                Switches.set_allocation
                  (slot.switch_candidate.all, rectangles(role));
              elsif slot.button_candidate /= null then
                Buttons.set_allocation
                  (slot.button_candidate.all, rectangles(role));
              elsif slot.frame_candidate /= null then
                Frames.set_allocation
                  (slot.frame_candidate.all, rectangles(role));
              elsif slot.check_box_candidate /= null then
                Check_Boxes.set_allocation
                  (slot.check_box_candidate.all, rectangles(role));
              elsif slot.radio_button_candidate /= null then
                Radio_Buttons.set_allocation
                  (slot.radio_button_candidate.all, rectangles(role));
              elsif slot.combo_candidate /= null then
                Combos.set_allocation
                  (slot.combo_candidate.all, rectangles(role));
              elsif slot.field_candidate /= null then
                Fields.set_allocation
                  (slot.field_candidate.all, rectangles(role));
              else
                Labels.set_allocation
                  (slot.candidate.all, rectangles(role));
              end if;
            end;
          end if;
        end loop;
      end loop;
    end if;
    item.prepared := True;
  end set_allocation;

  procedure prepare (item : in out Candidate) is
  begin
    prepare_measurement (item);
    if not item.measurement_only then
      set_allocation (item, item.allocation);
    end if;
  end prepare;

  function is_current_locked (item : Candidate) return Boolean is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean := False;
    effectively_visible : Boolean;
  begin
    if not item.prepared or else item.widget = null or else
      item.settlement_started then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := token.generation = item.generation and then
        item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not item.widget.reclaim_requested and then
        item.widget.parent = item.parent and then
        item.widget.is_visible = item.local_visible and then
        member_topology_supported_locked(item.widget) and then
        item.widget.layout_input_revision = item.revision and then
        item.revision /= Interfaces.Unsigned_64'Last and then
        Natural(item.widget.children.length) = item.count and then
        Natural(item.widget.rows.length) = item.row_count;
      if current and then item.measurement_only then
        current := Guiyom.Widget.prepared_visibility_locked
          (item.widget.all, item.boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          and then not effectively_visible;
      end if;
      if current then
        item.boundary.capture_theme_locked (theme, revision);
        item.boundary.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current then
        for i in 1 .. item.count loop
          declare
            slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
              item.children.Constant_Reference(i);
            slot : Child_Slot renames slot_reference.Element.all;
          begin
            if item.widget.rows(slot.row)(slot.role) /=
              slot.widget or else
              item.widget.children(i) /= slot.widget or else
              not child_authority_locked
                (slot.widget, Guiyom.Widget.Widget_Access(item.widget),
                 item.boundary) or else
              slot.widget.is_visible /= slot.visible or else
              slot.widget.layout_input_revision /=
                slot.revision or else
              slot.revision = Interfaces.Unsigned_64'Last or else
              slot.widget.lifecycle_state /=
                Guiyom.Protocol.Widget_Lifecycle.Alive or else
              slot.widget.reclaim_requested or else
              slot.widget.parent /=
                Guiyom.Widget.Widget_Access(item.widget)
            then
              current := False;
              exit;
            end if;
            if slot.box_candidate /= null and then
              not Boxes.is_current_locked (slot.box_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.hyperlink_candidate /= null and then
              not Hyperlinks.is_current_locked
                (slot.hyperlink_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.image_button_candidate /= null and then
              not Image_Buttons.is_current_locked (slot.image_button_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.image_candidate /= null and then
              not Images.is_current_locked (slot.image_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.scroll_bar_candidate /= null and then
              not Scroll_Bars.is_current_locked (slot.scroll_bar_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.progress_bar_candidate /= null and then
              not Progress_Bars.is_current_locked (slot.progress_bar_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.switch_candidate /= null and then
              not Switches.is_current_locked (slot.switch_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.button_candidate /= null and then
              not Buttons.is_current_locked (slot.button_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.frame_candidate /= null and then
              not Frames.is_current_locked (slot.frame_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.check_box_candidate /= null and then
              not Check_Boxes.is_current_locked (slot.check_box_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.radio_button_candidate /= null and then
              not Radio_Buttons.is_current_locked (slot.radio_button_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.combo_candidate /= null and then
              not Combos.is_current_locked (slot.combo_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.field_candidate /= null and then
              not Fields.is_current_locked (slot.field_candidate.all)
            then
              current := False;
              exit;
            end if;
            if slot.candidate /= null and then
              not Labels.is_current_locked (slot.candidate.all)
            then
              current := False;
              exit;
            end if;
          end;
        end loop;
      end if;
      if current then
        current := topology_supported_locked(item.widget, item.measurement_only);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end is_current_locked;

  procedure publish_locked (item : in out Candidate) is
  begin
    if not item.prepared or else item.published or else item.widget = null or else
      item.settlement_started then
      raise Program_Error with "Guiyom.Form.Prepared: invalid publication";
    end if;
    item.widget.prepared_cache_valid := False;
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.box_candidate /= null then
          Boxes.publish_locked (slot.box_candidate.all);
        elsif slot.candidate /= null then
          if item.measurement_only then
            Labels.publish_measurement_locked (slot.candidate.all);
          else
            Labels.publish_locked (slot.candidate.all);
          end if;
        end if;
        if slot.hyperlink_candidate /= null then
          Hyperlinks.publish_locked (slot.hyperlink_candidate.all);
        end if;
        if slot.image_button_candidate /= null then
          Image_Buttons.publish_locked (slot.image_button_candidate.all);
        end if;
        if slot.image_candidate /= null then
          Images.publish_locked (slot.image_candidate.all);
        end if;
        if slot.scroll_bar_candidate /= null then
          Scroll_Bars.publish_locked (slot.scroll_bar_candidate.all);
        end if;
        if slot.progress_bar_candidate /= null then
          Progress_Bars.publish_locked (slot.progress_bar_candidate.all);
        end if;
        if slot.switch_candidate /= null then
          Switches.publish_locked (slot.switch_candidate.all);
        end if;
        if slot.button_candidate /= null then
          Buttons.publish_locked (slot.button_candidate.all);
        end if;
        if slot.frame_candidate /= null then
          Frames.publish_locked (slot.frame_candidate.all);
        end if;
        if slot.check_box_candidate /= null then
          Check_Boxes.publish_locked (slot.check_box_candidate.all);
        end if;
        if slot.radio_button_candidate /= null then
          Radio_Buttons.publish_locked (slot.radio_button_candidate.all);
        end if;
        if slot.combo_candidate /= null then
          Combos.publish_locked (slot.combo_candidate.all);
        end if;
        if slot.field_candidate /= null then
          Fields.publish_locked (slot.field_candidate.all);
        end if;
        item.widget.prepared_child_revisions(i) := slot.revision;
      end;
    end loop;
    if item.visible then
      item.widget.measure_result := item.measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
      end if;
    end if;
    item.widget.prepared_child_count := item.count;
    item.widget.prepared_input_revision := item.revision;
    item.widget.prepared_theme_revision := item.theme_revision;
    item.widget.prepared_scales := item.scales;
    item.widget.prepared_parent := item.parent;
    item.widget.prepared_boundary := item.boundary;
    item.widget.prepared_generation := item.generation;
    item.widget.prepared_measurement_only := item.measurement_only;
    item.widget.prepared_complete_root_qualified := item.complete_root_qualified;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked
    (self : not null Form_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
     return Boolean is
  begin
    return cache_current_locked (self, boundary, boundary, measurement_only,
      complete_root_qualified, published_root_revision);
  end cache_current_locked;

  function cache_current_locked
    (self : not null Form_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     measurement_only : Boolean := False;
     complete_root_qualified : Boolean := False;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
     return Boolean
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    current : Boolean;
    effectively_visible : Boolean;
  begin
    if published_root_revision /= null and then
      (published_root_revision.all = Interfaces.Unsigned_64'Last or else
       boundary.layout_input_revision = Interfaces.Unsigned_64'Last)
    then return False; end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, boundary, token, acquired);
    if not acquired then return False; end if;
    begin
      current := self.prepared_cache_valid and then
        self.prepared_measurement_only = measurement_only and then
        self.prepared_complete_root_qualified = complete_root_qualified and then
        member_topology_supported_locked(self) and then
        self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not self.reclaim_requested and then self.parent = expected_parent and then
        self.prepared_parent = expected_parent and then
        self.prepared_boundary = boundary and then
        token.generation = self.prepared_generation and then
        self.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.layout_input_revision = self.prepared_input_revision and then
        Natural(self.children.length) = self.prepared_child_count;
      if current and then measurement_only then
        current := Guiyom.Widget.prepared_visibility_locked
          (self.all, boundary, token.generation,
           Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible)
          and then not effectively_visible;
      end if;
      if current then
        boundary.capture_theme_locked (theme, revision);
        boundary.capture_scales_locked (scales);
        current := revision = self.prepared_theme_revision and then
          scales = self.prepared_scales;
      end if;
      if current then
        for i in 1 .. self.prepared_child_count loop
          if not child_authority_locked
            (self.children(i), Guiyom.Widget.Widget_Access(self), boundary)
          then current := False; exit; end if;
          if self.children(i).layout_input_revision /=
            self.prepared_child_revisions(i) or else
            self.children(i).layout_input_revision = Interfaces.Unsigned_64'Last
          then
            current := False;
            exit;
          end if;
          if self.children(i).all'tag = Guiyom.Widget.Layout.Row.Object'tag or else
            self.children(i).all'tag = Guiyom.Widget.Layout.Column.Object'tag
          then
            if not Boxes.cache_current_locked
              (Guiyom.Widget.Layout.Box.Box_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible,
               published_root_revision => published_root_revision)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Hyperlink.Object'tag
          then
            if not Hyperlinks.cache_current_locked
              (Guiyom.Widget.Hyperlink.Hyperlink_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Image_Button.Object'tag
          then
            if not Image_Buttons.cache_current_locked
              (Guiyom.Widget.Image_Button.Image_Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Image.Object'tag
          then
            if not Images.cache_current_locked
              (Guiyom.Widget.Image.Image_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Scroll_Bar.Object'tag
          then
            if not Scroll_Bars.cache_current_locked
              (Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Progress_Bar.Object'tag
          then
            if not Progress_Bars.cache_current_locked
              (Guiyom.Widget.Progress_Bar.Progress_Bar_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Switch.Object'tag
          then
            if not Switches.cache_current_locked
              (Guiyom.Widget.Switch.Switch_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Button.Object'tag
          then
            if not Buttons.cache_current_locked
              (Guiyom.Widget.Button.Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Frame.Object'tag
          then
            if not Frames.cache_current_locked
              (Guiyom.Widget.Frame.Frame_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Check_Box.Object'tag
          then
            if not Check_Boxes.cache_current_locked
              (Guiyom.Widget.Check_Box.Check_Box_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Radio_Button.Object'tag
          then
            if not Radio_Buttons.cache_current_locked
              (Guiyom.Widget.Radio_Button.Radio_Button_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => self.is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Combo_Box.Object'tag
          then
            if not Combos.cache_current_locked
              (Guiyom.Widget.Combo_Box.Combo_Box_Access(self.children(i)),
               Guiyom.Widget.Widget_Access(self), boundary,
               ancestor_visible => measurement_only or else self.is_visible,
               measurement_only => measurement_only and then self.children(i).is_visible)
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'tag =
            Guiyom.Widget.Text_Field.Object'tag
          then
            if not
              (if published_root_revision = null then
                 Fields.cache_current_locked
                   (Guiyom.Widget.Text_Field.Text_Field_Access(self.children(i)))
               else Fields.geometry_cache_current_locked
                 (Guiyom.Widget.Text_Field.Text_Field_Access(self.children(i)),
                  boundary, published_root_revision))
            then
              current := False;
              exit;
            end if;
          elsif self.children(i).all'Tag = Guiyom.Widget.Label.Object'Tag then
            if (measurement_only or else self.is_visible) and then
              self.children(i).is_visible
            then
              if measurement_only then
                current := Labels.measurement_cache_current_locked
                  (Guiyom.Widget.Label.Label_Access(self.children(i)));
              else
                current := Labels.cache_current_locked
                  (Guiyom.Widget.Label.Label_Access(self.children(i)));
              end if;
              if not current then exit; end if;
            end if;
          else
            current := False;
            exit;
          end if;
        end loop;
      end if;
      if current then
        current := topology_supported_locked(self, measurement_only);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if not item.published or else item.settlement_started then
      raise Program_Error with "Guiyom.Form.Prepared: unpublished completion";
    end if;
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.field_candidate /= null then
          Fields.complete_publication (slot.field_candidate.all);
        end if;
        if slot.box_candidate /= null then
          Boxes.complete_publication (slot.box_candidate.all);
        end if;
      end;
    end loop;
  end complete_publication;

  procedure settle (item : in out Candidate) is
    first_error : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    children_settled : Boolean := True;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_error, error);
        failed := True;
      end if;
    end remember;
  begin
    if item.settlement_started then
      if is_settled(item) then return; end if;
      raise Program_Error with "Guiyom.Form.Prepared: cleanup quarantined";
    end if;
    item.settlement_started := True;
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Reference_Type :=
          item.children.Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.candidate /= null then
          begin
            Labels.settle (slot.candidate.all);
            if Labels.is_settled (slot.candidate.all) then
              Labels.dispose (slot.candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.box_candidate /= null then
          begin
            Boxes.settle (slot.box_candidate.all);
            if Boxes.is_settled (slot.box_candidate.all) then
              Boxes.dispose (slot.box_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.hyperlink_candidate /= null then
          begin
            Hyperlinks.settle (slot.hyperlink_candidate.all);
            if Hyperlinks.is_settled
              (slot.hyperlink_candidate.all) then
              Hyperlinks.dispose (slot.hyperlink_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.image_button_candidate /= null then
          begin
            Image_Buttons.settle (slot.image_button_candidate.all);
            if Image_Buttons.is_settled (slot.image_button_candidate.all) then
              Image_Buttons.dispose (slot.image_button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.image_candidate /= null then
          begin
            Images.settle (slot.image_candidate.all);
            if Images.is_settled (slot.image_candidate.all) then
              Images.dispose (slot.image_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.scroll_bar_candidate /= null then
          begin
            Scroll_Bars.settle (slot.scroll_bar_candidate.all);
            if Scroll_Bars.is_settled (slot.scroll_bar_candidate.all) then
              Scroll_Bars.dispose (slot.scroll_bar_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.progress_bar_candidate /= null then
          begin
            Progress_Bars.settle (slot.progress_bar_candidate.all);
            if Progress_Bars.is_settled (slot.progress_bar_candidate.all) then
              Progress_Bars.dispose (slot.progress_bar_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.switch_candidate /= null then
          begin
            Switches.settle (slot.switch_candidate.all);
            if Switches.is_settled (slot.switch_candidate.all) then
              Switches.dispose (slot.switch_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.button_candidate /= null then
          begin
            Buttons.settle (slot.button_candidate.all);
            if Buttons.is_settled (slot.button_candidate.all) then
              Buttons.dispose (slot.button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.frame_candidate /= null then
          begin
            Frames.settle (slot.frame_candidate.all);
            if Frames.is_settled (slot.frame_candidate.all) then
              Frames.dispose (slot.frame_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.check_box_candidate /= null then
          begin
            Check_Boxes.settle (slot.check_box_candidate.all);
            if Check_Boxes.is_settled (slot.check_box_candidate.all) then
              Check_Boxes.dispose (slot.check_box_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.radio_button_candidate /= null then
          begin
            Radio_Buttons.settle (slot.radio_button_candidate.all);
            if Radio_Buttons.is_settled (slot.radio_button_candidate.all) then
              Radio_Buttons.dispose (slot.radio_button_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.combo_candidate /= null then
          begin
            Combos.settle (slot.combo_candidate.all);
            if Combos.is_settled (slot.combo_candidate.all) then
              Combos.dispose (slot.combo_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.field_candidate /= null then
          begin
            Fields.settle (slot.field_candidate.all);
            if Fields.is_settled (slot.field_candidate.all) then
              Fields.dispose (slot.field_candidate);
            end if;
          exception
            when error : others => remember (error);
          end;
        end if;
        if slot.candidate = null and then
          slot.hyperlink_candidate = null and then
          slot.image_button_candidate = null and then
          slot.image_candidate = null and then
          slot.scroll_bar_candidate = null and then
          slot.progress_bar_candidate = null and then
          slot.switch_candidate = null and then
          slot.button_candidate = null and then
          slot.frame_candidate = null and then
          slot.check_box_candidate = null and then
          slot.radio_button_candidate = null and then
          slot.combo_candidate = null and then
          slot.field_candidate = null and then
          slot.box_candidate = null and then
          not slot.release_attempted
        then
          slot.release_attempted := True;
          if slot.widget /= null then
            slot.release_failed := True;
            begin
              Guiyom.Widget.release_live (slot.widget);
              slot.widget := null;
              slot.release_failed := False;
            exception
              when error : others => remember (error);
            end;
          end if;
        end if;
        children_settled := children_settled and then
          slot.hyperlink_candidate = null and then
          slot.image_button_candidate = null and then
          slot.image_candidate = null and then
          slot.scroll_bar_candidate = null and then
          slot.progress_bar_candidate = null and then
          slot.switch_candidate = null and then
          slot.button_candidate = null and then
          slot.frame_candidate = null and then
          slot.check_box_candidate = null and then
          slot.radio_button_candidate = null and then
          slot.combo_candidate = null and then
          slot.field_candidate = null and then
          slot.candidate = null and then
          slot.box_candidate = null and then
          slot.widget = null and then
          not slot.release_failed;
      end;
    end loop;
    if children_settled and then not item.release_attempted then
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
      raise Program_Error with "Guiyom.Form.Prepared: cleanup quarantined";
    end if;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    if item.widget /= null or else item.release_failed then return False; end if;
    for i in 1 .. item.count loop
      declare
        slot_reference : constant Child_Slot_Vectors.Constant_Reference_Type :=
          item.children.Constant_Reference(i);
        slot : Child_Slot renames slot_reference.Element.all;
      begin
        if slot.widget /= null or else
          slot.hyperlink_candidate /= null or else
          slot.image_button_candidate /= null or else
          slot.image_candidate /= null or else
          slot.scroll_bar_candidate /= null or else
          slot.progress_bar_candidate /= null or else
          slot.switch_candidate /= null or else
          slot.button_candidate /= null or else
          slot.frame_candidate /= null or else
          slot.check_box_candidate /= null or else
          slot.radio_button_candidate /= null or else
          slot.combo_candidate /= null or else
          slot.field_candidate /= null or else
          slot.candidate /= null or else
          slot.box_candidate /= null or else
          slot.release_failed
        then
          return False;
        end if;
      end;
    end loop;
    return True;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with "Guiyom.Form.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;
end Guiyom.Widget.Layout.Form.Prepared;
