-- ============================================================================
-- guiyom-raster_allocation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Raster_Allocation is

  use type Budget_State_Access;

  use type Interfaces.Unsigned_64;

  protected body Budget_State is

    procedure note_rejection is
    begin
      if value.rejection_count = Interfaces.Unsigned_64'last then
        value.saturated := True;
      else
        value.rejection_count := value.rejection_count + 1;
      end if;
    end note_rejection;

    procedure clear_waiter (waiter : not null Waiter_Access) is
    begin
      waiter.owner            := null;
      waiter.epoch            := NULL_BUDGET_EPOCH;
      waiter.requested_amount := 0;
      waiter.previous         := null;
      waiter.next             := null;
      waiter.state            := Waiter_Idle;
    end clear_waiter;

    procedure enqueue_waiter
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       amount : Guiyom.Raster_Allocation_Byte_Count) is
    begin
      if waiter.state /= Waiter_Idle or else
         waiter.owner /= null or else
         waiter.epoch /= NULL_BUDGET_EPOCH or else
         waiter.requested_amount /= 0 or else
         waiter.previous /= null or else
         waiter.next /= null or else
         amount = 0
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: waiter is not idle";
      elsif value.waiter_count >= Guiyom.MAX_RUNTIME_SESSIONS or else
            value.granted_waiter_count >= Guiyom.MAX_RUNTIME_SESSIONS or else
            value.waiter_count + value.granted_waiter_count >=
              Guiyom.MAX_RUNTIME_SESSIONS
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: waiter capacity exhausted";
      end if;

      waiter.owner            := owner;
      waiter.epoch            := value.epoch;
      waiter.requested_amount := amount;
      waiter.previous         := wait_tail;
      waiter.next             := null;
      waiter.state            := Waiter_Queued;

      if wait_tail = null then
        wait_head := waiter;
      else
        wait_tail.next := waiter;
      end if;
      wait_tail := waiter;
      value.waiter_count := value.waiter_count + 1;
    end enqueue_waiter;

    procedure detach_waiter (waiter : not null Waiter_Access) is
    begin
      if waiter.state /= Waiter_Queued or else value.waiter_count = 0 then
        raise Program_Error with
          "Guiyom.Raster_Allocation: detach requires queued waiter";
      end if;

      if waiter.previous = null then
        if wait_head /= waiter then
          raise Program_Error with
            "Guiyom.Raster_Allocation: corrupt waiter head";
        end if;
        wait_head := waiter.next;
      else
        waiter.previous.next := waiter.next;
      end if;

      if waiter.next = null then
        if wait_tail /= waiter then
          raise Program_Error with
            "Guiyom.Raster_Allocation: corrupt waiter tail";
        end if;
        wait_tail := waiter.previous;
      else
        waiter.next.previous := waiter.previous;
      end if;

      waiter.previous := null;
      waiter.next     := null;
      value.waiter_count := value.waiter_count - 1;
    end detach_waiter;

    procedure grant_one (wake : out Waiter_Access)
    is
      available : Guiyom.Raster_Allocation_Byte_Count;
      candidate : Waiter_Access;
    begin
      wake := null;
      if not value.active or else wait_head = null then
        return;
      end if;

      available := value.capacity_bytes - value.reserved_bytes;
      candidate := wait_head;
      if candidate.epoch /= value.epoch or else
         candidate.owner = null or else
         candidate.requested_amount = 0
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: corrupt queued waiter";
      elsif candidate.requested_amount > available then
        return;
      elsif value.granted_waiter_count >= Guiyom.MAX_RUNTIME_SESSIONS then
        raise Program_Error with
          "Guiyom.Raster_Allocation: granted waiter capacity exhausted";
      end if;

      detach_waiter (candidate);
      value.reserved_bytes :=
        value.reserved_bytes + candidate.requested_amount;
      value.granted_waiter_count := value.granted_waiter_count + 1;
      candidate.state := Waiter_Granted;
      wake := candidate;
    end grant_one;

    procedure activate
      (capacity_bytes : Guiyom.Raster_Allocation_Byte_Count) is
    begin
      if value.active or else capacity_bytes = 0 or else
         wait_head /= null or else wait_tail /= null or else
         value.waiter_count /= 0 or else value.granted_waiter_count /= 0
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid budget activation";
      elsif value.epoch = Budget_Epoch'last then
        raise Program_Error with
          "Guiyom.Raster_Allocation: budget epoch exhausted";
      end if;

      value :=
        (active                => True,
         epoch                 => value.epoch + 1,
         capacity_bytes        => capacity_bytes,
         reserved_bytes        => 0,
         rejection_count       => 0,
         waiter_count          => 0,
         granted_waiter_count  => 0,
         saturated             => False);
    end activate;

    procedure deactivate is
    begin
      if not value.active then
        raise Program_Error with
          "Guiyom.Raster_Allocation: inactive budget deactivation";
      elsif value.reserved_bytes /= 0 or else
            value.waiter_count /= 0 or else
            value.granted_waiter_count /= 0 or else
            wait_head /= null or else wait_tail /= null
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: budget deactivation retains ownership";
      end if;

      value.active         := False;
      value.capacity_bytes := 0;
      value.reserved_bytes := 0;
    end deactivate;

    procedure reserve_or_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       amount : Guiyom.Raster_Allocation_Byte_Count;
       epoch  : out Budget_Epoch;
       result : out Reservation_Attempt_Result;
       wake   : out Waiter_Access)
    is
      available : Guiyom.Raster_Allocation_Byte_Count;
    begin
      epoch  := NULL_BUDGET_EPOCH;
      result := Reservation_Waiting;
      wake   := null;

      if not value.active or else amount = 0 then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid budget reservation";
      end if;
      epoch := value.epoch;

      if amount > value.capacity_bytes then
        note_rejection;
        result := Reservation_Limit_Exceeded;
        return;
      end if;

      if waiter.state = Waiter_Granted then
        if waiter.owner /= owner or else
           waiter.epoch /= value.epoch or else
           waiter.requested_amount /= amount or else
           value.granted_waiter_count = 0
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: invalid granted reservation";
        end if;

        value.granted_waiter_count := value.granted_waiter_count - 1;
        clear_waiter (waiter);
        result := Reservation_Acquired;
        grant_one (wake);
        return;
      elsif waiter.state /= Waiter_Idle then
        raise Program_Error with
          "Guiyom.Raster_Allocation: reservation waiter already pending";
      end if;

      available := value.capacity_bytes - value.reserved_bytes;
      if value.waiter_count = 0 and then amount <= available then
        value.reserved_bytes := value.reserved_bytes + amount;
        result := Reservation_Acquired;
        return;
      end if;

      note_rejection;
      enqueue_waiter (owner, waiter, amount);
      grant_one (wake);
      result := Reservation_Waiting;
    end reserve_or_wait;

    procedure reserve_available
      (minimum_amount : Guiyom.Raster_Allocation_Byte_Count;
       epoch          : out Budget_Epoch;
       amount         : out Guiyom.Raster_Allocation_Byte_Count;
       acquired       : out Boolean)
    is
      available : Guiyom.Raster_Allocation_Byte_Count;
    begin
      epoch    := NULL_BUDGET_EPOCH;
      amount   := 0;
      acquired := False;

      if not value.active or else minimum_amount = 0 then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid provisional reservation";
      end if;

      available := value.capacity_bytes - value.reserved_bytes;
      if value.waiter_count /= 0 or else wait_head /= null or else
         minimum_amount > available
      then
        note_rejection;
        return;
      end if;

      value.reserved_bytes := value.capacity_bytes;
      epoch    := value.epoch;
      amount   := available;
      acquired := True;
    end reserve_available;

    procedure resize_or_wait
      (owner      : not null Budget_Access;
       waiter     : not null Waiter_Access;
       epoch      : Budget_Epoch;
       old_amount : Guiyom.Raster_Allocation_Byte_Count;
       new_amount : Guiyom.Raster_Allocation_Byte_Count;
       result     : out Reservation_Attempt_Result;
       wake       : out Waiter_Access)
    is
      difference : Guiyom.Raster_Allocation_Byte_Count;
      available  : Guiyom.Raster_Allocation_Byte_Count;
    begin
      result := Reservation_Waiting;
      wake   := null;

      if not value.active or else
         epoch = NULL_BUDGET_EPOCH or else
         epoch /= value.epoch or else
         old_amount = 0 or else
         new_amount = 0 or else
         old_amount > value.reserved_bytes
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid reservation resize";
      end if;

      if new_amount = old_amount then
        if waiter.state /= Waiter_Idle then
          raise Program_Error with
            "Guiyom.Raster_Allocation: unchanged resize has pending waiter";
        end if;
        result := Reservation_Acquired;
        return;
      elsif new_amount < old_amount then
        if waiter.state /= Waiter_Idle then
          raise Program_Error with
            "Guiyom.Raster_Allocation: shrink has pending waiter";
        end if;
        difference := old_amount - new_amount;
        value.reserved_bytes := value.reserved_bytes - difference;
        result := Reservation_Acquired;
        grant_one (wake);
        return;
      elsif new_amount > value.capacity_bytes then
        note_rejection;
        result := Reservation_Limit_Exceeded;
        return;
      end if;

      difference := new_amount - old_amount;

      if waiter.state = Waiter_Granted then
        if waiter.owner /= owner or else
           waiter.epoch /= value.epoch or else
           waiter.requested_amount /= difference or else
           value.granted_waiter_count = 0
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: invalid granted resize";
        end if;

        value.granted_waiter_count := value.granted_waiter_count - 1;
        clear_waiter (waiter);
        result := Reservation_Acquired;
        grant_one (wake);
        return;
      elsif waiter.state /= Waiter_Idle then
        raise Program_Error with
          "Guiyom.Raster_Allocation: resize waiter already pending";
      end if;

      available := value.capacity_bytes - value.reserved_bytes;
      if value.waiter_count = 0 and then difference <= available then
        value.reserved_bytes := value.reserved_bytes + difference;
        result := Reservation_Acquired;
        return;
      end if;

      note_rejection;
      enqueue_waiter (owner, waiter, difference);
      grant_one (wake);
      result := Reservation_Waiting;
    end resize_or_wait;

    procedure release
      (epoch  : Budget_Epoch;
       amount : Guiyom.Raster_Allocation_Byte_Count;
       wake   : out Waiter_Access) is
    begin
      wake := null;
      if not value.active or else
         epoch = NULL_BUDGET_EPOCH or else
         epoch /= value.epoch or else
         amount = 0 or else
         amount > value.reserved_bytes
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid reservation release";
      end if;

      value.reserved_bytes := value.reserved_bytes - amount;
      grant_one (wake);
    end release;

    procedure validate_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access) is
    begin
      if not value.active or else
         waiter.owner /= owner or else
         waiter.epoch /= value.epoch or else
         waiter.requested_amount = 0 or else
         (waiter.state /= Waiter_Queued and then
          waiter.state /= Waiter_Granted and then
          waiter.state /= Waiter_Cancelled)
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: waiter has no pending capacity request";
      end if;
    end validate_wait;

    procedure cancel_wait
      (owner     : not null Budget_Access;
       waiter    : not null Waiter_Access;
       cancelled : out Boolean;
       wake      : out Waiter_Access) is
    begin
      cancelled := False;
      wake      := null;

      if waiter.state = Waiter_Idle then
        if waiter.owner /= null or else
           waiter.epoch /= NULL_BUDGET_EPOCH or else
           waiter.requested_amount /= 0 or else
           waiter.previous /= null or else waiter.next /= null
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: corrupt idle waiter";
        end if;
        return;
      end if;

      if not value.active or else
         waiter.owner /= owner or else
         waiter.epoch /= value.epoch or else
         waiter.requested_amount = 0
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid waiter cancellation";
      end if;

      if waiter.state = Waiter_Queued then
        detach_waiter (waiter);
      elsif waiter.state = Waiter_Granted then
        if value.granted_waiter_count = 0 or else
           waiter.requested_amount > value.reserved_bytes
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: invalid granted waiter cancellation";
        end if;
        value.reserved_bytes :=
          value.reserved_bytes - waiter.requested_amount;
        value.granted_waiter_count := value.granted_waiter_count - 1;
      elsif waiter.state = Waiter_Cancelled then
        -- A second teardown owner may observe cancellation before the worker
        -- consumes it. The first cancellation owns the wakeup and accounting.
        return;
      else
        raise Program_Error with
          "Guiyom.Raster_Allocation: unknown waiter state";
      end if;

      waiter.previous := null;
      waiter.next     := null;
      waiter.state    := Waiter_Cancelled;
      cancelled       := True;
      grant_one (wake);
    end cancel_wait;

    procedure complete_wait
      (owner     : not null Budget_Access;
       waiter    : not null Waiter_Access;
       cancelled : out Boolean) is
    begin
      validate_wait (owner, waiter);
      cancelled := waiter.state = Waiter_Cancelled;

      if cancelled then
        clear_waiter (waiter);
      elsif waiter.state /= Waiter_Granted then
        raise Program_Error with
          "Guiyom.Raster_Allocation: waiter woke without grant or cancellation";
      end if;
    end complete_wait;

    procedure abandon_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       wake   : out Waiter_Access) is
    begin
      wake := null;

      if waiter.state = Waiter_Idle then
        if waiter.owner /= null or else
           waiter.epoch /= NULL_BUDGET_EPOCH or else
           waiter.requested_amount /= 0 or else
           waiter.previous /= null or else waiter.next /= null
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: corrupt idle waiter";
        end if;
        return;
      end if;

      if not value.active or else
         waiter.owner /= owner or else
         waiter.epoch /= value.epoch or else
         waiter.requested_amount = 0
      then
        raise Program_Error with
          "Guiyom.Raster_Allocation: invalid waiter abandonment";
      end if;

      if waiter.state = Waiter_Queued then
        detach_waiter (waiter);
      elsif waiter.state = Waiter_Granted then
        if value.granted_waiter_count = 0 or else
           waiter.requested_amount > value.reserved_bytes
        then
          raise Program_Error with
            "Guiyom.Raster_Allocation: invalid granted waiter abandonment";
        end if;
        value.reserved_bytes :=
          value.reserved_bytes - waiter.requested_amount;
        value.granted_waiter_count := value.granted_waiter_count - 1;
      elsif waiter.state /= Waiter_Cancelled then
        raise Program_Error with
          "Guiyom.Raster_Allocation: unknown waiter abandonment state";
      end if;

      clear_waiter (waiter);
      grant_one (wake);
    end abandon_wait;

    function snapshot return Budget_Snapshot is
    begin
      return value;
    end snapshot;

    function storage_pristine return Boolean is
    begin
      return value = Budget_Snapshot'(others => <>) and then
             wait_head = null and then wait_tail = null;
    end storage_pristine;

  end Budget_State;

  procedure signal_waiter (waiter : Waiter_Access) is
  begin
    if waiter /= null then
      Ada.Synchronous_Task_Control.set_true (waiter.event);
    end if;
  end signal_waiter;

  procedure prepare_storage
    (self : in out Budget_Control; acquired : out Boolean) is
  begin
    acquired := False;
    if self.state.value = null then
      Budget_Storage_Owner.acquire (self.state);
      acquired := True;
    end if;
  end prepare_storage;

  procedure release_unactivated_storage (self : in out Budget_Control) is
  begin
    if self.state.value = null then
      return;
    end if;
    if not self.state.value.storage_pristine then
      raise Program_Error with
        "Guiyom.Raster_Allocation: storage rollback requires pristine budget";
    end if;
    Budget_Storage_Owner.release (self.state);
  end release_unactivated_storage;

  procedure activate
    (self           : in out Budget_Control;
     capacity_bytes : Guiyom.Raster_Allocation_Byte_Count) is
    acquired : Boolean;
  begin
    if capacity_bytes = 0 then
      raise Program_Error with "Guiyom.Raster_Allocation: invalid budget activation";
    end if;
    prepare_storage (self, acquired);
    self.state.value.activate (capacity_bytes);
  end activate;

  procedure deactivate (self : in out Budget_Control) is
  begin
    if self.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: inactive budget deactivation";
    end if;
    self.state.value.deactivate;
  end deactivate;

  function snapshot (self : Budget_Control) return Budget_Snapshot is
  begin
    if self.state.value = null then
      return (others => <>);
    end if;
    return self.state.value.snapshot;
  end snapshot;

  function try_reserve
    (budget : not null Budget_Access;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     token  : in out Reservation;
     waiter : not null Waiter_Access)
     return Reservation_Attempt_Result
  is
    epoch  : Budget_Epoch;
    result : Reservation_Attempt_Result;
    wake   : Waiter_Access;
  begin
    if token.active or else
       token.owner /= null or else
       token.epoch /= NULL_BUDGET_EPOCH or else
       token.amount /= 0
    then
      raise Program_Error with
        "Guiyom.Raster_Allocation: reservation token already owns bytes";
    end if;

    if budget.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: invalid budget reservation";
    end if;
    budget.state.value.reserve_or_wait
      (budget, waiter, amount, epoch, result, wake);

    if result = Reservation_Acquired then
      token.owner  := budget;
      token.epoch  := epoch;
      token.amount := amount;
      token.active := True;
    end if;

    signal_waiter (wake);
    return result;
  end try_reserve;

  function try_reserve_available
    (budget         : not null Budget_Access;
     minimum_amount : Guiyom.Raster_Allocation_Byte_Count;
     token          : in out Reservation) return Boolean
  is
    epoch    : Budget_Epoch;
    amount   : Guiyom.Raster_Allocation_Byte_Count;
    acquired : Boolean;
  begin
    if token.active or else
       token.owner /= null or else
       token.epoch /= NULL_BUDGET_EPOCH or else
       token.amount /= 0
    then
      raise Program_Error with
        "Guiyom.Raster_Allocation: reservation token already owns bytes";
    end if;

    if budget.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: invalid provisional reservation";
    end if;
    budget.state.value.reserve_available
      (minimum_amount, epoch, amount, acquired);
    if acquired then
      token.owner  := budget;
      token.epoch  := epoch;
      token.amount := amount;
      token.active := True;
    end if;

    return acquired;
  end try_reserve_available;

  function try_resize
    (token  : in out Reservation;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     waiter : not null Waiter_Access)
     return Reservation_Attempt_Result
  is
    result : Reservation_Attempt_Result;
    wake   : Waiter_Access;
  begin
    if not token.active or else
       token.owner = null or else
       token.epoch = NULL_BUDGET_EPOCH or else
       token.amount = 0 or else
       amount = 0
    then
      raise Program_Error with
        "Guiyom.Raster_Allocation: resize requires an active reservation";
    end if;

    if token.owner.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: invalid reservation resize";
    end if;
    token.owner.state.value.resize_or_wait
      (token.owner,
       waiter,
       token.epoch,
       token.amount,
       amount,
       result,
       wake);

    if result = Reservation_Acquired then
      token.amount := amount;
    end if;

    signal_waiter (wake);
    return result;
  end try_resize;

  procedure release (token : in out Reservation)
  is
    wake : Waiter_Access;
  begin
    if not token.active or else
       token.owner = null or else
       token.epoch = NULL_BUDGET_EPOCH or else
       token.amount = 0
    then
      raise Program_Error with
        "Guiyom.Raster_Allocation: release requires an active reservation";
    end if;

    if token.owner.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: invalid reservation release";
    end if;
    token.owner.state.value.release
      (token.epoch, token.amount, wake);

    token.owner  := null;
    token.epoch  := NULL_BUDGET_EPOCH;
    token.amount := 0;
    token.active := False;

    signal_waiter (wake);
  end release;

  function wait_for_capacity
    (budget  : not null Budget_Access;
     request : aliased in out Waiter) return Boolean
  is
    cancelled : Boolean;
  begin
    if budget.state.value = null then
      raise Program_Error with "Guiyom.Raster_Allocation: waiter has no pending capacity request";
    end if;
    budget.state.value.validate_wait (budget, request'unchecked_access);
    Ada.Synchronous_Task_Control.suspend_until_true (request.event);
    budget.state.value.complete_wait
      (budget, request'unchecked_access, cancelled);
    return not cancelled;
  end wait_for_capacity;

  procedure cancel_wait
    (budget  : not null Budget_Access;
     request : aliased in out Waiter)
  is
    cancelled : Boolean;
    wake      : Waiter_Access;
  begin
    if budget.state.value = null then
      if request.state /= Waiter_Idle then
        raise Program_Error with "Guiyom.Raster_Allocation: invalid waiter cancellation";
      end if;
      if request.owner /= null or else request.epoch /= NULL_BUDGET_EPOCH or else
         request.requested_amount /= 0 or else
         request.previous /= null or else request.next /= null
      then
        raise Program_Error with "Guiyom.Raster_Allocation: corrupt idle waiter";
      end if;
      return;
    end if;
    budget.state.value.cancel_wait
      (budget, request'unchecked_access, cancelled, wake);

    if cancelled then
      Ada.Synchronous_Task_Control.set_true (request.event);
    end if;
    signal_waiter (wake);
  end cancel_wait;

  procedure abandon_wait
    (budget  : not null Budget_Access;
     request : aliased in out Waiter)
  is
    wake : Waiter_Access;
  begin
    if budget.state.value = null then
      if request.state /= Waiter_Idle then
        raise Program_Error with "Guiyom.Raster_Allocation: invalid waiter abandonment";
      end if;
      if request.owner /= null or else request.epoch /= NULL_BUDGET_EPOCH or else
         request.requested_amount /= 0 or else
         request.previous /= null or else request.next /= null
      then
        raise Program_Error with "Guiyom.Raster_Allocation: corrupt idle waiter";
      end if;
      Ada.Synchronous_Task_Control.set_false (request.event);
      return;
    end if;
    budget.state.value.abandon_wait
      (budget, request'unchecked_access, wake);
    Ada.Synchronous_Task_Control.set_false (request.event);
    signal_waiter (wake);
  end abandon_wait;

  function is_active (token : Reservation) return Boolean is
  begin
    return token.active;
  end is_active;

  function reserved_bytes
    (token : Reservation) return Guiyom.Raster_Allocation_Byte_Count is
  begin
    return token.amount;
  end reserved_bytes;

  function evaluate_strided
    (width           : Integer;
     height          : Integer;
     bytes_per_pixel : Positive;
     row_bytes       : Guiyom.Raster_Allocation_Byte_Count;
     buffer_count    : Positive;
     budget          : Guiyom.Raster_Allocation_Byte_Count;
     result_metrics  : out Metrics) return Admission_Result
  is
    subtype Count is Guiyom.Raster_Allocation_Byte_Count;
    candidate : Metrics := (others => 0);
    w         : Count;
    h         : Count;
    bpp       : constant Count := Count(bytes_per_pixel);
    n         : constant Count := Count(buffer_count);
  begin
    result_metrics := (others => 0);

    if width <= 0 or else height <= 0 or else
       row_bytes = 0 or else budget = 0
    then
      return Invalid_Input;
    end if;

    w := Count(width);
    h := Count(height);

    if w > Count'last / h then
      return Arithmetic_Overflow;
    end if;
    candidate.pixels := w * h;

    if w > Count'last / bpp then
      return Arithmetic_Overflow;
    end if;
    candidate.row_bytes := w * bpp;

    if row_bytes < candidate.row_bytes then
      return Invalid_Input;
    end if;
    candidate.row_bytes := row_bytes;

    if candidate.row_bytes > Count'last / h then
      return Arithmetic_Overflow;
    end if;
    candidate.buffer_bytes := candidate.row_bytes * h;

    if candidate.buffer_bytes > Count'last / n then
      return Arithmetic_Overflow;
    end if;
    candidate.total_bytes := candidate.buffer_bytes * n;

    if candidate.total_bytes > budget then
      return Budget_Exceeded;
    end if;

    result_metrics := candidate;
    return Accepted;
  end evaluate_strided;

  function evaluate_packed
    (width           : Integer;
     height          : Integer;
     bytes_per_pixel : Positive;
     buffer_count    : Positive;
     budget          : Guiyom.Raster_Allocation_Byte_Count;
     result_metrics  : out Metrics) return Admission_Result
  is
    subtype Count is Guiyom.Raster_Allocation_Byte_Count;
    w         : Count;
    bpp       : constant Count := Count(bytes_per_pixel);
    row_bytes : Count;
  begin
    result_metrics := (others => 0);

    if width <= 0 or else height <= 0 or else budget = 0 then
      return Invalid_Input;
    end if;

    w := Count(width);
    if w > Count'last / bpp then
      return Arithmetic_Overflow;
    end if;
    row_bytes := w * bpp;

    return evaluate_strided
      (width           => width,
       height          => height,
       bytes_per_pixel => bytes_per_pixel,
       row_bytes       => row_bytes,
       buffer_count    => buffer_count,
       budget          => budget,
       result_metrics  => result_metrics);
  end evaluate_packed;

end Guiyom.Raster_Allocation;
