-- ============================================================================
-- guiyom-widget-radio_button-managed_groups.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Radio_Button.Managed_Groups is

  function create return Group_Access is
  begin
    return create_managed_group;
  end create;

  function retain (group_ref : Group_Access) return Group_Access is
  begin
    if group_ref = null then
      return null;
    end if;
    if not group_ref.managed_lifetime then
      raise Program_Error with
        "Radio_Button managed retain requires a managed group";
    end if;
    return retain_group_reference (group_ref);
  end retain;

  procedure release (group_ref : in out Group_Access) is
  begin
    if group_ref = null then
      return;
    end if;
    if not group_ref.managed_lifetime then
      raise Program_Error with
        "Radio_Button managed release requires a managed group";
    end if;
    release_group_reference (group_ref);
  end release;

end Guiyom.Widget.Radio_Button.Managed_Groups;
