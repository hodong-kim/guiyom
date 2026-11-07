-- ============================================================================
-- tests-display_present_slot.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Channels;
with Guiyom.Display_Commands;
with Clair.Test.Assertions;
with Clair.Status;
with Guiyom.Display;
with Interfaces;
with Guiyom.Display.Channel_Binding;
with Guiyom.Display_Commands.Channel;
with Guiyom.Display_Commands.Channel.Transfer_Tester;
with Guiyom.Display.Present_Slot.Tester;
with Guiyom.Display.Resource_Pool.Tester;
with Guiyom.Events;

package body Tests.Display_Present_Slot is

  use type Interfaces.Unsigned_64;
  use type Guiyom.Display.Terminal_Failure_Snapshot;
  use type Clair.Status.Code;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Window_Handle;
  use type Guiyom.Window_Surface_Observation_Sequence;

  TEST_EVENT_QUEUE_CAPACITY : constant := 16;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  procedure test_present_commit_signals_processing_opportunity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    q_event          : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => q_event'unchecked_access, ordinary_presentation => null);
    ctx       : Guiyom.Display.Present_Slot.Tester.Context;
    handle    : Guiyom.Window_Handle;
    notified  : Boolean;
    status    : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize
      (q_event, capacity => TEST_EVENT_QUEUE_CAPACITY);
    require_ok (status, "present wakeup event queue initialize failed");

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);

    Guiyom.Display.Channel_Binding.bind
      (ctx, channels'unchecked_access);

    Guiyom.Display.Present_Slot.Tester.prepare_presentable_resource
      (self   => ctx,
       handle => handle);

    ctx.commit_present_buffer (handle => handle, buffer_index => 0);

    Guiyom.Display_Commands.Channel.Transfer_Tester.try_read_notification
      (control_consumer, notified);
    Clair.Test.Assertions.assert_true
      (reporter, notified,
       "A committed present must signal the shared Display processing " &
       "opportunity on every supported wakeup target.");

    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    status := Guiyom.Events.Queue.finalize (q_event);
    require_ok (status, "present wakeup event queue finalize failed");
  exception
    when others =>
      Guiyom.Display_Commands.Channel.finalize
        (control_shared'unchecked_access,
         control_producer,
         control_consumer);
      status := Guiyom.Events.Queue.finalize (q_event);
      require_ok (status, "present wakeup cleanup failed");
      raise;
  end test_present_commit_signals_processing_opportunity;

  procedure test_stale_configuration_frame_is_not_presented
    (reporter : in out Clair.Test.Reporter.Context)
  is
    q_event          : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => q_event'unchecked_access, ordinary_presentation => null);
    ctx      : Guiyom.Display.Present_Slot.Tester.Context;
    handle   : Guiyom.Window_Handle;
    advanced : Boolean := False;
    status   : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize
      (q_event, capacity => TEST_EVENT_QUEUE_CAPACITY);
    require_ok (status, "stale present event queue initialize failed");

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);

    Guiyom.Display.Channel_Binding.bind
      (ctx, channels'unchecked_access);

    Guiyom.Display.Present_Slot.Tester.prepare_presentable_resource
      (self   => ctx,
       handle => handle);

    ctx.commit_present_buffer (handle => handle, buffer_index => 0);

    -- The native extent is intentionally unchanged while a newer complete
    -- Surface configuration supersedes the frame already queued for present.
    ctx.publish_surface_configuration
      (handle,
       (revision               => 2,
        scales                 => (others => Guiyom.UNIT_SCALE),
        logical_client_size    =>
          (present => True, value => (width => 1, height => 1)),
        physical_render_size   =>
          (present => True, value => (width => 1, height => 1)),
        presentation_available => True),
       advanced);
    Clair.Test.Assertions.assert_true
      (reporter,
       advanced,
       "Newer configuration fixture must advance the Surface revision.");
    Guiyom.Display.Present_Slot.Tester
      .process_pending_presents_for_test (ctx);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Present_Slot.Tester.native_present_count (ctx),
       0,
       "An equal-physical-size frame from an older Surface configuration " &
       "must not reach native presentation.");

    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    status := Guiyom.Events.Queue.finalize (q_event);
    require_ok (status, "stale present event queue finalize failed");
  exception
    when others =>
      Guiyom.Display_Commands.Channel.finalize
        (control_shared'unchecked_access,
         control_producer,
         control_consumer);
      status := Guiyom.Events.Queue.finalize (q_event);
      require_ok (status, "stale present cleanup failed");
      raise;
  end test_stale_configuration_frame_is_not_presented;

  procedure test_stale_target_generation_frame_is_not_presented
    (reporter : in out Clair.Test.Reporter.Context)
  is
    q_event          : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => q_event'unchecked_access, ordinary_presentation => null);
    ctx      : Guiyom.Display.Present_Slot.Tester.Context;
    handle   : Guiyom.Window_Handle;
    status   : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize
      (q_event, capacity => TEST_EVENT_QUEUE_CAPACITY);
    require_ok (status, "stale target event queue initialize failed");

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);

    Guiyom.Display.Channel_Binding.bind
      (ctx, channels'unchecked_access);

    Guiyom.Display.Present_Slot.Tester.prepare_presentable_resource
      (self   => ctx,
       handle => handle);

    ctx.commit_present_buffer (handle => handle, buffer_index => 0);

    -- Keep both Surface configuration and physical extent unchanged.  This
    -- models concrete target replacement that cannot be detected by dimensions.
    Guiyom.Display.Resource_Pool.Tester
      .publish_render_target_generation_for_test (ctx, handle, 2);
    Guiyom.Display.Present_Slot.Tester
      .process_pending_presents_for_test (ctx);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Display.Present_Slot.Tester.native_present_count (ctx),
       0,
       "A frame from an older render-target generation must not reach " &
       "native presentation when dimensions are unchanged.");

    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    status := Guiyom.Events.Queue.finalize (q_event);
    require_ok (status, "stale target event queue finalize failed");
  exception
    when others =>
      Guiyom.Display_Commands.Channel.finalize
        (control_shared'unchecked_access,
         control_producer,
         control_consumer);
      status := Guiyom.Events.Queue.finalize (q_event);
      require_ok (status, "stale target cleanup failed");
      raise;
  end test_stale_target_generation_frame_is_not_presented;

  procedure test_process_pending_presents_holds_resource_reference
    (reporter : in out Clair.Test.Reporter.Context)
  is
    q_event          : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => q_event'unchecked_access, ordinary_presentation => null);
    ctx    : Guiyom.Display.Present_Slot.Tester.Context;
    handle : Guiyom.Window_Handle;
    status : Clair.Status.Code;
  begin
    status := Guiyom.Events.Queue.initialize
      (q_event, capacity => TEST_EVENT_QUEUE_CAPACITY);
    require_ok (status, "present slot event queue initialize failed");

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);

    Guiyom.Display.Channel_Binding.bind
      (ctx, channels'unchecked_access);

    Guiyom.Display.Present_Slot.Tester.prepare_presentable_resource
      (self   => ctx,
       handle => handle);

    ctx.commit_present_buffer (handle => handle, buffer_index => 0);

    begin
      Guiyom.Display.Present_Slot.Tester
        .process_pending_presents_for_test (ctx);
    exception
      when others =>
        Guiyom.Display_Commands.Channel.finalize
          (control_shared'unchecked_access,
           control_producer,
           control_consumer);
        status := Guiyom.Events.Queue.finalize (q_event);
        require_ok (status, "present slot event queue finalize failed");
        raise;
    end;

    Clair.Test.Assertions.assert_equal_boolean
      (reporter,
       Guiyom.Display.Present_Slot.Tester
         .present_observed_active_resource_reference (ctx),
       True,
       "Pending present processing must hold an execution-path " &
       "resource reference while invoking present.");

    Guiyom.Display_Commands.Channel.finalize
      (control_shared'unchecked_access,
       control_producer,
       control_consumer);
    status := Guiyom.Events.Queue.finalize (q_event);
    require_ok (status, "present slot event queue finalize failed");
  end test_process_pending_presents_holds_resource_reference;

  procedure test_present_completion_releases_renderer_retry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    q_event          : aliased Guiyom.Events.Queue.Context;
    control_shared   : aliased Guiyom.Display_Commands.Channel.Relay;
    control_producer : aliased Guiyom.Display_Commands.Channel.Producer;
    control_consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels         : aliased Guiyom.Display_Channels.Bundle :=
      (control_consumer => control_consumer'unchecked_access,
       event_queue      => q_event'unchecked_access, ordinary_presentation => null);
    ctx    : Guiyom.Display.Present_Slot.Tester.Context;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    event  : Guiyom.Events.Event;
    success : Boolean := False;
    status  : Clair.Status.Code;

    procedure cleanup is
    begin
      if handle /= Guiyom.NULL_WINDOW_HANDLE then
        ctx.invalidate_handle (handle);
        ctx.confirm_destruction (handle, 10);
        ctx.cleanup_deferred_resources;
        handle := Guiyom.NULL_WINDOW_HANDLE;
      end if;

      Guiyom.Display_Commands.Channel.finalize
        (control_shared'unchecked_access,
         control_producer,
         control_consumer);
      status := Guiyom.Events.Queue.finalize (q_event);
      require_ok (status, "renderer retry present cleanup failed");
    end cleanup;
  begin
    status := Guiyom.Events.Queue.initialize
      (q_event, capacity => TEST_EVENT_QUEUE_CAPACITY);
    require_ok (status, "renderer retry present queue initialize failed");

    Guiyom.Display_Commands.Channel.initialize
      (control_shared'unchecked_access, control_producer, control_consumer);

    Guiyom.Display.Channel_Binding.bind
      (ctx, channels'unchecked_access);

    Guiyom.Display.Present_Slot.Tester.prepare_presentable_resource
      (self   => ctx,
       handle => handle);
    Guiyom.Display.Present_Slot.Tester.arm_renderer_retry_during_present (ctx);
    ctx.commit_present_buffer (handle => handle, buffer_index => 0);
    Guiyom.Display.Present_Slot.Tester
      .process_pending_presents_for_test (ctx);
    ctx.flush_pending_events;

    status := Guiyom.Events.Queue.dequeue (q_event, event, success);
    require_ok (status, "renderer retry redraw dequeue failed");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Present_Slot.Tester
         .present_observed_deferred_renderer_retry (ctx),
       "Active native present must defer invalid-target retry authority.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Display.Present_Slot.Tester.native_present_count (ctx) = 1 and
       then
       success and then event.kind = Guiyom.Events.Window_Redraw_Needed and then
       event.window_id = handle,
       "Last present completion must publish one exact Window redraw retry.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_present_completion_releases_renderer_retry;

  procedure test_resize_backpressure (reporter : in out Clair.Test.Reporter.Context)
  is
    queue : aliased Guiyom.Events.Queue.Context;
    relay : aliased Guiyom.Display_Commands.Channel.Relay;
    producer : aliased Guiyom.Display_Commands.Channel.Producer;
    consumer : aliased Guiyom.Display_Commands.Channel.Consumer;
    channels : aliased Guiyom.Display_Channels.Bundle :=
      (consumer'unchecked_access, queue'unchecked_access, ordinary_presentation => null);
    display : Guiyom.Display.Resource_Pool.Tester.Context;
    handles : array (1 .. 128) of Guiyom.Window_Handle := [others => 0];
    seen : array (handles'range) of Boolean := [others => False];
    event : Guiyom.Events.Event;
    accepted : Boolean;
    status : Clair.Status.Code;
    count : Natural := 0;

    procedure stage (handle : Guiyom.Window_Handle) is
    begin
      display.defer_window_event
        (handle, (kind => Guiyom.Events.Window_Resize, window_id => handle,
                  resize => (observation => (sequence => 2, others => <>)),
                  others => <>));
    end stage;

    procedure cleanup is
    begin
      display.shutdown;
      Guiyom.Display_Commands.Channel.finalize
        (relay'unchecked_access, producer, consumer);
      status := Guiyom.Events.Queue.finalize (queue);
      require_ok (status, "resize backpressure queue cleanup");
    end cleanup;
  begin
    status := Guiyom.Events.Queue.initialize (queue, capacity => 16);
    require_ok (status, "resize backpressure queue initialization");
    Guiyom.Display_Commands.Channel.initialize
      (relay'unchecked_access, producer, consumer);
    Guiyom.Display.Channel_Binding.bind (display, channels'unchecked_access);
    for i in handles'range loop
      Guiyom.Display.Resource_Pool.Tester.prepare_resource
        (display, handles(i), width => 1, height => 1);
      display.defer_window_event
        (handles(i), (kind => Guiyom.Events.Window_Resize,
                      window_id => handles(i),
                      resize => (observation => (sequence => 1, others => <>)),
                      others => <>));
      stage (handles(i));
    end loop;
    for i in 1 .. 16 loop
      status := Guiyom.Events.Queue.enqueue
        (queue, (kind => Guiyom.Events.None, others => <>), accepted);
      require_ok (status, "resize backpressure queue saturation");
    end loop;
    display.flush_pending_events;
    for i in 1 .. 16 loop
      status := Guiyom.Events.Queue.dequeue (queue, event, accepted);
      require_ok (status, "resize backpressure filler dequeue");
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then event.kind = Guiyom.Events.None,
         "A full Session queue must retain native resize ownership in Display.");
    end loop;
    for turn in 1 .. 32 loop
      -- A continuously changing low-index Window must not starve later slots.
      stage (handles(1));
      display.flush_pending_events;
      loop
        status := Guiyom.Events.Queue.dequeue (queue, event, accepted);
        require_ok (status, "resize observation dequeue");
        exit when not accepted;
        Clair.Test.Assertions.assert_true
          (reporter, event.kind = Guiyom.Events.Window_Resize and then
           event.resize.observation.sequence = 2,
           "Resize coalescing must preserve the latest exact Window observation.");
        for i in handles'range loop
          if handles(i) = event.window_id and then not seen(i) then
            seen(i) := True;
            count := count + 1;
          end if;
        end loop;
      end loop;
      exit when count = handles'length;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, count = handles'length,
       "Bounded resize delivery must make progress for all 128 Window owners.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_resize_backpressure;

  procedure test_terminal_failure_generation_sticky
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first : Guiyom.Display.Present_Slot.Tester.Context;
    peer : Guiyom.Display.Present_Slot.Tester.Context;
    initial : Guiyom.Display.Terminal_Failure_Snapshot;
    pending : Guiyom.Display.Terminal_Failure_Snapshot;
    after_ack : Guiyom.Display.Terminal_Failure_Snapshot;
    peer_state : Guiyom.Display.Terminal_Failure_Snapshot;
    new_failure : Boolean;
  begin
    initial := first.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter, not initial.valid and then not initial.pending,
       "Fresh Display has no fabricated terminal failure.");

    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (first));
    Guiyom.Display.prepare_control_storage (Guiyom.Display.Context (peer));

    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context(first), 41, new_failure);
    pending := first.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter, new_failure and then pending.valid and then
       pending.pending and then pending.code = 41 and then
       pending.generation /= initial.generation,
       "Owner records durable terminal generation independently of signals.");

    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context(first), 42, new_failure);
    Clair.Test.Assertions.assert_true
      (reporter, not new_failure and then
       first.get_terminal_failure = pending,
       "Duplicate fatal cannot replace an unacknowledged generation.");

    first.acknowledge_terminal_failure (initial.generation);
    Clair.Test.Assertions.assert_true
      (reporter, first.get_terminal_failure = pending,
       "Stale acknowledgement cannot consume an outstanding generation.");

    peer_state := peer.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter, not peer_state.valid and then not peer_state.pending,
       "Independent Display retains separate terminal authority.");

    first.acknowledge_terminal_failure (pending.generation);
    after_ack := first.get_terminal_failure;
    Clair.Test.Assertions.assert_true
      (reporter, after_ack.valid and then not after_ack.pending and then
       after_ack.generation = pending.generation,
       "Exact acknowledgement consumes pending, not the historical record.");

    Guiyom.Display.record_terminal_failure
      (Guiyom.Display.Context(first), 43, new_failure);
    Clair.Test.Assertions.assert_true
      (reporter, new_failure and then
       first.get_terminal_failure.pending and then
       first.get_terminal_failure.generation /= pending.generation and then
       not peer.get_terminal_failure.valid,
       "A later fatal has a fresh owner-local generation.");
  end test_terminal_failure_generation_sticky;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Display terminal generation is sticky and owner isolated",
       test_terminal_failure_generation_sticky'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window resize backpressure, coalescing and fairness",
       test_resize_backpressure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display present commit signals processing opportunity",
       test_present_commit_signals_processing_opportunity'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display present slot holds resource reference during present",
       test_process_pending_presents_holds_resource_reference'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Present completion releases deferred renderer retry",
       test_present_completion_releases_renderer_retry'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display present slot rejects stale Surface configuration",
       test_stale_configuration_frame_is_not_presented'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Display present slot rejects stale render-target generation",
       test_stale_target_generation_frame_is_not_presented'access);
  end run;

end Tests.Display_Present_Slot;
