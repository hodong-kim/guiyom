-- ============================================================================
-- guiyom-widget-text_field.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom.Protocol.Widget_Lifecycle;
with Interfaces.C.Strings;
with Guiyom.Widget.Validated_UTF8_Storage;
with System.Address_To_Access_Conversions;
with System;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Clair.Log;

package body Guiyom.Widget.Text_Field is

  package UTF8_Storage renames Guiyom.Widget.Validated_UTF8_Storage;

  use Ada.Strings.Unbounded;
  use type Clair.Status.Code;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Interfaces.Unsigned_64;
  use type Interfaces.C.unsigned;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Text_Input.Presentation_Kind;
  use type Guiyom.Events.Input_Model_Id;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Cim.CimPreedit_Access;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Cim.C.Text.Status;
  use type Interfaces.C.Strings.chars_ptr;

  PREFERRED_WIDTH : constant Guiyom.Extent := 160;
  SCROLL_VISIBILITY_MARGIN : constant Guiyom.Extent := 2;
  IME_CURSOR_RECT_WIDTH : constant Interfaces.C.unsigned := 2;
  CARET_MINIMUM_PHYSICAL_WIDTH : constant Float := 1.0;

  function horizontal_padding (theme : Guiyom.Theme.Definition)
  return Guiyom.Extent is
  begin
    return theme.metrics.control_padding_horizontal;
  end horizontal_padding;

  function clamped_radius
    (requested : Guiyom.Extent;
     width     : Guiyom.Extent;
     height    : Guiyom.Extent) return Guiyom.Extent
  is
    limit : constant Guiyom.Extent :=
      Guiyom.Extent'min (width, height) / 2;
  begin
    return Guiyom.Extent'min (requested, limit);
  end clamped_radius;

  function saturating_add_coord
    (left  : Guiyom.Coord;
     right : Guiyom.Coord) return Guiyom.Coord is
  begin
    if right > 0 and then left > Guiyom.Coord'last - right then
      return Guiyom.Coord'last;
    elsif right < 0 and then left < Guiyom.Coord'first - right then
      return Guiyom.Coord'first;
    end if;

    return left + right;
  end saturating_add_coord;

  function saturating_subtract_coord
    (left  : Guiyom.Coord;
     right : Guiyom.Coord) return Guiyom.Coord is
  begin
    if right > 0 and then left < Guiyom.Coord'first + right then
      return Guiyom.Coord'first;
    elsif right < 0 and then left > Guiyom.Coord'last + right then
      return Guiyom.Coord'last;
    end if;

    return left - right;
  end saturating_subtract_coord;

  function clamped_rounded_coord (value : Float) return Guiyom.Coord is
  begin
    if value <= Float(Guiyom.Coord'first) then
      return Guiyom.Coord'first;
    elsif value >= Float(Guiyom.Coord'last) then
      return Guiyom.Coord'last;
    else
      return Guiyom.Coord(Float'rounding (value));
    end if;
  end clamped_rounded_coord;

  function clamped_c_int (value : Guiyom.Coord) return Interfaces.C.int is
  begin
    if value < Guiyom.Coord(Interfaces.C.int'first) then
      return Interfaces.C.int'first;
    elsif value > Guiyom.Coord(Interfaces.C.int'last) then
      return Interfaces.C.int'last;
    end if;

    return Interfaces.C.int(value);
  end clamped_c_int;

  function clamped_c_unsigned (value : Guiyom.Physical_Extent)
  return Interfaces.C.unsigned is
  begin
    if value >
       Guiyom.Physical_Extent(Interfaces.C.unsigned'last)
    then
      return Interfaces.C.unsigned'last;
    end if;

    return Interfaces.C.unsigned(value);
  end clamped_c_unsigned;

  function text_origin_x
    (padding       : Guiyom.Extent;
     scroll_offset : Guiyom.Coord) return Guiyom.Coord is
  begin
    return saturating_subtract_coord (Guiyom.Coord(padding), scroll_offset);
  end text_origin_x;

  procedure require_valid_utf8 (text : String) is
  begin
    if Clair.Unicode.UTF8.validate (text) /= Clair.Status.OK then
      raise Constraint_Error with
        "Guiyom.Widget.Text_Field: invalid UTF-8 text";
    end if;
  end require_valid_utf8;

  function exact_utf16_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural
  renames UTF8_Storage.exact_utf16_offset;

  function next_scalar_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural
  renames UTF8_Storage.next_offset;

  function previous_scalar_offset
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural
  renames UTF8_Storage.previous_offset;

  function utf16_length (data : Ada.Strings.Unbounded.Unbounded_String)
  return Natural is
  begin
    return exact_utf16_offset (data, length (data));
  end utf16_length;

  function byte_offset_from_character_index
    (text            : String;
     character_index : Natural)
  return Natural
  is
    byte_offset : Natural := 0;
    next        : Natural;
    remaining   : Natural := character_index;
    status      : Clair.Status.Code;
  begin
    require_valid_utf8 (text);

    while remaining > 0 loop
      if byte_offset = text'length then
        raise Constraint_Error with
          "Guiyom.Widget.Text_Field: preedit cursor is out of range";
      end if;

      status := Clair.Unicode.UTF8.next_byte_offset (text, byte_offset, next);
      if status /= Clair.Status.OK or else next <= byte_offset then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: validated UTF-8 cursor mapping failed";
      end if;

      byte_offset := next;
      remaining   := remaining - 1;
    end loop;

    return byte_offset;
  end byte_offset_from_character_index;

  function byte_offset_from_utf16_offset
    (data         : Ada.Strings.Unbounded.Unbounded_String;
     utf16_offset : Natural)
  return Natural
  is
    mapping : constant UTF8_Storage.Offset_Mapping :=
      UTF8_Storage.utf16_offset_to_byte_offsets (data, utf16_offset);
  begin
    return mapping.upper;
  end byte_offset_from_utf16_offset;

  procedure destroy_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access)
  is
    status : Clair.Status.Code;
  begin
    if layout = null then
      return;
    end if;

    if factory = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: layout has no owning factory";
    end if;

    status := factory.destroy_layout (layout);
    if status /= Clair.Status.OK or else layout /= null then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: layout destruction failed";
    end if;
  end destroy_layout;

  procedure destroy_owned_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access;
     failed  : not null access Boolean) is
  begin
    if failed.all then
      raise Program_Error with
        "Guiyom.Text_Field: ambiguous layout cleanup cannot be retried";
    end if;
    -- Mutate the actual owner's flag, not a by-copy scalar formal.
    -- Claim before dispatch so reentry and exceptional return retain it.
    failed.all := True;
    destroy_layout (factory, layout);
    failed.all := False;
  end destroy_owned_layout;

  procedure require_layout_ownership_locked (self : Object) is
  begin
    if self.layout_cleanup_failed or else self.placeholder_cleanup_failed or else
       self.pending_layout_cleanup_failed or else
       self.pending_placeholder_cleanup_failed or else
       (self.prepared_presentation /= null and then
        self.prepared_presentation.paragraph_release_failed)
    then
      raise Program_Error with
        "Guiyom.Text_Field: presentation ownership is quarantined";
    end if;
  end require_layout_ownership_locked;

  -- Ordinary presentation access requires live logical admission. Teardown
  -- binding and final settlement use the ownership-only check instead.
  procedure require_live_presentation_locked (self : Object) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      raise Program_Error with
        "Guiyom.Text_Field: presentation access after logical retirement";
    end if;
    require_layout_ownership_locked (self);
  end require_live_presentation_locked;

  procedure release_presentation (value : in out Presentation_Access) is
    procedure free is new Ada.Unchecked_Deallocation
      (Presentation_Snapshot, Presentation_Access);
  begin
    if value = null then return; end if;
    if value.paragraph_release_attempted then
      raise Program_Error with
        "Guiyom.Text_Field: presentation release cannot be retried";
    end if;
    value.paragraph_release_attempted := True;
    value.paragraph_release_failed := True;
    Guiyom.Render_Resources.clear (value.paragraph);
    value.paragraph_release_failed := False;
    free (value);
  end release_presentation;

  -- Preserve the existing four-intermediate-ancestor Field admission scope.
  -- Standalone caret/draw observation still checks the complete current chain.
  function prepared_ancestors_current_locked
    (self : Object; value : not null Presentation_Access) return Boolean
  is
    visible : Boolean;
  begin
    return Guiyom.Widget.prepared_visibility_locked
      (self, value.boundary, value.generation,
       maximum_ancestors =>
         (if value.complete_root_qualified
          then Guiyom.Widget.MAX_PREPARED_TREE_NODES
          else MAX_PREPARED_ANCESTORS),
       visible => visible) and then
      visible = value.visible;
  end prepared_ancestors_current_locked;

  function prepared_cache_current_locked
    (self : in out Object;
     geometry_boundary : Guiyom.Widget.Widget_Access := null;
     published_root_revision : access constant Interfaces.Unsigned_64 := null)
  return Boolean
  is
    value : constant Presentation_Access := self.prepared_presentation;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    -- Every caller holds the exact LCBS continuously. Read its protected
    -- scalars directly; public getters would reacquire the same full lease.
    if not self.prepared_mode or else not self.prepared_cache_valid or else
       value = null or else
       self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested or else value.boundary = null or else
       self.cached_lock_target /= value.boundary or else
       self.cached_lock_generation /= value.generation or else
       self.layout_input_revision = Interfaces.Unsigned_64'last or else
       self.layout_input_revision /= value.input_revision or else
       self.editor_revision /= value.editor_revision or else
       self.activation_epoch /= value.activation_epoch or else
       self.is_visible /= value.local_visible or else
       self.enabled /= value.enabled or else
       self.focus_visible /= value.focus_visible or else
       self.is_cursor_visible /= value.cursor_visible or else
       self.border_policy /= value.border or else
       self.size_policy /= value.policy or else
       self.text_layout_factory /= value.factory or else
       self.layout_factory /= value.factory or else
       self.parent /= value.parent or else
       (if published_root_revision = null then
          value.boundary.layout_input_revision /= value.boundary_input_revision
        else
          geometry_boundary = null or else value.boundary /= geometry_boundary or else
          value.boundary.layout_input_revision = Interfaces.Unsigned_64'Last or else
          published_root_revision.all = Interfaces.Unsigned_64'Last or else
          value.boundary_input_revision /= published_root_revision.all) or else
       not self.children.is_empty or else
       self.pending_layout /= null or else
       self.pending_placeholder_layout /= null or else
       self.pending_layout_factory /= null or else
       (value.visible and then
        (self.x /= value.allocation.x or else self.y /= value.allocation.y or else
         self.width /= value.allocation.width or else
         self.height /= value.allocation.height))
    then
      return False;
    end if;
    if not prepared_ancestors_current_locked (self, value) then
      return False;
    end if;
    require_layout_ownership_locked (self);
    value.boundary.all.capture_theme_locked (theme, revision);
    value.boundary.all.capture_scales_locked (scales);
    return revision = value.theme_revision and then scales = value.scales;
  end prepared_cache_current_locked;

  procedure leave_prepared_mode_locked (self : in out Object) is
  begin
    require_live_presentation_locked (self);
    if self.prepared_mode then
      Guiyom.Widget.advance_layout_revision_locked (self);
      self.prepared_mode := False;
      self.prepared_cache_valid := False;
      self.legacy_text_dirty := True;
      self.theme_cache_valid := False;
      self.cursor_revision := Guiyom.Text_Input.NO_REVISION;
    end if;
  end leave_prepared_mode_locked;


  function prefix_through
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural) return String is
  begin
    if byte_offset = 0 then
      return "";
    end if;

    return slice (data, 1, byte_offset);
  end prefix_through;

  function suffix_after
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural) return String
  is
    data_length : constant Natural := length (data);
  begin
    if byte_offset = data_length then
      return "";
    end if;

    return slice (data, byte_offset + 1, data_length);
  end suffix_after;

  function composed_text (self : Object) return String is
  begin
    if not self.is_composing then
      return to_string (self.buffer);
    end if;

    return prefix_through (self.buffer, self.preedit_replace_start) &
      to_string (self.preedit_buffer) &
      suffix_after (self.buffer, self.preedit_replace_end);
  end composed_text;

  procedure advance_editor_revision (self : in out Object) is
  begin
    if self.editor_revision = Guiyom.Text_Input.Revision'last then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: editor revision exhausted";
    end if;

    Guiyom.Widget.advance_layout_revision_locked (self);
    self.prepared_cache_valid := False;
    self.cursor_revision := Guiyom.Text_Input.NO_REVISION;
    self.editor_revision := self.editor_revision + 1;
  end advance_editor_revision;

  procedure require_editor_revision_capacity (self : Object) is
  begin
    require_live_presentation_locked (self);
    if self.editor_revision = Guiyom.Text_Input.Revision'last then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: editor revision exhausted";
    end if;
  end require_editor_revision_capacity;

  function next_activation_epoch (current : Guiyom.Text_Input.Activation_Epoch)
     return Guiyom.Text_Input.Activation_Epoch is
  begin
    if current = Guiyom.Text_Input.Activation_Epoch'last then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: activation epoch exhausted";
    end if;

    return current + 1;
  end next_activation_epoch;

  procedure destroy_pending_layouts (self : in out Object)
  is
    first_failure  : Ada.Exceptions.Exception_Occurrence;
    cleanup_failed : Boolean := False;

    procedure remember_failure (failure : Ada.Exceptions.Exception_Occurrence)
    is
    begin
      if not cleanup_failed then
        Ada.Exceptions.save_occurrence (first_failure, failure);
        cleanup_failed := True;
      end if;
    end remember_failure;
  begin
    if self.pending_layout = null and then
       self.pending_placeholder_layout = null and then
       not self.pending_layout_cleanup_failed and then
       not self.pending_placeholder_cleanup_failed
    then
      self.pending_layout_factory := null;
      return;
    end if;

    if self.pending_layout_factory = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: pending layouts have no owning factory";
    end if;

    begin
      destroy_owned_layout
        (self.pending_layout_factory, self.pending_placeholder_layout,
         self.pending_placeholder_cleanup_failed'Access);
    exception
      when failure : others =>
        remember_failure (failure);
    end;

    begin
      destroy_owned_layout
        (self.pending_layout_factory, self.pending_layout,
         self.pending_layout_cleanup_failed'Access);
    exception
      when failure : others =>
        remember_failure (failure);
    end;

    if self.pending_layout = null and then
       self.pending_placeholder_layout = null and then
       not self.pending_layout_cleanup_failed and then
       not self.pending_placeholder_cleanup_failed
    then
      self.pending_layout_factory := null;
    end if;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  end destroy_pending_layouts;

  procedure stage_configured_layout
    (self        : in out Object;
     factory     : Guiyom.Text_Layout_Factory.Factory_Access;
     placeholder : Boolean;
     theme       : Guiyom.Theme.Definition;
     font        : Guiyom.Fonts.Description)
  is
    layout : Guiyom.Text_Layout.Layout_Access := null;
    status : Clair.Status.Code;
  begin
    if factory = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: null text layout factory";
    end if;

    if self.pending_layout_factory = null then
      self.pending_layout_factory := factory;
    elsif self.pending_layout_factory /= factory then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: pending layout factory mismatch";
    end if;

    if placeholder then
      if self.pending_placeholder_layout /= null then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: pending placeholder is not empty";
      end if;
      status := factory.create_layout (self.pending_placeholder_layout);
      layout := self.pending_placeholder_layout;
    else
      if self.pending_layout /= null then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: pending layout is not empty";
      end if;
      status := factory.create_layout (self.pending_layout);
      layout := self.pending_layout;
    end if;

    if status /= Clair.Status.OK or else layout = null then
      if self.pending_layout = null and then
         self.pending_placeholder_layout = null
      then
        self.pending_layout_factory := null;
      end if;
      raise Program_Error with
        "Guiyom.Widget.Text_Field: text layout creation failed";
    end if;

    layout.set_font_description (font);
    if placeholder then
      layout.set_text (to_string (self.placeholder_text));
      layout.set_text_color
        (theme.palette.Text_Muted);
    else
      layout.set_text (composed_text (self));
      layout.set_text_color
        (theme.palette.Text);
    end if;
  end stage_configured_layout;

  procedure commit_pending_layouts
    (self     : in out Object;
     expected : Guiyom.Text_Layout_Factory.Factory_Access) is
  begin
    if self.layout /= null or else
       self.placeholder_layout /= null or else
       self.pending_layout = null or else
       self.pending_placeholder_layout = null or else
       self.pending_layout_factory = null or else
       self.pending_layout_factory /= expected
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: invalid pending layout commit";
    end if;

    self.layout                     := self.pending_layout;
    self.placeholder_layout         := self.pending_placeholder_layout;
    self.layout_factory             := self.pending_layout_factory;
    self.pending_layout             := null;
    self.pending_placeholder_layout := null;
    self.pending_layout_factory     := null;
  end commit_pending_layouts;

  procedure synchronize_theme_cache
    (self  : in out Object;
     theme : out Guiyom.Theme.Definition)
  is
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
    font     : Guiyom.Fonts.Description;
    boundary : Guiyom.Widget.Widget_Access;
    token    : Guiyom.Widget.Lock_Token;
    rebuild  : Boolean := False;
  begin
    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      if self.prepared_mode then
        token.target.all.capture_theme_locked (theme, revision);
        Guiyom.Widget.release (token);
        return;
      end if;
      -- Candidate cleanup is a bounded Widget-owned obligation.  Complete it
      -- before admitting another rebuild or returning a cached observation.
      destroy_pending_layouts (self);

      boundary := token.target;
      if boundary = null then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: Theme observation has no LCBS boundary";
      end if;

      boundary.all.capture_theme_locked (theme, revision);
      boundary.all.capture_scales_locked (scales);
      font := Guiyom.Fonts.scale_description
        (theme.typography.default_font, scales.text_scale_factor);

      if not self.legacy_text_dirty and then self.theme_cache_valid and then
         self.theme_cache_boundary = boundary and then
         self.seen_theme_revision = revision and then
         ((self.layout_factory = null and then
           self.layout = null and then self.placeholder_layout = null) or else
          (self.layout_factory /= null and then
           self.layout /= null and then self.placeholder_layout /= null and then
           self.layout.get_font_description = font and then
           self.placeholder_layout.get_font_description = font))
      then
        Guiyom.Widget.release (token);
        return;
      end if;

      self.cursor_revision := Guiyom.Text_Input.NO_REVISION;

      if (self.layout /= null or else self.placeholder_layout /= null) and then
         self.layout_factory = null
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: cached layout has no owning factory";
      end if;

      rebuild :=
        self.layout_factory /= null and then
        (self.legacy_text_dirty or else
         self.layout = null or else self.placeholder_layout = null or else
         self.layout.get_font_description /= font or else
         self.placeholder_layout.get_font_description /= font);

      if rebuild then
        begin
          stage_configured_layout
            (self, self.layout_factory, placeholder => False,
             theme => theme, font => font);
          stage_configured_layout
            (self, self.layout_factory, placeholder => True,
             theme => theme, font => font);

          -- Destroy through the active ownership slots.  Each successful
          -- destroy nulls exactly that slot; a failure leaves the live layout
          -- reachable in sticky cleanup quarantine instead of stranding a local copy.
          destroy_owned_layout
            (self.layout_factory, self.placeholder_layout,
             self.placeholder_cleanup_failed'Access);
          destroy_owned_layout
            (self.layout_factory, self.layout, self.layout_cleanup_failed'Access);
          commit_pending_layouts (self, self.layout_factory);
        exception
          when failure : others =>
            begin
              destroy_pending_layouts (self);
            exception
              when others =>
                null;
            end;
            Ada.Exceptions.reraise_occurrence (failure);
        end;
      else
        if self.layout /= null and then
           self.layout.get_text_color /=
              (theme.palette.Text)
        then
          self.layout.set_text_color
            (theme.palette.Text);
        end if;

        if self.placeholder_layout /= null and then
           self.placeholder_layout.get_text_color /=
              (theme.palette.Text_Muted)
        then
          self.placeholder_layout.set_text_color
            (theme.palette.Text_Muted);
        end if;
      end if;

      self.theme_cache_boundary := boundary;
      self.seen_theme_revision  := revision;
      self.theme_cache_valid    := True;
      self.legacy_text_dirty := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end synchronize_theme_cache;

  overriding procedure invalidate_theme_cache_locked (self : in out Object) is
  begin
    self.theme_cache_valid    := False;
    self.theme_cache_boundary := null;
    self.prepared_cache_valid := False;
  end invalidate_theme_cache_locked;

  -------------------------------------------------------------------------
  -- CIM Callback Bridging
  -------------------------------------------------------------------------
  package Text_Field_Conversions is new
    System.Address_To_Access_Conversions
      (Object'class);

  function to_text_field (value : System.Address) return Text_Field_Access is
  begin
    return Text_Field_Access(Text_Field_Conversions.to_pointer (value));
  end to_text_field;

  function to_system_address (self : Text_Field_Access) return System.Address is
  begin
    return Text_Field_Conversions.to_address
      (Text_Field_Conversions.Object_Pointer (self));
  end to_system_address;

  procedure apply_cim_text_transaction
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status)
  is
    owned_transaction : Guiyom.Text_Input.Transaction;
    text_status       : Guiyom.Text_Input.Status;
  begin
    status := Guiyom.Widget.Text_Input_Cim.copy_transaction
      (transaction, owned_transaction);
    if status /= Cim.C.Text.Ok then
      return;
    end if;

    self.apply_text_transaction (owned_transaction, text_status);
    status := Guiyom.Widget.Text_Input_Cim.to_cim_text_status (text_status);
  exception
    when Storage_Error =>
      status := Cim.C.Text.Allocation_Failed;
  end apply_cim_text_transaction;

  procedure capture_cim_text_snapshot
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status)
  is
    owned_snapshot : Guiyom.Text_Input.Snapshot;
    text_status    : Guiyom.Text_Input.Status;
  begin
    self.capture_text_snapshot (owned_snapshot, text_status);
    if text_status /= Guiyom.Text_Input.Applied then
      status := Guiyom.Widget.Text_Input_Cim.to_cim_text_status (text_status);
      return;
    end if;

    Guiyom.Widget.Text_Input_Cim.publish_snapshot
      (self.cim_context, owned_snapshot, snapshot, status);
  exception
    when Storage_Error =>
      status := Cim.C.Text.Allocation_Failed;
  end capture_cim_text_snapshot;

  function cb_apply_text_transaction
    (ic          : Cim.CimIcHandle;
     transaction : Cim.C.Text.Transaction_Access;
     user_data   : System.Address)
  return Cim.C.Text.Status
  with convention => c;

  function cb_apply_text_transaction
    (ic          : Cim.CimIcHandle;
     transaction : Cim.C.Text.Transaction_Access;
     user_data   : System.Address)
  return Cim.C.Text.Status
  is
    tf     : constant Text_Field_Access := to_text_field (user_data);
    status : Cim.C.Text.Status;
    pragma unreferenced (ic);
  begin
    if tf = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    tf.apply_cim_text_transaction (transaction, status);
    return status;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
    when e : others =>
      Clair.Log.error
        ("Guiyom: exception in Cim text transaction callback - " &
         Ada.Exceptions.Exception_Information (e));
      return Cim.C.Text.Internal_Error;
  end cb_apply_text_transaction;

  function cb_capture_text_snapshot
    (ic        : Cim.CimIcHandle;
     snapshot  : Cim.C.Text.Snapshot_Access;
     user_data : System.Address)
  return Cim.C.Text.Status
  with convention => c;

  function cb_capture_text_snapshot
    (ic        : Cim.CimIcHandle;
     snapshot  : Cim.C.Text.Snapshot_Access;
     user_data : System.Address)
  return Cim.C.Text.Status
  is
    tf     : constant Text_Field_Access := to_text_field (user_data);
    status : Cim.C.Text.Status;
    pragma unreferenced (ic);
  begin
    if tf = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    tf.capture_cim_text_snapshot (snapshot, status);
    return status;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
    when e : others =>
      Clair.Log.error
        ("Guiyom: exception in Cim text snapshot callback - " &
         Ada.Exceptions.Exception_Information (e));
      return Cim.C.Text.Internal_Error;
  end cb_capture_text_snapshot;

  CIM_TEXT_CB : aliased constant Cim.C.Text.Callbacks :=
    (apply_transaction => cb_apply_text_transaction'access,
     capture_snapshot  => cb_capture_text_snapshot'access,
     reserved          => [others => System.NULL_ADDRESS]);

  procedure begin_legacy_text_callback
    (self     : in out Object;
     token    : in out Guiyom.Widget.Lock_Token;
     admitted : out Boolean)
  is
    acquired : Boolean := False;
  begin
    admitted := False;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;

    if self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION then
      Guiyom.Widget.release (token);
      return;
    end if;

    admitted := True;
  end begin_legacy_text_callback;

  procedure cb_commit
    (ic        : Cim.CimIcHandle;
     text      : Interfaces.C.Strings.chars_ptr;
     user_data : System.Address)
  with convention => c;

  procedure cb_commit
    (ic        : Cim.CimIcHandle;
     text      : Interfaces.C.Strings.chars_ptr;
     user_data : System.Address)
  is
    tf : constant Text_Field_Access := to_text_field (user_data);
    pragma unreferenced (ic);
  begin
    if tf = null or else text = Interfaces.C.Strings.Null_Ptr then
      return;
    end if;

    declare
      owned_text : constant String := Interfaces.C.Strings.Value (text);
      token      : Guiyom.Widget.Lock_Token;
      admitted   : Boolean := False;
    begin
      begin_legacy_text_callback (tf.all, token, admitted);
      if not admitted then
        return;
      end if;

      begin
        tf.commit_text (owned_text);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end;
  exception
    when e : others =>
      Clair.Log.error
        ("Guiyom: exception in legacy Cim commit callback - " &
         Ada.Exceptions.Exception_Information (e));
  end cb_commit;

  procedure cb_preedit_changed
    (ic        : Cim.CimIcHandle;
     preedit   : Cim.CimPreedit_Access;
     user_data : System.Address)
  with convention => c;

  procedure cb_preedit_changed
    (ic        : Cim.CimIcHandle;
     preedit   : Cim.CimPreedit_Access;
     user_data : System.Address)
  is
    tf : constant Text_Field_Access := to_text_field (user_data);
    pragma unreferenced (ic);
  begin
    if tf = null then
      return;
    end if;

    if preedit = null or else
       preedit.text = Interfaces.C.Strings.Null_Ptr
    then
      declare
        token    : Guiyom.Widget.Lock_Token;
        admitted : Boolean := False;
      begin
        begin_legacy_text_callback (tf.all, token, admitted);
        if admitted then
          begin
            tf.clear_preedit;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end if;
      end;
      return;
    end if;

    declare
      owned_text : constant String :=
        Interfaces.C.Strings.Value (preedit.text);
      cursor     : constant Natural := Natural(preedit.cursor_pos);
      token      : Guiyom.Widget.Lock_Token;
      admitted   : Boolean := False;
    begin
      begin_legacy_text_callback (tf.all, token, admitted);
      if not admitted then
        return;
      end if;

      begin
        tf.update_preedit (owned_text, cursor);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end;
  exception
    when e : others =>
      Clair.Log.error
        ("Guiyom: exception in legacy Cim preedit callback - " &
         Ada.Exceptions.Exception_Information (e));
  end cb_preedit_changed;

  procedure cb_preedit_end
    (ic        : Cim.CimIcHandle;
     user_data : System.Address)
  with convention => c;

  procedure cb_preedit_end
    (ic        : Cim.CimIcHandle;
     user_data : System.Address)
  is
    tf : constant Text_Field_Access := to_text_field (user_data);
    token    : Guiyom.Widget.Lock_Token;
    admitted : Boolean := False;
    pragma unreferenced (ic);
  begin
    if tf = null then
      return;
    end if;

    begin_legacy_text_callback (tf.all, token, admitted);
    if not admitted then
      return;
    end if;

    begin
      tf.clear_preedit;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  exception
    when e : others =>
      Clair.Log.error
        ("Guiyom: exception in legacy Cim preedit-end callback - " &
         Ada.Exceptions.Exception_Information (e));
  end cb_preedit_end;

  -- Static VTable for CIM
  CIM_CB : aliased constant Cim.CimCallbacks :=
    (commit             => cb_commit'access,
     preedit_changed    => cb_preedit_changed'access,
     preedit_end        => cb_preedit_end'access,
     preedit_start      => null,
     get_surround       => null,
     delete_surround    => null,
     candidate_show     => null,
     candidate_hide     => null,
     candidate_changed  => null,
     candidate_selected => null,
     reserved           => [others => System.NULL_ADDRESS]);

  -------------------------------------------------------------------------
  -- Lifecycle and Memory Management
  -------------------------------------------------------------------------

  function generated_text_handler
    (target : Guiyom.Widget.Widget_Access;
     text   : String) return Boolean;

  procedure text_snapshot_handler
    (target   : Guiyom.Widget.Widget_Access;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status);

  procedure text_transaction_handler
    (target      : Guiyom.Widget.Widget_Access;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status);

  function text_input_focus_handler
    (target              : Guiyom.Widget.Widget_Access;
     owner_boundary      : Guiyom.Widget.Widget_Access;
     action              : Guiyom.Widget.Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch;

  function create
    (initial_text : String := "";
     factory : Guiyom.Text_Layout_Factory.Factory_Access := null)
  return Text_Field_Access
  is
    self   : Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access;
  begin
    require_valid_utf8 (initial_text);

    self                          := new Object;
    self.generated_text_handler   := generated_text_handler'access;
    self.text_snapshot_handler    := text_snapshot_handler'access;
    self.text_transaction_handler := text_transaction_handler'access;
    self.text_input_focus_handler := text_input_focus_handler'access;
    self.buffer                   := to_unbounded_string (initial_text);
    self.cursor_index             := initial_text'length;
    self.selection_anchor         := self.cursor_index;

    self.set_focusable (True);
    self.set_visible (True);

    if factory /= null then
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(self.all), factory);
    end if;

    self.rebuild_layout;

    Guiyom.Widget.Text_Input_Cim.initialize
      (self.cim_context,
       CIM_CB'access,
       CIM_TEXT_CB'access,
       to_system_address (self));

    return self;
  exception
    when others =>
      if self /= null then
        widget := Guiyom.Widget.Widget_Access(self);
        Guiyom.Widget.destroy (widget);
      end if;
      raise;
  end create;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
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
    -- Logical retirement already excludes ordinary users. These actual owning
    -- slots stay durable through every independent cleanup attempt.
    Guiyom.Widget.Text_Input_Cim.close_admission (self.cim_context);
    Guiyom.Widget.Text_Input_Cim.destroy (self.cim_context);
    self.cim_provider_state := Guiyom.Widget.Provider_Unreserved;
    self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
    self.cim_cursor_rect_pending := False;
    self.prepared_cache_valid := False;
    begin
      release_presentation (self.prepared_presentation);
    exception
      when failure : others => remember (failure);
    end;
    begin
      destroy_pending_layouts (self);
    exception
      when failure : others => remember (failure);
    end;
    begin
      destroy_owned_layout
        (self.layout_factory, self.placeholder_layout,
         self.placeholder_cleanup_failed'Access);
    exception
      when failure : others => remember (failure);
    end;
    begin
      destroy_owned_layout
        (self.layout_factory, self.layout, self.layout_cleanup_failed'Access);
    exception
      when failure : others => remember (failure);
    end;
    if failed then Ada.Exceptions.reraise_occurrence (first_failure); end if;
    self.layout_factory := null;
  end on_finalize_owned_resources;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access) is
  begin
    require_layout_ownership_locked (self);
    self.prepared_cache_valid := False;
    self.prepared_mode := False;
    release_presentation (self.prepared_presentation);
    if (self.layout /= null or else self.placeholder_layout /= null) and then
       previous /= self.layout_factory
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: text layout factory ownership mismatch";
    end if;

    -- Resolve a retained candidate from an earlier failed rollback before
    -- creating another pair.  The pending factory is the exact creator.
    destroy_pending_layouts (self);

    if current /= null then
      begin
        declare
          theme  : constant Guiyom.Theme.Definition := self.get_theme;
          scales : constant Guiyom.Scale_Set := self.get_scales;
          font   : constant Guiyom.Fonts.Description :=
            Guiyom.Fonts.scale_description
              (theme.typography.default_font, scales.text_scale_factor);
        begin
          stage_configured_layout
            (self, current, placeholder => False,
             theme => theme, font => font);
          stage_configured_layout
            (self, current, placeholder => True,
             theme => theme, font => font);
        end;
      exception
        when failure : others =>
          begin
            destroy_pending_layouts (self);
          exception
            when others =>
              null;
          end;
          Ada.Exceptions.reraise_occurrence (failure);
      end;
    end if;

    begin
      -- Mutate the actual ownership slots.  If the second destroy fails after
      -- the first succeeds, only the successfully consumed slot is null and
      -- no dangling pointer remains published by the Widget.
      destroy_owned_layout
            (self.layout_factory, self.placeholder_layout,
             self.placeholder_cleanup_failed'Access);
      destroy_owned_layout
            (self.layout_factory, self.layout, self.layout_cleanup_failed'Access);
    exception
      when failure : others =>
        begin
          destroy_pending_layouts (self);
        exception
          when others =>
            null;
        end;
        Ada.Exceptions.reraise_occurrence (failure);
    end;

    if current = null then
      self.layout_factory := null;
    else
      commit_pending_layouts (self, current);
    end if;
    self.theme_cache_valid := False;
    self.legacy_text_dirty := False;
  end on_text_layout_factory_changed;

  -------------------------------------------------------------------------
  -- Internal Layout Synchronization
  -------------------------------------------------------------------------

  --  Requires: The caller must hold self.sync_mutex prior to invocation.
  procedure rebuild_layout (self : in out Object) is
  begin
    require_live_presentation_locked (self);
    -- Cache UTF-16 indices once when text or cursor state changes.
    self.utf16_cursor_index :=
      exact_utf16_offset (self.buffer, self.cursor_index);
    self.utf16_selection_anchor :=
      exact_utf16_offset (self.buffer, self.selection_anchor);

    if self.prepared_mode then
      self.legacy_text_dirty := True;
      self.prepared_cache_valid := False;
    elsif self.layout /= null then
      self.layout.set_text (composed_text (self));
    end if;
  end rebuild_layout;

  -------------------------------------------------------------------------
  -- Scrolling & Cursor Math
  -------------------------------------------------------------------------

  function scalar_utf16_width_at
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural
  renames UTF8_Storage.scalar_utf16_width_at;

  function previous_scalar_utf16_width
    (data        : Ada.Strings.Unbounded.Unbounded_String;
     byte_offset : Natural)
  return Natural
  renames UTF8_Storage.previous_scalar_utf16_width;

  procedure cursor_geometry_query_range
    (self      : Object;
     available : out Boolean;
     start_idx : out Natural;
     end_idx   : out Natural;
     is_at_end : out Boolean)
  is
    actual_utf16_cursor : Natural := self.utf16_cursor_index;
    combined_utf16_len  : Natural := utf16_length (self.buffer);
    scalar_width        : Natural;
  begin
    available := False;
    start_idx := 0;
    end_idx   := 0;

    if self.is_composing then
      declare
        replace_start_utf16 : constant Natural :=
          exact_utf16_offset (self.buffer, self.preedit_replace_start);
        replace_end_utf16 : constant Natural :=
          exact_utf16_offset (self.buffer, self.preedit_replace_end);
      begin
        actual_utf16_cursor :=
          replace_start_utf16 +
          exact_utf16_offset
            (self.preedit_buffer, self.preedit_cursor_byte_offset);
        combined_utf16_len :=
          combined_utf16_len -
          (replace_end_utf16 - replace_start_utf16) +
          utf16_length (self.preedit_buffer);
      end;
    end if;

    is_at_end := actual_utf16_cursor = combined_utf16_len;
    if actual_utf16_cursor = 0 and then is_at_end then
      return;
    end if;

    if not is_at_end then
      if self.is_composing and then
         self.preedit_cursor_byte_offset < length (self.preedit_buffer)
      then
        scalar_width := scalar_utf16_width_at
          (self.preedit_buffer, self.preedit_cursor_byte_offset);
      elsif self.is_composing then
        scalar_width := scalar_utf16_width_at
          (self.buffer, self.preedit_replace_end);
      else
        scalar_width := scalar_utf16_width_at (self.buffer, self.cursor_index);
      end if;

      if scalar_width > combined_utf16_len - actual_utf16_cursor then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: cursor scalar exceeds layout text";
      end if;
      start_idx := actual_utf16_cursor;
      end_idx   := actual_utf16_cursor + scalar_width;
    else
      if self.is_composing and then self.preedit_cursor_byte_offset > 0 then
        scalar_width := previous_scalar_utf16_width
          (self.preedit_buffer, self.preedit_cursor_byte_offset);
      elsif self.is_composing then
        scalar_width := previous_scalar_utf16_width
          (self.buffer, self.preedit_replace_start);
      else
        scalar_width := previous_scalar_utf16_width
          (self.buffer, self.cursor_index);
      end if;

      if scalar_width > actual_utf16_cursor then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: cursor scalar precedes layout text";
      end if;
      start_idx := actual_utf16_cursor - scalar_width;
      end_idx   := actual_utf16_cursor;
    end if;
    available := True;
  end cursor_geometry_query_range;

  function get_cursor_offset_as_float (self : in out Object) return Float
  is
    available     : Boolean;
    is_at_end     : Boolean;
    query_start   : Natural;
    query_end     : Natural;
    cursor_offset : Float := 0.0;
  begin
    require_live_presentation_locked (self);
    if self.layout = null then return 0.0; end if;

    self.cursor_geometry_query_range
      (available, query_start, query_end, is_at_end);

    declare
      -- Force lazy layout evaluation before querying text geometry.
      dummy : Guiyom.Text_Layout.Extents := self.layout.get_extents;
    begin
      null;
    end;

    if available then
      declare
        boxes : constant Guiyom.Text_Layout.Text_Box_Array
              := self.layout.get_rects_for_range
                   (start_idx   => query_start,
                    end_idx     => query_end,
                    height_mode => Guiyom.Text_Layout.Max,
                    width_mode  => Guiyom.Text_Layout.Max);
      begin
        if boxes'length > 0 then
          cursor_offset :=
            (if not is_at_end then
               Float(boxes(boxes'first).bounds.x)
             else
               Float(boxes(boxes'last).bounds.x) +
                 Float(boxes(boxes'last).bounds.width));
        end if;
      end;
    end if;
    return cursor_offset;
  end get_cursor_offset_as_float;

  procedure update_scroll
    (self          : in out Object;
     theme         : Guiyom.Theme.Definition;
     control_width : Guiyom.Extent)
  is
    horizontal_padding : constant Guiyom.Extent :=
      Guiyom.Widget.Text_Field.horizontal_padding (theme);
    total_padding : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (horizontal_padding, 2);
    visible_width : constant Guiyom.Extent :=
      control_width - Guiyom.Extent'min (control_width, total_padding);
    requested_margin : constant Guiyom.Extent :=
      SCROLL_VISIBILITY_MARGIN;
    margin : constant Guiyom.Extent :=
      Guiyom.Extent'min (requested_margin, visible_width / 2);
    visible_without_margin : constant Guiyom.Extent :=
      visible_width - margin;
    cursor_position : Guiyom.Coord;
    cursor : Guiyom.Extent;
    current : Guiyom.Extent :=
      (if self.scroll_offset > 0
       then Guiyom.Widget.to_extent (self.scroll_offset)
       else 0);
    left_boundary : Guiyom.Extent;
    right_boundary : Guiyom.Extent;
  begin
    if self.prepared_mode then return; end if;
    cursor_position := clamped_rounded_coord (self.get_cursor_offset_as_float);
    cursor := (if cursor_position > 0
               then Guiyom.Widget.to_extent (cursor_position) else 0);
    if visible_width = 0 then
      self.scroll_offset := 0;
      return;
    end if;

    left_boundary  := Guiyom.Widget.saturating_add (current, margin);
    right_boundary := Guiyom.Widget.saturating_add
      (current, visible_without_margin);

    if cursor < left_boundary then
      current := cursor - Guiyom.Extent'min (cursor, margin);
    elsif cursor > right_boundary then
      current := cursor -
        Guiyom.Extent'min (cursor, visible_without_margin);
    end if;

    self.scroll_offset := Guiyom.Coord(current);
  end update_scroll;

  procedure update_scroll (self : in out Object)
  is
    theme : Guiyom.Theme.Definition;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      synchronize_theme_cache (self, theme);
      update_scroll (self, theme, Guiyom.Widget.to_extent (self.width));
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end update_scroll;

  -- Delete the current selected text range, if any.
  procedure delete_selection (self : in out Object)
  is
    start_idx : constant Natural
              := Natural'min (self.cursor_index, self.selection_anchor);
    end_idx   : constant Natural
              := Natural'max (self.cursor_index, self.selection_anchor);
  begin
    if start_idx /= end_idx then
      Ada.Strings.Unbounded.Delete (self.buffer, start_idx + 1, end_idx);
      self.cursor_index     := start_idx;
      self.selection_anchor := start_idx;
    end if;
  end delete_selection;

  procedure stage_cursor_geometry
    (self : in out Object;
     size : Guiyom.Size)
  is
    scales : constant Guiyom.Scale_Set := self.get_scales;
    theme  : Guiyom.Theme.Definition;
  begin
    require_live_presentation_locked (self);
    if self.prepared_mode then
      self.cursor_revision := Guiyom.Text_Input.NO_REVISION;
      return;
    end if;
    synchronize_theme_cache (self, theme);
    update_scroll (self, theme, size.width);
    self.cursor_revision := Guiyom.Text_Input.NO_REVISION;

    declare
      padding : constant Guiyom.Extent := horizontal_padding (theme);
      extents : constant Guiyom.Text_Layout.Extents :=
        (if self.layout /= null then self.layout.get_extents else (0, 0));
      cursor_height : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (extents.height);
      text_y : constant Guiyom.Extent :=
        (if size.height > cursor_height
         then (size.height - cursor_height) / 2 else 0);
      cursor_x : constant Guiyom.Coord :=
        clamped_rounded_coord (self.get_cursor_offset_as_float);
    begin
      self.cursor_rect :=
        (x => saturating_add_coord
           (saturating_subtract_coord
              (Guiyom.Coord (padding), self.scroll_offset), cursor_x),
         y => Guiyom.Coord (text_y), width => 1, height => cursor_height);
    end;
    self.cursor_size := size;
    self.cursor_text_scale_factor := scales.text_scale_factor;
    self.cursor_revision := self.editor_revision;
    self.cim_cursor_rect_pending := True;
  end stage_cursor_geometry;

  procedure notify_cursor_rect_to_cim (self : in out Object) is
  begin
    stage_cursor_geometry
      (self, (Guiyom.Widget.to_extent (self.width),
              Guiyom.Widget.to_extent (self.height)));
  end notify_cursor_rect_to_cim;

  function capture_cursor_geometry_locked
    (self     : in out Object;
     boundary : Guiyom.Widget.Widget_Access)
    return Guiyom.Text_Input.Caret_Geometry
  is
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
    abs_x, abs_y : Guiyom.Coord;
    result : Guiyom.Text_Input.Caret_Geometry;
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      return result;
    end if;
    if self.prepared_mode and then
       (not prepared_cache_current_locked (self) or else
        not self.prepared_presentation.visible or else
        not self.prepared_presentation.has_geometry)
    then
      return result;
    end if;
    boundary.all.capture_theme_locked (theme, revision);
    boundary.all.capture_scales_locked (scales);
    if self.cursor_revision /= self.editor_revision or else
       not self.theme_cache_valid or else
       self.theme_cache_boundary /= boundary or else
       self.seen_theme_revision /= revision or else
       self.cursor_text_scale_factor /= scales.text_scale_factor or else
       self.cursor_size /=
         (Guiyom.Widget.to_extent (self.width),
          Guiyom.Widget.to_extent (self.height)) or else
       self.cursor_rect.height <= 0
    then
      return result;
    end if;
    self.get_absolute_position (abs_x, abs_y);
    result.available := True;
    result.rectangle := self.cursor_rect;
    result.rectangle.x := saturating_add_coord (abs_x, self.cursor_rect.x);
    result.rectangle.y := saturating_add_coord (abs_y, self.cursor_rect.y);
    return result;
  end capture_cursor_geometry_locked;

  procedure refresh_pending_text_presentation_locked
    (self : in out Object)
  is
  begin
    if self.transaction_refresh_revision = Guiyom.Text_Input.NO_REVISION then
      return;
    end if;

    -- A later non-transaction semantic edit may have superseded a failed
    -- transaction refresh. Coalesce onto the current committed revision rather
    -- than rebuilding stale derived state.
    if self.transaction_refresh_revision /= self.editor_revision then
      self.transaction_refresh_revision := self.editor_revision;
      self.transaction_derived_revision := Guiyom.Text_Input.NO_REVISION;
    end if;

    if self.prepared_mode then return; end if;
    if self.transaction_derived_revision =
         self.transaction_refresh_revision
    then
      return;
    end if;

    if self.fail_next_text_refresh_after_commit_for_test then
      self.fail_next_text_refresh_after_commit_for_test := False;
      raise Program_Error with
        "Guiyom.Widget.Text_Field: injected post-commit refresh failure";
    end if;

    self.rebuild_layout;
    self.notify_cursor_rect_to_cim;
    self.transaction_derived_revision := self.transaction_refresh_revision;
  end refresh_pending_text_presentation_locked;

  procedure complete_pending_text_presentation_locked
    (self     : in out Object;
     revision : Guiyom.Text_Input.Revision) is
  begin
    if revision /= Guiyom.Text_Input.NO_REVISION and then
       self.transaction_refresh_revision = revision and then
       self.transaction_derived_revision = revision
    then
      self.transaction_refresh_revision := Guiyom.Text_Input.NO_REVISION;
      self.transaction_derived_revision := Guiyom.Text_Input.NO_REVISION;
      self.transaction_refresh_failure_reported := False;
    end if;
  end complete_pending_text_presentation_locked;

  procedure log_committed_text_refresh_failure
    (failure : Ada.Exceptions.Exception_Occurrence) is
  begin
    Clair.Log.error
      ("Guiyom.Widget.Text_Field: committed text presentation " &
       "refresh failed - " & Ada.Exceptions.Exception_Information (failure));
  exception
    when others =>
      -- Logging is diagnostic only and cannot replace the original failure or
      -- invalidate the already-committed text transaction.
      null;
  end log_committed_text_refresh_failure;

  procedure reconcile_committed_text_presentation
    (self             : in out Object;
     suppress_failure : Boolean)
  is
    token             : Guiyom.Widget.Lock_Token;
    acquired          : Boolean := False;
    revision          : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    derived_ready     : Boolean := False;
    repaint_published        : Boolean := False;
    inject_repaint_failure   : Boolean := False;
    have_failure             : Boolean := False;
    failure_already_reported : Boolean := False;
    should_report            : Boolean := False;
    first_failure            : Ada.Exceptions.Exception_Occurrence;

    procedure remember_failure
      (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not have_failure then
        Ada.Exceptions.save_occurrence (first_failure, failure);
        have_failure := True;
      end if;
    end remember_failure;

    procedure claim_failure_report is
      report_token    : Guiyom.Widget.Lock_Token;
      report_acquired : Boolean := False;
    begin
      if not failure_already_reported then
        should_report := True;
        failure_already_reported := True;
      end if;

      Guiyom.Widget.try_acquire (self, report_token, report_acquired);
      if not report_acquired then
        return;
      end if;

      -- An older post-commit attempt must never claim diagnostic ownership for
      -- a newer semantic commit that raced with its repaint publication.
      if self.transaction_refresh_revision = revision and then
         not self.transaction_refresh_failure_reported
      then
        self.transaction_refresh_failure_reported := True;
      end if;
      Guiyom.Widget.release (report_token);
    exception
      when others =>
        if report_acquired then
          Guiyom.Widget.release (report_token);
        end if;
    end claim_failure_report;
  begin
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;

    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      Guiyom.Widget.release (token);
      return;
    end if;

    revision := self.transaction_refresh_revision;
    if revision = Guiyom.Text_Input.NO_REVISION then
      Guiyom.Widget.release (token);
      return;
    end if;
    failure_already_reported := self.transaction_refresh_failure_reported;

    begin
      self.refresh_pending_text_presentation_locked;
      revision      := self.transaction_refresh_revision;
      derived_ready :=
        revision /= Guiyom.Text_Input.NO_REVISION and then
        self.transaction_derived_revision = revision;
      inject_repaint_failure :=
        self.fail_next_text_repaint_after_commit_for_test;
      self.fail_next_text_repaint_after_commit_for_test := False;
    exception
      when failure : others =>
        remember_failure (failure);
        revision := self.transaction_refresh_revision;
        if not self.transaction_refresh_failure_reported then
          self.transaction_refresh_failure_reported := True;
          should_report := True;
        end if;
        failure_already_reported := True;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    -- Even a failed derived refresh publishes a normal paint opportunity. The
    -- Window owns the durable paint obligation, so a later draw can retry this
    -- Text_Field-local refresh without re-entering the input method callback.
    begin
      if inject_repaint_failure then
        raise Program_Error with
          "Guiyom.Widget.Text_Field: injected post-commit repaint failure";
      end if;
      self.repaint;
      repaint_published := True;
    exception
      when failure : others =>
        remember_failure (failure);
        claim_failure_report;
    end;

    if derived_ready and then repaint_published then
      Guiyom.Widget.try_acquire (self, token, acquired);
      if acquired then
        self.complete_pending_text_presentation_locked (revision);
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
    end if;

    if should_report and then have_failure then
      log_committed_text_refresh_failure (first_failure);
    end if;

    if have_failure and then not suppress_failure then
      Ada.Exceptions.reraise_occurrence (first_failure);
    end if;
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      raise;
  end reconcile_committed_text_presentation;

  procedure flush_cursor_rect_to_cim (self : in out Object)
  is
    token       : Guiyom.Widget.Lock_Token;
    acquired    : Boolean := False;
    cim_rect    : aliased Cim.CimRect;
    have_update : Boolean := False;
  begin
    self.reconcile_committed_text_presentation
      (suppress_failure => False);

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;

    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      Guiyom.Widget.release (token);
      return;
    end if;

    begin
      if self.cim_cursor_rect_pending then
        declare
          geometry : constant Guiyom.Text_Input.Caret_Geometry :=
            capture_cursor_geometry_locked (self, token.target);
          scales : constant Guiyom.Scale_Set := self.get_scales;
        begin
          if geometry.available then
            cim_rect :=
              (x => clamped_c_int (Guiyom.Coord (Guiyom.to_physical_nearest
                 (geometry.rectangle.x, scales.display_scale))),
               y => clamped_c_int (Guiyom.Coord (Guiyom.to_physical_nearest
                 (geometry.rectangle.y, scales.display_scale))),
               width => IME_CURSOR_RECT_WIDTH,
               height => clamped_c_unsigned (Guiyom.to_physical_extent_ceiling
                 (geometry.rectangle.height, scales.display_scale)));
            have_update := True;
          end if;
          self.cim_cursor_rect_pending := False;
        end;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not have_update then
      return;
    end if;

    begin
      Guiyom.Widget.Text_Input_Cim.set_cursor_pos
        (self.cim_context, cim_rect);
    exception
      when others =>
        Guiyom.Widget.try_acquire (self, token, acquired);
        if acquired then
          self.cim_cursor_rect_pending := True;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
  end flush_cursor_rect_to_cim;

  -------------------------------------------------------------------------
  -- CIM Integration API (Input Method Callbacks)
  -------------------------------------------------------------------------

  procedure commit_text_locked
    (self : in out Object;
     text : String)
  is
    start_offset : Natural;
    end_offset   : Natural;
  begin
    if self.is_composing then
      start_offset := self.preedit_replace_start;
      end_offset   := self.preedit_replace_end;
    else
      start_offset := Natural'min (self.cursor_index, self.selection_anchor);
      end_offset   := Natural'max (self.cursor_index, self.selection_anchor);
    end if;

    require_editor_revision_capacity (self);
    self.buffer := to_unbounded_string
      (prefix_through (self.buffer, start_offset) &
       text & suffix_after (self.buffer, end_offset));
    self.cursor_index     := start_offset + text'length;
    self.selection_anchor := self.cursor_index;

    self.is_composing               := False;
    self.preedit_buffer             := null_unbounded_string;
    self.preedit_replace_start      := 0;
    self.preedit_replace_end        := 0;
    self.preedit_selection_anchor   := 0;
    self.preedit_cursor_byte_offset := 0;
    self.preedit_attributes.clear;

    advance_editor_revision (self);
    self.rebuild_layout;
    self.notify_cursor_rect_to_cim;
  end commit_text_locked;

  procedure commit_text
    (self : in out Object;
     text : String)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    require_valid_utf8 (text);

    self.acquire (token);
    begin
      commit_text_locked (self, text);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;

    Guiyom.Widget.release (token);
    self.update_scroll;
    self.repaint;
  end commit_text;

  function accept_generated_text
    (self : in out Object;
     text : String) return Boolean
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    accepted : Boolean := False;
  begin
    if text'length = 0 then
      return False;
    end if;

    require_valid_utf8 (text);
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return False;
    end if;

    begin
      if self.is_focused and then
         self.activation_epoch /= Guiyom.Text_Input.NO_ACTIVATION and then
         self.editor_revision /= Guiyom.Text_Input.Revision'Last
      then
        commit_text_locked (self, text);
        accepted := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if accepted then
      self.update_scroll;
      self.repaint;
    end if;

    return accepted;
  end accept_generated_text;

  function generated_text_handler
    (target : Guiyom.Widget.Widget_Access;
     text   : String) return Boolean is
  begin
    if target = null or else
       not (target.all in Object'class)
    then
      return False;
    end if;

    return accept_generated_text (Object(target.all), text);
  end generated_text_handler;

  procedure text_snapshot_handler
    (target   : Guiyom.Widget.Widget_Access;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status) is
  begin
    snapshot := (others => <>);
    status   := Guiyom.Text_Input.Stale_Activation;
    if target = null or else not (target.all in Object'class) then
      return;
    end if;

    capture_text_snapshot_internal
      (Object(target.all), require_focus => True, snapshot => snapshot,
       status => status);
  end text_snapshot_handler;

  procedure text_transaction_handler
    (target      : Guiyom.Widget.Widget_Access;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status) is
  begin
    status := Guiyom.Text_Input.Stale_Activation;
    if target = null or else not (target.all in Object'class) then
      return;
    end if;

    apply_text_transaction_internal
      (Object(target.all), transaction, require_focus => True,
       status => status);
  end text_transaction_handler;

  procedure update_preedit
    (self       : in out Object;
     text       : String;
     cursor_pos : Natural)
  is
    cursor_byte_offset : constant Natural :=
      byte_offset_from_character_index (text, cursor_pos);
    staged_text : constant Unbounded_String := to_unbounded_string (text);
    replace_start : Natural := 0;
    replace_end   : Natural := 0;
    starting      : Boolean;
    token         : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_editor_revision_capacity (self);
      starting := not self.is_composing;
      if starting then
        replace_start := Natural'min (self.cursor_index, self.selection_anchor);
        replace_end   := Natural'max (self.cursor_index, self.selection_anchor);
      end if;

      -- Complete the potentially allocating payload construction before any
      -- semantic composition state is published. Assignment from the staged
      -- owned value precedes the composing flag and range publication.
      self.preedit_buffer := staged_text;
      if starting then
        self.preedit_replace_start := replace_start;
        self.preedit_replace_end   := replace_end;
      end if;
      self.is_composing               := True;
      self.preedit_selection_anchor   := cursor_byte_offset;
      self.preedit_cursor_byte_offset := cursor_byte_offset;
      self.preedit_attributes.clear;
      advance_editor_revision (self);
      self.rebuild_layout;
      self.notify_cursor_rect_to_cim;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    self.update_scroll;
    self.repaint;
  end update_preedit;

  procedure clear_preedit (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.is_composing then
        require_editor_revision_capacity (self);
        self.is_composing               := False;
        self.preedit_buffer             := null_unbounded_string;
        self.preedit_replace_start      := 0;
        self.preedit_replace_end        := 0;
        self.preedit_selection_anchor   := 0;
        self.preedit_cursor_byte_offset := 0;
        self.preedit_attributes.clear;
        advance_editor_revision (self);
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    self.update_scroll;
    self.repaint;
  end clear_preedit;


  procedure apply_text_transaction
    (self        : in out Object;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status) is
  begin
    apply_text_transaction_internal
      (self, transaction, require_focus => False, status => status);
  end apply_text_transaction;

  procedure apply_text_transaction_internal
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     require_focus : Boolean;
     status        : out Guiyom.Text_Input.Status)
  is
    candidate            : Ada.Strings.Unbounded.Unbounded_String;
    preedit_candidate    : Ada.Strings.Unbounded.Unbounded_String;
    attributes_candidate : Guiyom.Text_Input.Presentation_Vectors.Vector;
    observed_revision    : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    observed_activation  : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    token                : Guiyom.Widget.Lock_Token;
    acquired             : Boolean := False;
    pause_staging        : Boolean := False;

    function candidate_scalar_boundary
      (text        : Ada.Strings.Unbounded.Unbounded_String;
       byte_offset : Guiyom.Text_Input.Offset) return Boolean
    is
      text_length : constant Natural := length (text);
      byte_value  : Natural;
    begin
      if byte_offset > Guiyom.Text_Input.Offset(text_length) then
        return False;
      end if;

      if byte_offset = 0 or else
         byte_offset = Guiyom.Text_Input.Offset(text_length)
      then
        return True;
      end if;

      byte_value := Character'pos
        (element (text, Positive(Natural(byte_offset) + 1)));
      return not (byte_value in 16#80# .. 16#BF#);
    end candidate_scalar_boundary;

    function candidate_range_valid
      (text   : Ada.Strings.Unbounded.Unbounded_String;
       target : Guiyom.Text_Input.Text_Range) return Boolean is
    begin
      return target.start_offset <= target.end_offset and then
        target.end_offset <= Guiyom.Text_Input.Offset(length (text)) and then
        candidate_scalar_boundary (text, target.start_offset) and then
        candidate_scalar_boundary (text, target.end_offset);
    end candidate_range_valid;
  begin
    status := Guiyom.Text_Input.validate_transaction_shape (transaction);
    if status /= Guiyom.Text_Input.Applied then
      return;
    end if;

    -- Capture one exact immutable base value and authority tuple under LCBS.
    -- Candidate reconstruction is deliberately performed only after release.
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      status := Guiyom.Text_Input.Stale_Activation;
      return;
    end if;

    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (require_focus and then not self.is_focused) or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
         transaction.activation_epoch /= self.activation_epoch
      then
        status := Guiyom.Text_Input.Stale_Activation;
      elsif transaction.expected_revision /= self.editor_revision
      then
        status := Guiyom.Text_Input.Stale_Revision;
      elsif self.editor_revision = Guiyom.Text_Input.Revision'last then
        status := Guiyom.Text_Input.Limit_Exceeded;
      else
        candidate           := self.buffer;
        observed_revision   := self.editor_revision;
        observed_activation := self.activation_epoch;
        pause_staging        := self.pause_text_transaction_staging_for_test;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if status /= Guiyom.Text_Input.Applied then
      return;
    end if;

    -- Own every publication payload only after the initial authority check, but
    -- still outside LCBS. Vector Move below transfers staged presentation storage
    -- at the semantic commit point.
    if transaction.composition.active then
      preedit_candidate    := transaction.composition.text;
      attributes_candidate := transaction.composition.attributes;
    end if;

    if pause_staging then
      self.text_transaction_staging_paused_for_test := True;
      while self.pause_text_transaction_staging_for_test loop
        delay 0.001;
      end loop;
      self.text_transaction_staging_paused_for_test := False;
    end if;

    -- All sequential candidate reconstruction and range validation is outside
    -- LCBS.  Replace_Slice mutates only the owned snapshot value; Ada value
    -- semantics keep the authoritative Text_Field buffer unchanged until the
    -- exact-authority publish below.
    for edit of transaction.edits loop
      declare
        replacement    : constant String := to_string (edit.replacement);
        current_length : constant Guiyom.Text_Input.Offset :=
          Guiyom.Text_Input.Offset(length (candidate));
        removed_length : Guiyom.Text_Input.Offset;
        retained_length : Guiyom.Text_Input.Offset;
      begin
        if not candidate_range_valid (candidate, edit.target) then
          status := Guiyom.Text_Input.Invalid_Range;
          exit;
        end if;

        removed_length := edit.target.end_offset - edit.target.start_offset;
        retained_length := current_length - removed_length;
        if Guiyom.Text_Input.Offset(replacement'length) >
             Guiyom.Text_Input.Offset(Natural'last) - retained_length
        then
          status := Guiyom.Text_Input.Limit_Exceeded;
          exit;
        end if;

        if edit.target.start_offset /= edit.target.end_offset or else
           replacement'length /= 0
        then
          replace_slice
            (candidate,
             Low  => Natural(edit.target.start_offset) + 1,
             High => Natural(edit.target.end_offset),
             By   => replacement);
        end if;
      end;
    end loop;

    if status = Guiyom.Text_Input.Applied then
      if transaction.selection.anchor_offset >
           Guiyom.Text_Input.Offset(length (candidate)) or else
         transaction.selection.focus_offset >
           Guiyom.Text_Input.Offset(length (candidate)) or else
         not candidate_scalar_boundary
           (candidate, transaction.selection.anchor_offset) or else
         not candidate_scalar_boundary
           (candidate, transaction.selection.focus_offset)
      then
        status := Guiyom.Text_Input.Invalid_Range;
      elsif transaction.composition.active and then
            not candidate_range_valid
              (candidate, transaction.composition.replacement_range)
      then
        status := Guiyom.Text_Input.Invalid_Range;
      end if;
    end if;

    if status /= Guiyom.Text_Input.Applied then
      return;
    end if;

    -- Re-enter LCBS only for exact authority revalidation and atomic publication.
    -- Any intervening focus/activation or semantic revision change rejects the
    -- staged candidate instead of rebasing it onto a different editor state.
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      status := Guiyom.Text_Input.Stale_Activation;
      return;
    end if;

    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (require_focus and then not self.is_focused) or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
         transaction.activation_epoch /= observed_activation or else
         self.activation_epoch /= observed_activation
      then
        status := Guiyom.Text_Input.Stale_Activation;
      elsif transaction.expected_revision /= observed_revision or else
            self.editor_revision /= observed_revision
      then
        status := Guiyom.Text_Input.Stale_Revision;
      elsif self.editor_revision = Guiyom.Text_Input.Revision'last then
        status := Guiyom.Text_Input.Limit_Exceeded;
      else
        self.buffer           := candidate;
        self.selection_anchor :=
          Natural(transaction.selection.anchor_offset);
        self.cursor_index := Natural(transaction.selection.focus_offset);

        if transaction.composition.active then
          self.is_composing          := True;
          self.preedit_buffer        := preedit_candidate;
          self.preedit_replace_start :=
            Natural(transaction.composition.replacement_range.start_offset);
          self.preedit_replace_end :=
            Natural(transaction.composition.replacement_range.end_offset);
          self.preedit_selection_anchor :=
            Natural(transaction.composition.selection.anchor_offset);
          self.preedit_cursor_byte_offset :=
            Natural(transaction.composition.selection.focus_offset);
          Guiyom.Text_Input.Presentation_Vectors.Move
            (self.preedit_attributes, attributes_candidate);
        else
          self.is_composing               := False;
          self.preedit_buffer             := null_unbounded_string;
          self.preedit_replace_start      := 0;
          self.preedit_replace_end        := 0;
          self.preedit_selection_anchor   := 0;
          self.preedit_cursor_byte_offset := 0;
          self.preedit_attributes.clear;
        end if;

        advance_editor_revision (self);

        -- Logical mutation is final at this point. Derived layout, cursor,
        -- native-position, and paint work is a separate coalescing obligation
        -- and must never reverse the transaction result.
        self.transaction_refresh_revision := self.editor_revision;
        self.transaction_derived_revision := Guiyom.Text_Input.NO_REVISION;
        self.cim_cursor_rect_pending       := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if status = Guiyom.Text_Input.Applied then
      begin
        self.reconcile_committed_text_presentation
          (suppress_failure => True);
      exception
        when failure : others =>
          -- The semantic commit point has already passed. Preserve Applied
          -- even if the recovery machinery itself encounters a secondary
          -- failure; the published refresh revision remains the retry owner.
          log_committed_text_refresh_failure (failure);
      end;
    end if;
  end apply_text_transaction_internal;

  procedure capture_text_snapshot
    (self     : in out Object;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status) is
  begin
    capture_text_snapshot_internal
      (self, require_focus => False, snapshot => snapshot, status => status);
  end capture_text_snapshot;

  procedure capture_text_snapshot_internal
    (self          : in out Object;
     require_focus : Boolean;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    snapshot := (others => <>);
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      status := Guiyom.Text_Input.Stale_Activation;
      return;
    end if;

    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (require_focus and then not self.is_focused) or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION
      then
        status := Guiyom.Text_Input.Stale_Activation;
      elsif self.editor_revision = Guiyom.Text_Input.Revision'last or else
            Guiyom.Text_Input.Offset(length (self.buffer)) >
              Guiyom.Text_Input.MAX_SNAPSHOT_TEXT_BYTES
      then
        status := Guiyom.Text_Input.Limit_Exceeded;
      else
        snapshot.text             := self.buffer;
        snapshot.text_start       := 0;
        snapshot.document_extent  :=
          Guiyom.Text_Input.Offset (length (self.buffer));
        snapshot.revision         := self.editor_revision;
        snapshot.activation_epoch := self.activation_epoch;
        snapshot.selection        :=
          (anchor_offset => Guiyom.Text_Input.Offset(self.selection_anchor),
           focus_offset  => Guiyom.Text_Input.Offset(self.cursor_index));
        if self.is_composing then
          snapshot.composition :=
            (active => True,
             replacement_range =>
               (Guiyom.Text_Input.Offset (self.preedit_replace_start),
                Guiyom.Text_Input.Offset (self.preedit_replace_end)),
             selection =>
               (Guiyom.Text_Input.Offset (self.preedit_selection_anchor),
                Guiyom.Text_Input.Offset (self.preedit_cursor_byte_offset)),
             text => self.preedit_buffer,
             attributes => self.preedit_attributes);
        end if;
        snapshot.caret := capture_cursor_geometry_locked (self, token.target);
        status := Guiyom.Text_Input.Applied;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_text_snapshot_internal;

  -------------------------------------------------------------------------
  -- UTF-8 Cursor Navigation Helpers
  -------------------------------------------------------------------------

  function get_next_cursor
    (self : Object;
     pos  : Natural)
  return Natural is
  begin
    return next_scalar_offset (self.buffer, pos);
  end get_next_cursor;

  function get_prev_cursor
    (self : Object;
     pos  : Natural)
  return Natural is
  begin
    return previous_scalar_offset (self.buffer, pos);
  end get_prev_cursor;

  -------------------------------------------------------------------------
  -- Standard API
  -------------------------------------------------------------------------

  procedure insert_text
    (self : in out Object;
     text : String) is
  begin
    self.commit_text (text);
  end insert_text;

  procedure delete_backward (self : in out Object)
  is
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    self.acquire (token);
    begin
      if self.cursor_index /= self.selection_anchor or else self.cursor_index > 0 then
        require_editor_revision_capacity (self);
      end if;
      if self.cursor_index /= self.selection_anchor then
        self.delete_selection;
        changed := True;
      elsif self.cursor_index > 0 then
        declare
          old_cursor_pos : constant Natural := self.cursor_index;
        begin
          self.cursor_index     := self.get_prev_cursor (self.cursor_index);
          self.selection_anchor := self.cursor_index;
          Delete (self.buffer, self.cursor_index + 1, old_cursor_pos);
          changed := True;
        end;
      end if;

      if changed then
        advance_editor_revision (self);
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.update_scroll;
      self.repaint;
    end if;
  end delete_backward;

  procedure delete_forward (self : in out Object)
  is
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    self.acquire (token);
    begin
      if self.cursor_index /= self.selection_anchor or else
         self.cursor_index < length (self.buffer)
      then
        require_editor_revision_capacity (self);
      end if;
      if self.cursor_index /= self.selection_anchor then
        self.delete_selection;
        changed := True;
      elsif self.cursor_index < length (self.buffer) then
        declare
          next_pos : constant Natural :=
            self.get_next_cursor (self.cursor_index);
        begin
          Delete (self.buffer, self.cursor_index + 1, next_pos);
          self.selection_anchor := self.cursor_index;
          changed               := True;
        end;
      end if;

      if changed then
        advance_editor_revision (self);
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.update_scroll;
      self.repaint;
    end if;
  end delete_forward;

  procedure set_text
    (self : in out Object;
     text : String)
  is
    new_buffer : Unbounded_String;
    token      : Guiyom.Widget.Lock_Token;
    changed    : Boolean := False;
  begin
    require_valid_utf8 (text);
    new_buffer := to_unbounded_string (text);

    self.acquire (token);
    begin
      if self.buffer /= new_buffer or else self.is_composing then
        require_editor_revision_capacity (self);
        self.buffer                     := new_buffer;
        self.cursor_index               := text'length;
        self.selection_anchor           := self.cursor_index;
        self.is_composing               := False;
        self.preedit_buffer             := null_unbounded_string;
        self.preedit_replace_start      := 0;
        self.preedit_replace_end        := 0;
        self.preedit_selection_anchor   := 0;
        self.preedit_cursor_byte_offset := 0;
        self.preedit_attributes.clear;
        advance_editor_revision (self);
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.update_scroll;
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_text;

  function get_text (self : in out Object) return String
  is
    result : Ada.Strings.Unbounded.Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      result := self.buffer;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return to_string (result);
  end get_text;

  procedure set_placeholder_text
    (self : in out Object;
     text : String)
  is
    new_text : Unbounded_String;
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    require_valid_utf8 (text);
    new_text := to_unbounded_string (text);

    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      if self.placeholder_text /= new_text then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.placeholder_text := new_text;
        if self.prepared_mode then
          self.legacy_text_dirty := True;
          self.cursor_revision := Guiyom.Text_Input.NO_REVISION;
        elsif self.placeholder_layout /= null then
          self.placeholder_layout.set_text (text);
        end if;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_placeholder_text;

  function get_placeholder_text (self : in out Object) return String
  is
    result : Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      result := self.placeholder_text;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return to_string (result);
  end get_placeholder_text;


  function filter_cim_key_event
    (self  : in out Object;
     event : Cim.CimKeyEvent_Access) return Boolean is
  begin
    return Guiyom.Widget.Text_Input_Cim.filter_key_event
      (self.cim_context, event);
  end filter_cim_key_event;

  procedure set_cim_focus
    (self    : in out Object;
     focused : Boolean) is
  begin
    Guiyom.Widget.Text_Input_Cim.set_focus (self.cim_context, focused);
  end set_cim_focus;

  function text_input_focus_handler
    (target              : Guiyom.Widget.Widget_Access;
     owner_boundary      : Guiyom.Widget.Widget_Access;
     action              : Guiyom.Widget.Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch
  is
    self : Text_Field_Access := null;
    token : Guiyom.Widget.Lock_Token;
    activation : Guiyom.Text_Input.Activation_Epoch
               := Guiyom.Text_Input.NO_ACTIVATION;
    provider_state : Guiyom.Widget.Text_Input_Provider_State
                   := Guiyom.Widget.Provider_Unreserved;
    provider_active : Boolean := False;
    composition_cleared : Boolean := False;

    function current_activation return Boolean is
      (self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       self.is_focused and then token.target = owner_boundary and then
       self.activation_epoch = activation);
  begin
    if target = null or else not (target.all in Object'Class) then
      return Guiyom.Text_Input.NO_ACTIVATION;
    end if;
    self := Text_Field_Access(target);

    if action /= Guiyom.Widget.Retire_Provider_Focus then
      self.acquire (token);
      begin
        activation := self.activation_epoch;
        if activation = Guiyom.Text_Input.NO_ACTIVATION or else
           owner_boundary = null or else not current_activation
        then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        end if;

        if action = Guiyom.Widget.Reserve_Provider_Focus then
          if expected_activation /= Guiyom.Text_Input.NO_ACTIVATION or else
             self.cim_provider_state /= Guiyom.Widget.Provider_Unreserved
          then
            raise Program_Error with "Text_Field: duplicate provider owner";
          end if;
          self.cim_provider_state := Guiyom.Widget.Provider_Reserved;
          Guiyom.Widget.release (token);
          return activation;
        end if;

        if expected_activation /= activation or else
           self.cim_provider_state = Guiyom.Widget.Provider_Unreserved
        then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        elsif self.cim_provider_state = Guiyom.Widget.Provider_Entered then
          Guiyom.Widget.release (token);
          return activation;
        end if;
        self.notify_cursor_rect_to_cim;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      self.flush_cursor_rect_to_cim;

      self.acquire (token);
      begin
        if not current_activation then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        end if;
        -- From this point Focus_In may have taken effect even if it raises.
        -- The already-published Window hold owns exact retirement.
        self.cim_provider_state := Guiyom.Widget.Provider_Entered;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      self.set_cim_focus (True);
      self.flush_cursor_rect_to_cim;

      self.acquire (token);
      provider_active := current_activation;
      Guiyom.Widget.release (token);
      return (if provider_active
              then activation else Guiyom.Text_Input.NO_ACTIVATION);
    end if;

    self.acquire (token);
    begin
      provider_state := self.cim_provider_state;
      provider_active := provider_state /= Guiyom.Widget.Provider_Unreserved
        and then expected_activation /= Guiyom.Text_Input.NO_ACTIVATION
        and then self.activation_epoch = expected_activation;
      activation := self.activation_epoch;
      if provider_active and then
         provider_state = Guiyom.Widget.Provider_Entered
      then
        self.notify_cursor_rect_to_cim;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not provider_active then
      return Guiyom.Text_Input.NO_ACTIVATION;
    end if;

    if provider_state = Guiyom.Widget.Provider_Entered then
      self.flush_cursor_rect_to_cim;
      self.set_cim_focus (False);
      self.acquire (token);
      if self.activation_epoch = activation then
        self.cim_provider_state := Guiyom.Widget.Provider_Reserved;
      end if;
      Guiyom.Widget.release (token);
      self.flush_cursor_rect_to_cim;
    end if;

    self.acquire (token);
    begin
      if self.activation_epoch /= activation then
        -- Context destruction may have completed while the foreign call
        -- drained. Never clear a replacement activation through this tail.
        Guiyom.Widget.release (token);
        return Guiyom.Text_Input.NO_ACTIVATION;
      end if;
      self.cim_provider_state := Guiyom.Widget.Provider_Unreserved;
      if not self.is_focused and then
         self.activation_epoch = activation
      then
        if self.is_composing then
          self.is_composing               := False;
          self.preedit_buffer             := null_unbounded_string;
          self.preedit_replace_start      := 0;
          self.preedit_replace_end        := 0;
          self.preedit_selection_anchor   := 0;
          self.preedit_cursor_byte_offset := 0;
          self.preedit_attributes.clear;
          if self.editor_revision /= Guiyom.Text_Input.Revision'last then
            advance_editor_revision (self.all);
          end if;
          composition_cleared := True;
        end if;
        self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
        if composition_cleared then
          self.rebuild_layout;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if composition_cleared then
      self.update_scroll;
      self.repaint;
    end if;
    return Guiyom.Text_Input.NO_ACTIVATION;
  end text_input_focus_handler;

  -------------------------------------------------------------------------
  -- Event Processing Overrides
  -------------------------------------------------------------------------

  function build_cim_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent is
  begin
    return Guiyom.Widget.Text_Input_Cim.build_key_event (event_type, key);
  end build_cim_key_event;

  function is_select_all_key (key : Guiyom.Events.Key_Event) return Boolean
  is
    use type Guiyom.Events.Input_Model_Value;
  begin
    if key.logical_key.model_id = Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1 then
      return key.logical_key.value in 65 | 97;
    end if;

    return
      key.logical_key.model_id =
        Guiyom.Events.WIN32_LOGICAL_KEY_MODEL_V1 and then
      key.logical_key.value = 16#41#;
  end is_select_all_key;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    has_shift       : constant Boolean :=
      Guiyom.Events.is_standard_modifier_active
        (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT);
    cim_ev          : aliased constant Cim.CimKeyEvent :=
      build_cim_key_event (Cim.CIM_KEY_EVENT_PRESS, ev.key);
    token           : Guiyom.Widget.Lock_Token;
    do_repaint      : Boolean := False;
    do_delete_back  : Boolean := False;
    do_delete_fwd   : Boolean := False;
    insert_snapshot : Unbounded_String := Null_Unbounded_String;
    cursor_before   : Natural;
    anchor_before   : Natural;

    procedure advance_selection_revision is
    begin
      if self.cursor_index /= cursor_before or else
         self.selection_anchor /= anchor_before
      then
        if self.editor_revision = Guiyom.Text_Input.Revision'last then
          self.cursor_index     := cursor_before;
          self.selection_anchor := anchor_before;
          raise Program_Error with
            "Guiyom.Widget.Text_Field: editor revision exhausted";
        end if;
        advance_editor_revision (self);
      end if;
    end advance_selection_revision;
  begin
    self.flush_cursor_rect_to_cim;
    if self.filter_cim_key_event (cim_ev'unchecked_access) then
      self.flush_cursor_rect_to_cim;
      return;
    end if;

    self.acquire (token);
    begin
      require_live_presentation_locked (self);
      cursor_before := self.cursor_index;
      anchor_before := self.selection_anchor;

      if Guiyom.Events.is_standard_key
           (ev.key, Guiyom.Events.Standard_Backspace)
      then
        do_delete_back := True;

      elsif Guiyom.Events.is_standard_key
        (ev.key, Guiyom.Events.Standard_Home)
      then
        self.cursor_index := 0;
        if not has_shift then
          self.selection_anchor := self.cursor_index;
        end if;
        advance_selection_revision;
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        do_repaint := True;

      elsif Guiyom.Events.is_standard_key
        (ev.key, Guiyom.Events.Standard_End)
      then
        self.cursor_index := Length (self.buffer);
        if not has_shift then
          self.selection_anchor := self.cursor_index;
        end if;
        advance_selection_revision;
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        do_repaint := True;

      elsif Guiyom.Events.is_standard_key
        (ev.key, Guiyom.Events.Standard_Left)
      then
        if not has_shift and then
           self.cursor_index /= self.selection_anchor
        then
          self.cursor_index :=
            Natural'min (self.cursor_index, self.selection_anchor);
          self.selection_anchor := self.cursor_index;
        else
          self.cursor_index := self.get_prev_cursor (self.cursor_index);
          if not has_shift then
            self.selection_anchor := self.cursor_index;
          end if;
        end if;

        advance_selection_revision;
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        do_repaint := True;

      elsif Guiyom.Events.is_standard_key
        (ev.key, Guiyom.Events.Standard_Right)
      then
        if not has_shift and then
           self.cursor_index /= self.selection_anchor
        then
          self.cursor_index :=
            Natural'max (self.cursor_index, self.selection_anchor);
          self.selection_anchor := self.cursor_index;
        else
          self.cursor_index := self.get_next_cursor (self.cursor_index);
          if not has_shift then
            self.selection_anchor := self.cursor_index;
          end if;
        end if;

        advance_selection_revision;
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        do_repaint := True;

      elsif Guiyom.Events.is_standard_key
        (ev.key, Guiyom.Events.Standard_Delete)
      then
        do_delete_fwd := True;

      elsif is_select_all_key (ev.key) and then
            Guiyom.Events.is_standard_modifier_active
              (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_CTRL)
      then
        self.selection_anchor := 0;
        self.cursor_index     := Length (self.buffer);
        advance_selection_revision;
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        do_repaint := True;

      else
        declare
          encoded : Clair.Unicode.UTF8.Encoded_Scalar;
        begin
          if Guiyom.Widget.Text_Input_Cim.encode_compatibility_text
               (ev.key, encoded)
          then
            insert_snapshot := To_Unbounded_String
              (encoded.bytes (1 .. encoded.length));
          end if;
        end;
      end if;

    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;

    Guiyom.Widget.release (token);

    if do_delete_back then
      self.delete_backward;
    elsif do_delete_fwd then
      self.delete_forward;
    elsif Length (insert_snapshot) > 0 then
      self.insert_text (To_String (insert_snapshot));
    elsif do_repaint then
      self.update_scroll;
      self.repaint;
    end if;

    self.flush_cursor_rect_to_cim;
  end on_key_press;

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    cim_ev : aliased constant Cim.CimKeyEvent :=
      build_cim_key_event (Cim.CIM_KEY_EVENT_RELEASE, ev.key);
  begin
    self.flush_cursor_rect_to_cim;
    if self.filter_cim_key_event (cim_ev'unchecked_access) then
      self.flush_cursor_rect_to_cim;
      return;
    end if;
    self.flush_cursor_rect_to_cim;
  end on_key_release;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    locked           : Boolean := False;
    theme            : Guiyom.Theme.Definition;
    padding_x        : Guiyom.Extent;
    token            : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      leave_prepared_mode_locked (self);
      synchronize_theme_cache (self, theme);
      self.rebuild_layout;
      self.notify_cursor_rect_to_cim;
      padding_x := horizontal_padding (theme);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    -- Hit-test the pointer X coordinate and move the cursor.
    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, pointer_current);
    locked := pointer_current;
    if not pointer_current then return; end if;
    begin
      Guiyom.Widget.request_widget_focus_locked
        (self, self'unchecked_access,
         transition => focus_transition,
         indicator_policy => Guiyom.Widget.Hide_Indicator);
      locked := False;
      Guiyom.Widget.release (token);
      Guiyom.Widget.complete_focus_transition (focus_transition);
      Guiyom.Widget.acquire_pointer_context
        (self, pointer_context, token, pointer_current);
      locked := pointer_current;
      if not pointer_current then return; end if;
      pointer_current :=
        Guiyom.Widget.pointer_context_current_locked (self, pointer_context);
      if pointer_current then
        leave_prepared_mode_locked (self);
        synchronize_theme_cache (self, theme);
        self.rebuild_layout;
        self.notify_cursor_rect_to_cim;
        padding_x := horizontal_padding (theme);
        declare
          local_x : constant Guiyom.Coord := saturating_add_coord
            (saturating_subtract_coord
               (ev.button.x, Guiyom.Coord(padding_x)),
             self.scroll_offset);
          total_len : constant Natural :=
            utf16_length (self.buffer);
          cursor_before : constant Natural := self.cursor_index;
          anchor_before : constant Natural := self.selection_anchor;
        begin

          if self.layout /= null and then total_len > 0 then
            declare
              hit : constant Guiyom.Text_Layout.Text_Hit :=
                self.layout.get_text_position_at_coordinate
                  (x => local_x, y => 0);
            begin
              if hit.position > total_len then
                raise Program_Error with
                  "Guiyom.Widget.Text_Field: layout hit position is out of range";
              end if;

              -- Typography positions are slice-local UTF-16 offsets.
              self.cursor_index :=
                byte_offset_from_utf16_offset (self.buffer, hit.position);
            end;
          else
            self.cursor_index := 0;
          end if;

          self.selection_anchor := self.cursor_index;
          if self.cursor_index /= cursor_before or else
             self.selection_anchor /= anchor_before
          then
            if self.editor_revision = Guiyom.Text_Input.Revision'last then
              self.cursor_index     := cursor_before;
              self.selection_anchor := anchor_before;
              raise Program_Error with
                "Guiyom.Widget.Text_Field: editor revision exhausted";
            end if;
            advance_editor_revision (self);
          end if;
          self.rebuild_layout;
          self.notify_cursor_rect_to_cim;
        end;
      end if;
    exception
      when others =>
        if locked then
          locked := False;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
    if locked then
      locked := False;
      Guiyom.Widget.release (token);
    end if;
    if not pointer_current then return; end if;
    self.update_scroll;
    self.flush_cursor_rect_to_cim;
    self.repaint;
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others => null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding function preflight_focus_state_locked
    (self    : in out Object;
     focused : Boolean)
  return Boolean is
  begin
    if focused and then not self.is_focused then
      if self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION then
        declare
          following : constant Guiyom.Text_Input.Activation_Epoch
                    := next_activation_epoch (self.next_activation_epoch);
          pragma Unreferenced (following);
        begin
          null;
        end;
      else
        -- Closing native callbacks still own this exact activation. A new
        -- focus request is unadmitted until provider retirement completes.
        return False;
      end if;
    end if;
    return True;
  end preflight_focus_state_locked;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    effects.repaint        :=
      effects.repaint or (self.is_cursor_visible /= focused);
    self.is_cursor_visible := focused;
    if focused then
      if not effects.was_focused and then
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION
      then
        if self.editor_revision = Guiyom.Text_Input.Revision'Last then
          self.editor_revision := Guiyom.Text_Input.INITIAL_REVISION;
        end if;
        self.activation_epoch      := self.next_activation_epoch;
        self.next_activation_epoch := self.next_activation_epoch + 1;
      end if;
      self.cim_cursor_rect_pending := False;
      effects.refresh_cursor       := True;
    elsif self.cim_provider_state = Guiyom.Widget.Provider_Unreserved then
      if self.is_composing then
        -- Storage remains owned but semantically inactive. No controlled string
        -- or vector allocation/finalization belongs in this logical commit.
        self.is_composing               := False;
        self.preedit_replace_start      := 0;
        self.preedit_replace_end        := 0;
        self.preedit_selection_anchor   := 0;
        self.preedit_cursor_byte_offset := 0;
        if self.editor_revision /= Guiyom.Text_Input.Revision'Last then
          advance_editor_revision (self);
        end if;
        self.transaction_refresh_revision := self.editor_revision;
        self.transaction_derived_revision := Guiyom.Text_Input.NO_REVISION;
        self.cim_cursor_rect_pending      := False;
        effects.refresh_text              := True;
        effects.repaint                   := True;
      end if;
      self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
    end if;
  end commit_focus_state_locked;

  overriding procedure settle_focus_effects
    (self    : in out Object;
     effects : in out Guiyom.Widget.Focus_Effects)
  is
    refresh     : constant Boolean := effects.refresh_text;
    cursor      : constant Boolean := effects.refresh_cursor;
    token       : Guiyom.Widget.Lock_Token;
    current     : Boolean := False;
    failed      : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;
  begin
    effects.refresh_text := False;
    begin
      Guiyom.Widget.settle_focus_effects (Guiyom.Widget.Object(self), effects);
    exception
      when failure : others =>
        Ada.Exceptions.Save_Occurrence (first_error, failure);
        failed := True;
    end;
    if refresh then
      begin
        reconcile_committed_text_presentation (self, suppress_failure => False);
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          else
            Guiyom.Widget.note_focus_failure
              (effects.failures, Guiyom.Widget.Focus_Effects_Cleanup, failure);
          end if;
      end;
    end if;
    if cursor then
      begin
        Guiyom.Widget.acquire_focus_context
          (self, effects.context, token, current);
        if current then
          begin
            self.notify_cursor_rect_to_cim;
          exception
            when others =>
              Guiyom.Widget.release (token);
              raise;
          end;
          Guiyom.Widget.release (token);
        end if;
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_error, failure);
            failed := True;
          else
            Guiyom.Widget.note_focus_failure
              (effects.failures, Guiyom.Widget.Focus_Effects_Cleanup, failure);
          end if;
      end;
    end if;
    if failed then Ada.Exceptions.Reraise_Occurrence (first_error); end if;
  end settle_focus_effects;



  -------------------------------------------------------------------------
  -- Layout and Rendering Engine Overrides
  -------------------------------------------------------------------------

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    pragma unreferenced (constraints);
    theme : Guiyom.Theme.Definition;
  begin
    leave_prepared_mode_locked (self);
    self.refresh_pending_text_presentation_locked;
    synchronize_theme_cache (self, theme);

    if self.layout = null then
      return (minimum   => (width => 0, height => 0),
              preferred => (width => 0, height => 0));
    end if;

    self.layout.set_max_width (-1);

    declare
      extents : Guiyom.Text_Layout.Extents := self.layout.get_extents;
      vertical_padding : constant Guiyom.Extent :=
        theme.metrics.control_padding_vertical;
      total_vertical_padding : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_multiply (vertical_padding, 2);
      width : constant Guiyom.Extent := PREFERRED_WIDTH;
      height : Guiyom.Extent;
    begin
      if self.placeholder_layout /= null then
        declare
          placeholder : constant Guiyom.Text_Layout.Extents :=
            self.placeholder_layout.get_extents;
        begin
          extents.height :=
            Guiyom.Coord'max (extents.height, placeholder.height);
        end;
      end if;

      height := Guiyom.Widget.saturating_add
        (Guiyom.Widget.to_extent (extents.height),
         total_vertical_padding);

      return (minimum   => (width => width, height => height),
              preferred => (width => width, height => height));
    end;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect) is
  begin
    leave_prepared_mode_locked (self);
    self.refresh_pending_text_presentation_locked;
    stage_cursor_geometry
      (self, (Guiyom.Widget.to_extent (allocated_rect.width),
              Guiyom.Widget.to_extent (allocated_rect.height)));
  end on_arrange;

  procedure draw_prepared_presentation
    (self : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    use Guiyom.Render_Commands;
    snapshot : constant Presentation_Access := self.prepared_presentation;
  begin
    if not prepared_cache_current_locked (self) then
      raise Program_Error with
        "Guiyom.Widget.Text_Field: stale prepared presentation cannot be drawn";
    end if;
    if not snapshot.visible then return; end if;
    declare
      theme : constant Guiyom.Theme.Definition := snapshot.theme;
      view_scale : constant Guiyom.Scale_Set := snapshot.scales;
    begin
    declare
      metrics : constant Guiyom.Theme.Metrics := theme.metrics;
      enabled : constant Boolean := snapshot.enabled;
      control_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (snapshot.allocation.width);
      control_height : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (snapshot.allocation.height);
      horizontal_padding : constant Guiyom.Extent :=
        Guiyom.Widget.Text_Field.horizontal_padding (theme);
      total_horizontal_padding : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_multiply (horizontal_padding, 2);
      clip_x : constant Guiyom.Extent :=
        Guiyom.Extent'min (horizontal_padding, control_width);
      clip_width : constant Guiyom.Extent :=
        control_width -
          Guiyom.Extent'min (control_width, total_horizontal_padding);
      requested_radius : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.control_corner_radius, view_scale.display_scale);
      radius : constant Guiyom.Extent :=
        clamped_radius (requested_radius, control_width, control_height);
      border_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (Guiyom.Widget.resolve_border_width
           (snapshot.border, metrics.control_border_width),
           view_scale.display_scale);
      focus_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.focus_ring_width, view_scale.display_scale);
      focus_offset : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.focus_ring_offset, view_scale.display_scale);
      bg_color : constant Guiyom.Color_RGBA :=
        (if not enabled
         then theme.palette.Control_Bg(Guiyom.Theme.Disabled)
         else theme.palette.view_background);
      border_color : constant Guiyom.Color_RGBA :=
      Guiyom.Widget.resolve_border_color
      (snapshot.border, theme.palette.Border);
    begin
      batch.commands.append
        (Command'
           (action          => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx             => 0,
            rry             => 0,
            rrw             => Guiyom.Coord(control_width),
            rrh             => Guiyom.Coord(control_height),
            rr_radius       => Guiyom.Coord(radius),
            rr_fill_color   => bg_color,
            rr_border_color => border_color,
            rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (snapshot.border,
                                              border_width))));

      if enabled and then snapshot.focus_visible and then
         control_width > 0 and then
         control_height > 0 and then
         focus_width > 0
      then
        declare
          ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
            ((0, 0, control_width, control_height), focus_offset);
          half_minor : constant Guiyom.Extent :=
            Guiyom.Extent'min (ring.width, ring.height) / 2;
          ring_radius : constant Guiyom.Extent :=
            radius + focus_offset;
          ring_stroke : constant Guiyom.Extent :=
            Guiyom.Extent'min (focus_width, half_minor);
        begin
          if ring_stroke > 0 then
            batch.commands.append
              (Guiyom.Render_Commands.Command'
                 (action          => Guiyom.Render_Commands.Round_Rect,
                  rrx             => ring.x,
                  rry             => ring.y,
                  rrw             => ring.width,
                  rrh             => ring.height,
                  rr_radius       => Guiyom.Coord(ring_radius),
                  rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
                  rr_border_color => theme.palette.Focus_Ring,
                  rr_border_width => Guiyom.Coord(ring_stroke)));
          end if;
        end;
      end if;


      if snapshot.factory = null then
        return;
      end if;
      batch.commands.append (Command'(action => Save));
      batch.commands.append
        (Command'(action => Clip_Rect,
                  cx => Guiyom.Coord(clip_x), cy => 0,
                  cw => Guiyom.Coord(clip_width),
                  ch => Guiyom.Coord(control_height)));
      for index in 1 .. Natural(snapshot.boxes.Length) loop
        declare
          box : constant Presentation_Box := snapshot.boxes.Element(index);
        begin
          if box.kind /= Preedit_Underline_Box then
            batch.commands.append
              (Command'(action => Rect_As_Float,
                        rx_f => Float(snapshot.origin_x) +
                          Float(box.bounds.x),
                        ry_f => Float(snapshot.text_y),
                        rw_f => Float(box.bounds.width),
                        rh_f => Float(snapshot.text_height),
                        rf_fill_color =>
                          theme.palette.Primary_Bg(Guiyom.Theme.Hovered)));
          end if;
        end;
      end loop;
      declare
        resource : Guiyom.Render_Resources.Paragraph_Reference;
      begin
        Guiyom.Render_Resources.acquire (snapshot.paragraph, resource);
        Guiyom.Render_Commands.append_draw_paragraph
          (batch, resource, snapshot.origin_x, Guiyom.Coord(snapshot.text_y));
        Guiyom.Render_Resources.clear (resource);
      exception
        when others =>
          Guiyom.Render_Resources.clear (resource);
          raise;
      end;
      declare
        scale_value : constant Float := Float(view_scale.display_scale.numerator)
          / Float(view_scale.display_scale.denominator);
        stroke : constant Float := Float'max
          (1.0, CARET_MINIMUM_PHYSICAL_WIDTH / scale_value);
      begin
        for index in 1 .. Natural(snapshot.boxes.Length) loop
          declare
            box : constant Presentation_Box := snapshot.boxes.Element(index);
          begin
            if box.kind = Preedit_Underline_Box then
              batch.commands.append
                (Command'(action => Rect_As_Float,
                          rx_f => Float(snapshot.origin_x) +
                            Float(box.bounds.x),
                          ry_f => Float(snapshot.text_y) +
                            Float(snapshot.text_height) - stroke,
                          rw_f => Float(box.bounds.width),
                          rh_f => stroke, rf_fill_color => theme.palette.Text));
            end if;
          end;
        end loop;
        if snapshot.cursor_visible then
          batch.commands.append
            (Command'(action => Rect_As_Float,
                      rx_f => Float(snapshot.origin_x) + snapshot.cursor_offset,
                      ry_f => Float(snapshot.text_y), rw_f => stroke,
                      rh_f => Float(snapshot.text_height),
                      rf_fill_color => theme.palette.Text));
        end if;
      end;
      batch.commands.append (Command'(action => Restore));
    end;
    end;
  end draw_prepared_presentation;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    use Guiyom.Render_Commands;
    view_scale : constant Guiyom.Scale_Set := self.get_scales;
    theme      : Guiyom.Theme.Definition;
  begin
    require_live_presentation_locked (self);
    if self.prepared_mode then
      draw_prepared_presentation (self, batch);
      self.complete_pending_text_presentation_locked
        (self.prepared_presentation.editor_revision);
      return;
    end if;
    self.refresh_pending_text_presentation_locked;
    if self.transaction_refresh_revision /=
         Guiyom.Text_Input.NO_REVISION and then
       self.transaction_derived_revision = self.transaction_refresh_revision
    then
      self.complete_pending_text_presentation_locked
        (self.transaction_refresh_revision);
    end if;
    synchronize_theme_cache (self, theme);

    -- Called through Guiyom.Widget.draw, which already holds the widget lock
    -- token for the duration of this override.
    if not self.is_visible then
      return;
    end if;

    declare
      metrics : constant Guiyom.Theme.Metrics := theme.metrics;
      enabled : constant Boolean := self.is_enabled;
      control_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (self.width);
      control_height : constant Guiyom.Extent :=
        Guiyom.Widget.to_extent (self.height);
      horizontal_padding : constant Guiyom.Extent :=
        Guiyom.Widget.Text_Field.horizontal_padding (theme);
      total_horizontal_padding : constant Guiyom.Extent :=
        Guiyom.Widget.saturating_multiply (horizontal_padding, 2);
      clip_x : constant Guiyom.Extent :=
        Guiyom.Extent'min (horizontal_padding, control_width);
      clip_width : constant Guiyom.Extent :=
        control_width -
          Guiyom.Extent'min (control_width, total_horizontal_padding);
      requested_radius : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.control_corner_radius, view_scale.display_scale);
      radius : constant Guiyom.Extent :=
        clamped_radius (requested_radius, control_width, control_height);
      border_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (Guiyom.Widget.resolve_border_width
           (self.border_policy, metrics.control_border_width),
           view_scale.display_scale);
      focus_width : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.focus_ring_width, view_scale.display_scale);
      focus_offset : constant Guiyom.Extent :=
        Guiyom.Widget.to_physical_extent
          (metrics.focus_ring_offset, view_scale.display_scale);
      origin_x : constant Guiyom.Coord :=
        text_origin_x (horizontal_padding, self.scroll_offset);
      bg_color : constant Guiyom.Color_RGBA :=
        (if not enabled
         then theme.palette.Control_Bg(Guiyom.Theme.Disabled)
         else theme.palette.view_background);
      border_color : constant Guiyom.Color_RGBA :=
      Guiyom.Widget.resolve_border_color
      (self.border_policy, theme.palette.Border);
    begin
      batch.commands.append
        (Command'
           (action          => Guiyom.Render_Commands.Inset_Round_Rect,
            rrx             => 0,
            rry             => 0,
            rrw             => Guiyom.Coord(control_width),
            rrh             => Guiyom.Coord(control_height),
            rr_radius       => Guiyom.Coord(radius),
            rr_fill_color   => bg_color,
            rr_border_color => border_color,
            rr_border_width => Guiyom.Coord
            (Guiyom.Widget.border_paint_width (self.border_policy,
                                              border_width))));

      if enabled and then self.is_focus_visible and then
         control_width > 0 and then
         control_height > 0 and then
         focus_width > 0
      then
        declare
          ring : constant Guiyom.Rect := Guiyom.Widget.expand_focus_rectangle
            ((0, 0, control_width, control_height), focus_offset);
          half_minor : constant Guiyom.Extent :=
            Guiyom.Extent'min (ring.width, ring.height) / 2;
          ring_radius : constant Guiyom.Extent :=
            radius + focus_offset;
          ring_stroke : constant Guiyom.Extent :=
            Guiyom.Extent'min (focus_width, half_minor);
        begin
          if ring_stroke > 0 then
            batch.commands.append
              (Guiyom.Render_Commands.Command'
                 (action          => Guiyom.Render_Commands.Round_Rect,
                  rrx             => ring.x,
                  rry             => ring.y,
                  rrw             => ring.width,
                  rrh             => ring.height,
                  rr_radius       => Guiyom.Coord(ring_radius),
                  rr_fill_color   => Guiyom.COLOR_TRANSPARENT,
                  rr_border_color => theme.palette.Focus_Ring,
                  rr_border_width => Guiyom.Coord(ring_stroke)));
          end if;
        end;
      end if;

      if self.layout = null then
        return;
      end if;

      declare
        extents : Guiyom.Text_Layout.Extents := self.layout.get_extents;
      begin
        -- Use placeholder height as the minimum caret/text height while
        -- drawing.
        if self.placeholder_layout /= null then
          declare
            p_extents : constant Guiyom.Text_Layout.Extents :=
              self.placeholder_layout.get_extents;
          begin
            extents.height :=
              Guiyom.Coord'max (extents.height, p_extents.height);
          end;
        end if;

        declare
          text_height : constant Guiyom.Extent :=
            Guiyom.Widget.to_extent (extents.height);
          text_y : constant Guiyom.Extent :=
            (if control_height > text_height
             then (control_height - text_height) / 2
             else 0);

          procedure draw_preedit_presentation
            (kind : Guiyom.Text_Input.Presentation_Kind)
          is
            replace_start_utf16 : Natural;
            scale_value : constant Float :=
              Float(view_scale.display_scale.numerator) /
              Float(view_scale.display_scale.denominator);
            underline_height : constant Float := Float'max
              (1.0, CARET_MINIMUM_PHYSICAL_WIDTH / scale_value);
          begin
            if not self.is_composing then
              return;
            end if;

            replace_start_utf16 :=
              exact_utf16_offset (self.buffer, self.preedit_replace_start);

            for attribute of self.preedit_attributes loop
              if attribute.kind = kind and then
                 attribute.start_offset < attribute.end_offset
              then
                declare
                  start_idx : constant Natural :=
                    replace_start_utf16 + exact_utf16_offset
                      (self.preedit_buffer, Natural(attribute.start_offset));
                  end_idx : constant Natural :=
                    replace_start_utf16 + exact_utf16_offset
                      (self.preedit_buffer, Natural(attribute.end_offset));
                  boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
                    self.layout.get_rects_for_range
                      (start_idx   => start_idx,
                       end_idx     => end_idx,
                       height_mode => Guiyom.Text_Layout.Max,
                       width_mode  => Guiyom.Text_Layout.Max);
                begin
                  for box of boxes loop
                    case kind is
                      when Guiyom.Text_Input.Highlight =>
                        batch.commands.append
                          (Command'
                             (action => Guiyom.Render_Commands.Rect_As_Float,
                              rx_f => Float(origin_x) +
                                Float(box.bounds.x),
                              ry_f => Float(text_y),
                              rw_f => Float(box.bounds.width),
                              rh_f => Float(text_height),
                              rf_fill_color =>

                                  (theme.palette.Primary_Bg
                                     (Guiyom.Theme.Hovered))));

                      when Guiyom.Text_Input.Underline =>
                        batch.commands.append
                          (Command'
                             (action => Guiyom.Render_Commands.Rect_As_Float,
                              rx_f => Float(origin_x) +
                                Float(box.bounds.x),
                              ry_f => Float(text_y) + Float(text_height) -
                                underline_height,
                              rw_f => Float(box.bounds.width),
                              rh_f => underline_height,
                              rf_fill_color => theme.palette.Text));
                    end case;
                  end loop;
                end;
              end if;
            end loop;
          end draw_preedit_presentation;
        begin
          batch.commands.append
            (Command'(action => Guiyom.Render_Commands.Save));

          batch.commands.append
            (Command'
               (action => Guiyom.Render_Commands.Clip_Rect,
                cx     => Guiyom.Coord(clip_x),
                cy     => 0,
                cw     => Guiyom.Coord(clip_width),
                ch     => Guiyom.Coord(control_height)));

          if self.utf16_cursor_index /= self.utf16_selection_anchor then
            declare
              start_idx : constant Natural :=
                Natural'min
                  (self.utf16_cursor_index,
                   self.utf16_selection_anchor);
              end_idx : constant Natural :=
                Natural'max
                  (self.utf16_cursor_index,
                   self.utf16_selection_anchor);
              boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
                self.layout.get_rects_for_range
                  (start_idx   => start_idx,
                   end_idx     => end_idx,
                   height_mode => Guiyom.Text_Layout.Max,
                   width_mode  => Guiyom.Text_Layout.Max);
              sel_color : constant Guiyom.Color_RGBA :=

                  (theme.palette.Primary_Bg(Guiyom.Theme.Hovered));
            begin
              for b of boxes loop
                batch.commands.append
                  (Command'
                     (action         => Guiyom.Render_Commands.Rect_As_Float,
                      rx_f           =>
                        Float(origin_x) + Float(b.bounds.x),
                      ry_f           => Float(text_y),
                      rw_f           => Float(b.bounds.width),
                      rh_f           => Float(text_height),
                      rf_fill_color  => sel_color));
              end loop;
            end;
          end if;

          draw_preedit_presentation (Guiyom.Text_Input.Highlight);

          if Length (self.buffer) = 0 and then
             not self.is_composing and then
             self.placeholder_layout /= null
          then
            declare
              resource : Guiyom.Render_Resources.Paragraph_Reference;
            begin
              self.placeholder_layout.retain_paragraph_resource (resource);
              Guiyom.Render_Commands.append_draw_paragraph
                (batch, resource, origin_x, Guiyom.Coord(text_y));
              Guiyom.Render_Resources.clear (resource);
            exception
              when others =>
                Guiyom.Render_Resources.clear (resource);
                raise;
            end;
          else
            declare
              resource : Guiyom.Render_Resources.Paragraph_Reference;
            begin
              self.layout.retain_paragraph_resource (resource);
              Guiyom.Render_Commands.append_draw_paragraph
                (batch, resource, origin_x, Guiyom.Coord(text_y));
              Guiyom.Render_Resources.clear (resource);
            exception
              when others =>
                Guiyom.Render_Resources.clear (resource);
                raise;
            end;
          end if;

          draw_preedit_presentation (Guiyom.Text_Input.Underline);

          if self.is_cursor_visible then
            declare
              cursor_x_f : constant Float :=
                self.get_cursor_offset_as_float;
              scale_value : constant Float :=
                Float(view_scale.display_scale.numerator) /
                Float(view_scale.display_scale.denominator);
              caret_w_f : constant Float := Float'max
                (1.0,
                 CARET_MINIMUM_PHYSICAL_WIDTH / scale_value);
              center_x_f : constant Float :=
                Float(origin_x) + cursor_x_f;
            begin
              batch.commands.append
                (Command'
                   (action        => Guiyom.Render_Commands.Rect_As_Float,
                    rx_f          => center_x_f,
                    ry_f          => Float(text_y),
                    rw_f          => caret_w_f,
                    rh_f          => Float(text_height),
                    rf_fill_color => theme.palette.Text));
            end;
          end if;

          batch.commands.append
            (Command'(action => Guiyom.Render_Commands.Restore));
        end;
      end;
    end;
  end on_draw;

end Guiyom.Widget.Text_Field;
