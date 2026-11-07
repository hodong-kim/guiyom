-- ============================================================================
-- guiyom-raster_allocation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Synchronous_Task_Control;
with Interfaces;
private with Guiyom.Protected_Storage;

package Guiyom.Raster_Allocation is

  type Admission_Result is
    (Accepted,
     Invalid_Input,
     Arithmetic_Overflow,
     Budget_Exceeded);

  type Metrics is record
    pixels       : Guiyom.Raster_Allocation_Byte_Count := 0;
    row_bytes    : Guiyom.Raster_Allocation_Byte_Count := 0;
    buffer_bytes : Guiyom.Raster_Allocation_Byte_Count := 0;
    total_bytes  : Guiyom.Raster_Allocation_Byte_Count := 0;
  end record;

  function evaluate_strided
    (width           : Integer;
     height          : Integer;
     bytes_per_pixel : Positive;
     row_bytes       : Guiyom.Raster_Allocation_Byte_Count;
     buffer_count    : Positive;
     budget          : Guiyom.Raster_Allocation_Byte_Count;
     result_metrics  : out Metrics) return Admission_Result;

  function evaluate_packed
    (width           : Integer;
     height          : Integer;
     bytes_per_pixel : Positive;
     buffer_count    : Positive;
     budget          : Guiyom.Raster_Allocation_Byte_Count;
     result_metrics  : out Metrics) return Admission_Result;

  type Budget_Epoch is new Interfaces.Unsigned_64;
  NULL_BUDGET_EPOCH : constant Budget_Epoch := 0;

  type Budget_Snapshot is record
    active                 : Boolean := False;
    epoch                  : Budget_Epoch := NULL_BUDGET_EPOCH;
    capacity_bytes         : Guiyom.Raster_Allocation_Byte_Count := 0;
    reserved_bytes         : Guiyom.Raster_Allocation_Byte_Count := 0;
    rejection_count        : Interfaces.Unsigned_64 := 0;
    waiter_count           : Natural := 0;
    granted_waiter_count   : Natural := 0;
    saturated              : Boolean := False;
  end record;

  type Budget_Control is limited private;
  type Budget_Access is access all Budget_Control;

  type Reservation is limited private;
  type Waiter is limited private;
  type Waiter_Access is access all Waiter;

  type Reservation_Attempt_Result is
    (Reservation_Acquired,
     Reservation_Waiting,
     Reservation_Limit_Exceeded);

  -- A temporary aggregate-capacity rejection. Production callers that receive
  -- this signal own one exact registered waiter and must wait before retrying
  -- the same immutable request.
  Budget_Exhausted : exception;

  -- The request cannot fit this Runtime-generation capacity even in isolation.
  -- Waiting for another owner to release bytes cannot make it admissible.
  Budget_Limit_Exceeded : exception;

  -- Internal owner-exclusive construction transaction. The enclosing object
  -- must already be owned; preparation does not activate or advance its epoch.
  -- acquired is True only when this call acquired new storage. Rollback release
  -- is permitted only for pristine, never-activated storage from that attempt.
  procedure prepare_storage
    (self : in out Budget_Control; acquired : out Boolean);
  procedure release_unactivated_storage (self : in out Budget_Control);

  -- First activation, including queries, is owner-exclusive until storage has
  -- been prepared. Subsequent operations retain protected synchronization.
  procedure activate
    (self           : in out Budget_Control;
     capacity_bytes : Guiyom.Raster_Allocation_Byte_Count);

  procedure deactivate (self : in out Budget_Control);

  function snapshot (self : Budget_Control) return Budget_Snapshot;

  function try_reserve
    (budget : not null Budget_Access;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     token  : in out Reservation;
     waiter : not null Waiter_Access)
     return Reservation_Attempt_Result;

  -- Atomically claims all capacity that is currently unreserved. This is for
  -- native allocation APIs whose exact byte size is revealed only by the
  -- allocation operation itself. The known minimum must fit before the native
  -- allocation begins. It never queues and never bypasses an older queued
  -- waiter. The caller must shrink to the reported exact size or release
  -- the provisional reservation after concrete native ownership is retired.
  function try_reserve_available
    (budget         : not null Budget_Access;
     minimum_amount : Guiyom.Raster_Allocation_Byte_Count;
     token          : in out Reservation) return Boolean;

  -- Growth is admitted against the aggregate ledger before caller allocation.
  -- Shrink returns capacity immediately because the caller invokes this only
  -- after concrete storage retirement has been proven.
  function try_resize
    (token  : in out Reservation;
     amount : Guiyom.Raster_Allocation_Byte_Count;
     waiter : not null Waiter_Access)
     return Reservation_Attempt_Result;

  procedure release (token : in out Reservation);

  -- Waits for the exact queued/granted waiter. Capacity-return signaling is
  -- edge driven; there is no timer, polling loop, or blind retry.
  function wait_for_capacity
    (budget  : not null Budget_Access;
     request : aliased in out Waiter) return Boolean;

  -- Teardown/recovery cancellation is explicitly permitted. A queued waiter is
  -- removed; an already granted provisional reservation is returned before the
  -- waiter is woken so the renderer worker can terminate.
  procedure cancel_wait
    (budget  : not null Budget_Access;
     request : aliased in out Waiter);

  -- Called only by the blocked requester when the immutable request is no
  -- longer valid. It synchronously removes a queued request or returns an
  -- unconsumed provisional grant. Teardown uses cancel_wait instead because a
  -- sleeping requester must be woken before join.
  procedure abandon_wait
    (budget  : not null Budget_Access;
     request : aliased in out Waiter);

  function is_active (token : Reservation) return Boolean;

  function reserved_bytes
    (token : Reservation) return Guiyom.Raster_Allocation_Byte_Count;

