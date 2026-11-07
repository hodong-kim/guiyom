-- ============================================================================
-- guiyom-widget-text_field-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Cim;
with Cim.C.Text;
with Guiyom.Events;
with Guiyom.Theme;
with Guiyom.Text_Input;

package Guiyom.Widget.Text_Field.Tester is


  -- Scalar payload observation for a fixture-proven live presentation only.
  -- Never use this after ambiguous release to infer pointer validity.
  type Presentation_Observation is record
    present          : Boolean := False;
    has_geometry     : Boolean := False;
    designated_bytes : Long_Long_Integer := 0;
    box_count        : Natural := 0;
    geometry_capacity : Natural := 0;
  end record;

  function capture_prepared_presentation_for_test
    (self : in out Object;
     expected_boundary : not null Guiyom.Widget.Widget_Access)
  return Presentation_Observation;

  type Focus_Probe is access procedure
    (focused : Boolean; user_data : System.Address);

  procedure set_cim_focus_probe_for_test
    (self      : in out Object;
     probe     : Focus_Probe;
     user_data : System.Address);

  function provider_focused_for_test (self : in out Object) return Boolean;

  function build_cim_key_event_for_test
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent;

  procedure capture_layout_colors_for_test
    (self              : in out Object;
     text_color        : out Guiyom.Color_RGBA;
     placeholder_color : out Guiyom.Color_RGBA;
     layouts_ready     : out Boolean);

  procedure capture_theme_cache_for_test
    (self     : in out Object;
     valid    : out Boolean;
     revision : out Guiyom.Theme.Revision);

  procedure capture_layout_font_for_test
    (self          : in out Object;
     font          : out Guiyom.Fonts.Description;
     layouts_ready : out Boolean);

  procedure capture_layout_presence_for_test
    (self                : in out Object;
     has_layout          : out Boolean;
     has_placeholder     : out Boolean);

  procedure clear_layout_pointers_for_test (self : in out Object);

  procedure capture_layout_identity_for_test
    (self                : in out Object;
     layout_address      : out System.Address;
     placeholder_address : out System.Address;
     layouts_ready       : out Boolean);

  procedure capture_cursor_state_for_test
    (self             : in out Object;
     cursor_index     : out Natural;
     selection_anchor : out Natural;
     cursor_offset    : out Guiyom.Coord;
     scroll_offset    : out Guiyom.Coord);

  procedure capture_cursor_geometry_query_for_test
    (self      : in out Object;
     available : out Boolean;
     start_idx : out Natural;
     end_idx   : out Natural;
     is_at_end : out Boolean);

  function preedit_cursor_byte_offset_for_test (self : in out Object)
  return Natural;

  function preedit_text_for_test (self : in out Object) return String;

  function preedit_attribute_count_for_test (self : in out Object)
  return Natural;

  procedure capture_preedit_range_for_test
    (self             : in out Object;
     replace_start    : out Natural;
     replace_end      : out Natural;
     selection_anchor : out Natural;
     cursor_offset    : out Natural);

  procedure apply_cim_text_transaction_for_test
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status);

  procedure capture_cim_text_snapshot_for_test
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status);

  function accept_generated_text_for_test
    (self : in out Object;
     text : String) return Boolean;

  procedure capture_native_text_snapshot_for_test
    (self          : in out Object;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status;
     require_focus : Boolean := True);

  procedure apply_native_text_transaction_for_test
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     status        : out Guiyom.Text_Input.Status;
     require_focus : Boolean := True);

  procedure pause_next_text_transaction_staging_for_test
    (self : in out Object);

  function wait_for_text_transaction_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_text_transaction_staging_for_test
    (self : in out Object);

  procedure fail_next_text_refresh_after_commit_for_test
    (self : in out Object);

  procedure fail_next_text_repaint_after_commit_for_test
    (self : in out Object);

  procedure capture_text_refresh_state_for_test
    (self             : in out Object;
     pending          : out Boolean;
     failure_reported : out Boolean);

  procedure set_editor_revision_for_test
    (self     : in out Object;
     revision : Guiyom.Text_Input.Revision);

  procedure set_next_activation_epoch_for_test
    (self  : in out Object;
     epoch : Guiyom.Text_Input.Activation_Epoch);

  procedure capture_input_authority_for_test
    (self            : in out Object;
     revision        : out Guiyom.Text_Input.Revision;
     activation      : out Guiyom.Text_Input.Activation_Epoch;
     next_activation : out Guiyom.Text_Input.Activation_Epoch);

  procedure select_all_for_test (self : in out Object);

  -- Only the local Fault_Layout_Factory may provide this exact pointer after
  -- its injected failure returned before touching the still-live allocation.
  -- This is fixture proof, not permission for product cleanup retries.
  procedure settle_known_layout_cleanup_for_test
    (self              : in out Object;
     factory           : Guiyom.Text_Layout_Factory.Factory_Access;
     known_live_layout : Guiyom.Text_Layout.Layout_Access);

  function placeholder_cleanup_failed_for_test
    (self : in out Object) return Boolean;

  -- Exact isolated Reference_Provider consumed-failure proof only. Also permits
  -- safe RED teardown when the broken product failed to preserve its flag.
  procedure acknowledge_consumed_placeholder_for_test (self : in out Object);

end Guiyom.Widget.Text_Field.Tester;
