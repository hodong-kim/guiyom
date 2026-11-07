-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display_Channels is
  use type Interfaces.Unsigned_64;
  use type Presentation_Revision;

  protected body Ordinary_Presentation_Control is
    procedure clear_if_settled is
    begin
      if value.occupied and then value.logical_terminal and then
         value.native_retired
      then
        value := (others => <>);
      end if;
    end clear_if_settled;

    procedure retain_cancellation (reason : Cancellation_Reason) is
    begin
      if value.committed and then not value.logical_terminal and then
         value.cancellation = No_Cancellation
      then
        value.cancellation := reason;
      end if;
    end retain_cancellation;

    procedure open_source (source : Interfaces.Unsigned_64) is
    begin
      if source = 0 or else source <= source_generation or else source_open or else
         value.occupied
      then
        raise Program_Error with "ordinary presentation source is not retired";
      end if;
      source_generation := source;
      source_open := True;
    end open_source;

    procedure close_source (source : Interfaces.Unsigned_64) is
    begin
      if source = source_generation then
        source_open := False;
        retain_cancellation (Source_Closed);
      end if;
    end close_source;

    procedure stop_source (source : Interfaces.Unsigned_64) is
    begin
      if source = source_generation then
        source_open := False;
        retain_cancellation (Source_Closed);
        if value.occupied then
          value.native_retired := True;
          clear_if_settled;
        end if;
      end if;
    end stop_source;

    procedure reserve
      (identity : Guiyom.Window_Identity; handle : Guiyom.Window_Handle;
       attempt : Presentation_Revision; key : out Presentation_Key;
       accepted : out Boolean) is
    begin
      key := (source_generation, identity, handle, attempt);
      accepted := source_open and then not value.occupied and then
        identity /= Guiyom.NULL_WINDOW_IDENTITY and then
        handle /= Guiyom.NULL_WINDOW_HANDLE and then attempt /= 0;
      if accepted then
        value := (key => key, occupied => True, others => <>);
      end if;
    end reserve;

    procedure settle_reservation (key : Presentation_Key; committed : Boolean) is
    begin
      if value.occupied and then value.key = key and then not value.committed then
        if committed then
          value.committed := True;
          if not source_open then retain_cancellation (Source_Closed); end if;
        else
          value := (others => <>);
        end if;
      end if;
    end settle_reservation;

    procedure admit_native
      (key : Presentation_Key; revision : Presentation_Revision;
       accepted : out Boolean) is
    begin
      accepted := source_open and then value.occupied and then value.committed and then
        value.key = key and then not value.logical_terminal and then
        value.cancellation = No_Cancellation and then not value.native_retired and then
        revision >= key.attempt and then revision >= value.native_revision;
      if accepted then
        value.native_admitted := True;
        value.native_revision := revision;
      end if;
    end admit_native;

    procedure cancel_native
      (key : Presentation_Key; revision : Presentation_Revision;
       reason : Cancellation_Reason; accepted : out Boolean) is
    begin
      accepted := source_open and then value.occupied and then value.committed and then value.key = key and then
        not value.logical_terminal and then reason /= No_Cancellation and then
        ((value.native_admitted and then value.native_revision = revision) or else
         (not value.native_admitted and then revision = 0 and then
          reason = Native_Unavailable));
      if accepted then retain_cancellation (reason); end if;
    end cancel_native;

    procedure cancel_logical (key : Presentation_Key; reason : Cancellation_Reason) is
    begin
      if value.occupied and then value.key = key and then reason /= No_Cancellation then
        retain_cancellation (reason);
      end if;
    end cancel_logical;

    procedure claim_terminal
      (key : Presentation_Key; selection : Boolean; accepted : out Boolean) is
    begin
      accepted := value.occupied and then value.committed and then value.key = key and then
        (not selection or else
         (not value.logical_terminal and then not value.failed_unsettled and then
          value.cancellation = No_Cancellation));
      if accepted then
        value.logical_terminal := True;
        clear_if_settled;
      end if;
    end claim_terminal;

    procedure fail_settlement (key : Presentation_Key) is
    begin
      if value.occupied and then value.key = key and then not value.logical_terminal then
        value.failed_unsettled := True;
      end if;
    end fail_settlement;

    procedure retire_native (key : Presentation_Key) is
    begin
      if value.occupied and then value.key = key then
        value.native_retired := True;
        clear_if_settled;
      end if;
    end retire_native;

    function snapshot return Presentation_Snapshot is
    begin
      return value;
    end snapshot;

    function blocks_restoration return Boolean is
    begin
      return value.occupied and then not value.logical_terminal;
    end blocks_restoration;

    function permits_input (key : Presentation_Key) return Boolean is
    begin
      return value.occupied and then value.committed and then value.key = key and then
        not value.logical_terminal and then value.cancellation = No_Cancellation and then
        not value.failed_unsettled;
    end permits_input;
  end Ordinary_Presentation_Control;
end Guiyom.Display_Channels;
