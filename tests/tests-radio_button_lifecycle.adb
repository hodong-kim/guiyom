-- ============================================================================
-- tests-radio_button_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Interfaces.C;
with Guiyom.C;
with Guiyom.Widget_Address_Testing;
with Guiyom.Widget;
with Guiyom.Widget.Radio_Button;
with Guiyom.Widget.Radio_Button.Managed_Groups;
with Guiyom.Widget.Radio_Button.Tester;

package body Tests.Radio_Button_Lifecycle is

  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Radio_Button.Group_Access;

  procedure destroy_radio
    (button : in out Guiyom.Widget.Radio_Button.Radio_Button_Access)
  is
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(button);
  begin
    if widget /= null then
      Guiyom.Widget.destroy (widget);
      button := null;
    end if;
  end destroy_radio;

  procedure test_managed_group_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Groups renames Guiyom.Widget.Radio_Button.Managed_Groups;
    package Tester renames Guiyom.Widget.Radio_Button.Tester;

    group : Guiyom.Widget.Radio_Button.Group_Access := Groups.create;
    extra : Guiyom.Widget.Radio_Button.Group_Access := null;
    first : Guiyom.Widget.Radio_Button.Radio_Button_Access := null;
    second : Guiyom.Widget.Radio_Button.Radio_Button_Access := null;

    procedure cleanup is
    begin
      destroy_radio (first);
      destroy_radio (second);
      if extra /= null then
        Groups.release (extra);
      end if;
      if group /= null then
        Groups.release (group);
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Tester.managed_reference_count (group) = 1 and then
       Tester.member_count (group) = 0,
       "A managed Radio_Button group starts with one caller reference.");

    first := Guiyom.Widget.Radio_Button.create ("First", group);
    second := Guiyom.Widget.Radio_Button.create ("Second", group);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tester.managed_reference_count (group) = 3 and then
       Tester.member_count (group) = 2,
       "Each grouped Radio_Button must retain one managed group reference.");

    extra := Groups.retain (group);
    Groups.release (group);
    Clair.Test.Assertions.assert_true
      (reporter,
       group = null and then
       Tester.managed_reference_count (extra) = 3 and then
       Tester.member_count (extra) = 2,
       "Caller release must not invalidate a group retained by its buttons.");

    first.on_clicked;
    second.on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter,
       not first.is_checked and then second.is_checked,
       "Managed groups must preserve single-selection behavior.");

    destroy_radio (first);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tester.managed_reference_count (extra) = 2 and then
       Tester.member_count (extra) = 1,
       "Destroying a Radio_Button must detach and release its group " &
       "reference.");

    second.set_checked (False);
    second.on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter, second.is_checked,
       "Selection after peer destruction must not touch stale group members.");

    destroy_radio (second);
    Clair.Test.Assertions.assert_true
      (reporter,
       Tester.managed_reference_count (extra) = 1 and then
       Tester.member_count (extra) = 0,
       "The last Radio_Button must leave only the caller-owned group " &
       "reference.");

    Groups.release (extra);
    Clair.Test.Assertions.assert_true
      (reporter, extra = null,
       "The final managed group release must consume the caller handle.");

    declare
      local_group : aliased Guiyom.Widget.Radio_Button.Group;
      local_button : Guiyom.Widget.Radio_Button.Radio_Button_Access :=
        Guiyom.Widget.Radio_Button.create
          ("Local", local_group'unchecked_access);
    begin
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Tester.member_count (local_group'unchecked_access), 1,
         "Caller-owned Ada groups must retain their existing storage model.");
      destroy_radio (local_button);
      Clair.Test.Assertions.assert_equal_natural
        (reporter, Tester.member_count (local_group'unchecked_access), 0,
         "Destroying a button must detach from caller-owned Ada groups.");
    end;
  exception
    when others =>
      cleanup;
      raise;
  end test_managed_group_lifetime;

  procedure test_direct_selection_preserves_group_exclusivity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Groups renames Guiyom.Widget.Radio_Button.Managed_Groups;

    group : Guiyom.Widget.Radio_Button.Group_Access := Groups.create;
    other_group : Guiyom.Widget.Radio_Button.Group_Access := Groups.create;
    first : Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create ("First", group);
    second : Guiyom.Widget.Radio_Button.Radio_Button_Access :=
      Guiyom.Widget.Radio_Button.create ("Second", group);

    procedure cleanup is
    begin
      destroy_radio (first);
      destroy_radio (second);
      if group /= null then
        Groups.release (group);
      end if;
      if other_group /= null then
        Groups.release (other_group);
      end if;
    exception
      when others =>
        null;
    end cleanup;
  begin
    first.set_checked (True);
    Clair.Test.Assertions.assert_true
      (reporter,
       first.is_checked and then not second.is_checked,
       "Direct Radio_Button selection must select exactly that group member.");

    Guiyom.C.widget_toggle_set_checked
      (Guiyom.C.Widget
         (Guiyom.Widget_Address_Testing.to_address
            (Guiyom.Widget.Widget_Access(second))),
       Interfaces.C.C_bool(True));
    Clair.Test.Assertions.assert_true
      (reporter,
       not first.is_checked and then second.is_checked,
       "C Toggle_Base dispatch must preserve Radio group exclusivity.");

    first.set_checked (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not first.is_checked and then second.is_checked,
       "Clearing an unselected Radio_Button must not disturb the selected peer.");

    second.set_checked (False);
    Clair.Test.Assertions.assert_true
      (reporter,
       not first.is_checked and then not second.is_checked,
       "Explicit Radio_Button clearing may leave a group with no selection.");

    first.on_clicked;
    first.on_clicked;
    Clair.Test.Assertions.assert_true
      (reporter,
       first.is_checked and then not second.is_checked,
       "Activation and direct state mutation must share the same Radio " &
       "selection contract.");

    declare
      rejected : Boolean := False;
    begin
      begin
        first.set_group (other_group);
      exception
        when Program_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter,
         rejected and then first.is_checked and then
         Guiyom.Widget.Radio_Button.Tester.member_count (group) = 2 and then
         Guiyom.Widget.Radio_Button.Tester.member_count (other_group) = 0,
         "A selected Radio_Button must be cleared before group reassignment.");
    end;

    first.set_checked (False);
    first.set_group (other_group);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Radio_Button.Tester.member_count (group) = 1 and then
       Guiyom.Widget.Radio_Button.Tester.member_count (other_group) = 1,
       "An unselected Radio_Button may move groups without carrying selection.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_direct_selection_preserves_group_exclusivity;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Radio_Button managed group lifetime and membership",
       test_managed_group_lifetime'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Radio_Button direct selection preserves group exclusivity",
       test_direct_selection_preserves_group_exclusivity'access);
  end run;

end Tests.Radio_Button_Lifecycle;
