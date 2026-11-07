-- ============================================================================
-- tests-raster_allocation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Synchronous_Task_Control;
with Ada.Exceptions;
with Clair.Test.Assertions;
with Guiyom.Raster_Allocation;
with Guiyom.Raster_Allocation.Tester;

package body Tests.Raster_Allocation is

  use type Guiyom.Raster_Allocation.Admission_Result;
  use type Guiyom.Raster_Allocation.Budget_Epoch;
  use type Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  use type Guiyom.Raster_Allocation_Byte_Count;

  procedure test_unprepared_budget_contract
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type Guiyom.Raster_Allocation.Budget_Snapshot;
    package R renames Guiyom.Raster_Allocation;
    budget : aliased R.Budget_Control;
    token : R.Reservation;
    waiter : aliased R.Waiter;
    type Operation is (Zero_Activate, Deactivate, Reserve, Available,
                       Resize, Release_Token, Wait_Capacity, Dirty_Reserve, Dirty_Available);
    rejected : Boolean;
    result : R.Reservation_Attempt_Result;
    flag : Boolean;
    pragma Unreferenced (result, flag);
  begin
    for op in Operation loop
      rejected := False;
      R.Tester.set_reservation_epoch
        (token, (if op in Dirty_Reserve | Dirty_Available then 1 else 0));
      R.Tester.set_waiter_event (waiter, True);
      begin
        case op is
          when Zero_Activate => R.activate (budget, 0);
          when Deactivate => R.deactivate (budget);
          when Reserve | Dirty_Reserve =>
            result := R.try_reserve (budget'unchecked_access, 1, token, waiter'unchecked_access);
          when Available | Dirty_Available =>
            flag := R.try_reserve_available (budget'unchecked_access, 1, token);
          when Resize => result := R.try_resize (token, 1, waiter'unchecked_access);
          when Release_Token => R.release (token);
          when Wait_Capacity => flag := R.wait_for_capacity (budget'unchecked_access, waiter);
        end case;
      exception
        when error : Program_Error =>
          rejected := True;
          if op in Dirty_Reserve | Dirty_Available then
            Clair.Test.Assertions.assert_true
              (reporter, Ada.Exceptions.Exception_Message (error) =
               "Guiyom.Raster_Allocation: reservation token already owns bytes",
               "Dirty reservation rejection precedes inactive Budget state.");
          end if;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then R.snapshot (budget) = R.Budget_Snapshot'(others => <>)
         and then not R.is_active (token) and then R.reserved_bytes (token) = 0,
         op'Image & " preserves unprepared Budget ownership.");
      Clair.Test.Assertions.assert_true
        (reporter, R.Tester.waiter_event_is_set (waiter),
         op'Image & " rejects before changing waiter event.");
    end loop;
    R.Tester.set_reservation_epoch (token, 0);
    for value in Boolean loop
      R.Tester.set_waiter_event (waiter, value);
      R.cancel_wait (budget'unchecked_access, waiter);
      Clair.Test.Assertions.assert_true
        (reporter, R.Tester.waiter_event_is_set (waiter) = value,
         "Idle cancellation preserves the event.");
      R.abandon_wait (budget'unchecked_access, waiter);
      Clair.Test.Assertions.assert_true
        (reporter, not R.Tester.waiter_event_is_set (waiter),
         "Idle abandonment clears the event.");
    end loop;
    R.Tester.set_waiter_epoch (waiter, 1);
    R.Tester.set_waiter_event (waiter, True);
    for abandon in Boolean loop
      rejected := False;
      begin
        if abandon then R.abandon_wait (budget'unchecked_access, waiter);
        else R.cancel_wait (budget'unchecked_access, waiter); end if;
      exception
        when error : Program_Error =>
          rejected := Ada.Exceptions.Exception_Message (error) =
            "Guiyom.Raster_Allocation: corrupt idle waiter";
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then R.Tester.waiter_event_is_set (waiter),
         "Corrupt idle waiter is rejected without event mutation.");
    end loop;
    R.Tester.set_waiter_epoch (waiter, 0);
    R.abandon_wait (budget'unchecked_access, waiter);
    R.activate (budget, 64);
    Clair.Test.Assertions.assert_true
      (reporter, R.snapshot (budget).active and then R.snapshot (budget).epoch = 1,
       "First valid activation follows rejected defaults with epoch one.");
    R.deactivate (budget);
  end test_unprepared_budget_contract;

  function metrics_are_zero
    (metrics : Guiyom.Raster_Allocation.Metrics) return Boolean is
  begin
    return metrics.pixels = 0 and then
           metrics.row_bytes = 0 and then
           metrics.buffer_bytes = 0 and then
           metrics.total_bytes = 0;
  end metrics_are_zero;

  procedure test_packed_metrics_and_exact_budget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
    exact   : constant Guiyom.Raster_Allocation_Byte_Count := 132_710_400;
  begin
    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 3_840,
       height          => 2_160,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => exact,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Accepted and then
       metrics.pixels = 8_294_400 and then
       metrics.row_bytes = 15_360 and then
       metrics.buffer_bytes = 33_177_600 and then
       metrics.total_bytes = exact,
       "Packed raster admission must publish exact checked metrics.");

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 3_840,
       height          => 2_160,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => exact - 1,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Budget_Exceeded and then
       metrics_are_zero (metrics),
       "Budget rejection must publish no partial raster metrics.");
  end test_packed_metrics_and_exact_budget;

  procedure test_strided_metrics_and_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
  begin
    result := Guiyom.Raster_Allocation.evaluate_strided
      (width           => 100,
       height          => 10,
       bytes_per_pixel => 4,
       row_bytes       => 512,
       buffer_count    => 2,
       budget          => 10_240,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Accepted and then
       metrics.pixels = 1_000 and then
       metrics.row_bytes = 512 and then
       metrics.buffer_bytes = 5_120 and then
       metrics.total_bytes = 10_240,
       "Strided raster admission must account actual row bytes and buffering.");

    result := Guiyom.Raster_Allocation.evaluate_strided
      (width           => 100,
       height          => 10,
       bytes_per_pixel => 4,
       row_bytes       => 399,
       buffer_count    => 2,
       budget          => 10_240,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Invalid_Input and then
       metrics_are_zero (metrics),
       "A stride below the packed minimum must be rejected transactionally.");
  end test_strided_metrics_and_validation;

  procedure test_default_budget_bounds_extreme_targets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
  begin
    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 7_680,
       height          => 4_320,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Accepted and then
       metrics.total_bytes = 530_841_600,
       "The default budget must admit one packed four-frame 8K renderer set.");

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 16_384,
       height          => 16_384,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => Guiyom.DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET,
       result_metrics  => metrics);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Budget_Exceeded and then
       metrics_are_zero (metrics),
       "The byte budget must reject a huge raster independently of extent bounds.");
  end test_default_budget_bounds_extreme_targets;

  procedure test_invalid_and_overflow_inputs_are_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    metrics : Guiyom.Raster_Allocation.Metrics;
    result  : Guiyom.Raster_Allocation.Admission_Result;
  begin
    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 0,
       height          => 1,
       bytes_per_pixel => 4,
       buffer_count    => 1,
       budget          => 1,
       result_metrics  => metrics);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Invalid_Input and then
       metrics_are_zero (metrics),
       "Zero raster extent must be rejected before arithmetic publication.");

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => 1,
       height          => 1,
       bytes_per_pixel => 4,
       buffer_count    => 1,
       budget          => 0,
       result_metrics  => metrics);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Invalid_Input and then
       metrics_are_zero (metrics),
       "Zero raster budget must be rejected before arithmetic publication.");

    result := Guiyom.Raster_Allocation.evaluate_packed
      (width           => Integer'last,
       height          => Integer'last,
       bytes_per_pixel => 4,
       buffer_count    => Guiyom.MAX_FRAMES_IN_FLIGHT,
       budget          => Guiyom.Raster_Allocation_Byte_Count'last,
       result_metrics  => metrics);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Arithmetic_Overflow and then
       metrics_are_zero (metrics),
       "Extreme raster arithmetic must report overflow without partial metrics.");
  end test_invalid_and_overflow_inputs_are_transactional;

  procedure test_budget_reservations_are_aggregate_and_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    first  : Guiyom.Raster_Allocation.Reservation;
    second : Guiyom.Raster_Allocation.Reservation;
    limit  : Guiyom.Raster_Allocation.Reservation;
    first_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    second_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    limit_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    state  : Guiyom.Raster_Allocation.Budget_Snapshot;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    woke   : Boolean;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       60,
       first,
       first_waiter'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired,
       "The first aggregate reservation must fit.");

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       50,
       second,
       second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Waiting and then
       not Guiyom.Raster_Allocation.is_active (second) and then
       state.reserved_bytes = 60 and then
       state.waiter_count = 1 and then
       state.granted_waiter_count = 0 and then
       state.rejection_count = 1,
       "Temporary aggregate exhaustion must queue exactly one waiter without changing its token.");

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       101,
       limit,
       limit_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Limit_Exceeded and then
       not Guiyom.Raster_Allocation.is_active (limit) and then
       state.reserved_bytes = 60 and then
       state.waiter_count = 1 and then
       state.granted_waiter_count = 0 and then
       state.rejection_count = 2,
       "A request larger than total capacity must fail without queueing.");

    Guiyom.Raster_Allocation.release (first);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 50 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 1,
       "Capacity return must provisionally reserve the exact queued request before wakeup.");

    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget'unchecked_access, second_waiter);
    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       50,
       second,
       second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       woke and then
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       Guiyom.Raster_Allocation.is_active (second) and then
       state.reserved_bytes = 50 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "A woken waiter must consume exactly its provisional reservation.");

    result := Guiyom.Raster_Allocation.try_resize
      (second, 70, second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       state.reserved_bytes = 70 and then
       Guiyom.Raster_Allocation.reserved_bytes (second) = 70,
       "Available capacity must admit exact reservation growth.");

    result := Guiyom.Raster_Allocation.try_resize
      (second, 20, second_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       state.reserved_bytes = 20 and then
       Guiyom.Raster_Allocation.reserved_bytes (second) = 20,
       "Exact shrink must return only the retired reservation delta.");

    Guiyom.Raster_Allocation.release (second);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter, state.reserved_bytes = 0,
       "Exact release must return aggregate usage to zero.");
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_reservations_are_aggregate_and_transactional;

  procedure test_budget_available_reservation_is_atomic_and_fair
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget      : aliased Guiyom.Raster_Allocation.Budget_Control;
    first       : Guiyom.Raster_Allocation.Reservation;
    queued      : Guiyom.Raster_Allocation.Reservation;
    provisional : Guiyom.Raster_Allocation.Reservation;
    first_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    queued_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    resize_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state  : Guiyom.Raster_Allocation.Budget_Snapshot;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    acquired : Boolean;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       60,
       first,
       first_waiter'unchecked_access);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired,
       "The baseline reservation must be acquired before provisional admission.");

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       50,
       queued,
       queued_waiter'unchecked_access);
    acquired := Guiyom.Raster_Allocation.try_reserve_available
      (budget'unchecked_access, 1, provisional);
    state := Guiyom.Raster_Allocation.snapshot (budget);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Waiting and then
       not acquired and then
       not Guiyom.Raster_Allocation.is_active (provisional) and then
       state.reserved_bytes = 60 and then
       state.waiter_count = 1,
       "A provisional all-available claim must not bypass an older FIFO waiter.");

    Guiyom.Raster_Allocation.abandon_wait
      (budget'unchecked_access, queued_waiter);
    acquired := Guiyom.Raster_Allocation.try_reserve_available
      (budget'unchecked_access, 41, provisional);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       not acquired and then
       not Guiyom.Raster_Allocation.is_active (provisional) and then
       state.reserved_bytes = 60 and then
       state.waiter_count = 0,
       "A known native minimum beyond available capacity must reject before allocation.");

    acquired := Guiyom.Raster_Allocation.try_reserve_available
      (budget'unchecked_access, 40, provisional);
    state := Guiyom.Raster_Allocation.snapshot (budget);

    Clair.Test.Assertions.assert_true
      (reporter,
       acquired and then
       Guiyom.Raster_Allocation.reserved_bytes (provisional) = 40 and then
       state.reserved_bytes = 100 and then
       state.waiter_count = 0,
       "The provisional claim must atomically consume exactly all currently available capacity.");

    result := Guiyom.Raster_Allocation.try_resize
      (provisional, 25, resize_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       Guiyom.Raster_Allocation.reserved_bytes (provisional) = 25 and then
       state.reserved_bytes = 85,
       "A native-size provisional claim must shrink transactionally to the exact reported size.");

    Guiyom.Raster_Allocation.release (provisional);
    Guiyom.Raster_Allocation.release (first);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 0,
       "Provisional native-size accounting must retire exactly to zero.");

    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_available_reservation_is_atomic_and_fair;

  procedure test_budget_epoch_fences_stale_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    reservation : Guiyom.Raster_Allocation.Reservation;
    waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state : Guiyom.Raster_Allocation.Budget_Snapshot;
    original_epoch : Guiyom.Raster_Allocation.Budget_Epoch;
    stale_rejected : Boolean := False;
    deactivate_rejected : Boolean := False;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    original_epoch := state.epoch;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       25,
       reservation,
       waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "stale-release fixture reservation failed";
    end if;

    begin
      Guiyom.Raster_Allocation.deactivate (budget);
    exception
      when Program_Error =>
        deactivate_rejected := True;
    end;

    Guiyom.Raster_Allocation.Tester.set_reservation_epoch
      (reservation, original_epoch + 1);
    begin
      Guiyom.Raster_Allocation.release (reservation);
    exception
      when Program_Error =>
        stale_rejected := True;
    end;
    state := Guiyom.Raster_Allocation.snapshot (budget);

    Clair.Test.Assertions.assert_true
      (reporter,
       deactivate_rejected and then stale_rejected and then state.active and then
       state.reserved_bytes = 25,
       "Active bytes and stale epochs must prevent false reservation release.");

    Guiyom.Raster_Allocation.Tester.set_reservation_epoch
      (reservation, original_epoch);
    Guiyom.Raster_Allocation.release (reservation);
    Guiyom.Raster_Allocation.deactivate (budget);
    Guiyom.Raster_Allocation.activate (budget, 100);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.epoch > original_epoch and then state.reserved_bytes = 0,
       "Reactivation must advance the fencing epoch without inherited bytes.");
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_epoch_fences_stale_release;

  procedure test_budget_long_cycle_has_no_accounting_drift
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    reservation : Guiyom.Raster_Allocation.Reservation;
    waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state : Guiyom.Raster_Allocation.Budget_Snapshot;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
  begin
    Guiyom.Raster_Allocation.activate (budget, 4_096);

    for cycle in 1 .. 100_000 loop
      result := Guiyom.Raster_Allocation.try_reserve
        (budget'unchecked_access,
         1_024,
         reservation,
         waiter'unchecked_access);
      if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
        raise Program_Error with "long-cycle reservation unexpectedly rejected";
      end if;

      result := Guiyom.Raster_Allocation.try_resize
        (reservation, 2_048, waiter'unchecked_access);
      if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
        raise Program_Error with "long-cycle growth unexpectedly rejected";
      end if;

      result := Guiyom.Raster_Allocation.try_resize
        (reservation, 512, waiter'unchecked_access);
      if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
        raise Program_Error with "long-cycle shrink unexpectedly rejected";
      end if;

      Guiyom.Raster_Allocation.release (reservation);
    end loop;

    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 0 and then state.rejection_count = 0 and then
       state.waiter_count = 0 and then state.granted_waiter_count = 0 and then
       not state.saturated,
       "Long reservation churn must return to exact zero without drift.");
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_long_cycle_has_no_accounting_drift;

  procedure test_budget_waiter_cancellation_is_exact
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    first  : Guiyom.Raster_Allocation.Reservation;
    second : Guiyom.Raster_Allocation.Reservation;
    first_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    second_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state  : Guiyom.Raster_Allocation.Budget_Snapshot;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    woke   : Boolean;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       80,
       first,
       first_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "wait-cancel fixture reservation failed";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       30,
       second,
       second_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
      raise Program_Error with "wait-cancel fixture did not queue";
    end if;

    Guiyom.Raster_Allocation.cancel_wait
      (budget'unchecked_access, second_waiter);
    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget'unchecked_access, second_waiter);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       not woke and then
       state.reserved_bytes = 80 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Cancelling a queued waiter must remove only the request and wake cancellation.");

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       30,
       second,
       second_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
      raise Program_Error with "granted-cancel fixture did not queue";
    end if;

    Guiyom.Raster_Allocation.release (first);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    if state.reserved_bytes /= 30 or else state.granted_waiter_count /= 1 then
      raise Program_Error with "capacity return did not create provisional grant";
    end if;

    Guiyom.Raster_Allocation.cancel_wait
      (budget'unchecked_access, second_waiter);
    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget'unchecked_access, second_waiter);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       not woke and then
       state.reserved_bytes = 0 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0 and then
       not Guiyom.Raster_Allocation.is_active (second),
       "Cancelling an unconsumed grant must return its provisional bytes exactly.");

    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_waiter_cancellation_is_exact;

  procedure test_budget_capacity_return_preserves_fifo_fairness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    owner  : Guiyom.Raster_Allocation.Reservation;
    large  : Guiyom.Raster_Allocation.Reservation;
    small  : Guiyom.Raster_Allocation.Reservation;
    owner_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    large_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    small_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    state  : Guiyom.Raster_Allocation.Budget_Snapshot;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    woke   : Boolean;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access, 90, owner, owner_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "FIFO-fairness owner reservation failed";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access, 30, large, large_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
      raise Program_Error with "FIFO-fairness large waiter did not queue";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access, 5, small, small_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
      raise Program_Error with "FIFO-fairness small waiter did not queue";
    end if;

    result := Guiyom.Raster_Allocation.try_resize
      (owner, 80, owner_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       state.reserved_bytes = 80 and then
       state.waiter_count = 2 and then
       state.granted_waiter_count = 0,
       "Capacity return must not bypass an earlier waiter that does not yet fit.");

    result := Guiyom.Raster_Allocation.try_resize
      (owner, 60, owner_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       state.reserved_bytes = 90 and then
       state.waiter_count = 1 and then
       state.granted_waiter_count = 1,
       "Once capacity fits the queue head, that waiter must receive the first grant.");

    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget'unchecked_access, large_waiter);
    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access, 30, large, large_waiter'unchecked_access);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    if not woke or else
       result /= Guiyom.Raster_Allocation.Reservation_Acquired or else
       state.reserved_bytes /= 95 or else
       state.waiter_count /= 0 or else
       state.granted_waiter_count /= 1
    then
      raise Program_Error with
        "Consuming the FIFO head must provision the next waiter when it fits";
    end if;

    woke := Guiyom.Raster_Allocation.wait_for_capacity
      (budget'unchecked_access, small_waiter);
    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access, 5, small, small_waiter'unchecked_access);
    if not woke or else
       result /= Guiyom.Raster_Allocation.Reservation_Acquired
    then
      raise Program_Error with "FIFO-fairness small grant was not consumable";
    end if;

    Guiyom.Raster_Allocation.release (small);
    Guiyom.Raster_Allocation.release (large);
    Guiyom.Raster_Allocation.release (owner);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 0 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "FIFO capacity grants must retire to exact zero.");
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_capacity_return_preserves_fifo_fairness;

  procedure test_budget_waiter_capacity_is_fixed
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    owner  : Guiyom.Raster_Allocation.Reservation;
    queued : Guiyom.Raster_Allocation.Reservation;
    owner_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    type Waiter_Array is array
      (Positive range 1 .. Guiyom.MAX_RUNTIME_SESSIONS + 1)
      of aliased Guiyom.Raster_Allocation.Waiter;
    waiters : Waiter_Array;
    state   : Guiyom.Raster_Allocation.Budget_Snapshot;
    result  : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    overflow_rejected : Boolean := False;
  begin
    Guiyom.Raster_Allocation.activate (budget, 1);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       1,
       owner,
       owner_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "waiter-capacity owner reservation failed";
    end if;

    for index in 1 .. Guiyom.MAX_RUNTIME_SESSIONS loop
      result := Guiyom.Raster_Allocation.try_reserve
        (budget'unchecked_access,
         1,
         queued,
         waiters(index)'unchecked_access);
      if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
        raise Program_Error with
          "waiter-capacity admission failed below the fixed bound";
      end if;
    end loop;

    begin
      result := Guiyom.Raster_Allocation.try_reserve
        (budget'unchecked_access,
         1,
         queued,
         waiters(Guiyom.MAX_RUNTIME_SESSIONS + 1)'unchecked_access);
    exception
      when Program_Error =>
        overflow_rejected := True;
    end;

    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       overflow_rejected and then
       state.waiter_count = Guiyom.MAX_RUNTIME_SESSIONS and then
       state.granted_waiter_count = 0 and then
       state.reserved_bytes = 1,
       "Raster waiter admission must stop at the fixed Runtime Session bound.");

    for index in 1 .. Guiyom.MAX_RUNTIME_SESSIONS loop
      Guiyom.Raster_Allocation.abandon_wait
        (budget'unchecked_access, waiters(index));
    end loop;

    Guiyom.Raster_Allocation.release (owner);
    state := Guiyom.Raster_Allocation.snapshot (budget);
    Clair.Test.Assertions.assert_true
      (reporter,
       state.reserved_bytes = 0 and then
       state.waiter_count = 0 and then
       state.granted_waiter_count = 0,
       "Fixed waiter-capacity cleanup must retire all queued ownership.");
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_waiter_capacity_is_fixed;

  procedure test_budget_blocked_waiter_wakes_on_capacity_return
    (reporter : in out Clair.Test.Reporter.Context)
  is
    budget : aliased Guiyom.Raster_Allocation.Budget_Control;
    first  : Guiyom.Raster_Allocation.Reservation;
    second : Guiyom.Raster_Allocation.Reservation;
    first_waiter  : aliased Guiyom.Raster_Allocation.Waiter;
    second_waiter : aliased Guiyom.Raster_Allocation.Waiter;
    ready : Ada.Synchronous_Task_Control.Suspension_Object;
    result : Guiyom.Raster_Allocation.Reservation_Attempt_Result;
    woke   : Boolean := False;

    task capacity_waiter is
      entry start;
      entry collect (did_wake : out Boolean);
    end capacity_waiter;

    task body capacity_waiter is
      outcome : Boolean := False;
    begin
      accept start;
      Ada.Synchronous_Task_Control.set_true (ready);
      outcome := Guiyom.Raster_Allocation.wait_for_capacity
        (budget'unchecked_access, second_waiter);

      accept collect (did_wake : out Boolean) do
        did_wake := outcome;
      end collect;
    end capacity_waiter;
  begin
    Guiyom.Raster_Allocation.activate (budget, 100);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       80,
       first,
       first_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Acquired then
      raise Program_Error with "blocked-wait fixture owner reservation failed";
    end if;

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       30,
       second,
       second_waiter'unchecked_access);
    if result /= Guiyom.Raster_Allocation.Reservation_Waiting then
      raise Program_Error with "blocked-wait fixture did not queue";
    end if;

    capacity_waiter.start;
    Ada.Synchronous_Task_Control.suspend_until_true (ready);

    Guiyom.Raster_Allocation.release (first);
    capacity_waiter.collect (woke);

    result := Guiyom.Raster_Allocation.try_reserve
      (budget'unchecked_access,
       30,
       second,
       second_waiter'unchecked_access);

    Clair.Test.Assertions.assert_true
      (reporter,
       woke and then
       result = Guiyom.Raster_Allocation.Reservation_Acquired and then
       Guiyom.Raster_Allocation.reserved_bytes (second) = 30,
       "A task blocked on capacity must wake exactly when returned bytes are provisionally granted.");

    Guiyom.Raster_Allocation.release (second);
    Guiyom.Raster_Allocation.deactivate (budget);
  end test_budget_blocked_waiter_wakes_on_capacity_return;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Unprepared Budget preserves rejection and idle-event semantics",
       test_unprepared_budget_contract'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget aggregates exact transactional reservations",
       test_budget_reservations_are_aggregate_and_transactional'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget atomically reserves unknown native allocation capacity",
       test_budget_available_reservation_is_atomic_and_fair'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget fences stale releases and active deactivation",
       test_budget_epoch_fences_stale_release'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget survives 100000 reservation cycles without drift",
       test_budget_long_cycle_has_no_accounting_drift'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget cancellation returns queued and provisional capacity exactly",
       test_budget_waiter_cancellation_is_exact'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget preserves FIFO fairness for capacity waiters",
       test_budget_capacity_return_preserves_fifo_fairness'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget wakes a blocked capacity waiter without polling",
       test_budget_blocked_waiter_wakes_on_capacity_return'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster budget bounds waiter admission by Runtime Session capacity",
       test_budget_waiter_capacity_is_fixed'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster allocation computes packed bytes at the exact budget",
       test_packed_metrics_and_exact_budget'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster allocation accounts explicit stride",
       test_strided_metrics_and_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Default raster budget bounds extreme targets",
       test_default_budget_bounds_extreme_targets'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Raster allocation rejects invalid and overflowing inputs transactionally",
       test_invalid_and_overflow_inputs_are_transactional'access);
  end run;

end Tests.Raster_Allocation;
