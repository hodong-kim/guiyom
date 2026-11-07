-- ============================================================================
-- guiyom-widget-text_editor-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Real_Time;
with Cim;
with Cim.C.Text;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Text_Layout;
with Interfaces;

with Guiyom.Session_Internals;

package Guiyom.Widget.Text_Editor.Tester is

  function reserve_staging_slot_for_test (self : in out Object) return Natural;
  procedure release_staging_slot_for_test (self : in out Object; index : Positive);
  procedure selection_stage_for_test
    (self : in out Object; reserved, ready, emitting, failed : out Boolean);
  procedure pending_seed_for_test
    (self : in out Object; valid, captured : out Boolean);
  type Restage_Origin_Field is
    (Request_Origin, Boundary_Origin, Selection_Origin, Activation_Origin,
     Document_Origin, Text_Scale_Origin, Width_Origin, Horizontal_Origin);
  procedure perturb_pending_origin_for_test
    (self : in out Object; field : Restage_Origin_Field);
  -- Isolated scalar mismatch coverage where an ordinary API also replaces
  -- unrelated authority or offers a fresh presentation request.
  type Composition_Retain_Probe is limited private;
  procedure begin_composition_retain_saturation_for_test
    (self : in out Object; probe : in out Composition_Retain_Probe);
  procedure end_composition_retain_saturation_for_test
    (self : in out Object; probe : in out Composition_Retain_Probe;
     unchanged : out Boolean);
  -- The probe is used only while the semantic composition cannot be replaced.

  procedure set_selection_stage_pause_for_test
    (self : in out Object; emitter, settlement, offer : Boolean; submit : Boolean := False;
     reserve : Boolean := False);
  function selection_stage_paused_for_test
    (self : Object; emitter : Boolean := False; settlement : Boolean := False;
     submit : Boolean := False; reserve : Boolean := False)
    return Boolean;
  procedure fail_stage_emitter_for_test (self : in out Object);

  procedure probe_restage_cleanup_failure_for_test
    (self : in out Object; quarantined, independent_cleanup : out Boolean);

  procedure staging_failures_for_test
    (self : in out Object;
     primary, cleanup : out Ada.Strings.Unbounded.Unbounded_String);
  -- Caller first joins all staging users. Read existing bounded slot
  -- diagnostics, including already-clean slots, without a production hook.

  procedure pending_restage_for_test
    (self : in out Object; pending : out Boolean; status : out Viewport_Status);
  procedure set_restage_pause_for_test
    (self : in out Object; before_claim, before_submit : Boolean);
  function restage_is_paused_for_test
    (self : Object; before_claim : Boolean) return Boolean;
  procedure fail_next_restage_allocation_for_test (self : in out Object);

  procedure set_composition_seed_fault_for_test
    (self : in out Object; release_fault : Natural := 0;
     allocation : Boolean := False; tail : Boolean := False);
  function composition_references_for_test (self : in out Object) return Natural;
  function probe_focus_retain_saturation_for_test (self : in out Object) return Boolean;
  function probe_seed_boundary_fence_for_test (self : in out Object) return Boolean;
  function composition_identity_for_test (self : in out Object) return System.Address;
  procedure composition_seed_failure_for_test
    (self : in out Object; expected : System.Address;
     exact, uncertain : out Boolean; attempts : out Natural;
     primary, cleanup : out Ada.Strings.Unbounded.Unbounded_String);

  type Focus_Probe is access procedure
    (focused : Boolean; user_data : System.Address);

  procedure set_cim_focus_probe_for_test
    (self      : in out Object;
     probe     : Focus_Probe;
     user_data : System.Address);

  procedure close_cim_admission_for_test (self : in out Object);

  function provider_focused_for_test (self : in out Object) return Boolean;

  function captured_staging_count_for_test (self : in out Object) return Natural;
  procedure staging_owners_for_test
    (self : in out Object; occupied, quarantined : out Natural; faulted : out Boolean);
  -- Only after disabling a known non-consuming test-provider fault and joining
  -- every staging caller. This is not a production quarantine retry operation.
  procedure repair_staging_for_test (self : in out Object);

  procedure horizontal_state_for_test
    (self : in out Object; width, published_width, residual : out Guiyom.Extent);

  procedure vertical_goal_for_test
    (self : in out Object; valid, current : out Boolean; x : out Guiyom.Coord);

  type Projection_Kind_Array is array (1 .. 3) of Interfaces.Unsigned_8;
  type Projection_Offset_Array is array (1 .. 3) of Interfaces.Unsigned_64;

  function make_distance_work_for_test
    (self : in out Object;
     amount : Integer;
     horizontal : Integer := 0)
  return Guiyom.Session_Internals.Blocking_Work_Item_Access;
  procedure release_distance_work_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access);

  function request_wheel_async_for_test
    (self : in out Object;
     session : not null Guiyom.Session.Context_Access;
     lines : Integer;
     unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
     horizontal : Integer := 0)
  return Boolean;

  procedure wheel_state_for_test
    (self : in out Object;
     active : out Boolean;
     request_id : out Interfaces.Unsigned_64;
     remaining_delta : out Long_Long_Integer;
     status : out Viewport_Status);

  procedure exhaust_wheel_generation_for_test (self : in out Object);
  procedure pause_next_distance_publication_for_test (self : in out Object);
  function wait_for_distance_publication_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean;
  procedure resume_distance_publication_for_test (self : in out Object);
  procedure pause_next_wheel_completion_for_test (self : in out Object);
  function wait_for_wheel_completion_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean;
  procedure resume_wheel_completion_for_test (self : in out Object);

  procedure pause_next_viewport_staging_for_test (self : in out Object);

  function wait_for_viewport_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_viewport_staging_for_test (self : in out Object);

  procedure set_drag_deadline_for_test
    (self : in out Object; deadline : Ada.Real_Time.Time);
  function drag_deadline_for_test (self : in out Object) return Ada.Real_Time.Time;

  procedure pause_next_drag_retirement_for_test (self : in out Object);
  function wait_for_drag_retirement_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean;
  procedure resume_drag_retirement_for_test (self : in out Object);

  procedure pause_next_caret_admission_for_test (self : in out Object);
  function wait_for_caret_admission_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean;
  procedure filter_caret_admission_pause_for_test
    (self : in out Object; x : Guiyom.Coord);
  procedure resume_caret_admission_for_test (self : in out Object);

  procedure pause_next_drag_placement_for_test (self : in out Object);

  function wait_for_drag_placement_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_drag_placement_for_test (self : in out Object);

  procedure pause_next_caret_staging_for_test (self : in out Object);

  function wait_for_caret_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_caret_staging_for_test (self : in out Object);

  procedure pause_next_input_window_staging_for_test (self : in out Object);

  function wait_for_input_window_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_input_window_staging_for_test (self : in out Object);

  function request_input_window_async_for_test
    (self      : in out Object;
     session   : not null Guiyom.Session.Context_Access;
     anchor    : Guiyom.Text_Document.Offset;
     focus     : Guiyom.Text_Document.Offset) return Boolean;

  procedure capture_text_snapshot_for_test
    (self     : in out Object;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status);

  function build_cim_key_event_for_test
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent;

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

  procedure begin_focus_deactivation_for_test (self : in out Object);

  function input_document_revision_for_test
    (self : in out Object) return Guiyom.Text_Document.Revision;

  function cim_provider_focused_for_test
    (self : in out Object) return Boolean;

  procedure set_input_revision_for_test
    (self : in out Object; revision : Guiyom.Text_Input.Revision);

  procedure input_authority_for_test
    (self             : in out Object;
     revision         : out Guiyom.Text_Input.Revision;
     activation_epoch : out Guiyom.Text_Input.Activation_Epoch);

  procedure apply_text_transaction_for_test
    (self        : in out Object;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status);

  function max_segment_bytes_for_test return Guiyom.Text_Document.Offset;

  procedure read_composition_projection_for_test
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Input.Offset;
     composition       : Guiyom.Text_Input.Composition;
     projected_start   : Guiyom.Text_Input.Offset;
     requested_bytes   : Guiyom.Text_Input.Offset;
     text              : out Ada.Strings.Unbounded.Unbounded_String;
     next_projected    : out Guiyom.Text_Input.Offset;
     complete          : out Boolean;
     result            : out Viewport_Status);

  procedure composition_projection_for_test
    (document_extent  : Guiyom.Text_Input.Offset;
     composition      : Guiyom.Text_Input.Composition;
     status           : out Guiyom.Text_Input.Status;
     span_count       : out Natural;
     projected_extent : out Guiyom.Text_Input.Offset;
     kinds            : out Projection_Kind_Array;
     projected_starts : out Projection_Offset_Array;
     projected_ends   : out Projection_Offset_Array;
     source_starts    : out Projection_Offset_Array;
     source_ends      : out Projection_Offset_Array);

  procedure input_state_for_test
    (self                       : in out Object;
     selection                  : out Guiyom.Text_Input.Selection;
     composition_active         : out Boolean;
     composition_text_bytes     : out Natural;
     composition_replace_start  : out Guiyom.Text_Input.Offset;
     composition_replace_end    : out Guiyom.Text_Input.Offset;
     composition_attribute_count : out Natural);

  procedure input_window_for_test
    (self                 : in out Object;
     request_generation   : out Interfaces.Unsigned_64;
     published_generation : out Interfaces.Unsigned_64;
     valid                : out Boolean;
     text                 : out Ada.Strings.Unbounded.Unbounded_String;
     text_start           : out Guiyom.Text_Document.Offset;
     document_extent      : out Guiyom.Text_Document.Offset;
     anchor               : out Guiyom.Text_Document.Offset;
     focus                : out Guiyom.Text_Document.Offset;
     document_revision    : out Guiyom.Text_Document.Revision);

  function request_caret_async_for_test
    (self    : in out Object;
     session : not null Guiyom.Session.Context_Access;
     x       : Guiyom.Coord;
     y       : Guiyom.Coord;
     extend_selection : Boolean := False;
     pointer_qualified : Boolean := False) return Boolean;

  function request_caret_key_async_for_test
    (self    : in out Object;
     session : not null Guiyom.Session.Context_Access;
     key     : Guiyom.Events.Standard_Key;
     extend_selection : Boolean := False) return Boolean;

  procedure caret_for_test
    (self                 : in out Object;
     request_generation   : out Interfaces.Unsigned_64;
     published_generation : out Interfaces.Unsigned_64;
     valid                : out Boolean;
     position             : out Guiyom.Text_Document.Offset;
     affinity             : out Guiyom.Text_Layout.Text_Affinity;
     x                    : out Guiyom.Coord;
     y                    : out Guiyom.Coord;
     height               : out Guiyom.Extent;
     document_revision    : out Guiyom.Text_Document.Revision);

  procedure invalidate_theme_for_test (self : in out Object);

  function published_text_scale_factor_for_test
    (self : in out Object) return Guiyom.Rational_Scale;

  procedure snapshot_for_test
    (self                    : in out Object;
     request_generation      : out Interfaces.Unsigned_64;
     published_generation    : out Interfaces.Unsigned_64;
     first_line_start        : out Guiyom.Text_Document.Offset;
     vertical_residual       : out Guiyom.Extent;
     viewport_height         : out Guiyom.Extent;
     line_count              : out Natural;
     staged_bytes            : out Guiyom.Text_Document.Offset;
     document_revision       : out Guiyom.Text_Document.Revision;
     paragraph_resource_count : out Natural);

  function projection_active_for_test (self : in out Object) return Boolean;

  procedure projected_line_for_test
    (self          : in out Object;
     index         : Positive;
     line_start    : out Guiyom.Text_Input.Offset;
     segment_start : out Guiyom.Text_Input.Offset;
     segment_end   : out Guiyom.Text_Input.Offset;
     y             : out Guiyom.Coord;
     height        : out Guiyom.Extent;
     valid         : out Boolean);

  procedure line_for_test
    (self          : in out Object;
     index         : Positive;
     line_start    : out Guiyom.Text_Document.Offset;
     segment_start : out Guiyom.Text_Document.Offset;
     segment_end   : out Guiyom.Text_Document.Offset;
     y             : out Guiyom.Coord;
     height        : out Guiyom.Extent;
     valid         : out Boolean);

  procedure resolve_segment_for_test
    (self              : in out Object;
     line_start        : Guiyom.Text_Document.Offset;
     horizontal_anchor : Guiyom.Text_Document.Offset;
     segment_start     : out Guiyom.Text_Document.Offset;
     segment_end       : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status);

  function segment_stride_for_test return Guiyom.Text_Document.Offset;
  function max_viewport_paragraphs_for_test return Positive;
  function max_viewport_staged_bytes_for_test
    return Guiyom.Text_Document.Offset;
  function max_viewport_discovery_bytes_for_test
    return Guiyom.Text_Document.Offset;

private

  type Composition_Retain_Probe is limited record
    value : Composition_State_Access := null;
    prior : Guiyom.Text_Input.Composition_Storage.Reference_Count := 0;
  end record;

end Guiyom.Widget.Text_Editor.Tester;
