-- ============================================================================
-- guiyom-widget-radio_button-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Radio_Button.Tester is

  function member_count (group_ref : Group_Access) return Natural
  is
    result : Natural := 0;
  begin
    if group_ref = null then
      return 0;
    end if;

    group_ref.mutex.lock;
    begin
      result := Natural(group_ref.buttons.length);
    exception
      when others =>
        group_ref.mutex.unlock;
        raise;
    end;
    group_ref.mutex.unlock;
    return result;
  end member_count;

  function managed_reference_count (group_ref : Group_Access) return Natural
  is
    result : Natural := 0;
  begin
    if group_ref = null then
      return 0;
    end if;

    group_ref.mutex.lock;
    begin
      if not group_ref.managed_lifetime then
        raise Program_Error with
          "managed reference count requires a managed Radio_Button group";
      end if;
      result := group_ref.reference_count;
    exception
      when others =>
        group_ref.mutex.unlock;
        raise;
    end;
    group_ref.mutex.unlock;
    return result;
  end managed_reference_count;

end Guiyom.Widget.Radio_Button.Tester;
