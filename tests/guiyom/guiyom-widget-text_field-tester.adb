with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Text_Layout.Reference_Provider;
-- ============================================================================
-- guiyom-widget-text_field-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Guiyom.Text_Layout;

with Guiyom.Widget.Text_Input_Cim.Tester;
package body Guiyom.Widget.Text_Field.Tester is

  use type Guiyom.Protocol.Widget_Lifecycle.State;

  function capture_prepared_presentation_for_test
    (self : in out Object;
     expected_boundary : not null Guiyom.Widget.Widget_Access)
  return Presentation_Observation
  is
    lease : Guiyom.Widget.Boundary_Lease;
    acquired : Boolean;
    result : Presentation_Observation;
  begin
    Guiyom.Widget.try_acquire_on_boundary
      (self, expected_boundary, lease, acquired);
    if not acquired then
      raise Program_Error with "Field payload observation lost exact boundary";
    end if;
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
        self.reclaim_requested
      then
        raise Program_Error with "Field payload observation after retirement";
      end if;
      require_layout_ownership_locked (self);
      if self.prepared_presentation /= null then
        result.present := True;
        result.has_geometry := self.prepared_presentation.has_geometry;
        result.designated_bytes :=
          (Long_Long_Integer(self.prepared_presentation.all'Size) +
           System.Storage_Unit - 1) / System.Storage_Unit;
        if result.has_geometry then
          result.box_count := Natural(self.prepared_presentation.boxes.Length);
          result.geometry_capacity :=
            Natural(self.prepared_presentation.boxes.Capacity);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (lease);
        raise;
    end;
    Guiyom.Widget.release (lease);
    return result;
  end capture_prepared_presentation_for_test;



  procedure set_cim_focus_probe_for_test
    (self      : in out Object;
     probe     : Focus_Probe;
     user_data : System.Address) is
  begin
    Guiyom.Widget.Text_Input_Cim.Tester.set_focus_probe
      (self.cim_context, Guiyom.Widget.Text_Input_Cim.Focus_Probe(probe),
       user_data);
  end set_cim_focus_probe_for_test;

  function provider_focused_for_test (self : in out Object) return Boolean
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    result := self.cim_provider_state /= Guiyom.Widget.Provider_Unreserved;
    Guiyom.Widget.release (token);
    return result;
  end provider_focused_for_test;

  function build_cim_key_event_for_test
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent is
  begin
    return build_cim_key_event (event_type, key);
  end build_cim_key_event_for_test;

  use type Guiyom.Text_Input.Revision;
  use type Guiyom.Text_Layout.Layout_Access;

  procedure capture_layout_colors_for_test
    (self              : in out Object;
     text_color        : out Guiyom.Color_RGBA;
     placeholder_color : out Guiyom.Color_RGBA;
     layouts_ready     : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      layouts_ready :=
        self.layout /= null and then self.placeholder_layout /= null;

      if layouts_ready then
        text_color        := self.layout.get_text_color;
        placeholder_color := self.placeholder_layout.get_text_color;
      else
        text_color        := Guiyom.COLOR_TRANSPARENT;
        placeholder_color := Guiyom.COLOR_TRANSPARENT;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_colors_for_test;

  procedure capture_theme_cache_for_test
    (self     : in out Object;
     valid    : out Boolean;
     revision : out Guiyom.Theme.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      valid    := self.theme_cache_valid;
      revision := self.seen_theme_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_theme_cache_for_test;

  procedure capture_layout_font_for_test
    (self          : in out Object;
     font          : out Guiyom.Fonts.Description;
     layouts_ready : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      layouts_ready :=
        self.layout /= null and then self.placeholder_layout /= null;

      if layouts_ready then
        font := self.layout.get_font_description;
      else
        font := Guiyom.Theme.default_definition.typography.default_font;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_font_for_test;

  procedure capture_layout_presence_for_test
    (self                : in out Object;
     has_layout          : out Boolean;
     has_placeholder     : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      has_layout      := self.layout /= null;
      has_placeholder := self.placeholder_layout /= null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_presence_for_test;

  procedure clear_layout_pointers_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.layout             := null;
      self.placeholder_layout := null;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end clear_layout_pointers_for_test;

  procedure capture_layout_identity_for_test
    (self                : in out Object;
     layout_address      : out System.Address;
     placeholder_address : out System.Address;
     layouts_ready       : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      layouts_ready :=
        self.layout /= null and then self.placeholder_layout /= null;

      if layouts_ready then
        layout_address      := self.layout.all'address;
        placeholder_address := self.placeholder_layout.all'address;
      else
        layout_address      := System.NULL_ADDRESS;
        placeholder_address := System.NULL_ADDRESS;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_identity_for_test;

  procedure capture_cursor_state_for_test
    (self             : in out Object;
     cursor_index     : out Natural;
     selection_anchor : out Natural;
     cursor_offset    : out Guiyom.Coord;
     scroll_offset    : out Guiyom.Coord)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      cursor_index     := self.cursor_index;
      selection_anchor := self.selection_anchor;
      scroll_offset    := self.scroll_offset;
      cursor_offset    := Guiyom.Coord
        (Float'rounding (self.get_cursor_offset_as_float));
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_cursor_state_for_test;

  procedure capture_cursor_geometry_query_for_test
    (self      : in out Object;
     available : out Boolean;
     start_idx : out Natural;
     end_idx   : out Natural;
     is_at_end : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.cursor_geometry_query_range
        (available, start_idx, end_idx, is_at_end);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_cursor_geometry_query_for_test;

  function preedit_cursor_byte_offset_for_test (self : in out Object)
  return Natural
  is
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.preedit_cursor_byte_offset;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return result;
  end preedit_cursor_byte_offset_for_test;

  function preedit_text_for_test (self : in out Object) return String
  is
    result : Ada.Strings.Unbounded.Unbounded_String;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      -- Observe semantic preedit, not inactive reusable owned storage.
      if self.is_composing then result := self.preedit_buffer; end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return Ada.Strings.Unbounded.to_string (result);
  end preedit_text_for_test;

  function preedit_attribute_count_for_test (self : in out Object)
  return Natural
  is
    result : Natural;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      result := Natural(self.preedit_attributes.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end preedit_attribute_count_for_test;

  procedure capture_preedit_range_for_test
    (self             : in out Object;
     replace_start    : out Natural;
     replace_end      : out Natural;
     selection_anchor : out Natural;
     cursor_offset    : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      replace_start    := self.preedit_replace_start;
      replace_end      := self.preedit_replace_end;
      selection_anchor := self.preedit_selection_anchor;
      cursor_offset    := self.preedit_cursor_byte_offset;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_preedit_range_for_test;

  procedure apply_cim_text_transaction_for_test
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status) is
  begin
    self.apply_cim_text_transaction (transaction, status);
  end apply_cim_text_transaction_for_test;

  procedure capture_cim_text_snapshot_for_test
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status) is
  begin
    self.capture_cim_text_snapshot (snapshot, status);
  end capture_cim_text_snapshot_for_test;

  function accept_generated_text_for_test
    (self : in out Object;
     text : String) return Boolean is
  begin
    return accept_generated_text (self, text);
  end accept_generated_text_for_test;

  procedure capture_native_text_snapshot_for_test
    (self          : in out Object;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status;
     require_focus : Boolean := True) is
  begin
    capture_text_snapshot_internal
      (self, require_focus => require_focus,
       snapshot => snapshot, status => status);
  end capture_native_text_snapshot_for_test;

  procedure apply_native_text_transaction_for_test
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     status        : out Guiyom.Text_Input.Status;
     require_focus : Boolean := True) is
  begin
    apply_text_transaction_internal
      (self, transaction, require_focus => require_focus, status => status);
  end apply_native_text_transaction_for_test;

  procedure pause_next_text_transaction_staging_for_test
    (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.text_transaction_staging_paused_for_test := False;
      self.pause_text_transaction_staging_for_test := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end pause_next_text_transaction_staging_for_test;

  function wait_for_text_transaction_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.text_transaction_staging_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.text_transaction_staging_paused_for_test;
  end wait_for_text_transaction_staging_pause_for_test;

  procedure resume_text_transaction_staging_for_test
    (self : in out Object) is
  begin
    self.pause_text_transaction_staging_for_test := False;
  end resume_text_transaction_staging_for_test;

  procedure fail_next_text_refresh_after_commit_for_test
    (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.fail_next_text_refresh_after_commit_for_test := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end fail_next_text_refresh_after_commit_for_test;

  procedure fail_next_text_repaint_after_commit_for_test
    (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.fail_next_text_repaint_after_commit_for_test := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end fail_next_text_repaint_after_commit_for_test;

  procedure capture_text_refresh_state_for_test
    (self             : in out Object;
     pending          : out Boolean;
     failure_reported : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      pending :=
        self.transaction_refresh_revision /= Guiyom.Text_Input.NO_REVISION;
      failure_reported := self.transaction_refresh_failure_reported;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_text_refresh_state_for_test;

  procedure set_editor_revision_for_test
    (self     : in out Object;
     revision : Guiyom.Text_Input.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.editor_revision := revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_editor_revision_for_test;

  procedure set_next_activation_epoch_for_test
    (self  : in out Object;
     epoch : Guiyom.Text_Input.Activation_Epoch)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.next_activation_epoch := epoch;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_next_activation_epoch_for_test;

  procedure capture_input_authority_for_test
    (self            : in out Object;
     revision        : out Guiyom.Text_Input.Revision;
     activation      : out Guiyom.Text_Input.Activation_Epoch;
     next_activation : out Guiyom.Text_Input.Activation_Epoch)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      revision        := self.editor_revision;
      activation      := self.activation_epoch;
      next_activation := self.next_activation_epoch;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_input_authority_for_test;

  procedure select_all_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.selection_anchor /= 0 or else
         self.cursor_index /= Ada.Strings.Unbounded.Length (self.buffer)
      then
        self.selection_anchor := 0;
        self.cursor_index     := Ada.Strings.Unbounded.Length (self.buffer);
        self.rebuild_layout;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end select_all_for_test;

  procedure settle_known_layout_cleanup_for_test
    (self              : in out Object;
     factory           : Guiyom.Text_Layout_Factory.Factory_Access;
     known_live_layout : Guiyom.Text_Layout.Layout_Access)
  is
    use type Guiyom.Text_Layout_Factory.Factory_Access;
    token : Guiyom.Widget.Lock_Token;
    matched : Natural := 0;
  begin
    self.acquire (token);
    begin
      if factory = null or else known_live_layout = null then
        raise Program_Error with "Field fixture ownership proof is absent";
      end if;
      if self.layout_cleanup_failed and then
        self.layout_factory = factory and then self.layout = known_live_layout
      then matched := matched + 1; end if;
      if self.placeholder_cleanup_failed and then
        self.layout_factory = factory and then
        self.placeholder_layout = known_live_layout
      then matched := matched + 1; end if;
      if self.pending_layout_cleanup_failed and then
        self.pending_layout_factory = factory and then
        self.pending_layout = known_live_layout
      then matched := matched + 1; end if;
      if self.pending_placeholder_cleanup_failed and then
        self.pending_layout_factory = factory and then
        self.pending_placeholder_layout = known_live_layout
      then matched := matched + 1; end if;
      if matched /= 1 then
        raise Program_Error with "Field fixture ownership proof mismatch";
      end if;
      if self.layout_factory = factory and then
        self.layout = known_live_layout
      then self.layout_cleanup_failed := False;
      elsif self.layout_factory = factory and then
        self.placeholder_layout = known_live_layout
      then self.placeholder_cleanup_failed := False;
      elsif self.pending_layout_factory = factory and then
        self.pending_layout = known_live_layout
      then self.pending_layout_cleanup_failed := False;
      elsif self.pending_layout_factory = factory and then
        self.pending_placeholder_layout = known_live_layout
      then self.pending_placeholder_cleanup_failed := False;
      else
        raise Program_Error with "Field fixture proof disappeared";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end settle_known_layout_cleanup_for_test;

  function placeholder_cleanup_failed_for_test
    (self : in out Object) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    failed : Boolean;
  begin
    self.acquire (token);
    failed := self.placeholder_cleanup_failed;
    Guiyom.Widget.release (token);
    return failed;
  end placeholder_cleanup_failed_for_test;

  procedure acknowledge_consumed_placeholder_for_test (self : in out Object)
  is
    use type Guiyom.Text_Layout_Factory.Factory_Access;
    state : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Text_Layout.Reference_Provider.diagnostics;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.layout_factory /=
           Guiyom.Text_Layout.Reference_Provider.get_factory or else
         state.consumed_destroy_failures /= 1 or else
         state.predestructive_destroy_failures /= 0 or else
         self.layout_cleanup_failed or else
         self.pending_layout_cleanup_failed or else
         self.pending_placeholder_cleanup_failed or else
         self.pending_layout /= null or else
         self.pending_placeholder_layout /= null
      then
        raise Program_Error with "Field consumed fixture proof mismatch";
      end if;
      -- Never inspect the possibly dangling value. The fixture proved that
      -- this first (placeholder) destroy consumed it before reporting failure.
      self.placeholder_layout := null;
      self.placeholder_cleanup_failed := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end acknowledge_consumed_placeholder_for_test;

end Guiyom.Widget.Text_Field.Tester;
