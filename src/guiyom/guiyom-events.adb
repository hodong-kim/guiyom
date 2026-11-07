-- ============================================================================
-- guiyom-events.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Events is

  function is_valid (value : Source_Key_Observation) return Boolean is
  begin
    return
      (value.model_id = NO_INPUT_MODEL and then value.value = 0) or else
      value.model_id /= NO_INPUT_MODEL;
  end is_valid;

  function is_valid (value : Logical_Key_Observation) return Boolean is
  begin
    return
      ((value.model_id = NO_INPUT_MODEL and then
        value.value = 0 and then
        value.coverage = Unavailable) or else
       (value.model_id /= NO_INPUT_MODEL and then
        value.coverage /= Unavailable));
  end is_valid;

  function is_valid (value : Modifier_Observation) return Boolean
  is
    use type Interfaces.Unsigned_64;
  begin
    return
      (value.standard_active and not value.standard_known) = 0 and then
      (value.standard_known and not STANDARD_MOD_ALL) = 0 and then
      (value.model_active and not value.model_known) = 0 and then
      ((value.model_id = NO_INPUT_MODEL and then
        value.model_known = 0 and then
        value.model_active = 0 and then
        value.model_coverage = Unavailable) or else
       (value.model_id /= NO_INPUT_MODEL and then
        value.model_coverage /= Unavailable));
  end is_valid;

  function is_standard_modifier_active
    (value    : Modifier_Observation;
     modifier : Standard_Modifier_Mask)
  return Boolean is
  begin
    return
      modifier /= 0 and then
      (modifier and STANDARD_MOD_ALL) = modifier and then
      (value.standard_known and modifier) = modifier and then
      (value.standard_active and modifier) = modifier;
  end is_standard_modifier_active;

  function is_valid (value : Key_Event) return Boolean is
  begin
    return
      is_valid (value.source_key) and then
      is_valid (value.logical_key) and then
      is_valid (value.modifiers);
  end is_valid;

  function is_standard_key
    (value : Key_Event;
     key   : Standard_Key)
  return Boolean is
  begin
    return value.logical_key.standard = key;
  end is_standard_key;

  package body Queue is

    use type Clair.Status.Code;
    use type Interfaces.Unsigned_64;

    function remember_failure
      (current_status : Clair.Status.Code;
       next_status    : Clair.Status.Code) return Clair.Status.Code is
    begin
      if current_status /= Clair.Status.OK then
        return current_status;
      end if;

      return next_status;
    end remember_failure;

    function initialize
      (self              : in out Context;
       capacity          : Natural;
       reserved_capacity : Natural := 0)
    return Clair.Status.Code
    is
      status : Clair.Status.Code;
    begin
      if self.is_initialized then
        return Clair.Status.INVALID_STATE;
      end if;

      if capacity = 0 or else reserved_capacity >= capacity then
        return Clair.Status.INVALID_ARGUMENT;
      end if;

      status := Storage.initialize (self.queue, Storage.Capacity (capacity));

      if status /= Clair.Status.OK then
        return status;
      end if;

      status := Guiyom.Wakeup.initialize (self.wakeup);
      if status /= Clair.Status.OK then
        declare
          finalize_status : constant Clair.Status.Code :=
            Storage.finalize (self.queue);
        begin
          status := remember_failure (status, finalize_status);
        end;

        return status;
      end if;

      self.capacity          := capacity;
      self.reserved_capacity := reserved_capacity;
      self.admitted_delivery := NO_DELIVERY;
      self.dequeued_delivery := NO_DELIVERY;
      self.completed_delivery := NO_DELIVERY;
      self.is_initialized    := True;

      return Clair.Status.OK;
    end initialize;

    function finalize (self : in out Context) return Clair.Status.Code
    is
      status : Clair.Status.Code := Clair.Status.OK;
    begin
      self.mutex.lock;
      begin
        if not self.is_initialized then
          self.mutex.unlock;
          return Clair.Status.INVALID_STATE;
        end if;

        status := Guiyom.Wakeup.finalize (self.wakeup);

        -- Wakeup retains any ambiguous native release in its own terminal
        -- quarantine. Queue storage has independent, known ownership and must
        -- still be released while preserving the Wakeup failure as primary.
        self.is_initialized    := False;
        self.capacity          := 0;
        self.reserved_capacity := 0;

        status := remember_failure
          (status, Storage.finalize (self.queue));
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;

      return status;
    end finalize;

    function enqueue_internal
      (self               : in out Context;
       item               : in Event;
       success            : out Boolean;
       delivery           : out Delivery_Id;
       may_use_reservation : Boolean)
    return Clair.Status.Code
    is
      was_empty : Boolean;
      dropped   : Event;
      status    : Clair.Status.Code;
    begin
      success := False;
      delivery := NO_DELIVERY;

      self.mutex.lock;
      begin
        if not self.is_initialized then
          self.mutex.unlock;
          return Clair.Status.INVALID_STATE;
        end if;

        if not may_use_reservation and then
           Storage.count (self.queue) >=
             self.capacity - self.reserved_capacity
        then
          self.mutex.unlock;
          return Clair.Status.OK;
        end if;

        was_empty := Storage.count (self.queue) = 0;

        if self.admitted_delivery = Delivery_Id'Last then
          raise Program_Error with "Guiyom.Events.Queue: delivery identity exhausted";
        end if;

        status := Storage.enqueue (self.queue, item, success);

        if status /= Clair.Status.OK or else not success then
          self.mutex.unlock;
          return status;
        end if;

        if was_empty then
          status := Guiyom.Wakeup.signal (self.wakeup);

          if status /= Clair.Status.OK then
            declare
              rollback_success : Boolean;
              rollback_status  : Clair.Status.Code;
            begin
              rollback_status :=
                Storage.dequeue (self.queue, dropped, rollback_success);
              success := False;

              if rollback_status /= Clair.Status.OK
                or else not rollback_success
              then
                status := remember_failure
                  (status, Clair.Status.INTERNAL_ERROR);
              end if;
            end;

            self.mutex.unlock;
            return status;
          end if;
        end if;
        self.admitted_delivery := self.admitted_delivery + 1;
        delivery := self.admitted_delivery;
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;

      return Clair.Status.OK;
    end enqueue_internal;

    function enqueue
      (self    : in out Context;
       item    : in Event;
       success : out Boolean)
    return Clair.Status.Code
    is
      ignored : Delivery_Id;
    begin
      return enqueue (self, item, success, ignored);
    end enqueue;

    function enqueue
      (self     : in out Context;
       item     : in Event;
       success  : out Boolean;
       delivery : out Delivery_Id) return Clair.Status.Code is
    begin
      return enqueue_internal
        (self, item, success, delivery, may_use_reservation => False);
    end enqueue;

    function enqueue_reserved
      (self    : in out Context;
       item    : in Event;
       success : out Boolean)
    return Clair.Status.Code
    is
      ignored : Delivery_Id;
    begin
      if item.kind /= Window_Realized then
        success := False;
        return Clair.Status.INVALID_ARGUMENT;
      end if;

      return enqueue_internal
        (self, item, success, ignored, may_use_reservation => True);
    end enqueue_reserved;

    function signal (self : in out Context) return Clair.Status.Code
    is
      status : Clair.Status.Code;
    begin
      self.mutex.lock;
      begin
        if not self.is_initialized then
          self.mutex.unlock;
          return Clair.Status.INVALID_STATE;
        end if;

        status := Guiyom.Wakeup.signal (self.wakeup);
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;

      return status;
    end signal;

    function signal_if_empty (self : in out Context) return Clair.Status.Code
    is
      status : Clair.Status.Code := Clair.Status.OK;
    begin
      self.mutex.lock;
      begin
        if not self.is_initialized then
          self.mutex.unlock;
          return Clair.Status.INVALID_STATE;
        end if;

        if Storage.count (self.queue) = 0 then
          status := Guiyom.Wakeup.signal (self.wakeup);
        end if;
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;

      return status;
    end signal_if_empty;

    procedure invalidate_native_observations (self : in out Context)
    is
      original_count : Natural;
      event_item     : Event;
      found          : Boolean;
      status         : Clair.Status.Code;
    begin
      self.mutex.lock;
      begin
        if not self.is_initialized then
          raise Program_Error with
            "Guiyom.Events.Queue: invalidate requires an initialized queue";
        end if;
        original_count := Storage.count (self.queue);

        -- Rotate exactly the original bounded FIFO count under the queue
        -- mutex. Keep every admission slot in place; converting only native
        -- observations to inert tombstones preserves the order and delivery
        -- receipts of all remaining synthetic/lifecycle events. No extra
        -- allocation, queue, wakeup reset or partial-credit completion.
        for index in 1 .. original_count loop
          status := Storage.dequeue (self.queue, event_item, found);
          if status /= Clair.Status.OK or else not found then
            raise Program_Error with
              "Guiyom.Events.Queue: invalid native retirement dequeue";
          end if;
          if event_item.source = Native_Input then
            event_item := (kind => None, others => <>);
          end if;
          status := Storage.enqueue (self.queue, event_item, found);
          if status /= Clair.Status.OK or else not found then
            raise Program_Error with
              "Guiyom.Events.Queue: invalid native retirement rotation";
          end if;
        end loop;
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;
    end invalidate_native_observations;

    function dequeue
      (self    : in out Context;
       item    : out Event;
       success : out Boolean)
    return Clair.Status.Code
    is
      ignored : Delivery_Id;
    begin
      return dequeue (self, item, success, ignored);
    end dequeue;

    function dequeue
      (self     : in out Context;
       item     : out Event;
       success  : out Boolean;
       delivery : out Delivery_Id)
    return Clair.Status.Code
    is
      item_count : Natural;
      status     : Clair.Status.Code;
    begin
      success := False;
      delivery := NO_DELIVERY;

      self.mutex.lock;
      begin
        if not self.is_initialized then
          self.mutex.unlock;
          return Clair.Status.INVALID_STATE;
        end if;

        item_count := Storage.count (self.queue);

        if item_count = 0 then
          status := Guiyom.Wakeup.consume (self.wakeup);
          self.mutex.unlock;
          return status;
        end if;

        if item_count = 1 then
          status := Guiyom.Wakeup.consume (self.wakeup);

          if status /= Clair.Status.OK then
            self.mutex.unlock;
            return status;
          end if;
        end if;

        status := Storage.dequeue (self.queue, item, success);
        if status = Clair.Status.OK and then success then
          self.dequeued_delivery := self.dequeued_delivery + 1;
          delivery := self.dequeued_delivery;
        end if;
      exception
        when others =>
          self.mutex.unlock;
          raise;
      end;
      self.mutex.unlock;

      return status;
    end dequeue;

    procedure complete_delivery (self : in out Context; delivery : Delivery_Id) is
    begin
      self.mutex.lock;
      begin
        if not self.is_initialized or else delivery = NO_DELIVERY or else
           delivery > self.dequeued_delivery or else
           delivery <= self.completed_delivery
        then
          raise Program_Error with "Guiyom.Events.Queue: invalid delivery completion";
        end if;
        self.completed_delivery := delivery;
      exception
        when others => self.mutex.unlock; raise;
      end;
      self.mutex.unlock;
    end complete_delivery;

    function delivery_completed
      (self : in out Context; delivery : Delivery_Id) return Boolean
    is
      result : Boolean;
    begin
      self.mutex.lock;
      result := self.is_initialized and then delivery /= NO_DELIVERY and then
        delivery <= self.completed_delivery;
      self.mutex.unlock;
      return result;
    end delivery_completed;

    function get_event_fd (self : Context) return Clair.IO.Descriptor is
    begin
      return Guiyom.Wakeup.get_fd (self.wakeup);
    end get_event_fd;

    function get_native_handle (self : Context) return System.Address is
    begin
      return Guiyom.Wakeup.get_native_handle (self.wakeup);
    end get_native_handle;

  end Queue;

end Guiyom.Events;
