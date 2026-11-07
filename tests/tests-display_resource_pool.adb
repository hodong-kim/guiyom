-- ============================================================================
-- tests-display_resource_pool.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Unchecked_Deallocation;
with Ada.Strings.Unbounded;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Display;
with Guiyom.Display_Factory;
with Guiyom.Display.Command_Execution;
with Guiyom.Display_Commands;
with Guiyom.Display.Reconciliation;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Protocol;
with Guiyom.Protocol.Window_Control;
with Guiyom.Renderer;
with Guiyom.Renderer.Tester;
with Guiyom.Raster_Allocation;
with Guiyom.Snapshot;
with Guiyom.Text_Input;
with Interfaces;
with System;

package body Tests.Display_Resource_Pool is

  use type Guiyom.Text_Input.Status;

  use type Guiyom.Window_Surface_Observation_Sequence;
  use type Guiyom.Display.Exact_Handle_Retirement_Result;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Renderer.Render_Target_Generation;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Size;
  use type Guiyom.Physical_Size;
  use type Guiyom.Window_Handle;
  use type Guiyom.Frame_Index;
  use type Guiyom.Text_Input.Offset;
  use type System.Address;

  TEXT_PROBE_OWNER : constant System.Address := System'to_address (16#1234#);
  TEXT_PROBE_HANDLE : constant Guiyom.Window_Handle := 1;

  function native_text_probe
    (owner          : System.Address;
     source_display : System.Address;
     window_id      : Guiyom.Window_Handle;
     text           : String) return Boolean is
  begin
    if Guiyom.Text_Input.Offset(text'length) >
         Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES
    then
      return True;
    elsif text = "raise" then
      raise Program_Error with "injected native text callback failure";
    end if;

    return owner = TEXT_PROBE_OWNER and then
      source_display /= System.NULL_ADDRESS and then
      window_id = TEXT_PROBE_HANDLE and then
      text = "hello";
  end native_text_probe;

  function native_text_target_probe
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status is
  begin
    target_generation := Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN;
    snapshot          := (others => <>);
    if window_id = 2 then
      raise Program_Error with "injected native target capture failure";
    elsif window_id = 3 then
      target_generation         := 9;
      snapshot.text             :=
        Ada.Strings.Unbounded.to_unbounded_string ("abc");
      snapshot.text_start       := 0;
      snapshot.document_extent  := 2;
      snapshot.revision         := 17;
      snapshot.activation_epoch := 19;
      snapshot.selection        := (anchor_offset => 2, focus_offset => 2);
      return Guiyom.Text_Input.Applied;
    end if;
    if owner /= TEXT_PROBE_OWNER or else
       source_display = System.NULL_ADDRESS or else
       window_id /= TEXT_PROBE_HANDLE
    then
      return Guiyom.Text_Input.Stale_Activation;
    end if;

    target_generation         := 7;
    snapshot.text             :=
      Ada.Strings.Unbounded.to_unbounded_string ("abc");
    snapshot.text_start       := 0;
    snapshot.document_extent  := 3;
    snapshot.revision         := 11;
    snapshot.activation_epoch := 13;
    snapshot.selection        := (anchor_offset => 3, focus_offset => 3);
    return Guiyom.Text_Input.Applied;
  end native_text_target_probe;

  function native_text_transaction_probe
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status is
  begin
    if transaction.expected_revision = 99 then
      raise Program_Error with "injected native transaction failure";
    elsif transaction.expected_revision = 98 then
      raise Storage_Error with "injected native transaction allocation failure";
    elsif transaction.expected_revision = 97 then
      return Guiyom.Text_Input.Pending;
    end if;
    if owner = TEXT_PROBE_OWNER and then
      source_display /= System.NULL_ADDRESS and then
      window_id = TEXT_PROBE_HANDLE and then
      target_generation = 7 and then
      transaction.expected_revision = 11 and then
      transaction.activation_epoch = 13
    then
      return Guiyom.Text_Input.Applied;
    end if;
    return Guiyom.Text_Input.Stale_Activation;
  end native_text_transaction_probe;

  procedure test_native_text_ingress_binding_is_synchronous
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type String_Access is access all String;
    procedure free_string is new Ada.Unchecked_Deallocation
      (String, String_Access);

    ctx : Guiyom.Display.Resource_Pool.Tester.Context;
    terminal : Guiyom.Display.Terminal_Failure_Snapshot;
    duplicate_rejected : Boolean := False;
    oversized : String_Access := null;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.submit_native_text_commit
         (ctx, TEXT_PROBE_HANDLE, "hello"),
       "Unbound Display text ingress must reject native text.");

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));

    Guiyom.Display.bind_native_text_commit_ingress
      (ctx, TEXT_PROBE_OWNER, native_text_probe'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.submit_native_text_commit
         (ctx, TEXT_PROBE_HANDLE, "hello"),
       "Bound Display text ingress must synchronously return acceptance.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.submit_native_text_commit
         (ctx, Guiyom.NULL_WINDOW_HANDLE, "hello") and then
       not Guiyom.Display.submit_native_text_commit
         (ctx, TEXT_PROBE_HANDLE, ""),
       "Display text ingress must reject missing target or empty text.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.submit_native_text_commit
         (ctx, TEXT_PROBE_HANDLE, "raise"),
       "Native callback exceptions must not unwind through the Display ABI.");
    terminal := ctx.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminal.valid and then terminal.pending and then
       terminal.code = Integer
         (Clair.Status.to_c (Clair.Status.CONTRACT_VIOLATION)),
       "Generated-text callback Program_Error must remain observable.");
    ctx.acknowledge_terminal_failure (terminal.generation);

    oversized := new String
      (1 .. Natural(Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES) + 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Display.submit_native_text_commit
         (ctx, TEXT_PROBE_HANDLE, oversized.all),
       "Oversized native text must be rejected before callback execution.");
    free_string (oversized);

    begin
      Guiyom.Display.bind_native_text_commit_ingress
        (ctx, TEXT_PROBE_OWNER, native_text_probe'access);
    exception
      when Program_Error =>
        duplicate_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, duplicate_rejected,
       "Display text ingress binding must be write-once per instance.");
  exception
    when others =>
      if oversized /= null then
        free_string (oversized);
      end if;
      raise;
  end test_native_text_ingress_binding_is_synchronous;

  procedure test_native_text_transaction_ingress_is_exact
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Guiyom.Display.Resource_Pool.Tester.Context;
    generation : Guiyom.Display.Native_Text_Target_Token;
    snapshot : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    terminal : Guiyom.Display.Terminal_Failure_Snapshot;
    duplicate_rejected : Boolean := False;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    Guiyom.Display.bind_native_text_commit_ingress
      (ctx, TEXT_PROBE_OWNER, native_text_probe'access);
    Guiyom.Display.bind_native_text_transaction_ingress
      (ctx, native_text_target_probe'access,
       native_text_transaction_probe'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.capture_native_text_target
         (ctx, TEXT_PROBE_HANDLE, generation, snapshot) = Guiyom.Text_Input.Applied and then
       generation = 7 and then snapshot.revision = 11 and then
       snapshot.activation_epoch = 13 and then
       Ada.Strings.Unbounded.to_string (snapshot.text) = "abc",
       "Native transaction capture must return exact editor authority.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.capture_native_text_target
         (ctx, 3, generation, snapshot) /= Guiyom.Text_Input.Applied and then
       generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN and then
       snapshot.revision = Guiyom.Text_Input.NO_REVISION,
       "Malformed successful text snapshots must fail closed and clear authority.");
    terminal := ctx.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminal.valid and then terminal.pending and then
       terminal.code = Integer
         (Clair.Status.to_c (Clair.Status.CONTRACT_VIOLATION)),
       "Malformed successful text snapshots must publish a contract failure.");
    ctx.acknowledge_terminal_failure (terminal.generation);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.capture_native_text_target
         (ctx, 2, generation, snapshot) /= Guiyom.Text_Input.Applied and then
       generation = Guiyom.Display.NO_NATIVE_TEXT_TARGET_TOKEN,
       "Native target callback failures must be contained and cleared.");
    terminal := ctx.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminal.valid and then terminal.pending and then
       terminal.code = Integer
         (Clair.Status.to_c (Clair.Status.CONTRACT_VIOLATION)),
       "Program_Error at the native text callback boundary must remain visible.");
    ctx.acknowledge_terminal_failure (terminal.generation);

    transaction.expected_revision := 11;
    transaction.activation_epoch  := 13;
    transaction.selection         := (anchor_offset => 3, focus_offset => 3);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.submit_native_text_transaction
         (ctx, TEXT_PROBE_HANDLE, 7, transaction) = Guiyom.Text_Input.Applied,
       "Valid native text transaction must synchronously preserve authority.");

    transaction.expected_revision := Guiyom.Text_Input.NO_REVISION;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.submit_native_text_transaction
         (ctx, TEXT_PROBE_HANDLE, 7, transaction) = Guiyom.Text_Input.Stale_Revision,
       "Invalid native transaction shape must be rejected before callback.");

    transaction.expected_revision := 98;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.submit_native_text_transaction
         (ctx, TEXT_PROBE_HANDLE, 7, transaction) = Guiyom.Text_Input.Resource_Limited,
       "Native transaction allocation failure must retain its failure class.");
    transaction.expected_revision := 97;
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Display.submit_native_text_transaction
         (ctx, TEXT_PROBE_HANDLE, 7, transaction) = Guiyom.Text_Input.Pending,
       "Unfinished semantic work must remain Pending at the native boundary.");

    transaction.expected_revision := 99;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.submit_native_text_transaction
         (ctx, TEXT_PROBE_HANDLE, 7, transaction) = Guiyom.Text_Input.External_Failure,
       "Native transaction callback exceptions must be contained.");
    terminal := ctx.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter,
       terminal.valid and then terminal.pending and then
       terminal.code = Integer
         (Clair.Status.to_c (Clair.Status.CONTRACT_VIOLATION)),
       "Transaction callback Program_Error must publish a contract failure.");
    ctx.acknowledge_terminal_failure (terminal.generation);

    begin
      Guiyom.Display.bind_native_text_transaction_ingress
        (ctx, native_text_target_probe'access,
         native_text_transaction_probe'access);
    exception
      when Program_Error => duplicate_rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, duplicate_rejected,
       "Native transaction ingress binding must be write-once.");
  end test_native_text_transaction_ingress_is_exact;

  procedure test_surface_configuration_revision_guards_frames
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx               : Guiyom.Display.Resource_Pool.Tester.Context;
    handle            : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease             : Guiyom.Display.Resource_Lease;
    accepted          : Boolean := False;
    committed         : Boolean := False;
    revision_advanced : Boolean := False;
    guard_held        : Boolean := False;
    needs_creation    : Boolean := False;
    target_retired    : Boolean := False;

    procedure cleanup is
    begin
      if guard_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.end_present_frame (lease);
        guard_held := False;
      end if;
      if Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
      end if;
      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 2);
      end if;
      ctx.purge_deferred_resources;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);

    ctx.publish_surface_configuration_revision (handle, 1, revision_advanced);
    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced,
       "Initial Surface configuration publication must advance the slot.");
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (ctx, handle, 1);
    ctx.acquire_resource_lease (handle, lease);

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 0,
       configuration_revision => 1,
       accepted               => accepted);
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 0,
       configuration_revision => 1,
       target_generation      => 1,
       committed              => committed);
    Guiyom.Display.begin_present_frame
      (lease      => lease,
       buffer_idx => 0,
       accepted   => accepted);
    guard_held := accepted;

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then committed and then guard_held,
       "A frame for the current Surface configuration must acquire the " &
       "existing resource-lease present guard.");

    Guiyom.Display.Resource_Pool.Tester
      .retire_render_target_generation_for_test (ctx, handle, target_retired);
    Clair.Test.Assertions.assert_true
      (reporter,
       not target_retired and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) = 1,
       "Target retirement must not cross an admitted presentation.");

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 1,
       accepted               => accepted);
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 1,
       target_generation      => 1,
       committed              => committed);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then committed,
       "Presenting one frame slot must not serialize renderer progress on " &
       "another frame slot of the same Surface.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.release (lease);

    Guiyom.Display.Resource_Pool.Tester
      .retire_render_target_generation_for_test (ctx, handle, target_retired);
    Clair.Test.Assertions.assert_true
      (reporter,
       target_retired and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Target retirement must revoke future admission after presentation " &
       "finishes.");
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (ctx, handle, 1);

    -- Keep logical geometry stable while scale and physical extent advance.
    ctx.set_native_size (handle, 400, 200);
    ctx.publish_surface_configuration
      (handle,
       (revision               => 2,
        scales                 =>
          (display_scale => (numerator => 2, denominator => 1),
           text_scale_factor => Guiyom.UNIT_SCALE,
           font_scale => (numerator => 2, denominator => 1)),
        logical_client_size    =>
          (present => True, value => (width => 200, height => 100)),
        physical_render_size   =>
          (present => True, value => (width => 400, height => 200)),
        presentation_available => True),
       revision_advanced);
    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then
       Guiyom.Display.Resource_Pool.Tester.surface_configuration
         (ctx, handle).scales.display_scale =
           (numerator => 2, denominator => 1),
       "Scale-only configuration publication must preserve logical geometry " &
       "and advance exact physical Surface state.");

    ctx.publish_surface_configuration_revision (handle, 1, revision_advanced);
    Clair.Test.Assertions.assert_false
      (reporter,
       revision_advanced,
       "A superseded asynchronous publication must be ignored.");

    ctx.acquire_resource_lease (handle, lease);
    Guiyom.Display.begin_present_frame
      (lease      => lease,
       buffer_idx => 0,
       accepted   => accepted);

    Clair.Test.Assertions.assert_false
      (reporter,
       accepted,
       "An older frame must be rejected even when the physical extent is " &
       "unchanged.");

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 1,
       accepted               => accepted);
    Clair.Test.Assertions.assert_false
      (reporter,
       accepted,
       "Renderer work captured from an older configuration must be rejected.");

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       accepted               => accepted);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted,
       "Current Surface configuration must admit renderer work.");
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       target_generation      => 1,
       committed              => committed);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then committed,
       "The current configuration must publish its completed frame slot.");
    Guiyom.Display.release (lease);

    -- Advance only the concrete target identity.  Configuration and physical
    -- extent stay unchanged, so generation is the independent rejection guard.
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (ctx, handle, 2);
    ctx.acquire_resource_lease (handle, lease);
    Guiyom.Display.begin_present_frame
      (lease      => lease,
       buffer_idx => 1,
       accepted   => accepted);
    Clair.Test.Assertions.assert_false
      (reporter,
       accepted,
       "An older target frame must be rejected at the same configuration " &
       "and extent.");

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       accepted               => accepted);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted,
       "Current target transition must admit renderer work.");
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       target_generation      => 1,
       committed              => committed);
    Clair.Test.Assertions.assert_false
      (reporter,
       committed,
       "Completion from an older target generation must be rejected.");

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       accepted               => accepted);
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 1,
       configuration_revision => 2,
       target_generation      => 2,
       committed              => committed);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then committed,
       "The current target generation must publish its completed frame.");
    Guiyom.Display.release (lease);

    -- Reconstructing Window_Resource storage for the same generated handle
    -- must preserve the committed configuration watermark while clearing
    -- frames.
    ctx.confirm_destruction (handle, 1);
    ctx.restore_snapshot_resource
      (handle         => handle,
       owner_identity => Guiyom.Window_Identity(1),
       needs_creation => needs_creation);
    ctx.acquire_resource_lease (handle, lease);
    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 2,
       configuration_revision => 1,
       accepted               => accepted);

    Clair.Test.Assertions.assert_true
      (reporter,
       needs_creation and then not accepted and then
       Guiyom.Display.Resource_Pool.Tester
         .surface_configuration (ctx, handle).scales.display_scale =
           (numerator => 2, denominator => 1) and then
       Guiyom.Display.Resource_Pool.Tester
         .surface_configuration (ctx, handle).logical_client_size.value =
           (width => 200, height => 100) and then
       Guiyom.Display.Resource_Pool.Tester
         .surface_configuration (ctx, handle).physical_render_size.value =
           (width => 400, height => 200) and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Same-generation resource reconstruction must preserve complete " &
       "Surface configuration while revoking the retired target generation.");

    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (ctx, handle, 1);

    Guiyom.Display.begin_renderer_frame
      (lease                  => lease,
       buffer_idx             => 2,
       configuration_revision => 2,
       accepted               => accepted);
    Guiyom.Display.commit_renderer_frame
      (lease                  => lease,
       buffer_idx             => 2,
       configuration_revision => 2,
       target_generation      => 1,
       committed              => committed);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then committed,
       "Reconstructed storage must accept work only after a new target " &
       "generation is published.");

    Guiyom.Display.release (lease);
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_surface_configuration_revision_guards_frames;

  procedure test_resource_lease_acquire_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx    : Guiyom.Display.Resource_Pool.Tester.Context;
    handle : Guiyom.Window_Handle;
    lease  : Guiyom.Display.Resource_Lease;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle);

    ctx.acquire_resource_lease (handle => handle, lease => lease);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.is_valid (lease),
       True,
       "Valid display handle must acquire a resource lease.");

    Guiyom.Display.release (lease);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.is_valid (lease),
       False,
       "Releasing a resource lease must clear the lease.");

    ctx.invalidate_handle (handle);
    ctx.confirm_destruction (handle, 1);
    ctx.purge_deferred_resources;
  end test_resource_lease_acquire_release;

  procedure test_resource_lease_rejects_stale_handle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx    : Guiyom.Display.Resource_Pool.Tester.Context;
    handle : Guiyom.Window_Handle;
    lease  : Guiyom.Display.Resource_Lease;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle);

    ctx.invalidate_handle (handle);

    ctx.acquire_resource_lease (handle => handle, lease => lease);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.is_valid (lease),
       False,
       "Stale display handle must not acquire a resource lease.");

    ctx.confirm_destruction (handle, 1);
    ctx.purge_deferred_resources;
  end test_resource_lease_rejects_stale_handle;

  procedure test_resource_lease_double_release_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx    : Guiyom.Display.Resource_Pool.Tester.Context;
    handle : Guiyom.Window_Handle;
    lease  : Guiyom.Display.Resource_Lease;
    raised : Boolean := False;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle);

    ctx.acquire_resource_lease (handle => handle, lease => lease);
    Guiyom.Display.release (lease);

    begin
      Guiyom.Display.release (lease);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       raised,
       True,
       "Duplicate resource lease release must be rejected.");

    ctx.invalidate_handle (handle);
    ctx.confirm_destruction (handle, 1);
    ctx.purge_deferred_resources;
  end test_resource_lease_double_release_rejected;

  procedure test_resource_snapshot_copies_values
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx        : Guiyom.Display.Resource_Pool.Tester.Context;
    handle     : Guiyom.Window_Handle;
    snapshot   : Guiyom.Display.Resource_Snapshot;
    success    : Boolean;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self           => ctx,
       handle         => handle,
       native_handle  => System'to_address (16#ABCD#),
       device_context => System'to_address (16#DCBA#),
       width          => 800,
       height         => 600);

    success := ctx.snapshot_resource (handle, snapshot);

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       success,
       True,
       "Valid display handle must produce a bounded resource snapshot.");

    Clair.Test.Assertions.assert_equal_address
      (reporter,
       snapshot.native_handle,
       System'to_address (16#ABCD#),
       "Resource snapshot must copy native_handle.");

    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       snapshot.native_width,
       800,
       "Resource snapshot must copy native_width.");

    Clair.Test.Assertions.assert_equal_integer
      (reporter,
       snapshot.native_height,
       600,
       "Resource snapshot must copy native_height.");

    ctx.invalidate_handle (handle);
    ctx.confirm_destruction (handle, 1);
    ctx.purge_deferred_resources;
  end test_resource_snapshot_copies_values;

  procedure test_visibility_revisions_reject_stale_commands
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx      : Guiyom.Display.Resource_Pool.Tester.Context;
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    snapshot : Guiyom.Snapshot.System_Snapshot;
    prepared : Boolean := False;

    procedure cleanup is
    begin
      if prepared then
        ctx.invalidate_handle (handle);
        ctx.reap_orphaned_windows;
        ctx.purge_deferred_resources;
        prepared := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle);
    prepared := True;

    declare
      show_revision_2 : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Show_Window) :=
          (kind        => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (content_readiness => <>, handle          => handle,
              revision        => 2,
              is_modal        => False,
              parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
              activation_mode => Guiyom.No_Activate, position_control => <>));

      hide_revision_1 : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Hide_Window) :=
          (kind        => Guiyom.Display_Commands.Hide_Window,
           hide_window => (handle => handle, revision => 1));

      hide_revision_3 : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Hide_Window) :=
          (kind        => Guiyom.Display_Commands.Hide_Window,
           hide_window => (handle => handle, revision => 3));
    begin
      Guiyom.Display.Command_Execution.execute (show_revision_2'access, ctx);
      Guiyom.Display.Command_Execution.execute (show_revision_2'access, ctx);
      Guiyom.Display.Command_Execution.execute (hide_revision_1'access, ctx);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester.shown_window_count (ctx) = 1
           and then
         Guiyom.Display.Resource_Pool.Tester.hidden_window_count (ctx) = 0,
         "Duplicate and older incremental visibility revisions must be " &
         "ignored.");

      snapshot.count := 1;
      snapshot.windows(1).handle := handle;
      snapshot.windows(1).initial_client_size :=
        (width => 640, height => 480);
      snapshot.windows(1).size_control.handle := handle;
      snapshot.windows(1).is_visible := True;
      snapshot.windows(1).z_order := 1;

      snapshot.windows(1).control_revision := 1;
      Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester.shown_window_count (ctx) = 1
           and then
         Guiyom.Display.Resource_Pool.Tester.hidden_window_count (ctx) = 0,
         "An older recovery snapshot must not override newer control state.");

      snapshot.windows(1).is_visible := False;
      snapshot.windows(1).control_revision := 2;
      Guiyom.Display.Reconciliation.reconcile_snapshot (ctx, snapshot);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester.hidden_window_count (ctx) = 1,
         "An equal recovery revision must be reapplied after physical loss.");

      Guiyom.Display.Command_Execution.execute (hide_revision_3'access, ctx);
      Guiyom.Display.Command_Execution.execute (show_revision_2'access, ctx);

      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Display.Resource_Pool.Tester.shown_window_count (ctx) = 1
           and then
         Guiyom.Display.Resource_Pool.Tester.hidden_window_count (ctx) = 2,
         "Only revisions newer than the recovery baseline may execute.");
    end;

    ctx.invalidate_handle (handle);
     ctx.confirm_destruction (handle, 4);
    ctx.cleanup_deferred_resources;

    Clair.Test.Assertions.assert_false
      (reporter,
       ctx.has_deferred_resources,
       "Ignored stale visibility operations must release every " &
       "resource lease.");

    prepared := False;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_visibility_revisions_reject_stale_commands;

  procedure test_destroy_revisions_reject_stale_commands
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx      : Guiyom.Display.Resource_Pool.Tester.Context;
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    prepared : Boolean := False;

    procedure cleanup is
    begin
      if prepared then
        ctx.reap_orphaned_windows;
        ctx.purge_deferred_resources;
        prepared := False;
      end if;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle);
    prepared := True;

    declare
      show_revision_2 : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Show_Window) :=
          (kind        => Guiyom.Display_Commands.Show_Window,
           show_window =>
             (content_readiness => <>, handle          => handle,
              revision        => 2,
              is_modal        => False,
              parent_handle   => Guiyom.NULL_WINDOW_HANDLE,
              activation_mode => Guiyom.No_Activate, position_control => <>));

      stale_destroy : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Destroy_Window) :=
          (kind           => Guiyom.Display_Commands.Destroy_Window,
           destroy_window => (handle => handle, revision => 2));

      fresh_destroy : aliased constant Guiyom.Display_Commands.Command
        (Guiyom.Display_Commands.Destroy_Window) :=
          (kind           => Guiyom.Display_Commands.Destroy_Window,
           destroy_window => (handle => handle, revision => 3));
    begin
      Guiyom.Display.Command_Execution.execute (show_revision_2'access, ctx);
      ctx.invalidate_handle (handle);

      Guiyom.Display.Command_Execution.execute (stale_destroy'access, ctx);

      Clair.Test.Assertions.assert_true
        (reporter,
         not ctx.has_deferred_resources and then
         Guiyom.Display.Resource_Pool.Tester.destroyed_native_count (ctx) = 0,
         "Equal or older destroy revisions must not detach a resource.");

      Guiyom.Display.Command_Execution.execute (fresh_destroy'access, ctx);

      Clair.Test.Assertions.assert_true
        (reporter,
         ctx.has_deferred_resources,
         "A strictly newer destroy revision must defer the resource.");

      ctx.cleanup_deferred_resources;

      Clair.Test.Assertions.assert_true
        (reporter,
         not ctx.has_deferred_resources and then
         Guiyom.Display.Resource_Pool.Tester.destroyed_native_count (ctx) = 1,
         "Accepted destroy revision must release the native resource once.");
    end;

    prepared := False;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_destroy_revisions_reject_stale_commands;

  procedure test_replacement_watermark_uses_highest_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;

    ctx       : Guiyom.Display.Resource_Pool.Tester.Context;
    result    : Guiyom.Display.Exact_Handle_Retirement_Result;
    handle    : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    slot      : constant Guiyom.Display.Slot_Index := 7;
    allocated_generation : Unsigned_32;
  begin
    Guiyom.Display.Resource_Pool.Tester.configure_raster_budget_for_test (ctx);
    ctx.install_replacement_retirement_watermark
      (slot       => slot,
       generation => 3,
       revision   => 9,
       result     => result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Display.Retirement_Tombstone_Installed,
       "Highest pending generation must install a pristine tombstone.");

    ctx.install_replacement_retirement_watermark
      (slot       => slot,
       generation => 1,
       revision   => 4,
       result     => result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Display.Already_Retired and then
       Guiyom.Display.Resource_Pool.Tester.slot_generation (ctx, slot) = 4,
       "A lower pending generation must not move the watermark backward.");

    Guiyom.Display.Resource_Pool.Tester.select_next_free_slot
      (ctx, Guiyom.Window_Handle(slot));
    handle               := ctx.allocate_handle (Guiyom.Window_Identity(1));
    allocated_generation := Unsigned_32(Shift_Right (Unsigned_64(handle), 32));

    Clair.Test.Assertions.assert_true
      (reporter,
       allocated_generation = 4,
       "Allocation after generation-3 retirement must start at generation 4.");

    ctx.invalidate_handle (handle);
    ctx.confirm_destruction (handle, 10);
    ctx.purge_deferred_resources;
  end test_replacement_watermark_uses_highest_generation;

  procedure test_pristine_watermark_blocks_stale_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;

    ctx            : Guiyom.Display.Resource_Pool.Tester.Context;
    result         : Guiyom.Display.Exact_Handle_Retirement_Result;
    needs_creation : Boolean := True;
    slot           : constant Guiyom.Display.Slot_Index := 11;
    stale_handle   : constant Guiyom.Window_Handle := Guiyom.Window_Handle
      (Shift_Left (Unsigned_64(3), 32) or Unsigned_64(slot));
  begin
    ctx.install_replacement_retirement_watermark
      (slot       => slot,
       generation => 3,
       revision   => 12,
       result     => result);

    ctx.restore_snapshot_resource
      (handle         => stale_handle,
       owner_identity => Guiyom.Window_Identity(1),
       needs_creation => needs_creation);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Display.Retirement_Tombstone_Installed and then
       not needs_creation and then
       Guiyom.Display.Resource_Pool.Tester.slot_generation (ctx, slot) = 4,
       "A pristine retirement watermark must reject a queued stale snapshot.");
  end test_pristine_watermark_blocks_stale_snapshot;

  procedure test_generation_last_becomes_permanently_exhausted
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;

    ctx    : Guiyom.Display.Resource_Pool.Tester.Context;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    result : Guiyom.Display.Exact_Handle_Retirement_Result;
    slot   : constant Guiyom.Display.Slot_Index := 13;
    allocated_generation : Unsigned_32;
  begin
    Guiyom.Display.Resource_Pool.Tester.configure_raster_budget_for_test (ctx);
    Guiyom.Display.Resource_Pool.Tester.configure_inactive_slot
      (ctx,
       slot            => slot,
       next_generation => Unsigned_32'last);

    handle               := ctx.allocate_handle (Guiyom.Window_Identity(1));
    allocated_generation := Unsigned_32(Shift_Right (Unsigned_64(handle), 32));

    Clair.Test.Assertions.assert_true
      (reporter,
       allocated_generation = Unsigned_32'last,
       "The final native generation must remain allocatable exactly once.");

    ctx.invalidate_handle (handle);
    ctx.ensure_current_display_exact_retirement
      (handle   => handle,
       revision => 1,
       result   => result);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Display.Generation_Exhausted and then
       Guiyom.Display.Resource_Pool.Tester.slot_is_generation_exhausted
         (ctx, slot) and then
       Guiyom.Display.Resource_Pool.Tester.slot_generation (ctx, slot) =
         Unsigned_32'last,
       "Generation Last retirement must permanently quarantine the slot.");

    ctx.confirm_destruction (handle, 1);
    ctx.purge_deferred_resources;
  end test_generation_last_becomes_permanently_exhausted;

  procedure test_surface_observation_sequence_follows_generation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use Interfaces;

    ctx               : Guiyom.Display.Resource_Pool.Tester.Context;
    first_handle      : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    restored_handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    allocated_handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    slot              : Guiyom.Display.Slot_Index;
    next_generation   : Unsigned_32;
    first_sequence    :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    second_sequence   :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    same_generation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    restored_generation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    allocated_generation_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    needs_creation  : Boolean := False;
    scale_available : Boolean := False;
    captured_scale  : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
  begin
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => first_handle);
    slot := Guiyom.Display.Slot_Index
      (Unsigned_64(first_handle) and 16#FFFF_FFFF#);

    scale_available := ctx.capture_surface_observation_scale
      (first_handle, captured_scale);
    Clair.Test.Assertions.assert_false
      (reporter,
       scale_available,
       "A generated Surface has no qualified scale before its first " &
       "observation.");

    ctx.issue_surface_observation
      (first_handle,
       (numerator => 2, denominator => 1),
       first_sequence);
    scale_available := ctx.capture_surface_observation_scale
      (first_handle, captured_scale);

    Clair.Test.Assertions.assert_true
      (reporter,
       scale_available and then first_sequence = 1 and then
       captured_scale =
         Guiyom.Rational_Scale'(numerator => 2, denominator => 1),
       "First issued observation must publish its qualified Surface scale.");

    ctx.issue_surface_observation
      (first_handle,
       (numerator => 3, denominator => 2),
       second_sequence);

    declare
      lease : Guiyom.Display.Resource_Lease;
      observation : Guiyom.Window_Surface_Observation :=
        (sequence => second_sequence, others => <>);
    begin
      ctx.qualify_surface_observation (first_handle, observation);
      ctx.acquire_resource_lease (first_handle, lease);
      Clair.Test.Assertions.assert_true (reporter,
        Guiyom.Display.Resource_Pool.Tester.has_content_observation_for_test (lease),
        "Qualified native observation is cached before native replacement.");
      Guiyom.Display.Resource_Pool.clear_native_resource (lease);
      Clair.Test.Assertions.assert_false (reporter,
        Guiyom.Display.Resource_Pool.Tester.has_content_observation_for_test (lease),
        "Native replacement clears content proof without retiring the logical handle.");
      Guiyom.Display.release (lease);
    exception when others => Guiyom.Display.release (lease); raise;
    end;

    -- Detach and reconstruct the physical resource without retiring the
    -- generated handle.  Observation ordering and the last issued scale belong
    -- to that handle lifetime, not to one replaceable Window_Resource
    -- allocation.
    ctx.confirm_destruction (first_handle, 1);
    ctx.restore_snapshot_resource
      (handle         => first_handle,
       owner_identity => Guiyom.Window_Identity(1),
       needs_creation => needs_creation);
    scale_available := ctx.capture_surface_observation_scale
      (first_handle, captured_scale);
    ctx.issue_surface_observation
      (first_handle, Guiyom.UNIT_SCALE, same_generation_sequence);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_sequence = 1 and then
       second_sequence = 2 and then
       needs_creation and then
       scale_available and then
       captured_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       same_generation_sequence = 3,
       "Surface observation order and scale must survive same-generation " &
       "resource reconstruction.");

    ctx.invalidate_handle (first_handle);
    ctx.confirm_destruction (first_handle, 2);
    ctx.purge_deferred_resources;

    -- Reconciliation may activate the next generated handle directly without
    -- allocate_handle.  That is a new lifetime and must reset observation
    -- state.
    next_generation :=
      Guiyom.Display.Resource_Pool.Tester.slot_generation (ctx, slot);
    restored_handle := Guiyom.Window_Handle
      (Shift_Left (Unsigned_64(next_generation), 32) or Unsigned_64(slot));
    needs_creation := False;
    ctx.restore_snapshot_resource
      (handle         => restored_handle,
       owner_identity => Guiyom.Window_Identity(1),
       needs_creation => needs_creation);
    scale_available := ctx.capture_surface_observation_scale
      (restored_handle, captured_scale);
    ctx.issue_surface_observation
      (restored_handle,
       (numerator => 4, denominator => 3),
       restored_generation_sequence);

    Clair.Test.Assertions.assert_true
      (reporter,
       restored_handle /= first_handle and then
       needs_creation and then not scale_available and then
       captured_scale = Guiyom.UNIT_SCALE and then
       restored_generation_sequence = 1,
       "A reconciliation-activated generation must start with no qualified " &
       "scale and a new sequence.");

    ctx.invalidate_handle (restored_handle);
    ctx.confirm_destruction (restored_handle, 3);
    ctx.purge_deferred_resources;

    Guiyom.Display.Resource_Pool.Tester.select_next_free_slot
      (ctx, restored_handle);
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => allocated_handle);
    scale_available := ctx.capture_surface_observation_scale
      (allocated_handle, captured_scale);
    ctx.issue_surface_observation
      (allocated_handle,
       (numerator => 5, denominator => 4),
       allocated_generation_sequence);

    Clair.Test.Assertions.assert_true
      (reporter,
       allocated_handle /= restored_handle and then
       not scale_available and then
       captured_scale = Guiyom.UNIT_SCALE and then
       allocated_generation_sequence = 1,
       "An allocated generated handle must start with no qualified scale and " &
       "a new observation sequence.");

    ctx.invalidate_handle (allocated_handle);
    ctx.confirm_destruction (allocated_handle, 4);
    ctx.purge_deferred_resources;
  exception
    when others =>
      if first_handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (first_handle);
        ctx.confirm_destruction (first_handle, 5);
      end if;
      if restored_handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (restored_handle);
        ctx.confirm_destruction (restored_handle, 5);
      end if;
      if allocated_handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (allocated_handle);
        ctx.confirm_destruction (allocated_handle, 6);
      end if;
      ctx.purge_deferred_resources;
      raise;
  end test_surface_observation_sequence_follows_generation;

  procedure test_renderer_raster_budget_is_aggregate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx      : Guiyom.Display.Resource_Pool.Tester.Context;
    factory  : aliased Guiyom.Renderer.Tester.Fault_Factory;
    handles  : array (1 .. 3) of Guiyom.Window_Handle :=
      [others => Guiyom.NULL_WINDOW_HANDLE];
    leases   : array (1 .. 3) of Guiyom.Display.Resource_Lease;
    batch    : Guiyom.Render_Commands.Batch;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    budget   : Guiyom.Raster_Allocation.Budget_Snapshot;
    target_generation : Guiyom.Renderer.Render_Target_Generation;
    ready    : Boolean := False;
    rejected : Boolean := False;
    exact    : constant Guiyom.Raster_Allocation_Byte_Count := 2_560_000;
    grown    : constant Guiyom.Raster_Allocation_Byte_Count := 2_566_400;

    procedure cleanup is
    begin
      for index in leases'range loop
        if Guiyom.Display.is_valid (leases(index)) then
          begin
            Guiyom.Display.free_renderer (leases(index));
          exception
            when others => null;
          end;
          Guiyom.Display.release (leases(index));
        end if;
      end loop;

      for index in handles'range loop
        if handles(index) /= Guiyom.NULL_WINDOW_HANDLE then
          ctx.invalidate_handle (handles(index));
          ctx.confirm_destruction
            (handles(index),
             Guiyom.Protocol.Window_Control.Control_Revision(20 + index));
          handles(index) := Guiyom.NULL_WINDOW_HANDLE;
        end if;
      end loop;
      ctx.purge_deferred_resources;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.configure_raster_budget_for_test
      (ctx, exact * 2);
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));

    for index in handles'range loop
      Guiyom.Display.Resource_Pool.Tester.prepare_resource
        (ctx, handles(index), width => 400, height => 400);
      ctx.acquire_resource_lease (handles(index), leases(index));
    end loop;

    Guiyom.Display.resize_renderer_if_needed (leases(1), 400, 400, ready);
    Guiyom.Display.resize_renderer_if_needed (leases(2), 400, 400, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.reserved_bytes = exact * 2 and then
       snapshot.create_attempt_count = 2 and then snapshot.live_renderer_count = 2,
       "Two renderer owners must consume the exact shared Runtime-style capacity.");

    begin
      Guiyom.Display.resize_renderer_if_needed (leases(3), 400, 400, ready);
    exception
      when Guiyom.Raster_Allocation.Budget_Exhausted =>
        rejected := True;
    end;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then snapshot.create_attempt_count = 2 and then
       snapshot.live_renderer_count = 2,
       "A third individually-valid Window must queue before factory allocation.");

    Guiyom.Display.free_renderer (leases(2));
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       budget.reserved_bytes = exact * 2 and then
       budget.waiter_count = 0 and then budget.granted_waiter_count = 1,
       "Concrete destruction must transfer returned capacity to the exact queued Window.");

    Guiyom.Display.resize_renderer_if_needed (leases(3), 400, 400, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.granted_waiter_count = 0 and then
       snapshot.create_attempt_count = 3 and then snapshot.live_renderer_count = 2,
       "The queued Window must consume its provisional grant before renderer creation.");

    rejected := False;
    begin
      Guiyom.Display.resize_renderer_if_needed (leases(1), 401, 400, ready);
    exception
      when Guiyom.Raster_Allocation.Budget_Exhausted =>
        rejected := True;
    end;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then snapshot.resize_attempt_count = 0 and then
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) = exact and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handles(1)) = 1,
       "Aggregate growth exhaustion must queue before renderer resize and preserve the target.");

    Guiyom.Display.free_renderer (leases(3));
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       budget.reserved_bytes = grown and then
       budget.waiter_count = 0 and then budget.granted_waiter_count = 1,
       "Capacity returned by another Window must provisionally grant the queued growth delta.");

    Guiyom.Display.resize_renderer_if_needed (leases(1), 401, 400, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.granted_waiter_count = 0 and then
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) = grown,
       "Queued growth must consume its exact capacity-return grant.");

    -- Materialize every old large frame slot before shrinking. The reservation
    -- must then retire only as each concrete old slot is successfully replaced.
    for index in Guiyom.Frame_Index loop
      Guiyom.Display.draw_renderer_batch
        (leases(1), batch, index, target_generation);
    end loop;

    Guiyom.Display.resize_renderer_if_needed (leases(1), 200, 200, ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) = grown,
       "Logical shrink must retain bytes while larger frame slots still exist.");

    Guiyom.Display.draw_renderer_batch
      (leases(1), batch, 0, target_generation);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) =
           2_084_800,
       "One reused slot must return only its retired raster delta.");

    -- A later growth while three older large slots remain must cover the
    -- mixed live set, not merely compare the new whole-frame-set total with
    -- the current aggregate reservation. Here 300x300 is smaller than the
    -- retained 401x400 slots but larger than the already-shrunk slot.
    Guiyom.Display.resize_renderer_if_needed (leases(1), 300, 300, ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) =
           2_284_800,
       "Growth after partial shrink must reserve the mixed old/new slot peak.");

    -- Return the logical target to the smaller size. No bytes are returned
    -- merely by this logical resize; concrete slot reuse remains the proof of
    -- retirement.
    Guiyom.Display.resize_renderer_if_needed (leases(1), 200, 200, ready);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) =
           2_284_800,
       "Logical shrink must retain the mixed reservation until slot reuse.");

    for index in Guiyom.Frame_Index loop
      if index /= 0 then
        Guiyom.Display.draw_renderer_batch
          (leases(1), batch, index, target_generation);
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester
         .renderer_reserved_bytes_for_test (ctx, handles(1)) = 640_000,
       "All reused slots must converge the reservation to the smaller frame set.");

    Guiyom.Display.resize_renderer_if_needed (leases(3), 400, 400, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.reserved_bytes = 3_200_000,
       "Reclaimed shrink capacity must be available to a different Window.");

    cleanup;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter, budget.reserved_bytes = 0,
       "Renderer aggregate cleanup must return every reservation.");
  exception
    when others =>
      cleanup;
      raise;
  end test_renderer_raster_budget_is_aggregate;

  procedure test_renderer_raster_failure_ownership_is_exact
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx      : Guiyom.Display.Resource_Pool.Tester.Context;
    factory  : aliased Guiyom.Renderer.Tester.Fault_Factory;
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease    : Guiyom.Display.Resource_Lease;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    budget   : Guiyom.Raster_Allocation.Budget_Snapshot;
    ready    : Boolean := False;
    failed   : Boolean := False;
    exact    : constant Guiyom.Raster_Allocation_Byte_Count := 2_560_000;

    procedure cleanup is
    begin
      if Guiyom.Display.is_valid (lease) then
        begin
          Guiyom.Display.free_renderer (lease);
        exception
          when others => null;
        end;
        Guiyom.Display.release (lease);
      end if;
      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 30);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;
      begin
        ctx.purge_deferred_resources;
      exception
        when others => null;
      end;
    end cleanup;
  begin
    Guiyom.Display.Resource_Pool.Tester.configure_raster_budget_for_test
      (ctx, 4_000_000);
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (ctx, handle, width => 400, height => 400);
    ctx.acquire_resource_lease (handle, lease);

    Guiyom.Renderer.Tester.fail_next_create (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 400, 400, ready);
    exception
      when Storage_Error =>
        failed := True;
    end;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then budget.reserved_bytes = 0,
       "Create failure without concrete renderer must roll back its reservation.");

    failed := False;
    Guiyom.Renderer.Tester.fail_next_partial_create (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 400, 400, ready);
    exception
      when Storage_Error =>
        failed := True;
    end;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then budget.reserved_bytes = 0 and then
       snapshot.live_renderer_count = 0,
       "Partial create failure must release bytes only after successful rollback destruction.");

    failed := False;
    Guiyom.Renderer.Tester.fail_next_partial_create (factory);
    Guiyom.Renderer.Tester.fail_next_destroy (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 400, 400, ready);
    exception
      when Program_Error =>
        failed := True;
    end;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then budget.reserved_bytes = exact and then
       snapshot.live_renderer_count = 1,
       "Failed rollback destruction must retain both renderer and reservation.");

    -- The failed rollback renderer is cleanup-only. A later target attempt
    -- destroys it, returns its bytes, then acquires a fresh exact reservation.
    Guiyom.Display.resize_renderer_if_needed (lease, 400, 400, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.reserved_bytes = exact,
       "Recovery must transfer ownership through destroy-then-create without drift.");

    Guiyom.Renderer.Tester.fail_next_resize (factory);
    failed := False;
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 500, 400, ready);
    exception
      when Storage_Error =>
        failed := True;
    end;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then budget.reserved_bytes = 3_200_000 and then
       snapshot.resize_attempt_count = 1,
       "Failed growth must retain the conservative reservation until renderer destruction.");

    Guiyom.Display.resize_renderer_if_needed (lease, 300, 300, ready);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then budget.reserved_bytes = 1_440_000,
       "Invalid-target recovery must release retained growth only after destruction.");

    Guiyom.Renderer.Tester.fail_next_destroy (factory);
    failed := False;
    begin
      Guiyom.Display.free_renderer (lease);
    exception
      when Program_Error =>
        failed := True;
    end;
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then budget.reserved_bytes = 1_440_000,
       "Failed final destruction must never advertise retained raster bytes as free.");

    Guiyom.Display.free_renderer (lease);
    budget := Guiyom.Display.Resource_Pool.Tester
      .raster_budget_snapshot_for_test (ctx);
    Clair.Test.Assertions.assert_true
      (reporter, budget.reserved_bytes = 0,
       "Successful retry destruction must finally return the reservation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_renderer_raster_failure_ownership_is_exact;

  procedure test_target_transition_failures_are_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    batch   : Guiyom.Render_Commands.Batch;
    frame   : Guiyom.Display.Resource_Frame_Snapshot;
    accepted          : Boolean := False;
    committed         : Boolean := False;
    revision_advanced : Boolean := False;
    target_ready      : Boolean := False;
    retry_requested   : Boolean := False;
    first_retry       : Boolean := False;
    second_retry      : Boolean := False;
    failure_observed  : Boolean := False;
    guard_held        : Boolean := False;
    lease_held        : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);

      if guard_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.end_present_frame (lease);
        guard_held := False;
      end if;
      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;
      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 10);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;
      ctx.purge_deferred_resources;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);

    ctx.publish_surface_configuration_revision (handle, 1, revision_advanced);
    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;
    Guiyom.Display.begin_renderer_frame (lease, 0, 1, accepted);

    Guiyom.Renderer.Tester.fail_next_create (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then accepted and then failure_observed and then
       not target_ready and then snapshot.create_attempt_count = 1 and then
       snapshot.destroy_count = 0 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Initial target allocation failure must publish no usable target.");

    Guiyom.Display.request_renderer_retry (lease, 1, first_retry);
    Guiyom.Display.request_renderer_retry (lease, 1, second_retry);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_retry and then not second_retry,
       "One configuration may arm at most one automatic target retry.");

    Guiyom.Display.set_native_size (lease, 240, 120);
    ctx.publish_surface_configuration_revision (handle, 2, revision_advanced);
    Guiyom.Display.request_renderer_retry (lease, 1, retry_requested);
    Guiyom.Display.begin_renderer_frame (lease, 0, 2, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 240, 120, target_ready);
    Guiyom.Display.draw_renderer_batch (lease, batch, 0, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 0, 2, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 0, accepted);
    guard_held := accepted;
    frame      := Guiyom.Display.snapshot_present_frame (lease, 0);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then not retry_requested and then
       target_ready and then committed and then guard_held and then
       frame.valid and then frame.width = 240 and then frame.height = 120,
       "A newer configuration must replace stale retry authority and render.");

    Guiyom.Display.set_native_size (lease, 300, 150);
    ctx.publish_surface_configuration_revision (handle, 3, revision_advanced);
    Guiyom.Display.begin_renderer_frame (lease, 1, 3, accepted);
    Guiyom.Renderer.Tester.fail_next_resize (factory);
    failure_observed := False;
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 300, 150, target_ready);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Guiyom.Display.request_renderer_retry (lease, 3, first_retry);
    Guiyom.Display.request_renderer_retry (lease, 3, second_retry);
    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then accepted and then failure_observed and then
       not first_retry and then not second_retry and then
       snapshot.last_resize_width = 300 and then
       snapshot.last_resize_height = 150 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Active presentation must retain, not consume, target retry authority.");

    Guiyom.Display.set_native_size (lease, 360, 180);
    ctx.publish_surface_configuration_revision (handle, 4, revision_advanced);
    Guiyom.Display.request_renderer_retry (lease, 3, retry_requested);
    Guiyom.Display.begin_renderer_frame (lease, 1, 4, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 360, 180, target_ready);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then not retry_requested and then accepted and then
       not target_ready and then snapshot.destroy_count = 0,
       "Recovery must not destroy a target protected by active presentation.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.begin_renderer_frame (lease, 1, 4, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 360, 180, target_ready);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then target_ready and then
       snapshot.create_attempt_count = 3 and then
       snapshot.destroy_count = 1 and then
       snapshot.last_create_width = 360 and then
       snapshot.last_create_height = 180 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) = 1,
       "Idle recovery must recreate only the newest requested target.");

    Guiyom.Renderer.Tester.fail_next_begin_frame (factory);
    failure_observed := False;
    begin
      Guiyom.Display.draw_renderer_batch (lease, batch, 1, target_generation);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;
    Guiyom.Display.begin_present_frame (lease, 1, accepted);
    Guiyom.Display.request_renderer_retry (lease, 4, first_retry);
    Guiyom.Display.request_renderer_retry (lease, 4, second_retry);

    Clair.Test.Assertions.assert_true
      (reporter,
       failure_observed,
       "Frame allocation failure must propagate as Storage_Error.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not accepted,
       "Frame allocation failure must publish no frame.");

    Clair.Test.Assertions.assert_true
      (reporter,
       first_retry and then not second_retry,
       "Frame allocation failure must arm one retry.");

    Guiyom.Display.set_native_size (lease, 400, 200);
    ctx.publish_surface_configuration_revision (handle, 5, revision_advanced);
    Guiyom.Display.request_renderer_retry (lease, 4, retry_requested);
    Guiyom.Display.begin_renderer_frame (lease, 2, 5, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 400, 200, target_ready);
    Guiyom.Display.draw_renderer_batch (lease, batch, 2, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 2, 5, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 2, accepted);
    guard_held := accepted;
    frame      := Guiyom.Display.snapshot_present_frame (lease, 2);
    snapshot   := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then not retry_requested and then
       target_ready and then committed and then guard_held and then
       target_generation = 2 and then frame.valid and then
       frame.width = 400 and then frame.height = 200 and then
       snapshot.create_attempt_count = 3 and then
       snapshot.destroy_count = 1 and then
       snapshot.resize_attempt_count = 2 and then
       snapshot.begin_frame_count = 3,
       "Newest configuration must recover with bounded transition work.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.release (lease);
    lease_held := False;
    cleanup;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.destroy_count = 2,
       "Final resource cleanup must destroy the recovered renderer once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_target_transition_failures_are_bounded;

  procedure test_invalid_target_retry_waits_for_present_completion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    batch   : Guiyom.Render_Commands.Batch;
    advanced          : Boolean := False;
    accepted          : Boolean := False;
    committed         : Boolean := False;
    target_ready      : Boolean := False;
    failure_observed  : Boolean := False;
    guard_held        : Boolean := False;
    lease_held        : Boolean := False;
    retry_requested   : Boolean := False;
    retry_ready       : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);

      if guard_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.end_present_frame (lease);
        guard_held := False;
      end if;

      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;

      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 10);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;
      ctx.cleanup_deferred_resources;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);

    ctx.publish_surface_configuration_revision (handle, 1, advanced);
    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;
    Guiyom.Display.begin_renderer_frame (lease, 0, 1, accepted);
    Guiyom.Display.resize_renderer_if_needed
      (lease, 200, 100, target_ready);
    Guiyom.Display.draw_renderer_batch
      (lease, batch, 0, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 0, 1, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 0, accepted);
    guard_held := accepted;

    Clair.Test.Assertions.assert_true
      (reporter,
       advanced and then target_ready and then committed and then
       guard_held and then target_generation = 1,
       "Retry fixture must hold one admitted presentation.");

    Guiyom.Display.set_native_size (lease, 260, 130);
    ctx.publish_surface_configuration_revision (handle, 2, advanced);
    Guiyom.Display.begin_renderer_frame (lease, 1, 2, accepted);
    Guiyom.Renderer.Tester.fail_next_resize (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed
        (lease, 260, 130, target_ready);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;

    Guiyom.Display.request_renderer_retry (lease, 2, retry_requested);

    Clair.Test.Assertions.assert_true
      (reporter, advanced,
       "Retry fixture must advance to the failed configuration.");
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "Retry fixture must admit renderer work for the failed configuration.");
    Clair.Test.Assertions.assert_true
      (reporter, failure_observed,
       "Retry fixture must observe one failed target resize.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Resize failure must invalidate the published target generation.");
    Clair.Test.Assertions.assert_false
      (reporter,
       retry_requested,
       "Invalid-target recovery must wait for active presentation to finish.");

    Guiyom.Display.end_present_frame (lease, retry_ready);
    guard_held := False;
    Clair.Test.Assertions.assert_true
      (reporter, retry_ready,
       "Last present completion must release the retained renderer retry.");

    Guiyom.Display.request_renderer_retry (lease, 2, retry_requested);
    Clair.Test.Assertions.assert_false
      (reporter, retry_requested,
       "Released renderer retry must remain bounded to one attempt.");

    Guiyom.Display.release (lease);
    lease_held := False;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_invalid_target_retry_waits_for_present_completion;

  procedure test_partial_create_rollback_retains_renderer_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    target_ready     : Boolean := False;
    failure_observed : Boolean := False;
    lease_held       : Boolean := False;

    procedure cleanup is
    begin
      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;
      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 10);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;
      ctx.purge_deferred_resources;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);
    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;

    Guiyom.Renderer.Tester.fail_next_partial_create (factory);
    Guiyom.Renderer.Tester.fail_next_destroy (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    exception
      when Program_Error =>
        failure_observed := True;
    end;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       failure_observed and then not target_ready and then
       snapshot.create_attempt_count = 1 and then
       snapshot.destroy_attempt_count = 1 and then
       snapshot.destroy_count = 0 and then
       snapshot.live_renderer_count = 1 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Failed create rollback must retain one unpublished renderer.");

    Guiyom.Display.resize_renderer_if_needed (lease, 240, 120, target_ready);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       target_ready and then snapshot.create_attempt_count = 2 and then
       snapshot.destroy_attempt_count = 2 and then
       snapshot.destroy_count = 1 and then
       snapshot.live_renderer_count = 1 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) = 1,
       "Recovery must destroy retained ownership before replacement.");

    Guiyom.Display.release (lease);
    lease_held := False;
    cleanup;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.destroy_attempt_count = 3 and then
       snapshot.destroy_count = 2 and then
       snapshot.live_renderer_count = 0,
       "Final cleanup must leave no renderer ownership behind.");
  exception
    when others =>
      cleanup;
      raise;
  end test_partial_create_rollback_retains_renderer_ownership;

  procedure test_blocked_target_recovery_preserves_surface_progress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;

    blocked_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    progress_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    blocked_lease : Guiyom.Display.Resource_Lease;
    progress_lease : Guiyom.Display.Resource_Lease;
    blocked_batch : Guiyom.Render_Commands.Batch;
    progress_batch : Guiyom.Render_Commands.Batch;
    progress_frame : Guiyom.Display.Resource_Frame_Snapshot;

    blocked_revision_advanced  : Boolean := False;
    progress_revision_advanced : Boolean := False;
    blocked_accepted  : Boolean := False;
    progress_accepted : Boolean := False;
    blocked_committed  : Boolean := False;
    progress_committed : Boolean := False;
    blocked_target_ready  : Boolean := False;
    progress_target_ready : Boolean := False;
    failure_observed : Boolean := False;
    blocked_guard_held  : Boolean := False;
    progress_guard_held : Boolean := False;
    blocked_lease_held  : Boolean := False;
    progress_lease_held : Boolean := False;
    blocked_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    progress_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (blocked_batch);
      Guiyom.Render_Commands.clear (progress_batch);

      if progress_guard_held and then
         Guiyom.Display.is_valid (progress_lease)
      then
        Guiyom.Display.end_present_frame (progress_lease);
        progress_guard_held := False;
      end if;

      if blocked_guard_held and then
         Guiyom.Display.is_valid (blocked_lease)
      then
        Guiyom.Display.end_present_frame (blocked_lease);
        blocked_guard_held := False;
      end if;

      if progress_lease_held and then
         Guiyom.Display.is_valid (progress_lease)
      then
        Guiyom.Display.release (progress_lease);
        progress_lease_held := False;
      end if;

      if blocked_lease_held and then
         Guiyom.Display.is_valid (blocked_lease)
      then
        Guiyom.Display.release (blocked_lease);
        blocked_lease_held := False;
      end if;

      if progress_handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (progress_handle);
        ctx.confirm_destruction (progress_handle, 20);
        progress_handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;

      if blocked_handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (blocked_handle);
        ctx.confirm_destruction (blocked_handle, 20);
        blocked_handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;

      ctx.purge_deferred_resources;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));

    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => blocked_handle,
       width  => 200,
       height => 100);
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => progress_handle,
       width  => 320,
       height => 180);

    ctx.publish_surface_configuration_revision
      (blocked_handle, 1, blocked_revision_advanced);
    ctx.acquire_resource_lease (blocked_handle, blocked_lease);
    blocked_lease_held := True;
    Guiyom.Display.begin_renderer_frame (blocked_lease, 0, 1, blocked_accepted);
    Guiyom.Display.resize_renderer_if_needed
      (blocked_lease, 200, 100, blocked_target_ready);
    Guiyom.Display.draw_renderer_batch
      (blocked_lease, blocked_batch, 0, blocked_generation);
    Guiyom.Display.commit_renderer_frame
      (blocked_lease,
       0,
       1,
       blocked_generation,
       blocked_committed);
    Guiyom.Display.begin_present_frame (blocked_lease, 0, blocked_accepted);
    blocked_guard_held := blocked_accepted;

    Clair.Test.Assertions.assert_true
      (reporter,
       blocked_revision_advanced and then blocked_target_ready and then
       blocked_committed and then blocked_guard_held and then
       blocked_generation = 1,
       "The blocked Surface must first publish one admitted frame.");

    Guiyom.Display.set_native_size (blocked_lease, 260, 130);
    ctx.publish_surface_configuration_revision
      (blocked_handle, 2, blocked_revision_advanced);
    Guiyom.Display.begin_renderer_frame (blocked_lease, 1, 2, blocked_accepted);
    Guiyom.Renderer.Tester.fail_next_resize (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed
        (blocked_lease, 260, 130, blocked_target_ready);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;

    Guiyom.Display.begin_renderer_frame (blocked_lease, 1, 2, blocked_accepted);
    Guiyom.Display.resize_renderer_if_needed
      (blocked_lease, 260, 130, blocked_target_ready);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       blocked_revision_advanced and then blocked_accepted and then
       failure_observed and then not blocked_target_ready and then
       blocked_guard_held and then snapshot.resize_attempt_count = 1 and then
       snapshot.destroy_count = 0 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test
           (ctx, blocked_handle) =
             Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Active presentation must defer only its invalid target recovery.");

    ctx.publish_surface_configuration_revision
      (progress_handle, 1, progress_revision_advanced);
    ctx.acquire_resource_lease (progress_handle, progress_lease);
    progress_lease_held := True;
    Guiyom.Display.begin_renderer_frame
      (progress_lease, 2, 1, progress_accepted);
    Guiyom.Display.resize_renderer_if_needed
      (progress_lease, 320, 180, progress_target_ready);
    Guiyom.Display.draw_renderer_batch
      (progress_lease, progress_batch, 2, progress_generation);
    Guiyom.Display.commit_renderer_frame
      (progress_lease,
       2,
       1,
       progress_generation,
       progress_committed);
    Guiyom.Display.begin_present_frame (progress_lease, 2, progress_accepted);
    progress_guard_held := progress_accepted;
    progress_frame      :=
      Guiyom.Display.snapshot_present_frame (progress_lease, 2);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       progress_revision_advanced and then progress_target_ready and then
       progress_committed and then progress_guard_held and then
       progress_generation = 1 and then progress_frame.valid and then
       progress_frame.width = 320 and then progress_frame.height = 180 and then
       blocked_guard_held and then snapshot.create_attempt_count = 2 and then
       snapshot.destroy_count = 0 and then
       snapshot.resize_attempt_count = 1 and then
       snapshot.begin_frame_count = 2,
       "An unrelated Surface must render while target recovery is deferred.");

    cleanup;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.destroy_count = 2,
       "Final cleanup must destroy both Surface-local renderers exactly once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_blocked_target_recovery_preserves_surface_progress;

  procedure test_surface_destruction_cancels_target_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    stale_lease : Guiyom.Display.Resource_Lease;
    batch   : Guiyom.Render_Commands.Batch;

    accepted          : Boolean := False;
    committed         : Boolean := False;
    revision_advanced : Boolean := False;
    target_ready      : Boolean := False;
    retry_requested   : Boolean := False;
    failure_observed  : Boolean := False;
    guard_held        : Boolean := False;
    lease_held        : Boolean := False;
    stale_lease_held  : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);

      if guard_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.end_present_frame (lease);
        guard_held := False;
      end if;

      if stale_lease_held and then Guiyom.Display.is_valid (stale_lease) then
        Guiyom.Display.release (stale_lease);
        stale_lease_held := False;
      end if;

      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;

      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 40);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;

      ctx.cleanup_deferred_resources;
      if ctx.has_deferred_resources then
        ctx.purge_deferred_resources;
      end if;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);

    ctx.publish_surface_configuration_revision (handle, 1, revision_advanced);
    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;
    Guiyom.Display.begin_renderer_frame (lease, 0, 1, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    Guiyom.Display.draw_renderer_batch (lease, batch, 0, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 0, 1, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 0, accepted);
    guard_held := accepted;

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then target_ready and then committed and then
       guard_held and then target_generation = 1,
       "The retiring Surface must first own one admitted frame.");

    Guiyom.Display.set_native_size (lease, 260, 130);
    ctx.publish_surface_configuration_revision (handle, 2, revision_advanced);
    Guiyom.Display.begin_renderer_frame (lease, 1, 2, accepted);
    Guiyom.Renderer.Tester.fail_next_resize (factory);
    begin
      Guiyom.Display.resize_renderer_if_needed (lease, 260, 130, target_ready);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;

    Guiyom.Display.request_renderer_retry (lease, 2, retry_requested);
    Guiyom.Display.begin_renderer_frame (lease, 1, 2, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 260, 130, target_ready);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then accepted and then failure_observed and then
       not retry_requested and then not target_ready and then
       guard_held and then
       snapshot.create_attempt_count = 1 and then
       snapshot.resize_attempt_count = 1 and then
       snapshot.destroy_count = 0,
       "Invalid-target recovery must remain deferred by presentation.");

    ctx.invalidate_handle (handle);
    ctx.confirm_destruction (handle, 30);
    ctx.cleanup_deferred_resources;
    ctx.acquire_resource_lease (handle, stale_lease);
    stale_lease_held := Guiyom.Display.is_valid (stale_lease);
    snapshot         := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       ctx.has_deferred_resources and then not stale_lease_held and then
       snapshot.create_attempt_count = 1 and then
       snapshot.destroy_count = 0 and then ctx.destroyed_native_count = 0,
       "Surface retirement must reject stale admission and defer reclamation.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.release (lease);
    lease_held := False;
    ctx.cleanup_deferred_resources;
    ctx.cleanup_deferred_resources;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       not ctx.has_deferred_resources and then
       snapshot.create_attempt_count = 1 and then
       snapshot.resize_attempt_count = 1 and then
       snapshot.destroy_count = 1 and then ctx.destroyed_native_count = 1,
       "Completed retirement must reclaim target and native storage once.");

    handle := Guiyom.NULL_WINDOW_HANDLE;
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_surface_destruction_cancels_target_recovery;

  procedure test_resource_recovery_resets_target_state
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx     : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    snapshot : Guiyom.Renderer.Tester.Fault_Snapshot;
    handle  : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease   : Guiyom.Display.Resource_Lease;
    batch   : Guiyom.Render_Commands.Batch;
    frame   : Guiyom.Display.Resource_Frame_Snapshot;

    accepted          : Boolean := False;
    committed         : Boolean := False;
    revision_advanced : Boolean := False;
    target_ready      : Boolean := False;
    first_retry       : Boolean := False;
    second_retry      : Boolean := False;
    failure_observed  : Boolean := False;
    needs_creation    : Boolean := False;
    recovery_admitted : Boolean := False;
    guard_held        : Boolean := False;
    lease_held        : Boolean := False;
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);

      if guard_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.end_present_frame (lease);
        guard_held := False;
      end if;

      if lease_held and then Guiyom.Display.is_valid (lease) then
        Guiyom.Display.release (lease);
        lease_held := False;
      end if;

      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 40);
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;

      ctx.cleanup_deferred_resources;
      if ctx.has_deferred_resources then
        ctx.purge_deferred_resources;
      end if;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    Guiyom.Display.Resource_Pool.Tester.prepare_resource
      (self   => ctx,
       handle => handle,
       width  => 200,
       height => 100);

    ctx.publish_surface_configuration_revision (handle, 2, revision_advanced);
    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;
    Guiyom.Display.begin_renderer_frame (lease, 0, 2, accepted);
    Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    Guiyom.Display.draw_renderer_batch (lease, batch, 0, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 0, 2, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 0, accepted);
    guard_held := accepted;

    Clair.Test.Assertions.assert_true
      (reporter,
       revision_advanced and then target_ready and then committed and then
       guard_held and then target_generation = 1,
       "Recovery fixture must first publish one admitted frame.");

    Guiyom.Display.begin_renderer_frame (lease, 1, 2, accepted);
    Guiyom.Renderer.Tester.fail_next_begin_frame (factory);
    begin
      Guiyom.Display.draw_renderer_batch (lease, batch, 1, target_generation);
    exception
      when Storage_Error =>
        failure_observed := True;
    end;
    Guiyom.Display.request_renderer_retry (lease, 2, first_retry);
    Guiyom.Display.request_renderer_retry (lease, 2, second_retry);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then failure_observed and then first_retry and then
       not second_retry and then guard_held and then
       snapshot.create_attempt_count = 1 and then
       snapshot.begin_frame_count = 2 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) = 1,
       "Frame failure must arm one retry while the old frame is admitted.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.release (lease);
    lease_held := False;
    ctx.confirm_destruction (handle, 30);
    ctx.cleanup_deferred_resources;
    ctx.restore_snapshot_resource
      (handle,
       Guiyom.Window_Identity(1),
       needs_creation);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       needs_creation and then not ctx.has_deferred_resources and then
       snapshot.destroy_count = 1 and then
       ctx.destroyed_native_count = 1 and then
       Guiyom.Display.Resource_Pool.Tester.surface_configuration_revision
         (ctx, handle) = 2 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) =
           Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION,
       "Recovery must retain configuration but create fresh target state.");

    ctx.acquire_resource_lease (handle, lease);
    lease_held := True;
    Guiyom.Display.set_native_handle (lease, System'to_address (16#3000#));
    Guiyom.Display.set_device_context (lease, System'to_address (16#4000#));
    Guiyom.Display.set_native_size (lease, 200, 100);
    -- Exclusive, unbound fixture setup; no running backend is bypassed.
    Guiyom.Display.Resource_Pool.Tester.prepare_completed_incarnation_for_test
      (ctx, lease);
    Guiyom.Display.request_renderer_retry (lease, 2, first_retry);
    Guiyom.Display.request_renderer_retry (lease, 2, second_retry);
    Guiyom.Display.begin_renderer_frame (lease, 2, 2, recovery_admitted);
    Guiyom.Display.resize_renderer_if_needed (lease, 200, 100, target_ready);
    Guiyom.Display.begin_present_frame (lease, 0, accepted);
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       first_retry and then not second_retry and then recovery_admitted and then
       target_ready and then not accepted and then
       snapshot.create_attempt_count = 2 and then
       snapshot.destroy_count = 1 and then
       Guiyom.Display.Resource_Pool.Tester
         .current_render_target_generation_for_test (ctx, handle) = 1,
       "Recovery must reset retry and reject the lost resource frame.");

    Guiyom.Display.draw_renderer_batch (lease, batch, 2, target_generation);
    Guiyom.Display.commit_renderer_frame
      (lease, 2, 2, target_generation, committed);
    Guiyom.Display.begin_present_frame (lease, 2, accepted);
    guard_held := accepted;
    frame      := Guiyom.Display.snapshot_present_frame (lease, 2);
    snapshot   := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       committed and then guard_held and then target_generation = 1 and then
       frame.valid and then frame.width = 200 and then
       frame.height = 100 and then
       snapshot.create_attempt_count = 2 and then
       snapshot.destroy_count = 1 and then snapshot.begin_frame_count = 3,
       "Recovered resource must publish only its newly rendered frame.");

    Guiyom.Display.end_present_frame (lease);
    guard_held := False;
    Guiyom.Display.release (lease);
    lease_held := False;
    cleanup;
    snapshot := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.destroy_count = 2 and then ctx.destroyed_native_count = 2,
       "Recovery cleanup must destroy both resource generations once.");
  exception
    when others =>
      cleanup;
      raise;
  end test_resource_recovery_resets_target_state;

  procedure test_shutdown_common_phase_is_non_bypassable
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx    : Guiyom.Display.Resource_Pool.Tester.Context;
    handle : Guiyom.Window_Handle;
  begin
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
    Guiyom.Display.startup (ctx);
    Guiyom.Display.Resource_Pool.Tester.prepare_resource (ctx, handle);

    -- The tester's backend hook is intentionally empty. Framework shutdown
    -- must still reclaim the common Resource_Pool exactly once.
    Guiyom.Display.shutdown (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ctx.destroyed_native_count = 1,
       "Display shutdown must finalize common resources even when the backend hook performs no common chaining.");

    Guiyom.Display.shutdown (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ctx.destroyed_native_count = 1,
       "Repeated Display shutdown must not repeat completed common teardown.");

    Guiyom.Display.startup (ctx);
    Guiyom.Display.Resource_Pool.Tester.prepare_resource (ctx, handle);
    Guiyom.Display.shutdown (ctx);
    Clair.Test.Assertions.assert_true
      (reporter,
       ctx.destroyed_native_count = 2,
       "A new Display startup epoch must reopen common teardown ownership.");
  end test_shutdown_common_phase_is_non_bypassable;

  procedure test_terminal_failure_is_display_owned
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : aliased Guiyom.Display.Resource_Pool.Tester.Context;
    display : constant access Guiyom.Display.Context'class :=
      ctx'unchecked_access;
    failure : Guiyom.Display.Terminal_Failure_Snapshot;
    is_new  : Boolean;
  begin
    Guiyom.Display.prepare_control_storage (display.all);
    Guiyom.Display.record_terminal_failure (display.all, 42, is_new);
    Clair.Test.Assertions.assert_true
      (reporter, is_new,
       "First unacknowledged Display failure must publish sticky state.");

    Guiyom.Display.record_terminal_failure (display.all, 99, is_new);
    Clair.Test.Assertions.assert_false
      (reporter, is_new,
       "A pending Display failure must retain the first causative failure.");

    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       failure.valid and then failure.pending and then
       failure.code = 42 and then failure.generation = 1,
       "Terminal failure snapshot must remain durable until acknowledgement.");

    Guiyom.Display.acknowledge_terminal_failure (display.all, 0);
    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_true
      (reporter, failure.pending,
       "A stale terminal-failure acknowledgement must not clear ownership.");

    Guiyom.Display.acknowledge_terminal_failure
      (display.all, failure.generation);
    Guiyom.Display.record_terminal_failure (display.all, 99, is_new);
    failure := Guiyom.Display.get_terminal_failure (display.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       is_new and then failure.pending and then failure.code = 99 and then
       failure.generation = 2,
       "Acknowledgement must permit one newer failure generation.");
  end test_terminal_failure_is_display_owned;

  procedure test_deferred_cleanup_compacts_pinned_survivors
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ctx : Guiyom.Display.Resource_Pool.Tester.Context;
    factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
    handles : array (1 .. 4) of Guiyom.Window_Handle :=
      [others => Guiyom.NULL_WINDOW_HANDLE];
    leases : array (1 .. 4) of Guiyom.Display.Resource_Lease;
    state : Guiyom.Renderer.Tester.Fault_Snapshot;
    ready : Boolean := False;

    procedure cleanup is
    begin
      for index in handles'range loop
        if Guiyom.Display.is_valid (leases(index)) then
          Guiyom.Display.release (leases(index));
        end if;
        if handles(index) /= Guiyom.NULL_WINDOW_HANDLE then
          ctx.invalidate_handle (handles(index));
          ctx.confirm_destruction (handles(index), 20);
          handles(index) := Guiyom.NULL_WINDOW_HANDLE;
        end if;
      end loop;
      ctx.purge_deferred_resources;
    end cleanup;
  begin
    ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
    for index in handles'range loop
      Guiyom.Display.Resource_Pool.Tester.prepare_resource
        (ctx, handles(index), width => 16 * index, height => 16);
      ctx.acquire_resource_lease (handles(index), leases(index));
      Guiyom.Display.resize_renderer_if_needed
        (leases(index), 16 * index, 16, ready);
      if not ready then
        raise Program_Error with "pinned cleanup fixture renderer was not ready";
      end if;
      if index mod 2 = 1 then
        Guiyom.Display.release (leases(index));
      end if;
      ctx.invalidate_handle (handles(index));
      ctx.confirm_destruction (handles(index), 2);
      handles(index) := Guiyom.NULL_WINDOW_HANDLE;
    end loop;

    ctx.cleanup_deferred_resources;
    state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 2 and then state.live_renderer_count = 2 and then
       ctx.destroyed_native_count = 2 and then
       not ctx.deferred_slot_is_empty (1) and then
       not ctx.deferred_slot_is_empty (2) and then
       ctx.deferred_slot_is_empty (3) and then
       Guiyom.Display.native_width (leases(2)) = 32 and then
       Guiyom.Display.native_width (leases(4)) = 64,
       "Compaction must retain both pinned owners after reclaiming intervening entries.");

    Guiyom.Display.release (leases(2));
    ctx.cleanup_deferred_resources;
    state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_count = 3 and then state.live_renderer_count = 1 and then
       ctx.destroyed_native_count = 3 and then
       not ctx.deferred_slot_is_empty (1) and then
       ctx.deferred_slot_is_empty (2) and then
       Guiyom.Display.native_width (leases(4)) = 64,
       "The last pinned survivor must move once without duplicate ownership.");

    Guiyom.Display.release (leases(4));
    ctx.cleanup_deferred_resources;
    ctx.cleanup_deferred_resources;
    ctx.purge_deferred_resources;
    state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.destroy_attempt_count = 4 and then state.destroy_count = 4 and then
       state.live_renderer_count = 0 and then ctx.destroyed_native_count = 4 and then
       not ctx.has_deferred_resources,
       "Each deferred resource must be reclaimed exactly once after its last lease.");
    Guiyom.Display.shutdown (ctx);
  exception
    when others =>
      cleanup;
      raise;
  end test_deferred_cleanup_compacts_pinned_survivors;

  procedure test_cleanup_failure_contracts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Display_Factory.Release_Preparation_Outcome;

    type Cleanup_Observation is record
      failure_reported : Boolean := False;
      completed_detached : Boolean := False;
      remaining_owned : Boolean := False;
      exactly_once : Boolean := False;
      next_epoch : Boolean := False;
    end record;

    function exercise_partial_cleanup (purge : Boolean)
      return Cleanup_Observation
    is
      ctx : Guiyom.Display.Resource_Pool.Tester.Context;
      factory : aliased Guiyom.Renderer.Tester.Fault_Factory;
      handles : array (1 .. 2) of Guiyom.Window_Handle :=
        [others => Guiyom.NULL_WINDOW_HANDLE];
      lease : Guiyom.Display.Resource_Lease;
      probe : Guiyom.Display.Resource_Pool.Tester.Deferred_Head_Probe;
      state : Guiyom.Renderer.Tester.Fault_Snapshot;
      result : Cleanup_Observation;
      ready : Boolean := False;
      head_observed : Boolean := False;
      next_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;

      procedure cleanup is
      begin
        if Guiyom.Display.is_valid (lease) then
          Guiyom.Display.release (lease);
        end if;
        if head_observed then
          -- Safe even on the old implementation: only the exact completed
          -- head is forgotten, after recording the violated bookkeeping.
          ctx.forget_completed_deferred_head (probe, factory);
          head_observed := False;
        end if;
        for handle of handles loop
          if handle /= Guiyom.NULL_WINDOW_HANDLE then
            ctx.invalidate_handle (handle);
            ctx.confirm_destruction (handle, 20);
          end if;
        end loop;
        if next_handle /= Guiyom.NULL_WINDOW_HANDLE then
          ctx.invalidate_handle (next_handle);
          ctx.confirm_destruction (next_handle, 20);
        end if;
        ctx.purge_deferred_resources;
      end cleanup;
    begin
      ctx.bind_renderer_factory (Guiyom.Renderer.Tester.factory_access (factory));
      for index in handles'range loop
        Guiyom.Display.Resource_Pool.Tester.prepare_resource
          (ctx, handles(index), width => 16, height => 16);
        ctx.acquire_resource_lease (handles(index), lease);
        Guiyom.Display.resize_renderer_if_needed (lease, 16, 16, ready);
        if not ready then
          raise Program_Error with "cleanup fixture renderer was not ready";
        end if;
        Guiyom.Display.release (lease);
        ctx.invalidate_handle (handles(index));
        ctx.confirm_destruction (handles(index), 2);
        handles(index) := Guiyom.NULL_WINDOW_HANDLE;
      end loop;
      probe := ctx.remember_deferred_head;
      Guiyom.Renderer.Tester.fail_destroy_after (factory, 1);

      begin
        if purge then
          ctx.purge_deferred_resources;
        else
          ctx.cleanup_deferred_resources;
        end if;
      exception
        when Program_Error =>
          result.failure_reported := True;
      end;
      state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
      -- The failed second attempt proves that first-iteration reclamation
      -- completed. No freed designated object is read or used again.
      head_observed := result.failure_reported and then
        state.destroy_attempt_count = 2 and then state.destroy_count = 1 and then
        state.live_renderer_count = 1 and then ctx.destroyed_native_count = 1;
      if not head_observed then
        raise Program_Error with "cleanup fixture missed its controlled failure";
      end if;
      result.completed_detached := ctx.deferred_slot_is_empty (1);
      result.remaining_owned := not ctx.deferred_slot_is_empty (2);
      cleanup;
      ctx.cleanup_deferred_resources;
      ctx.purge_deferred_resources;
      state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
      result.exactly_once := state.destroy_attempt_count = 3 and then
        state.destroy_count = 2 and then state.live_renderer_count = 0 and then
        ctx.destroyed_native_count = 2 and then not ctx.has_deferred_resources and then
        Guiyom.Display.Resource_Pool.Tester.raster_budget_snapshot_for_test
          (ctx).reserved_bytes = 0;

      Guiyom.Display.shutdown (ctx);
      Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (ctx));
      Guiyom.Display.startup (ctx);
      Guiyom.Display.Resource_Pool.Tester.prepare_resource
        (ctx, next_handle, width => 16, height => 16);
      ctx.acquire_resource_lease (next_handle, lease);
      Guiyom.Display.resize_renderer_if_needed (lease, 16, 16, ready);
      Guiyom.Display.release (lease);
      Guiyom.Display.shutdown (ctx);
      next_handle := Guiyom.NULL_WINDOW_HANDLE;
      state := Guiyom.Renderer.Tester.capture_fault_snapshot (factory);
      result.next_epoch := ready and then state.destroy_count = 3 and then
        state.live_renderer_count = 0 and then ctx.destroyed_native_count = 3;
      return result;
    exception
      when others =>
        cleanup;
        raise;
    end exercise_partial_cleanup;

    cleaned : constant Cleanup_Observation := exercise_partial_cleanup (False);
    purged : constant Cleanup_Observation := exercise_partial_cleanup (True);
    ctx : aliased Guiyom.Display.Resource_Pool.Tester.Context;
    diagnostics : Guiyom.Display.Release_Diagnostic_Snapshot;
    outcome : Guiyom.Display_Factory.Release_Preparation_Outcome;
    no_blind_retry : Boolean;
  begin
    ctx.fail_next_shutdown;
    Guiyom.Display_Factory.shutdown_and_capture
      (ctx'unchecked_access, diagnostics, outcome);
    no_blind_retry := ctx.shutdown_attempt_count = 1 and then
      outcome = Guiyom.Display_Factory.Release_Outcome_Unknown and then
      diagnostics.teardown.shutdown_attempt_count = 1 and then
      diagnostics.teardown.shutdown_failure_count = 1 and then
      diagnostics.teardown.teardown_had_failure and then
      not diagnostics.teardown.teardown_completed;

    Clair.Test.Assertions.assert_true
      (reporter,
       cleaned.completed_detached and then purged.completed_detached and then
       no_blind_retry,
       "Cleanup failure progress: cleanup detached=" &
       cleaned.completed_detached'image & ", purge detached=" &
       purged.completed_detached'image & ", no blind shutdown retry=" &
       no_blind_retry'image);
    Clair.Test.Assertions.assert_true
      (reporter, cleaned.failure_reported and then purged.failure_reported,
       "Both cleanup boundaries must preserve the renderer failure.");
    Clair.Test.Assertions.assert_true
      (reporter, cleaned.remaining_owned and then purged.remaining_owned,
       "A failed renderer must retain its exact deferred ownership.");
    Clair.Test.Assertions.assert_true
      (reporter, cleaned.exactly_once and then purged.exactly_once,
       "Known fake-factory retry and empty cleanup must release each owner once.");
    Clair.Test.Assertions.assert_true
      (reporter, cleaned.next_epoch and then purged.next_epoch,
       "Successful known cleanup must permit the next Display lifecycle.");
  end test_cleanup_failure_contracts;

  procedure run_transfer (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Full deferred capacity retains exact scalar Resource owners",
       Guiyom.Display.Resource_Pool.Tester.test_deferred_capacity_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Deferred batch survives pressure notification failure",
       Guiyom.Display.Resource_Pool.Tester.test_deferred_notification_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Terminal command closes exact physical replacement gap",
       Guiyom.Display.Resource_Pool.Tester.test_terminal_replacement_gap'access);
  end run_transfer;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Partial cleanup records progress and never blindly retries",
       test_cleanup_failure_contracts'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Deferred cleanup compacts pinned survivors exactly once",
       test_deferred_cleanup_compacts_pinned_survivors'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display shutdown common phase cannot be bypassed by backend hook",
       test_shutdown_common_phase_is_non_bypassable'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display terminal failure remains sticky until acknowledged",
       test_terminal_failure_is_display_owned'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display native text ingress is synchronous and write-once",
       test_native_text_ingress_binding_is_synchronous'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display native text transactions preserve exact authority",
       test_native_text_transaction_ingress_is_exact'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display resource lease acquires and releases",
       test_resource_lease_acquire_release'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display resource lease rejects stale handle",
       test_resource_lease_rejects_stale_handle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display resource lease rejects duplicate release",
       test_resource_lease_double_release_rejected'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display resource snapshot copies bounded values",
       test_resource_snapshot_copies_values'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface observation sequence follows generated handle lifetime",
       test_surface_observation_sequence_follows_generation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface configuration revision guards renderer and present frames",
       test_surface_configuration_revision_guards_frames'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Renderer raster budget aggregates Window ownership and shrink retirement",
       test_renderer_raster_budget_is_aggregate'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Renderer raster failure paths retain exact reservation ownership",
       test_renderer_raster_failure_ownership_is_exact'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Target transition failures retry only the newest configuration",
       test_target_transition_failures_are_bounded'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid target retry waits for active presentation",
       test_invalid_target_retry_waits_for_present_completion'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Partial renderer rollback retains exact factory ownership",
       test_partial_create_rollback_retains_renderer_ownership'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Blocked target recovery preserves unrelated Surface progress",
       test_blocked_target_recovery_preserves_surface_progress'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface destruction cancels deferred target recovery",
       test_surface_destruction_cancels_target_recovery'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display recovery resets resource-local target state",
       test_resource_recovery_resets_target_state'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display rejects stale visibility control revisions",
       test_visibility_revisions_reject_stale_commands'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display rejects stale destroy control revisions",
       test_destroy_revisions_reject_stale_commands'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Replacement watermark keeps the highest generation",
       test_replacement_watermark_uses_highest_generation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pristine watermark blocks stale snapshot restoration",
       test_pristine_watermark_blocks_stale_snapshot'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native generation Last permanently exhausts its slot",
       test_generation_last_becomes_permanently_exhausted'access);

    run_transfer(reporter);

  end run;

end Tests.Display_Resource_Pool;
