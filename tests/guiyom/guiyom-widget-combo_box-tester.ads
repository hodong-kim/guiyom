-- ============================================================================
-- guiyom-widget-combo_box-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Label;
with Guiyom.Widget.List_View;

package Guiyom.Widget.Combo_Box.Tester is

  procedure capture_label_for_test
    (self  : in out Object'class;
     label : out Guiyom.Widget.Label.Label_Access);

  function create_popup_adapter_probe_for_test (self : in out Object'class)
    return Guiyom.Widget.List_View.List_View_Access;

  function popup_adapter_item_count_for_test (self : in out Object'class)
  return Natural;

  function create_popup_adapter_widget_for_test (self : in out Object'class)
  return Guiyom.Widget.Widget_Access;

  procedure bind_popup_adapter_widget_for_test
    (self   : in out Object'class;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  -- The returned actual List owns one independent live retain, including
  -- while hidden during preparation. Caller releases it with release_live.
  function retain_popup_list_for_test (self : in out Object'Class)
    return Guiyom.Widget.Widget_Access;
  function popup_rows_ready_for_test (self : in out Object'Class) return Boolean;

end Guiyom.Widget.Combo_Box.Tester;
