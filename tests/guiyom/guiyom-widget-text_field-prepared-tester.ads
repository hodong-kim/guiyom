-- ============================================================================
-- guiyom-widget-text_field-prepared-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Text_Field.Tester;

package Guiyom.Widget.Text_Field.Prepared.Tester is

  -- Test-only visibility bridge to the unchanged Widget composition rule.
  -- Pure scalar oracle; no widget, Candidate, Provider or receipt is changed.
  function compose_intrinsic_value_for_test
    (value : Intrinsic_Value;
     policy : Guiyom.Size_Policy;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result;

  type Hidden_Cache_Observation is record
    receipt_present, intrinsic_receipt, local_visible : Boolean := False;
    intrinsic_value_ready : Boolean := False;
    numeric_without_layouts : Boolean := False;
    current_root_revision, published_root_revision : Interfaces.Unsigned_64 := 0;
    current_input_revision, published_input_revision : Interfaces.Unsigned_64 := 0;
    current_editor_revision, published_editor_revision :
      Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    current_activation_epoch, published_activation_epoch :
      Guiyom.Text_Input.Activation_Epoch := Guiyom.Text_Input.NO_ACTIVATION;
    strict_current : Boolean := False;
  end record;

  -- Read-only observation of a known-live Field after the fixture has proved
  -- its complete current tree under the uninterrupted original root LCBS.
  -- This neither qualifies an old root stamp nor changes any receipt/resource.
  function observe_hidden_cache_locked_for_test
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access)
    return Hidden_Cache_Observation;

  type Intrinsic_Refusal_Kind is
    (Missing_Provenance, Null_Factory, Revoked_Mode, Revoked_Cache,
     Saturated_Input, Saturated_Root, Changed_Editor, Changed_Activation,
     Pending_Factory, Quarantined_Ownership);
  type Intrinsic_Refusal_Observation is record
    before_change, rejected, restored, quarantine_raised : Boolean := False;
  end record;
  -- Negative-only scalar perturbation in an exclusive fixture. Caller proves
  -- the complete current tree and holds its original LCBS throughout. Every
  -- changed scalar is restored before return, including exceptional return;
  -- no resource ownership, Provider call or successful stale hit is fabricated.
  function observe_intrinsic_refusal_locked_for_test
    (self : not null Text_Field_Access;
     parent, boundary : not null Guiyom.Widget.Widget_Access;
     kind : Intrinsic_Refusal_Kind;
     candidate : Candidate_Access := null) return Intrinsic_Refusal_Observation;

  type Geometry_Allocation_Observation is record
    before_change, changed, restored : Boolean := False;
  end record;

  -- Exclusive known-live visible fixture under its uninterrupted root LCBS.
  -- Perturb only width, query, and restore even on exception. No publication,
  -- revision change, Provider action, callback or lock reacquisition occurs.
  function observe_geometry_allocation_locked_for_test
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_revision : not null access constant Interfaces.Unsigned_64)
    return Geometry_Allocation_Observation;

  type Candidate_Observation is record
    reused_intrinsic : Boolean := False;
    designated_bytes : Long_Long_Integer := 0;
    presentation :
      Guiyom.Widget.Text_Field.Tester.Presentation_Observation;
  end record;

  -- Exclusive fixture-task ownership; known-live Candidate only.
  -- Never call after ambiguous settlement.
  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation;



  -- Tests only: the isolated Reference_Provider counter proves exactly one
  -- injected main-slot failure, before destruction or after consumption.
  -- Product cleanup cannot infer either fact and must retain its quarantine.
  procedure settle_reference_failure_for_test
    (item : in out Candidate; consumed : Boolean);

end Guiyom.Widget.Text_Field.Prepared.Tester;
