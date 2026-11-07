-- ============================================================================
-- guiyom-widget-radio_button-managed_groups.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Radio_Button.Managed_Groups is

  function create return Group_Access;

  function retain (group_ref : Group_Access) return Group_Access;

  procedure release (group_ref : in out Group_Access);

end Guiyom.Widget.Radio_Button.Managed_Groups;
