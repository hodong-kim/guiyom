-- ============================================================================
-- guiyom-display-present_slot.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Display.Present_Slot is

  -- Records a renderer-completed frame buffer for later presentation inside the
  -- display execution boundary.
  procedure commit_present_buffer
    (self         : in out Guiyom.Display.Context'class;
     handle       : Guiyom.Window_Handle;
     buffer_index : Guiyom.Frame_Index);

  -- Consumes pending presentation requests and performs native presentation
  -- from the display execution boundary.
  procedure process_pending_presents
    (self : in out Guiyom.Display.Context'class);

end Guiyom.Display.Present_Slot;
