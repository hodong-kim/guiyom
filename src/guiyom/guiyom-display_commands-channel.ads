-- ============================================================================
-- guiyom-display_commands-channel.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Status;
with Guiyom.Events;
private with Guiyom.Wakeup;
with System.Storage_Elements;

package Guiyom.Display_Commands.Channel is

  -- Bounded command-buffer capacity for one publish unit.
  MAX_COMMANDS_PER_BUFFER : constant := 1024;

  type Command_Array is array (1 .. MAX_COMMANDS_PER_BUFFER)
    of Guiyom.Display_Commands.Command_Access;

  type Command_Buffer is record
    commands : Command_Array;
    count    : Natural := 0;
  end record;

  -- Indices 1 .. 3 represent reusable command-buffer tokens.
  -- Index 0 is the empty-token sentinel.
  type Triple_Token_Index is range 0 .. 3;

  -- Shared relay between the producer endpoint and the display consumer.
  --
  -- The relay contains a single ready slot.  Normal publication stores a
  -- staged buffer only when the ready slot is empty.  Snapshot publication may
  -- atomically replace the ready slot, allowing stale unconsumed incremental
  -- commands to be superseded by one recovery command.
  type Relay is limited private;

  -- Producer endpoint.
  --
  -- The session layer serializes multi-caller command ingress before commands
  -- reach this endpoint.  This package therefore keeps the exchange logic
  -- single-producer/single-consumer.
  type Producer is tagged limited private;

  -- On success, ownership moves into the producer staging buffer and cmd is
  -- cleared.  On failure, cmd remains owned by the caller.
  procedure put
    (self    : in out Producer;
     cmd     : in out Guiyom.Display_Commands.Command_Access;
     success : out Boolean);

  procedure publish (self : in out Producer);

  -- On True, ownership moves into the channel and cmd is cleared.  On False,
  -- cmd remains owned by the caller.
  function try_publish
    (self : in out Producer;
     cmd  : in out Guiyom.Display_Commands.Command_Access) return Boolean;

  -- Consumes one exact consumer-capacity-return edge previously requested by
  -- this Producer. The edge is a processing hint only; durable retry state
  -- remains with the Session owner.
  function consume_publication_resume (self : in out Producer) return Boolean;

  function get_event_fd (self : Producer) return Clair.IO.Descriptor;
  function has_pending  (self : Producer) return Boolean;

  -- Consumer endpoint, owned by the display execution boundary.
  type Consumer is tagged limited private;

  procedure get
    (self  : in out Consumer;
     cmd   : out Guiyom.Display_Commands.Command_Access;
     found : out Boolean);

  function get_event_fd (self : Consumer) return Clair.IO.Descriptor;

  -- Borrowed platform wait handle.  Null_Address on descriptor-based targets.
  function get_native_wait_handle (self : Consumer) return System.Address;

  procedure signal (self : in out Consumer);

  -- Checked variant for execution boundaries that must retain or fail pending
  -- work when a self-rearm notification cannot be published.
  function signal_checked (self : in out Consumer) return Clair.Status.Code;

  -- True when the consumer already owns unread commands or one published
  -- buffer is ready to be acquired. Producer-local unpublished staging is not
  -- consumer work and is intentionally excluded.
  function has_pending (self : Consumer) return Boolean;

  function consume_wakeup (self : in out Consumer) return Clair.Status.Code;

  procedure initialize
    (shared                   : not null access Relay;
     prod                     : in out Producer'class;
     cons                     : in out Consumer'class;
     publication_resume_queue : access Guiyom.Events.Queue.Context := null);

  -- Null and already-empty storage may be cleaned successfully. A failed
  -- native release remains the result of later cleanup without repeating close.
  -- Independently owned commands are drained before the status is returned.
  function finalize_checked
    (shared : access Relay;
     prod   : in out Producer'class;
     cons   : in out Consumer'class) return Clair.Status.Code;

  -- Raises Program_Error after known cleanup when finalize_checked fails.
  procedure finalize
    (shared : access Relay;
     prod   : in out Producer'class;
     cons   : in out Consumer'class);

private

  type Atomic_Token is new System.Storage_Elements.Integer_Address;
  pragma atomic (Atomic_Token);

  type Available_Token_Array is array (Triple_Token_Index range 1 .. 3)
    of aliased Atomic_Token;

  pragma atomic_components (Available_Token_Array);
  for Available_Token_Array'alignment use 64;

  type Exchange is limited record
    ready_token                  : aliased Atomic_Token := 0;
    -- Ordinary publication may cancel only its own request. A refused
    -- snapshot retains an independent capacity-return obligation.
    publication_resume_requested : aliased Atomic_Token := 0;
    snapshot_resume_requested    : aliased Atomic_Token := 0;
    publication_resume_ready     : aliased Atomic_Token := 0;
    available_tokens             : Available_Token_Array := [others => 0];
  end record;
  for Exchange'alignment use 64;

  type Command_Buffer_Array is array (Triple_Token_Index range 1 .. 3)
    of aliased Command_Buffer;

  type Relay is limited record
    command_buffers          : Command_Buffer_Array;
    exchanger                : Exchange;
    wakeup                   : Guiyom.Wakeup.Context;
    -- First release failure survives endpoint detachment and empty cleanup.
    finalization_status      : Clair.Status.Code := Clair.Status.OK;
    publication_resume_queue : access Guiyom.Events.Queue.Context := null;

    -- Test-only fault injection. Production code does not set these flags.
    fail_wakeup_creation_for_test    : Boolean := False;
    fail_next_wakeup_signal_for_test : Boolean := False;
    fail_next_try_publish_for_test   : Boolean := False;
    fail_next_resume_signal_for_test : Boolean := False;
    pragma atomic (fail_next_resume_signal_for_test);
    pragma atomic (fail_next_wakeup_signal_for_test);
    pragma atomic (fail_next_try_publish_for_test);
  end record;

  type Producer is tagged limited record
    shared        : access Relay := null;
    staging_token : Triple_Token_Index := 0;
  end record;

  type Consumer is tagged limited record
    shared       : access Relay := null;
    active_token : Triple_Token_Index := 0;
    read_cursor  : Natural := 1;
    -- Consumer-owned notification debt for an already published edge.
    -- Producer publication cannot cancel it or recreate that edge.
    resume_notification_pending : Boolean := False;
  end record;

end Guiyom.Display_Commands.Channel;