private

  type Waiter_State is
    (Waiter_Idle, Waiter_Queued, Waiter_Granted, Waiter_Cancelled);

  type Waiter is limited record
    owner            : Budget_Access := null;
    epoch            : Budget_Epoch := NULL_BUDGET_EPOCH;
    requested_amount : Guiyom.Raster_Allocation_Byte_Count := 0;
    previous         : Waiter_Access := null;
    next             : Waiter_Access := null;
    state            : Waiter_State := Waiter_Idle;
    event            : Ada.Synchronous_Task_Control.Suspension_Object;
  end record;

  protected type Budget_State is
    procedure activate
      (capacity_bytes : Guiyom.Raster_Allocation_Byte_Count);

    procedure deactivate;

    procedure reserve_or_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       amount : Guiyom.Raster_Allocation_Byte_Count;
       epoch  : out Budget_Epoch;
       result : out Reservation_Attempt_Result;
       wake   : out Waiter_Access);

    procedure reserve_available
      (minimum_amount : Guiyom.Raster_Allocation_Byte_Count;
       epoch          : out Budget_Epoch;
       amount         : out Guiyom.Raster_Allocation_Byte_Count;
       acquired       : out Boolean);

    procedure resize_or_wait
      (owner      : not null Budget_Access;
       waiter     : not null Waiter_Access;
       epoch      : Budget_Epoch;
       old_amount : Guiyom.Raster_Allocation_Byte_Count;
       new_amount : Guiyom.Raster_Allocation_Byte_Count;
       result     : out Reservation_Attempt_Result;
       wake       : out Waiter_Access);

    procedure release
      (epoch  : Budget_Epoch;
       amount : Guiyom.Raster_Allocation_Byte_Count;
       wake   : out Waiter_Access);

    procedure validate_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access);

    procedure cancel_wait
      (owner     : not null Budget_Access;
       waiter    : not null Waiter_Access;
       cancelled : out Boolean;
       wake      : out Waiter_Access);

    procedure complete_wait
      (owner     : not null Budget_Access;
       waiter    : not null Waiter_Access;
       cancelled : out Boolean);

    procedure abandon_wait
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       wake   : out Waiter_Access);

    function snapshot return Budget_Snapshot;
    function storage_pristine return Boolean;
  private
    procedure note_rejection;

    procedure enqueue_waiter
      (owner  : not null Budget_Access;
       waiter : not null Waiter_Access;
       amount : Guiyom.Raster_Allocation_Byte_Count);

    procedure detach_waiter (waiter : not null Waiter_Access);

    procedure clear_waiter (waiter : not null Waiter_Access);

    procedure grant_one (wake : out Waiter_Access);

    value     : Budget_Snapshot;
    wait_head : Waiter_Access := null;
    wait_tail : Waiter_Access := null;
  end Budget_State;

  package Budget_Storage_Owner is new Guiyom.Protected_Storage (Budget_State);
  subtype Budget_State_Access is Budget_Storage_Owner.Control_Access;
  subtype Budget_Storage is Budget_Storage_Owner.Owner;

  type Budget_Control is limited record
    state : Budget_Storage;
  end record;

  type Reservation is limited record
    owner  : Budget_Access := null;
    epoch  : Budget_Epoch := NULL_BUDGET_EPOCH;
    amount : Guiyom.Raster_Allocation_Byte_Count := 0;
    active : Boolean := False;
  end record;

end Guiyom.Raster_Allocation;
