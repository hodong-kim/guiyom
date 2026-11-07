-- ============================================================================
-- guiyom-widget-text_field-prepared.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Validated_UTF8_Storage;

package body Guiyom.Widget.Text_Field.Prepared is

  package UTF8_Storage renames Guiyom.Widget.Validated_UTF8_Storage;

  use Ada.Strings.Unbounded;
  use type Ada.Containers.Count_Type;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Input.Presentation;
  use type Guiyom.Text_Input.Presentation_Kind;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Theme.Revision;

  PREFERRED_WIDTH : constant Guiyom.Extent := 160;
  SCROLL_VISIBILITY_MARGIN : constant Guiyom.Extent := 2;

  function create return Candidate_Access is
  begin
    return new Candidate;
  end create;

  function supported_locked (self : not null Text_Field_Access)
  return Boolean is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      return False;
    end if;
    -- Ownership corruption/quarantine is an error, not ordinary unsupported
    -- admission. Do not convert it into a seemingly safe legacy fallback.
    require_layout_ownership_locked (self.all);
    return self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
      and then not self.reclaim_requested and then self.children.is_empty
      and then self.layout_input_revision /= Interfaces.Unsigned_64'last
      and then self.pending_layout = null
      and then self.pending_placeholder_layout = null
      and then self.pending_layout_factory = null
      and then self.preedit_attributes.length <=
        Ada.Containers.Count_Type(Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES);
  end supported_locked;

  function ancestry_supported_locked
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Boolean
  is
    effectively_visible : Boolean;
  begin
    return Guiyom.Widget.prepared_visibility_locked
      (self.all, boundary, self.cached_lock_generation,
       (if complete_root_qualified then Guiyom.Widget.MAX_PREPARED_TREE_NODES
        else MAX_PREPARED_ANCESTORS), effectively_visible);
  end ancestry_supported_locked;

  function hidden_intrinsic_value_locked
    (self : not null Text_Field_Access;
     expected_parent, boundary : not null Guiyom.Widget.Widget_Access;
     complete_root_qualified : Boolean := False) return Intrinsic_Value
  is
    token : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    value : Presentation_Access := null;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    effectively_visible : Boolean;
    current : Boolean := False;
    result : Intrinsic_Value;
  begin
    Guiyom.Widget.try_acquire_on_boundary(self.all, boundary, token, acquired);
    if not acquired then return result; end if;
    begin
      -- supported_locked preserves the ownership quarantine exception. It is
      -- not converted into an ordinary cache miss or a legacy retry.
      current := supported_locked(self) and then
        boundary.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
        not boundary.reclaim_requested and then
        boundary.layout_input_revision /= Interfaces.Unsigned_64'Last and then
        self.parent = expected_parent and then self.is_visible and then
        self.prepared_mode and then self.prepared_cache_valid and then
        self.text_layout_factory /= null and then
        self.text_layout_factory = self.layout_factory and then
        self.text_layout_factory = boundary.text_layout_factory;
      if current then
        value := self.prepared_presentation;
        current := value /= null and then value.intrinsic_value_ready and then
          not value.has_geometry and then not value.visible and then
          value.local_visible and then value.parent = expected_parent and then
          value.boundary = boundary and then token.generation = value.generation and then
          self.cached_lock_target = boundary and then
          self.cached_lock_generation = value.generation and then
          value.boundary_input_revision /= Interfaces.Unsigned_64'Last and then
          self.layout_input_revision = value.input_revision and then
          self.editor_revision = value.editor_revision and then
          self.activation_epoch = value.activation_epoch and then
          self.enabled = value.enabled and then
          self.focus_visible = value.focus_visible and then
          self.is_cursor_visible = value.cursor_visible and then
          self.border_policy = value.border and then self.size_policy = value.policy and then
          self.text_layout_factory = value.factory and then
          Guiyom.Widget.prepared_visibility_locked
            (self.all, boundary, token.generation,
             (if complete_root_qualified then Guiyom.Widget.MAX_PREPARED_TREE_NODES
              else MAX_PREPARED_ANCESTORS), effectively_visible) and then
          not effectively_visible;
      end if;
      if current then
        boundary.capture_theme_locked(theme, revision);
        boundary.capture_scales_locked(scales);
        current := revision = value.theme_revision and then scales = value.scales;
      end if;
      if current then
        -- Immutable numerical provenance traces to completed unwrapped
        -- typography, including qualified fresh resource-empty receipts.
        -- Copy only the same intrinsic formula as prepare.
        result.size :=
          (width => PREFERRED_WIDTH,
           height => Guiyom.Widget.saturating_add
             (value.text_height, Guiyom.Widget.saturating_multiply
                (value.theme.metrics.control_padding_vertical, 2)));
        result.available := True;
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    return result;
  end hidden_intrinsic_value_locked;

  procedure capture_locked
    (item              : in out Candidate;
     self              : not null Text_Field_Access;
     expected_parent   : not null Guiyom.Widget.Widget_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     allocation        : Guiyom.Rect;
     constraints       : Guiyom.Measure_Constraints;
     ancestor_visible  : Boolean := True;
     staged            : Boolean := False;
     measurement_only  : Boolean := False;
     complete_root_qualified : Boolean := False;
     reuse_hidden_intrinsic : Boolean := False)
  is
    token    : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    effectively_visible : Boolean;
  begin
    if item.widget /= null or else item.captured or else
       item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Text_Field.Prepared: candidate not empty";
    end if;
    if reuse_hidden_intrinsic and then
      (not staged or else not measurement_only or else not complete_root_qualified)
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: intrinsic reuse scope";
    end if;
    Guiyom.validate (constraints);
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Text_Field.Prepared: negative size";
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (self.all, expected_boundary, token, acquired);
    if not acquired then
      raise Program_Error with "Guiyom.Text_Field.Prepared: boundary changed";
    end if;
    begin
      if not supported_locked (self) or else self.parent /= expected_parent then
        raise Program_Error with "Guiyom.Text_Field.Prepared: unsupported leaf";
      end if;
      -- Exact self authority precedes the bounded ancestor walk. This proves
      -- presentation mode, not the caller's independent participation decision.
      if complete_root_qualified and then
        (not Guiyom.Widget.prepared_visibility_locked
           (self.all, expected_boundary, token.generation,
            Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible) or else
         (not measurement_only and then
          effectively_visible /= (ancestor_visible and then self.is_visible)))
      then
        raise Program_Error with
          "Guiyom.Text_Field.Prepared: qualified ancestry unsupported";
      end if;
      if measurement_only and then
        (not self.is_visible or else
         (not complete_root_qualified and then
          not Guiyom.Widget.prepared_visibility_locked
            (self.all, expected_boundary, token.generation,
             MAX_PREPARED_ANCESTORS, effectively_visible)) or else
         effectively_visible)
      then
        raise Program_Error with
          "Guiyom.Text_Field.Prepared: intrinsic visibility unsupported";
      end if;
      if not Guiyom.Widget.retain_live (Guiyom.Widget.Widget_Access(self)) then
        raise Program_Error with "Guiyom.Text_Field.Prepared: widget not live";
      end if;
      -- Durable ownership precedes every fallible input copy.
      item.widget := self;
      item.parent := expected_parent;
      item.boundary := expected_boundary;
      item.generation := token.generation;
      item.input_revision := self.layout_input_revision;
      item.boundary_input_revision := expected_boundary.layout_input_revision;
      item.editor_revision := self.editor_revision;
      item.activation_epoch := self.activation_epoch;
      item.factory := self.text_layout_factory;
      if reuse_hidden_intrinsic then
        item.reused_intrinsic := hidden_intrinsic_value_locked
          (self, expected_parent, expected_boundary, complete_root_qualified => True);
        if item.reused_intrinsic.available then
          -- Copy the raw height directly. Saturating padding is not invertible.
          item.reused_text_height := self.prepared_presentation.text_height;
        end if;
      end if;
      if item.factory /= self.layout_factory then
        raise Program_Error with "Guiyom.Text_Field.Prepared: factory mismatch";
      end if;
      expected_boundary.all.capture_theme_locked
        (item.theme, item.theme_revision);
      expected_boundary.all.capture_scales_locked (item.scales);
      item.font := Guiyom.Fonts.scale_description
        (item.theme.typography.default_font, item.scales.text_scale_factor);
      item.text := self.buffer;
      item.placeholder := self.placeholder_text;
      item.preedit := self.preedit_buffer;
      item.cursor := self.cursor_index;
      item.anchor := self.selection_anchor;
      item.replace_start := self.preedit_replace_start;
      item.replace_end := self.preedit_replace_end;
      item.preedit_cursor := self.preedit_cursor_byte_offset;
      item.preedit_anchor := self.preedit_selection_anchor;
      for attribute of self.preedit_attributes loop
        item.attribute_count := item.attribute_count + 1;
        item.attributes(item.attribute_count) := attribute;
      end loop;
      item.composing := self.is_composing;
      item.local_visible := self.is_visible;
      item.measurement_only := measurement_only;
      item.complete_root_qualified := complete_root_qualified;
      item.visible := measurement_only or else
        (ancestor_visible and then self.is_visible);
      item.staged := staged;
      item.enabled := self.enabled;
      item.focused := self.is_focused;
      item.focus_visible := self.focus_visible;
      item.cursor_visible := self.is_cursor_visible;
      item.scroll_offset := self.scroll_offset;
      item.border := self.border_policy;
      item.allocation := allocation;
      item.constraints := constraints;
      item.policy := self.size_policy;
      -- Reentrant semantic commits must never mutate the borrowed old pair or
      -- the independently owned pair currently being prepared by this item.
      self.prepared_mode := True;
      item.captured := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_locked;

  procedure compose_text (item : in out Candidate) is
  begin
    if item.cursor > length (item.text) or else
       item.anchor > length (item.text)
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: selection range";
    end if;
    if not item.composing then
      item.display_text := item.text;
      return;
    end if;
    if item.replace_start > item.replace_end or else
       item.replace_end > length (item.text) or else
       item.preedit_cursor > length (item.preedit) or else
       item.preedit_anchor > length (item.preedit)
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: replacement range";
    end if;
    item.display_text := Null_Unbounded_String;
    if item.replace_start > 0 then
      append (item.display_text, slice (item.text, 1, item.replace_start));
    end if;
    append (item.display_text, item.preedit);
    if item.replace_end < length (item.text) then
      append (item.display_text,
              slice (item.text, item.replace_end + 1, length (item.text)));
    end if;
  end compose_text;

  -- Project the ordered committed selection through the captured replacement.
  -- Outside endpoints retain their semantic positions; interior endpoints map
  -- to the corresponding replacement edge. Byte-domain projection followed by
  -- exact conversion never splits a supplementary scalar's UTF-16 surrogate.
  function displayed_endpoint
    (item : Candidate; position : Natural; lower : Boolean) return Natural
  is
  begin
    if position > length (item.text) then
      raise Program_Error with "Guiyom.Text_Field.Prepared: selection range";
    end if;
    if not item.composing or else position < item.replace_start then
      return position;
    elsif position > item.replace_end then
      return item.replace_start + length (item.preedit) +
        (position - item.replace_end);
    elsif item.replace_start /= item.replace_end and then
          position = item.replace_start
    then
      return item.replace_start;
    elsif item.replace_start /= item.replace_end and then
          position = item.replace_end
    then
      return item.replace_start + length (item.preedit);
    elsif lower then
      return item.replace_start;
    else
      return item.replace_start + length (item.preedit);
    end if;
  end displayed_endpoint;

  procedure configure_layout
    (item : Candidate; layout : Guiyom.Text_Layout.Layout_Access;
     placeholder : Boolean)
  is
  begin
    layout.set_font_description (item.font);
    layout.set_text
      (to_string (if placeholder then item.placeholder else item.display_text));
    layout.set_text_color
      (if placeholder then item.theme.palette.Text_Muted
       else item.theme.palette.Text);
    layout.set_max_width (-1);
    layout.set_wrap_mode (Guiyom.Text_Layout.Word);
    layout.set_underline (False);
  end configure_layout;

  procedure append_range
    (item : in out Candidate; first : Natural; last : Natural;
     kind : Presentation_Box_Kind)
  is
  begin
    if first = last then return; end if;
    if first > last then
      raise Program_Error with "Guiyom.Text_Field.Prepared: reversed range";
    end if;
    declare
      boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
        item.layout.get_rects_for_range
          (first, last, Guiyom.Text_Layout.Max, Guiyom.Text_Layout.Max);
    begin
      -- The new presentation has an explicit total geometry budget. Unknown
      -- oversized provider output fails preparation, never truncates a range or
      -- falls back after any prepared work has already happened.
      if boxes'length >
        MAX_PRESENTATION_BOXES - Natural(item.presentation.boxes.Length) then
        raise Program_Error with "Guiyom.Text_Field.Prepared: geometry budget";
      end if;
      for box of boxes loop
        if box.bounds.width < 0 or else box.bounds.height < 0 then
          raise Program_Error with "Guiyom.Text_Field.Prepared: negative box";
        end if;
        item.presentation.boxes.Append
          (Presentation_Box'(kind => kind, bounds => box.bounds));
      end loop;
    end;
  end append_range;

  procedure prepare_ranges (item : in out Candidate) is
    first : Natural;
    last  : Natural;
    prefix : Natural;
  begin
    if item.cursor /= item.anchor then
      first := displayed_endpoint
        (item, Natural'min (item.cursor, item.anchor), True);
      last := displayed_endpoint
        (item, Natural'max (item.cursor, item.anchor), False);
      append_range
        (item, UTF8_Storage.exact_utf16_offset (item.display_text, first),
         UTF8_Storage.exact_utf16_offset (item.display_text, last),
         Selection_Box);
    end if;
    if item.composing then
      prefix := UTF8_Storage.exact_utf16_offset (item.text, item.replace_start);
      for index in 1 .. item.attribute_count loop
        declare
          attribute : Guiyom.Text_Input.Presentation renames
            item.attributes(index);
        begin
          if attribute.start_offset > attribute.end_offset or else
             attribute.end_offset >
               Guiyom.Text_Input.Offset(length(item.preedit))
          then
            raise Program_Error with
              "Guiyom.Text_Field.Prepared: attribute range";
          end if;
          if attribute.start_offset < attribute.end_offset then
            first := prefix + UTF8_Storage.exact_utf16_offset
              (item.preedit, Natural(attribute.start_offset));
            last := prefix + UTF8_Storage.exact_utf16_offset
              (item.preedit, Natural(attribute.end_offset));
            append_range
              (item, first, last,
               (if attribute.kind = Guiyom.Text_Input.Highlight
                then Preedit_Highlight_Box else Preedit_Underline_Box));
          end if;
        end;
      end loop;
    end if;
  end prepare_ranges;

  procedure prepare_cursor (item : in out Candidate) is
    cursor_byte : constant Natural :=
      (if item.composing then item.replace_start + item.preedit_cursor
       else item.cursor);
    cursor : constant Natural :=
      UTF8_Storage.exact_utf16_offset (item.display_text, cursor_byte);
    at_end : constant Boolean := cursor_byte = length (item.display_text);
    first, last : Natural;
    result : Presentation_Snapshot renames item.presentation.all;
  begin
    if length (item.display_text) > 0 then
      if at_end then
        first := cursor - UTF8_Storage.previous_scalar_utf16_width
          (item.display_text, cursor_byte);
        last := cursor;
      else
        first := cursor;
        last := cursor + UTF8_Storage.scalar_utf16_width_at
          (item.display_text, cursor_byte);
      end if;
      declare
        boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
          item.layout.get_rects_for_range
            (first, last, Guiyom.Text_Layout.Max, Guiyom.Text_Layout.Max);
      begin
        if boxes'length > MAX_PRESENTATION_BOXES then
          raise Program_Error with "Guiyom.Text_Field.Prepared: caret budget";
        end if;
        for box of boxes loop
          if box.bounds.width < 0 or else box.bounds.height < 0 then
            raise Program_Error with
              "Guiyom.Text_Field.Prepared: negative caret";
          end if;
        end loop;
        if boxes'length > 0 then
          result.cursor_offset :=
            (if at_end then Float(boxes(boxes'last).bounds.x) +
               Float(boxes(boxes'last).bounds.width)
             else Float(boxes(boxes'first).bounds.x));
        end if;
      end;
    end if;
  end prepare_cursor;

  procedure arrange_presentation (item : in out Candidate) is
    result : Presentation_Snapshot renames item.presentation.all;
    width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent(item.allocation.width);
    height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent(item.allocation.height);
    padding : constant Guiyom.Extent := horizontal_padding (item.theme);
    total_padding : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (padding, 2);
    visible_width : constant Guiyom.Extent :=
      width - Guiyom.Extent'min (width, total_padding);
    margin : constant Guiyom.Extent :=
      Guiyom.Extent'min (SCROLL_VISIBILITY_MARGIN, visible_width / 2);
    visible_without_margin : constant Guiyom.Extent := visible_width - margin;
    current_scroll : Guiyom.Extent :=
      Guiyom.Widget.to_extent(item.scroll_offset);
    cursor_extent : Guiyom.Extent;
    caret_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (result.extents.height);
    caret_y : constant Guiyom.Extent :=
      (if height > caret_height then (height - caret_height) / 2 else 0);
  begin
    cursor_extent := Guiyom.Widget.to_extent
      (clamped_rounded_coord (result.cursor_offset));
    if visible_width = 0 then
      current_scroll := 0;
    elsif cursor_extent < Guiyom.Widget.saturating_add (current_scroll, margin)
    then
      current_scroll :=
        cursor_extent - Guiyom.Extent'min (cursor_extent, margin);
    elsif cursor_extent > Guiyom.Widget.saturating_add
      (current_scroll, visible_without_margin)
    then
      current_scroll := cursor_extent -
        Guiyom.Extent'min (cursor_extent, visible_without_margin);
    end if;
    result.scroll_offset := Guiyom.Coord(current_scroll);
    result.origin_x := text_origin_x (padding, result.scroll_offset);
    result.cursor_rect :=
      (x => saturating_add_coord
         (result.origin_x, clamped_rounded_coord (result.cursor_offset)),
       y => Guiyom.Coord(caret_y), width => 1, height => caret_height);
  end arrange_presentation;

  procedure prepare (item : in out Candidate) is
    status : Clair.Status.Code;
  begin
    if not item.captured or else item.prepare_attempted or else
       item.settlement_started
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: invalid prepare";
    end if;
    item.prepare_attempted := True;
    -- Allocation is durable before any paragraph acquisition can fail.
    item.presentation := new Presentation_Snapshot
      (has_geometry => item.visible and then not item.measurement_only);
    declare
      result : Presentation_Snapshot renames item.presentation.all;
    begin
      result.theme := item.theme;
      result.theme_revision := item.theme_revision;
      result.scales := item.scales;
      result.border := item.border;
      result.policy := item.policy;
      result.allocation := item.allocation;
      result.visible := item.visible and then not item.measurement_only;
      result.local_visible := item.local_visible;
      result.complete_root_qualified := item.complete_root_qualified;
      result.parent := item.parent;
      result.boundary_input_revision := item.boundary_input_revision;
      result.enabled := item.enabled;
      result.focus_visible := item.focus_visible;
      result.cursor_visible := item.cursor_visible;
      result.show_placeholder := length (item.text) = 0 and then
      not item.composing;
      result.boundary := item.boundary;
      result.generation := item.generation;
      result.input_revision := item.input_revision;
      result.editor_revision := item.editor_revision;
      result.activation_epoch := item.activation_epoch;
      result.factory := item.factory;
      if not item.visible then
        item.prepared := True;
        return;
      end if;
      if item.reused_intrinsic.available then
        -- This is a new owned no-geometry receipt with this capture's metadata.
        -- Only validated numbers cross generations; no paragraph/layout does.
        item.intrinsic_size := item.reused_intrinsic.size;
        result.text_height := item.reused_text_height;
      else
        compose_text (item);
        if item.factory /= null then
          status := item.factory.create_layout (item.layout);
          if status /= Clair.Status.OK or else item.layout = null then
            if status = Clair.Status.OUT_OF_MEMORY and then
            item.layout = null then
              raise Storage_Error with
                "Guiyom.Text_Field.Prepared: main allocation";
            end if;
            raise Program_Error with "Guiyom.Text_Field.Prepared: main creation";
          end if;
          configure_layout (item, item.layout, False);
          status := item.factory.create_layout (item.placeholder_layout);
          if status /= Clair.Status.OK or else item.placeholder_layout = null then
            if status = Clair.Status.OUT_OF_MEMORY and then
               item.placeholder_layout = null
            then
              raise Storage_Error with
                "Guiyom.Text_Field.Prepared: hint allocation";
            end if;
            raise Program_Error with "Guiyom.Text_Field.Prepared: hint creation";
          end if;
          configure_layout (item, item.placeholder_layout, True);
          result.extents := item.layout.get_extents;
          result.placeholder_extents := item.placeholder_layout.get_extents;
          if result.extents.width < 0 or else result.extents.height < 0 or else
             result.placeholder_extents.width < 0 or else
             result.placeholder_extents.height < 0
          then
            raise Program_Error with
              "Guiyom.Text_Field.Prepared: negative extents";
          end if;
          result.text_height := Guiyom.Widget.to_extent
            (Guiyom.Coord'max
               (result.extents.height, result.placeholder_extents.height));
          -- Hidden measurement owns intrinsic typography, never geometry.
          -- Its snapshot has no boxes variant and grants no caret authority.
          if not item.measurement_only then
            prepare_ranges (item);
            prepare_cursor (item);
          end if;
          if result.show_placeholder then
            item.placeholder_layout.retain_paragraph_resource (result.paragraph);
          else
            item.layout.retain_paragraph_resource (result.paragraph);
          end if;
          item.intrinsic_size :=
            (width => PREFERRED_WIDTH,
             height => Guiyom.Widget.saturating_add
               (result.text_height, Guiyom.Widget.saturating_multiply
                  (item.theme.metrics.control_padding_vertical, 2)));
        end if;
      end if;
      item.measurement := Guiyom.Widget.compose_measure_result
        ((minimum => item.intrinsic_size, preferred => item.intrinsic_size),
         item.policy, item.constraints);
      result.intrinsic_value_ready := item.measurement_only and then item.factory /= null;
    end;
    item.prepared := True;
    if not item.staged then
      set_allocation (item, item.allocation);
    end if;
  end prepare;

  procedure require_prepared_unpublished (item : Candidate) is
  begin
    if not item.prepared or else item.published or else
       item.settlement_started or else item.widget = null
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: invalid stage";
    end if;
  end require_prepared_unpublished;

  procedure compose_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    item.prepared := False;
    Guiyom.validate (constraints);
    item.measurement := Guiyom.Widget.compose_measure_result
      ((minimum => item.intrinsic_size, preferred => item.intrinsic_size),
       item.policy, constraints);
    item.prepared := True;
  end compose_measurement;

  procedure prepare_measurement
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if not item.staged or else item.measurement_attempted or else
       item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: measurement stage";
    end if;
    item.measurement_attempted := True;
    compose_measurement (item, constraints);
  end prepare_measurement;

  procedure prepare_publication
    (item : in out Candidate; constraints : Guiyom.Measure_Constraints)
  is
  begin
    require_prepared_unpublished (item);
    if not item.staged or else not item.measurement_attempted or else
       item.publication_attempted or else item.allocation_attempted
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: publication stage";
    end if;
    item.publication_attempted := True;
    compose_measurement (item, constraints);
  end prepare_publication;

  function prepared_measurement (item : Candidate) return Guiyom.Measure_Result is
  begin
    require_prepared_unpublished (item);
    return item.measurement;
  end prepared_measurement;

  procedure set_allocation
    (item : in out Candidate; allocation : Guiyom.Rect)
  is
  begin
    require_prepared_unpublished (item);
    if item.allocation_attempted then
      raise Program_Error with "Guiyom.Text_Field.Prepared: allocation repeated";
    end if;
    if item.measurement_only then
      raise Program_Error with
        "Guiyom.Text_Field.Prepared: hidden measurement allocation";
    end if;
    item.allocation_attempted := True;
    item.prepared := False;
    if allocation.width < 0 or else allocation.height < 0 then
      raise Constraint_Error with "Guiyom.Text_Field.Prepared: negative size";
    end if;
    item.allocation := allocation;
    item.presentation.allocation := allocation;
    if item.visible then
      if allocation.height > Guiyom.Coord(item.presentation.text_height) then
        item.presentation.text_y := Guiyom.Widget.to_extent
          (allocation.height - Guiyom.Coord(item.presentation.text_height)) / 2;
      end if;
      arrange_presentation (item);
    end if;
    item.allocation_ready := True;
    item.prepared := True;
  end set_allocation;

  function inputs_match (item : Candidate) return Boolean is
    self : Object renames item.widget.all;
  begin
    if self.layout_input_revision /= item.input_revision or else
       self.layout_input_revision = Interfaces.Unsigned_64'last or else
       self.editor_revision /= item.editor_revision or else
       self.activation_epoch /= item.activation_epoch or else
       self.is_visible /= item.local_visible or else
       self.enabled /= item.enabled or else
       self.is_focused /= item.focused or else
       self.focus_visible /= item.focus_visible or else
       self.is_cursor_visible /= item.cursor_visible or else
       self.border_policy /= item.border or else
       self.size_policy /= item.policy or else
       self.buffer /= item.text or else
       self.placeholder_text /= item.placeholder or else
       self.preedit_buffer /= item.preedit or else
       self.cursor_index /= item.cursor or else
       self.selection_anchor /= item.anchor or else
       self.is_composing /= item.composing or else
       self.preedit_replace_start /= item.replace_start or else
       self.preedit_replace_end /= item.replace_end or else
       self.preedit_cursor_byte_offset /= item.preedit_cursor or else
       self.preedit_selection_anchor /= item.preedit_anchor or else
       self.preedit_attributes.length /=
         Ada.Containers.Count_Type(item.attribute_count)
    then
      return False;
    end if;
    for index in 1 .. item.attribute_count loop
      if self.preedit_attributes(index) /= item.attributes(index) then
        return False;
      end if;
    end loop;
    return item.published or else self.scroll_offset = item.scroll_offset;
  end inputs_match;

  function is_current_locked (item : Candidate) return Boolean is
    token    : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean := False;
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
    current  : Boolean := False;
    effectively_visible : Boolean;
  begin
    if not item.prepared or else
       (item.visible and then not item.measurement_only and then
        not item.allocation_ready) or else
       item.settlement_started or else
       item.widget = null or else item.parent = null or else
       item.boundary = null
    then
      return False;
    end if;
    Guiyom.Widget.try_acquire_on_boundary
      (item.widget.all, item.boundary, token, acquired);
    if not acquired then return False; end if;
    if item.widget.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive
      or else item.widget.reclaim_requested
    then
      Guiyom.Widget.release (token);
      return False;
    end if;
    begin
      require_layout_ownership_locked (item.widget.all);
      if token.generation = item.generation and then
         item.widget.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
         and then not item.widget.reclaim_requested and then
         item.widget.parent = item.parent and then item.widget.prepared_mode
         and then item.widget.children.is_empty and then
         item.widget.text_layout_factory = item.factory and then
         item.widget.layout_factory = item.factory and then
         item.widget.pending_layout = null and then
         item.widget.pending_placeholder_layout = null and then
         item.widget.pending_layout_factory = null and then inputs_match (item)
         and then
         (if item.complete_root_qualified then
            Guiyom.Widget.prepared_visibility_locked
              (item.widget.all, item.boundary, item.generation,
               Guiyom.Widget.MAX_PREPARED_TREE_NODES, effectively_visible) and then
            (if item.measurement_only then not effectively_visible
             else effectively_visible = item.visible)
          else
            (not item.measurement_only or else
             (Guiyom.Widget.prepared_visibility_locked
                (item.widget.all, item.boundary, item.generation,
                 MAX_PREPARED_ANCESTORS, effectively_visible) and then
              not effectively_visible)))
         and then (not item.published or else
                   prepared_cache_current_locked (item.widget.all))
      then
        item.boundary.all.capture_theme_locked (theme, revision);
        item.boundary.all.capture_scales_locked (scales);
        current := revision = item.theme_revision and then scales = item.scales;
      end if;
      if current and then item.reused_intrinsic.available and then not item.published then
        declare
          value : constant Intrinsic_Value := hidden_intrinsic_value_locked
            (item.widget, item.parent, item.boundary, complete_root_qualified => True);
        begin
          -- A metadata-only replacement or explicit cache revocation can
          -- revoke provenance without changing semantic input revisions.
          current := value.available and then value.size = item.reused_intrinsic.size and then
            item.widget.prepared_presentation.text_height = item.reused_text_height;
        end;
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
    previous_layout : Guiyom.Text_Layout.Layout_Access;
    previous_presentation : Presentation_Access;
  begin
    if not item.prepared or else item.published or else
    item.widget = null or else
       item.presentation = null or else
       (item.visible and then not item.measurement_only and then
        not item.allocation_ready) or else
       item.settlement_started
    then
      raise Program_Error with
        "Guiyom.Text_Field.Prepared: invalid publication";
    end if;
    -- Window has just validated every candidate under this same root boundary.
    -- Only scalar/pointer moves follow; no allocation or external dispatch.
    if item.visible then
      previous_layout := item.widget.layout;
      item.widget.layout := item.layout;
      item.layout := previous_layout;
      previous_layout := item.widget.placeholder_layout;
      item.widget.placeholder_layout := item.placeholder_layout;
      item.placeholder_layout := previous_layout;
      item.widget.measure_result := item.measurement;
      if not item.measurement_only then
        Guiyom.Widget.commit_geometry
          (Guiyom.Widget.Object(item.widget.all), item.allocation);
        item.widget.scroll_offset := item.presentation.scroll_offset;
        item.widget.cursor_rect := item.presentation.cursor_rect;
        item.widget.cursor_size :=
          (Guiyom.Widget.to_extent(item.allocation.width),
           Guiyom.Widget.to_extent(item.allocation.height));
        item.widget.cursor_text_scale_factor := item.scales.text_scale_factor;
        item.widget.cursor_revision := item.editor_revision;
        item.widget.cim_cursor_rect_pending := True;
        item.widget.theme_cache_boundary := item.boundary;
        item.widget.seen_theme_revision := item.theme_revision;
        item.widget.theme_cache_valid := True;
        item.widget.legacy_text_dirty := False;
        if item.widget.transaction_refresh_revision = item.editor_revision then
          item.widget.transaction_derived_revision := item.editor_revision;
        end if;
      end if;
    end if;
    previous_presentation := item.widget.prepared_presentation;
    item.widget.prepared_presentation := item.presentation;
    item.presentation := previous_presentation;
    item.widget.prepared_mode := True;
    item.widget.prepared_cache_valid := True;
    item.published := True;
  end publish_locked;

  function cache_current_locked (self : not null Text_Field_Access)
  return Boolean is
  begin
    return prepared_cache_current_locked (self.all);
  end cache_current_locked;

  function geometry_cache_current_locked
    (self : not null Text_Field_Access;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     published_root_revision : not null access constant Interfaces.Unsigned_64)
    return Boolean
  is
  begin
    return prepared_cache_current_locked
      (self.all, expected_boundary, published_root_revision);
  end geometry_cache_current_locked;

  procedure complete_publication (item : in out Candidate) is
  begin
    if not item.published or else item.completion_attempted or else
       item.settlement_started or else item.widget = null
    then
      raise Program_Error with "Guiyom.Text_Field.Prepared: invalid completion";
    end if;
    item.completion_attempted := True;
    -- is_current_locked obtains/releases its own exact-boundary frame. The
    -- native flush also revalidates current geometry when acquiring its frame,
    -- so a mutation between these checks cannot deliver an old rectangle.
    if item.visible and then not item.measurement_only and then
      is_current_locked (item)
    then
      flush_cursor_rect_to_cim (item.widget.all);
    end if;
  end complete_publication;

  procedure settle (item : in out Candidate) is
    first_failure : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.save_occurrence (first_failure, failure);
        failed := True;
      end if;
    end remember;
  begin
    item.settlement_started := True;
    if not item.presentation_release_attempted then
      item.presentation_release_attempted := True;
      item.presentation_release_failed := True;
      begin
        release_presentation (item.presentation);
        item.presentation_release_failed := False;
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if not item.layout_release_attempted then
      item.layout_release_attempted := True;
      item.layout_release_failed := True;
      begin
        destroy_layout (item.factory, item.layout);
        item.layout_release_failed := False;
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if not item.placeholder_release_attempted then
      item.placeholder_release_attempted := True;
      item.placeholder_release_failed := True;
      begin
        destroy_layout (item.factory, item.placeholder_layout);
        item.placeholder_release_failed := False;
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if not item.presentation_release_failed and then
       not item.layout_release_failed and then
       not item.placeholder_release_failed and then
       not item.hold_release_attempted
    then
      item.hold_release_attempted := True;
      if item.widget /= null then
        item.hold_release_failed := True;
        begin
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(item.widget));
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
      raise Program_Error with
        "Guiyom.Text_Field.Prepared: cleanup quarantined";
    end if;
    item.factory := null;
  end settle;

  function is_settled (item : Candidate) return Boolean is
  begin
    return item.widget = null and then item.presentation = null and then
      item.layout = null and then item.placeholder_layout = null and then
      not item.presentation_release_failed and then
      not item.layout_release_failed
      and then not item.placeholder_release_failed and then
      not item.hold_release_failed;
  end is_settled;

  procedure dispose (item : in out Candidate_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Candidate, Candidate_Access);
  begin
    if item /= null and then not is_settled (item.all) then
      raise Program_Error with
        "Guiyom.Text_Field.Prepared: candidate still owns";
    end if;
    free (item);
  end dispose;

end Guiyom.Widget.Text_Field.Prepared;
