-- ============================================================================
-- guiyom-widget-text_editor-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Ada.Unchecked_Conversion;
with Guiyom.Widget.Text_Input_Cim.Tester;
package body Guiyom.Widget.Text_Editor.Tester is
  use type Composition_State_Access;
  use type System.Address;
  use type Ada.Exceptions.Exception_Id;
  function composition_address is new Ada.Unchecked_Conversion
    (Composition_State_Access, System.Address);

  function reserve_staging_slot_for_test (self : in out Object) return Natural is
    owner : aliased Staging_Owner_Access;
    result : Viewport_Status;
  begin
    reserve_staging (self, owner'Access, result);
    if result /= Presented then return 0; end if;
    for index in self.staging_slots'Range loop
      if self.staging_slots(index).owner'Unchecked_Access = owner then return index; end if;
    end loop;
    raise Program_Error with "Test staging reservation lost registered slot";
  end reserve_staging_slot_for_test;

  procedure release_staging_slot_for_test (self : in out Object; index : Positive) is
    owner : aliased Staging_Owner_Access := self.staging_slots(index).owner'Unchecked_Access;
  begin
    finish_staging (self, owner'Access);
  end release_staging_slot_for_test;

  procedure selection_stage_for_test
    (self : in out Object; reserved, ready, emitting, failed : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.pending_restage.mutex.lock;
    reserved := self.pending_restage_seed.stage /= null;
    ready := self.pending_restage.ready;
    emitting := self.pending_restage.emitter_active;
    failed := self.pending_restage.emitter_failed;
    self.pending_restage.mutex.unlock;
    Guiyom.Widget.release (token);
  end selection_stage_for_test;

  procedure pending_seed_for_test
    (self : in out Object; valid, captured : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    self.pending_restage.mutex.lock;
    valid := self.pending_restage_seed.valid;
    captured := self.pending_restage_seed.composition /= null;
    self.pending_restage.mutex.unlock;
    Guiyom.Widget.release(token);
  end pending_seed_for_test;

  procedure perturb_pending_origin_for_test
    (self : in out Object; field : Restage_Origin_Field)
  is
    use type Guiyom.Text_Document.Revision;
    token : Guiyom.Widget.Lock_Token;
    seed : Viewport_Restage_Seed renames self.pending_restage_seed;
  begin
    self.acquire(token);
    self.pending_restage.mutex.lock;
    case field is
      when Request_Origin => seed.request_generation := NO_GENERATION;
      when Boundary_Origin =>
        seed.boundary_generation := Guiyom.Boundary_Lifetime.NULL_GENERATION;
      when Selection_Origin =>
        seed.authority.selection := (0, 0);
      when Activation_Origin =>
        seed.authority.activation := Guiyom.Text_Input.NO_ACTIVATION;
      when Document_Origin =>
        seed.expected_document_revision := Guiyom.Text_Document.NO_REVISION + 1;
        if seed.expected_document_revision = self.input_document_revision then
          seed.expected_document_revision := seed.expected_document_revision + 1;
        end if;
      when Text_Scale_Origin => seed.text_scale := (3, 2);
      when Width_Origin => seed.viewport_width := self.viewport_width + 1;
      when Horizontal_Origin => seed.horizontal_residual := self.horizontal_residual + 1;
    end case;
    self.pending_restage.mutex.unlock;
    Guiyom.Widget.release(token);
  end perturb_pending_origin_for_test;

  procedure begin_composition_retain_saturation_for_test
    (self : in out Object; probe : in out Composition_Retain_Probe)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    if probe.value /= null or else self.composition = null then
      Guiyom.Widget.release(token);
      raise Program_Error with "Invalid composition saturation fixture";
    end if;
    probe.value := self.composition;
    probe.prior := probe.value.reference_count;
    probe.value.reference_count :=
      Guiyom.Text_Input.Composition_Storage.Reference_Count'Last;
    Guiyom.Widget.release(token);
  end begin_composition_retain_saturation_for_test;

  procedure end_composition_retain_saturation_for_test
    (self : in out Object; probe : in out Composition_Retain_Probe;
     unchanged : out Boolean)
  is
    use type Guiyom.Text_Input.Composition_Storage.Reference_Count;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    if probe.value = null or else self.composition /= probe.value then
      Guiyom.Widget.release(token);
      raise Program_Error with "Composition saturation fixture lost exact identity";
    end if;
    unchanged := probe.value.reference_count =
      Guiyom.Text_Input.Composition_Storage.Reference_Count'Last;
    probe.value.reference_count := probe.prior;
    probe.value := null;
    probe.prior := 0;
    Guiyom.Widget.release(token);
  end end_composition_retain_saturation_for_test;

  procedure set_selection_stage_pause_for_test
    (self : in out Object; emitter, settlement, offer : Boolean; submit : Boolean := False;
     reserve : Boolean := False) is
  begin
    self.pause_initial_restage_reserve_for_test := reserve;
    self.pause_initial_restage_submit_for_test := submit;
    self.pause_stage_emitter_for_test := emitter;
    self.pause_stage_settlement_for_test := settlement;
    self.pause_restage_offer_for_test := offer;
  end set_selection_stage_pause_for_test;

  function selection_stage_paused_for_test
    (self : Object; emitter : Boolean := False; settlement : Boolean := False;
     submit : Boolean := False; reserve : Boolean := False)
    return Boolean is
    (if reserve then self.initial_restage_reserve_paused_for_test
     elsif submit then self.initial_restage_submit_paused_for_test
     elsif emitter then self.stage_emitter_paused_for_test
     elsif settlement then self.stage_settlement_paused_for_test
     else self.restage_offer_paused_for_test);

  procedure fail_stage_emitter_for_test (self : in out Object) is
  begin
    self.pending_restage.mutex.lock;
    self.pending_restage.fail_emitter_for_test := True;
    self.pending_restage.mutex.unlock;
  end fail_stage_emitter_for_test;

  procedure probe_restage_cleanup_failure_for_test
    (self : in out Object; quarantined, independent_cleanup : out Boolean)
  is
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access :=
      make_restage_cleanup_failure_for_test(self);
  begin
    item.cancel_blocking_continuation;
    quarantined := self.staging_faulted;
    release_restage_cleanup_failure_for_test(self, item, independent_cleanup);
  end probe_restage_cleanup_failure_for_test;

  procedure set_composition_seed_fault_for_test
    (self : in out Object; release_fault : Natural := 0;
     allocation : Boolean := False; tail : Boolean := False) is
  begin
    self.fail_seed_release_for_test := release_fault;
    self.fail_restage_allocation_for_test := allocation;
    self.fail_restage_tail_for_test := tail;
  end set_composition_seed_fault_for_test;

  function composition_references_for_test (self : in out Object) return Natural is
    token : Guiyom.Widget.Lock_Token;
    count : Natural := 0;
  begin
    self.acquire (token);
    if self.composition /= null then count := Natural(self.composition.reference_count); end if;
    Guiyom.Widget.release (token);
    return count;
  end composition_references_for_test;

  function probe_focus_retain_saturation_for_test (self : in out Object) return Boolean is
    use type Guiyom.Text_Input.Composition_Storage.Reference_Count;
    value : Composition_State_Access;
    prior : Guiyom.Text_Input.Composition_Storage.Reference_Count;
    effects : Guiyom.Widget.Focus_Effects;
    token : Guiyom.Widget.Lock_Token;
    preserved : Boolean;
  begin
    self.acquire (token);
    value := self.composition;
    prior := value.reference_count;
    value.reference_count := Guiyom.Text_Input.Composition_Storage.Reference_Count'Last;
    Guiyom.Widget.release (token);
    effects.refresh_text := True;
    begin
      self.settle_focus_effects (effects);
    exception when others => value.reference_count := prior; raise; end;
    preserved := value.reference_count = Guiyom.Text_Input.Composition_Storage.Reference_Count'Last;
    value.reference_count := prior;
    return preserved;
  end probe_focus_retain_saturation_for_test;

  function probe_seed_boundary_fence_for_test (self : in out Object) return Boolean is
    (seed_boundary_fence_for_test(self));

  function composition_identity_for_test (self : in out Object) return System.Address is
    token : Guiyom.Widget.Lock_Token;
    identity : System.Address;
  begin
    self.acquire (token);
    identity := composition_address(self.composition);
    Guiyom.Widget.release (token);
    return identity;
  end composition_identity_for_test;

  procedure composition_seed_failure_for_test
    (self : in out Object; expected : System.Address;
     exact, uncertain : out Boolean; attempts : out Natural;
     primary, cleanup : out Ada.Strings.Unbounded.Unbounded_String)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    exact := False; uncertain := False; attempts := 0;
    primary := Ada.Strings.Unbounded.Null_Unbounded_String;
    cleanup := Ada.Strings.Unbounded.Null_Unbounded_String;
    self.acquire (token);
    for slot of self.staging_slots loop
      if slot.occupied and then slot.quarantined then
        exact := expected /= System.Null_Address and then composition_address(slot.owner.composition) = expected;
        uncertain := slot.owner.composition_uncertain;
        attempts := attempts + slot.owner.composition_release_attempts_for_test;
        if Ada.Exceptions.Exception_Identity(slot.owner.primary_failure) /= Ada.Exceptions.Null_Id then
          primary := Ada.Strings.Unbounded.To_Unbounded_String
            (Ada.Exceptions.Exception_Message (slot.owner.primary_failure));
        end if;
        if slot.owner.cleanup_failure_recorded then
          cleanup := Ada.Strings.Unbounded.To_Unbounded_String
            (Ada.Exceptions.Exception_Message (slot.owner.cleanup_failure));
        end if;
      end if;
    end loop;
    Guiyom.Widget.release (token);
  end composition_seed_failure_for_test;

  procedure staging_failures_for_test
    (self : in out Object;
     primary, cleanup : out Ada.Strings.Unbounded.Unbounded_String)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    primary := Ada.Strings.Unbounded.Null_Unbounded_String;
    cleanup := Ada.Strings.Unbounded.Null_Unbounded_String;
    self.acquire (token);
    begin
      for slot of self.staging_slots loop
        if Ada.Exceptions.Exception_Identity (slot.owner.primary_failure) /=
           Ada.Exceptions.Null_Id
        then
          Ada.Strings.Unbounded.Append
            (primary, Ada.Exceptions.Exception_Information
               (slot.owner.primary_failure));
        end if;
        if slot.owner.cleanup_failure_recorded then
          Ada.Strings.Unbounded.Append
            (cleanup, Ada.Exceptions.Exception_Information
               (slot.owner.cleanup_failure));
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end staging_failures_for_test;

  procedure pending_restage_for_test
    (self : in out Object; pending : out Boolean; status : out Viewport_Status)
  is
    token : Guiyom.Widget.Lock_Token;
    use type Guiyom.Widget.Window.Presentation.Selection_Restage_State;
  begin
    self.acquire (token);
    self.pending_restage.mutex.lock;
    pending := self.pending_restage.state /= Guiyom.Widget.Window.Presentation.Empty;
    self.pending_restage.mutex.unlock;
    status := self.restage_admission_status;
    Guiyom.Widget.release (token);
  end pending_restage_for_test;

  procedure set_restage_pause_for_test
    (self : in out Object; before_claim, before_submit : Boolean) is
  begin
    self.pause_restage_claim_for_test := before_claim;
    self.pause_restage_submit_for_test := before_submit;
  end set_restage_pause_for_test;

  function restage_is_paused_for_test
    (self : Object; before_claim : Boolean) return Boolean is
    (if before_claim then self.restage_claim_paused_for_test
     else self.restage_submit_paused_for_test);

  procedure fail_next_restage_allocation_for_test (self : in out Object) is
  begin
    self.fail_restage_allocation_for_test := True;
  end fail_next_restage_allocation_for_test;

  procedure set_cim_focus_probe_for_test
    (self      : in out Object;
     probe     : Focus_Probe;
     user_data : System.Address) is
  begin
    Guiyom.Widget.Text_Input_Cim.Tester.set_focus_probe
      (self.cim_context, Guiyom.Widget.Text_Input_Cim.Focus_Probe(probe),
       user_data);
  end set_cim_focus_probe_for_test;

  procedure close_cim_admission_for_test (self : in out Object) is
  begin
    Guiyom.Widget.Text_Input_Cim.Tester.close_admission_for_test
      (self.cim_context);
  end close_cim_admission_for_test;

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

  use type Clair.Status.Code;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Input.Activation_Epoch;
  use type Guiyom.Text_Input.Status;

  use type Guiyom.Text_Document.Status;

  function captured_staging_count_for_test (self : in out Object) return Natural is
    token : Guiyom.Widget.Lock_Token;
    count : Natural := 0;
  begin
    self.acquire (token);
    for slot of self.staging_slots loop
      if slot.occupied and then slot.owner.provider_acquired and then
         Guiyom.Text_Document.is_active (slot.owner.document)
      then
        count := count + 1;
      end if;
    end loop;
    Guiyom.Widget.release (token);
    return count;
  end captured_staging_count_for_test;

  procedure staging_owners_for_test
    (self : in out Object; occupied, quarantined : out Natural; faulted : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    occupied := 0;
    quarantined := 0;
    faulted := self.staging_faulted;
    for slot of self.staging_slots loop
      if slot.occupied then occupied := occupied + 1; end if;
      if slot.quarantined then quarantined := quarantined + 1; end if;
    end loop;
    Guiyom.Widget.release (token);
  end staging_owners_for_test;

  procedure repair_staging_for_test (self : in out Object) is
    owner : aliased Staging_Owner_Access;
    token : Guiyom.Widget.Lock_Token;
    status : Clair.Status.Code;
  begin
    for index in self.staging_slots'Range loop
      self.acquire (token);
      owner := (if self.staging_slots(index).occupied
                then self.staging_slots(index).owner'Unchecked_Access else null);
      if owner /= null and then not self.staging_slots(index).quarantined then
        Guiyom.Widget.release (token);
        raise Program_Error with "Test repair requires settled quarantined staging";
      end if;
      Guiyom.Widget.release (token);
      if owner /= null then
        if owner.layout /= null then
          status := owner.factory.destroy_layout (owner.layout);
          if status /= Clair.Status.OK or else owner.layout /= null then
            raise Program_Error with "Test repair could not release the known retained layout";
          end if;
        end if;
        Guiyom.Render_Resources.clear (owner.resource);
        Guiyom.Render_Resources.clear (owner.resources);
        if Guiyom.Text_Document.is_active (owner.document) then
          Guiyom.Text_Document.release (owner.document);
        end if;
        if owner.provider_acquired then
          status := owner.provider.release;
          if status /= Clair.Status.OK then
            raise Program_Error with "Test repair could not release the known retained provider";
          end if;
          owner.provider_acquired := False;
        end if;
        if owner.composition /= null then
          raise Program_Error with "Test repair does not cover ambiguous composition ownership";
        end if;
        owner.uncertain := False;
        finish_staging (self, owner'Access);
      end if;
    end loop;
    self.acquire (token);
    self.staging_faulted := False;
    Guiyom.Widget.release (token);
  end repair_staging_for_test;

  procedure horizontal_state_for_test
    (self : in out Object; width, published_width, residual : out Guiyom.Extent)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    width := self.viewport_width;
    published_width := self.published_viewport_width;
    residual := self.horizontal_residual;
    Guiyom.Widget.release (token);
  end horizontal_state_for_test;

  procedure vertical_goal_for_test
    (self : in out Object; valid, current : out Boolean; x : out Guiyom.Coord)
  is
    token : Guiyom.Widget.Lock_Token;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    self.acquire (token);
    begin
      token.target.all.capture_theme_locked (theme, revision);
      token.target.all.capture_scales_locked (scales);
      valid := self.vertical_goal.valid;
      current := vertical_goal_is_current_locked
        (self, token.target, revision, scales.text_scale_factor);
      x := self.vertical_goal.x;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end vertical_goal_for_test;

  function make_distance_work_for_test
    (self : in out Object;
     amount : Integer;
     horizontal : Integer := 0)
  return Guiyom.Session_Internals.Blocking_Work_Item_Access is
  begin
    return prepare_distance_work_for_test (self, amount, horizontal);
  end make_distance_work_for_test;

  procedure release_distance_work_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access) is
  begin
    dispose_distance_work_for_test (item);
  end release_distance_work_for_test;

  function request_wheel_async_for_test
    (self : in out Object;
     session : not null Guiyom.Session.Context_Access;
     lines : Integer;
     unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
     horizontal : Integer := 0)
  return Boolean is
  begin
    return request_wheel_async (self, session, lines, unit, horizontal);
  end request_wheel_async_for_test;

  procedure wheel_state_for_test
    (self : in out Object;
     active : out Boolean;
     request_id : out Interfaces.Unsigned_64;
     remaining_delta : out Long_Long_Integer;
     status : out Viewport_Status)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    active := self.wheel.phase /= Wheel_Idle;
    request_id := self.wheel.request_id;
    remaining_delta := self.wheel.remaining_y;
    status := self.wheel.last_status;
    Guiyom.Widget.release (token);
  end wheel_state_for_test;

  procedure exhaust_wheel_generation_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.wheel_issue_generation := Generation'Last;
    Guiyom.Widget.release (token);
  end exhaust_wheel_generation_for_test;

  procedure pause_next_distance_publication_for_test (self : in out Object) is
  begin
    self.distance_publication_paused_for_test := False;
    self.pause_distance_publication_for_test := True;
  end pause_next_distance_publication_for_test;

  function wait_for_distance_publication_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean
  is
    attempts : constant Natural := Natural(timeout_secs / 0.001);
  begin
    for attempt in 1 .. attempts loop
      pragma Unreferenced (attempt);
      if self.distance_publication_paused_for_test then
        return True;
      end if;
      delay 0.001;
    end loop;
    return self.distance_publication_paused_for_test;
  end wait_for_distance_publication_pause_for_test;

  procedure resume_distance_publication_for_test (self : in out Object) is
  begin
    self.pause_distance_publication_for_test := False;
  end resume_distance_publication_for_test;

  procedure set_drag_deadline_for_test
    (self : in out Object; deadline : Ada.Real_Time.Time)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.pointer_drag.next_at := deadline;
    Guiyom.Widget.release (token);
  end set_drag_deadline_for_test;

  function drag_deadline_for_test (self : in out Object) return Ada.Real_Time.Time
  is
    token : Guiyom.Widget.Lock_Token;
    value : Ada.Real_Time.Time;
  begin
    self.acquire (token);
    value := self.pointer_drag.next_at;
    Guiyom.Widget.release (token);
    return value;
  end drag_deadline_for_test;

  procedure pause_next_drag_retirement_for_test (self : in out Object) is
  begin
    self.drag_retirement_paused_for_test := False;
    self.pause_drag_retirement_for_test := True;
  end pause_next_drag_retirement_for_test;

  function wait_for_drag_retirement_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean
  is
    attempts : constant Natural := Natural(timeout_secs / 0.001);
  begin
    for attempt in 1 .. attempts loop
      pragma Unreferenced (attempt);
      if self.drag_retirement_paused_for_test then
        return True;
      end if;
      delay 0.001;
    end loop;
    return self.drag_retirement_paused_for_test;
  end wait_for_drag_retirement_pause_for_test;

  procedure resume_drag_retirement_for_test (self : in out Object) is
  begin
    self.pause_drag_retirement_for_test := False;
  end resume_drag_retirement_for_test;

  procedure pause_next_caret_admission_for_test (self : in out Object) is
  begin
    self.caret_admission_paused_for_test := False;
    self.pause_caret_admission_for_test := True;
  end pause_next_caret_admission_for_test;

  function wait_for_caret_admission_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean
  is
    attempts : constant Natural := Natural(timeout_secs / 0.001);
  begin
    for attempt in 1 .. attempts loop
      pragma Unreferenced (attempt);
      if self.caret_admission_paused_for_test then
        return True;
      end if;
      delay 0.001;
    end loop;
    return self.caret_admission_paused_for_test;
  end wait_for_caret_admission_pause_for_test;

  procedure filter_caret_admission_pause_for_test
    (self : in out Object; x : Guiyom.Coord) is
  begin
    self.caret_admission_pause_x_for_test := x;
    self.filter_caret_admission_pause_for_test := True;
  end filter_caret_admission_pause_for_test;

  procedure resume_caret_admission_for_test (self : in out Object) is
  begin
    self.pause_caret_admission_for_test := False;
    self.filter_caret_admission_pause_for_test := False;
  end resume_caret_admission_for_test;

  procedure pause_next_wheel_completion_for_test (self : in out Object) is
  begin
    self.wheel_completion_paused_for_test := False;
    self.pause_wheel_completion_for_test := True;
  end pause_next_wheel_completion_for_test;

  function wait_for_wheel_completion_pause_for_test
    (self : in out Object; timeout_secs : Duration := 1.0) return Boolean
  is
    attempts : constant Natural := Natural(timeout_secs / 0.001);
  begin
    for attempt in 1 .. attempts loop
      pragma Unreferenced (attempt);
      if self.wheel_completion_paused_for_test then
        return True;
      end if;
      delay 0.001;
    end loop;
    return self.wheel_completion_paused_for_test;
  end wait_for_wheel_completion_pause_for_test;

  procedure resume_wheel_completion_for_test (self : in out Object) is
  begin
    self.pause_wheel_completion_for_test := False;
  end resume_wheel_completion_for_test;

  procedure pause_next_viewport_staging_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.viewport_staging_paused_for_test := False;
      self.pause_viewport_staging_for_test  := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end pause_next_viewport_staging_for_test;

  function wait_for_viewport_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.viewport_staging_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.viewport_staging_paused_for_test;
  end wait_for_viewport_staging_pause_for_test;

  procedure resume_viewport_staging_for_test (self : in out Object) is
  begin
    self.pause_viewport_staging_for_test := False;
  end resume_viewport_staging_for_test;

  procedure pause_next_drag_placement_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.drag_placement_paused_for_test := False;
      self.pause_drag_placement_for_test  := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end pause_next_drag_placement_for_test;

  function wait_for_drag_placement_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.drag_placement_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.drag_placement_paused_for_test;
  end wait_for_drag_placement_pause_for_test;

  procedure resume_drag_placement_for_test (self : in out Object) is
  begin
    self.pause_drag_placement_for_test := False;
  end resume_drag_placement_for_test;

  procedure pause_next_caret_staging_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.caret_staging_paused_for_test := False;
      self.pause_caret_staging_for_test  := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end pause_next_caret_staging_for_test;

  function wait_for_caret_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.caret_staging_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.caret_staging_paused_for_test;
  end wait_for_caret_staging_pause_for_test;

  procedure resume_caret_staging_for_test (self : in out Object) is
  begin
    self.pause_caret_staging_for_test := False;
  end resume_caret_staging_for_test;

  procedure pause_next_input_window_staging_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.input_window_staging_paused_for_test := False;
      self.pause_input_window_staging_for_test  := True;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end pause_next_input_window_staging_for_test;

  function wait_for_input_window_staging_pause_for_test
    (self         : in out Object;
     timeout_secs : Duration := 1.0) return Boolean
  is
    elapsed : Duration := 0.0;
  begin
    while elapsed < timeout_secs loop
      if self.input_window_staging_paused_for_test then
        return True;
      end if;
      delay 0.001;
      elapsed := elapsed + 0.001;
    end loop;
    return self.input_window_staging_paused_for_test;
  end wait_for_input_window_staging_pause_for_test;

  procedure resume_input_window_staging_for_test (self : in out Object) is
  begin
    self.pause_input_window_staging_for_test := False;
  end resume_input_window_staging_for_test;

  function request_input_window_async_for_test
    (self      : in out Object;
     session   : not null Guiyom.Session.Context_Access;
     anchor    : Guiyom.Text_Document.Offset;
     focus     : Guiyom.Text_Document.Offset) return Boolean
  is
    accepted : Boolean;
  begin
    request_input_window_async
      (self,
       session,
       (anchor_offset => Guiyom.Text_Input.Offset(anchor),
        focus_offset  => Guiyom.Text_Input.Offset(focus)),
       accepted);
    return accepted;
  end request_input_window_async_for_test;

  procedure capture_text_snapshot_for_test
    (self     : in out Object;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status) is
  begin
    capture_text_snapshot_internal
      (self,
       require_focus => True,
       snapshot      => snapshot,
       status        => status);
  end capture_text_snapshot_for_test;

  function build_cim_key_event_for_test
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent is
  begin
    return build_cim_key_event (event_type, key);
  end build_cim_key_event_for_test;

  procedure apply_cim_text_transaction_for_test
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status) is
  begin
    apply_cim_text_transaction (self, transaction, status);
  end apply_cim_text_transaction_for_test;

  procedure capture_cim_text_snapshot_for_test
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status) is
  begin
    capture_cim_text_snapshot (self, snapshot, status);
  end capture_cim_text_snapshot_for_test;

  function accept_generated_text_for_test
    (self : in out Object;
     text : String) return Boolean is
  begin
    return accept_generated_text (self, text);
  end accept_generated_text_for_test;

  procedure begin_focus_deactivation_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if not self.is_focused or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION
      then
        raise Program_Error with
          "Text Editor tester: focus deactivation requires active focus";
      end if;
      self.is_focused := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end begin_focus_deactivation_for_test;

  function input_document_revision_for_test
    (self : in out Object) return Guiyom.Text_Document.Revision
  is
    token : Guiyom.Widget.Lock_Token;
    result : Guiyom.Text_Document.Revision;
  begin
    self.acquire (token);
    begin
      result := self.input_document_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end input_document_revision_for_test;

  function cim_provider_focused_for_test
    (self : in out Object) return Boolean
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result := self.cim_provider_state /= Guiyom.Widget.Provider_Unreserved;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end cim_provider_focused_for_test;

  procedure set_input_revision_for_test
    (self : in out Object; revision : Guiyom.Text_Input.Revision) is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.input_revision := revision;
    Guiyom.Widget.release (token);
  end set_input_revision_for_test;

  procedure input_authority_for_test
    (self             : in out Object;
     revision         : out Guiyom.Text_Input.Revision;
     activation_epoch : out Guiyom.Text_Input.Activation_Epoch)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      revision := self.input_revision;
      activation_epoch := self.activation_epoch;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end input_authority_for_test;

  procedure apply_text_transaction_for_test
    (self        : in out Object;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status) is
  begin
    apply_text_transaction_internal
      (self, transaction, require_focus => True, status => status);
  end apply_text_transaction_for_test;

  function max_segment_bytes_for_test return Guiyom.Text_Document.Offset is
    (MAX_SEGMENT_BYTES);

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
     result            : out Viewport_Status)
  is
    projection : Composition_Projection;
    status : Guiyom.Text_Input.Status;
  begin
    build_composition_projection
      (document_extent, composition, projection, status);
    if status /= Guiyom.Text_Input.Applied then
      text := Ada.Strings.Unbounded.Null_Unbounded_String;
      next_projected := projected_start;
      complete := False;
      result :=
        (if status = Guiyom.Text_Input.Limit_Exceeded then Limit_Exceeded
         else Invalid_Range);
      return;
    end if;

    read_composition_projection
      (hold,
       expected_revision,
       composition,
       projection,
       projected_start,
       requested_bytes,
       text,
       next_projected,
       complete,
       result);
  end read_composition_projection_for_test;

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
     source_ends      : out Projection_Offset_Array)
  is
    projection : Composition_Projection;
  begin
    kinds := [others => 0];
    projected_starts := [others => 0];
    projected_ends := [others => 0];
    source_starts := [others => 0];
    source_ends := [others => 0];

    build_composition_projection
      (document_extent, composition, projection, status);
    span_count := projection.span_count;
    projected_extent := projection.projected_extent;
    for index in 1 .. projection.span_count loop
      kinds (index) :=
        (if projection.spans (index).kind = Committed_Text then 0 else 1);
      projected_starts (index) :=
        Interfaces.Unsigned_64(projection.spans (index).projected_start);
      projected_ends (index) :=
        Interfaces.Unsigned_64(projection.spans (index).projected_end);
      source_starts (index) :=
        Interfaces.Unsigned_64(projection.spans (index).source_start);
      source_ends (index) :=
        Interfaces.Unsigned_64(projection.spans (index).source_end);
    end loop;
  end composition_projection_for_test;

  procedure input_state_for_test
    (self                       : in out Object;
     selection                  : out Guiyom.Text_Input.Selection;
     composition_active         : out Boolean;
     composition_text_bytes     : out Natural;
     composition_replace_start  : out Guiyom.Text_Input.Offset;
     composition_replace_end    : out Guiyom.Text_Input.Offset;
     composition_attribute_count : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      selection := self.input_selection;
      composition_active := self.composition /= null;
      if self.composition = null then
        composition_text_bytes := 0;
        composition_replace_start := 0;
        composition_replace_end := 0;
        composition_attribute_count := 0;
      else
        composition_text_bytes :=
          Ada.Strings.Unbounded.Length (self.composition.value.text);
        composition_replace_start :=
          self.composition.value.replacement_range.start_offset;
        composition_replace_end :=
          self.composition.value.replacement_range.end_offset;
        composition_attribute_count :=
          Natural(self.composition.value.attributes.length);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end input_state_for_test;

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
     document_revision    : out Guiyom.Text_Document.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      request_generation :=
        Interfaces.Unsigned_64(self.input_window_request_generation);
      published_generation :=
        Interfaces.Unsigned_64(self.input_window.request_generation);
      valid := self.input_window.valid;
      text := self.input_window.text;
      text_start := self.input_window.text_start;
      document_extent := self.input_window.document_extent;
      anchor := Guiyom.Text_Document.Offset
        (self.input_window.selection.anchor_offset);
      focus := Guiyom.Text_Document.Offset
        (self.input_window.selection.focus_offset);
      document_revision := self.input_window.document_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end input_window_for_test;

  function request_caret_async_for_test
    (self    : in out Object;
     session : not null Guiyom.Session.Context_Access;
     x       : Guiyom.Coord;
     y       : Guiyom.Coord;
     extend_selection : Boolean := False;
     pointer_qualified : Boolean := False) return Boolean
  is
    accepted : Boolean;
    token : Guiyom.Widget.Lock_Token;
    origin : Guiyom.Widget.Pointer_Context :=
      Guiyom.Widget.NO_POINTER_CONTEXT;
  begin
    if pointer_qualified then
      self.acquire (token);
      begin
        Guiyom.Widget.capture_pointer_observation_locked (self, origin);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end if;
    request_caret_work_async
      (self, session, x, y, Guiyom.Events.No_Standard_Key, accepted,
       extend_selection, origin);
    return accepted;
  end request_caret_async_for_test;

  function request_caret_key_async_for_test
    (self    : in out Object;
     session : not null Guiyom.Session.Context_Access;
     key     : Guiyom.Events.Standard_Key;
     extend_selection : Boolean := False) return Boolean
  is
    accepted : Boolean;
  begin
    request_caret_key_async (self, session, key, accepted, extend_selection);
    return accepted;
  end request_caret_key_async_for_test;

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
     document_revision    : out Guiyom.Text_Document.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      request_generation := Interfaces.Unsigned_64 (self.caret_request_generation);
      published_generation := Interfaces.Unsigned_64 (self.caret.request_generation);
      valid := self.caret.valid;
      position := self.caret.position;
      affinity := self.caret.affinity;
      x := self.caret.x;
      y := self.caret.y;
      height := self.caret.height;
      document_revision := self.caret.document_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end caret_for_test;

  procedure invalidate_theme_for_test (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      self.invalidate_theme_cache_locked;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end invalidate_theme_for_test;

  function published_text_scale_factor_for_test
    (self : in out Object) return Guiyom.Rational_Scale
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Guiyom.Rational_Scale;
  begin
    self.acquire (token);
    begin
      result := self.published_text_scale_factor;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end published_text_scale_factor_for_test;

  procedure snapshot_for_test
    (self                     : in out Object;
     request_generation       : out Interfaces.Unsigned_64;
     published_generation     : out Interfaces.Unsigned_64;
     first_line_start         : out Guiyom.Text_Document.Offset;
     vertical_residual        : out Guiyom.Extent;
     viewport_height          : out Guiyom.Extent;
     line_count               : out Natural;
     staged_bytes             : out Guiyom.Text_Document.Offset;
     document_revision        : out Guiyom.Text_Document.Revision;
     paragraph_resource_count : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      request_generation       := Interfaces.Unsigned_64(self.request_generation);
      published_generation     := Interfaces.Unsigned_64(self.published_generation);
      first_line_start         := self.published_first_line_start;
      vertical_residual        := self.published_vertical_residual;
      viewport_height          := self.published_viewport_height;
      line_count               := self.published_line_count;
      staged_bytes             := self.published_staged_bytes;
      document_revision        := self.published_document_revision;
      paragraph_resource_count :=
        Guiyom.Render_Resources.length (self.paragraph_resources);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end snapshot_for_test;

  function projection_active_for_test
    (self : in out Object) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    value : Boolean;
  begin
    self.acquire (token);
    begin
      value := self.published_projection_active;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return value;
  end projection_active_for_test;

  procedure projected_line_for_test
    (self          : in out Object;
     index         : Positive;
     line_start    : out Guiyom.Text_Input.Offset;
     segment_start : out Guiyom.Text_Input.Offset;
     segment_end   : out Guiyom.Text_Input.Offset;
     y             : out Guiyom.Coord;
     height        : out Guiyom.Extent;
     valid         : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      valid :=
        index <= self.published_line_count and then
        not self.published_lines (index).document_mapping_valid;
      if valid then
        line_start := self.published_lines (index).projected_line_start;
        segment_start := self.published_lines (index).projected_segment_start;
        segment_end := self.published_lines (index).projected_segment_end;
        y := self.published_lines (index).y;
        height := self.published_lines (index).height;
      else
        line_start := 0;
        segment_start := 0;
        segment_end := 0;
        y := 0;
        height := 0;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end projected_line_for_test;

  procedure line_for_test
    (self          : in out Object;
     index         : Positive;
     line_start    : out Guiyom.Text_Document.Offset;
     segment_start : out Guiyom.Text_Document.Offset;
     segment_end   : out Guiyom.Text_Document.Offset;
     y             : out Guiyom.Coord;
     height        : out Guiyom.Extent;
     valid         : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      valid := index <= self.published_line_count;
      if valid then
        line_start    := self.published_lines (index).line_start;
        segment_start := self.published_lines (index).segment_start;
        segment_end   := self.published_lines (index).segment_end;
        y             := self.published_lines (index).y;
        height        := self.published_lines (index).height;
      else
        line_start    := 0;
        segment_start := 0;
        segment_end   := 0;
        y             := 0;
        height        := 0;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end line_for_test;

  procedure resolve_segment_for_test
    (self              : in out Object;
     line_start        : Guiyom.Text_Document.Offset;
     horizontal_anchor : Guiyom.Text_Document.Offset;
     segment_start     : out Guiyom.Text_Document.Offset;
     segment_end       : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status)
  is
    token    : Guiyom.Widget.Lock_Token;
    hold     : Guiyom.Text_Document.Hold;
    status   : Guiyom.Text_Document.Status;
    revision : Guiyom.Text_Document.Revision;
    extent   : Guiyom.Text_Document.Offset;
  begin
    self.acquire (token);
    begin
      Guiyom.Text_Document.acquire_hold (self.document_hold, hold, status);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if status /= Guiyom.Text_Document.Success then
      result        := Closed;
      segment_start := 0;
      segment_end   := 0;
      return;
    end if;

    revision := Guiyom.Text_Document.current_revision (hold);
    extent   := Guiyom.Text_Document.extent (hold);
    resolve_segment_bounds
      (hold,
       revision,
       extent,
       line_start,
       horizontal_anchor,
       segment_start,
       segment_end,
       result);
    Guiyom.Text_Document.release (hold);
  exception
    when others =>
      if Guiyom.Text_Document.is_active (hold) then
        Guiyom.Text_Document.release (hold);
      end if;
      raise;
  end resolve_segment_for_test;

  function segment_stride_for_test return Guiyom.Text_Document.Offset is
    (SEGMENT_STRIDE);

  function max_viewport_paragraphs_for_test return Positive is
    (MAX_VIEWPORT_PARAGRAPHS);

  function max_viewport_staged_bytes_for_test
    return Guiyom.Text_Document.Offset is
    (MAX_VIEWPORT_STAGED_BYTES);

  function max_viewport_discovery_bytes_for_test
    return Guiyom.Text_Document.Offset is
    (MAX_VIEWPORT_DISCOVERY_BYTES);

end Guiyom.Widget.Text_Editor.Tester;
