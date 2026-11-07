-- ============================================================================
-- tests-text_field.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Containers;
with Ada.Strings.Unbounded;
with Cim.C.Text;
with Interfaces;
with Interfaces.C;
with Interfaces.C.Strings;

with Clair.Event_Loop;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Text_Input;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Text_Field;
with Guiyom.Widget.Focus;
with Guiyom.Widget.Text_Field.Tester;
with Guiyom.Widget.Window;

package body Tests.Text_Field is

  use type Ada.Containers.Count_Type;
  use type Guiyom.Coord;
  use type Clair.Status.Code;
  use type Guiyom.Widget.Text_Field.Text_Field_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Text_Input.Offset;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Cim.C.Text.Status;
  use type Interfaces.C.Strings.chars_ptr;

  function byte_character (value : Natural) return Character is
  begin
    return Character'val (value);
  end byte_character;

  procedure require_ok
    (status  : Clair.Status.Code;
     message : String) is
  begin
    if status /= Clair.Status.OK then
      raise Program_Error with message;
    end if;
  end require_ok;

  function scroll_offset_for_test
    (self : in out Guiyom.Widget.Text_Field.Object) return Guiyom.Coord
  is
    cursor_index     : Natural;
    selection_anchor : Natural;
    cursor_offset    : Guiyom.Coord;
    scroll_offset    : Guiyom.Coord;
  begin
    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (self, cursor_index, selection_anchor, cursor_offset, scroll_offset);
    return scroll_offset;
  end scroll_offset_for_test;

  procedure test_generated_text_requires_live_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf     : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    euro : constant String :=
      [1 => byte_character (16#E2#),
       2 => byte_character (16#82#),
       3 => byte_character (16#AC#)];

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("seed");

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Text_Field.Tester.accept_generated_text_for_test
         (tf.all, "A"),
       "Generated text must be rejected before editor activation.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "seed",
       "Rejected generated text must not mutate the editor.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, focus_in'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Text_Field.Tester.accept_generated_text_for_test
         (tf.all, "A"),
       "Generated text must be admitted by the active exact editor.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Text_Field.Tester.accept_generated_text_for_test
         (tf.all, euro),
       "Generated UTF-8 text must preserve a complete Unicode scalar.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "seedA" & euro,
       "Accepted generated text must commit in exact delivery order.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_Out, focus_out'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Widget.Text_Field.Tester.accept_generated_text_for_test
         (tf.all, "B"),
       "Generated text must be rejected after activation closes.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "seedA" & euro,
       "Late generated text must not retarget or mutate the old editor.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_generated_text_requires_live_focus;

  procedure test_text_field_auto_scroll_math_and_causality
    (reporter : in out Clair.Test.Reporter.Context)
  is
    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    win       : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    tf        : Guiyom.Widget.Text_Field.Text_Field_Access;

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;

    ev_focus : aliased constant Guiyom.Events.Event
             := (kind => Guiyom.Events.Focus_In, others => <>);
    ev_char  : aliased Guiyom.Events.Event
             := (kind => Guiyom.Events.Key_Press, others => <>);
    status   : Clair.Status.Code;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
      end if;

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "text field event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(400),
                 height => Guiyom.Extent(300)),
              title               => "Scroll Test");
    tf := Guiyom.Widget.Text_Field.create ("");
    win.add_child (Guiyom.Widget.Widget_Access(tf));

    win.set_visible (True);

    -- Force a narrow viewport to trigger horizontal overflow.
    tf.arrange ((x => 0, y => 0, width => 100, height => 40));

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus'access);

    ev_char.key.source_key :=
      (model_id => Guiyom.Events.X11_SOURCE_KEY_MODEL_V1, value => 0);
    ev_char.key.logical_key :=
      (standard => Guiyom.Events.No_Standard_Key,
       model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
       value    => 97,
       coverage => Guiyom.Events.Complete);
    ev_char.key.modifiers := (others => <>);

    for i in 1 .. 50 loop
      Guiyom.Widget.Object'class(tf.all).dispatch_event
        (Guiyom.Events.Key_Press, ev_char'access);
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       scroll_offset_for_test (tf.all) > 0,
       "Scroll offset must track the overflowed cursor.");
    Clair.Test.Reporter.pass
      (reporter,
       "Auto-scroll triggers properly on text overflow.");

    ev_char.key.logical_key :=
      (standard => Guiyom.Events.Standard_Home,
       model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
       value    => 16#FF50#,
       coverage => Guiyom.Events.Complete);
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Key_Press, ev_char'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       scroll_offset_for_test (tf.all) = 0,
       "Scroll offset must reset to origin upon KEY_HOME.");
    Clair.Test.Reporter.pass
      (reporter,
       "Auto-scroll resets to origin on HOME key.");

    ev_char.key.logical_key :=
      (standard => Guiyom.Events.Standard_End,
       model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
       value    => 16#FF57#,
       coverage => Guiyom.Events.Complete);
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Key_Press, ev_char'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       scroll_offset_for_test (tf.all) > 0,
       "Scroll offset must track back to the end of text.");
    Clair.Test.Reporter.pass
      (reporter,
       "Auto-scroll seeks back to the end of string.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_text_field_auto_scroll_math_and_causality;

  procedure test_unicode_contracts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    data : constant String :=
      ['A',
       byte_character (16#C2#),
       byte_character (16#80#),
       byte_character (16#E2#),
       byte_character (16#82#),
       byte_character (16#AC#),
       byte_character (16#F0#),
       byte_character (16#90#),
       byte_character (16#80#),
       byte_character (16#80#)];
    malformed : constant String :=
      [byte_character (16#C2#), 'A'];
    hangul : constant String :=
      [byte_character (16#EA#),
       byte_character (16#B0#),
       byte_character (16#80#)];

    main_loop : aliased Clair.Event_Loop.Context;
    session   : aliased Guiyom.Session.Context;
    win       : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    tf        : Guiyom.Widget.Text_Field.Text_Field_Access := null;

    main_loop_initialized : Boolean := False;
    session_initialized   : Boolean := False;
    cleanup_completed     : Boolean := False;
    rejected              : Boolean;
    status                : Clair.Status.Code;
    ev                    : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press, others => <>);
    cursor_index     : Natural;
    selection_anchor : Natural;
    cursor_offset    : Guiyom.Coord;
    scroll_offset    : Guiyom.Coord;

    procedure expect_constraint_error
      (operation : not null access procedure;
       message   : String) is
    begin
      rejected := False;
      begin
        operation.all;
      exception
        when Constraint_Error =>
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true (reporter, rejected, message);
    end expect_constraint_error;

    procedure create_invalid
    is
      invalid_tf : Guiyom.Widget.Text_Field.Text_Field_Access;
      invalid_widget : Guiyom.Widget.Widget_Access;
    begin
      invalid_tf     := Guiyom.Widget.Text_Field.create (malformed);
      invalid_widget := Guiyom.Widget.Widget_Access(invalid_tf);
      Guiyom.Widget.destroy (invalid_widget);
    end create_invalid;

    procedure set_invalid_text is
    begin
      tf.set_text (malformed);
    end set_invalid_text;

    procedure set_invalid_placeholder is
    begin
      tf.set_placeholder_text (malformed);
    end set_invalid_placeholder;

    procedure commit_invalid is
    begin
      tf.commit_text (malformed);
    end commit_invalid;

    procedure update_invalid_preedit is
    begin
      tf.update_preedit (malformed, 0);
    end update_invalid_preedit;

    procedure update_out_of_range_preedit is
    begin
      tf.update_preedit (hangul, 2);
    end update_out_of_range_preedit;

    procedure assert_cursor
      (expected : Natural;
       message  : String) is
    begin
      Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
        (tf.all,
         cursor_index,
         selection_anchor,
         cursor_offset,
         scroll_offset);
      Clair.Test.Assertions.assert_equal_natural
        (reporter, cursor_index, expected, message & " cursor");
      Clair.Test.Assertions.assert_equal_natural
        (reporter, selection_anchor, expected, message & " anchor");
    end assert_cursor;

    procedure press (key : Guiyom.Events.Standard_Key) is
    begin
      ev.key :=
        (logical_key => (standard => key, others => <>),
         others      => <>);
      Guiyom.Widget.Object'class(tf.all).dispatch_event
        (Guiyom.Events.Key_Press, ev'access);
    end press;

    procedure cleanup is
    begin
      if cleanup_completed then
        return;
      end if;

      cleanup_completed := True;

      if not win.is_null then
        Guiyom.Widget.Window.destroy (win);
        tf := null;
      end if;

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;

      if main_loop_initialized then
        declare
          finalize_status : constant Clair.Status.Code :=
            Clair.Event_Loop.finalize (main_loop);
          pragma unreferenced (finalize_status);
        begin
          null;
        end;
        main_loop_initialized := False;
      end if;
    end cleanup;
  begin
    expect_constraint_error
      (create_invalid'access, "create rejects malformed UTF-8");

    status := Clair.Event_Loop.initialize (main_loop);
    require_ok (status, "Unicode text field event loop initialize failed");
    main_loop_initialized := True;

    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    win := Guiyom.Widget.Window.create
             (context             => session'unchecked_access,
              initial_client_size =>
                (width  => Guiyom.Extent(400),
                 height => Guiyom.Extent(300)),
              title               => "Unicode Test");
    tf := Guiyom.Widget.Text_Field.create (data);
    win.add_child (Guiyom.Widget.Widget_Access(tf));
    win.set_visible (True);

    assert_cursor (10, "initial");
    press (Guiyom.Events.Standard_Left);
    assert_cursor (6, "left over four-byte scalar");
    press (Guiyom.Events.Standard_Left);
    assert_cursor (3, "left over three-byte scalar");
    press (Guiyom.Events.Standard_Left);
    assert_cursor (1, "left over two-byte scalar");
    press (Guiyom.Events.Standard_Left);
    assert_cursor (0, "left over ASCII");

    press (Guiyom.Events.Standard_Right);
    assert_cursor (1, "right over ASCII");
    press (Guiyom.Events.Standard_Right);
    assert_cursor (3, "right over two-byte scalar");
    press (Guiyom.Events.Standard_Right);
    assert_cursor (6, "right over three-byte scalar");
    press (Guiyom.Events.Standard_Right);
    assert_cursor (10, "right over four-byte scalar");

    tf.update_preedit (hangul, 1);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_cursor_byte_offset_for_test
         (tf.all),
       3,
       "CIM character cursor becomes a UTF-8 byte offset");

    tf.clear_preedit;
    tf.set_text ("abc");
    tf.set_placeholder_text ("hint");

    expect_constraint_error
      (set_invalid_text'access, "set_text rejects malformed UTF-8");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "abc", "set_text preserves prior text");

    expect_constraint_error
      (set_invalid_placeholder'access,
       "set_placeholder_text rejects malformed UTF-8");
    Clair.Test.Assertions.assert_true
      (reporter,
       tf.get_placeholder_text = "hint",
       "set_placeholder_text preserves prior text");

    Guiyom.Widget.Text_Field.Tester.select_all_for_test (tf.all);
    expect_constraint_error
      (commit_invalid'access, "commit_text rejects malformed UTF-8");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "abc", "commit_text preserves selection text");

    expect_constraint_error
      (update_invalid_preedit'access,
       "update_preedit rejects malformed UTF-8");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "abc", "invalid preedit preserves text");

    expect_constraint_error
      (update_out_of_range_preedit'access,
       "update_preedit rejects an out-of-range character cursor");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_cursor_byte_offset_for_test
         (tf.all),
       0,
       "rejected preedit preserves cursor state");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_unicode_contracts;

  procedure test_focus_generation_prevents_native_retarget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    captured : Guiyom.Widget.Widget_Access := null;
    focus : Guiyom.Widget.Focus.Context;
    first_generation : Guiyom.Widget.Focus.Focus_Generation;
    second_generation : Guiyom.Widget.Focus.Focus_Generation;

    procedure cleanup is
    begin
      focus.clear;
      if captured /= null then
        Guiyom.Widget.release_live (captured);
        captured := null;
      end if;
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf     := Guiyom.Widget.Text_Field.create ("abc");
    widget := Guiyom.Widget.Widget_Access(tf);
    focus.request_focus (widget);
    focus.capture_focused_widget (captured, first_generation);
    Clair.Test.Assertions.assert_true
      (reporter, captured = widget and then
       first_generation /= Guiyom.Widget.Focus.NO_GENERATION,
       "Focused target capture must publish a nonzero generation.");
    Guiyom.Widget.release_live (captured);
    captured := null;

    focus.clear;
    focus.request_focus (widget);
    focus.capture_focused_widget (captured, second_generation);
    Clair.Test.Assertions.assert_true
      (reporter, captured = widget and then
       second_generation /= first_generation,
       "Refocusing the same Widget must advance exact-target generation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_focus_generation_prevents_native_retarget;

  procedure test_native_text_transactions_require_current_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    snapshot : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    text_status : Guiyom.Text_Input.Status;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    ev_focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("abc");
    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Activation,
       "Native text capture must reject an unfocused editor.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "Native text capture must admit the currently focused editor.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.text_start = 0 and then snapshot.document_extent = 3,
       "Text_Field snapshots must describe the complete global buffer.");

    transaction.expected_revision             := snapshot.revision;
    transaction.activation_epoch              := snapshot.activation_epoch;
    transaction.selection                     := snapshot.selection;
    transaction.composition.active            := True;
    transaction.composition.replacement_range :=
      (snapshot.selection.focus_offset, snapshot.selection.focus_offset);
    transaction.composition.text :=
      Ada.Strings.Unbounded.to_unbounded_string ("x");
    transaction.composition.selection :=
      (anchor_offset => 1, focus_offset => 1);
    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "Native text transaction must apply to its focused activation.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_Out, ev_focus_out'access);
    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Activation,
       "Native text capture must close immediately after focus-out.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_text_for_test (tf.all) = "",
       "Focus-out must clear any composition left after provider " &
       "deactivation.");
    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Activation,
       "Native text mutation must reject an old focus activation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_native_text_transactions_require_current_focus;

  procedure test_atomic_text_transactions
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf                  : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget              : Guiyom.Widget.Widget_Access := null;
    text_status         : Guiyom.Text_Input.Status;
    before_snapshot     : Guiyom.Text_Input.Snapshot;
    after_snapshot      : Guiyom.Text_Input.Snapshot;
    transaction           : Guiyom.Text_Input.Transaction;
    stale_transaction     : Guiyom.Text_Input.Transaction;
    invalid_transaction   : Guiyom.Text_Input.Transaction;
    scalar_transaction    : Guiyom.Text_Input.Transaction;
    unversioned_transaction : Guiyom.Text_Input.Transaction;
    bounded_transaction   : Guiyom.Text_Input.Transaction;
    invalid_utf8_transaction : Guiyom.Text_Input.Transaction;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    ev_focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    hangul : constant String :=
      [byte_character (16#EA#),
       byte_character (16#B0#),
       byte_character (16#80#)];
    malformed : constant String :=
      [byte_character (16#C2#), 'A'];
    replace_start    : Natural;
    replace_end      : Natural;
    selection_anchor : Natural;
    cursor_offset    : Natural;

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("abcdef");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);

    tf.capture_text_snapshot (before_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied,
       "Focused editor must publish a text snapshot.");
    Clair.Test.Assertions.assert_true
      (reporter,
       before_snapshot.activation_epoch /= Guiyom.Text_Input.NO_ACTIVATION,
       "Focused editor must have a nonzero activation epoch.");

    unversioned_transaction.activation_epoch :=
      before_snapshot.activation_epoch;
    unversioned_transaction.selection := before_snapshot.selection;
    tf.apply_text_transaction (unversioned_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Stale_Revision,
       "Range-bearing transactions require a nonzero editor revision.");

    bounded_transaction.expected_revision := before_snapshot.revision;
    bounded_transaction.activation_epoch  := before_snapshot.activation_epoch;
    bounded_transaction.selection         := before_snapshot.selection;
    for i in 1 .. Guiyom.Text_Input.MAX_TRANSACTION_EDITS + 1 loop
      bounded_transaction.edits.append
        (Guiyom.Text_Input.Edit'
           (target      => (start_offset => 0, end_offset => 0),
            replacement => Ada.Strings.Unbounded.Null_Unbounded_String));
    end loop;
    tf.apply_text_transaction (bounded_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Limit_Exceeded,
       "Transaction edit count must be bounded before editor mutation.");

    invalid_utf8_transaction.expected_revision := before_snapshot.revision;
    invalid_utf8_transaction.activation_epoch  :=
      before_snapshot.activation_epoch;
    invalid_utf8_transaction.selection := before_snapshot.selection;
    invalid_utf8_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 0),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string (malformed)));
    tf.apply_text_transaction (invalid_utf8_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Invalid_UTF8,
       "Malformed UTF-8 transaction payload must be rejected.");
    Clair.Test.Assertions.assert_true
      (reporter,
       tf.get_text = "abcdef",
       "Rejected transaction shape must preserve committed text.");

    transaction.expected_revision := before_snapshot.revision;
    transaction.activation_epoch  := before_snapshot.activation_epoch;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 1, end_offset => 3),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string ("XY")));
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 6, end_offset => 6),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string ("!")));
    transaction.selection                     :=
      (anchor_offset => 7, focus_offset => 7);
    transaction.composition.active            := True;
    transaction.composition.replacement_range :=
      (start_offset => 1, end_offset => 3);
    transaction.composition.selection :=
      (anchor_offset => 3, focus_offset => 3);
    transaction.composition.text :=
      Ada.Strings.Unbounded.to_unbounded_string (hangul);
    transaction.composition.attributes.append
      (Guiyom.Text_Input.Presentation'
         (kind         => Guiyom.Text_Input.Underline,
          start_offset => 0,
          end_offset   => 3));

    tf.apply_text_transaction (transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied,
       "Valid ordered text transaction must apply atomically.");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "aXYdef!",
       "Ordered replacements must use each preceding edit result.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_text_for_test (tf.all) = hangul,
       "Composition text must remain separate from committed text.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_attribute_count_for_test
         (tf.all),
       1,
       "Composition presentation attributes must be retained.");

    Guiyom.Widget.Text_Field.Tester.capture_preedit_range_for_test
      (tf.all,
       replace_start,
       replace_end,
       selection_anchor,
       cursor_offset);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, replace_start, 1, "composition replacement start");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, replace_end, 3, "composition replacement end");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, selection_anchor, 3, "composition selection anchor");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, cursor_offset, 3, "composition cursor byte offset");

    tf.capture_text_snapshot (after_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "Applied transaction must leave a capturable snapshot.");
    Clair.Test.Assertions.assert_true
      (reporter,
       after_snapshot.revision = before_snapshot.revision + 1,
       "One accepted transaction must advance revision exactly once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Strings.Unbounded.to_string (after_snapshot.text) = "aXYdef!",
       "Snapshot text must exclude composition text.");
    Clair.Test.Assertions.assert_true
      (reporter, not after_snapshot.multiline and then
       after_snapshot.composition.active and then
       after_snapshot.composition.replacement_range.start_offset = 1 and then
       after_snapshot.composition.replacement_range.end_offset = 3 and then
       Ada.Strings.Unbounded.To_String (after_snapshot.composition.text) =
         Ada.Strings.Unbounded.To_String (transaction.composition.text) and then
       after_snapshot.composition.attributes.Length = 1,
       "Snapshot must own the separately revisioned composition observation.");

    stale_transaction.expected_revision := before_snapshot.revision;
    stale_transaction.activation_epoch  := after_snapshot.activation_epoch;
    stale_transaction.selection         := after_snapshot.selection;
    tf.apply_text_transaction (stale_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Revision,
       "Old snapshot revision must reject the complete transaction.");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "aXYdef!",
       "Stale revision must not publish partial text changes.");

    invalid_transaction.expected_revision := after_snapshot.revision;
    invalid_transaction.activation_epoch  := after_snapshot.activation_epoch;
    invalid_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 1),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string ("Z")));
    invalid_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 99, end_offset => 99),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string ("Q")));
    invalid_transaction.selection := after_snapshot.selection;
    tf.apply_text_transaction (invalid_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Invalid_Range,
       "Invalid later edit must reject the complete ordered transaction.");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "aXYdef!",
       "Rejected transaction must not publish an earlier valid edit.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_Out, ev_focus_out'access);
    stale_transaction.expected_revision := after_snapshot.revision;
    stale_transaction.activation_epoch  := after_snapshot.activation_epoch;
    tf.apply_text_transaction (stale_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Activation,
       "Closed focus activation must reject late text work.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.clear_preedit;
    tf.set_text ("A" & hangul & "B");
    tf.capture_text_snapshot (before_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied,
       "scalar-boundary setup must produce an active snapshot.");

    scalar_transaction.expected_revision := before_snapshot.revision;
    scalar_transaction.activation_epoch  := before_snapshot.activation_epoch;
    scalar_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 2, end_offset => 2),
          replacement =>
            Ada.Strings.Unbounded.to_unbounded_string ("X")));
    scalar_transaction.selection := before_snapshot.selection;
    tf.apply_text_transaction (scalar_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Invalid_Range,
       "UTF-8 continuation-byte range must be rejected.");
    Clair.Test.Assertions.assert_true
      (reporter, tf.get_text = "A" & hangul & "B",
       "Invalid scalar boundary must preserve committed text.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_atomic_text_transactions;

  procedure test_committed_transaction_survives_refresh_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf                  : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget              : Guiyom.Widget.Widget_Access := null;
    before              : Guiyom.Text_Input.Snapshot;
    after               : Guiyom.Text_Input.Snapshot;
    transaction         : Guiyom.Text_Input.Transaction;
    repaint_transaction : Guiyom.Text_Input.Transaction;
    text_status         : Guiyom.Text_Input.Status;
    raised              : Boolean := False;
    refresh_pending     : Boolean := False;
    failure_reported    : Boolean := False;
    batch               : Guiyom.Render_Commands.Batch;
    ev_focus_in         : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("abc");
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.capture_text_snapshot (before, text_status);

    transaction.expected_revision := before.revision;
    transaction.activation_epoch  := before.activation_epoch;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 3, end_offset => 3),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("X")));
    transaction.selection := (anchor_offset => 4, focus_offset => 4);

    Guiyom.Widget.Text_Field.Tester
      .fail_next_text_refresh_after_commit_for_test (tf.all);
    begin
      Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
        (tf.all, transaction, text_status);
    exception
      when Program_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter, not raised,
       "A post-commit derived refresh failure must not reject the " &
       "transaction.");
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "A committed transaction must retain Applied after refresh failure.");

    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, refresh_pending, failure_reported);
    Clair.Test.Assertions.assert_true
      (reporter, refresh_pending and then failure_reported,
       "Failed derived work must remain an owned diagnosed retry obligation.");

    tf.capture_text_snapshot (after, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       Ada.Strings.Unbounded.to_string (after.text) = "abcX" and then
       after.revision = before.revision + 1 and then
       after.selection.anchor_offset = 4 and then
       after.selection.focus_offset = 4,
       "The logical text commit must remain complete and observable.");

    Guiyom.Widget.Object'class(tf.all).draw (batch);
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, refresh_pending, failure_reported);
    Clair.Test.Assertions.assert_true
      (reporter, not refresh_pending and then not failure_reported,
       "A later draw opportunity must settle the refresh obligation.");

    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Stale_Revision,
       "Retrying the already committed transaction must not duplicate text.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "abcX",
       "Rejected same-revision retry must preserve the single logical commit.");

    tf.capture_text_snapshot (after, text_status);
    repaint_transaction.expected_revision := after.revision;
    repaint_transaction.activation_epoch  := after.activation_epoch;
    repaint_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 4, end_offset => 4),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("Y")));
    repaint_transaction.selection :=
      (anchor_offset => 5, focus_offset => 5);

    Guiyom.Widget.Text_Field.Tester
      .fail_next_text_repaint_after_commit_for_test (tf.all);
    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, repaint_transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "A repaint-publication failure must not reverse a committed mutation.");
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, refresh_pending, failure_reported);
    Clair.Test.Assertions.assert_true
      (reporter, refresh_pending and then failure_reported,
       "Failed repaint publication must retain the owned refresh obligation.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "abcXY",
       "Repaint failure must preserve exactly one second logical commit.");

    Guiyom.Widget.Object'class(tf.all).draw (batch);
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, refresh_pending, failure_reported);
    Clair.Test.Assertions.assert_true
      (reporter, not refresh_pending and then not failure_reported,
       "A later draw must also settle a failed repaint publication.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_committed_transaction_survives_refresh_failure;

  procedure test_failed_refresh_coalesces_newer_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget      : Guiyom.Widget.Widget_Access := null;
    before      : Guiyom.Text_Input.Snapshot;
    middle      : Guiyom.Text_Input.Snapshot;
    after       : Guiyom.Text_Input.Snapshot;
    failed      : Guiyom.Text_Input.Transaction;
    newer       : Guiyom.Text_Input.Transaction;
    text_status : Guiyom.Text_Input.Status;
    pending     : Boolean := False;
    reported    : Boolean := False;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("a");
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.capture_text_snapshot (before, text_status);

    failed.expected_revision := before.revision;
    failed.activation_epoch  := before.activation_epoch;
    failed.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 1),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("b")));
    failed.selection := (anchor_offset => 1, focus_offset => 1);

    Guiyom.Widget.Text_Field.Tester
      .fail_next_text_refresh_after_commit_for_test (tf.all);
    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, failed, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "The first logical commit must survive its derived refresh failure.");
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, pending, reported);
    Clair.Test.Assertions.assert_true
      (reporter, pending and then reported,
       "The failed first refresh must remain owned before the newer commit.");

    tf.capture_text_snapshot (middle, text_status);
    newer.expected_revision := middle.revision;
    newer.activation_epoch  := middle.activation_epoch;
    newer.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 1),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("c")));
    newer.selection := (anchor_offset => 1, focus_offset => 1);
    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, newer, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "A newer transaction must not be blocked by an older refresh failure.");

    tf.capture_text_snapshot (after, text_status);
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, pending, reported);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       Ada.Strings.Unbounded.to_string (after.text) = "c" and then
       after.revision = before.revision + 2 and then
       not pending and then not reported,
       "The newer commit must subsume and settle the older refresh " &
       "obligation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_failed_refresh_coalesces_newer_commit;

  procedure test_committed_refresh_long_run
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ITERATIONS  : constant Positive := 10_000;
    tf          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget      : Guiyom.Widget.Widget_Access := null;
    initial     : Guiyom.Text_Input.Snapshot;
    final       : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    text_status : Guiyom.Text_Input.Status;
    all_applied : Boolean := True;
    pending     : Boolean := False;
    reported    : Boolean := False;
    batch       : Guiyom.Render_Commands.Batch;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("a");
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.capture_text_snapshot (initial, text_status);

    transaction.activation_epoch := initial.activation_epoch;
    transaction.selection := (anchor_offset => 1, focus_offset => 1);
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 1),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("b")));

    for iteration in 1 .. ITERATIONS loop
      transaction.expected_revision :=
        initial.revision + Guiyom.Text_Input.Revision(iteration - 1);
      transaction.edits(1).replacement :=
        Ada.Strings.Unbounded.to_unbounded_string
          ((if iteration mod 2 = 0 then "a" else "b"));

      if iteration mod 997 = 0 then
        Guiyom.Widget.Text_Field.Tester
          .fail_next_text_refresh_after_commit_for_test (tf.all);
      elsif iteration mod 1_499 = 0 then
        Guiyom.Widget.Text_Field.Tester
          .fail_next_text_repaint_after_commit_for_test (tf.all);
      end if;

      Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
        (tf.all, transaction, text_status);
      if text_status /= Guiyom.Text_Input.Applied then
        all_applied := False;
        exit;
      end if;

      Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
        (tf.all, pending, reported);
      if pending then
        Guiyom.Widget.Object'class(tf.all).draw (batch);
      end if;
    end loop;

    tf.capture_text_snapshot (final, text_status);
    Guiyom.Widget.Text_Field.Tester.capture_text_refresh_state_for_test
      (tf.all, pending, reported);
    Clair.Test.Assertions.assert_true
      (reporter, all_applied,
       "Every long-run transaction must remain Applied across injected " &
       "faults.");
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       final.revision = initial.revision +
         Guiyom.Text_Input.Revision(ITERATIONS) and then
       Ada.Strings.Unbounded.to_string (final.text) = "a",
       "Long-run commits must advance exactly once and converge to final " &
       "text.");
    Clair.Test.Assertions.assert_true
      (reporter, not pending and then not reported,
       "Long-run recovery must leave no stale refresh or diagnostic " &
       "ownership.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_committed_refresh_long_run;

  procedure test_transaction_staging_releases_LCBS_and_revalidates_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CHUNK_BYTES : constant Positive :=
      Positive
        (Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES /
         Guiyom.Text_Input.Offset(Guiyom.Text_Input.MAX_TRANSACTION_EDITS));

    protected type Result_Box is
      procedure finish
        (value     : Guiyom.Text_Input.Status;
         did_raise : Boolean);
      entry wait_until_finished
        (value     : out Guiyom.Text_Input.Status;
         did_raise : out Boolean);
    private
      finished     : Boolean := False;
      saved_value  : Guiyom.Text_Input.Status :=
        Guiyom.Text_Input.Stale_Activation;
      saved_raised : Boolean := False;
    end Result_Box;

    protected body Result_Box is
      procedure finish
        (value     : Guiyom.Text_Input.Status;
         did_raise : Boolean) is
      begin
        saved_value  := value;
        saved_raised := did_raise;
        finished     := True;
      end finish;

      entry wait_until_finished
        (value     : out Guiyom.Text_Input.Status;
         did_raise : out Boolean) when finished is
      begin
        value     := saved_value;
        did_raise := saved_raised;
      end wait_until_finished;
    end Result_Box;

    task type Transaction_Worker
      (target    : not null access Guiyom.Widget.Text_Field.Object;
       operation : not null access Guiyom.Text_Input.Transaction;
       result    : not null access Result_Box);

    task body Transaction_Worker is
      worker_status : Guiyom.Text_Input.Status;
    begin
      begin
        Guiyom.Widget.Text_Field.Tester
          .apply_native_text_transaction_for_test
            (target.all, operation.all, worker_status);
        result.finish (worker_status, False);
      exception
        when others =>
          result.finish (Guiyom.Text_Input.Stale_Activation, True);
      end;
    end Transaction_Worker;

    tf          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget      : Guiyom.Widget.Widget_Access := null;
    initial                : Guiyom.Text_Input.Snapshot;
    final                  : Guiyom.Text_Input.Snapshot;
    after_activation_race  : Guiyom.Text_Input.Snapshot;
    transaction            : aliased Guiyom.Text_Input.Transaction;
    activation_transaction : aliased Guiyom.Text_Input.Transaction;
    text_status            : Guiyom.Text_Input.Status;
    chunk       : constant Ada.Strings.Unbounded.Unbounded_String :=
      Ada.Strings.Unbounded."*" (CHUNK_BYTES, 'x');
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    ev_focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        Guiyom.Widget.Text_Field.Tester
          .resume_text_transaction_staging_for_test (tf.all);
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create;
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.capture_text_snapshot (initial, text_status);

    transaction.expected_revision := initial.revision;
    transaction.activation_epoch  := initial.activation_epoch;
    for edit_index in 0 .. Guiyom.Text_Input.MAX_TRANSACTION_EDITS - 1 loop
      declare
        offset : constant Guiyom.Text_Input.Offset :=
          Guiyom.Text_Input.Offset(edit_index * CHUNK_BYTES);
      begin
        transaction.edits.append
          (Guiyom.Text_Input.Edit'
             (target      => (start_offset => offset, end_offset => offset),
              replacement => chunk));
      end;
    end loop;
    transaction.selection :=
      (anchor_offset => Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES,
       focus_offset  => Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES);

    Guiyom.Widget.Text_Field.Tester
      .pause_next_text_transaction_staging_for_test (tf.all);

    declare
      worker_result : aliased Result_Box;

      worker : Transaction_Worker
        (target    => tf,
         operation => transaction'access,
         result    => worker_result'access);
      reached_staging : Boolean := False;
      probe_completed : Boolean := False;
      worker_completed : Boolean := False;
      worker_raised    : Boolean := False;
      worker_status    : Guiyom.Text_Input.Status :=
        Guiyom.Text_Input.Stale_Activation;
    begin
      reached_staging := Guiyom.Widget.Text_Field.Tester
        .wait_for_text_transaction_staging_pause_for_test
          (tf.all, timeout_secs => 2.0);

      if reached_staging then
        declare
          probe_result : aliased Result_Box;

          task Probe;
          task body Probe is
            snapshot : Guiyom.Text_Input.Snapshot;
            status   : Guiyom.Text_Input.Status;
          begin
            begin
              Guiyom.Widget.Text_Field.Tester
                .capture_native_text_snapshot_for_test
                  (tf.all, snapshot, status);
              probe_result.finish (status, False);
            exception
              when others =>
                probe_result.finish
                  (Guiyom.Text_Input.Stale_Activation, True);
            end;
          end Probe;

          probe_status : Guiyom.Text_Input.Status :=
            Guiyom.Text_Input.Stale_Activation;
          probe_raised : Boolean := False;
        begin
          select
            probe_result.wait_until_finished (probe_status, probe_raised);
            probe_completed :=
              not probe_raised and then
              probe_status = Guiyom.Text_Input.Applied;
          or
            delay 1.0;
            probe_completed := False;
          end select;

          if probe_completed then
            -- This semantic mutation occurs while the old maximum-budget
            -- transaction is paused between its LCBS snapshot and publication.
            tf.set_text ("newer");
          end if;
        end;
      end if;

      Guiyom.Widget.Text_Field.Tester
        .resume_text_transaction_staging_for_test (tf.all);

      select
        worker_result.wait_until_finished (worker_status, worker_raised);
        worker_completed := True;
      or
        delay 10.0;
        worker_completed := False;
      end select;

      if not worker_completed then
        abort worker;
      end if;

      Clair.Test.Assertions.assert_true
        (reporter, reached_staging,
         "Maximum-budget transaction must reach the staging seam.");
      Clair.Test.Assertions.assert_true
        (reporter, probe_completed,
         "A concurrent snapshot must acquire LCBS while candidate staging is " &
         "paused outside the Widget boundary.");
      Clair.Test.Assertions.assert_true
        (reporter, worker_completed and then not worker_raised,
         "Maximum-budget staging must complete without an internal failure.");
      Clair.Test.Assertions.assert_true
        (reporter, worker_status = Guiyom.Text_Input.Stale_Revision,
         "Exact revision revalidation must reject a candidate staged from " &
         "superseded text.");
    exception
      when others =>
        Guiyom.Widget.Text_Field.Tester
          .resume_text_transaction_staging_for_test (tf.all);
        abort worker;
        raise;
    end;

    tf.capture_text_snapshot (final, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       Ada.Strings.Unbounded.to_string (final.text) = "newer" and then
       final.revision = initial.revision + 1,
       "Rejected stale candidate must not overwrite the intervening commit.");

    -- Reuse the same seam to prove that a focus cycle which replaces the exact
    -- activation also invalidates a fully staged transaction, even when focus
    -- is live again by the time publication is attempted.
    activation_transaction.expected_revision := final.revision;
    activation_transaction.activation_epoch  := final.activation_epoch;
    activation_transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 5),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("stale")));
    activation_transaction.selection :=
      (anchor_offset => 5, focus_offset => 5);

    Guiyom.Widget.Text_Field.Tester
      .pause_next_text_transaction_staging_for_test (tf.all);

    declare
      worker_result : aliased Result_Box;
      worker : Transaction_Worker
        (target    => tf,
         operation => activation_transaction'access,
         result    => worker_result'access);
      reached_staging  : Boolean := False;
      worker_completed : Boolean := False;
      worker_raised    : Boolean := False;
      worker_status    : Guiyom.Text_Input.Status :=
        Guiyom.Text_Input.Stale_Activation;
    begin
      reached_staging := Guiyom.Widget.Text_Field.Tester
        .wait_for_text_transaction_staging_pause_for_test
          (tf.all, timeout_secs => 2.0);

      if reached_staging then
        Guiyom.Widget.Object'class(tf.all).dispatch_event
          (Guiyom.Events.Focus_Out, ev_focus_out'access);
        Guiyom.Widget.Object'class(tf.all).dispatch_event
          (Guiyom.Events.Focus_In, ev_focus_in'access);
      end if;

      Guiyom.Widget.Text_Field.Tester
        .resume_text_transaction_staging_for_test (tf.all);

      select
        worker_result.wait_until_finished (worker_status, worker_raised);
        worker_completed := True;
      or
        delay 5.0;
        worker_completed := False;
      end select;

      if not worker_completed then
        abort worker;
      end if;

      Clair.Test.Assertions.assert_true
        (reporter, reached_staging,
         "Activation-race transaction must reach the staging seam.");
      Clair.Test.Assertions.assert_true
        (reporter, worker_completed and then not worker_raised,
         "Activation-race staging must complete without internal failure.");
      Clair.Test.Assertions.assert_true
        (reporter, worker_status = Guiyom.Text_Input.Stale_Activation,
         "Exact activation revalidation must reject a candidate staged " &
         "before focus authority was replaced.");
    exception
      when others =>
        Guiyom.Widget.Text_Field.Tester
          .resume_text_transaction_staging_for_test (tf.all);
        abort worker;
        raise;
    end;

    tf.capture_text_snapshot (after_activation_race, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       Ada.Strings.Unbounded.to_string (after_activation_race.text) =
         "newer" and then
       after_activation_race.revision = final.revision and then
       after_activation_race.activation_epoch /= final.activation_epoch,
       "Activation-race rejection must preserve text/revision while " &
       "publishing the new focus epoch.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_transaction_staging_releases_LCBS_and_revalidates_revision;

  procedure test_maximum_text_transaction_staging_applies
    (reporter : in out Clair.Test.Reporter.Context)
  is
    CHUNK_BYTES : constant Positive :=
      Positive
        (Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES /
         Guiyom.Text_Input.Offset(Guiyom.Text_Input.MAX_TRANSACTION_EDITS));
    tf          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget      : Guiyom.Widget.Widget_Access := null;
    before      : Guiyom.Text_Input.Snapshot;
    after       : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    text_status : Guiyom.Text_Input.Status;
    chunk       : constant Ada.Strings.Unbounded.Unbounded_String :=
      Ada.Strings.Unbounded."*" (CHUNK_BYTES, 'z');
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create;
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    tf.capture_text_snapshot (before, text_status);

    transaction.expected_revision := before.revision;
    transaction.activation_epoch  := before.activation_epoch;
    for edit_index in 0 .. Guiyom.Text_Input.MAX_TRANSACTION_EDITS - 1 loop
      declare
        offset : constant Guiyom.Text_Input.Offset :=
          Guiyom.Text_Input.Offset(edit_index * CHUNK_BYTES);
      begin
        transaction.edits.append
          (Guiyom.Text_Input.Edit'
             (target      => (start_offset => offset, end_offset => offset),
              replacement => chunk));
      end;
    end loop;
    transaction.selection :=
      (anchor_offset => Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES,
       focus_offset  => Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES);

    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "The maximum 64-edit / 1 MiB transaction must remain admissible.");

    tf.capture_text_snapshot (after, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       Ada.Strings.Unbounded.length (after.text) =
         Natural(Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES) and then
       after.revision = before.revision + 1 and then
       after.selection.anchor_offset =
         Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES and then
       after.selection.focus_offset =
         Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES,
       "Maximum staging must publish exactly one complete bounded commit.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Ada.Strings.Unbounded.element (after.text, 1) = 'z' and then
       Ada.Strings.Unbounded.element
         (after.text, Ada.Strings.Unbounded.length (after.text)) = 'z',
       "Maximum staging must preserve the first and last replacement bytes.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_maximum_text_transaction_staging_applies;

  procedure test_snapshot_global_mapping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    snapshot : Guiyom.Text_Input.Snapshot;
    mapped   : Guiyom.Text_Input.Offset := 0;
    base     : constant Guiyom.Text_Input.Offset := (2 ** 32) + 17;
    extent   : constant Guiyom.Text_Input.Offset := base + 1_000;
    hangul   : constant String :=
      [byte_character (16#EA#),
       byte_character (16#B0#),
       byte_character (16#80#)];
  begin
    snapshot.text := Ada.Strings.Unbounded.to_unbounded_string ("abc");
    snapshot.text_start      := base;
    snapshot.document_extent := extent;
    snapshot.selection :=
      (anchor_offset => 7, focus_offset => base + 2);

    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "A bounded snapshot must permit a global anchor outside its window.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Input.snapshot_local_offset
         (snapshot, snapshot.selection.focus_offset, mapped) and then
       mapped = 2,
       "A global focus above 4 GiB must map to its bounded local position.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Text_Input.snapshot_local_offset
         (snapshot, snapshot.selection.anchor_offset, mapped) and then
       mapped = 0,
       "A large selection anchor outside the window must remain global.");
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Input.snapshot_global_offset (snapshot, 3, mapped) and then
       mapped = base + 3,
       "A bounded local window end must map to the global document domain.");
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.document_extent > base + 3,
       "Snapshot extent must distinguish a truncated suffix from document end.");

    snapshot.document_extent := base + 2;
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "A snapshot window must not extend beyond the committed document.");

    snapshot.document_extent := extent;
    snapshot.selection.focus_offset := base + 4;
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "The active focus must remain inside the bounded surrounding window.");

    snapshot.selection.focus_offset  := base + 2;
    snapshot.selection.anchor_offset := extent + 1;
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "Global selection endpoints must not exceed document extent.");

    snapshot.text := Ada.Strings.Unbounded.to_unbounded_string ("A" & hangul);
    snapshot.text_start      := base;
    snapshot.document_extent := base + 4;
    snapshot.selection :=
      (anchor_offset => base, focus_offset => base + 2);
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "Snapshot focus must not point into a UTF-8 continuation byte.");

    snapshot.selection.focus_offset := base;
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Text_Input.snapshot_mapping_valid (snapshot) and then
       not Guiyom.Text_Input.snapshot_global_offset (snapshot, 2, mapped),
       "Local/global helpers must reject continuation-byte positions.");

    snapshot.text := Ada.Strings.Unbounded.to_unbounded_string ("abc");
    snapshot.text_start := Guiyom.Text_Input.Offset'Last - 1;
    snapshot.document_extent := Guiyom.Text_Input.Offset'Last;
    snapshot.selection :=
      (anchor_offset => Guiyom.Text_Input.Offset'Last - 1,
       focus_offset  => Guiyom.Text_Input.Offset'Last - 1);
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "Snapshot mapping must reject a globally overflowing window.");
  end test_snapshot_global_mapping;

  procedure test_revision_exhaustion_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf          : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget      : Guiyom.Widget.Widget_Access := null;
    before      : Guiyom.Text_Input.Snapshot;
    after       : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    status      : Guiyom.Text_Input.Status;
    old_activation : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    observed_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    observed_activation : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    observed_next_activation : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    focus_failed : Boolean := False;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    ev_focus_out : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access (tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("abc");
    Guiyom.Widget.Object'class (tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, before, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.Text_Input.Applied,
       "Revision exhaustion fixture must begin with a live snapshot.");
    old_activation := before.activation_epoch;

    Guiyom.Widget.Text_Field.Tester.set_editor_revision_for_test
      (tf.all, Guiyom.Text_Input.Revision'Last);
    transaction.expected_revision := Guiyom.Text_Input.Revision'Last;
    transaction.activation_epoch  := old_activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => 0, end_offset => 1),
          replacement => Ada.Strings.Unbounded.to_unbounded_string ("X")));
    transaction.selection := (anchor_offset => 1, focus_offset => 1);

    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.Text_Input.Limit_Exceeded,
       "An exhausted revision domain must reject an IME mutation explicitly.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "abc",
       "Revision exhaustion must reject before committed text mutation.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_text_for_test (tf.all), "",
       "Revision exhaustion must not publish partial preedit state.");

    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, after, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.Text_Input.Limit_Exceeded,
       "An exhausted activation must not issue unusable snapshot authority.");

    Guiyom.Widget.Object'class (tf.all).dispatch_event
      (Guiyom.Events.Focus_Out, ev_focus_out'access);
    Guiyom.Widget.Object'class (tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);
    Guiyom.Widget.Text_Field.Tester.capture_native_text_snapshot_for_test
      (tf.all, after, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Applied and then
       after.revision = Guiyom.Text_Input.INITIAL_REVISION and then
       after.activation_epoch /= old_activation,
       "Only a new activation may restart an exhausted revision sequence.");

    Guiyom.Widget.Text_Field.Tester.apply_native_text_transaction_for_test
      (tf.all, transaction, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Guiyom.Text_Input.Stale_Activation,
       "An old activation must remain stale after revision sequence restart.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "abc",
       "A stale pre-exhaustion transaction must not mutate the new activation.");

    Guiyom.Widget.Object'class (tf.all).dispatch_event
      (Guiyom.Events.Focus_Out, ev_focus_out'access);
    Guiyom.Widget.Text_Field.Tester.set_editor_revision_for_test
      (tf.all, Guiyom.Text_Input.Revision'Last);
    Guiyom.Widget.Text_Field.Tester.set_next_activation_epoch_for_test
      (tf.all, Guiyom.Text_Input.Activation_Epoch'Last);
    begin
      Guiyom.Widget.Object'class (tf.all).dispatch_event
        (Guiyom.Events.Focus_In, ev_focus_in'access);
    exception
      when Program_Error =>
        focus_failed := True;
    end;
    Guiyom.Widget.Text_Field.Tester.capture_input_authority_for_test
      (tf.all, observed_revision, observed_activation,
       observed_next_activation);
    Clair.Test.Assertions.assert_true
      (reporter,
       focus_failed and then
       observed_revision = Guiyom.Text_Input.Revision'Last and then
       observed_activation = Guiyom.Text_Input.NO_ACTIVATION and then
       observed_next_activation = Guiyom.Text_Input.Activation_Epoch'Last,
       "Activation exhaustion must not partially publish restarted authority.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_revision_exhaustion_is_atomic;

  procedure test_cim_text_adapter
    (reporter : in out Clair.Test.Reporter.Context)
  is
    tf      : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    status  : Cim.C.Text.Status;
    snapshot : aliased Cim.C.Text.Snapshot :=
      (text             =>
         (data => Interfaces.C.Strings.Null_Ptr, len => 0),
       text_start       => 0,
       document_extent  => 0,
       revision         => Cim.C.Text.NO_REVISION,
       activation_epoch => Cim.C.Text.NO_ACTIVATION,
       selection        => (anchor_offset => 0, focus_offset => 0));
    replacement : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.Null_Ptr;
    oversized_replacement : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.Null_Ptr;
    preedit : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.Null_Ptr;
    edits : aliased Cim.C.Text.Edit_Array (0 .. 0);
    attributes : aliased Cim.C.Text.Presentation_Array (0 .. 0);
    transaction          : aliased Cim.C.Text.Transaction;
    batch                : Guiyom.Render_Commands.Batch;
    invalid_transaction  : aliased Cim.C.Text.Transaction;
    oversized_transaction : aliased Cim.C.Text.Transaction;
    ev_focus_in : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);

    procedure cleanup is
    begin
      if replacement /= Interfaces.C.Strings.Null_Ptr then
        Interfaces.C.Strings.Free (replacement);
      end if;
      if oversized_replacement /= Interfaces.C.Strings.Null_Ptr then
        Interfaces.C.Strings.Free (oversized_replacement);
      end if;
      if preedit /= Interfaces.C.Strings.Null_Ptr then
        Interfaces.C.Strings.Free (preedit);
      end if;
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("abc");
    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Focus_In, ev_focus_in'access);

    Guiyom.Widget.Text_Field.Tester.capture_cim_text_snapshot_for_test
      (tf.all, snapshot'unchecked_access, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Cim.C.Text.Ok,
       "Cim adapter must capture an active revisioned snapshot.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Interfaces.C.Strings.Value
         (snapshot.text.data, Interfaces.C.size_t(snapshot.text.len)),
       "abc",
       "Cim snapshot must expose committed UTF-8 bytes.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.text_start = 0 and then snapshot.document_extent = 3,
       "Cim snapshot must preserve the global Text_Input mapping.");

    replacement := Interfaces.C.Strings.New_String ("XYZJUNK");
    preedit     := Interfaces.C.Strings.New_String ("PREJUNK");
    edits(0)    :=
      (target      => (start_offset => 1, end_offset => 2),
       replacement => (data => replacement, len => 3));
    attributes(0) :=
      (kind         => Cim.C.Text.Underline,
       start_offset => 0,
       end_offset   => 3);
    transaction :=
      (expected_revision => snapshot.revision,
       activation_epoch  => snapshot.activation_epoch,
       edits             => edits(0)'unchecked_access,
       edits_len         => 1,
       selection         => (anchor_offset => 4, focus_offset => 4),
       composition       =>
         (state             => Cim.C.Text.Active_Composition,
          attributes_len    => 1,
          replacement_range => (start_offset => 4, end_offset => 4),
          selection         => (anchor_offset => 3, focus_offset => 3),
          text              => (data => preedit, len => 3),
          attributes        => attributes(0)'unchecked_access));

    Guiyom.Widget.Text_Field.Tester
      .fail_next_text_refresh_after_commit_for_test (tf.all);
    Guiyom.Widget.Text_Field.Tester.apply_cim_text_transaction_for_test
      (tf.all, transaction'unchecked_access, status);
    Interfaces.C.Strings.Free (replacement);
    replacement := Interfaces.C.Strings.Null_Ptr;
    Interfaces.C.Strings.Free (preedit);
    preedit := Interfaces.C.Strings.Null_Ptr;

    Clair.Test.Assertions.assert_true
      (reporter, status = Cim.C.Text.Ok,
       "Committed Cim transaction must remain Ok after refresh failure.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "aXYZc",
       "Cim adapter must honor explicit slice length, not NUL termination.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_text_for_test (tf.all),
       "PRE",
       "Cim adapter must retain an owned composition copy after callback.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Text_Field.Tester.preedit_attribute_count_for_test
         (tf.all),
       1,
       "Cim adapter must retain copied presentation attributes.");

    Guiyom.Widget.Object'class(tf.all).draw (batch);

    Guiyom.Widget.Text_Field.Tester.capture_cim_text_snapshot_for_test
      (tf.all, snapshot'unchecked_access, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Cim.C.Text.Ok,
       "Cim adapter must capture the post-transaction snapshot.");
    Clair.Test.Assertions.assert_equal_string
      (reporter,
       Interfaces.C.Strings.Value
         (snapshot.text.data, Interfaces.C.size_t(snapshot.text.len)),
       "aXYZc",
       "Cim snapshot must exclude active composition text.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.text_start = 0 and then snapshot.document_extent = 5,
       "Post-transaction Cim snapshot must preserve global extent.");

    invalid_transaction :=
      (expected_revision => snapshot.revision,
       activation_epoch  => snapshot.activation_epoch,
       edits             => null,
       edits_len         => 1,
       selection         => snapshot.selection,
       composition       =>
         (state             => Cim.C.Text.No_Composition,
          attributes_len    => 0,
          replacement_range => (start_offset => 0, end_offset => 0),
          selection         => (anchor_offset => 0, focus_offset => 0),
          text              =>
            (data => Interfaces.C.Strings.Null_Ptr, len => 0),
          attributes        => null));
    Guiyom.Widget.Text_Field.Tester.apply_cim_text_transaction_for_test
      (tf.all, invalid_transaction'unchecked_access, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Cim.C.Text.Invalid_Argument,
       "Cim transaction with a nonzero count and null array must fail.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "aXYZc",
       "Rejected borrowed transaction must not mutate committed text.");

    oversized_replacement := Interfaces.C.Strings.New_String ("x");
    edits(0)              :=
      (target      => (start_offset => 0, end_offset => 0),
       replacement =>
         (data => oversized_replacement,
          len  => Cim.C.Text.MAX_TRANSACTION_TEXT_BYTES + 1));
    oversized_transaction :=
      (expected_revision => snapshot.revision,
       activation_epoch  => snapshot.activation_epoch,
       edits             => edits(0)'unchecked_access,
       edits_len         => 1,
       selection         => snapshot.selection,
       composition       =>
         (state             => Cim.C.Text.No_Composition,
          attributes_len    => 0,
          replacement_range => (start_offset => 0, end_offset => 0),
          selection         => (anchor_offset => 0, focus_offset => 0),
          text              =>
            (data => Interfaces.C.Strings.Null_Ptr, len => 0),
          attributes        => null));
    Guiyom.Widget.Text_Field.Tester.apply_cim_text_transaction_for_test
      (tf.all, oversized_transaction'unchecked_access, status);
    Interfaces.C.Strings.Free (oversized_replacement);
    oversized_replacement := Interfaces.C.Strings.Null_Ptr;
    Clair.Test.Assertions.assert_true
      (reporter, status = Cim.C.Text.Limit_Exceeded,
       "Oversized borrowed slice must fail before payload copying.");
    Clair.Test.Assertions.assert_equal_string
      (reporter, tf.get_text, "aXYZc",
       "Oversized borrowed slice must not mutate committed text.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_cim_text_adapter;

  procedure test_pointer_hit_uses_direct_typography_query
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    factory  : Guiyom.Text_Layout_Factory.Factory_Access := null;
    tf       : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget   : Guiyom.Widget.Widget_Access := null;
    acquired : Boolean := False;
    emoji : constant String :=
      [byte_character (16#F0#), byte_character (16#9F#),
       byte_character (16#98#), byte_character (16#80#)];
    cursor_index     : Natural;
    selection_anchor : Natural;
    cursor_offset    : Guiyom.Coord;
    scroll_offset    : Guiyom.Coord;
    press : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 4096, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;

      if acquired and then provider /= null then
        declare
          status : constant Clair.Status.Code := provider.release;
        begin
          acquired := False;
          if status /= Clair.Status.OK then
            raise Program_Error with
              "reference text layout provider release failed";
          end if;
        end;
      end if;
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    provider := Guiyom.Text_Layout.Reference_Provider.get_provider;
    factory  := Guiyom.Text_Layout.Reference_Provider.get_factory;
    require_ok
      (provider.acquire, "reference text layout provider acquire failed");
    acquired := True;

    tf := Guiyom.Widget.Text_Field.create ("A" & emoji, factory);
    tf.arrange ((x => 0, y => 0, width => 128, height => 32));
    tf.on_button_press (press'access);

    Guiyom.Widget.Text_Field.Tester.capture_cursor_state_for_test
      (tf.all, cursor_index, selection_anchor, cursor_offset, scroll_offset);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, cursor_index, 5,
       "Text_Field pointer placement must map the direct UTF-16 hit to UTF-8.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, selection_anchor, 5,
       "Direct pointer placement must collapse selection at the mapped position.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pointer_hit_uses_direct_typography_query;

  procedure test_supplementary_cursor_geometry_range
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String :=
      [byte_character (16#F0#),
       byte_character (16#9F#),
       byte_character (16#98#),
       byte_character (16#80#)];
    tf : Guiyom.Widget.Text_Field.Text_Field_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    available : Boolean;
    start_idx : Natural;
    end_idx : Natural;
    is_at_end : Boolean;
    left : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key  =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Left, others => <>),
          others => <>),
       others => <>);

    procedure cleanup is
    begin
      if tf /= null then
        widget := Guiyom.Widget.Widget_Access(tf);
        Guiyom.Widget.destroy (widget);
        tf := null;
      end if;
    end cleanup;
  begin
    tf := Guiyom.Widget.Text_Field.create ("A" & emoji);

    Guiyom.Widget.Text_Field.Tester.capture_cursor_geometry_query_for_test
      (tf.all, available, start_idx, end_idx, is_at_end);
    Clair.Test.Assertions.assert_true
      (reporter, available and then is_at_end,
       "Supplementary end caret must have a geometry query.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, start_idx, 1,
       "End caret query must begin at the supplementary scalar boundary.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, end_idx, 3,
       "End caret query must include the complete UTF-16 surrogate pair.");

    Guiyom.Widget.Object'class(tf.all).dispatch_event
      (Guiyom.Events.Key_Press, left'access);
    Guiyom.Widget.Text_Field.Tester.capture_cursor_geometry_query_for_test
      (tf.all, available, start_idx, end_idx, is_at_end);
    Clair.Test.Assertions.assert_true
      (reporter, available and then not is_at_end,
       "Caret before a supplementary scalar must have a geometry query.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, start_idx, 1,
       "Leading supplementary caret query must start at the caret boundary.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, end_idx, 3,
       "Leading supplementary caret query must span the full scalar.");

    tf.set_text ("A");
    tf.update_preedit (emoji, 1);
    Guiyom.Widget.Text_Field.Tester.capture_cursor_geometry_query_for_test
      (tf.all, available, start_idx, end_idx, is_at_end);
    Clair.Test.Assertions.assert_true
      (reporter, available and then is_at_end,
       "Supplementary preedit end caret must have a geometry query.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, start_idx, 1,
       "Preedit caret query must begin at the supplementary scalar boundary.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, end_idx, 3,
       "Preedit caret query must include the complete surrogate pair.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_supplementary_cursor_geometry_range;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field generated text requires exact live focus",
       test_generated_text_requires_live_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Focus generation prevents native text retarget",
       test_focus_generation_prevents_native_retarget'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field native transactions require current focus",
       test_native_text_transactions_require_current_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field atomic text transaction contracts",
       test_atomic_text_transactions'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Committed text transaction survives presentation refresh failure",
       test_committed_transaction_survives_refresh_failure'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed text refresh coalesces to the newer commit",
       test_failed_refresh_coalesces_newer_commit'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Committed text refresh survives 10,000 transaction cycles",
       test_committed_refresh_long_run'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Maximum text transaction staging releases LCBS and revalidates",
       test_transaction_staging_releases_LCBS_and_revalidates_revision'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Maximum text transaction staging commits the full budget",
       test_maximum_text_transaction_staging_applies'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text input bounded snapshot global mapping",
       test_snapshot_global_mapping'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text input revision exhaustion remains atomic",
       test_revision_exhaustion_is_atomic'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field Cim borrowed text adapter contracts",
       test_cim_text_adapter'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pointer placement uses direct Typography hit testing",
       test_pointer_hit_uses_direct_typography_query'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Supplementary scalar caret geometry uses complete UTF-16 ranges",
       test_supplementary_cursor_geometry_range'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field auto-scroll math and causality verification",
       test_text_field_auto_scroll_math_and_causality'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Field Unicode contracts",
       test_unicode_contracts'access);
  end run;

end Tests.Text_Field;
