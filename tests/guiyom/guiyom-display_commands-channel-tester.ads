-- ============================================================================
-- guiyom-display_commands-channel-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Display_Commands.Channel.Tester is

  procedure fail_wakeup_creation_once (self : in out Relay);

  procedure fail_next_wakeup_signal (self : in out Relay);

  procedure fail_next_try_publish (self : in out Relay);

  procedure fail_next_resume_signal (self : in out Relay);

  -- Original consumer must be quiescent when inspected.
  function resume_notification_is_pending (self : Consumer) return Boolean;

  -- Invalidates only the producer endpoint for fault-injection tests.
  --
  -- The consumer endpoint and shared relay remain intact so the display
  -- backend task can continue to observe a valid channel.
  procedure invalidate_producer (self : in out Producer);

end Guiyom.Display_Commands.Channel.Tester;
