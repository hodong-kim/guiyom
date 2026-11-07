-- ============================================================================
-- guiyom-widget-frame-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Frame.Tester is
  -- Test-only reentrant staging callback, using the existing resource refresh
  -- hook rather than a production fault-injection flag.
  function create_attachment_probe
    (frame : not null Guiyom.Widget.Widget_Access;
     competitor : not null Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access;
end Guiyom.Widget.Frame.Tester;
