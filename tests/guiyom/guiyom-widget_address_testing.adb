-- ============================================================================
-- guiyom-widget_address_testing.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System.Address_To_Access_Conversions;
with Guiyom.Widget;

package body Guiyom.Widget_Address_Testing is

  use type System.Address;

  package Widget_Conversions is new
    System.Address_To_Access_Conversions (Guiyom.Widget.Object'class);

  function to_widget (address : System.Address)
  return access Guiyom.Widget.Object'class is
  begin
    if address = System.NULL_ADDRESS then
      return null;
    end if;
    return Widget_Conversions.to_pointer (address);
  end to_widget;

  function to_address (widget : access Guiyom.Widget.Object'class)
  return System.Address is
  begin
    if widget = null then
      return System.NULL_ADDRESS;
    end if;
    return Widget_Conversions.to_address
      (Widget_Conversions.Object_Pointer (widget));
  end to_address;

end Guiyom.Widget_Address_Testing;
