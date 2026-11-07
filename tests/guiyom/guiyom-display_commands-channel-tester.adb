-- ============================================================================
-- guiyom-display_commands-channel-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Display_Commands.Channel.Tester is

  procedure fail_wakeup_creation_once (self : in out Relay) is
  begin
    self.fail_wakeup_creation_for_test := True;
  end fail_wakeup_creation_once;

  procedure fail_next_wakeup_signal (self : in out Relay) is
  begin
    self.fail_next_wakeup_signal_for_test := True;
  end fail_next_wakeup_signal;

  procedure fail_next_try_publish (self : in out Relay) is
  begin
    self.fail_next_try_publish_for_test := True;
  end fail_next_try_publish;

  procedure fail_next_resume_signal (self : in out Relay) is
  begin
    self.fail_next_resume_signal_for_test := True;
  end fail_next_resume_signal;

  function resume_notification_is_pending (self : Consumer) return Boolean is
    (self.resume_notification_pending);

  procedure invalidate_producer (self : in out Producer) is
  begin
    self.shared        := null;
    self.staging_token := 0;
  end invalidate_producer;

end Guiyom.Display_Commands.Channel.Tester;
