-- ============================================================================
-- guiyom-widget-combo_box-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Combo_Box.Tester is

  procedure capture_label_for_test
    (self  : in out Object'class;
     label : out Guiyom.Widget.Label.Label_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      label := self.inner_label;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_label_for_test;

  function create_popup_adapter_probe_for_test (self : in out Object'class)
    return Guiyom.Widget.List_View.List_View_Access is
  begin
    return Guiyom.Widget.List_View.create
      (adapter => self.popup_adapter'unchecked_access);
  end create_popup_adapter_probe_for_test;

  function popup_adapter_item_count_for_test (self : in out Object'class)
  return Natural is
  begin
    return self.popup_adapter.get_item_count;
  end popup_adapter_item_count_for_test;

  function create_popup_adapter_widget_for_test (self : in out Object'class)
  return Guiyom.Widget.Widget_Access is
  begin
    return self.popup_adapter.create_widget;
  end create_popup_adapter_widget_for_test;

  procedure bind_popup_adapter_widget_for_test
    (self   : in out Object'class;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive) is
  begin
    self.popup_adapter.bind_widget (widget, index);
  end bind_popup_adapter_widget_for_test;

  function retain_popup_list_for_test (self : in out Object'Class)
    return Guiyom.Widget.Widget_Access
  is
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window (self'Unchecked_Access);
    popup, result : Guiyom.Widget.Widget_Access := null;
    state : Guiyom.Widget.Window.Presentation.Popup_Publication_State;
    token : Guiyom.Widget.Lock_Token;
  begin
    if window.is_null then return null; end if;
    Guiyom.Widget.Window.Presentation.retain_popup_if_owned_by
      (window, self'Unchecked_Access, popup, state);
    if popup = null then return null; end if;
    popup.acquire (token);
    begin
      for child of popup.children loop
        if child.all in Guiyom.Widget.List_View.Object'Class and then
          Guiyom.Widget.retain_live_locked (child, token)
        then
          result := child;
          exit;
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        Guiyom.Widget.release_live (popup);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.release_live (popup);
    return result;
  end retain_popup_list_for_test;

  function popup_rows_ready_for_test (self : in out Object'Class)
    return Boolean
  is
    list : constant Guiyom.Widget.Widget_Access :=
      retain_popup_list_for_test (self);
    ready : Boolean;
  begin
    if list = null then return False; end if;
    begin
      ready := list.is_visible;
    exception
      when others => Guiyom.Widget.release_live (list); raise;
    end;
    Guiyom.Widget.release_live (list);
    return ready;
  end popup_rows_ready_for_test;

end Guiyom.Widget.Combo_Box.Tester;
