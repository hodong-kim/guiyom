-- ============================================================================
-- guiyom-widget-text_field-prepared-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Reference_Provider;
with Ada.Exceptions;

package body Guiyom.Widget.Text_Field.Prepared.Tester is

  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  function compose_intrinsic_value_for_test
    (value : Intrinsic_Value;
     policy : Guiyom.Size_Policy;
     constraints : Guiyom.Measure_Constraints) return Guiyom.Measure_Result
  is
  begin
    if not value.available then
      raise Program_Error with "Intrinsic composition oracle requires an available value";
    end if;
    return Guiyom.Widget.compose_measure_result
      ((minimum => value.size, preferred => value.size), policy, constraints);
  end compose_intrinsic_value_for_test;


  function observe_hidden_cache_locked_for_test
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access)
    return Hidden_Cache_Observation
  is
    result : Hidden_Cache_Observation;
  begin
    result.current_root_revision := boundary.layout_input_revision;
    result.current_input_revision := self.layout_input_revision;
    result.current_editor_revision := self.editor_revision;
    result.current_activation_epoch := self.activation_epoch;
    result.local_visible := self.is_visible;
    if self.prepared_presentation = null then return result; end if;
    if self.prepared_presentation.boundary /= boundary then
      raise Program_Error with "Field cache observation has a foreign root receipt";
    end if;
    result.receipt_present := True;
    result.intrinsic_value_ready := self.prepared_presentation.intrinsic_value_ready;
    result.numeric_without_layouts := result.intrinsic_value_ready and then
      self.layout = null and then self.placeholder_layout = null;
    result.intrinsic_receipt := not self.prepared_presentation.has_geometry and then
      not self.prepared_presentation.visible;
    result.published_root_revision := self.prepared_presentation.boundary_input_revision;
    result.published_input_revision := self.prepared_presentation.input_revision;
    result.published_editor_revision := self.prepared_presentation.editor_revision;
    result.published_activation_epoch := self.prepared_presentation.activation_epoch;
    result.strict_current := cache_current_locked(self);
    return result;
  end observe_hidden_cache_locked_for_test;

  function observe_intrinsic_refusal_locked_for_test
    (self : not null Text_Field_Access;
     parent, boundary : not null Guiyom.Widget.Widget_Access;
     kind : Intrinsic_Refusal_Kind;
     candidate : Candidate_Access := null) return Intrinsic_Refusal_Observation
  is
    value : constant Presentation_Access := self.prepared_presentation;
    saved_mode : constant Boolean := self.prepared_mode;
    saved_cache : constant Boolean := self.prepared_cache_valid;
    saved_factory : constant Guiyom.Text_Layout_Factory.Factory_Access := self.text_layout_factory;
    saved_pending : constant Guiyom.Text_Layout_Factory.Factory_Access := self.pending_layout_factory;
    saved_failure : constant Boolean := self.layout_cleanup_failed;
    saved_input : constant Interfaces.Unsigned_64 := self.layout_input_revision;
    saved_root : constant Interfaces.Unsigned_64 := boundary.layout_input_revision;
    saved_editor : constant Guiyom.Text_Input.Revision := self.editor_revision;
    saved_activation : constant Guiyom.Text_Input.Activation_Epoch := self.activation_epoch;
    saved_provenance : Boolean;
    observed : Intrinsic_Value;
    result : Intrinsic_Refusal_Observation;
    procedure restore is
    begin
      value.intrinsic_value_ready := saved_provenance;
      self.prepared_mode := saved_mode;
      self.prepared_cache_valid := saved_cache;
      self.text_layout_factory := saved_factory;
      self.pending_layout_factory := saved_pending;
      self.layout_cleanup_failed := saved_failure;
      self.layout_input_revision := saved_input;
      boundary.layout_input_revision := saved_root;
      self.editor_revision := saved_editor;
      self.activation_epoch := saved_activation;
    end restore;
  begin
    observed := hidden_intrinsic_value_locked
      (self, parent, boundary, complete_root_qualified => True);
    if not observed.available or else value = null then
      raise Program_Error with "Intrinsic refusal fixture needs a current numeric receipt";
    end if;
    saved_provenance := value.intrinsic_value_ready;
    result.before_change := observed.available and then
      (candidate = null or else is_current_locked(candidate.all));
    begin
      case kind is
        when Missing_Provenance => value.intrinsic_value_ready := False;
        when Null_Factory => self.text_layout_factory := null;
        when Revoked_Mode => self.prepared_mode := False;
        when Revoked_Cache => self.prepared_cache_valid := False;
        when Saturated_Input => self.layout_input_revision := Interfaces.Unsigned_64'Last;
        when Saturated_Root => boundary.layout_input_revision := Interfaces.Unsigned_64'Last;
        when Changed_Editor =>
          self.editor_revision := (if Interfaces."="(saved_editor, 0) then 1 else 0);
        when Changed_Activation =>
          self.activation_epoch := (if Interfaces."="(saved_activation, 0) then 1 else 0);
        when Pending_Factory => self.pending_layout_factory := saved_factory;
        when Quarantined_Ownership => self.layout_cleanup_failed := True;
      end case;
      begin
        observed := hidden_intrinsic_value_locked
          (self, parent, boundary, complete_root_qualified => True);
        result.rejected := not observed.available and then
          (candidate = null or else not is_current_locked(candidate.all));
      exception
        when failure : Program_Error =>
          if kind /= Quarantined_Ownership or else
            Ada.Exceptions.Exception_Message(failure) /=
              "Guiyom.Text_Field: presentation ownership is quarantined"
          then raise; end if;
          result.quarantine_raised := True;
          if candidate /= null then
            result.quarantine_raised := False;
            begin
              result.rejected := not is_current_locked(candidate.all);
            exception when candidate_failure : Program_Error =>
              if Ada.Exceptions.Exception_Message(candidate_failure) /=
                "Guiyom.Text_Field: presentation ownership is quarantined"
              then raise; end if;
              result.quarantine_raised := True;
            end;
          end if;
      end;
    exception when others => restore; raise; end;
    restore;
    observed := hidden_intrinsic_value_locked
      (self, parent, boundary, complete_root_qualified => True);
    result.restored := observed.available and then
      (candidate = null or else is_current_locked(candidate.all));
    return result;
  end observe_intrinsic_refusal_locked_for_test;

  function observe_geometry_allocation_locked_for_test
    (self : not null Text_Field_Access;
     boundary : not null Guiyom.Widget.Widget_Access;
     published_revision : not null access constant Interfaces.Unsigned_64)
    return Geometry_Allocation_Observation
  is
    saved_width : constant Guiyom.Coord := self.width;
    result : Geometry_Allocation_Observation;
  begin
    if self.prepared_presentation = null or else
       not self.prepared_presentation.visible or else
       Guiyom."="(saved_width, Guiyom.Coord'Last)
    then
      raise Program_Error with "Field allocation fixture is not a bounded visible receipt";
    end if;
    result.before_change := geometry_cache_current_locked
      (self, boundary, published_revision);
    begin
      self.width := Guiyom."+"(saved_width, 1);
      result.changed := geometry_cache_current_locked
        (self, boundary, published_revision);
    exception
      when others => self.width := saved_width; raise;
    end;
    self.width := saved_width;
    result.restored := geometry_cache_current_locked
      (self, boundary, published_revision);
    return result;
  end observe_geometry_allocation_locked_for_test;

  function capture_owned_payload_for_test
    (item : Candidate) return Candidate_Observation
  is
    result : Candidate_Observation;
  begin
    if item.presentation_release_failed or else item.layout_release_failed
      or else item.placeholder_release_failed or else item.hold_release_failed
    then
      raise Program_Error with "Candidate payload observation after uncertainty";
    end if;
    result.reused_intrinsic := item.reused_intrinsic.available;
    result.designated_bytes :=
      (Long_Long_Integer(item'Size) + System.Storage_Unit - 1) /
        System.Storage_Unit;
    if item.presentation /= null then
      if item.presentation_release_attempted then
        raise Program_Error with "Candidate presentation release attempted";
      end if;
      result.presentation.present := True;
      result.presentation.has_geometry := item.presentation.has_geometry;
      result.presentation.designated_bytes :=
        (Long_Long_Integer(item.presentation.all'Size) +
         System.Storage_Unit - 1) / System.Storage_Unit;
      if result.presentation.has_geometry then
        result.presentation.box_count := Natural(item.presentation.boxes.Length);
        result.presentation.geometry_capacity :=
          Natural(item.presentation.boxes.Capacity);
      end if;
    end if;
    return result;
  end capture_owned_payload_for_test;

  procedure settle_reference_failure_for_test
    (item : in out Candidate; consumed : Boolean)
  is
    state : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
      Guiyom.Text_Layout.Reference_Provider.diagnostics;
  begin
    if is_settled (item) then return; end if;
    if item.layout_release_failed then
      if item.factory /= Guiyom.Text_Layout.Reference_Provider.get_factory
         or else
         not item.layout_release_attempted or else
         not item.placeholder_release_attempted or else
         item.placeholder_release_failed or else item.placeholder_layout /= null
         or else not item.presentation_release_attempted or else
         item.presentation_release_failed or else item.presentation /= null
         or else item.hold_release_attempted or else item.hold_release_failed
      then
        raise Program_Error with "Field candidate fixture ownership mismatch";
      end if;
      if consumed then
        if state.consumed_destroy_failures /= 1 or else
           state.predestructive_destroy_failures /= 0
        then
          raise Program_Error with
            "Field candidate consumption proof absent";
        end if;
        -- An access-type in-out actual may retain a dangling value after the
        -- fixture raises. Never dereference or destroy this consumed slot.
        item.layout := null;
      else
        if state.predestructive_destroy_failures /= 1 or else
           state.consumed_destroy_failures /= 0 or else item.layout = null
        then
          raise Program_Error with "Field candidate live-slot proof absent";
        end if;
        -- This is a new test-only action backed by exact fixture proof, not a
        -- production retry of an ambiguous ownership operation.
        destroy_layout (item.factory, item.layout);
      end if;
      item.layout_release_failed := False;
    end if;
    -- Production settlement skips every already-attempted resource slot and
    -- can now release the retained widget hold exactly once.
    settle (item);
  end settle_reference_failure_for_test;

end Guiyom.Widget.Text_Field.Prepared.Tester;
