-- ============================================================================
-- guiyom-display_channels.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands.Channel;
with Guiyom.Events;
with Guiyom.Protocol.Window_Control;
with Interfaces;

-- Repository-internal borrowed transport bundle. Session owns Bundle storage;
-- a bound Display borrows it only for the Display instance lifetime.
package Guiyom.Display_Channels is

  -- One Session-owned ordinary presentation. The Display borrows this passive
  -- control until native shutdown is proven; no Window pointer crosses here.
  subtype Presentation_Revision is
    Guiyom.Protocol.Window_Control.Control_Revision;
  type Presentation_Key is record
    source : Interfaces.Unsigned_64 := 0;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    attempt : Presentation_Revision := 0;
  end record;
  type Cancellation_Reason is
    (No_Cancellation, Outside_Input, Escape_Input, Native_Unavailable,
     Source_Closed, Publication_Failed);
  type Presentation_Snapshot is record
    key : Presentation_Key;
    occupied : Boolean := False;
    committed : Boolean := False;
    cancellation : Cancellation_Reason := No_Cancellation;
    failed_unsettled : Boolean := False;
    logical_terminal : Boolean := False;
    native_admitted : Boolean := False;
    native_revision : Presentation_Revision := 0;
    native_retired : Boolean := False;
  end record;

  protected type Ordinary_Presentation_Control is
    procedure open_source (source : Interfaces.Unsigned_64);
    procedure close_source (source : Interfaces.Unsigned_64);
    procedure stop_source (source : Interfaces.Unsigned_64);
    procedure reserve
      (identity : Guiyom.Window_Identity; handle : Guiyom.Window_Handle;
       attempt : Presentation_Revision; key : out Presentation_Key;
       accepted : out Boolean);
    procedure settle_reservation (key : Presentation_Key; committed : Boolean);
    procedure admit_native
      (key : Presentation_Key; revision : Presentation_Revision;
       accepted : out Boolean);
    procedure cancel_native
      (key : Presentation_Key; revision : Presentation_Revision;
       reason : Cancellation_Reason; accepted : out Boolean);
    procedure cancel_logical
      (key : Presentation_Key; reason : Cancellation_Reason);
    procedure claim_terminal
      (key : Presentation_Key; selection : Boolean; accepted : out Boolean);
    procedure fail_settlement (key : Presentation_Key);
    procedure retire_native (key : Presentation_Key);
    function snapshot return Presentation_Snapshot;
    function blocks_restoration return Boolean;
    function permits_input (key : Presentation_Key) return Boolean;
  private
    source_generation : Interfaces.Unsigned_64 := 0;
    source_open : Boolean := False;
    value : Presentation_Snapshot;
    procedure clear_if_settled;
    procedure retain_cancellation (reason : Cancellation_Reason);
  end Ordinary_Presentation_Control;
  type Ordinary_Presentation_Access is access all Ordinary_Presentation_Control;

  type Bundle is limited record
    control_consumer : access Guiyom.Display_Commands.Channel.Consumer := null;
    event_queue      : access Guiyom.Events.Queue.Context := null;
    ordinary_presentation : Ordinary_Presentation_Access := null;
  end record;

  type Bundle_Access is access all Bundle;

end Guiyom.Display_Channels;
