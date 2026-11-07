-- ============================================================================
-- guiyom-widget_address_testing.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;
limited with Guiyom.Widget;

package Guiyom.Widget_Address_Testing is

  function to_widget (address : System.Address)
  return access Guiyom.Widget.Object'class;

  function to_address (widget : access Guiyom.Widget.Object'class)
  return System.Address;

end Guiyom.Widget_Address_Testing;
