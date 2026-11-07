-- ============================================================================
-- guiyom-widget-text_input_cim.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Cim;
with Cim.C.Text;
with Cim.IC;
with Clair.Unicode.UTF8;
with Guiyom.Events;
with Guiyom.Text_Input;
with Interfaces.C.Strings;
with System;

private package Guiyom.Widget.Text_Input_Cim is

  type Context is limited private;

  type Focus_Probe is access procedure
    (focused : Boolean; user_data : System.Address);

  procedure initialize
    (self           : in out Context;
     callbacks      : Cim.CimCallbacks_Access;
     text_callbacks : Cim.C.Text.Callbacks_Access;
     user_data      : System.Address);

  -- Close new same-IC client admission before the owning Widget invalidates
  -- callback-visible semantic authority under LCBS.
  procedure close_admission (self : in out Context);

  -- Wait for one admitted same-IC call to finish, destroy the IC, and only
  -- then release callback-owned C snapshot storage. On destroy failure the
  -- handle is restored so owner teardown can be retried without ambiguity.
  procedure destroy (self : in out Context);

  function filter_key_event
    (self  : in out Context;
     event : Cim.CimKeyEvent_Access) return Boolean;

  procedure set_focus
    (self    : in out Context;
     focused : Boolean);

  procedure set_cursor_pos
    (self : in out Context;
     rect : aliased Cim.CimRect);

  function build_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent;

  -- Explicit compatibility text adapter for a key that Cim declined. This does
  -- not add text to Key_Event; it derives one bounded scalar from the retained
  -- XKB/legacy character observation and feeds the separate text ingress.
  function encode_compatibility_text
    (key     : Guiyom.Events.Key_Event;
     encoded : out Clair.Unicode.UTF8.Encoded_Scalar) return Boolean;

  function to_cim_text_status
    (value : Guiyom.Text_Input.Status) return Cim.C.Text.Status;

  function copy_transaction
    (source : Cim.C.Text.Transaction_Access;
     target : out Guiyom.Text_Input.Transaction) return Cim.C.Text.Status;

  procedure publish_snapshot
    (self     : in out Context;
     source   : Guiyom.Text_Input.Snapshot;
     target   : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status);

private

  protected type Operation_Gate is
    procedure install (handle : Cim.IC.Handle);

    entry acquire
      (handle   : out Cim.IC.Handle;
       acquired : out Boolean);

    procedure release;
    procedure close_admission;

    entry take_for_destroy (handle : out Cim.IC.Handle);

    procedure restore_for_destroy (handle : Cim.IC.Handle);
  private
    current_handle : Cim.IC.Handle := Cim.IC.NULL_HANDLE;
    busy           : Boolean := False;
    closing        : Boolean := False;
  end Operation_Gate;

  type Context is limited record
    -- The test fixture keeps the hook and its data alive through every call.
    focus_probe_for_test : Focus_Probe := null;
    focus_probe_data_for_test : System.Address := System.Null_Address;
    gate          : Operation_Gate;
    snapshot_text : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.Null_Ptr;
  end record;

end Guiyom.Widget.Text_Input_Cim;
