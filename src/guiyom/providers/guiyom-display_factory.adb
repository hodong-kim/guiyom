-- ============================================================================
-- guiyom-display_factory.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Log;

package body Guiyom.Display_Factory is

  use type Guiyom.Display_Provider.Provider_Access;

  procedure shutdown_and_capture
    (instance    : Instance_Access;
     diagnostics : out Guiyom.Display.Release_Diagnostic_Snapshot;
     outcome     : out Release_Preparation_Outcome)
  is
    attempts  : Natural := 0;
    failures  : Natural := 0;
    completed : Boolean := False;
  begin
    diagnostics := (others => <>);
    outcome     := Release_Outcome_Unknown;
    if instance = null then
      diagnostics.capture_failed := True;
      diagnostics.teardown       :=
        (valid => True, capture_failed => True, others => <>);
      return;
    end if;

    -- An exception does not prove that a partially completed native release
    -- is safe to repeat. The owner must contain the unknown release outcome.
    attempts := 1;
    begin
      Guiyom.Display.shutdown (instance.all);
      completed := True;
    exception
      when error : others =>
        failures := 1;
        -- Diagnostic delivery is best effort, not a second failure owner.
        -- Both exception formatting and the logger are inside this handler;
        -- neither may bypass live native capture or authorize another attempt.
        declare
          message : String(1 .. 768);
          last    : Natural := 0;
          procedure append (value : String; maximum : Natural) is
            count : constant Natural := Natural'Min
              (maximum, Natural'Min(value'Length, message'Length - last));
          begin
            if count > 0 then
              message(last + 1 .. last + count) :=
                value(value'First .. value'First + count - 1);
              last := last + count;
            end if;
          end append;
        begin
          append("Guiyom.Display_Factory: shutdown failed; release unknown: ", 96);
          append(Ada.Exceptions.Exception_Name(error), 128);
          append(": ", 2);
          append(Ada.Exceptions.Exception_Message(error), 512);
          Clair.Log.error(message(1 .. last));
        exception
          when others => null;
        end;
    end;

    begin
      diagnostics := Guiyom.Display.capture_release_diagnostics (instance.all);
    exception
      when others =>
        diagnostics          := (capture_failed => True, others => <>);
        diagnostics.teardown :=
          (valid => True, capture_failed => True, others => <>);
    end;
    diagnostics.teardown.valid              := True;
    diagnostics.teardown.teardown_completed :=
      diagnostics.teardown.teardown_completed or else completed;
    diagnostics.teardown.teardown_had_failure :=
      diagnostics.teardown.teardown_had_failure or else failures > 0;
    diagnostics.teardown.shutdown_attempt_count         := attempts;
    diagnostics.teardown.shutdown_failure_count         := failures;
    diagnostics.teardown.factory_shutdown_attempt_count := attempts;
    diagnostics.teardown.factory_shutdown_failure_count := failures;
    if completed then
      outcome := Release_Prepared;
    end if;
  end shutdown_and_capture;

  function from_provider (provider : Guiyom.Display_Provider.Provider_Access)
  return Factory_Access is
  begin
    if provider = null or else
       not (provider.all in Factory'class)
    then
      return null;
    end if;

    return Factory_Access(provider);
  end from_provider;

end Guiyom.Display_Factory;
