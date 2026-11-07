-- ============================================================================
-- tests-text_editor.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Real_Time;
with Ada.Exceptions;
with Ada.Command_Line;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Cim;
with Cim.C.Text;
with Guiyom.Events;
with Guiyom.Render_Commands;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Render_Resources;
with Guiyom.Rendering_Profile;
with Guiyom.Rendering_Profile.Skia;
with Guiyom.Rendering_Profile.Skia.Test_Fixture;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Session_Internals;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session.Tester;
with Guiyom.Text_Document;
with Guiyom.Text_Document.Tester;
with Guiyom.Text_Input;
with Guiyom.Theme;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Text_Editor;
with Guiyom.Widget.Text_Editor.Tester;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Guiyom.Protocol.Window_Lifecycle;
with Interfaces;
with System;
with Interfaces.C.Strings;

package body Tests.Text_Editor is

  package UString renames Ada.Strings.Unbounded;
  package Document renames Guiyom.Text_Document;
  package Document_Tester renames Guiyom.Text_Document.Tester;
  package TE renames Guiyom.Widget.Text_Editor;
  package TE_Tester renames Guiyom.Widget.Text_Editor.Tester;
  package Reference_Provider renames Guiyom.Text_Layout.Reference_Provider;

  use type Ada.Real_Time.Time;
  use type Guiyom.Window_Identity;
  use type Guiyom.Events.Event_Type;
  use type Guiyom.Protocol.Window_Lifecycle.Registry_State;
  use type Clair.Status.Code;
  use type Ada.Exceptions.Exception_Id;
  use type Cim.C.Text.Status;
  use type Cim.CimInputModelId;
  use type Cim.CimInputModelValue;
  use type Cim.CimKeyEventType;
  use type Cim.CimObservationCoverage;
  use type Cim.CimStandardModifierMask;
  use type Document.Status;
  use type TE.Text_Editor_Access;
  use type TE.Viewport_Status;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Guiyom.Events.Standard_Modifier_Mask;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Text_Layout.Text_Affinity;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
  use type Interfaces.Unsigned_64;
  use type Interfaces.C.Strings.chars_ptr;
  use type Interfaces.Unsigned_8;
  use type Guiyom.Text_Input.Status;
  use type Guiyom.Text_Input.Selection;
  use type UString.Unbounded_String;
  use type TE_Tester.Projection_Kind_Array;
  use type TE_Tester.Projection_Offset_Array;

  type Viewport_Snapshot is record
    request_generation       : Interfaces.Unsigned_64 := 0;
    published_generation     : Interfaces.Unsigned_64 := 0;
    first_line_start         : Document.Offset := 0;
    vertical_residual        : Guiyom.Extent := 0;
    viewport_height          : Guiyom.Extent := 0;
    line_count               : Natural := 0;
    staged_bytes             : Document.Offset := 0;
    document_revision        : Document.Revision := Document.NO_REVISION;
    paragraph_resource_count : Natural := 0;
  end record;

  type Line_Snapshot is record
    line_start    : Document.Offset := 0;
    segment_start : Document.Offset := 0;
    segment_end   : Document.Offset := 0;
    y             : Guiyom.Coord := 0;
    height        : Guiyom.Extent := 0;
    valid         : Boolean := False;
  end record;

  type Input_Window_Snapshot is record
    request_generation   : Interfaces.Unsigned_64 := 0;
    published_generation : Interfaces.Unsigned_64 := 0;
    valid                : Boolean := False;
    text                 : UString.Unbounded_String;
    text_start           : Document.Offset := 0;
    document_extent      : Document.Offset := 0;
    anchor               : Document.Offset := 0;
    focus                : Document.Offset := 0;
    document_revision    : Document.Revision := Document.NO_REVISION;
  end record;

  type Caret_Snapshot is record
    request_generation   : Interfaces.Unsigned_64 := 0;
    published_generation : Interfaces.Unsigned_64 := 0;
    valid                : Boolean := False;
    position             : Document.Offset := 0;
    affinity             : Guiyom.Text_Layout.Text_Affinity :=
      Guiyom.Text_Layout.Downstream;
    x                    : Guiyom.Coord := 0;
    y                    : Guiyom.Coord := 0;
    height               : Guiyom.Extent := 0;
    document_revision    : Document.Revision := Document.NO_REVISION;
  end record;

  task type Viewport_Loader
    (target            : TE.Text_Editor_Access;
     first_line_start  : Document.Offset;
     vertical_residual : Guiyom.Extent)
  is
    entry await_result (result : out TE.Viewport_Status);
  end Viewport_Loader;

  task body Viewport_Loader is
    status : TE.Viewport_Status := TE.Not_Ready;
  begin
    target.set_viewport_anchor
      (first_line_start, vertical_residual, status);
    select
      accept await_result (result : out TE.Viewport_Status) do
        result := status;
      end await_result;
    or
      terminate;
    end select;
  end Viewport_Loader;

  task type Navigation_Loader
    (target : TE.Text_Editor_Access;
     lines  : Integer)
  is
    entry await_result (result : out TE.Viewport_Status);
  end Navigation_Loader;

  task body Navigation_Loader is
    status : TE.Viewport_Status := TE.Not_Ready;
  begin
    target.move_viewport_lines (lines, status);
    select
      accept await_result (result : out TE.Viewport_Status) do
        result := status;
      end await_result;
    or
      terminate;
    end select;
  end Navigation_Loader;

  task type Caret_Loader
    (target : TE.Text_Editor_Access;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord)
  is
    entry await_result (result : out TE.Viewport_Status);
  end Caret_Loader;

  task body Caret_Loader is
    status : TE.Viewport_Status := TE.Not_Ready;
  begin
    target.place_caret_at (x, y, status);
    select
      accept await_result (result : out TE.Viewport_Status) do
        result := status;
      end await_result;
    or
      terminate;
    end select;
  end Caret_Loader;

  protected type Blocking_Gate is
    procedure mark_entered;
    entry wait_release;
    procedure release_all;
    function entered_count return Natural;
  private
    entered  : Natural := 0;
    released : Boolean := False;
  end Blocking_Gate;

  protected body Blocking_Gate is
    procedure mark_entered is
    begin
      entered := entered + 1;
    end mark_entered;

    entry wait_release when released is
    begin
      null;
    end wait_release;

    procedure release_all is
    begin
      released := True;
    end release_all;

    function entered_count return Natural is (entered);
  end Blocking_Gate;

  type Blocking_Test_Work is new Guiyom.Session_Internals.Blocking_Work_Item with record
    gate : access Blocking_Gate := null;
  end record;

  overriding procedure run_blocking (self : in out Blocking_Test_Work) is
  begin
    if self.gate = null then
      raise Program_Error with "Text Editor blocking test work has no gate";
    end if;
    self.gate.mark_entered;
    self.gate.wait_release;
  end run_blocking;

  procedure Free_Blocking_Item is new Ada.Unchecked_Deallocation
    (Object => Guiyom.Session_Internals.Blocking_Work_Item'Class,
     Name   => Guiyom.Session_Internals.Blocking_Work_Item_Access);

  protected type Finalizer_State is
    procedure finish (failed : Boolean);
    function is_done return Boolean;
    function has_failed return Boolean;
  private
    done   : Boolean := False;
    failed : Boolean := False;
  end Finalizer_State;

  protected body Finalizer_State is
    procedure finish (failed : Boolean) is
    begin
      Finalizer_State.failed := failed;
      done := True;
    end finish;

    function is_done return Boolean is (done);
    function has_failed return Boolean is (failed);
  end Finalizer_State;

  task type Session_Finalizer
    (session : access Guiyom.Session.Context;
     state   : access Finalizer_State);

  task body Session_Finalizer is
  begin
    begin
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session.all);
      state.finish (False);
    exception
      when others =>
        state.finish (True);
    end;
  end Session_Finalizer;

  procedure occupy_blocking_workers
    (session : in out Guiyom.Session.Context;
     gate    : aliased in out Blocking_Gate)
  is
    item     : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean;
    status   : Clair.Status.Code;
  begin
    for index in 1 .. 2 loop
      pragma Unreferenced (index);
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session, item, accepted);
      if status /= Clair.Status.OK or else not accepted or else item /= null then
        if item /= null then
          Free_Blocking_Item (item);
        end if;
        raise Program_Error with
          "Text Editor test could not occupy Session blocking workers";
      end if;
    end loop;

    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when gate.entered_count = 2;
      delay 0.001;
    end loop;
    if gate.entered_count /= 2 then
      gate.release_all;
      raise Program_Error with
        "Text Editor test timed out occupying Session blocking workers";
    end if;
  exception
    when others =>
      if item /= null then
        Free_Blocking_Item (item);
      end if;
      gate.release_all;
      raise;
  end occupy_blocking_workers;

  procedure saturate_blocking_work
    (session : in out Guiyom.Session.Context;
     gate    : aliased in out Blocking_Gate;
     occupy  : Boolean := True)
  is
    item        : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted    : Boolean := False;
    saturated   : Boolean := False;
    status      : Clair.Status.Code;
  begin
    if occupy then
      occupy_blocking_workers (session, gate);
    end if;

    for attempt in 1 .. 64 loop
      pragma Unreferenced (attempt);
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session, item, accepted);
      if status /= Clair.Status.OK then
        if item /= null then
          Free_Blocking_Item (item);
        end if;
        gate.release_all;
        raise Program_Error with
          "Text Editor test blocking-work saturation returned failure";
      elsif not accepted then
        if item = null then
          gate.release_all;
          raise Program_Error with
            "Text Editor rejected blocking work lost caller ownership";
        end if;
        Free_Blocking_Item (item);
        saturated := True;
        exit;
      elsif item /= null then
        gate.release_all;
        raise Program_Error with
          "Text Editor accepted blocking work retained caller ownership";
      end if;
    end loop;

    if not saturated then
      gate.release_all;
      raise Program_Error with
        "Text Editor test could not saturate bounded Session blocking work";
    end if;
  exception
    when others =>
      if item /= null then
        Free_Blocking_Item (item);
      end if;
      gate.release_all;
      raise;
  end saturate_blocking_work;

  procedure capture
    (editor   : in out TE.Object;
     snapshot : out Viewport_Snapshot) is
  begin
    TE_Tester.snapshot_for_test
      (editor,
       snapshot.request_generation,
       snapshot.published_generation,
       snapshot.first_line_start,
       snapshot.vertical_residual,
       snapshot.viewport_height,
       snapshot.line_count,
       snapshot.staged_bytes,
       snapshot.document_revision,
       snapshot.paragraph_resource_count);
  end capture;

  procedure capture_line
    (editor : in out TE.Object;
     index  : Positive;
     item   : out Line_Snapshot) is
  begin
    TE_Tester.line_for_test
      (editor,
       index,
       item.line_start,
       item.segment_start,
       item.segment_end,
       item.y,
       item.height,
       item.valid);
  end capture_line;

  procedure capture_input_window
    (editor   : in out TE.Object;
     snapshot : out Input_Window_Snapshot) is
  begin
    TE_Tester.input_window_for_test
      (editor,
       snapshot.request_generation,
       snapshot.published_generation,
       snapshot.valid,
       snapshot.text,
       snapshot.text_start,
       snapshot.document_extent,
       snapshot.anchor,
       snapshot.focus,
       snapshot.document_revision);
  end capture_input_window;

  procedure stage_input_window_for_test
    (session : in out Guiyom.Session.Context;
     editor  : in out TE.Object;
     anchor  : Guiyom.Text_Document.Offset;
     focus   : Guiyom.Text_Document.Offset)
  is
    accepted : Boolean := False;
    idle     : Boolean := False;
  begin
    accepted := TE_Tester.request_input_window_async_for_test
      (editor, session'Unchecked_Access, anchor, focus);
    if not accepted then
      raise Program_Error with
        "Text Editor transaction fixture input-window request was rejected";
    end if;

    for attempt in 1 .. 10_000 loop
      pragma Unreferenced (attempt);
      idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      exit when idle;
      delay 0.001;
    end loop;
    if not idle then
      raise Program_Error with
        "Text Editor transaction fixture input-window work did not become idle";
    end if;
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
  end stage_input_window_for_test;

  procedure capture_caret
    (editor   : in out TE.Object;
     snapshot : out Caret_Snapshot) is
  begin
    TE_Tester.caret_for_test
      (editor,
       snapshot.request_generation,
       snapshot.published_generation,
       snapshot.valid,
       snapshot.position,
       snapshot.affinity,
       snapshot.x,
       snapshot.y,
       snapshot.height,
       snapshot.document_revision);
  end capture_caret;

  function paragraph_command_count
    (batch : Guiyom.Render_Commands.Batch) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Draw_Paragraph | Guiyom.Render_Commands.Draw_Selected_Paragraph then
        count := count + 1;
      end if;
    end loop;
    return count;
  end paragraph_command_count;

  function selected_paragraph_command_count
    (batch : Guiyom.Render_Commands.Batch) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then count := count + 1; end if;
    end loop;
    return count;
  end selected_paragraph_command_count;

  function caret_command_count
    (batch : Guiyom.Render_Commands.Batch) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect_As_Float then
        count := count + 1;
      end if;
    end loop;
    return count;
  end caret_command_count;

  function nth_float_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Rect_As_Float then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;

    raise Program_Error with
      "Text Editor test fixture is missing an expected floating rectangle";
  end nth_float_rect;

  procedure destroy_editor (value : in out TE.Text_Editor_Access) is
    widget : Guiyom.Widget.Widget_Access;
  begin
    if value = null then
      return;
    end if;
    widget := Guiyom.Widget.Widget_Access(value);
    Guiyom.Widget.destroy (widget);
    value := TE.Text_Editor_Access(widget);
  end destroy_editor;

  procedure finish_profile
    (fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     lease   : in out Guiyom.Rendering_Profile.Profile_Lease) is
  begin
    if Guiyom.Rendering_Profile.is_active (lease) and then
       not Guiyom.Rendering_Profile.has_fault (lease)
    then
      declare
        ignored : constant Clair.Status.Code :=
          Guiyom.Rendering_Profile.release (lease);
        pragma Unreferenced (ignored);
      begin
        null;
      end;
    end if;

    declare
      ignored : constant Clair.Status.Code :=
        Guiyom.Rendering_Profile.Skia.Test_Fixture.finalize (fixture);
      pragma Unreferenced (ignored);
    begin
      null;
    end;
  exception
    when others =>
      null;
  end finish_profile;

  procedure start_profile
    (fixture : in out Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
     lease   : in out Guiyom.Rendering_Profile.Profile_Lease;
     factory : out Guiyom.Text_Layout_Factory.Factory_Access;
     status  : out Clair.Status.Code)
  is
    profile : Guiyom.Rendering_Profile.Profile_Access;
  begin
    factory := null;
    status := Guiyom.Rendering_Profile.Skia.Test_Fixture.initialize (fixture);
    if status /= Clair.Status.OK then
      return;
    end if;

    profile := Guiyom.Rendering_Profile.Skia.Test_Fixture.get_profile (fixture);
    status := Guiyom.Rendering_Profile.acquire (profile.all, lease);
    if status /= Clair.Status.OK then
      return;
    end if;

    factory := Guiyom.Text_Layout_Factory.from_provider
      (Guiyom.Rendering_Profile.get_text_layout_provider (lease));
    if factory = null then
      status := Clair.Status.INTERNAL_ERROR;
    end if;
  end start_profile;

  procedure test_large_offsets_and_retained_document
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_GIB : constant Document.Offset := Document.Offset(2 ** 32);
    FOUR_TIB : constant Document.Offset := Document.Offset(2 ** 42);
    type Position_Array is array (Positive range <>) of Document.Offset;
    positions : constant Position_Array :=
      [FOUR_GIB - 2, FOUR_GIB, FOUR_GIB + 2, FOUR_TIB];

    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    snapshot : Viewport_Snapshot;
    line     : Line_Snapshot;
    caret    : Caret_Snapshot;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Text_Editor large-offset test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context,
       FOUR_TIB + 2,
       "W" & Character'Val (10),
       False,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "The 4 TiB synthetic document must open without materialization.");
    if document_status /= Document.Success then
      cleanup;
      return;
    end if;

    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    Document.close (context);

    for position of positions loop
      editor.set_viewport_anchor (position, 0, viewport_status);
      capture (editor.all, snapshot);
      capture_line (editor.all, 1, line);
      Clair.Test.Assertions.assert_true
        (reporter,
         viewport_status = TE.Presented and then
         snapshot.request_generation = snapshot.published_generation and then
         snapshot.first_line_start = position and then
         snapshot.vertical_residual = 0 and then
         snapshot.viewport_height = 1 and then
         snapshot.line_count = 1 and then
         snapshot.paragraph_resource_count = 1 and then
         snapshot.document_revision = Document.INITIAL_REVISION and then
         line.valid and then line.line_start = position and then
         line.segment_start = position and then line.segment_end = position + 1,
         "Retained Text_Editor Hold must present exact 4 GiB/4 TiB line anchors after Context close.");

      editor.place_caret_at (10_000, 0, viewport_status);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter,
         viewport_status = TE.Presented and then caret.valid and then
         caret.position = position + 1 and then caret.x > 0 and then
         caret.document_revision = Document.INITIAL_REVISION,
         "Production Skia hit/range geometry must map one bounded line back to exact 4 GiB/4 TiB UTF-8 positions.");
    end loop;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_large_offsets_and_retained_document;

  procedure test_utf8_segment_grid_and_ceiling
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String :=
      Character'Val (16#F0#) & Character'Val (16#9F#) &
      Character'Val (16#98#) & Character'Val (16#80#);
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    stride  : constant Document.Offset := TE_Tester.segment_stride_for_test;
    first_start : Document.Offset;
    first_end   : Document.Offset;
    same_start  : Document.Offset;
    same_end    : Document.Offset;
    next_start  : Document.Offset;
    next_end    : Document.Offset;
    invalid_start : Document.Offset;
    invalid_end   : Document.Offset;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic
      (context, 262_144, emoji, False, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Document.Success,
       "UTF-8 shaping-grid fixture must open.");
    if status /= Document.Success then
      return;
    end if;

    editor := TE.create (context);
    TE_Tester.resolve_segment_for_test
      (editor.all, 0, 0, first_start, first_end, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then
       first_start = 0 and then
       first_end = 65_536 and then
       first_end - first_start <= Document.MAX_READ_BYTES,
       "The first grid boundary must advance three bytes to the next 4-byte UTF-8 scalar boundary.");

    TE_Tester.resolve_segment_for_test
      (editor.all, 0, first_end - 4, same_start, same_end, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then
       same_start = first_start and then same_end = first_end,
       "Viewport movement inside one stable segment must preserve segment identity.");

    TE_Tester.resolve_segment_for_test
      (editor.all, 0, first_end, next_start, next_end, result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then
       next_start = first_end and then next_end > next_start and then
       next_end - next_start <= 65_536 and then
       next_end - next_start <= Document.MAX_READ_BYTES,
       "The following stable segment must remain disjoint, scalar-aligned, and bounded.");

    TE_Tester.resolve_segment_for_test
      (editor.all, 0, stride, invalid_start, invalid_end, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Invalid_Range,
       "A viewport anchor inside a UTF-8 scalar must be rejected rather than rounded.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_utf8_segment_grid_and_ceiling;

  procedure test_fragmented_staging_and_render
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    batch : Guiyom.Render_Commands.Batch;
    snapshot : Viewport_Snapshot;
    line     : Line_Snapshot;

    procedure cleanup is
    begin
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Fragmented Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, 4_096, "0123456789ABCDEF", False, document_status);
    for index in 0 .. 299 loop
      Document_Tester.remap_source
        (context,
         Document.Offset(index),
         1,
         1_000 + Document.Offset(index * 2),
         1);
    end loop;

    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 64));
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, Natural(batch.commands.Length) = 1 and then
       batch.commands(1).action = Guiyom.Render_Commands.Rect and then
       batch.commands(1).rx = 0 and then batch.commands(1).ry = 0 and then
       batch.commands(1).rw = 320 and then batch.commands(1).rh = 64 and then
       batch.commands(1).r_fill_color =
         Guiyom.Theme.default_definition.palette.view_background and then
       batch.commands(1).r_border_width = 0 and then
       Guiyom.Render_Resources.length(batch.paragraph_resources) = 0,
       "Unstaged Text_Editor still paints one viewport background.");
    Guiyom.Render_Commands.clear (batch);
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, snapshot);
    capture_line (editor.all, 1, line);

    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       snapshot.request_generation = snapshot.published_generation and then
       snapshot.line_count = 1 and then
       snapshot.paragraph_resource_count = 1 and then
       line.valid and then line.segment_start = 0 and then line.segment_end = 4_096 and then
       line.segment_end - line.segment_start <= Document.MAX_READ_BYTES,
       "Staging must continue across the 256-span read-plan boundary without widening the segment budget.");

    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, batch.commands(1).action = Guiyom.Render_Commands.Rect and then
       batch.commands(1).r_fill_color =
         Guiyom.Theme.default_definition.palette.view_background,
       "Published Editor paints view background before paragraph content.");
    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_command_count (batch) = 1 and then
       Guiyom.Render_Resources.length (batch.paragraph_resources) = 1,
       "Text_Editor draw must publish the staged paragraph through the existing Render_Batch resource path.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_fragmented_staging_and_render;

  procedure test_dense_lines_residual_and_repeated_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    first_snapshot    : Viewport_Snapshot;
    repeat_snapshot   : Viewport_Snapshot;
    residual_snapshot : Viewport_Snapshot;
    rejected_snapshot : Viewport_Snapshot;
    type Four_Lines is array (1 .. 4) of Line_Snapshot;
    lines_before : Four_Lines;
    lines_after  : Four_Lines;
    residual_line : Line_Snapshot;
    batch : Guiyom.Render_Commands.Batch;

    procedure cleanup is
    begin
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Dense-line Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context,
       4_096,
       "a" & Character'Val (10) & Character'Val (10) &
         "bc" & Character'Val (10),
       False,
       status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 128));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, first_snapshot);
    for index in lines_before'Range loop
      capture_line (editor.all, index, lines_before (index));
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then first_snapshot.line_count >= 4 and then
       first_snapshot.line_count = first_snapshot.paragraph_resource_count and then
       first_snapshot.staged_bytes <= Document.MAX_READ_BYTES and then
       lines_before (1).valid and then lines_before (1).line_start = 0 and then
       lines_before (2).valid and then lines_before (2).line_start = 2 and then
       lines_before (3).valid and then lines_before (3).line_start = 3 and then
       lines_before (4).valid and then lines_before (4).line_start = 6 and then
       lines_before (1).height > 0 and then lines_before (2).height > 0 and then
       lines_before (2).y = Guiyom.Coord(lines_before (1).height),
       "Dense and empty logical lines must produce bounded ordered paragraph entries with positive line height.");

    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, repeat_snapshot);
    for index in lines_after'Range loop
      capture_line (editor.all, index, lines_after (index));
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then
       repeat_snapshot.line_count = first_snapshot.line_count and then
       repeat_snapshot.staged_bytes = first_snapshot.staged_bytes and then
       (for all index in lines_before'Range =>
          lines_after (index).valid = lines_before (index).valid and then
          lines_after (index).line_start = lines_before (index).line_start and then
          lines_after (index).segment_start = lines_before (index).segment_start and then
          lines_after (index).segment_end = lines_before (index).segment_end and then
          lines_after (index).y = lines_before (index).y and then
          lines_after (index).height = lines_before (index).height),
       "Repeated identical viewport requests must preserve deterministic line and segment geometry.");

    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor
      (0, lines_before (1).height - 1, result);
    capture (editor.all, residual_snapshot);
    capture_line (editor.all, 1, residual_line);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then residual_snapshot.line_count = 1 and then
       residual_snapshot.vertical_residual = lines_before (1).height - 1 and then
       residual_line.valid and then
       residual_line.y = -Guiyom.Coord(lines_before (1).height - 1),
       "The first-line pixel residual must translate only the bounded local viewport line.");

    editor.set_viewport_anchor (0, lines_before (1).height, result);
    capture (editor.all, rejected_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Invalid_Range and then
       rejected_snapshot.published_generation = residual_snapshot.published_generation and then
       rejected_snapshot.line_count = residual_snapshot.line_count and then
       rejected_snapshot.paragraph_resource_count = residual_snapshot.paragraph_resource_count and then
       rejected_snapshot.request_generation > rejected_snapshot.published_generation,
       "A residual outside the first-line height must fail without replacing the last complete viewport.");

    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_command_count (batch) = 1 and then
       Guiyom.Render_Resources.length (batch.paragraph_resources) = 1,
       "A rejected same-geometry request must leave the last complete viewport renderable.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_dense_lines_residual_and_repeated_viewport;

  procedure test_paragraph_entry_limit_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    baseline : Viewport_Snapshot;
    after    : Viewport_Snapshot;
    line     : Line_Snapshot;
    large_height : Guiyom.Coord;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Paragraph-limit Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, 1_024, String'(1 => Character'Val (10)), False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, baseline);
    capture_line (editor.all, 1, line);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then line.valid and then line.height > 0,
       "Paragraph-limit fixture must establish one complete baseline viewport.");

    large_height := Guiyom.Coord(line.height) *
      Guiyom.Coord(TE_Tester.max_viewport_paragraphs_for_test + 1);
    editor.arrange ((x => 0, y => 0, width => 320, height => large_height));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, after);

    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.max_viewport_paragraphs_for_test = Document.MAX_LINE_ANCHORS and then
       result = TE.Resource_Limited and then
       after.request_generation > after.published_generation and then
       after.published_generation = baseline.published_generation and then
       after.line_count = baseline.line_count and then
       after.paragraph_resource_count = baseline.paragraph_resource_count,
       "A viewport needing more than 256 paragraphs must exhaust its fixed budget without replacing committed ownership.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_paragraph_entry_limit_is_atomic;

  procedure test_newline_free_4tib_discovery_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_TIB : constant Document.Offset := Document.Offset(2 ** 42);
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    snapshot : Viewport_Snapshot;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "4 TiB discovery Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic (context, FOUR_TIB, "A", False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1_000));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Resource_Limited and then
       snapshot.published_generation = 0 and then
       snapshot.line_count = 0 and then snapshot.paragraph_resource_count = 0 and then
       TE_Tester.max_viewport_discovery_bytes_for_test = Document.MAX_READ_BYTES,
       "A newline-free 4 TiB line must stop after the fixed discovery opportunity and publish no partial viewport.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_newline_free_4tib_discovery_is_bounded;

  procedure test_aggregate_staged_text_limit_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    LINE_BYTES : constant Positive := 60_000;
    pattern : constant String :=
      String'(1 .. LINE_BYTES => 'A') & Character'Val (10);
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    first    : Viewport_Snapshot;
    accepted : Viewport_Snapshot;
    rejected : Viewport_Snapshot;
    line     : Line_Snapshot;
    height_17 : Guiyom.Coord;
    height_18 : Guiyom.Coord;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Aggregate-budget Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context,
       Document.Offset(pattern'Length) * 20,
       pattern,
       False,
       status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, first);
    capture_line (editor.all, 1, line);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then line.valid and then line.height > 0,
       "Aggregate-budget fixture must establish one shaped logical line.");

    height_17 := Guiyom.Coord(line.height) * 17;
    editor.arrange ((x => 0, y => 0, width => 320, height => height_17));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, accepted);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then accepted.line_count = 17 and then
       accepted.paragraph_resource_count = 17 and then
       accepted.staged_bytes = Document.Offset(LINE_BYTES * 17) and then
       accepted.staged_bytes <= TE_Tester.max_viewport_staged_bytes_for_test and then
       TE_Tester.max_viewport_staged_bytes_for_test = Document.MAX_READ_BYTES,
       "Seventeen 60 KiB lines must fit below the one-MiB aggregate staged-text ceiling.");

    height_18 := Guiyom.Coord(line.height) * 18;
    editor.arrange ((x => 0, y => 0, width => 320, height => height_18));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, rejected);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Resource_Limited and then
       rejected.request_generation > rejected.published_generation and then
       rejected.published_generation = accepted.published_generation and then
       rejected.line_count = accepted.line_count and then
       rejected.staged_bytes = accepted.staged_bytes and then
       rejected.paragraph_resource_count = accepted.paragraph_resource_count,
       "The eighteenth line must hit the aggregate text budget without publishing a partial replacement.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_aggregate_staged_text_limit_is_atomic;

  procedure test_stale_revision_and_LCBS_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    paused_snapshot : Viewport_Snapshot;
    stale_snapshot  : Viewport_Snapshot;
    fresh_snapshot  : Viewport_Snapshot;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Stale-revision Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic (context, 8_192, "A", False, document_status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, viewport_status);
    Clair.Test.Assertions.assert_true
      (reporter, viewport_status = TE.Presented,
       "The initial viewport must publish before stale-work injection.");

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 0, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Viewport staging must reach the deterministic outside-LCBS pause.");

      capture (editor.all, paused_snapshot);
      Clair.Test.Assertions.assert_true
        (reporter,
         paused_snapshot.request_generation > paused_snapshot.published_generation and then
         paused_snapshot.paragraph_resource_count /= 0,
         "Paused staging must release LCBS while preserving the prior committed viewport.");

      Document.replace_range
        (context,
         Document.INITIAL_REVISION,
         0,
         0,
         "B",
         document_status);
      Clair.Test.Assertions.assert_true
        (reporter, document_status = Document.Success,
         "The document mutation must advance revision while viewport staging is paused.");

      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (viewport_status);
    end;

    Clair.Test.Assertions.assert_true
      (reporter, viewport_status = TE.Stale,
       "A document revision change must reject the staged viewport before publication.");

    capture (editor.all, stale_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       stale_snapshot.request_generation > stale_snapshot.published_generation and then
       stale_snapshot.document_revision = Document.INITIAL_REVISION and then
       stale_snapshot.paragraph_resource_count /= 0,
       "Stale work must not replace the previous paragraph set or revision authority.");

    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, fresh_snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       fresh_snapshot.request_generation = fresh_snapshot.published_generation and then
       fresh_snapshot.document_revision = Document.INITIAL_REVISION + 1,
       "A fresh viewport request must publish the newer document revision.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_stale_revision_and_LCBS_release;

  procedure test_text_scale_transition_rejects_stale_publication
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    root    : Guiyom.Widget.Widget_Access := null;
    editor  : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    baseline_snapshot : Viewport_Snapshot;
    stale_snapshot    : Viewport_Snapshot;
    fresh_snapshot    : Viewport_Snapshot;
    baseline_line     : Line_Snapshot;
    stale_line        : Line_Snapshot;
    fresh_line        : Line_Snapshot;
    batch             : Guiyom.Render_Commands.Batch;
    theme             : Guiyom.Theme.Definition :=
      Guiyom.Theme.default_definition;
    three_halves : constant Guiyom.Rational_Scale :=
      (numerator => 3, denominator => 2);

    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear (batch);
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Text-scale transition test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Text-scale transition test must open its synthetic document.");

    theme.palette.background := (91, 92, 93, 255);
    theme.palette.view_background := (230, 231, 232, 255);
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (theme => theme,
       scales => (display_scale     => Guiyom.UNIT_SCALE,
                  text_scale_factor => Guiyom.UNIT_SCALE,
                  font_scale        => Guiyom.UNIT_SCALE));
    root.all.bind_text_layout_factory (factory);
    editor := TE.create (context);
    root.all.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 120));
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, baseline_snapshot);
    capture_line (editor.all, 1, baseline_line);

    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then baseline_line.valid and then
       TE_Tester.published_text_scale_factor_for_test (editor.all) =
         Guiyom.UNIT_SCALE,
       "Initial Text_Editor publication must carry the unit text-scale epoch.");

    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, not batch.commands.is_empty and then
       batch.commands(1).action = Guiyom.Render_Commands.Rect and then
       batch.commands(1).r_fill_color =
         theme.palette.view_background and then
       batch.commands(1).r_fill_color /= theme.palette.background,
       "Attached Text_Editor paints its Window's independent view role.");
    Guiyom.Render_Commands.clear (batch);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 0, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Text-scale race must pause after capturing the old scale epoch.");

      Guiyom.Widget.Tester.set_root_scales_for_test
        (root,
         (display_scale     => Guiyom.UNIT_SCALE,
          text_scale_factor => three_halves,
          font_scale        => three_halves));
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (viewport_status);
    end;

    capture (editor.all, stale_snapshot);
    capture_line (editor.all, 1, stale_line);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Stale and then
       stale_snapshot.published_generation =
         baseline_snapshot.published_generation and then
       stale_line.valid and then stale_line.height = baseline_line.height and then
       TE_Tester.published_text_scale_factor_for_test (editor.all) =
         Guiyom.UNIT_SCALE and then
       paragraph_command_count (batch) = 0,
       "A text-scale change must reject in-flight old-scale paragraphs and " &
       "suppress stale drawing.");

    Guiyom.Render_Commands.clear (batch);
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, fresh_snapshot);
    capture_line (editor.all, 1, fresh_line);
    editor.draw (batch);

    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then fresh_line.valid and then
       fresh_snapshot.published_generation >
         baseline_snapshot.published_generation and then
       TE_Tester.published_text_scale_factor_for_test (editor.all) =
         three_halves,
       "The next Text_Editor request must publish the current text-scale epoch.");
    Clair.Test.Assertions.assert_true
      (reporter,
       fresh_line.height > baseline_line.height,
       "The current text-scale epoch must rebuild Text_Editor line geometry.");
    Clair.Test.Assertions.assert_true
      (reporter,
       fresh_snapshot.line_count > 0 and then
       paragraph_command_count (batch) = fresh_snapshot.line_count,
       "Only the complete current text-scale paragraph publication may be drawn.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_text_scale_transition_rejects_stale_publication;

  procedure test_destroy_while_staging
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        destroy_editor (editor);
      end if;
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Destroy-race Text_Editor test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic (context, 8_192, "A", False, document_status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);

    declare
      loader : Viewport_Loader (editor, 0, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Destroy-race viewport staging must reach its outside-LCBS pause.");

      widget := Guiyom.Widget.Widget_Access(editor);
      Guiyom.Widget.destroy (widget);
      Clair.Test.Assertions.assert_true
        (reporter, widget /= null,
         "Destroy must retain pending logical ownership until staging dependencies settle.");

      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (viewport_status);
    exception
      when others =>
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        raise;
    end;
    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter, widget = null, "Settled staging must permit exact deferred destruction.");
    editor := null;

    Clair.Test.Assertions.assert_true
      (reporter, viewport_status = TE.Closed,
       "Destroyed Text_Editor must reject staged publication while retained document work cleans up safely.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_destroy_while_staging;

  procedure test_alternating_vertical_navigation_stays_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    snapshot : Viewport_Snapshot;
    stable   : Boolean := True;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Alternating navigation test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, 4, "a" & Character'Val (10) & "b" & Character'Val (10),
       False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    stable := result = TE.Presented;

    for iteration in 1 .. 1_000 loop
      pragma Unreferenced (iteration);
      editor.move_viewport_lines (1, result);
      capture (editor.all, snapshot);
      if result /= TE.Presented or else snapshot.first_line_start /= 2 or else
         snapshot.line_count /= 1 or else snapshot.paragraph_resource_count /= 1
      then
        stable := False;
        exit;
      end if;

      editor.move_viewport_lines (-1, result);
      capture (editor.all, snapshot);
      if result /= TE.Presented or else snapshot.first_line_start /= 0 or else
         snapshot.line_count /= 1 or else snapshot.paragraph_resource_count /= 1
      then
        stable := False;
        exit;
      end if;
    end loop;

    Clair.Test.Assertions.assert_true
      (reporter, stable,
       "Two thousand alternating semantic moves must retain one bounded committed paragraph without state growth.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_alternating_vertical_navigation_stays_bounded;

  procedure test_vertical_navigation_races_and_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    baseline : Viewport_Snapshot;
    after    : Viewport_Snapshot;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        destroy_editor (editor);
      end if;
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Navigation race test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, 8, "a" & Character'Val (10) & "b" & Character'Val (10),
       False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, baseline);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Navigation_Loader (editor, 1);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Navigation discovery must pause outside LCBS for deterministic revision racing.");
      capture (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter,
         after.published_generation = baseline.published_generation and then
         after.first_line_start = baseline.first_line_start,
         "Paused semantic discovery must leave the committed viewport readable under LCBS.");

      Document.replace_range
        (context, Document.INITIAL_REVISION, 0, 0, "x", status);
      Clair.Test.Assertions.assert_true
        (reporter, status = Document.Success,
         "Revision race must mutate the document while navigation is outside LCBS.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then
       after.published_generation = baseline.published_generation and then
       after.first_line_start = baseline.first_line_start,
       "A revision change must reject semantic navigation without partial publication.");

    editor.set_viewport_anchor (0, 0, result);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    capture (editor.all, baseline);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Navigation_Loader (editor, 1);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Navigation discovery must pause before the geometry-race check.");
      editor.arrange ((x => 0, y => 0, width => 320, height => 2));
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then
       after.published_generation = baseline.published_generation and then
       after.first_line_start = baseline.first_line_start,
       "Viewport-height replacement must stale in-flight navigation before publication.");

    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Navigation_Loader (editor, 1);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Navigation teardown must pause with retained document and Widget lifetime.");
      widget := Guiyom.Widget.Widget_Access(editor);
      Guiyom.Widget.destroy (widget);
      Clair.Test.Assertions.assert_true
        (reporter, widget = null,
         "Destroy must drop caller ownership while admitted navigation remains retained.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      editor := null;
      loader.await_result (result);
    end;
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Closed,
       "Destroyed Text_Editor must close in-flight navigation without stale publication.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_vertical_navigation_races_and_teardown;

  procedure test_large_offset_and_pending_vertical_navigation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_GIB : constant Document.Offset := Document.Offset(2 ** 32);
    FOUR_TIB : constant Document.Offset := Document.Offset(2 ** 42);
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    snapshot : Viewport_Snapshot;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Large-offset navigation test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, FOUR_TIB + 2, "W" & Character'Val (10), False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));

    editor.set_viewport_anchor (FOUR_GIB, 0, result);
    editor.move_viewport_lines (1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = FOUR_GIB + 2,
       "Downward navigation must preserve exact offsets above the 4 GiB boundary.");
    editor.move_viewport_lines (-1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = FOUR_GIB,
       "Backward navigation must recover the exact 4 GiB semantic anchor.");

    editor.set_viewport_anchor (FOUR_TIB, 0, result);
    editor.move_viewport_lines (1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = FOUR_TIB + 2,
       "Downward navigation must preserve exact 4 TiB offsets through EOF.");
    editor.move_viewport_lines (-1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = FOUR_TIB,
       "Backward navigation must recover the exact 4 TiB semantic anchor.");

    destroy_editor (editor);
    Document.close (context);

    declare
      line_start : constant Document.Offset := Document.MAX_READ_BYTES + 257;
      baseline   : Viewport_Snapshot;
    begin
      Document_Tester.open_synthetic
        (context, line_start + 2, "x", False, status);
      Document.replace_range
        (context,
         Document.INITIAL_REVISION,
         line_start - 1,
         line_start,
         String'(1 => Character'Val (10)),
         status);
      editor := TE.create (context, factory);
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      editor.set_viewport_anchor (line_start, 0, result);
      capture (editor.all, baseline);

      editor.move_viewport_lines (-1, result);
      capture (editor.all, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = TE.Pending and then
         snapshot.published_generation = baseline.published_generation and then
         snapshot.first_line_start = line_start and then
         snapshot.paragraph_resource_count = baseline.paragraph_resource_count,
         "A predecessor longer than one backward opportunity must remain pending without partial viewport publication.");

      editor.move_viewport_lines (-1, result);
      capture (editor.all, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = TE.Presented and then snapshot.first_line_start = 0 and then
         snapshot.vertical_residual = 0 and then
         snapshot.request_generation = snapshot.published_generation,
         "Repeating the same bounded navigation must resume and publish the resolved long predecessor exactly once.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_large_offset_and_pending_vertical_navigation;

  procedure test_semantic_vertical_navigation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    snapshot : Viewport_Snapshot;
    line     : Line_Snapshot;
    residual : Guiyom.Extent := 0;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Vertical-navigation test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context,
       8,
       "a" & Character'Val (10) & Character'Val (10) &
         "bc" & Character'Val (10) & "d" & Character'Val (10),
       False,
       status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.move_viewport_lines (0, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Not_Ready,
       "Zero-delta navigation still requires one compatible committed viewport.");
    editor.set_viewport_anchor (0, 0, result);
    capture_line (editor.all, 1, line);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then line.valid and then line.height > 0,
       "Vertical-navigation fixture must establish the first logical line.");

    editor.move_viewport_lines (0, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 0 and then
       snapshot.vertical_residual = 0,
       "Zero-delta navigation must preserve a compatible committed viewport.");

    residual := line.height - 1;
    editor.set_viewport_anchor (0, residual, result);
    editor.move_viewport_lines (-1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 0 and then
       snapshot.vertical_residual = residual,
       "Moving above BOF must clamp without destroying the committed local residual.");

    editor.move_viewport_lines (1, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 2 and then
       snapshot.vertical_residual = 0 and then snapshot.line_count = 1,
       "One-line downward movement must advance to the next semantic anchor and reset residual.");

    editor.move_viewport_lines (2, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 6 and then
       snapshot.vertical_residual = 0,
       "Multi-line movement must cross empty and non-empty logical lines without pixel document geometry.");

    editor.move_viewport_lines (-3, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 0 and then
       snapshot.vertical_residual = 0,
       "Backward multi-line movement must return through nearest-first semantic anchors.");

    editor.set_viewport_anchor (6, 0, result);
    editor.move_viewport_lines (10, result);
    capture (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then snapshot.first_line_start = 8 and then
       snapshot.vertical_residual = 0,
       "Movement beyond EOF must clamp to the final empty logical line.");

    declare
      before_limit : constant Viewport_Snapshot := snapshot;
    begin
      editor.move_viewport_lines
        (TE_Tester.max_viewport_paragraphs_for_test + 1, result);
      capture (editor.all, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter,
         result = TE.Limit_Exceeded and then
         snapshot.published_generation = before_limit.published_generation and then
         snapshot.first_line_start = before_limit.first_line_start,
         "One navigation request must reject more than 256 logical lines without publication.");
    end;

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_semantic_vertical_navigation;

  procedure test_caret_hit_mapping_and_line_clamping
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String :=
      Character'Val (16#F0#) & Character'Val (16#9F#) &
      Character'Val (16#98#) & Character'Val (16#80#);
    pattern : constant String :=
      "A" & emoji & "B" & Character'Val (10) & Character'Val (10) & "C";
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    caret   : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    batch   : Guiyom.Render_Commands.Batch;

    procedure cleanup is
    begin
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, Document.Offset (pattern'Length), pattern, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 3));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then viewport.line_count = 3 and then
       viewport.paragraph_resource_count = 3,
       "Caret fixture must publish three deterministic reference-provider lines.");

    editor.place_caret_at (2, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.valid and then
       caret.request_generation = caret.published_generation and then
       caret.position = 5 and then caret.x = 3 and then caret.y = 0 and then
       caret.height = 1 and then
       caret.affinity = Guiyom.Text_Layout.Downstream,
       "A hit inside a supplementary scalar must map through UTF-16 to the exact following UTF-8 scalar boundary.");

    editor.on_focus_in (null);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_command_count (batch) = 3 and then
       caret_command_count (batch) = 1,
       "A focused Text_Editor must render exactly one committed caret over the bounded paragraph set.");
    Guiyom.Render_Commands.clear (batch);

    editor.on_focus_out (null);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       paragraph_command_count (batch) = 3 and then
       caret_command_count (batch) = 0,
       "Focus loss must hide the caret without discarding the committed bounded viewport.");
    Guiyom.Render_Commands.clear (batch);

    editor.place_caret_at (100, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = 6 and then caret.x = 4 and then
       caret.affinity = Guiyom.Text_Layout.Upstream,
       "A right-edge hit must preserve upstream affinity and the logical end geometry.");

    editor.place_caret_at (5, 1, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = 7 and then caret.x = 0 and then
       caret.y = 1 and then caret.height = 1,
       "An empty logical line must expose one exact zero-width caret position.");

    editor.place_caret_at (-10, -100, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = 0 and then caret.x = 0 and then
       caret.y = 0 and then caret.affinity = Guiyom.Text_Layout.Downstream,
       "Coordinates above the committed line set must clamp to the first visible logical line.");

    editor.place_caret_at (-10, 100, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = 8 and then caret.x = 0 and then
       caret.y = 2,
       "Coordinates below the committed line set must clamp to the last visible logical line.");

    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.paragraph_resource_creates =
           diagnostics.paragraph_resource_releases,
         "Caret fixture teardown must leave no reference-provider layout or paragraph ownership.");
    end;
  exception
    when others =>
      cleanup;
      raise;
  end test_caret_hit_mapping_and_line_clamping;

  procedure test_caret_large_offsets_and_stable_long_segment
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_GIB : constant Document.Offset := Document.Offset (2 ** 32);
    FOUR_TIB : constant Document.Offset := Document.Offset (2 ** 42);
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    caret   : Caret_Snapshot;
    line    : Line_Snapshot;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, FOUR_TIB + 4, "A" & Character'Val (10), False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));

    editor.set_viewport_anchor (FOUR_GIB, 0, result);
    editor.place_caret_at (100, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = FOUR_GIB + 1 and then
       caret.document_revision = Document.INITIAL_REVISION,
       "Caret mapping must preserve exact positions immediately above the 4 GiB boundary.");

    editor.set_viewport_anchor (FOUR_TIB, 0, result);
    editor.place_caret_at (-100, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.position = FOUR_TIB and then caret.x = 0,
       "Caret mapping must preserve exact 4 TiB document positions without Coord narrowing.");

    destroy_editor (editor);
    Document.close (context);

    Document_Tester.open_synthetic
      (context,
       TE_Tester.segment_stride_for_test + 100,
       "A",
       False,
       status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    capture_line (editor.all, 1, line);
    editor.place_caret_at (100_000, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then line.valid and then
       line.segment_end = TE_Tester.segment_stride_for_test and then
       caret.position = line.segment_end and then
       caret.position < TE_Tester.segment_stride_for_test + 100,
       "An extremely long line hit must clamp to the committed stable segment rather than materialize the logical-line remainder.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_caret_large_offsets_and_stable_long_segment;

  procedure test_caret_stale_races_and_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    baseline : Caret_Snapshot;
    after    : Caret_Snapshot;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    capture_caret (editor.all, baseline);

    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 3, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
         "Caret staging must release LCBS before document materialization/layout work.");
      Document.replace_range
        (context, Document.INITIAL_REVISION, 0, 0, "z", status);
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then after.valid and then
       after.position = baseline.position and then
       after.published_generation = baseline.published_generation and then
       after.request_generation > after.published_generation,
       "A document revision race must reject the candidate without overwriting the last committed caret.");

    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);

    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 2, 0);
      replacement_result : TE.Viewport_Status;
      replacement_viewport : Viewport_Snapshot;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
         "Viewport-race caret work must reach the outside-LCBS staging seam.");
      editor.set_viewport_anchor (5, 0, replacement_result);
      capture (editor.all, replacement_viewport);
      Clair.Test.Assertions.assert_true
        (reporter,
         replacement_result = TE.Presented and then
         replacement_viewport.first_line_start = 5,
         "A competing same-geometry viewport must publish before stale caret work resumes.");
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then not after.valid,
       "A newer committed viewport must reject admitted caret work from its predecessor.");

    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 2, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
         "Geometry-race caret work must reach the outside-LCBS staging seam.");
      editor.arrange ((x => 0, y => 0, width => 320, height => 2));
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then not after.valid,
       "A viewport geometry replacement must invalidate prior caret geometry and reject admitted stale work.");

    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 2, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
         "Theme-race caret work must reach the outside-LCBS staging seam.");
      TE_Tester.invalidate_theme_for_test (editor.all);
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then not after.valid,
       "A Theme generation replacement must invalidate prior caret geometry and reject stale interaction work.");

    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 1, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
         "Teardown-race caret work must hold only a retained storage pin outside LCBS.");
      widget := Guiyom.Widget.Widget_Access (editor);
      Guiyom.Widget.destroy (widget);
      Clair.Test.Assertions.assert_true
        (reporter, widget /= null,
         "Text_Editor destroy must retain logical ownership while admitted caret staging settles.");
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    exception
      when others =>
        TE_Tester.resume_caret_staging_for_test (editor.all);
        raise;
    end;
    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter, widget = null, "Settled caret staging must permit deferred destruction.");
    editor := null;
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Closed,
       "Destroyed Text_Editor must reject temporary caret-layout publication.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_caret_stale_races_and_teardown;

  procedure test_repeated_caret_hits_release_temporary_layouts
    (reporter : in out Clair.Test.Reporter.Context)
  is
    ITERATIONS : constant Positive := 10_000;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    viewport : Viewport_Snapshot;
    caret    : Caret_Snapshot;
    all_presented : Boolean := True;

    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, viewport);

    for index in 1 .. ITERATIONS loop
      editor.place_caret_at
        ((if index mod 2 = 0 then -1 else 100), 0, result);
      if result /= TE.Presented then
        all_presented := False;
        exit;
      end if;
    end loop;

    capture_caret (editor.all, caret);
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         all_presented and then caret.valid and then
         caret.request_generation = Interfaces.Unsigned_64 (ITERATIONS) and then
         caret.published_generation = caret.request_generation and then
         viewport.paragraph_resource_count = 1 and then
         diagnostics.live_layouts = 0 and then
         diagnostics.provider_references = 1 and then
         diagnostics.create_successes = diagnostics.destroy_successes and then
         diagnostics.paragraph_resource_creates =
           diagnostics.paragraph_resource_releases + 1,
         "Ten thousand caret hits must retain no temporary Layout/provider reference and only the one committed paragraph resource.");
    end;

    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.paragraph_resource_creates =
           diagnostics.paragraph_resource_releases,
         "Text_Editor teardown must release the final committed paragraph after caret churn.");
    end;
  exception
    when others =>
      cleanup;
      raise;
  end test_repeated_caret_hits_release_temporary_layouts;

  procedure test_async_caret_admission_is_ordered_and_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    baseline : Caret_Snapshot;
    final_caret : Caret_Snapshot;
    first_accepted  : Boolean := False;
    second_accepted : Boolean := False;
    accepted_count  : Natural := 0;
    last_accepted   : Boolean := False;
    gate : aliased Blocking_Gate;
    idle : Boolean := False;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor asynchronous caret work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    capture_caret (editor.all, baseline);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    first_accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'unchecked_access, 0, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       first_accepted and then
       TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "The first pointer request must return after bounded admission while its source/layout work remains on a Session worker.");

    second_accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'unchecked_access, 100, 0);
    Clair.Test.Assertions.assert_true
      (reporter, second_accepted,
       "A second pointer request must be admitted independently of the paused first worker.");
    delay 0.01;
    TE_Tester.resume_caret_staging_for_test (editor.all);
    wait_until_idle;
    capture_caret (editor.all, final_caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       final_caret.valid and then final_caret.position = 3 and then
       final_caret.request_generation > baseline.request_generation,
       "Worker execution order must not let an older admitted pointer request overwrite the newer caret request.");

    editor.place_caret_at (0, 0, result);
    capture_caret (editor.all, baseline);
    occupy_blocking_workers (session, gate);
    accepted_count := 0;
    last_accepted := True;
    for index in 1 .. 64 loop
      last_accepted := TE_Tester.request_caret_async_for_test
        (editor.all, session'unchecked_access, Guiyom.Coord (index), 0);
      if last_accepted then
        accepted_count := accepted_count + 1;
      else
        exit;
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted_count > 0 and then accepted_count < 64 and then not last_accepted,
       "Session blocking-work saturation must reject an excess caret request instead of growing an unbounded Text Editor queue.");

    gate.release_all;
    wait_until_idle;
    capture_caret (editor.all, final_caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       final_caret.valid and then
       final_caret.request_generation > baseline.request_generation and then
       final_caret.published_generation = final_caret.request_generation,
       "Queue rejection must not supersede the newest accepted pointer request or corrupt its eventual caret publication.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_async_caret_admission_is_ordered_and_bounded;

  procedure test_keyboard_caret_navigation_is_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String :=
      Character'Val (16#F0#) & Character'Val (16#9F#) &
      Character'Val (16#98#) & Character'Val (16#80#);
    pattern : constant String :=
      "A" & emoji & "B" & Character'Val (10) &
      "xy" & Character'Val (10) & "Z";
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    caret   : Caret_Snapshot;
    accepted : Boolean := False;
    idle     : Boolean := False;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor keyboard caret work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure press_and_expect
      (key      : Guiyom.Events.Standard_Key;
       position : Document.Offset;
       y        : Guiyom.Coord;
       message  : String) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'unchecked_access, key);
      Clair.Test.Assertions.assert_true
        (reporter, accepted, message & " must be admitted.");
      wait_until_idle;
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter,
         caret.valid and then caret.position = position and then caret.y = y and then
         caret.request_generation = caret.published_generation,
         message);
    end press_and_expect;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 3));
    editor.set_viewport_anchor (0, 0, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented,
       "Keyboard caret fixture must publish its bounded viewport.");

    editor.place_caret_at (0, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then caret.valid and then caret.position = 0,
       "Keyboard caret fixture must start at document byte zero.");

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    press_and_expect
      (Guiyom.Events.Standard_Right, 1, 0,
       "Right must advance across the first ASCII scalar");
    press_and_expect
      (Guiyom.Events.Standard_Right, 5, 0,
       "Right must advance across one four-byte UTF-8 scalar");
    press_and_expect
      (Guiyom.Events.Standard_Left, 1, 0,
       "Left must return across the four-byte UTF-8 scalar");

    editor.place_caret_at (0, 1, result);
    press_and_expect
      (Guiyom.Events.Standard_Left, 6, 0,
       "Left at a visible line start must cross the LF to the previous line end");
    press_and_expect
      (Guiyom.Events.Standard_Right, 7, 1,
       "Right at a visible line end must cross the LF to the next line start");
    press_and_expect
      (Guiyom.Events.Standard_Down, 10, 2,
       "Down must preserve the visual x target on the next visible line");
    press_and_expect
      (Guiyom.Events.Standard_Up, 7, 1,
       "Up must preserve the visual x target on the previous visible line");

    editor.place_caret_at (0, 0, result);
    capture_caret (editor.all, caret);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'unchecked_access, Guiyom.Events.Standard_Up);
    Clair.Test.Assertions.assert_true
      (reporter,
       not accepted,
       "Up at the first visible line must not issue a no-op worker generation.");
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       caret.valid and then caret.position = 0 and then
       caret.request_generation = caret.published_generation,
       "Rejected visible-boundary movement must leave caret authority unchanged.");

    editor.place_caret_at (1, 0, result);
    editor.on_focus_in (null);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    transaction.expected_revision := snapshot.revision;
    transaction.activation_epoch := snapshot.activation_epoch;
    transaction.selection := snapshot.selection;
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'unchecked_access, Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "One keyboard caret request must be admitted through the bounded Session worker.");
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'unchecked_access, Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true
      (reporter,
       not accepted,
       "A second keyboard caret request must be rejected while one is in flight.");
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Pending,
       "A dispatched but unfinished caret move must not expose stale editing authority.");
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Pending,
       "An earlier captured text transaction must not overtake unfinished caret input.");
    TE_Tester.resume_caret_staging_for_test (editor.all);
    wait_until_idle;
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then
       snapshot.selection.focus_offset = 5,
       "Semantic completion must reopen text input at the committed caret position.");
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter,
       caret.valid and then caret.position = 5 and then
       caret.request_generation = caret.published_generation,
       "The admitted keyboard request must publish exactly once after resume.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_keyboard_caret_navigation_is_bounded;

  procedure test_async_caret_teardown_and_session_shutdown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    status  : Document.Status;
    result  : TE.Viewport_Status;
    accepted : Boolean := False;
    idle     : Boolean := False;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor teardown work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, status);

    -- An admitted async caret job owns an explicit Widget live hold, so caller
    -- destruction cannot reclaim storage until the worker leaves its bounded
    -- placement opportunity.
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'unchecked_access, 1, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "Async teardown fixture must admit and pause one caret worker.");
    widget := Guiyom.Widget.Widget_Access (editor);
    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter, widget /= null,
       "Caller ownership must remain pending while async caret staging owns dependencies.");
    TE_Tester.resume_caret_staging_for_test (editor.all);
    wait_until_idle;
    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter, widget = null, "Settled asynchronous caret work must permit final destruction.");
    editor := TE.Text_Editor_Access(widget);
    Clair.Test.Assertions.assert_true (reporter, editor = null, "Completed teardown must clear the editor owner.");
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);

    -- Session shutdown must drain an already-admitted caret job rather than
    -- abandoning its owned work item or allowing it to outlive the Session.
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'unchecked_access, 2, 0);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "Session-shutdown fixture must admit and pause one caret worker.");

    declare
      state : aliased Finalizer_State;
      shutdown_was_blocked : Boolean := False;
      finalizer : Session_Finalizer
        (session'unchecked_access, state'unchecked_access);
    begin
      delay 0.02;
      shutdown_was_blocked := not state.is_done;
      TE_Tester.resume_caret_staging_for_test (editor.all);
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        exit when state.is_done;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter,
         shutdown_was_blocked and then state.is_done and then not state.has_failed,
         "Session shutdown must wait for admitted async caret work and complete after the worker drains.");
    exception
      when others =>
        TE_Tester.resume_caret_staging_for_test (editor.all);
        raise;
    end;
    session_initialized := False;

    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.paragraph_resource_creates =
           diagnostics.paragraph_resource_releases,
         "Async caret teardown and Session shutdown must release all Text Editor-owned reference resources.");
    end;
  exception
    when others =>
      cleanup;
      raise;
  end test_async_caret_teardown_and_session_shutdown;

  procedure test_input_window_staging_is_viewport_independent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    status  : Document.Status;
    accepted : Boolean := False;
    idle     : Boolean := False;
    snapshot : Input_Window_Snapshot;
    viewport : Viewport_Snapshot;
    focus    : constant Document.Offset := (2 ** 33) + 8_193;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor input-window work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_input_window_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic
      (context, 2 ** 42, "ABCD", False, status);
    for index in 0 .. 299 loop
      Document_Tester.remap_source
        (context,
         focus - 4_096 + Document.Offset(index),
         1,
         focus - 4_096 + Document.Offset(index * 2),
         1);
    end loop;
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'unchecked_access, 0, focus);
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "The semantic input window must enter the bounded Session work path.");
    wait_until_idle;
    capture_input_window (editor.all, snapshot);
    capture (editor.all, viewport);

    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.valid and then
       snapshot.request_generation = snapshot.published_generation and then
       snapshot.published_generation /= 0 and then
       snapshot.document_extent = 2 ** 42 and then
       snapshot.anchor = 0 and then snapshot.focus = focus and then
       snapshot.text_start > 0 and then snapshot.text_start <= focus and then
       focus - snapshot.text_start <= 4 and then
       focus <= snapshot.text_start + Document.Offset(UString.Length(snapshot.text)) and then
       Document.Offset(UString.Length(snapshot.text)) <=
         Document.Offset(Guiyom.Text_Input.MAX_SNAPSHOT_TEXT_BYTES) and then
       snapshot.document_revision = Document.INITIAL_REVISION,
       "A fragmented large-document input snapshot must fall back to a bounded focus-local window without losing global selection.");

    declare
      mapped : constant Guiyom.Text_Input.Snapshot :=
        (text             => snapshot.text,
         text_start       => Guiyom.Text_Input.Offset(snapshot.text_start),
         document_extent  => Guiyom.Text_Input.Offset(snapshot.document_extent),
         revision         => Guiyom.Text_Input.INITIAL_REVISION,
         activation_epoch => Guiyom.Text_Input.INITIAL_ACTIVATION,
         selection        =>
           (anchor_offset => Guiyom.Text_Input.Offset(snapshot.anchor),
            focus_offset  => Guiyom.Text_Input.Offset(snapshot.focus)),
         others => <>);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         Guiyom.Text_Input.snapshot_mapping_valid (mapped),
         "The committed semantic window must already satisfy Text_Input snapshot mapping.");
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       viewport.published_generation = 0 and then viewport.line_count = 0 and then
       snapshot.text_start /= viewport.first_line_start,
       "IME semantic staging must not depend on a prepared visual viewport.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_input_window_staging_is_viewport_independent;

  procedure test_input_snapshot_authority_tracks_focus_and_document
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    document_status : Document.Status;
    accepted : Boolean := False;
    idle : Boolean := False;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    revision_before : Guiyom.Text_Input.Revision;
    revision_after  : Guiyom.Text_Input.Revision;
    rebound_revision : Guiyom.Text_Input.Revision := Guiyom.Text_Input.NO_REVISION;
    activation_first : Guiyom.Text_Input.Activation_Epoch;
    activation_after : Guiyom.Text_Input.Activation_Epoch;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor input authority work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic (context, 4_096, "A", False, document_status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    editor.on_focus_in (null);
    TE_Tester.input_authority_for_test
      (editor.all, revision_before, activation_first);

    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'Unchecked_Access, 0, 0);
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "Focused Text_Editor semantic window must be admitted.");
    wait_until_idle;

    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       snapshot.revision = revision_before and then
       snapshot.activation_epoch = activation_first and then
       activation_first /= Guiyom.Text_Input.NO_ACTIVATION and then
       snapshot.selection.anchor_offset = 0 and then
       snapshot.selection.focus_offset = 0 and then
       Guiyom.Text_Input.snapshot_mapping_valid (snapshot),
       "Focused capture must copy the committed semantic window with live input authority.");

    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 0, "B", document_status);
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       document_status = Document.Success and then
       text_status = Guiyom.Text_Input.Stale_Revision,
       "A document revision change must invalidate the committed semantic window.");

    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'Unchecked_Access, 0, 0);
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "Fresh semantic staging must remain admissible after document change.");
    wait_until_idle;
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       snapshot.document_extent = 4_097 and then
       snapshot.revision /= revision_before and then
       snapshot.activation_epoch = activation_first,
       "Fresh staging must bind a new input revision to the changed document without replacing the focus activation.");
    rebound_revision := snapshot.revision;

    editor.on_focus_out (null);
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Stale_Activation,
       "Focus-out must close snapshot authority immediately.");

    editor.on_focus_in (null);
    TE_Tester.input_authority_for_test
      (editor.all, revision_after, activation_after);
    Clair.Test.Assertions.assert_true
      (reporter,
       revision_after = rebound_revision and then
       activation_after /= activation_first and then
       activation_after /= Guiyom.Text_Input.NO_ACTIVATION,
       "A new focus cycle must preserve the rebound input revision while allocating a distinct activation.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_input_snapshot_authority_tracks_focus_and_document;

  procedure test_cim_ingress_integration
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    hold_active : Boolean := False;
    editor  : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    cim_status : Cim.C.Text.Status;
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
    edits : aliased Cim.C.Text.Edit_Array (0 .. 0);
    transaction : aliased Cim.C.Text.Transaction;
    key : constant Guiyom.Events.Key_Event :=
      (source_key =>
         (model_id => Guiyom.Events.EVDEV_SOURCE_KEY_MODEL_V1,
          value    => 30),
       logical_key =>
         (standard => Guiyom.Events.No_Standard_Key,
          model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
          value    => Character'Pos ('a'),
          coverage => Guiyom.Events.Complete),
       modifiers =>
         (standard_known  =>
            Guiyom.Events.STANDARD_MOD_SHIFT or
            Guiyom.Events.STANDARD_MOD_CTRL,
          standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
          model_id        => Guiyom.Events.XKB_MODIFIER_MODEL_V1,
          model_known     => 16#FF#,
          model_active    => 16#01#,
          model_coverage  => Guiyom.Events.Partial,
          state_position  => Guiyom.Events.Before_Transition));
    cim_key : constant Cim.CimKeyEvent :=
      TE_Tester.build_cim_key_event_for_test
        (Cim.CIM_KEY_EVENT_PRESS, key);
    data : UString.Unbounded_String;
    next_offset : Document.Offset := 0;
    captured_revision : Document.Revision := Document.NO_REVISION;
    complete : Boolean := False;

    procedure cleanup is
    begin
      if replacement /= Interfaces.C.Strings.Null_Ptr then
        Interfaces.C.Strings.Free (replacement);
      end if;
      if hold_active then
        Document.release (hold);
        hold_active := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic
      (context, 3, "abc", False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "TE-PC1 fixture document must open.");

    editor := TE.create (context);
    Document.acquire_hold (context, hold, document_status);
    hold_active := document_status = Document.Success;
    Clair.Test.Assertions.assert_true
      (reporter, hold_active,
       "TE-PC1 must retain independent document observation authority.");

    editor.on_focus_in (null);

    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       cim_status = Cim.C.Text.Ok and then
       snapshot.revision /= Cim.C.Text.NO_REVISION and then
       snapshot.activation_epoch /= Cim.C.Text.NO_ACTIVATION and then
       snapshot.text_start = 0 and then
       snapshot.document_extent = 3 and then
       snapshot.selection.anchor_offset = 0 and then
       snapshot.selection.focus_offset = 0 and then
       snapshot.text.len = 0,
       "Focused Text_Editor must expose a valid bounded Cim snapshot before surrounding staging finishes.");

    Clair.Test.Assertions.assert_true
      (reporter,
       cim_key.event_type = Cim.CIM_KEY_EVENT_PRESS and then
       cim_key.source_key.model_id =
         Cim.CIM_INPUT_MODEL_EVDEV_SOURCE_KEY_V1 and then
       cim_key.source_key.value = 30 and then
       cim_key.logical_key.model_id =
         Cim.CIM_INPUT_MODEL_XKB_LOGICAL_KEY_V1 and then
       cim_key.logical_key.value = Character'Pos ('a') and then
       cim_key.logical_key.coverage = Cim.CIM_OBSERVATION_COMPLETE and then
       cim_key.modifiers.standard_known =
         (Cim.CIM_STANDARD_MOD_SHIFT or Cim.CIM_STANDARD_MOD_CTRL) and then
       cim_key.modifiers.standard_active = Cim.CIM_STANDARD_MOD_SHIFT and then
       cim_key.modifiers.model_id = Cim.CIM_INPUT_MODEL_XKB_MODIFIER_V1 and then
       cim_key.modifiers.model_known = 16#FF# and then
       cim_key.modifiers.model_active = 16#01# and then
       cim_key.modifiers.model_coverage = Cim.CIM_OBSERVATION_PARTIAL,
       "Text_Editor key ingress must preserve canonical model-qualified facts at the Cim boundary.");

    replacement := Interfaces.C.Strings.New_String ("XYZJUNK");
    edits (0) :=
      (target      => (start_offset => 0, end_offset => 1),
       replacement => (data => replacement, len => 3));
    transaction :=
      (expected_revision => snapshot.revision,
       activation_epoch  => snapshot.activation_epoch,
       edits             => edits (0)'Unchecked_Access,
       edits_len         => 1,
       selection         => (anchor_offset => 3, focus_offset => 3),
       composition       =>
         (state             => Cim.C.Text.No_Composition,
          attributes_len    => 0,
          replacement_range => (start_offset => 0, end_offset => 0),
          selection         => (anchor_offset => 0, focus_offset => 0),
          text              =>
            (data => Interfaces.C.Strings.Null_Ptr, len => 0),
          attributes        => null));

    TE_Tester.apply_cim_text_transaction_for_test
      (editor.all, transaction'Unchecked_Access, cim_status);
    Interfaces.C.Strings.Free (replacement);
    replacement := Interfaces.C.Strings.Null_Ptr;
    Clair.Test.Assertions.assert_true
      (reporter, cim_status = Cim.C.Text.Ok,
       "Text_Editor must accept one valid Cim V3 transaction.");

    Document.read
      (hold,
       0,
       5,
       data,
       next_offset,
       captured_revision,
       complete,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       document_status = Document.Success and then
       complete and then next_offset = 5 and then
       UString.To_String (data) = "XYZbc",
       "Cim transaction bytes must commit atomically into the retained document.");

    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       cim_status = Cim.C.Text.Ok and then
       snapshot.document_extent = 5 and then
       snapshot.selection.anchor_offset = 3 and then
       snapshot.selection.focus_offset = 3,
       "Post-transaction Cim snapshot must publish the new global extent and selection.");

    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.accept_generated_text_for_test (editor.all, "!"),
       "Generated text ingress must commit through the active Text_Editor authority.");

    Document.read
      (hold,
       0,
       6,
       data,
       next_offset,
       captured_revision,
       complete,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       document_status = Document.Success and then
       complete and then next_offset = 6 and then
       UString.To_String (data) = "XYZ!bc",
       "Generated text must use the same canonical document mutation path.");

    TE_Tester.begin_focus_deactivation_for_test (editor.all);
    Clair.Test.Assertions.assert_true
      (reporter,
       not TE_Tester.accept_generated_text_for_test (editor.all, "?"),
       "Generic generated text must stop when focus deactivation begins.");

    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       cim_status = Cim.C.Text.Ok and then
       snapshot.activation_epoch /= Cim.C.Text.NO_ACTIVATION and then
       snapshot.selection.anchor_offset = 4 and then
       snapshot.selection.focus_offset = 4,
       "The exact Cim context must retain snapshot authority through synchronous focus deactivation.");

    replacement := Interfaces.C.Strings.New_String ("?");
    edits (0) :=
      (target =>
         (start_offset => snapshot.selection.focus_offset,
          end_offset   => snapshot.selection.focus_offset),
       replacement => (data => replacement, len => 1));
    transaction :=
      (expected_revision => snapshot.revision,
       activation_epoch  => snapshot.activation_epoch,
       edits             => edits (0)'Unchecked_Access,
       edits_len         => 1,
       selection =>
         (anchor_offset => snapshot.selection.focus_offset + 1,
          focus_offset  => snapshot.selection.focus_offset + 1),
       composition =>
         (state             => Cim.C.Text.No_Composition,
          attributes_len    => 0,
          replacement_range => (start_offset => 0, end_offset => 0),
          selection         => (anchor_offset => 0, focus_offset => 0),
          text              =>
            (data => Interfaces.C.Strings.Null_Ptr, len => 0),
          attributes        => null));

    TE_Tester.apply_cim_text_transaction_for_test
      (editor.all, transaction'Unchecked_Access, cim_status);
    Interfaces.C.Strings.Free (replacement);
    replacement := Interfaces.C.Strings.Null_Ptr;
    Clair.Test.Assertions.assert_true
      (reporter, cim_status = Cim.C.Text.Ok,
       "The exact Cim context must admit its final V3 transaction while the closing activation is live.");

    Document.read
      (hold,
       0,
       7,
       data,
       next_offset,
       captured_revision,
       complete,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       document_status = Document.Success and then
       complete and then next_offset = 7 and then
       UString.To_String (data) = "XYZ!?bc",
       "A final synchronous Cim deactivation transaction must commit before activation closure.");

    editor.on_focus_out (null);
    Clair.Test.Assertions.assert_true
      (reporter,
       not TE_Tester.accept_generated_text_for_test (editor.all, "?"),
       "Generated text must remain rejected after Text_Editor activation closes.");

    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter, cim_status = Cim.C.Text.Stale_Activation,
       "Late Cim snapshot callbacks must observe stale activation after focus-out.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_cim_ingress_integration;

  procedure test_unconsumed_xkb_printable_key_commits_text
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold : Document.Hold;
    hold_active : Boolean := False;
    editor : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    before_revision : Document.Revision := Document.NO_REVISION;
    captured_revision : Document.Revision := Document.NO_REVISION;
    data : UString.Unbounded_String;
    next_offset : Document.Offset := 0;
    complete : Boolean := False;
    event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.No_Standard_Key,
             model_id => Guiyom.Events.XKB_LOGICAL_KEY_MODEL_V1,
             value => Character'Pos ('x'),
             coverage => Guiyom.Events.Complete),
          modifiers =>
            (standard_known =>
               Guiyom.Events.STANDARD_MOD_CTRL or
               Guiyom.Events.STANDARD_MOD_ALT,
             standard_active => 0,
             others => <>),
          others => <>),
       others => <>);

    procedure cleanup is
    begin
      if hold_active then
        Document.release (hold);
        hold_active := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic
      (context, 3, "abc", False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Direct typing fixture document must open.");

    editor := TE.create (context);
    Document.acquire_hold (context, hold, document_status);
    hold_active := document_status = Document.Success;
    Clair.Test.Assertions.assert_true
      (reporter, hold_active,
       "Direct typing fixture must retain document observation authority.");

    editor.on_focus_in (null);
    before_revision := Document.current_revision (hold);

    -- Deterministically model an English-mode Cim provider declining this key.
    -- The key observation remains separate; compatibility text then enters the
    -- existing generated-text transaction path.
    TE_Tester.close_cim_admission_for_test (editor.all);
    editor.on_key_press (event'Access);

    Document.read
      (hold,
       0,
       4,
       data,
       next_offset,
       captured_revision,
       complete,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       document_status = Document.Success and then
       complete and then
       next_offset = 4 and then
       captured_revision /= before_revision and then
       UString.To_String (data) = "xabc" and then
       TE_Tester.input_document_revision_for_test (editor.all) =
         captured_revision,
       "A Cim-declined printable XKB key must commit once through " &
       "Text_Editor's separate text ingress.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_unconsumed_xkb_printable_key_commits_text;

  procedure test_unconsumed_edit_keys_use_bounded_text_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    initial_text : constant String :=
      String'
        (1 => 'A',
         2 => Character'Val (16#F0#),
         3 => Character'Val (16#9F#),
         4 => Character'Val (16#98#),
         5 => Character'Val (16#80#),
         6 => 'B');
    context : Document.Context;
    hold : Document.Hold;
    hold_active : Boolean := False;
    editor : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    snapshot : Guiyom.Text_Input.Snapshot;
    data : UString.Unbounded_String;
    next_offset : Document.Offset := 0;
    captured_revision : Document.Revision := Document.NO_REVISION;
    complete : Boolean := False;

    procedure cleanup is
    begin
      if hold_active then
        Document.release (hold);
        hold_active := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;

    procedure press (key : Guiyom.Events.Standard_Key) is
      event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key =>
           (logical_key => (standard => key, others => <>),
            others => <>),
         others => <>);
    begin
      editor.on_key_press (event'Access);
    end press;

    procedure assert_state
      (expected_text : String;
       expected_caret : Guiyom.Text_Input.Offset;
       message : String)
    is
    begin
      Document.read
        (hold,
         0,
         Document.Offset (expected_text'Length),
         data,
         next_offset,
         captured_revision,
         complete,
         document_status);
      TE_Tester.capture_text_snapshot_for_test
        (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter,
         document_status = Document.Success and then
         complete and then
         next_offset = Document.Offset (expected_text'Length) and then
         UString.To_String (data) = expected_text and then
         text_status = Guiyom.Text_Input.Applied and then
         snapshot.selection.anchor_offset = expected_caret and then
         snapshot.selection.focus_offset = expected_caret and then
         TE_Tester.input_document_revision_for_test (editor.all) =
           captured_revision,
         message);
    end assert_state;
  begin
    Document_Tester.open_synthetic
      (context, Document.Offset (initial_text'Length), initial_text, False,
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Edit-key fixture document must open.");

    editor := TE.create (context);
    Document.acquire_hold (context, hold, document_status);
    hold_active := document_status = Document.Success;
    Clair.Test.Assertions.assert_true
      (reporter, hold_active,
       "Edit-key fixture must retain document observation authority.");

    editor.on_focus_in (null);
    TE_Tester.input_authority_for_test (editor.all, revision, activation);
    transaction.expected_revision := revision;
    transaction.activation_epoch := activation;
    transaction.selection := (anchor_offset => 5, focus_offset => 5);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "Edit-key fixture must position the collapsed caret after the 4-byte scalar.");

    TE_Tester.close_cim_admission_for_test (editor.all);

    press (Guiyom.Events.Standard_Backspace);
    assert_state
      ("AB", 1,
       "Backspace must delete exactly the preceding 4-byte UTF-8 scalar.");

    press (Guiyom.Events.Standard_Delete);
    assert_state
      ("A", 1,
       "Delete must remove exactly the following scalar at the collapsed caret.");

    press (Guiyom.Events.Standard_Enter);
    assert_state
      (String'(1 => 'A', 2 => Character'Val (10)), 2,
       "Enter at the collapsed caret must commit exactly one LF text edit.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_unconsumed_edit_keys_use_bounded_text_authority;

  procedure test_window_cim_focus_projection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    document_status : Document.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    pointer_revision : Guiyom.Text_Input.Revision;
    pointer_activation : Guiyom.Text_Input.Activation_Epoch;
    cim_status : Cim.C.Text.Status;
    snapshot : aliased Cim.C.Text.Snapshot :=
      (text             =>
         (data => Interfaces.C.Strings.Null_Ptr, len => 0),
       text_start       => 0,
       document_extent  => 0,
       revision         => Cim.C.Text.NO_REVISION,
       activation_epoch => Cim.C.Text.NO_ACTIVATION,
       selection        => (anchor_offset => 0, focus_offset => 0));

    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 96),
       title               => "Text Editor Cim focus projection");

    Document_Tester.open_synthetic
      (context, 3, "abc", False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Cim focus projection fixture document must open.");

    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    Clair.Test.Assertions.assert_true
      (reporter,
       editor.is_focused and then
       TE_Tester.cim_provider_focused_for_test (editor.all) and then
       input_revision /= Guiyom.Text_Input.NO_REVISION and then
       activation /= Guiyom.Text_Input.NO_ACTIVATION and then
       editor.is_focus_visible,
       "Keyboard-visible Window focus must publish the exact Text_Editor to Cim only after logical focus activation.");

    window.request_widget_focus
      (Guiyom.Widget.Widget_Access(editor), show_indicator => False);
    TE_Tester.input_authority_for_test
      (editor.all, pointer_revision, pointer_activation);
    Clair.Test.Assertions.assert_true
      (reporter,
       editor.is_focused and then
       not editor.is_focus_visible and then
       TE_Tester.cim_provider_focused_for_test (editor.all) and then
       pointer_revision = input_revision and then
       pointer_activation = activation,
       "Pointer presentation hides the focus-visible state without " &
       "restarting input authority; the editor has no decorative ring.");

    window.request_widget_focus
      (Guiyom.Widget.Widget_Access(editor), show_indicator => True);
    Clair.Test.Assertions.assert_true
      (reporter,
       editor.is_focused and then editor.is_focus_visible and then
       TE_Tester.cim_provider_focused_for_test (editor.all),
       "Keyboard-visible presentation restores its state without a " &
       "logical focus handoff or an editor chrome requirement.");

    window.request_widget_focus (null);
    Clair.Test.Assertions.assert_true
      (reporter,
       not editor.is_focused and then
       not TE_Tester.cim_provider_focused_for_test (editor.all),
       "Window focus replacement must retire the external Cim focus projection.");

    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter, cim_status = Cim.C.Text.Stale_Activation,
       "Retired Window text focus must close the exact Text_Editor activation before later Cim callbacks.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_window_cim_focus_projection;

  procedure test_window_focus_stages_initial_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    document_status : Document.Status;
    before, after : Viewport_Snapshot;
    paused : Boolean := False;
    primary_diagnostic, cleanup_diagnostic : UString.Unbounded_String;

    procedure report_failures is
    begin
      Ada.Text_IO.Put_Line
        ("Initial viewport lifecycle status:" &
         Clair.Status.Code'Image (Guiyom.Session.get_lifecycle_failure_status (session)));
      if editor /= null and then
         Guiyom.Session.Tester.blocking_work_is_idle_for_test (session)
      then
        TE_Tester.staging_failures_for_test
          (editor.all, primary_diagnostic, cleanup_diagnostic);
        Ada.Text_IO.Put_Line ("Initial viewport staging primary: " &
          UString.To_String (primary_diagnostic));
        Ada.Text_IO.Put_Line ("Initial viewport staging cleanup: " &
          UString.To_String (cleanup_diagnostic));
      end if;
    end report_failures;

    procedure cleanup is
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds (20);
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      -- A failed pause assertion must not retire Window/Session storage
      -- while its admitted worker still holds the exact staging lease.
      if session_initialized then
        while not Guiyom.Session.Tester.blocking_work_is_idle_for_test (session)
          and then Ada.Real_Time.Clock < deadline
        loop
          delay 0.001;
        end loop;
        if not Guiyom.Session.Tester.blocking_work_is_idle_for_test (session)
        then
          raise Program_Error with
            "Initial viewport cleanup: admitted staging work remains active";
        end if;
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 96),
       title               => "Text Editor automatic initial viewport");

    Document_Tester.open_synthetic
      (context, 7, "abc" & ASCII.LF & "def", False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Automatic viewport fixture document must open.");

    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 96));

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));
    paused := TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all);
    capture (editor.all, before);

    Clair.Test.Assertions.assert_true
      (reporter,
       paused and then
       before.request_generation /= 0 and then
       before.line_count = 0,
       "First arranged Window focus must asynchronously admit an initial viewport request without caller staging.");

    -- Turn focus over while the first request is outside LCBS.  The old seed
    -- must become stale, while the returning focus re-admits the current
    -- unpublished anchor instead of leaving the editor permanently blank.
    window.request_widget_focus (null);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));

    TE_Tester.resume_viewport_staging_for_test (editor.all);
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      delay 0.001;
    end loop;
    capture (editor.all, after);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) and then
       after.line_count > 0 and then
       after.first_line_start = 0 and then
       after.viewport_height = 96 and then
       after.document_revision /= Document.NO_REVISION,
       "Initial focus staging must recover across focus turnover and publish the bounded viewport through the existing Session worker without Reset-to-Top.");

    if Guiyom.Session.Tester.blocking_failure_pending_for_test (session) then
      report_failures;
    end if;
    window.request_widget_focus (null);
    cleanup;
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line ("Initial viewport originating exception: " &
        Ada.Exceptions.Exception_Information (failure));
      begin report_failures; exception when others => null; end;
      begin
        cleanup;
      exception
        when cleanup_failure : others =>
          Ada.Text_IO.Put_Line ("Initial viewport final cleanup: " &
            Ada.Exceptions.Exception_Information (cleanup_failure));
      end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end test_window_focus_stages_initial_viewport;

  procedure test_repeated_window_focus_stages_initial_viewport
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    for iteration in 1 .. 100 loop
      begin
        test_window_focus_stages_initial_viewport (reporter);
      exception
        when others =>
          Ada.Text_IO.Put_Line ("Initial viewport repetition:" &
            Positive'Image (iteration));
          raise;
      end;
    end loop;
  end test_repeated_window_focus_stages_initial_viewport;

  procedure test_composition_projection_is_bounded_and_overflow_safe
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_TIB : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(2 ** 42);
    EIGHT_GIB : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(2 ** 33);
    composition : Guiyom.Text_Input.Composition;
    status : Guiyom.Text_Input.Status;
    span_count : Natural;
    projected_extent : Guiyom.Text_Input.Offset;
    kinds : TE_Tester.Projection_Kind_Array;
    projected_starts : TE_Tester.Projection_Offset_Array;
    projected_ends   : TE_Tester.Projection_Offset_Array;
    source_starts    : TE_Tester.Projection_Offset_Array;
    source_ends      : TE_Tester.Projection_Offset_Array;
  begin
    composition.active := True;
    composition.replacement_range :=
      (start_offset => EIGHT_GIB,
       end_offset   => FOUR_TIB - 16);
    composition.text := UString.To_Unbounded_String
      ("x" & Character'Val (10) & "y");

    TE_Tester.composition_projection_for_test
      (FOUR_TIB,
       composition,
       status,
       span_count,
       projected_extent,
       kinds,
       projected_starts,
       projected_ends,
       source_starts,
       source_ends);

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Applied and then
       span_count = 3 and then
       projected_extent = EIGHT_GIB + 19 and then
       kinds = [0, 1, 0] and then
       projected_starts =
         [0, EIGHT_GIB, EIGHT_GIB + 3] and then
       projected_ends =
         [EIGHT_GIB, EIGHT_GIB + 3, EIGHT_GIB + 19] and then
       source_starts =
         [0, 0, FOUR_TIB - 16] and then
       source_ends =
         [EIGHT_GIB, 3, FOUR_TIB],
       "A huge replacement must collapse to three O(1) projection spans.");

    composition.replacement_range := (start_offset => 0, end_offset => 0);
    composition.text := UString.To_Unbounded_String ("x");
    TE_Tester.composition_projection_for_test
      (Guiyom.Text_Input.Offset'Last,
       composition,
       status,
       span_count,
       projected_extent,
       kinds,
       projected_starts,
       projected_ends,
       source_starts,
       source_ends);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Limit_Exceeded and then span_count = 0,
       "Projected extent overflow must fail before publishing projection spans.");

    composition := (others => <>);
    TE_Tester.composition_projection_for_test
      (FOUR_TIB,
       composition,
       status,
       span_count,
       projected_extent,
       kinds,
       projected_starts,
       projected_ends,
       source_starts,
       source_ends);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Applied and then
       span_count = 1 and then
       projected_extent = FOUR_TIB and then
       kinds (1) = 0 and then
       source_starts (1) = 0 and then
       source_ends (1) = Interfaces.Unsigned_64(FOUR_TIB),
       "Inactive composition must preserve one committed projection span.");
  end test_composition_projection_is_bounded_and_overflow_safe;

  procedure test_composition_change_restages_and_reanchors_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window  : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    transaction : Guiyom.Text_Input.Transaction;
    continuity_replacement : Guiyom.Text_Input.Transaction;
    replacement : Guiyom.Text_Input.Transaction;
    clear_composition : Guiyom.Text_Input.Transaction;
    continuity_edit : Guiyom.Text_Input.Transaction;
    committed_edit : Guiyom.Text_Input.Transaction;
    focus_composition : Guiyom.Text_Input.Transaction;
    before, automatic, inflight_view, continuity_view : Viewport_Snapshot;
    explicit_view, final_view : Viewport_Snapshot;
    committed_view, committed_inflight, committed_continuity : Viewport_Snapshot;
    invalidated_view, recovered_view : Viewport_Snapshot;
    focus_projection, focus_restored : Viewport_Snapshot;
    gate : aliased Blocking_Gate;
    saturation_gate : aliased Blocking_Gate;
    batch : Guiyom.Render_Commands.Batch;
    measure_result : Guiyom.Measure_Result;
    idle : Boolean := False;

    procedure wait_until_idle is
    begin
      idle := False;
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor viewport restage work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      gate.release_all;
      saturation_gate.release_all;
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'unchecked_access,
       initial_client_size => (width => 320, height => 128),
       title               => "Text Editor composition restage");

    Document_Tester.open_synthetic
      (context,
       9,
       "aa" & Character'Val (10) &
       "bb" & Character'Val (10) &
       "cc" & Character'Val (10),
       False,
       document_status);
    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 128));
    editor.set_viewport_anchor (3, 0, viewport_status);
    capture (editor.all, before);

    editor.on_focus_in (null);
    wait_until_idle;
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.selection := (anchor_offset => 0, focus_offset => 0);
    transaction.composition.active := True;
    transaction.composition.replacement_range :=
      (start_offset => 2, end_offset => 8);
    transaction.composition.text := UString.To_Unbounded_String
      ("X" & Character'Val (10) & "Y");
    transaction.composition.selection := (anchor_offset => 0, focus_offset => 3);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    wait_until_idle;
    capture (editor.all, automatic);

    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       text_status = Guiyom.Text_Input.Applied and then
       automatic.published_generation > before.published_generation and then
       automatic.request_generation = automatic.published_generation and then
       automatic.first_line_start = 0 and then
       TE_Tester.projection_active_for_test (editor.all),
       "Composition publication must asynchronously restage and boundedly re-anchor a hidden viewport line without caller staging.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    continuity_replacement.expected_revision := input_revision;
    continuity_replacement.activation_epoch := activation;
    continuity_replacement.selection := (anchor_offset => 0, focus_offset => 0);
    continuity_replacement.composition.active := True;
    continuity_replacement.composition.replacement_range :=
      (start_offset => 2, end_offset => 8);
    continuity_replacement.composition.text := UString.To_Unbounded_String
      ("P" & Character'Val (10) & "S");
    continuity_replacement.composition.selection :=
      (anchor_offset => 0, focus_offset => 3);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, continuity_replacement, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Composition continuity fixture must pause an admitted replacement stage.");

    capture (editor.all, inflight_view);
    Guiyom.Render_Commands.clear (batch);
    editor.draw (batch);
    editor.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measure_result := editor.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       inflight_view.published_generation = automatic.published_generation and then
       inflight_view.document_revision = automatic.document_revision and then
       paragraph_command_count (batch) = automatic.line_count and then
       measure_result.minimum.height > 0,
       "An admitted composition replacement must retain the last complete " &
       "presentation until its atomic replacement is ready.");

    Guiyom.Render_Commands.clear (batch);
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_until_idle;
    capture (editor.all, continuity_view);
    Clair.Test.Assertions.assert_true
      (reporter,
       continuity_view.published_generation > automatic.published_generation and then
       continuity_view.document_revision = automatic.document_revision and then
       TE_Tester.projection_active_for_test (editor.all),
       "The admitted replacement must atomically supersede the retained frame.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    replacement.expected_revision := input_revision;
    replacement.activation_epoch := activation;
    replacement.selection := (anchor_offset => 0, focus_offset => 0);
    replacement.composition.active := True;
    replacement.composition.replacement_range :=
      (start_offset => 2, end_offset => 8);
    replacement.composition.text := UString.To_Unbounded_String
      ("Q" & Character'Val (10) & "R");
    replacement.composition.selection := (anchor_offset => 0, focus_offset => 3);

    occupy_blocking_workers (session, gate);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, replacement, text_status);
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, explicit_view);
    gate.release_all;
    wait_until_idle;
    capture (editor.all, final_view);

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       viewport_status = TE.Presented and then
       explicit_view.request_generation = explicit_view.published_generation and then
       final_view.request_generation = explicit_view.request_generation and then
       final_view.published_generation = explicit_view.published_generation and then
       final_view.first_line_start = 0 and then
       TE_Tester.projection_active_for_test (editor.all),
       "A queued composition restage must not supersede a newer explicit viewport request.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    clear_composition.expected_revision := input_revision;
    clear_composition.activation_epoch := activation;
    clear_composition.selection := (anchor_offset => 0, focus_offset => 0);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, clear_composition, text_status);
    wait_until_idle;
    capture (editor.all, committed_view);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       committed_view.document_revision /= Document.NO_REVISION and then
       not TE_Tester.projection_active_for_test (editor.all),
       "Composition retirement must asynchronously restore a committed viewport before admission-failure testing.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    continuity_edit.expected_revision := input_revision;
    continuity_edit.activation_epoch := activation;
    continuity_edit.edits.append
      (Guiyom.Text_Input.Edit'
         (target => (start_offset => 0, end_offset => 0),
          replacement => UString.To_Unbounded_String ("Y")));
    continuity_edit.selection := (anchor_offset => 1, focus_offset => 1);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, continuity_edit, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Committed-text continuity fixture must pause an admitted replacement stage.");

    capture (editor.all, committed_inflight);
    Guiyom.Render_Commands.clear (batch);
    editor.draw (batch);
    editor.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measure_result := editor.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       committed_inflight.published_generation =
         committed_view.published_generation and then
       committed_inflight.document_revision =
         committed_view.document_revision and then
       paragraph_command_count (batch) = committed_view.line_count and then
       measure_result.minimum.height > 0,
       "An admitted committed-text replacement must retain the last complete " &
       "presentation until its atomic replacement is ready.");

    Guiyom.Render_Commands.clear (batch);
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_until_idle;
    capture (editor.all, committed_continuity);
    Clair.Test.Assertions.assert_true
      (reporter,
       committed_continuity.published_generation >
         committed_view.published_generation and then
       committed_continuity.document_revision /=
         committed_view.document_revision and then
       not TE_Tester.projection_active_for_test (editor.all),
       "The admitted committed-text replacement must atomically supersede " &
       "the retained frame.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    committed_edit.expected_revision := input_revision;
    committed_edit.activation_epoch := activation;
    committed_edit.edits.append
      (Guiyom.Text_Input.Edit'
         (target => (start_offset => 0, end_offset => 0),
          replacement => UString.To_Unbounded_String ("Z")));
    committed_edit.selection := (anchor_offset => 1, focus_offset => 1);

    saturate_blocking_work (session, saturation_gate);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, committed_edit, text_status);
    capture (editor.all, invalidated_view);
    editor.draw (batch);
    editor.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measure_result := editor.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       invalidated_view.document_revision = Document.NO_REVISION and then
       invalidated_view.published_generation =
         committed_continuity.published_generation and then
       paragraph_command_count (batch) = 0 and then
       measure_result.minimum.height = 0 and then
       measure_result.preferred.height = 0,
       "Rejected automatic restage admission must revoke old committed viewport provenance so draw and measure fail closed.");

    Guiyom.Render_Commands.clear (batch);
    saturation_gate.release_all;
    wait_until_idle;
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, recovered_view);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       recovered_view.document_revision /= Document.NO_REVISION and then
       recovered_view.published_generation =
         recovered_view.request_generation and then
       recovered_view.published_generation >
         invalidated_view.published_generation,
       "An explicit viewport request must recover normally after bounded restage admission rejection.");

    -- The rejected committed edit also rejected its input-window refresh.
    -- Re-enter focus only to refresh bounded text authority before exercising
    -- the separate Focus_Out composition-retirement path.
    editor.on_focus_out (null);
    editor.on_focus_in (null);
    wait_until_idle;
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    focus_composition.expected_revision := input_revision;
    focus_composition.activation_epoch := activation;
    focus_composition.selection := (anchor_offset => 1, focus_offset => 1);
    focus_composition.composition.active := True;
    focus_composition.composition.replacement_range :=
      (start_offset => 1, end_offset => 1);
    focus_composition.composition.text := UString.To_Unbounded_String
      ("M" & Character'Val (10) & "N");
    focus_composition.composition.selection :=
      (anchor_offset => 0, focus_offset => 3);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, focus_composition, text_status);
    wait_until_idle;
    capture (editor.all, focus_projection);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       focus_projection.document_revision /= Document.NO_REVISION and then
       TE_Tester.projection_active_for_test (editor.all),
       "Refocused composition must publish a projected viewport before focus-retirement validation.");

    editor.on_focus_out (null);
    wait_until_idle;
    capture (editor.all, focus_restored);
    Clair.Test.Assertions.assert_true
      (reporter,
       focus_restored.document_revision /= Document.NO_REVISION and then
       focus_restored.published_generation =
         focus_restored.request_generation and then
       focus_restored.published_generation >
         focus_projection.published_generation and then
       not TE_Tester.projection_active_for_test (editor.all),
       "Focus_Out must retire composition and asynchronously restore the committed viewport without caller staging.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_composition_change_restages_and_reanchors_viewport;


  procedure test_admitted_restage_stale_failure_revokes_transition_frame
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    transaction : Guiyom.Text_Input.Transaction;
    current_document_revision : Document.Revision := Document.NO_REVISION;
    before, inflight, failed_view : Viewport_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    measure_result : Guiyom.Measure_Result;
    idle : Boolean := False;

    procedure wait_until_idle is
    begin
      idle := False;
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor stale-restage fixture did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 128),
       title               => "Text Editor stale restage");

    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Stale-restage fixture document must open.");

    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access (editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 128));
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, before);

    editor.on_focus_in (null);
    wait_until_idle;
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target => (start_offset => 0, end_offset => 0),
          replacement => UString.To_Unbounded_String ("Y")));
    transaction.selection := (anchor_offset => 1, focus_offset => 1);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Stale-restage fixture must pause an admitted replacement worker.");

    capture (editor.all, inflight);
    Guiyom.Render_Commands.clear (batch);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       inflight.published_generation = before.published_generation and then
       paragraph_command_count (batch) = before.line_count,
       "An admitted replacement may retain the last complete frame only " &
       "while its exact worker still owns forward progress.");

    current_document_revision :=
      TE_Tester.input_document_revision_for_test (editor.all);
    Document.replace_range
      (context,
       current_document_revision,
       0,
       0,
       "Z",
       document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "External mutation must invalidate the admitted replacement authority.");

    Guiyom.Render_Commands.clear (batch);
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_until_idle;
    capture (editor.all, failed_view);
    editor.draw (batch);
    editor.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measure_result := editor.get_measure_result;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed_view.document_revision = Document.NO_REVISION and then
       failed_view.published_generation = before.published_generation and then
       paragraph_command_count (batch) = 0 and then
       measure_result.minimum.height = 0 and then
       measure_result.preferred.height = 0,
       "A stale admitted replacement must revoke transition continuity and " &
       "fail closed instead of retaining an obsolete frame.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_admitted_restage_stale_failure_revokes_transition_frame;


  procedure test_stale_restage_preserves_newer_complete_publication
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    transaction, selection_only : Guiyom.Text_Input.Transaction;
    before, newer, drained : Viewport_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    measure_result : Guiyom.Measure_Result;
    gate : aliased Blocking_Gate;

    procedure wait_until_idle is
      idle : Boolean := False;
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor supersession fixture did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      gate.release_all;
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    window := Guiyom.Widget.Window.create
      (context             => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 128),
       title               => "Text Editor publication supersession");

    Document_Tester.open_synthetic
      (context, 4, "abc" & Character'Val (10), False, document_status);
    Clair.Test.Assertions.assert_true
      (reporter, document_status = Document.Success,
       "Supersession fixture document must open.");

    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access (editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 128));
    editor.set_viewport_anchor (0, 0, viewport_status);
    editor.on_focus_in (null);
    wait_until_idle;
    capture (editor.all, before);
    Clair.Test.Assertions.assert_true
      (reporter, viewport_status = TE.Presented and then before.line_count > 0,
       "Supersession fixture must establish a complete viewport.");

    -- Keep both workers occupied without filling the pending queue. The text
    -- replacement is admitted, but cannot settle before the newer publication.
    occupy_blocking_workers (session, gate);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'
         (target => (start_offset => 0, end_offset => 0),
          replacement => UString.To_Unbounded_String ("Y")));
    transaction.selection := (anchor_offset => 1, focus_offset => 1);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "The queued text replacement must commit before selection supersession.");

    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);
    selection_only.expected_revision := input_revision;
    selection_only.activation_epoch := activation;
    selection_only.selection := (anchor_offset => 2, focus_offset => 2);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, selection_only, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "Selection-only input must advance authority while old restage is queued.");

    -- Public synchronous staging supplies an exact deterministic newer
    -- publication without another worker or a test-only production injection.
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, newer);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       newer.published_generation > before.published_generation and then
       newer.document_revision =
         TE_Tester.input_document_revision_for_test (editor.all) and then
       paragraph_command_count (batch) = newer.line_count,
       "A newer current-document viewport must publish before old work settles.");

    Guiyom.Render_Commands.clear (batch);
    gate.release_all;
    wait_until_idle;
    capture (editor.all, drained);
    editor.draw (batch);
    editor.measure
      ((horizontal =>
          (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical =>
          (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measure_result := editor.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       drained.published_generation = newer.published_generation and then
       drained.document_revision = newer.document_revision and then
       drained.paragraph_resource_count = newer.paragraph_resource_count and then
       paragraph_command_count (batch) = newer.line_count and then
       measure_result.minimum.height > 0 and then
       measure_result.preferred.height > 0,
       "Older restage settlement must not revoke a newer complete publication.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_stale_restage_preserves_newer_complete_publication;

  procedure test_composition_presentation_paints_local_ranges
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String :=
      Character'Val (16#F0#) & Character'Val (16#9F#) &
      Character'Val (16#98#) & Character'Val (16#80#);
    composition_text : constant String :=
      "X" & emoji & "Y" & Character'Val (10) & "Z";
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Reference_Provider.get_factory;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    native_snapshot : Guiyom.Text_Input.Snapshot;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    transaction : Guiyom.Text_Input.Transaction;
    caret_transaction : Guiyom.Text_Input.Transaction;
    batch : Guiyom.Render_Commands.Batch;

    procedure cleanup is
    begin
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context,
       6,
       "ab" & Character'Val (10) & "cd" & Character'Val (10),
       False,
       document_status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 2));
    editor.set_viewport_anchor (0, 0, viewport_status);

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.selection := (anchor_offset => 0, focus_offset => 0);
    transaction.composition.active := True;
    transaction.composition.replacement_range :=
      (start_offset => 1, end_offset => 4);
    transaction.composition.text :=
      UString.To_Unbounded_String (composition_text);
    transaction.composition.selection :=
      (anchor_offset => 1, focus_offset => 6);
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'
         (kind         => Guiyom.Text_Input.Highlight,
          start_offset => 0,
          end_offset   => 5));
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'
         (kind         => Guiyom.Text_Input.Highlight,
          start_offset => 6,
          end_offset   => 8));
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'
         (kind         => Guiyom.Text_Input.Underline,
          start_offset => 5,
          end_offset   => 8));

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, viewport_status);
    editor.draw (batch);

    declare
      first_highlight  : constant Guiyom.Render_Commands.Command :=
        nth_float_rect (batch, 1);
      second_highlight : constant Guiyom.Render_Commands.Command :=
        nth_float_rect (batch, 2);
      first_underline  : constant Guiyom.Render_Commands.Command :=
        nth_float_rect (batch, 3);
      second_underline : constant Guiyom.Render_Commands.Command :=
        nth_float_rect (batch, 4);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         document_status = Document.Success and then
         text_status = Guiyom.Text_Input.Applied and then
         viewport_status = TE.Presented and then
         paragraph_command_count (batch) = 2 and then
         caret_command_count (batch) = 4 and then
         Natural(batch.commands.Length) = 10 and then
         batch.commands(1).action = Guiyom.Render_Commands.Rect and then
         batch.commands(4).action = Guiyom.Render_Commands.Rect_As_Float and then
         batch.commands(5).action =
           Guiyom.Render_Commands.Rect_As_Float and then
         batch.commands(6).action = Guiyom.Render_Commands.Draw_Paragraph and then
         batch.commands(7).action =
           Guiyom.Render_Commands.Draw_Paragraph and then
         batch.commands(8).action =
           Guiyom.Render_Commands.Rect_As_Float and then
         batch.commands(9).action = Guiyom.Render_Commands.Rect_As_Float,
         "Projected composition presentation must publish highlight underlays before two visible paragraphs and underline overlays after them.");

      Clair.Test.Assertions.assert_true
        (reporter,
         first_highlight.rx_f = 1.0 and then
         first_highlight.ry_f = 0.0 and then
         first_highlight.rw_f = 4.0 and then
         first_highlight.rh_f = 1.0 and then
         second_highlight.rx_f = 0.0 and then
         second_highlight.ry_f = 1.0 and then
         second_highlight.rw_f = 1.0 and then
         second_highlight.rh_f = 1.0,
         "Composition selection and overlapping Highlight attributes must merge in composition-local byte space, map through UTF-16 geometry, and clip across LF.");

      Clair.Test.Assertions.assert_true
        (reporter,
         first_underline.rx_f = 4.0 and then
         first_underline.ry_f = 0.0 and then
         first_underline.rw_f = 1.0 and then
         first_underline.rh_f = 1.0 and then
         second_underline.rx_f = 0.0 and then
         second_underline.ry_f = 1.0 and then
         second_underline.rw_f = 1.0 and then
         second_underline.rh_f = 1.0,
         "Composition Underline attributes must clip to each visible projected paragraph without treating LF as drawable text.");
    end;

    Guiyom.Render_Commands.clear (batch);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    caret_transaction.expected_revision := input_revision;
    caret_transaction.activation_epoch := activation;
    caret_transaction.selection := (anchor_offset => 0, focus_offset => 0);
    caret_transaction.composition.active := True;
    caret_transaction.composition.replacement_range :=
      (start_offset => 1, end_offset => 4);
    caret_transaction.composition.text :=
      UString.To_Unbounded_String (composition_text);
    caret_transaction.composition.selection :=
      (anchor_offset => 7, focus_offset => 7);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, caret_transaction, text_status);
    editor.set_viewport_anchor (0, 0, viewport_status);
    editor.draw (batch);

    declare
      composition_caret : constant Guiyom.Render_Commands.Command :=
        nth_float_rect (batch, 1);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         text_status = Guiyom.Text_Input.Applied and then
         viewport_status = TE.Presented and then
         paragraph_command_count (batch) = 2 and then
         caret_command_count (batch) = 1 and then
         composition_caret.rx_f = 0.0 and then
         composition_caret.ry_f = 1.0 and then
         composition_caret.rw_f = 1.0 and then
         composition_caret.rh_f = 1.0,
         "Collapsed composition-local selection must render one caret at the projected position after LF rather than a document-domain caret.");
    end;

    TE_Tester.capture_text_snapshot_for_test
      (editor.all, native_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       native_snapshot.multiline and then
       native_snapshot.composition.active and then
       UString.To_String (native_snapshot.composition.text) = composition_text and then
       native_snapshot.caret.available and then
       native_snapshot.caret.rectangle.x = 0 and then
       native_snapshot.caret.rectangle.y = 1,
       "Native observation must expose exact composition and its projected caret.");
    editor.arrange ((x => 0, y => 0, width => 320, height => 3));
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, native_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then
       not native_snapshot.caret.available,
       "Resize must invalidate native composition geometry before restaging.");
    editor.arrange ((x => 0, y => 0, width => 320, height => 2));

    Guiyom.Render_Commands.clear (batch);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    declare
      clear_transaction : Guiyom.Text_Input.Transaction;
    begin
      clear_transaction.expected_revision := input_revision;
      clear_transaction.activation_epoch := activation;
      clear_transaction.selection := (anchor_offset => 0, focus_offset => 0);
      TE_Tester.apply_text_transaction_for_test
        (editor.all, clear_transaction, text_status);
    end;
    editor.set_viewport_anchor (0, 0, viewport_status);
    editor.draw (batch);

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       viewport_status = TE.Presented and then
       paragraph_command_count (batch) = 2 and then
       caret_command_count (batch) = 0,
       "Composition retirement must clear all derived selection, attribute, and composition-caret presentation geometry.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_composition_presentation_paints_local_ranges;

  procedure test_projected_viewport_stages_composition_without_hidden_bytes
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_TIB : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(2 ** 42);
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease   : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    document_status : Document.Status;
    viewport_status : TE.Viewport_Status;
    transaction : Guiyom.Text_Input.Transaction;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    text_status : Guiyom.Text_Input.Status;
    replacement_status : Guiyom.Text_Input.Status;
    next_input_revision : Guiyom.Text_Input.Revision;
    next_activation : Guiyom.Text_Input.Activation_Epoch;
    replacement_transaction : Guiyom.Text_Input.Transaction;
    snapshot : Viewport_Snapshot;
    first_start, first_segment_start, first_segment_end :
      Guiyom.Text_Input.Offset;
    second_start, second_segment_start, second_segment_end :
      Guiyom.Text_Input.Offset;
    first_y, second_y : Guiyom.Coord;
    first_height, second_height : Guiyom.Extent;
    first_valid, second_valid : Boolean;

    procedure cleanup is
    begin
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_equal_integer
      (reporter, Integer(profile_status), Integer(Clair.Status.OK),
       "Projected viewport test must acquire the Skia profile.");
    if profile_status /= Clair.Status.OK then
      cleanup;
      return;
    end if;

    Document_Tester.open_synthetic
      (context, Document.Offset(FOUR_TIB), "A", False, document_status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 128));

    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.selection := (anchor_offset => 0, focus_offset => 0);
    transaction.composition.active := True;
    transaction.composition.replacement_range :=
      (start_offset => 2, end_offset => FOUR_TIB - 16);
    transaction.composition.text := UString.To_Unbounded_String
      ("x" & Character'Val (10) & "y");
    transaction.composition.selection :=
      (anchor_offset => 0, focus_offset => 3);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, viewport_status);
    capture (editor.all, snapshot);
    TE_Tester.projected_line_for_test
      (editor.all, 1,
       first_start, first_segment_start, first_segment_end,
       first_y, first_height, first_valid);
    TE_Tester.projected_line_for_test
      (editor.all, 2,
       second_start, second_segment_start, second_segment_end,
       second_y, second_height, second_valid);

    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       viewport_status = TE.Presented and then
       TE_Tester.projection_active_for_test (editor.all) and then
       snapshot.line_count = 2 and then
       snapshot.paragraph_resource_count = 2 and then
       snapshot.staged_bytes = 20 and then
       first_valid and then second_valid and then
       first_start = 0 and then first_segment_start = 0 and then
       first_segment_end = 3 and then
       second_start = 4 and then second_segment_start = 4 and then
       second_segment_end = 21 and then
       second_y >= first_y + Guiyom.Coord(first_height) and then
       second_height > 0,
       "Projected viewport must render composition LF and skip the 4 TiB hidden replacement by coordinate.");

    editor.place_caret_at (0, 0, viewport_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Not_Ready,
       "Document caret hit testing must not interpret projected presentation offsets as document offsets.");

    TE_Tester.input_authority_for_test
      (editor.all, next_input_revision, next_activation);
    replacement_transaction.expected_revision := next_input_revision;
    replacement_transaction.activation_epoch := next_activation;
    replacement_transaction.selection := (anchor_offset => 0, focus_offset => 0);
    replacement_transaction.composition.active := True;
    replacement_transaction.composition.replacement_range :=
      (start_offset => 2, end_offset => FOUR_TIB - 16);
    replacement_transaction.composition.text := UString.To_Unbounded_String
      ("q" & Character'Val (10) & "r");
    replacement_transaction.composition.selection :=
      (anchor_offset => 0, focus_offset => 3);

    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 0, 0);
      stale_result : TE.Viewport_Status;
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Projected viewport work must retain immutable composition state outside LCBS.");

      TE_Tester.apply_text_transaction_for_test
        (editor.all, replacement_transaction, replacement_status);
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (stale_result);

      Clair.Test.Assertions.assert_true
        (reporter,
         replacement_status = Guiyom.Text_Input.Applied and then
         stale_result = TE.Stale,
         "Replacing composition during projected staging must preserve old-state lifetime and reject stale publication.");
    end;

    editor.set_viewport_anchor (0, 0, viewport_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       viewport_status = TE.Presented and then
       TE_Tester.projection_active_for_test (editor.all),
       "Fresh projected staging must recover after stale composition work is fenced out.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_projected_viewport_stages_composition_without_hidden_bytes;

  procedure test_composition_projection_read_skips_hidden_range
    (reporter : in out Clair.Test.Reporter.Context)
  is
    FOUR_TIB : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(2 ** 42);
    EIGHT_GIB : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(2 ** 33);
    context : Document.Context;
    hold : Document.Hold;
    document_status : Document.Status;
    composition : Guiyom.Text_Input.Composition;
    text : UString.Unbounded_String;
    next_projected : Guiyom.Text_Input.Offset;
    complete : Boolean;
    result : TE.Viewport_Status;
  begin
    Document_Tester.open_synthetic
      (context, Document.Offset(FOUR_TIB), "A", False, document_status);
    Document.acquire_hold (context, hold, document_status);

    composition.active := True;
    composition.replacement_range :=
      (start_offset => EIGHT_GIB,
       end_offset   => FOUR_TIB - 16);
    composition.text := UString.To_Unbounded_String
      ("x" & Character'Val (10) & "y");

    TE_Tester.read_composition_projection_for_test
      (hold,
       Document.INITIAL_REVISION,
       FOUR_TIB,
       composition,
       EIGHT_GIB - 2,
       8,
       text,
       next_projected,
       complete,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Presented and then complete and then
       next_projected = EIGHT_GIB + 6 and then
       UString.To_String (text) =
         "AAx" & Character'Val (10) & "yAAA",
       "Projected read must jump from prefix through composition to the far suffix without materializing the hidden range.");

    TE_Tester.read_composition_projection_for_test
      (hold,
       Document.INITIAL_REVISION + 1,
       FOUR_TIB,
       composition,
       EIGHT_GIB - 2,
       8,
       text,
       next_projected,
       complete,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Stale and then UString.Length (text) = 0 and then
       next_projected = EIGHT_GIB - 2 and then not complete,
       "Projected read must reject stale document authority before publishing bytes.");

    TE_Tester.read_composition_projection_for_test
      (hold,
       Document.INITIAL_REVISION,
       FOUR_TIB,
       composition,
       0,
       Guiyom.Text_Input.Offset(TE_Tester.max_segment_bytes_for_test) + 1,
       text,
       next_projected,
       complete,
       result);
    Clair.Test.Assertions.assert_true
      (reporter,
       result = TE.Limit_Exceeded and then UString.Length (text) = 0,
       "Projected read must preserve the Text Editor segment byte ceiling.");

    Document.release (hold);
    Document.close (context);
  exception
    when others =>
      if Document.is_active (hold) then
        Document.release (hold);
      end if;
      Document.close (context);
      raise;
  end test_composition_projection_read_skips_hidden_range;

  procedure test_text_transaction_commits_document_and_input_atomically
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    transaction : Guiyom.Text_Input.Transaction;
    selection_only : Guiyom.Text_Input.Transaction;
    status : Guiyom.Text_Input.Status;
    document_status : Document.Status;
    input_revision : Guiyom.Text_Input.Revision;
    next_revision  : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    next_activation : Guiyom.Text_Input.Activation_Epoch;
    selection : Guiyom.Text_Input.Selection;
    composition_active : Boolean;
    composition_text_bytes : Natural;
    composition_replace_start : Guiyom.Text_Input.Offset;
    composition_replace_end   : Guiyom.Text_Input.Offset;
    composition_attribute_count : Natural;
    data : UString.Unbounded_String;
    next : Document.Offset;
    document_revision : Document.Revision;
    complete : Boolean;
  begin
    Document_Tester.open_synthetic
      (context, 6, "abcdef", False, document_status);
    Document.acquire_hold (context, hold, document_status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'(target => (start_offset => 1, end_offset => 3),
        replacement => UString.To_Unbounded_String ("XY")));
    transaction.selection := (anchor_offset => 1, focus_offset => 3);
    transaction.composition.active := True;
    transaction.composition.replacement_range :=
      (start_offset => 1, end_offset => 3);
    transaction.composition.text := UString.To_Unbounded_String ("pre");
    transaction.composition.selection :=
      (anchor_offset => 0, focus_offset => 3);
    transaction.composition.attributes.append
      (Guiyom.Text_Input.Presentation'(kind => Guiyom.Text_Input.Underline,
        start_offset => 0,
        end_offset => 3));

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, status);
    Document.read
      (hold, 0, 6, data, next, document_revision, complete, document_status);
    TE_Tester.input_authority_for_test
      (editor.all, next_revision, next_activation);
    TE_Tester.input_state_for_test
      (editor.all,
       selection,
       composition_active,
       composition_text_bytes,
       composition_replace_start,
       composition_replace_end,
       composition_attribute_count);

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Applied and then
       document_status = Document.Success and then complete and then
       UString.To_String (data) = "aXYdef" and then
       document_revision = Document.INITIAL_REVISION + 1 and then
       next_revision = input_revision + 1 and then
       next_activation = activation and then
       selection.anchor_offset = 1 and then selection.focus_offset = 3 and then
       composition_active and then composition_text_bytes = 3 and then
       composition_replace_start = 1 and then
       composition_replace_end = 3 and then
       composition_attribute_count = 1 and then
       Document_Tester.tree_is_valid (hold),
       "One transaction must atomically publish document edits and owned input state.");

    stage_input_window_for_test (session, editor.all, 1, 3);
    selection_only.expected_revision := next_revision;
    selection_only.activation_epoch := activation;
    selection_only.selection := (anchor_offset => 0, focus_offset => 0);
    TE_Tester.apply_text_transaction_for_test
      (editor.all, selection_only, status);
    TE_Tester.input_authority_for_test
      (editor.all, next_revision, next_activation);
    TE_Tester.input_state_for_test
      (editor.all,
       selection,
       composition_active,
       composition_text_bytes,
       composition_replace_start,
       composition_replace_end,
       composition_attribute_count);

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Applied and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1 and then
       next_revision = input_revision + 2 and then
       selection.anchor_offset = 0 and then selection.focus_offset = 0 and then
       not composition_active,
       "Selection-only publication must advance input revision without inventing a document revision.");

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Stale_Revision and then
       Document.current_revision (hold) = Document.INITIAL_REVISION + 1,
       "A stale input revision must reject the entire transaction without document mutation.");

    editor.on_focus_out (null);
    selection_only.expected_revision := next_revision;
    TE_Tester.apply_text_transaction_for_test
      (editor.all, selection_only, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Stale_Activation,
       "Focus-out must reject transactions carrying the closed activation.");

    if session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
    destroy_editor (editor);
    Document.release (hold);
    Document.close (context);
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      destroy_editor (editor);
      Document.release (hold);
      Document.close (context);
      raise;
  end test_text_transaction_commits_document_and_input_atomically;

  procedure test_text_transaction_rejects_post_edit_scalar_split
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    transaction : Guiyom.Text_Input.Transaction;
    status : Guiyom.Text_Input.Status;
    document_status : Document.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    euro : constant String :=
      Character'Val (16#E2#) & Character'Val (16#82#) &
      Character'Val (16#AC#);
  begin
    Document_Tester.open_synthetic (context, 2, "ab", False, document_status);
    Document.acquire_hold (context, hold, document_status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'(target => (start_offset => 1, end_offset => 1),
        replacement => UString.To_Unbounded_String (euro)));
    transaction.selection := (anchor_offset => 2, focus_offset => 2);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Invalid_Range and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "A post-edit selection inside UTF-8 must fail before document/input publication.");

    if session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
    destroy_editor (editor);
    Document.release (hold);
    Document.close (context);
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      destroy_editor (editor);
      Document.release (hold);
      Document.close (context);
      raise;
  end test_text_transaction_rejects_post_edit_scalar_split;

  procedure test_text_transaction_preserves_external_storage_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    transaction : Guiyom.Text_Input.Transaction;
    status : Guiyom.Text_Input.Status;
    document_status : Document.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
  begin
    Document_Tester.open_synthetic (context, 4, "abcd", False, document_status);
    Document.acquire_hold (context, hold, document_status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    Document_Tester.set_fail_reads_for_test (context, True);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'(target => (start_offset => 1, end_offset => 1),
        replacement => UString.To_Unbounded_String ("X")));
    transaction.selection := (anchor_offset => 2, focus_offset => 2);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, status);
    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.External_Failure and then
       Document.current_revision (hold) = Document.INITIAL_REVISION and then
       not Document.is_dirty (hold),
       "Source I/O failure must remain an external text failure without mutation.");

    if session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
    destroy_editor (editor);
    Document.release (hold);
    Document.close (context);
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      destroy_editor (editor);
      Document.release (hold);
      Document.close (context);
      raise;
  end test_text_transaction_preserves_external_storage_failure;

  procedure test_text_transaction_rejects_document_change_after_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold    : Document.Hold;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    transaction : Guiyom.Text_Input.Transaction;
    status : Guiyom.Text_Input.Status;
    document_status : Document.Status;
    input_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    data : UString.Unbounded_String;
    next : Document.Offset;
    revision : Document.Revision;
    complete : Boolean;
  begin
    Document_Tester.open_synthetic (context, 4, "abcd", False, document_status);
    Document.acquire_hold (context, hold, document_status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test
      (editor.all, input_revision, activation);

    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 0, "Q", document_status);

    transaction.expected_revision := input_revision;
    transaction.activation_epoch := activation;
    transaction.edits.append
      (Guiyom.Text_Input.Edit'(target => (start_offset => 1, end_offset => 1),
        replacement => UString.To_Unbounded_String ("X")));
    transaction.selection := (anchor_offset => 2, focus_offset => 2);

    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, status);
    Document.read
      (hold, 0, 5, data, next, revision, complete, document_status);

    Clair.Test.Assertions.assert_true
      (reporter,
       status = Guiyom.Text_Input.Stale_Revision and then
       document_status = Document.Success and then complete and then
       UString.To_String (data) = "Qabcd" and then
       revision = Document.INITIAL_REVISION + 1 and then
       Document_Tester.tree_is_valid (hold),
       "A transaction must stay bound to the document revision seen by its staged snapshot.");

    if session_initialized then
      Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      session_initialized := False;
    end if;
    destroy_editor (editor);
    Document.release (hold);
    Document.close (context);
  exception
    when others =>
      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
      destroy_editor (editor);
      if Document.is_active (hold) then
        Document.release (hold);
      end if;
      Document.close (context);
      raise;
  end test_text_transaction_rejects_document_change_after_snapshot;

  procedure test_input_window_staging_rejects_stale_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor  : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    status  : Document.Status;
    accepted : Boolean := False;
    idle     : Boolean := False;
    baseline : Input_Window_Snapshot;
    stale    : Input_Window_Snapshot;
    fresh    : Input_Window_Snapshot;

    procedure wait_until_idle is
    begin
      for attempt in 1 .. 10_000 loop
        pragma Unreferenced (attempt);
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      if not idle then
        raise Program_Error with
          "Text Editor stale input-window work did not become idle";
      end if;
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    end wait_until_idle;

    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_input_window_staging_for_test (editor.all);
      end if;
      if session_initialized then
        wait_until_idle;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Document_Tester.open_synthetic (context, 8_192, "A", False, status);
    editor := TE.create (context);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'unchecked_access, 0, 128);
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "Baseline input-window request must be admitted.");
    wait_until_idle;
    capture_input_window (editor.all, baseline);

    TE_Tester.pause_next_input_window_staging_for_test (editor.all);
    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'unchecked_access, 0, 256);
    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then
       TE_Tester.wait_for_input_window_staging_pause_for_test (editor.all),
       "Input-window staging must pause after document I/O and outside Widget LCBS.");

    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 0, "B", status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Document.Success,
       "The document mutation must advance revision while input staging is paused.");

    TE_Tester.resume_input_window_staging_for_test (editor.all);
    wait_until_idle;
    capture_input_window (editor.all, stale);
    Clair.Test.Assertions.assert_true
      (reporter,
       stale.request_generation > stale.published_generation and then
       stale.published_generation = baseline.published_generation and then
       stale.document_revision = baseline.document_revision and then
       stale.focus = baseline.focus,
       "Stale input-window work must not replace the previous committed semantic snapshot.");

    accepted := TE_Tester.request_input_window_async_for_test
      (editor.all, session'unchecked_access, 0, 257);
    Clair.Test.Assertions.assert_true
      (reporter, accepted,
       "A fresh input-window request must remain admissible after stale rejection.");
    wait_until_idle;
    capture_input_window (editor.all, fresh);
    Clair.Test.Assertions.assert_true
      (reporter,
       fresh.valid and then
       fresh.request_generation = fresh.published_generation and then
       fresh.published_generation > stale.published_generation and then
       fresh.document_revision = Document.INITIAL_REVISION + 1 and then
       fresh.focus = 257,
       "Fresh staging must publish only against the advanced document revision.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_input_window_staging_rejects_stale_revision;

  type Wheel_Snapshot is record
    active : Boolean := False;
    request_id : Interfaces.Unsigned_64 := 0;
    remaining_delta : Long_Long_Integer := 0;
    status : TE.Viewport_Status := TE.Not_Ready;
  end record;

  procedure capture_wheel (editor : in out TE.Object; snapshot : out Wheel_Snapshot) is
  begin
    TE_Tester.wheel_state_for_test
      (editor, snapshot.active, snapshot.request_id, snapshot.remaining_delta, snapshot.status);
  end capture_wheel;

  procedure wait_wheel_idle (session : in out Guiyom.Session.Context) is
  begin
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      delay 0.001;
    end loop;
    if not Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) then
      raise Program_Error with "Text Editor wheel work did not settle";
    end if;
  end wait_wheel_idle;

  procedure test_line_wheel_bursts_and_large_offsets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    base : constant Document.Offset := Document.Offset(2 ** 42);
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    snapshot, after_rejection : Wheel_Snapshot;
    viewport : Viewport_Snapshot;
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, base + 16_384, "a" & ASCII.LF, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 3));
    editor.set_viewport_anchor (base, 0, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then accepted and then
       TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Wheel work must pause outside LCBS with an exact 4 TiB viewport.");
    for index in 1 .. 1_000 loop
      pragma Unreferenced (index);
      accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
      if not accepted then
        raise Program_Error with "Same-direction bounded wheel burst was not retained";
      end if;
    end loop;
    capture_wheel (editor.all, snapshot);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.active and then snapshot.remaining_delta = 1_001 and then
       viewport.first_line_start = base,
       "One paused owner must retain a thousand same-direction inputs while LCBS stays responsive.");
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, -1);
    capture_wheel (editor.all, after_rejection);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after_rejection = snapshot,
       "Rejected reversal must preserve the entire accepted wheel request.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, Integer'Last);
    capture_wheel (editor.all, after_rejection);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after_rejection = snapshot,
       "Aggregate overflow rejection must not alter accepted deltas or generation.");
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, viewport.first_line_start = base + 2_002 and then
       not snapshot.active and then snapshot.remaining_delta = 0 and then
       snapshot.status = TE.Presented,
       "Coalesced wheel chunks must publish all accepted lines above 4 TiB without narrowing.");

    editor.set_viewport_anchor (Document.Offset(2 ** 32), 0, result);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, -1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = Document.Offset(2 ** 32) - 2,
       "Backward wheel discovery must preserve the 4 GiB boundary.");
    editor.set_viewport_anchor (base, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 3, Guiyom.Events.Logical_Distance);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = base + 6,
       "Logical-distance discovery must preserve exact document offsets above 4 TiB.");
    TE_Tester.exhaust_wheel_generation_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then viewport.first_line_start = base + 6,
       "Exhausted request identity must reject new wheel work without wrap or viewport change.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_line_wheel_bursts_and_large_offsets;

  procedure test_line_wheel_pending_and_saturation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    line_start : constant Document.Offset := Document.MAX_READ_BYTES * 20 + 257;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    work_status : Clair.Status.Code;
    viewport : Viewport_Snapshot;
    wheel_state : Wheel_Snapshot;
    procedure cleanup is
    begin
      gate.release_all;
      if item /= null then
        Free_Blocking_Item (item);
      end if;
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, line_start + 2, "x", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, line_start - 1, line_start,
       String'(1 => ASCII.LF), status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (line_start, 0, result);
    occupy_blocking_workers (session, gate);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -1, horizontal => -1);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then accepted,
       "One long-line wheel request must retain admission behind occupied workers.");
    for index in 1 .. 7 loop
      pragma Unreferenced (index);
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work (session, item, accepted);
      if work_status /= Clair.Status.OK or else not accepted or else item /= null then
        raise Program_Error with "Wheel fixture failed to fill remaining bounded admission";
      end if;
    end loop;
    gate.release_all;
    Clair.Test.Assertions.assert_true
      (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Admitted wheel discovery must run without blocking unrelated Session work.");
    for attempt in 1 .. 2_000 loop
      pragma Unreferenced (attempt);
      exit when gate.entered_count = 9;
      delay 0.001;
    end loop;
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, gate.entered_count = 9 and then viewport.first_line_start = line_start,
       "All unrelated accepted jobs and LCBS observations must progress while wheel I/O is paused.");
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel_state);
    Clair.Test.Assertions.assert_true
      (reporter, viewport.first_line_start = 0 and then not wheel_state.active and then
       wheel_state.status = TE.Presented,
       "One wheel input must automatically complete more than twenty bounded discovery quanta.");

    editor.set_viewport_anchor (line_start, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -1, Guiyom.Events.Logical_Distance);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel_state);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = 0 and then
       viewport.vertical_residual = 0 and then wheel_state.status = TE.Presented,
       "Distance input must preserve long-line discovery progress through unpublished neighbor measurement.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_line_wheel_pending_and_saturation;

  procedure test_line_wheel_stale_publication
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    wheel_state, after_rejection : Wheel_Snapshot;
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_wheel_completion_for_test (editor.all);
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 128, "a" & ASCII.LF, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_wheel_completion_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1, horizontal => -1);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_wheel_completion_pause_for_test (editor.all),
       "Wheel completion must retain the exact publication returned by staging.");
    capture_wheel (editor.all, wheel_state);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1, horizontal => -1);
    capture_wheel (editor.all, after_rejection);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after_rejection = wheel_state,
       "Input during unadopted viewport staging must reject without altering accepted wheel intent.");
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 40, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "A newer explicit viewport request must be admitted before the old wheel finishes.");
      TE_Tester.resume_wheel_completion_for_test (editor.all);
      wait_wheel_idle (session);
      capture_wheel (editor.all, wheel_state);
      capture (editor.all, viewport);
      Clair.Test.Assertions.assert_true
        (reporter, not wheel_state.active and then wheel_state.status = TE.Stale and then
         viewport.first_line_start = 2 and then
         viewport.request_generation /= viewport.published_generation,
         "Old wheel completion must reject a newer unpublished request instead of adopting its authority.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
    exception
      when others =>
        TE_Tester.resume_wheel_completion_for_test (editor.all);
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        raise;
    end;
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then viewport.first_line_start = 40,
       "The newer explicit viewport must preserve its own publication after stale wheel retirement.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1, horizontal => -1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = 42,
       "A fresh same-delta request must remain usable after stale completion rejection.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_line_wheel_stale_publication;

  procedure test_line_wheel_limits_and_teardown
    (reporter : in out Clair.Test.Reporter.Context)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    wheel_state : Wheel_Snapshot;
    widget : Guiyom.Widget.Widget_Access := null;
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 20, "a" & ASCII.LF, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    saturate_blocking_work (session, gate);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
    capture_wheel (editor.all, wheel_state);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then not wheel_state.active and then
       wheel_state.status = TE.Resource_Limited and then viewport.first_line_start = 0,
       "Rejected initial admission must preserve the committed viewport and release its reservation.");
    gate.release_all;
    wait_wheel_idle (session);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, Integer'Last);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel_state);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then not wheel_state.active and then
       wheel_state.status = TE.Presented and then viewport.first_line_start = 20,
       "Extreme positive wheel input must clamp at known EOF in bounded work.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -Integer'Last);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = 0,
       "Extreme negative wheel input must clamp at BOF without overflow.");
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Retirement fixture must hold an admitted wheel outside LCBS.");
    widget := Guiyom.Widget.Widget_Access(editor);
    Guiyom.Widget.destroy (widget);
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    editor := null;
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, widget = null,
       "Widget retirement and Session drain must consume the wheel hold without stale publication.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_line_wheel_limits_and_teardown;

  procedure test_line_wheel_invalidation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Invalidation_Kind is (Document_Change, Geometry_Change, Theme_Change, Factory_Change);
    procedure check (kind : Invalidation_Kind; unit : Guiyom.Events.Scroll_Unit) is
      factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Viewport_Snapshot;
      wheel_state : Wheel_Snapshot;
      procedure cleanup is
      begin
        if editor /= null then
          TE_Tester.resume_viewport_staging_for_test (editor.all);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, 64, "a" & ASCII.LF, False, status);
      editor := TE.create (context, factory);
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      editor.set_viewport_anchor (0, 0, result);
      capture (editor.all, before);
      TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access, 1, unit, horizontal => -1);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then accepted and then
         TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Invalidation fixture must pause admitted wheel discovery outside LCBS.");
      case kind is
        when Document_Change =>
          Document.replace_range (context, Document.INITIAL_REVISION, 0, 0, "z", status);
        when Geometry_Change =>
          editor.arrange ((x => 0, y => 0, width => 320, height => 2));
        when Theme_Change =>
          TE_Tester.invalidate_theme_for_test (editor.all);
        when Factory_Change =>
          Guiyom.Widget.bind_text_layout_factory (editor.all, null);
      end case;
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture (editor.all, after);
      capture_wheel (editor.all, wheel_state);
      Clair.Test.Assertions.assert_true
        (reporter, not wheel_state.active and then wheel_state.status = TE.Stale and then
         after.published_generation = before.published_generation,
         "Changed document, geometry, Theme, or factory must retire stale wheel work without publication.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Invalidation_Kind loop
      check (kind, Guiyom.Events.Scroll_Lines);
      check (kind, Guiyom.Events.Logical_Distance);
    end loop;
  end test_line_wheel_invalidation;

  procedure check_line_wheel_staging_budget
    (reporter : in out Clair.Test.Reporter.Context; unit : Guiyom.Events.Scroll_Unit)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    wheel_state : Wheel_Snapshot;
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 2_000, "a" & ASCII.LF, False, status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320,
                     height => Guiyom.Coord(Document.MAX_LINE_ANCHORS + 1)));
    editor.set_viewport_anchor (2_000, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -Integer'Last, unit);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel_state);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then accepted and then
       not wheel_state.active and then wheel_state.status = TE.Resource_Limited and then
       viewport.first_line_start > 0,
       "Discarded over-budget viewport staging must terminate without replaying an unresumable candidate.");
    cleanup;
  exception
    when others => cleanup; raise;
  end check_line_wheel_staging_budget;

  procedure test_line_wheel_staging_budget
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_line_wheel_staging_budget (reporter, Guiyom.Events.Scroll_Lines);
    check_line_wheel_staging_budget (reporter, Guiyom.Events.Logical_Distance);
  end test_line_wheel_staging_budget;

  procedure check_line_wheel_session_shutdown
    (reporter : in out Clair.Test.Reporter.Context; unit : Guiyom.Events.Scroll_Unit)
  is
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access := Reference_Provider.get_factory;
    line_start : constant Document.Offset := 4 * Document.MAX_READ_BYTES + 257;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    wheel_state : Wheel_Snapshot;
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, line_start + 2, "x", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, line_start - 1, line_start,
       String'(1 => ASCII.LF), status);
    editor := TE.create (context, factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (line_start, 0, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -1, unit, horizontal => -1);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Shutdown fixture must hold an admitted resumable wheel quantum outside LCBS.");
    declare
      state : aliased Finalizer_State;
      finalizer : Session_Finalizer (session'Unchecked_Access, state'Unchecked_Access);
      admission_closed : Boolean := False;
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        admission_closed := not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (session);
        exit when admission_closed;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, admission_closed and then not state.is_done,
         "Session shutdown must close continuation admission before joining a paused wheel quantum.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        exit when state.is_done;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, state.is_done and then not state.has_failed,
         "Shutdown must cancel remaining wheel discovery and join its retained owner.");
    exception
      when others =>
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        raise;
    end;
    initialized := False;
    capture_wheel (editor.all, wheel_state);
    Clair.Test.Assertions.assert_true
      (reporter, not wheel_state.active and then wheel_state.status = TE.Closed,
       "Cancelled wheel continuation must leave no pending intent after Session drain.");
    cleanup;
  exception
    when others => cleanup; raise;
  end check_line_wheel_session_shutdown;

  procedure test_line_wheel_session_shutdown
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_line_wheel_session_shutdown (reporter, Guiyom.Events.Scroll_Lines);
    check_line_wheel_session_shutdown (reporter, Guiyom.Events.Logical_Distance);
  end test_line_wheel_session_shutdown;

  procedure test_horizontal_wheel_pairs
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    wheel : Wheel_Snapshot;
    width : Guiyom.Extent;
    published_width : Guiyom.Extent;
    h : Guiyom.Extent;
    text : constant String := String'(1 .. 100 => 'a') &
      ASCII.LF & "bb" & ASCII.LF & "ccc";

    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;

    procedure move
      (x : Integer;
       y : Integer;
       unit : Guiyom.Events.Scroll_Unit;
       anchor : Document.Offset;
       expected_h : Guiyom.Extent)
    is
    begin
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access, y, unit, x);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_wheel (editor.all, wheel);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, h);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then not wheel.active and then
         wheel.status = TE.Presented and then
         viewport.first_line_start = anchor and then h = expected_h,
         "Wheel pairs preserve units, local stops and independent axes.");
    end move;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(text'Length), text, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 10, 1));
    editor.set_viewport_anchor (0, 0, result);
    move (1, 0, Guiyom.Events.Scroll_Lines, 0, 40);
    move (3, 0, Guiyom.Events.Logical_Distance, 0, 43);
    move (-1, 0, Guiyom.Events.Scroll_Lines, 0, 3);
    move (1, 1, Guiyom.Events.Scroll_Lines, 101, 3);
    move (-2, 0, Guiyom.Events.Logical_Distance, 101, 1);
    move (1, 1, Guiyom.Events.Scroll_Lines, 104, 1);
    move (2, 1, Guiyom.Events.Logical_Distance, 104, 1);
    move (-Integer'Last, 0, Guiyom.Events.Logical_Distance, 104, 0);
    move (2, -Integer'Last, Guiyom.Events.Logical_Distance, 0, 2);
    move (-2, 0, Guiyom.Events.Logical_Distance, 0, 0);
    editor.arrange ((0, 0, 1, 1));
    editor.set_viewport_anchor (0, 0, result);
    move (1, 0, Guiyom.Events.Logical_Distance, 0, 1);
    move (Integer'Last, 0, Guiyom.Events.Scroll_Lines, 0, 100);
    move (-1, 0, Guiyom.Events.Logical_Distance, 0, 99);
    editor.arrange ((0, 0, 0, 1));
    editor.set_viewport_anchor (0, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Scroll_Lines, 1);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then h = 99 and then
       viewport.first_line_start = 0,
       "Zero-width diagonal admission preserves both axes.");
    editor.arrange ((0, 0, 10, 1));
    editor.set_viewport_anchor (0, 0, result);
    move (1, 0, Guiyom.Events.Logical_Distance, 0, 99);
    move (-1, 0, Guiyom.Events.Logical_Distance, 0, 98);
    move (0, 1, Guiyom.Events.Scroll_Lines, 101, 98);
    move (-Integer'Last, 0, Guiyom.Events.Scroll_Lines, 101, 0);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_horizontal_wheel_pairs;

  procedure test_horizontal_wheel_promotion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    before : Viewport_Snapshot;
    wheel : Wheel_Snapshot;
    caret : Caret_Snapshot;
    held : array (1 .. 10) of Natural := [others => 0];
    width : Guiyom.Extent;
    published_width : Guiyom.Extent;
    h : Guiyom.Extent;
    counts : Reference_Provider.Diagnostic_Snapshot;
    text : constant String := String'(1 .. stride => 'a') & "bcdef";

    procedure cleanup is
    begin
      for slot of held loop
        if slot /= 0 then
          TE_Tester.release_staging_slot_for_test (editor.all, slot);
          slot := 0;
        end if;
      end loop;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(text'Length), text, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, -1,
       Guiyom.Events.Scroll_Lines, 1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then h = 40 and then
       viewport.first_line_start = 0 and then viewport.line_count = 2,
       "BOF diagonal still promotes and publishes its horizontal axis.");
    editor.place_caret_at (Guiyom.Coord(stride) - 40, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then
       caret.position = Document.Offset(stride) and then
       caret.affinity = Guiyom.Text_Layout.Downstream,
       "Wheel promotion preserves half-open paragraph seam ownership.");
    for slot of held loop
      slot := TE_Tester.reserve_staging_slot_for_test (editor.all);
      if slot = 0 then
        raise Program_Error with "Missing stage reservation";
      end if;
    end loop;
    capture (editor.all, before);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, 1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then wheel.status = TE.Resource_Limited and then
       h = 40 and then
       viewport.published_generation = before.published_generation,
       "Staging pressure discards a whole horizontal candidate.");
    for slot of held loop
      TE_Tester.release_staging_slot_for_test (editor.all, slot);
      slot := 0;
    end loop;
    counts := Reference_Provider.diagnostics;
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, Reference_Provider.diagnostics.compute_attempts =
       counts.compute_attempts,
       "Returned stage capacity cannot retry discarded horizontal input.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, -Integer'Last);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then h = 0 and then viewport.line_count = 2,
       "Left wheel recovery preserves the committed complete rows.");
    destroy_editor (editor);
    Document.close (context);
    Document_Tester.open_synthetic
      (context, Document.Offset(2 ** 42), "a", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, 0, 3, "bb" & ASCII.LF, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, before);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Scroll_Lines, 1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then wheel.status = TE.Resource_Limited and then
       viewport.published_generation = before.published_generation and then
       viewport.first_line_start = 0 and then h = 0,
       "Rejected extreme-row promotion cannot partially publish diagonal V.");
    counts := Reference_Provider.diagnostics;
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, Reference_Provider.diagnostics.compute_attempts =
       counts.compute_attempts,
       "Exhausted wheel promotion has no maintenance retry.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Scroll_Lines, -1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_wheel (editor.all, wheel);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then wheel.status = TE.Presented and then
       viewport.first_line_start = 3 and then viewport.line_count = 1,
       "Negative wheel retains prefix recovery for an extreme row.");
    editor.place_caret_at (7, 0, result);
    editor.on_focus_in (null);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then h = 1,
       "Extreme prefix fixture establishes nonzero keyboard placement.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, -1);
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then h = 0 and then viewport.line_count = 1,
       "Left wheel reaches zero without scanning an extreme prefix suffix.");
    cleanup;
    counts := Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, counts.live_layouts = 0 and then
       counts.live_paragraph_resources = 0 and then
       counts.provider_references = 0,
       "Wheel promotion and rejection return all retained resources.");
  exception
    when others => cleanup; raise;
  end test_horizontal_wheel_promotion;

  procedure test_horizontal_wheel_chunk_stop
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    viewport : Viewport_Snapshot;
    width : Guiyom.Extent;
    published_width : Guiyom.Extent;
    h : Guiyom.Extent;
    text : Ada.Strings.Unbounded.Unbounded_String;

    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    for row in 0 .. 300 loop
      Ada.Strings.Unbounded.Append
        (text, String'(1 .. (if row = 256 then 10 else 100) => 'a'));
      if row < 300 then Ada.Strings.Unbounded.Append (text, ASCII.LF); end if;
    end loop;
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(Ada.Strings.Unbounded.Length (text)),
       Ada.Strings.Unbounded.To_String (text), False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 300,
       Guiyom.Events.Scroll_Lines, 1);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then h = 3 and then
       viewport.first_line_start = Document.Offset(300 * 101 - 90),
       "Each bounded pair uses its own resolved rows; later V preserves H.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_horizontal_wheel_chunk_stop;

  procedure test_horizontal_wheel_pair_coalescing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    viewport : Viewport_Snapshot;
    before : Wheel_Snapshot;
    after : Wheel_Snapshot;
    width : Guiyom.Extent;
    published_width : Guiyom.Extent;
    h : Guiyom.Extent;
    gate : aliased Blocking_Gate;
    counts : Reference_Provider.Diagnostic_Snapshot;

    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if item /= null then
        TE_Tester.release_distance_work_for_test (item);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Reference_Provider.set_content_line_heights (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 1_000, "a", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Logical_Distance, 1);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then
       TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Pair discovery pauses after freezing its horizontal quantum.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, 2);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "New X coalesces during paused discovery.");
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    Clair.Test.Assertions.assert_true
      (reporter, h = 3 and then viewport.vertical_residual = 1,
       "Completion consumes only frozen X and retains later accepted X.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, -3);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "The next independent gesture can reverse X.");
    editor.set_viewport_anchor (0, 0, result);
    item := TE_Tester.make_distance_work_for_test (editor.all, 300, 1);
    item.run_blocking;
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    capture_wheel (editor.all, before);
    Clair.Test.Assertions.assert_true
      (reporter, before.active and then before.remaining_delta = 44 and then
       viewport.vertical_residual = 256 and then h = 1,
       "One pair quantum consumes X while retaining bounded vertical work.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, -1);
    capture_wheel (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after = before,
       "Consumed-axis reversal cannot change a still-active pair.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Scroll_Lines, 1);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted, "Mixed-unit pair cannot replace pending work.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, Integer'Last,
       Guiyom.Events.Logical_Distance, 7);
    capture_wheel (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after = before,
       "Vertical overflow rejects its horizontal component atomically.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, 2);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "Same-sign X can join remaining vertical work.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Logical_Distance, Integer'Last);
    capture_wheel (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then after = before,
       "Horizontal overflow rejects its vertical component atomically.");
    item.run_blocking;
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    capture_wheel (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, not after.active and then h = 3 and then
       viewport.vertical_residual = 300,
       "Rejected pairs never leak an axis into later publication.");
    TE_Tester.release_distance_work_for_test (item);

    -- Queue pressure freezes no event loss and keeps one bounded aggregate.
    occupy_blocking_workers (session, gate);
    counts := Reference_Provider.diagnostics;
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, 1);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "Horizontal work owns one queued admission.");
    for index in 1 .. 1_000 loop
      pragma Unreferenced (index);
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access, 0,
         Guiyom.Events.Logical_Distance, 1);
      if not accepted then
        raise Program_Error with "Compatible pair burst was not coalesced";
      end if;
    end loop;
    gate.release_all;
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, h);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, h = 993 and then viewport.vertical_residual = 300 and then
       Reference_Provider.diagnostics.compute_attempts =
         counts.compute_attempts + 1,
       "A thousand queued X inputs clamp in one bounded staging pass.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_horizontal_wheel_pair_coalescing;

  procedure test_horizontal_wheel_cell_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (mode : Reference_Provider.Content_Geometry;
       zero_only : Boolean := False)
    is
      use type Reference_Provider.Content_Geometry;
      stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
      text : constant String :=
        (if zero_only then "bbb" else String'(1 .. stride => 'a') & "b");
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before : Viewport_Snapshot;
      after : Viewport_Snapshot;
      width : Guiyom.Extent;
      published_width : Guiyom.Extent;
      h : Guiyom.Extent;
      counts : Reference_Provider.Diagnostic_Snapshot;
      batch : Guiyom.Render_Commands.Batch;

      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_geometry (mode);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic
        (context, Document.Offset(text'Length), text, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 1, 1));
      editor.set_viewport_anchor (0, 0, result);
      capture (editor.all, before);
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access, 0,
         Guiyom.Events.Scroll_Lines, Integer'Last);
      wait_wheel_idle (session);
      capture (editor.all, after);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, h);
      if mode = Reference_Provider.Overflowing_Coord_Sum then
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then h = 0 and then
           after.published_generation = before.published_generation,
           "Invalid overflowing cell sums cannot publish wheel placement.");
      else
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then
           after.line_count = (if zero_only then 1 else 2) and then
           h = (if zero_only then 0
                elsif mode = Reference_Provider.Exact_Coord_Sum then
                  Guiyom.Extent(Integer'Last) *
                    Guiyom.Extent(Guiyom.DEFAULT_SCROLL_STEP)
                elsif mode = Reference_Provider.Zero_Width_Middle then
                  Guiyom.Extent(stride)
                else Guiyom.Extent(stride + 1)),
           "Wheel bounds use cells, independently of ink and caret.");
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, paragraph_command_count (batch) =
             (if zero_only then 1 else 2),
           "Zero-width and offscreen paragraphs remain retained.");
      end if;
      cleanup;
      counts := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, counts.live_layouts = 0 and then
         counts.live_paragraph_resources = 0 and then
         counts.provider_references = 0,
         "Adversarial wheel geometry has balanced teardown.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (Reference_Provider.Zero_Width_Middle, True);
    check (Reference_Provider.Zero_Width_Middle);
    check (Reference_Provider.Negative_Ink);
    check (Reference_Provider.Negative_Caret);
    check (Reference_Provider.Exact_Coord_Sum);
    check (Reference_Provider.Overflowing_Coord_Sum);
  end test_horizontal_wheel_cell_geometry;

  procedure test_vertical_line_wheel_dispatch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    status : Document.Status;
    result : TE.Viewport_Status;
    viewport : Viewport_Snapshot;
    vertical_before : Viewport_Snapshot;
    width : Guiyom.Extent;
    published_width : Guiyom.Extent;
    horizontal : Guiyom.Extent;
    pattern : constant String := "aa" & ASCII.LF & "bb" & ASCII.LF &
      "cc" & ASCII.LF & "dd" & ASCII.LF & "ee" & ASCII.LF;
    wheel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Wheel,
       wheel => (x => 1, y => 1, delta_x => 0, delta_y => 1,
                 unit => Guiyom.Events.Scroll_Lines),
       others => <>);
    procedure cleanup is
    begin
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 96),
       title => "Text Editor semantic wheel");
    Document_Tester.open_synthetic
      (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((x => 0, y => 0, width => 1, height => 2));
    editor.set_viewport_anchor (0, 0, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented,
       "Wheel fixture must begin with a complete semantic viewport.");

    Guiyom.Widget.Object'Class(editor.all).on_mouse_wheel (wheel'Access);
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
      delay 0.001;
    end loop;
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) and then
       viewport.first_line_start = 3 and then viewport.vertical_residual = 0,
       "A dispatched line-wheel event must asynchronously advance the semantic viewport.");
    Clair.Test.Assertions.assert_true
      (reporter, not editor.is_focused,
       "Pointer wheel navigation must not require or acquire keyboard focus.");

    wheel.wheel.unit := Guiyom.Events.Logical_Distance;
    wheel.wheel.delta_y := 1;
    Guiyom.Widget.Object'Class(editor.all).on_mouse_wheel (wheel'Access);
    wait_wheel_idle (session);
    capture (editor.all, vertical_before);
    wheel.wheel.unit := Guiyom.Events.Scroll_Lines;
    wheel.wheel.delta_y := 0;
    wheel.wheel.delta_x := 1;
    Guiyom.Widget.Object'Class(editor.all).on_mouse_wheel (wheel'Access);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, horizontal);
    Clair.Test.Assertions.assert_true
      (reporter, horizontal > 0,
       "Dispatched horizontal wheel must move the shared horizontal viewport.");
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.blocking_work_is_idle_for_test (session) and then
       viewport.first_line_start = vertical_before.first_line_start and then
       viewport.vertical_residual = vertical_before.vertical_residual,
       "Logical-distance input must preserve its pixel residual and horizontal input must not alter vertical motion.");
    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_vertical_line_wheel_dispatch;

  procedure test_distance_wheel_unequal_heights
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    before, after : Wheel_Snapshot;
    viewport : Viewport_Snapshot;
    pattern : constant String := "aa" & ASCII.LF & "bbbbbb" & ASCII.LF & "cccc";
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure check
      (anchor : Document.Offset; residual : Guiyom.Extent; amount : Integer;
       expected_anchor : Document.Offset; expected_residual : Guiyom.Extent)
    is
    begin
      editor.set_viewport_anchor (anchor, residual, result);
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access, amount, Guiyom.Events.Logical_Distance);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_wheel (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then accepted and then not after.active and then
         after.status = TE.Presented and then viewport.first_line_start = expected_anchor and then
         viewport.vertical_residual = expected_residual,
         "Distance navigation must use exact neighboring heights and residuals in either direction.");
    end check;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Reference_Provider.set_content_line_heights (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    check (0, 2, 4, 3, 3);
    check (3, 3, -4, 0, 2);
    check (10, 1, -4, 3, 4);
    check (0, 2, 1, 3, 0);
    check (10, 1, -8, 3, 0);
    check (10, 1, -9, 0, 2);
    check (3, 2, 2, 3, 4);
    check (3, 4, -1, 3, 3);
    check (10, 1, Integer'Last, 10, 4);
    check (0, 2, -Integer'Last, 0, 0);

    editor.set_viewport_anchor (0, 2, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1, Guiyom.Events.Logical_Distance);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Distance burst must retain its measured origin while source work is paused.");
    capture_wheel (editor.all, before);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
    capture_wheel (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then before = after,
       "Mixed units must reject without changing accepted distance intent.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 3, Guiyom.Events.Logical_Distance);
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = 3 and then viewport.vertical_residual = 3,
       "Same-unit distance accumulation must preserve the immutable active chunk and later residual motion.");
    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.create_successes = diagnostics.destroy_successes and then
         diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
         "Unpublished distance measurements and final viewports must release all temporary resources.");
    end;
  exception
    when others => cleanup; raise;
  end test_distance_wheel_unequal_heights;

  procedure test_distance_measurement_quarantine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Failure_Kind is (Compute_Failure, Destroy_Failure, Destroy_Storage_Failure);
    procedure check (kind : Failure_Kind) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
      status : Document.Status;
      result : TE.Viewport_Status;
      retained : Boolean := False;
      pattern : constant String := "aa" & ASCII.LF & "bbbbbb" & ASCII.LF & "cccc";
      procedure cleanup is
      begin
        Reference_Provider.fail_destroy_on (0);
        Reference_Provider.fail_compute_on (0);
        TE_Tester.release_distance_work_for_test (item);
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_line_heights (True);
      Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      editor.set_viewport_anchor (0, 2, result);
      if kind = Compute_Failure then
        Reference_Provider.fail_compute_on (2);
      else
        Reference_Provider.fail_destroy_on (2, kind = Destroy_Storage_Failure);
      end if;
      item := TE_Tester.make_distance_work_for_test (editor.all, 4);
      Guiyom.Session.Tester.probe_blocking_cleanup_quarantine_for_test (item, retained);
      declare
        diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
      begin
        if kind = Compute_Failure then
          Clair.Test.Assertions.assert_true
            (reporter, not retained and then item = null and then diagnostics.live_layouts = 0 and then
             diagnostics.create_successes = 2 and then diagnostics.destroy_successes = 2 and then
             diagnostics.provider_references = 1,
             "A failed distance measurement must release its temporary layout and lease while preserving the committed paragraph.");
        else
          Clair.Test.Assertions.assert_true
            (reporter, retained and then item /= null and then diagnostics.live_layouts = 1 and then
             diagnostics.create_successes = 2 and then diagnostics.destroy_successes = 1 and then
             diagnostics.provider_references >= 2,
             "Ambiguous measurement destruction must quarantine the exact work, layout and dependent provider lease.");
        end if;
      end;
      cleanup;
      declare
        diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
      begin
        Clair.Test.Assertions.assert_true
          (reporter, item = null and then diagnostics.live_layouts = 0 and then
           diagnostics.provider_references = 0 and then
           diagnostics.create_successes = diagnostics.destroy_successes and then
           diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
           "Explicit test repair of a known non-consuming failure must release the retained ownership exactly once.");
      end;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (Compute_Failure);
    check (Destroy_Failure);
    check (Destroy_Storage_Failure);
  end test_distance_measurement_quarantine;

  procedure test_distance_scale_publication
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Pause_Kind is (Before_Publication, After_Publication, After_Pending);
    procedure check (kind : Pause_Kind) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      root : Guiyom.Widget.Widget_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Viewport_Snapshot;
      wheel_state : Wheel_Snapshot;
      procedure cleanup is
      begin
        if editor /= null then
          TE_Tester.resume_distance_publication_for_test (editor.all);
          TE_Tester.resume_wheel_completion_for_test (editor.all);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        if root /= null then
          Guiyom.Widget.destroy (root);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, 128, "a" & ASCII.LF, False, status);
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (scales => (display_scale => Guiyom.UNIT_SCALE,
                    text_scale_factor => Guiyom.UNIT_SCALE, font_scale => Guiyom.UNIT_SCALE));
      root.all.bind_text_layout_factory (Reference_Provider.get_factory);
      editor := TE.create (context);
      root.all.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      editor.set_viewport_anchor (0, 0, result);
      capture (editor.all, before);
      if kind = Before_Publication then
        TE_Tester.pause_next_distance_publication_for_test (editor.all);
      else
        TE_Tester.pause_next_wheel_completion_for_test (editor.all);
      end if;
      accepted := TE_Tester.request_wheel_async_for_test
        (editor.all, session'Unchecked_Access,
         (if kind = After_Pending then 10 else 1), Guiyom.Events.Logical_Distance);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then
         (if kind = Before_Publication then
            TE_Tester.wait_for_distance_publication_pause_for_test (editor.all)
          else TE_Tester.wait_for_wheel_completion_pause_for_test (editor.all)),
         "Distance scale race must reach its exact resolver/publication boundary.");
      Guiyom.Widget.Tester.set_root_scales_for_test
        (root,
         (display_scale => Guiyom.UNIT_SCALE, text_scale_factor => (3, 2), font_scale => (3, 2)));
      TE_Tester.resume_distance_publication_for_test (editor.all);
      TE_Tester.resume_wheel_completion_for_test (editor.all);
      wait_wheel_idle (session);
      capture (editor.all, after);
      capture_wheel (editor.all, wheel_state);
      Clair.Test.Assertions.assert_true
        (reporter, not wheel_state.active and then wheel_state.status = TE.Stale and then
         (if kind = After_Publication then after.first_line_start = 2
          else after.published_generation = before.published_generation),
         "Changed text scale must reject measured targets and stale post-resolver completion authority.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Pause_Kind loop
      check (kind);
    end loop;
  end test_distance_scale_publication;

  procedure test_line_layout_failure_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    status : Document.Status;
    result : TE.Viewport_Status;
    failed : Boolean := False;
    procedure cleanup is
    begin
      Reference_Provider.fail_compute_on (0);
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    Reference_Provider.fail_compute_on (1);
    begin
      editor.set_viewport_anchor (0, 0, result);
    exception
      when Program_Error => failed := True;
    end;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, failed and then diagnostics.create_successes = 1 and then
         diagnostics.destroy_successes = 1 and then diagnostics.live_layouts = 0 and then
         diagnostics.provider_references = 0,
         "A raising layout computation must leave its allocated owner visible to viewport cleanup.");
    end;
    Reference_Provider.fail_compute_on (0);
    editor.set_viewport_anchor (0, 0, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented,
       "A cleaned failed line-layout candidate must not prevent subsequent viewport publication.");
    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot :=
        Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.create_successes = diagnostics.destroy_successes and then
         diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
         "Failure recovery and teardown must balance every layout and paragraph resource.");
    end;
  exception
    when others => cleanup; raise;
  end test_line_layout_failure_ownership;

  procedure test_caret_revision_exhaustion_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    raised : Boolean := False;
    before, after : Caret_Snapshot;
    viewport_before, viewport_after : Viewport_Snapshot;
    revision : Guiyom.Text_Input.Revision;
    activation, after_activation : Guiyom.Text_Input.Activation_Epoch;
    selection : Guiyom.Text_Input.Selection;
    text_snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    composition_active : Boolean;
    composition_bytes, attribute_count : Natural;
    replace_start, replace_end : Guiyom.Text_Input.Offset;
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure assert_unchanged (message : String) is
    begin
      capture_caret (editor.all, after);
      -- Admission may issue a newer request; the published caret must be exact.
      after.request_generation := before.request_generation;
      capture (editor.all, viewport_after);
      TE_Tester.input_authority_for_test (editor.all, revision, after_activation);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes,
         replace_start, replace_end, attribute_count);
      TE_Tester.capture_text_snapshot_for_test (editor.all, text_snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, after = before and then viewport_after = viewport_before and then
         revision = Guiyom.Text_Input.Revision'Last and then after_activation = activation and then
         text_status = Guiyom.Text_Input.Limit_Exceeded and then
         selection = (anchor_offset => 1, focus_offset => 1) and then not composition_active,
         message);
    end assert_unchanged;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    editor.on_focus_in (null);
    TE_Tester.set_input_revision_for_test (editor.all, Guiyom.Text_Input.Revision'Last - 1);
    editor.place_caret_at (1, 0, result);
    TE_Tester.input_authority_for_test (editor.all, revision, activation);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then revision = Guiyom.Text_Input.Revision'Last,
       "The last available input revision must permit exactly one changed caret selection.");
    TE_Tester.input_authority_for_test (editor.all, revision, activation);
    capture_caret (editor.all, before);
    capture (editor.all, viewport_before);

    begin
      editor.place_caret_at (2, 0, result);
    exception
      when Program_Error => raised := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, not raised and then result = TE.Limit_Exceeded,
       "Exhausted input revision must reject a changed caret selection with a structured limit outcome.");
    assert_unchanged ("Rejected synchronous caret publication must preserve all committed caret, selection and viewport state.");

    editor.place_caret_at (1, 0, result);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented,
       "A same-selection caret refresh requires no fresh input revision and must remain available.");
    capture_caret (editor.all, before);
    accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'Unchecked_Access, 2, 0);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "The async pointer fixture must reach the shared caret publisher.");
    assert_unchanged ("Rejected async pointer publication must preserve committed selection and caret geometry.");

    accepted := TE_Tester.request_caret_async_for_test
      (editor.all, session'Unchecked_Access, 1, 0);
    wait_wheel_idle (session);
    capture_caret (editor.all, before);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then before.valid and then
       before.request_generation = before.published_generation,
       "A rejected async caret must release its input-ordering barrier for a same-selection refresh.");
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "The async keyboard fixture must reach the shared caret publisher.");
    assert_unchanged ("Rejected async keyboard publication must not partially advance semantic caret authority.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_caret_revision_exhaustion_is_atomic;

  procedure test_caret_revision_exhaustion_preserves_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    document_status : Document.Status;
    result : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    before, after : Caret_Snapshot;
    revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    selection : Guiyom.Text_Input.Selection;
    composition_active : Boolean;
    composition_bytes, attribute_count : Natural;
    replace_start, replace_end : Guiyom.Text_Input.Offset;
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 3, "abc", False, document_status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection := (anchor_offset => 0, focus_offset => 1);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied,
       "The exhaustion fixture must establish a real non-collapsed semantic selection.");
    TE_Tester.set_input_revision_for_test (editor.all, Guiyom.Text_Input.Revision'Last);
    capture_caret (editor.all, before);
    editor.place_caret_at (1, 0, result);
    capture_caret (editor.all, after);
    after.request_generation := before.request_generation;
    TE_Tester.input_authority_for_test (editor.all, revision, activation);
    TE_Tester.input_state_for_test
      (editor.all, selection, composition_active, composition_bytes,
       replace_start, replace_end, attribute_count);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Limit_Exceeded and then after = before and then
       revision = Guiyom.Text_Input.Revision'Last and then selection = transaction.selection,
       "Collapsing at an unchanged focus still changes the selection anchor and must reject atomically at exhaustion.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_caret_revision_exhaustion_preserves_selection;

  procedure test_caret_focus_activation_fences
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (keyboard, queued, initially_focused : Boolean) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Caret_Snapshot;
      old_snapshot, snapshot : Guiyom.Text_Input.Snapshot;
      text_status : Guiyom.Text_Input.Status;
      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, 4, "abcd", False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (0, 0, result);
      if initially_focused then
        editor.on_focus_in (null);
        TE_Tester.capture_text_snapshot_for_test (editor.all, old_snapshot, text_status);
      else
        TE_Tester.input_authority_for_test
          (editor.all, old_snapshot.revision, old_snapshot.activation_epoch);
        old_snapshot.selection := (anchor_offset => 0, focus_offset => 0);
      end if;
      if queued then
        occupy_blocking_workers (session, gate);
      else
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
      end if;
      accepted := (if keyboard then TE_Tester.request_caret_key_async_for_test
                     (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right)
                   else TE_Tester.request_caret_async_for_test
                     (editor.all, session'Unchecked_Access, 2, 0));
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then
         (queued or else TE_Tester.wait_for_caret_staging_pause_for_test (editor.all)),
         "Focus fixture must retain accepted pointer/keyboard work before or during staging.");
      capture_caret (editor.all, before);
      if initially_focused then
        editor.on_focus_out (null);
      end if;
      editor.on_focus_in (null);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, text_status = Guiyom.Text_Input.Applied and then
         snapshot.activation_epoch /= old_snapshot.activation_epoch and then
         snapshot.revision = old_snapshot.revision and then snapshot.selection = old_snapshot.selection,
         "A new focus activation must be usable immediately without waiting for retired caret I/O.");
      gate.release_all;
      TE_Tester.resume_caret_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      after.request_generation := before.request_generation;
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, after = before and then text_status = Guiyom.Text_Input.Applied and then
         snapshot.revision = old_snapshot.revision and then snapshot.selection = old_snapshot.selection,
         "Old-activation caret work must drain without publishing into the new activation.");
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then after.position = 1 and then
         text_status = Guiyom.Text_Input.Applied and then snapshot.selection.focus_offset = 1,
         "Fresh caret input must remain usable after old-activation retirement.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for keyboard in Boolean loop
      for queued in Boolean loop
        check (keyboard, queued, False);
        check (keyboard, queued, True);
      end loop;
    end loop;
  end test_caret_focus_activation_fences;

  procedure test_pointer_focus_admission_and_closing_epoch
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    gate : aliased Blocking_Gate;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    before, after : Caret_Snapshot;
    old_snapshot, snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    closing_snapshot : aliased Cim.C.Text.Snapshot;
    cim_status : Cim.C.Text.Status;
    click : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 100, y => 0, which => Guiyom.Events.Left, others => <>),
       others => <>);
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if initialized then
        wait_wheel_idle (session);
      end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'Unchecked_Access,
       initial_client_size => (width => 320, height => 96), title => "Text Editor caret activation");
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((x => 0, y => 0, width => 320, height => 32));
    editor.set_viewport_anchor (0, 0, result);
    Guiyom.Widget.Object'Class(editor.all).on_button_press (click'Access);
    wait_wheel_idle (session);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, editor.is_focused and then TE_Tester.cim_provider_focused_for_test (editor.all) and then
       text_status = Guiyom.Text_Input.Applied and then after.position = 3 and then
       snapshot.selection.focus_offset = 3,
       "The first pointer callback must acquire focus before capturing caret input authority.");
    for disposition in 0 .. 3 loop
      declare
        release_event : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Release,
           button => (x => 100, y => 0, which => Guiyom.Events.Left,
                      others => <>), others => <>);
        cancel : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Cancel, others => <>);
        replacement : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => 0, y => 0, which => Guiyom.Events.Left,
                      others => <>), others => <>);
      begin
        editor.place_caret_at (0, 0, result);
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
        Guiyom.Widget.Object'Class(editor.all).on_button_press (click'access);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
           "Native pointer claim fixture must pause accepted asynchronous shaping.");
        if disposition = 0 then
          editor.on_button_release (release_event'access);
        elsif disposition in 1 .. 2 then
          editor.on_input_reset (cancel'access);
          TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
          Clair.Test.Assertions.assert_true
            (reporter, text_status = Guiyom.Text_Input.Applied and then
             snapshot.selection.focus_offset = 0,
             "Pointer cancellation must retire only its pending input barrier before blocked work drains.");
          if disposition = 2 then
            accepted := TE_Tester.request_caret_key_async_for_test
              (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
            Clair.Test.Assertions.assert_true
              (reporter, accepted,
               "A cancelled pointer request must not block newly accepted keyboard input.");
          end if;
        else
          Guiyom.Widget.Object'Class(editor.all).on_button_press (replacement'access);
        end if;
        TE_Tester.resume_caret_staging_for_test (editor.all);
        wait_wheel_idle (session);
        capture_caret (editor.all, after);
        Clair.Test.Assertions.assert_true
          (reporter, after.position =
             (case disposition is when 0 => 3, when 2 => 1, when others => 0),
           "Ordinary release must preserve accepted click publication; cancellation and replacement must revoke only old work.");
      end;
    end loop;
    -- Queue the accepted native click behind both occupied workers. A later
    -- press has a fresh gesture claim, but a rejected semantic request must
    -- not revoke the accepted click that already completed its normal release.
    declare
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
    begin
      editor.on_input_reset (cancel'access);
    end;
    editor.place_caret_at (0, 0, result);
    occupy_blocking_workers (session, gate);
    Guiyom.Widget.Object'Class(editor.all).on_button_press (click'access);
    declare
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      rejected_click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
    begin
      editor.on_button_release (release_event'access);
      capture_caret (editor.all, before);
      saturate_blocking_work (session, gate, occupy => False);
      Guiyom.Widget.Object'Class(editor.all).on_button_press (rejected_click'access);
      capture_caret (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter, after.request_generation = before.request_generation,
         "A saturated later native click must preserve the prior accepted request generation.");
      gate.release_all;
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter, after.position = 3,
         "Rejected fresh-gesture work must not erase a normally released accepted native click.");
    end;
    editor.place_caret_at (0, 0, result);
    TE_Tester.capture_text_snapshot_for_test (editor.all, old_snapshot, text_status);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_async_for_test (editor.all, session'Unchecked_Access, 100, 0);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "Closing-epoch fixture must hold old pointer work during shaping.");
    capture_caret (editor.all, before);
    -- A closing provider epoch remains callable for synchronous deactivation,
    -- but cannot be reused as a fresh logical focus activation.
    editor.on_focus_out (null);
    TE_Tester.capture_cim_text_snapshot_for_test
      (editor.all, closing_snapshot'Unchecked_Access, cim_status);
    Clair.Test.Assertions.assert_true
      (reporter, cim_status = Cim.C.Text.Ok and then
       Guiyom.Text_Input.Activation_Epoch(closing_snapshot.activation_epoch) = old_snapshot.activation_epoch,
       "Retired caret barriers must permit the synchronous Cim closing-epoch snapshot before focus returns.");
    editor.on_focus_in (null);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       not editor.is_focused and then
       text_status /= Guiyom.Text_Input.Applied and then
       TE_Tester.cim_provider_focused_for_test (editor.all),
       "Closing-epoch reactivation must remain unadmitted while its " &
       "provider still owns the old activation.");
    TE_Tester.resume_caret_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture_caret (editor.all, after);
    after.request_generation := before.request_generation;
    Clair.Test.Assertions.assert_true
      (reporter, after = before,
       "A focus-loss issue frontier must prevent old caret work from reviving in the retained closing epoch.");
    window.request_widget_focus (null);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter,
       text_status = Guiyom.Text_Input.Applied and then
       snapshot.activation_epoch /= old_snapshot.activation_epoch and then
       snapshot.selection = old_snapshot.selection,
       "Completed provider retirement must permit a fresh activation " &
       "without reviving retired caret work.");
    Guiyom.Widget.Object'Class(editor.all).on_button_press (click'Access);
    wait_wheel_idle (session);
    capture_caret (editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, after.position = 3,
       "A new pointer request beyond the retired frontier must remain " &
       "valid in the fresh activation.");
    cleanup;
  exception
    when error : others =>
      declare
        failure : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (failure, error);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.reraise_occurrence (failure);
      end;
  end test_pointer_focus_admission_and_closing_epoch;

  procedure test_pointer_final_epoch_completion
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (cancelled : Boolean) is
      document_context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      status : Document.Status;
      result : TE.Viewport_Status;
      caret : Caret_Snapshot;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
      procedure cleanup is
      begin
        if editor /= null then TE_Tester.resume_caret_staging_for_test (editor.all); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (document_context);
      end cleanup;
    begin
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (context => session'Unchecked_Access,
         initial_client_size => (width => 320, height => 96),
         title => "Final pointer completion");
      Document_Tester.open_synthetic (document_context, 3, "abc", False, status);
      editor := TE.create (document_context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.arrange ((0, 0, 320, 32));
      editor.set_viewport_anchor (0, 0, result);
      window.request_widget_focus (Guiyom.Widget.Widget_Access(editor));
      editor.place_caret_at (0, 0, result);
      Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
        (editor.all, Interfaces.Unsigned_64'Last - 1);
      TE_Tester.pause_next_caret_staging_for_test (editor.all);
      editor.on_button_press (click'access);
      Clair.Test.Assertions.assert_true (reporter,
        TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
        "The final representable pointer request must reach paused native async shaping.");
      editor.on_button_release (release_event'access);
      if cancelled then editor.on_input_reset (cancel'access); end if;
      TE_Tester.resume_caret_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true (reporter,
        caret.position = (if cancelled then 0 else 3),
        "Exact final-epoch completion must survive ordinary release and remain revocable by cancellation.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (False);
    check (True);
  end test_pointer_final_epoch_completion;

  procedure check_caret_admission_retirement
    (reporter : in out Clair.Test.Reporter.Context;
     pointer_selection : Boolean)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    text_status : Guiyom.Text_Input.Status;
    snapshot : Guiyom.Text_Input.Snapshot;
    caret : Caret_Snapshot;
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_caret_admission_for_test (editor.all);
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 4, "abcd", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    editor.on_focus_in (null);
    occupy_blocking_workers (session, gate);
    TE_Tester.pause_next_caret_admission_for_test (editor.all);
    declare
      protected admission_result is
        procedure finish (value : Boolean; failed : Boolean := False);
        function done return Boolean;
        function accepted return Boolean;
        function failed return Boolean;
      private
        is_done : Boolean := False;
        was_accepted : Boolean := False;
        has_failed : Boolean := False;
      end admission_result;
      protected body admission_result is
        procedure finish (value : Boolean; failed : Boolean := False) is
        begin
          was_accepted := value;
          has_failed := failed;
          is_done := True;
        end finish;
        function done return Boolean is (is_done);
        function accepted return Boolean is (was_accepted);
        function failed return Boolean is (has_failed);
      end admission_result;
      task admit_old_key;
      task body admit_old_key is
        admitted : Boolean;
      begin
        if pointer_selection then
          admitted := TE_Tester.request_caret_async_for_test
            (editor.all, session'Unchecked_Access, 3, 0,
             extend_selection => True, pointer_qualified => True);
        else
          admitted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access,
             Guiyom.Events.Standard_Right);
        end if;
        admission_result.finish (admitted);
      exception
        when others => admission_result.finish (False, True);
      end admit_old_key;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_caret_admission_pause_for_test (editor.all),
         "Caret fixture must pause after Session acceptance and before marker publication.");
      if pointer_selection then
        declare
          cancel : aliased Guiyom.Events.Event :=
            (kind => Guiyom.Events.Mouse_Cancel, others => <>);
        begin
          editor.on_input_reset (cancel'Access);
        end;
      else
        editor.on_focus_out (null);
        editor.on_focus_in (null);
      end if;
      TE_Tester.resume_caret_admission_for_test (editor.all);
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        exit when admission_result.done;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, admission_result.done and then not admission_result.failed and then admission_result.accepted,
         "The accepted stale job must transfer to Session and drain without reviving its logical admission.");
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, text_status = Guiyom.Text_Input.Applied and then snapshot.selection.focus_offset = 0,
         "Post-submit focus retirement must not reinstall a Pending marker while the old job remains queued.");
    exception
      when others =>
        TE_Tester.resume_caret_admission_for_test (editor.all);
        gate.release_all;
        raise;
    end;

    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "The new activation must admit a fresh keyboard request before old queued work finishes.");
    gate.release_all;
    Clair.Test.Assertions.assert_true
      (reporter, TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "Only the fresh request must reach its new-activation staging boundary.");
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced (attempt);
      exit when Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 1;
      delay 0.001;
    end loop;
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 1 and then
       text_status = Guiyom.Text_Input.Pending,
       "After old completion drains, the fresh paused request must still own its exact input barrier.");
    TE_Tester.resume_caret_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, caret.position = 1 and then text_status = Guiyom.Text_Input.Applied,
       "Fresh completion must settle normally after stale admission and late old cleanup.");
    cleanup;
  exception
    when others => cleanup; raise;
  end check_caret_admission_retirement;

  procedure test_caret_admission_focus_race
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_caret_admission_retirement (reporter, False);
    check_caret_admission_retirement (reporter, True);
  end test_caret_admission_focus_race;

  procedure test_horizontal_selection_autoscroll
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    status : Document.Status;
    result : TE.Viewport_Status;
    width, published_width, residual : Guiyom.Extent;
    caret : Caret_Snapshot;
    selection : Guiyom.Text_Input.Selection;
    active : Boolean;
    bytes, attributes : Natural;
    first, last : Guiyom.Text_Input.Offset;
    click : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (1, 0, Guiyom.Events.Left, others => <>), others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (8, 0), others => <>);
    release_event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (0, 0, Guiyom.Events.Left, others => <>), others => <>);
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if initialized then wait_wheel_idle (session); end if;
      if not window.is_null then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      else
        destroy_editor (editor);
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (8, 3), "Horizontal selection autoscroll");
    Document_Tester.open_synthetic
      (context, 606, [1 .. 100 => 'a'] & ASCII.LF, False, status);
    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.bind_text_layout_factory (Reference_Provider.get_factory);
    Guiyom.Widget.Window.Tester.arrange_for_test (window, (0, 0, 8, 3));
    editor.arrange ((0, 0, 8, 3));
    editor.set_viewport_anchor (0, 0, result);
    editor.on_button_press (click'Access);
    wait_wheel_idle (session);
    editor.on_mouse_motion (motion'Access);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter,
       TE_Tester.drag_deadline_for_test (editor.all) /=
         Ada.Real_Time.Time_Last,
       "Horizontal-only outside motion arms the existing drag deadline.");
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    TE_Tester.set_drag_deadline_for_test
      (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(1));
    Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
      (Guiyom.Widget.Widget_Access(editor));
    declare
      paused : constant Boolean :=
        TE_Tester.wait_for_caret_staging_pause_for_test (editor.all);
    begin
      TE_Tester.set_drag_deadline_for_test
        (editor.all, Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900));
      TE_Tester.resume_caret_staging_for_test (editor.all);
      Clair.Test.Assertions.assert_true
        (reporter, paused, "A horizontal repeat uses bounded caret staging.");
    end;
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, residual);
    capture_caret (editor.all, caret);
    TE_Tester.input_state_for_test
      (editor.all, selection, active, bytes, first, last, attributes);
    Clair.Test.Assertions.assert_true
      (reporter, residual = 40 and then caret.valid and then
       caret.position = 47 and then selection =
         Guiyom.Text_Input.Selection'(1, 47),
       "One repeat atomically pans 40 units and selects the new right edge." &
        " residual=" & Guiyom.Extent'Image(residual) &
        " width=" & Guiyom.Extent'Image(width) &
        " published_width=" & Guiyom.Extent'Image(published_width) &
        " caret_valid=" & Boolean'Image(caret.valid) &
        " caret=" & Document.Offset'Image(caret.position) &
        " caret_x=" & Guiyom.Coord'Image(caret.x) &
        " selection_anchor=" &
          Guiyom.Text_Input.Offset'Image(selection.anchor_offset) &
        " selection_focus=" &
          Guiyom.Text_Input.Offset'Image(selection.focus_offset) &
        " work=" & Natural'Image
          (Guiyom.Session.Tester.blocking_work_outstanding_for_test(session)));
    editor.on_button_release (release_event'Access);
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
       Reference_Provider.diagnostics.provider_references = 0,
       "Horizontal drag teardown returns every layout and provider.");
  exception
    when others => cleanup; raise;
  end test_horizontal_selection_autoscroll;

  procedure test_horizontal_drag_matrix
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Scenario is
      (Interior_Row, Diagonal, New_Wider_Row, EOF_Diagonal, BOF_Diagonal,
       Partial_Row, Partial_BOF, Width_One, Width_Zero,
       Width_Zero_Horizontal, Over_Stop,
       Later_Seam, Left_Prefix, Promotion_Limit, Second_Pass_Limit,
       Second_Pass_Release, Second_Pass_Cancel, Second_Pass_Reentry,
       Second_Pass_Document, Second_Pass_Width, Second_Pass_Factory,
       Second_Pass_Theme, Second_Pass_Stop, Second_Pass_Stop_Reverse,
       Second_Pass_Window, Second_Pass_Shutdown,
       Session_Pressure, Continuous_Motion, Stop_And_Reversal);
    procedure check (mode : Scenario) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      retained : Guiyom.Widget.Widget_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      viewport, before_viewport : Viewport_Snapshot;
      caret, before_caret : Caret_Snapshot;
      selection, before_selection : Guiyom.Text_Input.Selection;
      active : Boolean;
      bytes, attributes : Natural;
      first, last : Guiyom.Text_Input.Offset;
      width, published_width, residual, before_h : Guiyom.Extent;
      view_width : Guiyom.Extent := 8;
      view_height : Guiyom.Extent := 3;
      start : Document.Offset := 0;
      start_residual : Guiyom.Extent := 0;
      extent : Document.Offset := 605;
      pattern : UString.Unbounded_String :=
        UString.To_Unbounded_String (String'[1 .. 100 => 'a'] & ASCII.LF);
      expected_line : Document.Offset := 0;
      expected_focus : Document.Offset := 148;
      expected_h : Guiyom.Extent := 40;
      rejected : Boolean := False;
      accepted : Boolean;
      before_count : Natural;
      occupied, quarantined : Natural;
      faulted : Boolean;
      future : Ada.Real_Time.Time;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (1, 0, Guiyom.Events.Left, others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion,
         motion => (8, 1), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (0, 0, Guiyom.Events.Left, others => <>), others => <>);
      cancel_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Input_Reset, others => <>);

      procedure snapshot is
      begin
        capture (editor.all, viewport);
        capture_caret (editor.all, caret);
        TE_Tester.horizontal_state_for_test
          (editor.all, width, published_width, residual);
        TE_Tester.input_state_for_test
          (editor.all, selection, active, bytes, first, last, attributes);
      end snapshot;

      function published_state_unchanged return Boolean is
        prior_view : Viewport_Snapshot := viewport;
        prior_caret : Caret_Snapshot := caret;
      begin
        -- Admission may consume request IDs without publishing geometry.
        prior_view.request_generation := before_viewport.request_generation;
        prior_caret.request_generation := before_caret.request_generation;
        return prior_view = before_viewport and then
          prior_caret = before_caret and then residual = before_h and then
          selection = before_selection;
      end published_state_unchanged;

      procedure dispatch_tick is
      begin
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(1));
        Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
          (Guiyom.Widget.Widget_Access(editor));
      end dispatch_tick;

      procedure settle_step is
        paused : constant Boolean :=
          TE_Tester.wait_for_caret_staging_pause_for_test (editor.all);
      begin
        if TE_Tester.drag_deadline_for_test (editor.all) /=
           Ada.Real_Time.Time_Last
        then
          TE_Tester.set_drag_deadline_for_test
            (editor.all, Ada.Real_Time.Clock +
             Ada.Real_Time.Milliseconds(900));
        end if;
        TE_Tester.resume_caret_staging_for_test (editor.all);
        Clair.Test.Assertions.assert_true
          (reporter, paused,
           "One admitted drag step reaches staging: " & mode'Image);
        wait_wheel_idle (session);
      end settle_step;

      procedure tick is
      begin
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
        dispatch_tick;
        settle_step;
      end tick;

      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_drag_placement_for_test (editor.all);
        end if;
        if retained /= null then
          Guiyom.Widget.release_live (retained);
          retained := null;
          editor := null;
        end if;
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      case mode is
        when Diagonal =>
          motion.motion.y := 3;
          expected_line := 101;
          expected_focus := 350;
        when New_Wider_Row =>
          pattern := UString.To_Unbounded_String
            ("abcde" & ASCII.LF & String'[1 .. 100 => 'a']);
          extent := 106;
          view_height := 1;
          motion.motion.y := 1;
          expected_line := 6;
          expected_focus := 53;
        when EOF_Diagonal =>
          start := 303;
          motion.motion.y := 3;
          expected_line := 303;
          expected_focus := 552;
        when BOF_Diagonal =>
          motion.motion.y := -1;
          expected_focus := 47;
        when Partial_Row | Partial_BOF =>
          start_residual := 2;
          expected_focus := 47;
          if mode = Partial_BOF then motion.motion.y := -1; end if;
        when Width_One =>
          view_width := 1;
          click.button.x := 0;
          motion.motion.x := 1;
          expected_focus := 141;
        when Width_Zero =>
          view_width := 0;
          motion.motion.y := 3;
          expected_h := 0;
          expected_line := 101;
          expected_focus := 311;
        when Width_Zero_Horizontal =>
          view_width := 0;
          expected_h := 0;
          expected_focus := 109;
        when Over_Stop =>
          pattern := UString.To_Unbounded_String
            (String'[1 .. 100 => 'a'] & ASCII.LF &
             "abcde" & ASCII.LF & "abcde" & ASCII.LF & "abcde");
          extent := 118;
          expected_h := 93;
          expected_line := 101;
          expected_focus := 112;
        when Later_Seam =>
          pattern := UString.To_Unbounded_String ("a");
          extent := 70_000;
          view_height := 1;
          motion.motion.y := 0;
          expected_h := 65_564;
          expected_focus := 65_571;
        when Left_Prefix =>
          pattern := UString.To_Unbounded_String ("a");
          extent := Document.Offset(2 ** 42);
          view_height := 1;
          motion.motion := (-1, 0);
          expected_h := 54;
          expected_focus := 54;
        when Promotion_Limit =>
          pattern := UString.To_Unbounded_String ("a");
          extent := Document.Offset(2 ** 42);
          view_height := 1;
          motion.motion.y := 0;
          rejected := True;
        when Second_Pass_Limit | Second_Pass_Cancel |
             Second_Pass_Document | Second_Pass_Width | Second_Pass_Factory |
             Second_Pass_Theme | Second_Pass_Stop | Second_Pass_Stop_Reverse =>
          rejected := True;
        when Second_Pass_Reentry =>
          expected_focus := 42;
        when others => null;
      end case;
      if mode in Second_Pass_Stop | Second_Pass_Stop_Reverse then
        pattern := UString.To_Unbounded_String
          (String'[1 .. 100 => 'b']);
        extent := 100;
        view_height := 1;
        motion.motion.y := 0;
      end if;
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      if mode in Second_Pass_Stop | Second_Pass_Stop_Reverse then
        Reference_Provider.set_content_geometry
          (Reference_Provider.Alternating_Cell_Width);
      end if;
      Reference_Provider.set_content_line_heights
        (mode in Partial_Row | Partial_BOF);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (8, 3), "Horizontal drag matrix");
      Document_Tester.open_synthetic
        (context, extent, UString.To_String(pattern), False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, view_width, view_height));
      editor.set_viewport_anchor (start, start_residual, result);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented, "Matrix viewport is admitted.");
      if mode in Later_Seam | Left_Prefix | Over_Stop then
        editor.place_caret_at
          ((if mode = Later_Seam then 65_530
            elsif mode = Over_Stop then 99 else 100), 0, result);
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, accepted, "Keyboard establishes nonzero prefix H.");
      end if;
      if mode = Over_Stop then
        editor.set_viewport_anchor (101, 0, result);
        Clair.Test.Assertions.assert_true
          (reporter, result = TE.Presented,
           "A shorter viewport retains the keyboard-owned displacement.");
      end if;
      if mode = New_Wider_Row then
        accepted := TE_Tester.request_wheel_async_for_test
          (editor.all, session'Unchecked_Access, 0,
           Guiyom.Events.Scroll_Lines, horizontal => 1);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, accepted, "Short complete rows reach their local stop.");
      end if;
      if mode = Second_Pass_Stop_Reverse then
        editor.set_viewport_anchor (start, start_residual, result);
      end if;
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      TE_Tester.pause_next_caret_staging_for_test (editor.all);
      editor.on_mouse_motion (motion'Access);
      settle_step;
      snapshot;
      before_viewport := viewport;
      before_caret := caret;
      before_selection := selection;
      before_h := residual;

      if mode = Second_Pass_Limit then
        -- Measurement has no selection geometry. Only the final pass
        -- encounters this existing presentation-span budget boundary.
        Reference_Provider.set_range_box_count (4_097);
      end if;
      if mode = Width_Zero_Horizontal then
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test (editor.all) =
             Ada.Real_Time.Time_Last,
           "A zero-width viewport has no horizontal edge deadline.");
        Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
          (Guiyom.Widget.Widget_Access(editor));
        wait_wheel_idle (session);
      elsif mode in Second_Pass_Release .. Second_Pass_Shutdown then
        TE_Tester.pause_next_drag_placement_for_test (editor.all);
        dispatch_tick;
        Clair.Test.Assertions.assert_true
          (reporter,
           TE_Tester.wait_for_drag_placement_pause_for_test (editor.all),
           "Point measurement pauses before the final selection pass.");
        snapshot;
        Clair.Test.Assertions.assert_true
          (reporter, published_state_unchanged,
           "A private measured pass publishes no viewport or input state.");
        TE_Tester.staging_owners_for_test
          (editor.all, occupied, quarantined, faulted);
        Clair.Test.Assertions.assert_true
          (reporter, occupied = 1 and then quarantined = 0 and then
           not faulted, "Both passes share exactly one existing staging slot.");
        if mode in Second_Pass_Window | Second_Pass_Shutdown then
          declare
            identity : constant Guiyom.Window_Identity :=
              Guiyom.Widget.Window.Tester.identity_for_test (window);
            registry :
              Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
            procedure release_paused_editor is
            begin
              if editor /= null then
                TE_Tester.resume_drag_placement_for_test (editor.all);
              end if;
              if retained /= null then
                Guiyom.Widget.release_live (retained);
                retained := null;
              end if;
              editor := null;
            end release_paused_editor;
          begin
            if not Guiyom.Widget.retain_live
              (Guiyom.Widget.Widget_Access(editor))
            then
              raise Program_Error with "Drag teardown could not retain Editor";
            end if;
            retained := Guiyom.Widget.Widget_Access(editor);
            Guiyom.Widget.Window.destroy (window);
            Guiyom.Session.Tester.capture_window_registry_entry_for_test
              (session, identity, registry);
            Clair.Test.Assertions.assert_true
              (reporter, registry.cleanup_waiting and then
               registry.retirement_retain_owned and then
               not registry.cleanup_work_queued,
               "Window cleanup parks behind the exact drag staging owner.");
            if mode = Second_Pass_Shutdown then
              declare
                blocked : Boolean := False;
              begin
                begin
                  Guiyom.Session.finalize (session);
                exception
                  when Program_Error => blocked := True;
                end;
                Clair.Test.Assertions.assert_true
                  (reporter, blocked and then
                   Guiyom.Session.Tester.runtime_lease_is_active_for_test
                     (session),
                   "Shutdown retains Runtime while cleanup awaits staging.");
              end;
            end if;
            release_paused_editor;
            wait_wheel_idle (session);
            Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
            initialized := False;
          exception
            when others => release_paused_editor; raise;
          end;
          cleanup;
          Clair.Test.Assertions.assert_true
            (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
             Reference_Provider.diagnostics.provider_references = 0 and then
             Reference_Provider.diagnostics.live_paragraph_resources = 0,
             "Second-pass teardown releases every provider resource.");
          return;
        end if;
        case mode is
          when Second_Pass_Release =>
            editor.on_button_release (release_event'Access);
          when Second_Pass_Cancel =>
            editor.on_input_reset (cancel_event'Access);
          when Second_Pass_Reentry =>
            motion.motion := (2, 0);
            editor.on_mouse_motion (motion'Access);
          when Second_Pass_Document =>
            Document.replace_range
              (context, Document.INITIAL_REVISION, 0, 1, "z", status);
          when Second_Pass_Width =>
            editor.arrange ((0, 0, 9, view_height));
          when Second_Pass_Factory =>
            editor.bind_text_layout_factory (null);
          when Second_Pass_Theme =>
            TE_Tester.invalidate_theme_for_test (editor.all);
          when Second_Pass_Stop | Second_Pass_Stop_Reverse => null;
          when others => null;
        end case;
        if mode not in Second_Pass_Release | Second_Pass_Cancel |
                       Second_Pass_Reentry
        then
          TE_Tester.set_drag_deadline_for_test
            (editor.all, Ada.Real_Time.Clock +
             Ada.Real_Time.Milliseconds(900));
        end if;
        TE_Tester.resume_drag_placement_for_test (editor.all);
        wait_wheel_idle (session);
      elsif mode = Session_Pressure then
        saturate_blocking_work (session, gate);
        before_count :=
          Guiyom.Session.Tester.blocking_work_outstanding_for_test (session);
        dispatch_tick;
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Session.Tester.blocking_work_outstanding_for_test
             (session) = before_count and then
           TE_Tester.drag_deadline_for_test (editor.all) /=
             Ada.Real_Time.Time_Last,
           "Rejected horizontal repeat retains bounded intent, not a job.");
        gate.release_all;
        wait_wheel_idle (session);
        tick;
      elsif mode = Continuous_Motion then
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
        editor.on_mouse_motion (motion'Access);
        Clair.Test.Assertions.assert_true
          (reporter,
           TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
           "Continuous motion pauses its one endpoint worker.");
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(1));
        before_count :=
          Guiyom.Session.Tester.blocking_work_outstanding_for_test (session);
        for index in 1 .. 1_000 loop
          motion.motion.x := 8 + Guiyom.Coord(index mod 8);
          editor.on_mouse_motion (motion'Access);
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter,
           Guiyom.Session.Tester.blocking_work_outstanding_for_test
             (session) = before_count,
           "A thousand outside points retain exactly the linked worker.");
        TE_Tester.pause_next_drag_placement_for_test (editor.all);
        TE_Tester.resume_caret_staging_for_test (editor.all);
        Clair.Test.Assertions.assert_true
          (reporter,
           TE_Tester.wait_for_drag_placement_pause_for_test (editor.all),
           "The overdue endpoint consumes one horizontal quantum.");
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900));
        TE_Tester.resume_drag_placement_for_test (editor.all);
        wait_wheel_idle (session);
      else
        tick;
      end if;
      snapshot;
      if rejected then
        Clair.Test.Assertions.assert_true
          (reporter, viewport.published_generation =
             before_viewport.published_generation and then
           viewport.first_line_start = before_viewport.first_line_start and then
           residual = before_h and then selection = before_selection,
           "Rejected point preserves V, H and selection: " & mode'Image);
        if mode in Promotion_Limit | Second_Pass_Limit then
          Clair.Test.Assertions.assert_true
            (reporter, published_state_unchanged and then
             TE_Tester.drag_deadline_for_test (editor.all) =
               Ada.Real_Time.Time_Last,
             "Budget rejection preserves caret and terminates: " & mode'Image);
          before_count := Reference_Provider.diagnostics.compute_attempts;
          for opportunity in 1 .. 8 loop
            pragma Unreferenced (opportunity);
            Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
              (Guiyom.Widget.Widget_Access(editor));
          end loop;
          wait_wheel_idle (session);
          Clair.Test.Assertions.assert_true
            (reporter,
             Reference_Provider.diagnostics.compute_attempts = before_count,
             "Terminal private-stage failure cannot restart on maintenance.");
        end if;
      else
        Clair.Test.Assertions.assert_true
          (reporter, viewport.first_line_start = expected_line and then
           residual = expected_h and then caret.valid and then
           caret.position = expected_focus and then
           selection.anchor_offset = before_selection.anchor_offset and then
           selection.focus_offset = Guiyom.Text_Input.Offset(expected_focus),
           "Point step publishes exact V/H/selection: " & mode'Image &
            " expected_line=" & Document.Offset'Image(expected_line) &
            " line=" & Document.Offset'Image(viewport.first_line_start) &
            " expected_H=" & Guiyom.Extent'Image(expected_h) &
            " H=" & Guiyom.Extent'Image(residual) &
            " expected_focus=" & Document.Offset'Image(expected_focus) &
            " focus=" & Document.Offset'Image(caret.position) &
            " caret_valid=" & Boolean'Image(caret.valid) &
            " selection_anchor=" &
              Guiyom.Text_Input.Offset'Image(selection.anchor_offset) &
            " selection_focus=" &
              Guiyom.Text_Input.Offset'Image(selection.focus_offset) &
            " viewport_gen=" &
              Interfaces.Unsigned_64'Image(viewport.published_generation) &
            " caret_gen=" &
              Interfaces.Unsigned_64'Image(caret.published_generation) &
            " work=" & Natural'Image
              (Guiyom.Session.Tester.blocking_work_outstanding_for_test(session)));
        if mode in Partial_Row | Partial_BOF then
          Clair.Test.Assertions.assert_true
            (reporter, viewport.vertical_residual =
               (if mode = Partial_Row then 2 else 0),
             "Horizontal-only preserves residual; BOF diagonal clears it.");
        end if;
      end if;
      if mode = Stop_And_Reversal then
        future := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900);
        TE_Tester.set_drag_deadline_for_test (editor.all, future);
        motion.motion.x := 20;
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test (editor.all) = future,
           "Same horizontal vector preserves the absolute deadline.");
        motion.motion.y := 3;
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test (editor.all) < future,
           "Changing only Y restarts the vector deadline with X still Right.");
        motion.motion.y := 1;
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        tick;
        tick;
        snapshot;
        Clair.Test.Assertions.assert_true
          (reporter, residual = 93 and then caret.position = 201,
           "Stationary repeat stops at the candidate-row allocation edge.");
        dispatch_tick;
        wait_wheel_idle (session);
        before_count := Reference_Provider.diagnostics.compute_attempts;
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test (editor.all) =
             Ada.Real_Time.Time_Last,
           "A stopped horizontal repeat disarms its deadline.");
        Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
          (Guiyom.Widget.Widget_Access(editor));
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, Reference_Provider.diagnostics.compute_attempts =
             before_count, "A disarmed stop retains no repeated staging.");
        motion.motion.x := -1;
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        tick;
        snapshot;
        Clair.Test.Assertions.assert_true
          (reporter, residual = 53 and then caret.position = 154,
           "Reversed horizontal repeat subtracts one 40-unit step.");
        motion.motion := (2, 1);
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test (editor.all) =
             Ada.Real_Time.Time_Last, "Viewport reentry disarms both axes.");
      end if;
      editor.on_button_release (release_event'Access);
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0 and then
         Reference_Provider.diagnostics.live_paragraph_resources = 0,
         "Matrix teardown releases all bounded resources: " & mode'Image);
    exception
      when others => cleanup; raise;
    end check;
  begin
    for mode in Scenario loop check (mode); end loop;
  end test_horizontal_drag_matrix;

  procedure test_selection_autoscroll_edges
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (base : Document.Offset; trailing_lf, routed : Boolean;
       shift_press : Boolean := False; translated : Boolean := False)
    is
      anchor : constant Document.Offset := base +
        (if shift_press then 1 else 3);
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      root : Guiyom.Widget.Widget_Access := null;
      status : Document.Status;
      result : TE.Viewport_Status;
      viewport : Viewport_Snapshot;
      caret : Caret_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      active : Boolean;
      bytes, attributes : Natural;
      first, last : Guiyom.Text_Input.Offset;
      future : Ada.Real_Time.Time;
      batch : Guiyom.Render_Commands.Batch;
      before_signature : UString.Unbounded_String;
      width, published_width, residual : Guiyom.Extent;
      accepted : Boolean;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (3, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (2, 3), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (0, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      procedure settle_one_geometry_step (preserve_deadline : Boolean := False) is
        paused : constant Boolean :=
          TE_Tester.wait_for_caret_staging_pause_for_test(editor.all);
      begin
        if paused and then not preserve_deadline and then
           TE_Tester.drag_deadline_for_test(editor.all) /= Ada.Real_Time.Time_Last
        then
          -- This fixture drives explicit due opportunities. Host scheduling
          -- must not add another legitimate 50 ms continuation at publication.
          -- Stay within Session's existing one-second deadline admission bound.
          TE_Tester.set_drag_deadline_for_test
            (editor.all, Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900));
        end if;
        TE_Tester.resume_caret_staging_for_test(editor.all);
        Clair.Test.Assertions.assert_true(reporter, paused,
          "The controlled geometry step reaches its off-LCBS staging gate.");
        wait_wheel_idle(session);
      end settle_one_geometry_step;
      procedure dispatch
        (event : access constant Guiyom.Events.Event;
         preserve_deadline : Boolean := False)
      is
        mapped : aliased Guiyom.Events.Event := event.all;
      begin
        if translated then
          if mapped.kind = Guiyom.Events.Mouse_Motion then
            mapped.motion.x := mapped.motion.x - 1;
          else
            mapped.button.x := mapped.button.x - 1;
          end if;
        end if;
        if event.kind = Guiyom.Events.Mouse_Motion then
          TE_Tester.pause_next_caret_staging_for_test(editor.all);
        end if;
        if routed then
          Guiyom.Widget.Window.Tester.dispatch_event_for_test (window, event.kind, mapped'Access);
        elsif event.kind = Guiyom.Events.Mouse_Button_Press then
          editor.on_button_press (mapped'Access);
        elsif event.kind = Guiyom.Events.Mouse_Motion then
          editor.on_mouse_motion (mapped'Access);
        else
          editor.on_button_release (mapped'Access);
        end if;
        if event.kind = Guiyom.Events.Mouse_Motion then
          settle_one_geometry_step(preserve_deadline);
        end if;
      end dispatch;
      procedure tick is
      begin
        TE_Tester.pause_next_caret_staging_for_test(editor.all);
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(1));
        if routed then
          declare
            accepted : constant Boolean := Guiyom.Session.Tester.request_window_temporal_opportunity_for_test
              (session, Guiyom.Widget.Window.Tester.identity_for_test(window));
          begin
            Clair.Test.Assertions.assert_true (reporter, accepted, "The exact Window must accept its temporal opportunity.");
            for opportunity in 1 .. 4 loop
              pragma Unreferenced (opportunity);
              Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
            end loop;
          end;
        else
          Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
            (Guiyom.Widget.Widget_Access(editor));
        end if;
        settle_one_geometry_step;
      end tick;
      function signature return UString.Unbounded_String is
        value : UString.Unbounded_String;
      begin
        editor.draw (batch);
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
            UString.Append (value, Guiyom.Coord'Image(command.selected_para_y));
            for rect of command.selection_rectangles loop
              UString.Append (value, Guiyom.Coord'Image(rect.x) & Guiyom.Coord'Image(rect.width));
            end loop;
          end if;
        end loop;
        Guiyom.Render_Commands.clear (batch);
        return value;
      end signature;
      procedure expect (line, focus : Document.Offset; message : String) is
      begin
        capture (editor.all, viewport);
        capture_caret (editor.all, caret);
        TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
        TE_Tester.input_state_for_test
          (editor.all, selection, active, bytes, first, last, attributes);
        Clair.Test.Assertions.assert_true
          (reporter, residual = (if translated then 1 else 0) and then
           viewport.first_line_start = line and then caret.valid and then
           caret.position = focus and then selection =
             Guiyom.Text_Input.Selection'(Guiyom.Text_Input.Offset(anchor),
                                          Guiyom.Text_Input.Offset(focus)),
           message & " first=" & Document.Offset'Image(viewport.first_line_start) &
           " focus=" & Document.Offset'Image(caret.position));
      end expect;
      procedure cleanup is
      begin
        if editor /= null then TE_Tester.resume_caret_staging_for_test(editor.all); end if;
        Guiyom.Render_Commands.clear (batch);
        if initialized then wait_wheel_idle (session); end if;
        if root /= null then Guiyom.Widget.release_live (root); root := null; end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window); editor := null;
        else destroy_editor (editor); end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, ((if translated then 7 else 320), 3),
         "Selection autoscroll");
      Document_Tester.open_synthetic
        (context, base + (if trailing_lf then 48 else 47), "abcdefg" & ASCII.LF, False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      Guiyom.Widget.Window.Tester.arrange_for_test
        (window, (0, 0, (if translated then 7 else 320), 3));
      editor.arrange ((0, 0, (if translated then 7 else 320), 3));
      editor.set_viewport_anchor (base, 0, result);
      if translated then
        editor.place_caret_at (6, 0, result);
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
        wait_wheel_idle (session);
        TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then residual = 1,
           "Native drag starts with keyboard-owned horizontal placement.");
      end if;
      if routed then root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window); end if;
      if shift_press then
        click.button.x := 1;
        dispatch (click'Access);
        wait_wheel_idle (session);
        dispatch (release_event'Access);
        click.button.x := 3;
        click.button.modifiers :=
          (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
           standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
           others => <>);
      end if;
      dispatch (click'Access);
      wait_wheel_idle (session);
      expect (base, base + 3,
              "Auto-scroll must begin from the exact press selection.");
      dispatch (motion'Access);
      wait_wheel_idle (session);
      expect (base, base + 18, "An outside endpoint first selects the current visible edge.");
      future := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900);
      TE_Tester.set_drag_deadline_for_test (editor.all, future);
      motion.motion.x := 4;
      dispatch (motion'Access, preserve_deadline => True);
      wait_wheel_idle (session);
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.drag_deadline_for_test(editor.all) = future,
         "Same-direction motion must retain its absolute autoscroll deadline.");
      Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
        (if routed then root else Guiyom.Widget.Widget_Access(editor));
      wait_wheel_idle (session);
      expect (base, base + 20, "An early shared Window wake must not advance selection.");
      motion.motion.x := 2;
      dispatch (motion'Access);
      wait_wheel_idle (session);
      tick;
      expect (base + 8, base + 26, "A due down tick moves one top anchor and hits the new bottom row.");
      tick;
      expect (base + 16, base + 34, "A stationary outside pointer must advance on another due tick.");
      tick;
      expect (base + 24, base + 42, "Bottom reveal must not jump the focus row to the viewport top.");
      if trailing_lf then
        tick;
        expect (base + 32, base + 48, "A trailing LF must reveal and select the genuine empty final row.");
      end if;
      tick;
      expect ((if trailing_lf then base + 32 else base + 24),
              (if trailing_lf then base + 48 else base + 42),
              "Visible EOF must stop without scrolling into blank space.");
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.drag_deadline_for_test(editor.all) = Ada.Real_Time.Time_Last,
         "EOF must disarm the local repeat obligation.");
      motion.motion := (5, 0);
      dispatch (motion'Access);
      wait_wheel_idle (session);
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.drag_deadline_for_test(editor.all) = Ada.Real_Time.Time_Last,
         "Reentry must disarm rather than leaving an overdue tick.");
      motion.motion := (2, -1);
      dispatch (motion'Access);
      wait_wheel_idle (session);
      tick;
      expect ((if trailing_lf then base + 24 else base + 16),
              (if trailing_lf then base + 26 else base + 18),
              "Upward repeat must move one logical anchor and hit the new top row.");
      before_signature := signature;
      dispatch (release_event'Access);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      editor.set_viewport_anchor (viewport.first_line_start, 0, result);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then signature = before_signature,
         "Atomic auto-selection geometry must equal a fresh final-selection viewport stage.");
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.drag_deadline_for_test(editor.all) = Ada.Real_Time.Time_Last,
         "Release must seal repeat without creating an endpoint.");
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0,
         "Auto-scroll teardown must release every provider and layout.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (0, False, False, translated => True);
    check (0, True, True, translated => True);
    check (0, False, False);
    check (0, True, False);
    check (Document.Offset(2 ** 42), False, False);
    check (0, True, True);
    check (Document.Offset(2 ** 42), True, True, shift_press => True);
  end test_selection_autoscroll_edges;

  procedure test_selection_autoscroll_races
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Auto_Scenario is
      (Due_During_Motion, Session_Pressure, Queued_Release, Queued_Cancel,
       Admission_Release, Admission_Reentry, Hit_Release, Hit_Cancel, Hit_Cancel_Repress, Hit_Same_Length_Edit,
       Final_Release, Final_Cancel, Final_Reentry, Final_Shrink, Changed_Geometry);
    procedure check (scenario : Auto_Scenario) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      viewport : Viewport_Snapshot;
      caret : Caret_Snapshot;
      future : Ada.Real_Time.Time;
      failed : Boolean;
      before_count : Natural;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (3, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (2, 3), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (0, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      cancel_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Input_Reset, others => <>);
      task type Tick_Caller is
        entry start;
        entry join (has_failed : out Boolean);
      end Tick_Caller;
      task body Tick_Caller is
        error : Boolean := False;
      begin
        select accept start; or terminate; end select;
        begin
          Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
            (Guiyom.Widget.Widget_Access(editor));
        exception when others => error := True; end;
        select accept join (has_failed : out Boolean) do has_failed := error; end join;
        or terminate; end select;
      end Tick_Caller;
      procedure tick is
      begin
        Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
          (Guiyom.Widget.Widget_Access(editor));
      end tick;
      procedure due is
      begin
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(500));
      end due;
      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_admission_for_test (editor.all);
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_viewport_staging_for_test (editor.all);
        end if;
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window); editor := null;
        else destroy_editor (editor); end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 3), "Autoscroll races");
      Document_Tester.open_synthetic (context, 80, "abcdefg" & ASCII.LF, False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 3));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      editor.on_mouse_motion (motion'Access);
      wait_wheel_idle (session);
      if scenario = Due_During_Motion then
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
        motion.motion.x := 4;
        editor.on_mouse_motion (motion'Access);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_caret_staging_pause_for_test(editor.all),
           "A linked coordinate request must pause before resolving.");
        due;
        before_count := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
        for index in 1 .. 2_000 loop
          motion.motion.x := Guiyom.Coord(index mod 7);
          editor.on_mouse_motion (motion'Access);
          if index mod 100 = 0 then tick; end if;
        end loop;
        motion.motion.x := 6;
        editor.on_mouse_motion (motion'Access);
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test(session) = before_count,
           "Continuous outside motion and due wakes must share one bounded worker.");
        TE_Tester.resume_caret_staging_for_test (editor.all);
      elsif scenario = Session_Pressure then
        saturate_blocking_work (session, gate);
        due;
        before_count := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
        tick;
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test(session) = before_count and then
           TE_Tester.drag_deadline_for_test(editor.all) /= Ada.Real_Time.Time_Last,
           "Session rejection must retain one local retry intent without an extra job.");
        gate.release_all;
        wait_wheel_idle (session);
        tick;
      elsif scenario in Admission_Release | Admission_Reentry then
        due;
        TE_Tester.pause_next_caret_admission_for_test (editor.all);
        TE_Tester.filter_caret_admission_pause_for_test (editor.all, 2);
        declare caller : Tick_Caller; begin
          caller.start;
          Clair.Test.Assertions.assert_true
            (reporter, TE_Tester.wait_for_caret_admission_pause_for_test(editor.all),
             "A timer proposal must pause after Session transfer before logical admission.");
          if scenario = Admission_Release then
            editor.on_button_release (release_event'Access);
          else
            motion.motion := (5, 0);
            editor.on_mouse_motion (motion'Access);
          end if;
          TE_Tester.resume_caret_admission_for_test (editor.all);
          caller.join (failed);
          Clair.Test.Assertions.assert_true (reporter, not failed, "Timer admission caller must settle normally.");
        end;
      else
        if scenario in Queued_Release | Queued_Cancel then
          occupy_blocking_workers (session, gate);
        elsif scenario in Hit_Release | Hit_Cancel | Hit_Cancel_Repress | Hit_Same_Length_Edit then
          TE_Tester.pause_next_caret_staging_for_test (editor.all);
        else
          TE_Tester.pause_next_viewport_staging_for_test (editor.all);
        end if;
        due;
        tick;
        if scenario in Hit_Release | Hit_Cancel | Hit_Cancel_Repress | Hit_Same_Length_Edit then
          Clair.Test.Assertions.assert_true
            (reporter, TE_Tester.wait_for_caret_staging_pause_for_test(editor.all),
             "An admitted auto quantum must pause in bounded discovery.");
        elsif scenario in Final_Release | Final_Cancel | Final_Reentry | Final_Shrink | Changed_Geometry then
          Clair.Test.Assertions.assert_true
            (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all),
             "An auto quantum must pause before its final atomic viewport stage.");
        end if;
        if scenario in Queued_Release | Hit_Release | Final_Release then
          editor.on_button_release (release_event'Access);
        elsif scenario = Final_Reentry then
          motion.motion := (5, 0);
          editor.on_mouse_motion (motion'Access);
        elsif scenario = Changed_Geometry then
          editor.arrange ((0, 0, 320, 4));
        elsif scenario = Hit_Same_Length_Edit then
          Document.replace_range (context, Document.INITIAL_REVISION, 0, 1, "z", status);
        elsif scenario = Final_Shrink then
          Document.replace_range (context, Document.INITIAL_REVISION, 0, 80, "x", status);
        else
          editor.on_input_reset (cancel_event'Access);
          if scenario = Hit_Cancel_Repress then
            editor.on_button_press (click'Access);
          end if;
        end if;
        gate.release_all;
        TE_Tester.resume_caret_staging_for_test (editor.all);
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, viewport.first_line_start =
           (if scenario in Queued_Cancel | Hit_Cancel | Hit_Cancel_Repress | Final_Cancel |
                           Admission_Release | Admission_Reentry | Changed_Geometry |
                           Hit_Same_Length_Edit | Final_Shrink then 0
            else 8),
         "Auto-scroll must preserve exact admission/retirement provenance: " & Auto_Scenario'Image(scenario) &
         " first=" & Document.Offset'Image(viewport.first_line_start));
      if scenario = Due_During_Motion then
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position = 30,
           "An overdue receipt must consume the latest x once, without replaying an older endpoint.");
      elsif scenario = Final_Reentry then
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position = 13,
           "Reentry must re-hit-test its latest point against the newly committed viewport.");
      elsif scenario = Hit_Cancel_Repress then
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position = 3,
           "A cancelled auto quantum cannot revive after an identical new press.");
      elsif scenario = Admission_Reentry then
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position = 5,
           "Reentry before the auto marker must supersede the unadmitted auto proposal.");
      end if;
      if scenario in Due_During_Motion | Session_Pressure then
        future := Ada.Real_Time.Clock + Ada.Real_Time.Milliseconds(900);
        TE_Tester.set_drag_deadline_for_test (editor.all, future);
        tick;
        wait_wheel_idle (session);
        capture (editor.all, viewport);
        Clair.Test.Assertions.assert_true
          (reporter, viewport.first_line_start = 8,
           "A delayed wake coalesces one step and does not replay missed intervals.");
      end if;
      editor.on_button_release (release_event'Access);
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for scenario in Auto_Scenario loop check (scenario); end loop;
  end test_selection_autoscroll_races;

  procedure test_selection_autoscroll_bounds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    DISCOVERY_DISTANCE : constant Document.Offset := 20 * 4_096;
    type Auto_Scenario is
      (Empty_Document, Single_Line, Top_Edge, Partial_BOF, UTF8_Lines, Unequal_Heights,
       Paragraph_Budget, Long_Segment, Discovery_Continuation, Anchor_Before, Anchor_On_Row,
       Anchor_After_Row);
    procedure check (scenario : Auto_Scenario) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      status : Document.Status;
      result : TE.Viewport_Status;
      viewport, before_viewport : Viewport_Snapshot;
      caret : Caret_Snapshot;
      batch : Guiyom.Render_Commands.Batch;
      before_signature : UString.Unbounded_String;
      pattern : UString.Unbounded_String :=
        UString.To_Unbounded_String ("abcdefg" & ASCII.LF);
      extent : Document.Offset := 80;
      height : Guiyom.Extent := 3;
      start : Document.Offset := 0;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (3, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (2, 3), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (0, 0, Guiyom.Events.Left,
                    others => <>), others => <>);
      function signature return UString.Unbounded_String is
        value : UString.Unbounded_String;
      begin
        editor.draw (batch);
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
            UString.Append (value, Guiyom.Coord'Image(command.selected_para_y));
            for rect of command.selection_rectangles loop
              UString.Append (value, Guiyom.Coord'Image(rect.x) & Guiyom.Coord'Image(rect.width));
            end loop;
          end if;
        end loop;
        Guiyom.Render_Commands.clear (batch);
        return value;
      end signature;
      procedure move (x, y : Guiyom.Coord) is
      begin
        motion.motion := (x, y);
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
      end move;
      procedure tick is
      begin
        TE_Tester.set_drag_deadline_for_test
          (editor.all, Ada.Real_Time.Clock - Ada.Real_Time.Milliseconds(1));
        Guiyom.Widget.Tester.dispatch_captured_pointer_repeat_tick_for_test
          (Guiyom.Widget.Widget_Access(editor));
        wait_wheel_idle (session);
      end tick;
      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window); editor := null;
        else destroy_editor (editor); end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False;
        end if;
        Document.close (context);
        Reference_Provider.set_content_line_heights (False);
      end cleanup;
    begin
      case scenario is
        when Empty_Document => extent := 0;
        when Single_Line => extent := 7;
        when UTF8_Lines =>
          pattern := UString.To_Unbounded_String ("A" & Character'Val(16#C3#) &
            Character'Val(16#A9#) & "B" & ASCII.CR & ASCII.LF);
          extent := 60;
        when Unequal_Heights =>
          pattern := UString.To_Unbounded_String ("a" & ASCII.LF & "bbb" & ASCII.LF &
            "cc" & ASCII.LF & "dddd" & ASCII.LF);
          extent := 28; height := 7;
        when Paragraph_Budget =>
          pattern := UString.To_Unbounded_String
            (String'(1 .. 300 => 'A') & String'(1 .. 301 => ASCII.LF));
          extent := 601; height := 300;
        when Long_Segment =>
          pattern := UString.To_Unbounded_String
            ("a" & ASCII.LF & String'(1 .. 70_000 => 'b') & ASCII.LF & "c");
          extent := 70_004; height := 1;
        when Discovery_Continuation =>
          pattern := UString.To_Unbounded_String ("a");
          extent := DISCOVERY_DISTANCE + 3; height := 1;
        when Anchor_On_Row | Anchor_After_Row =>
          start := 24; click.button.y := 2;
        when others => null;
      end case;
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_line_heights
        (scenario in Unequal_Heights | Paragraph_Budget | Partial_BOF);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 3), "Autoscroll bounds");
      Document_Tester.open_synthetic (context, extent, UString.To_String(pattern), False, status);
      if scenario = Discovery_Continuation then
        Document.replace_range
          (context, Document.INITIAL_REVISION, DISCOVERY_DISTANCE,
           DISCOVERY_DISTANCE + 3, ASCII.LF & "bc", status);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, status = Document.Success, "The bounded source fixture must open successfully.");
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, height));
      editor.set_viewport_anchor (start, (if scenario = Partial_BOF then 2 else 0), result);
      Clair.Test.Assertions.assert_true (reporter, result = TE.Presented, "Bound fixture must stage its initial viewport.");
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      if scenario in Anchor_On_Row | Anchor_After_Row then
        move (2, -1);
        tick;
        if scenario = Anchor_After_Row then tick; end if;
      end if;
      move ((if scenario = Long_Segment then Guiyom.Coord'Last else 2),
            (if scenario in Top_Edge | Partial_BOF then -1 else Guiyom.Coord(height)));
      capture (editor.all, before_viewport);
      tick;
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      if scenario in Empty_Document | Single_Line | Top_Edge |
                     Paragraph_Budget
      then
        Clair.Test.Assertions.assert_true
          (reporter, viewport.published_generation = before_viewport.published_generation or else
           (scenario in Empty_Document | Single_Line | Top_Edge and then
            viewport.first_line_start = before_viewport.first_line_start),
           "Terminal edge or bounded failure must not publish a partial viewport: " & Auto_Scenario'Image(scenario));
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.drag_deadline_for_test(editor.all) = Ada.Real_Time.Time_Last,
           "Terminal edge or impossible bounded candidate must stop repeating.");
      else
        Clair.Test.Assertions.assert_true
          (reporter, viewport.first_line_start =
             (case scenario is when Long_Segment => 2,
              when UTF8_Lines => 6, when Unequal_Heights => 2,
              when Partial_BOF => 0,
              when Discovery_Continuation => DISCOVERY_DISTANCE + 1,
              when Anchor_On_Row => 24, when Anchor_After_Row => 16, when others => 8),
           "Bottom reveal advances one logical anchor, including UTF-8 and unequal heights: " & Auto_Scenario'Image(scenario));
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position =
             (case scenario is when Long_Segment => 361,
              when UTF8_Lines => 21, when Unequal_Heights => 8,
              when Partial_BOF => 2,
              when Discovery_Continuation => DISCOVERY_DISTANCE + 3,
              when Anchor_On_Row => 42, when Anchor_After_Row => 34, when others => 26),
           "Bottom focus must be the last visible row at the requested visual x: " &
           Auto_Scenario'Image(scenario) & " focus=" & Document.Offset'Image(caret.position));
        if scenario = Partial_BOF then
          Clair.Test.Assertions.assert_true
            (reporter, viewport.vertical_residual = 0 and then caret.y = 0,
             "Up-repeat must reveal a partially hidden BOF row before stopping.");
        end if;
        before_signature := signature;
        editor.on_button_release (release_event'Access);
        editor.set_viewport_anchor (viewport.first_line_start, 0, result);
        Clair.Test.Assertions.assert_true
          (reporter, result = TE.Presented and then signature = before_signature,
           "Provisional bottom selection must equal final selection for every anchor ordering.");
      end if;
      editor.on_button_release (release_event'Access);
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for scenario in Auto_Scenario loop check (scenario); end loop;
  end test_selection_autoscroll_bounds;

  procedure test_native_shift_click_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (base : Document.Offset) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle :=
        Guiyom.Widget.Window.NULL_HANDLE;
      status : Document.Status;
      result : TE.Viewport_Status;
      caret : Caret_Snapshot;
      viewport : Viewport_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes : Natural;
      attribute_count : Natural;
      replace_start : Guiyom.Text_Input.Offset;
      replace_end : Guiyom.Text_Input.Offset;
      batch : Guiyom.Render_Commands.Batch;
      shift : constant Guiyom.Events.Modifier_Observation :=
        (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
         standard_active => Guiyom.Events.STANDARD_MOD_SHIFT, others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      procedure click
        (x : Guiyom.Coord; modifiers : Guiyom.Events.Modifier_Observation;
         anchor, focus, first_line : Document.Offset; message : String)
      is
        event : aliased Guiyom.Events.Event :=
          (kind => Guiyom.Events.Mouse_Button_Press,
           button => (x => x, y => 0, which => Guiyom.Events.Left,
                      modifiers => modifiers), others => <>);
      begin
        Guiyom.Widget.Object'Class(editor.all).on_button_press
          (event'Access);
        wait_wheel_idle (session);
        editor.on_button_release (release_event'Access);
        capture_caret (editor.all, caret);
        capture (editor.all, viewport);
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, caret.valid and then caret.position = focus and then
           selection = Guiyom.Text_Input.Selection'
             (Guiyom.Text_Input.Offset(anchor),
              Guiyom.Text_Input.Offset(focus)) and then
           viewport.first_line_start = first_line and then
           ((selected_paragraph_command_count(batch) /= 0) =
              (anchor /= focus)), message);
        Guiyom.Render_Commands.clear (batch);
      end click;
      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 96), "Native Shift-click");
      Document_Tester.open_synthetic
        (context, base + 24, "abcdefg" & ASCII.LF, False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (base, 0, result);
      click (3, (others => <>), base + 3, base + 3, base,
             "Unknown modifiers must retain ordinary click semantics.");
      click (6, shift, base + 3, base + 6, base,
             "Known Shift must extend the semantic anchor.");
      click
        (1,
         (standard_known => Guiyom.Events.STANDARD_MOD_ALL,
          standard_active => Guiyom.Events.STANDARD_MOD_ALL,
          model_id => Guiyom.Events.COCOA_MODIFIER_MODEL_V1,
          model_known => 16#10_0000#, model_active => 16#10_0000#,
          model_coverage => Guiyom.Events.Partial, others => <>),
         base + 3, base + 1, base,
         "Shift with Ctrl, Alt and Command must keep the original anchor.");
      click (3, shift, base + 3, base + 3, base,
             "Repeated Shift-click must collapse at the original anchor.");
      click
        (5,
         (standard_known => Guiyom.Events.STANDARD_MOD_ALL,
          standard_active => Guiyom.Events.STANDARD_MOD_CTRL or
                             Guiyom.Events.STANDARD_MOD_ALT,
          model_id => Guiyom.Events.COCOA_MODIFIER_MODEL_V1,
          model_known => 16#10_0000#, model_active => 16#10_0000#,
          model_coverage => Guiyom.Events.Partial, others => <>),
         base + 5, base + 5, base,
         "Inactive Shift with Ctrl, Alt and Command must collapse normally.");
      click
        (1,
         (model_id => Guiyom.Events.COCOA_MODIFIER_MODEL_V1,
          model_known => 16#12_0000#, model_active => 16#12_0000#,
          model_coverage => Guiyom.Events.Partial, others => <>),
         base + 1, base + 1, base,
         "Model-only Shift and Command cannot invent standard Shift.");
      click (4, shift, base + 1, base + 4, base,
             "A fresh Shift-click must preserve the new ordinary anchor.");
      editor.move_viewport_lines (1, result);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then not caret.valid,
         "The Shift-click fixture must hide its derived caret geometry.");
      click (2, shift, base + 1, base + 10, base + 8,
             "Shift-click must retain a hidden semantic anchor.");
      click (6, shift, base + 1, base + 14, base + 8,
             "Later Shift-click must not adopt its earlier clicked focus.");
      click (4, (others => <>), base + 12, base + 12, base + 8,
             "Ordinary click must replace a hidden-anchor selection.");
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0,
         "Shift-click must release temporary layout and provider ownership.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (0);
    check (Document.Offset(2 ** 42));
  end test_native_shift_click_selection;

  procedure test_native_drag_coalescing
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (base : Document.Offset; terminal : Boolean;
       shift_press : Boolean := False)
    is
      initial : constant Document.Offset := base +
        (if shift_press then 2 else 0);
      anchor : constant Document.Offset := base +
        (if shift_press then 2 else 3);
      anchor_x : constant Guiyom.Coord :=
        (if shift_press then 2 else 3);
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      caret : Caret_Snapshot;
      viewport : Viewport_Snapshot;
      batch : Guiyom.Render_Commands.Batch;
      outstanding : Natural;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (0, 0), others => <>);
      procedure expect (anchor, focus : Document.Offset; message : String) is
      begin
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        capture_caret (editor.all, caret);
        capture (editor.all, viewport);
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, selection = Guiyom.Text_Input.Selection'
             (Guiyom.Text_Input.Offset(anchor), Guiyom.Text_Input.Offset(focus)) and then
           caret.valid and then caret.position = focus and then
           viewport.first_line_start = base and then
           ((selected_paragraph_command_count(batch) /= 0) = (anchor /= focus)),
           message);
        Guiyom.Render_Commands.clear (batch);
      end expect;
      procedure move (x, y : Guiyom.Coord) is
      begin
        motion.motion := (x, y);
        editor.on_mouse_motion (motion'Access);
      end move;
      procedure cleanup is
      begin
        gate.release_all;
        Guiyom.Render_Commands.clear (batch);
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 96), "Native drag coalescing");
      Document_Tester.open_synthetic
        (context, base + 24, "abcdefg" & ASCII.LF, False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (base, 0, result);
      if shift_press then click.button.x := 2; end if;
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      editor.on_button_release (release_event'Access);
      expect (initial, initial,
              "Native press must establish the initial semantic position.");
      if shift_press then
        click.button.modifiers :=
          (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
           standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
           others => <>);
      end if;
      if terminal then
        Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
          (editor.all, Interfaces.Unsigned_64'Last - 1);
      end if;
      occupy_blocking_workers (session, gate);
      click.button.x := 3;
      editor.on_button_press (click'Access);
      -- Reusing the caller's event cannot change the accepted Shift intent.
      click.button.modifiers := (others => <>);
      saturate_blocking_work (session, gate, occupy => False);
      outstanding := Guiyom.Session.Tester.blocking_work_outstanding_for_test (session);
      for event_index in 1 .. 2_000 loop
        move (Guiyom.Coord(event_index mod 7), 0);
      end loop;
      move (6, 0);
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = outstanding,
         "A saturated 2,001-event drag storm must keep one accepted Caret_Work allocation.");
      editor.on_button_release (release_event'Access);
      move (0, 0);
      expect (initial, initial,
              "Queued motion must not replace its unresolved press.");
      gate.release_all;
      wait_wheel_idle (session);
      expect (anchor, base + 6,
              "Release must drain the accepted press and latest endpoint, including terminal epochs.");
      if not terminal then
        if shift_press then
          click.button.modifiers :=
            (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
             standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
             others => <>);
        end if;
        editor.on_button_press (click'Access);
        wait_wheel_idle (session);
        expect (anchor, base + 3,
                "A settled press must keep its ordinary or Shift anchor.");
        move (1, 0);
        wait_wheel_idle (session);
        expect (anchor, base + 1,
                "Motion after worker drainage must re-admit from the exact established anchor.");
        move (anchor_x, 0);
        wait_wheel_idle (session);
        expect (anchor, anchor,
                "Native drag reversal must collapse exactly at its anchor.");
        move (Guiyom.Coord'First, Guiyom.Coord'First);
        wait_wheel_idle (session);
        expect (anchor, base, "Extreme negative coordinates must remain bounded at the visible start.");
        move (Guiyom.Coord'Last, Guiyom.Coord'Last);
        wait_wheel_idle (session);
        expect (anchor, base + 7, "Extreme positive coordinates must remain bounded without auto-scroll.");
        editor.on_button_release (release_event'Access);
        move (0, 0);
        wait_wheel_idle (session);
        expect (anchor, base + 7, "Release coordinates and later passive motion must not invent an endpoint.");
      end if;
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0,
         "Native drag must release every temporary provider and layout after destruction.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (0, False);
    check (0, True);
    check (Document.Offset(2 ** 42), False);
    check (Document.Offset(2 ** 42), True);
    check (0, False, shift_press => True);
    check (Document.Offset(2 ** 42), True, shift_press => True);
  end test_native_drag_coalescing;

  procedure test_native_drag_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Drag_Scenario is
      (Queued_Release, Queued_Cancel, Hit_Release, Hit_Cancel,
       Final_Release, Final_Cancel, Rejected_Press, Accepted_Press,
       Failed_Press, Newer_Input, Destroy_Pending,
       Queued_Reset, Focus_Change, Failed_Stage);
    procedure check
      (scenario : Drag_Scenario; shift_press : Boolean := False)
    is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      initial : Guiyom.Text_Input.Selection := (0, 0);
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      expected : Guiyom.Text_Input.Selection := (3, 6);
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (6, 0), others => <>);
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
      reset_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Input_Reset, others => <>);
      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_viewport_staging_for_test (editor.all);
        end if;
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 96), "Native drag retirement");
      Document_Tester.open_synthetic (context, 7, "abcdefg", False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      editor.on_button_release (release_event'Access);
      if shift_press then
        editor.place_caret_at (2, 0, result);
        accepted := TE_Tester.request_caret_async_for_test
          (editor.all, session'Unchecked_Access, 5, 0,
           extend_selection => True);
        wait_wheel_idle (session);
        initial := (2, 5);
        expected := (2, 6);
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then selection = initial,
           "Shift retirement must begin with a non-collapsed selection.");
        click.button.modifiers :=
          (standard_known => Guiyom.Events.STANDARD_MOD_SHIFT,
           standard_active => Guiyom.Events.STANDARD_MOD_SHIFT,
           others => <>);
      end if;
      if scenario in Hit_Release | Hit_Cancel | Final_Release | Final_Cancel then
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
      else
        occupy_blocking_workers (session, gate);
      end if;
      if scenario = Failed_Press then
        Reference_Provider.fail_create_on
          (Reference_Provider.diagnostics.create_attempts + 1, out_of_memory => True);
      end if;
      if scenario = Failed_Stage then
        Reference_Provider.fail_create_on
          (Reference_Provider.diagnostics.create_attempts + 2,
           out_of_memory => True);
      end if;
      click.button.x := 3;
      editor.on_button_press (click'Access);
      editor.on_mouse_motion (motion'Access);
      if scenario in Hit_Release | Hit_Cancel | Final_Release | Final_Cancel then
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
           "Native drag must pause its immutable press during hit resolution.");
      end if;
      if scenario in Final_Release | Final_Cancel then
        TE_Tester.pause_next_viewport_staging_for_test (editor.all);
        TE_Tester.resume_caret_staging_for_test (editor.all);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
           "Native drag must pause before final selection publication.");
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        Clair.Test.Assertions.assert_true
          (reporter, selection =
             (if shift_press then initial
              else Guiyom.Text_Input.Selection'(3, 3)),
           "Final staging must preserve the last committed selection.");
        motion.motion.x := 5;
        editor.on_mouse_motion (motion'Access);
        motion.motion.x := 1;
        editor.on_mouse_motion (motion'Access);
      end if;
      case scenario is
        when Queued_Cancel | Hit_Cancel | Final_Cancel =>
          editor.on_input_reset (cancel'Access);
          expected :=
            (if scenario = Final_Cancel and not shift_press then (3, 3)
             else initial);
        when Rejected_Press =>
          editor.on_button_release (release_event'Access);
          saturate_blocking_work (session, gate, occupy => False);
          click.button.x := 1;
          editor.on_button_press (click'Access);
          motion.motion.x := 2;
          editor.on_mouse_motion (motion'Access);
        when Accepted_Press =>
          click.button.x := 1;
          editor.on_button_press (click'Access);
          motion.motion.x := 2;
          editor.on_mouse_motion (motion'Access);
          expected := (if shift_press then (2, 2) else (1, 2));
        when Failed_Press | Failed_Stage =>
          expected := initial;
        when Queued_Reset =>
          editor.on_input_reset (reset_event'Access);
          expected := initial;
        when Focus_Change =>
          editor.on_focus_out (null);
          editor.on_focus_in (null);
          expected := initial;
        when Newer_Input =>
          editor.place_caret_at (2, 0, result);
          expected := (2, 2);
        when Destroy_Pending =>
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        when Final_Release =>
          editor.on_button_release (release_event'Access);
          expected := (if shift_press then (2, 1) else (3, 1));
        when others =>
          editor.on_button_release (release_event'Access);
      end case;
      gate.release_all;
      if editor /= null then
        TE_Tester.resume_caret_staging_for_test (editor.all);
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      wait_wheel_idle (session);
      if editor /= null then
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        Clair.Test.Assertions.assert_true
          (reporter, selection = expected,
           "Native press/endpoint retirement and replacement must preserve exact authority: " & scenario'Image);
      else
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Session.Tester.blocking_work_is_idle_for_test (session),
           "Window destruction must retire and drain the queued press and pending endpoint.");
      end if;
      if scenario in Failed_Press | Failed_Stage then
        Reference_Provider.fail_create_on (0);
        motion.motion.x := 4;
        editor.on_mouse_motion (motion'Access);
        wait_wheel_idle (session);
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        Clair.Test.Assertions.assert_true
          (reporter, selection = initial,
           "Failed press resolution must leave no old-anchor fallback for later held motion.");
      end if;
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0,
         "Native drag retirement must release its worker, provider and layout lifetimes.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    for scenario in Queued_Release .. Destroy_Pending loop
      check (scenario);
    end loop;
    for scenario in Drag_Scenario loop
      if scenario not in Hit_Release | Newer_Input | Destroy_Pending then
        check (scenario, shift_press => True);
      end if;
    end loop;
  end test_native_drag_retirement;

  procedure test_native_drag_admission_races
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Drag_Race is
      (Press_Release_Gap, Press_Cancel_Gap, Motion_Release_Gap,
       Motion_Cancel_Gap, Unlinked_Retirement, Competing_Markers);
    procedure check (race : Drag_Race) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      failed : Boolean;
      snapshot : Guiyom.Text_Input.Snapshot;
      text_status : Guiyom.Text_Input.Status;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      expected : Guiyom.Text_Input.Selection;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 0, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left,
                    others => <>), others => <>);
      motion : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Motion, motion => (6, 0), others => <>);
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
      task type Input_Caller is
        entry start (press : Boolean; x : Guiyom.Coord);
        entry join (failed : out Boolean);
      end Input_Caller;
      task body Input_Caller is
        is_press : Boolean;
        position : Guiyom.Coord;
        has_failed : Boolean := False;
      begin
        select
          accept start (press : Boolean; x : Guiyom.Coord) do
            is_press := press;
            position := x;
          end start;
        or
          terminate;
        end select;
        begin
          if is_press then
            declare
              event : aliased Guiyom.Events.Event :=
                (kind => Guiyom.Events.Mouse_Button_Press,
                 button => (position, 0, Guiyom.Events.Left,
                            others => <>), others => <>);
            begin editor.on_button_press (event'Access); end;
          else
            declare
              event : aliased Guiyom.Events.Event :=
                (kind => Guiyom.Events.Mouse_Motion,
                 motion => (position, 0), others => <>);
            begin editor.on_mouse_motion (event'Access); end;
          end if;
        exception
          when others => has_failed := True;
        end;
        select
          accept join (failed : out Boolean) do failed := has_failed; end join;
        or
          terminate;
        end select;
      end Input_Caller;
      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_admission_for_test (editor.all);
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_drag_retirement_for_test (editor.all);
        end if;
        if initialized then wait_wheel_idle (session); end if;
        if not window.is_null then
          Guiyom.Widget.Window.destroy (window);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 96), "Native drag admission races");
      Document_Tester.open_synthetic (context, 7, "abcdefg", False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.bind_text_layout_factory (Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_button_press (click'Access);
      wait_wheel_idle (session);
      editor.on_button_release (release_event'Access);
      click.button.x := 3;
      if race not in Press_Release_Gap | Press_Cancel_Gap | Unlinked_Retirement then
        editor.on_button_press (click'Access);
        wait_wheel_idle (session);
      end if;
      if race = Unlinked_Retirement then
        TE_Tester.pause_next_drag_retirement_for_test (editor.all);
        editor.on_button_press (click'Access);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_drag_retirement_pause_for_test (editor.all),
           "Native press must unlink before its old worker releases storage.");
        TE_Tester.pause_next_caret_staging_for_test (editor.all);
        editor.on_mouse_motion (motion'Access);
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
           "Motion after unlink must acquire fresh work rather than append to the retiring item.");
        TE_Tester.resume_drag_retirement_for_test (editor.all);
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced (attempt);
          exit when Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 1;
          delay 0.001;
        end loop;
        TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
        Clair.Test.Assertions.assert_true
          (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 1 and then
           text_status = Guiyom.Text_Input.Pending,
           "Retiring old drag work must not clear the fresh endpoint's input barrier.");
        TE_Tester.resume_caret_staging_for_test (editor.all);
        expected := (3, 6);
      elsif race = Competing_Markers then
        occupy_blocking_workers (session, gate);
        TE_Tester.pause_next_caret_admission_for_test (editor.all);
        declare
          first, second : Input_Caller;
        begin
          first.start (False, 1);
          Clair.Test.Assertions.assert_true
            (reporter, TE_Tester.wait_for_caret_admission_pause_for_test (editor.all),
             "The first re-admission must pause before publishing a link.");
          second.start (False, 2);
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced (attempt);
            exit when Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 4;
            delay 0.001;
          end loop;
          Clair.Test.Assertions.assert_true
            (reporter, Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 4,
             "Both competing re-admissions must transfer before either marker wins.");
          TE_Tester.filter_caret_admission_pause_for_test (editor.all, 2);
          first.join (failed);
          Clair.Test.Assertions.assert_true (reporter, not failed, "First marker must settle without failure.");
          editor.on_mouse_motion (motion'Access);
          TE_Tester.resume_caret_admission_for_test (editor.all);
          second.join (failed);
          Clair.Test.Assertions.assert_true (reporter, not failed, "Redundant marker must drain without failure.");
        exception
          when others =>
            TE_Tester.resume_caret_admission_for_test (editor.all);
            gate.release_all;
            raise;
        end;
        gate.release_all;
        expected := (3, 6);
      else
        occupy_blocking_workers (session, gate);
        TE_Tester.pause_next_caret_admission_for_test (editor.all);
        declare
          caller : Input_Caller;
        begin
          caller.start (race in Press_Release_Gap | Press_Cancel_Gap,
                        (if race in Press_Release_Gap | Press_Cancel_Gap then 3 else 6));
          Clair.Test.Assertions.assert_true
            (reporter, TE_Tester.wait_for_caret_admission_pause_for_test (editor.all),
             "Native input must pause in the Session-transfer-to-marker interval.");
          if race in Press_Cancel_Gap | Motion_Cancel_Gap then
            editor.on_input_reset (cancel'Access);
          else
            editor.on_button_release (release_event'Access);
          end if;
          motion.motion.x := 2;
          editor.on_mouse_motion (motion'Access);
          TE_Tester.resume_caret_admission_for_test (editor.all);
          caller.join (failed);
          Clair.Test.Assertions.assert_true
            (reporter, not failed, "Native marker-gap caller must settle normally.");
        exception
          when others =>
            TE_Tester.resume_caret_admission_for_test (editor.all);
            gate.release_all;
            raise;
        end;
        gate.release_all;
        expected :=
          (case race is
             when Press_Release_Gap => (3, 3),
             when Press_Cancel_Gap => (0, 0),
             when Motion_Release_Gap => (3, 6),
             when others => (3, 3));
      end if;
      wait_wheel_idle (session);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes,
         replace_start, replace_end, attribute_count);
      Clair.Test.Assertions.assert_true
        (reporter, selection = expected,
         "Native admission, release and retirement must keep exact accepted ordering: " & race'Image);
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for race in Drag_Race loop check (race); end loop;
  end test_native_drag_admission_races;

  procedure test_pointer_coordinate_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (base : Document.Offset) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      caret : Caret_Snapshot;
      viewport : Viewport_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      batch : Guiyom.Render_Commands.Batch;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 3, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      procedure extend_to
        (x : Guiyom.Coord; focus, first_line : Document.Offset)
      is
        accepted : Boolean;
      begin
        accepted := TE_Tester.request_caret_async_for_test
          (editor.all, session'Unchecked_Access, x, 0,
           extend_selection => True, pointer_qualified => True);
        wait_wheel_idle (session);
        capture_caret (editor.all, caret);
        capture (editor.all, viewport);
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then caret.valid and then
           caret.position = focus and then
           selection = Guiyom.Text_Input.Selection'
             (Guiyom.Text_Input.Offset(base + 3),
              Guiyom.Text_Input.Offset(focus)) and then
           viewport.first_line_start = first_line and then
           ((selected_paragraph_command_count(batch) > 0) =
              (focus /= base + 3)),
           "Coordinate extension must atomically preserve its semantic " &
           "anchor, reverse, collapse and paint at exact 64-bit positions.");
        Guiyom.Render_Commands.clear (batch);
      end extend_to;
      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic
        (context, base + 24, "abcdefg" & ASCII.LF, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (base, 0, result);
      editor.on_focus_in (null);
      stage_input_window_for_test (session, editor.all, base + 3, base + 3);
      editor.place_caret_at (3, 0, result);
      editor.on_button_press (click'Access);
      extend_to (6, base + 6, base);
      extend_to (1, base + 1, base);
      extend_to (3, base + 3, base);
      editor.move_viewport_lines (1, result);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then not caret.valid,
         "Coordinate extension fixture must hide derived caret geometry.");
      extend_to (2, base + 10, base + 8);
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.live_layouts = 0 and then
         Reference_Provider.diagnostics.provider_references = 0,
         "Coordinate extension must release every temporary layout/lease.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (0);
    check (Document.Offset(2 ** 42));
  end test_pointer_coordinate_selection;

  procedure test_pointer_selection_retirement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Pause_Kind is (Queued, Hit_Test, Final_Stage);
    procedure check
      (pause : Pause_Kind; cancelled, terminal, qualified : Boolean)
    is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      caret : Caret_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      snapshot : Guiyom.Text_Input.Snapshot;
      text_status : Guiyom.Text_Input.Status;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 1, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
      procedure cleanup is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_viewport_staging_for_test (editor.all);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, 7, "abcdefg", False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_focus_in (null);
      stage_input_window_for_test (session, editor.all, 1, 1);
      editor.place_caret_at (1, 0, result);
      if terminal then
        Guiyom.Widget.Tester.set_pointer_epoch_while_idle_for_test
          (editor.all, Interfaces.Unsigned_64'Last - 1);
      end if;
      editor.on_button_press (click'Access);
      case pause is
        when Queued => occupy_blocking_workers (session, gate);
        when Hit_Test =>
          TE_Tester.pause_next_caret_staging_for_test (editor.all);
        when Final_Stage =>
          TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      end case;
      accepted := TE_Tester.request_caret_async_for_test
        (editor.all, session'Unchecked_Access, 5, 0,
         extend_selection => True, pointer_qualified => qualified);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then
         (case pause is
            when Queued => True,
            when Hit_Test =>
              TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
            when Final_Stage =>
              TE_Tester.wait_for_viewport_staging_pause_for_test
                (editor.all)),
         "Accepted coordinate selection must pause outside LCBS.");
      editor.on_button_release (release_event'Access);
      if cancelled then
        editor.on_input_reset (cancel'Access);
        TE_Tester.capture_text_snapshot_for_test
          (editor.all, snapshot, text_status);
        Clair.Test.Assertions.assert_true
          (reporter,
           text_status =
             (if qualified then Guiyom.Text_Input.Applied
              else Guiyom.Text_Input.Pending),
           "Explicit cancel releases only its qualified input barrier.");
      end if;
      gate.release_all;
      TE_Tester.resume_caret_staging_for_test (editor.all);
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes,
         replace_start, replace_end, attribute_count);
      Clair.Test.Assertions.assert_true
        (reporter, caret.valid and then
         caret.position = (if cancelled and qualified then 1 else 5) and then
         selection = Guiyom.Text_Input.Selection'
           (1, (if cancelled and qualified then 1 else 5)),
         "Release preserves the accepted point; cancellation fences every " &
         "qualified selection stage, including terminal capture epochs.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for pause in Pause_Kind loop
      check (pause, False, False, True);
      check (pause, True, False, True);
      check (pause, False, True, True);
      check (pause, True, True, True);
      check (pause, True, False, False);
    end loop;
  end test_pointer_selection_retirement;

  procedure test_pointer_selection_replacement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (reject_new, cancelled : Boolean) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Caret_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      click : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Press,
         button => (x => 1, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      release_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Button_Release,
         button => (x => 100, y => 0, which => Guiyom.Events.Left, others => <>),
         others => <>);
      cancel : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Mouse_Cancel, others => <>);
      procedure cleanup is
      begin
        gate.release_all;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, 7, "abcdefg", False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_focus_in (null);
      stage_input_window_for_test (session, editor.all, 1, 1);
      editor.place_caret_at (1, 0, result);
      editor.on_button_press (click'Access);
      occupy_blocking_workers (session, gate);
      accepted := TE_Tester.request_caret_async_for_test
        (editor.all, session'Unchecked_Access, 5, 0,
         extend_selection => True, pointer_qualified => True);
      Clair.Test.Assertions.assert_true
        (reporter, accepted, "The original endpoint must be admitted.");
      editor.on_button_release (release_event'Access);
      capture_caret (editor.all, before);
      if reject_new then
        saturate_blocking_work (session, gate, occupy => False);
      end if;
      editor.on_button_press (click'Access);
      accepted := TE_Tester.request_caret_async_for_test
        (editor.all, session'Unchecked_Access, 2, 0,
         extend_selection => True, pointer_qualified => True);
      capture_caret (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter, accepted /= reject_new and then
         (if reject_new then after = before
          else after.request_generation > before.request_generation),
         "Only admitted replacement may change the accepted request.");
      if cancelled then editor.on_input_reset (cancel'Access); end if;
      gate.release_all;
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes,
         replace_start, replace_end, attribute_count);
      Clair.Test.Assertions.assert_true
        (reporter, after.valid and then
         after.position =
           (if cancelled then 1 elsif reject_new then 5 else 2) and then
         selection = Guiyom.Text_Input.Selection'
           (1, Guiyom.Text_Input.Offset(after.position)),
         "Rejected new gestures preserve old accepted intent; admitted " &
         "replacement and explicit cancel invalidate only old authority.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (True, False);
    check (True, True);
    check (False, False);
  end test_pointer_selection_replacement;

  procedure test_shift_selection_failure_atomicity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Failure_Kind is (Saturation, Resolve_Allocation, Stage_Allocation, Span_Budget, Revision_Exhaustion);
    procedure check (kind : Failure_Kind; pointer_selection : Boolean) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      caret_before, caret_after : Caret_Snapshot;
      view_before, view_after : Viewport_Snapshot;
      selection_before, selection_after : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      batch : Guiyom.Render_Commands.Batch;
      before_count : Natural;
      goal_valid_before, goal_current_before, goal_valid_after, goal_current_after : Boolean;
      goal_x_before, goal_x_after : Guiyom.Coord;
      procedure capture_selection (selection : out Guiyom.Text_Input.Selection) is
      begin
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes, replace_start, replace_end, attribute_count);
      end capture_selection;
      procedure cleanup is
      begin
        gate.release_all;
        Reference_Provider.fail_create_on(0);
        Reference_Provider.set_range_box_count(1);
        Guiyom.Render_Commands.clear(batch);
        if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
        destroy_editor(editor);
        Document.close(context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources(True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
      initialized := True;
      Document_Tester.open_synthetic(context, 15, "abcdefg" & ASCII.LF & "abcdefg", False, status);
      editor := TE.create(context, Reference_Provider.get_factory);
      editor.arrange((0, 0, 320, 2));
      editor.set_viewport_anchor(0, 0, result);
      editor.on_focus_in(null);
      stage_input_window_for_test(session, editor.all, 0, 0);
      editor.place_caret_at(1, 0, result);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down, True);
      wait_wheel_idle(session);
      capture_caret(editor.all, caret_before);
      capture_selection(selection_before);
      TE_Tester.vertical_goal_for_test(editor.all, goal_valid_before, goal_current_before, goal_x_before);
      editor.draw(batch);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret_before.valid and then caret_before.position = 9 and then
         selection_before = Guiyom.Text_Input.Selection'(1, 9) and then
         selected_paragraph_command_count(batch) = 2 and then goal_valid_before and then goal_current_before and then
         goal_x_before = 1,
         "Shift failure fixture must publish a real selection, focus caret, overlay and preferred vertical goal.");
      Guiyom.Render_Commands.clear(batch);
      if kind = Revision_Exhaustion then
        TE_Tester.set_input_revision_for_test(editor.all, Guiyom.Text_Input.Revision'Last);
      end if;
      capture_caret(editor.all, caret_before);
      capture(editor.all, view_before);
      capture_selection(selection_before);
      TE_Tester.vertical_goal_for_test(editor.all, goal_valid_before, goal_current_before, goal_x_before);
      editor.draw(batch);
      before_count := selected_paragraph_command_count(batch);
      Guiyom.Render_Commands.clear(batch);
      case kind is
        when Saturation => saturate_blocking_work(session, gate);
        when Resolve_Allocation =>
          Reference_Provider.fail_create_on(Reference_Provider.diagnostics.create_attempts + 1, True);
        when Stage_Allocation =>
          Reference_Provider.fail_create_on(Reference_Provider.diagnostics.create_attempts + 2, True);
        when Span_Budget => Reference_Provider.set_range_box_count(4_097);
        when Revision_Exhaustion => null;
      end case;
      if pointer_selection then
        accepted := TE_Tester.request_caret_async_for_test
          (editor.all, session'Unchecked_Access, 5, 1,
           extend_selection => True, pointer_qualified => True);
      else
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access,
           Guiyom.Events.Standard_Right, True);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, accepted = (kind /= Saturation), "Shift admission must expose exact bounded rejection.");
      gate.release_all;
      wait_wheel_idle(session);
      Reference_Provider.fail_create_on(0);
      Reference_Provider.set_range_box_count(1);
      capture_caret(editor.all, caret_after);
      capture(editor.all, view_after);
      capture_selection(selection_after);
      TE_Tester.vertical_goal_for_test(editor.all, goal_valid_after, goal_current_after, goal_x_after);
      editor.draw(batch);
      Clair.Test.Assertions.assert_true
        (reporter, (if accepted then caret_after.request_generation > caret_before.request_generation
                    else caret_after.request_generation = caret_before.request_generation),
         "Only accepted Shift admission may advance the request frontier.");
      -- The request frontier records admission, not committed caret geometry.
      caret_after.request_generation := caret_before.request_generation;
      Clair.Test.Assertions.assert_true
        (reporter, caret_after = caret_before and then selection_after = selection_before and then
         view_after.published_generation = view_before.published_generation and then
         view_after.first_line_start = view_before.first_line_start and then
         selected_paragraph_command_count(batch) = before_count and then
         goal_valid_after = goal_valid_before and then goal_current_after = goal_current_before and then
         goal_x_after = goal_x_before,
         "Failed Shift must preserve committed caret, selection, overlay, viewport and goal [" & Failure_Kind'Image(kind) & "].");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Failure_Kind loop
      check (kind, False);
      check (kind, True);
    end loop;
  end test_shift_selection_failure_atomicity;

  procedure test_shift_arrow_atomic_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    status : Document.Status;
    result : TE.Viewport_Status;
    batch : Guiyom.Render_Commands.Batch;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    selection : Guiyom.Text_Input.Selection;
    composition_active : Boolean;
    composition_bytes, attribute_count : Natural;
    replace_start, replace_end : Guiyom.Text_Input.Offset;
    procedure check
      (key : Guiyom.Events.Standard_Key; anchor, focus, first_line : Document.Offset;
       native : Boolean := False; residual : Guiyom.Extent := 0)
    is
      accepted : Boolean := True;
      event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key => (logical_key => (standard => key, others => <>),
                 modifiers => (standard_known => Guiyom.Events.STANDARD_MOD_ALL,
                               standard_active => Guiyom.Events.STANDARD_MOD_SHIFT, others => <>),
                 others => <>), others => <>);
    begin
      if native then
        editor.on_key_press(event'Access);
      else
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, key, extend_selection => True);
      end if;
      wait_wheel_idle(session);
      capture_caret(editor.all, caret);
      capture(editor.all, viewport);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes, replace_start, replace_end, attribute_count);
      editor.draw(batch);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = focus and then
         selection = Guiyom.Text_Input.Selection'(Guiyom.Text_Input.Offset(anchor), Guiyom.Text_Input.Offset(focus)) and then
         viewport.first_line_start = first_line and then viewport.vertical_residual = residual and then
         (if anchor = focus or else Document.Offset'Max(anchor, focus) <= first_line
          then selected_paragraph_command_count(batch) = 0
          else selected_paragraph_command_count(batch) > 0),
         "Shift must atomically preserve its anchor and publish focus/caret/overlay without unwanted scrolling. Key=" &
         Guiyom.Events.Standard_Key'Image(key) & " focus=" & Document.Offset'Image(caret.position) &
         " anchor=" & Guiyom.Text_Input.Offset'Image(selection.anchor_offset));
      Guiyom.Render_Commands.clear(batch);
    end check;
    procedure cleanup is
    begin
      Guiyom.Render_Commands.clear(batch);
      if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
      destroy_editor(editor);
      Document.close(context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'Unchecked_Access, initial_client_size => (320, 128), title => "Shift selection");
    Document_Tester.open_synthetic(context, 13, "abcd" & ASCII.LF & "x" & ASCII.LF & "abcdef", False, status);
    editor := TE.create(context);
    window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.arrange((0, 0, 320, 128));
    editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null);
    wait_wheel_idle(session);
    editor.place_caret_at(0, 0, result);
    wait_wheel_idle(session);
    check(Guiyom.Events.Standard_Right, 0, 1, 0, native => True);
    check(Guiyom.Events.Standard_Left, 0, 0, 0, native => True);
    cleanup;

    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    Document_Tester.open_synthetic(context, 13, "abcd" & ASCII.LF & "x" & ASCII.LF & "abcdef", False, status);
    editor := TE.create(context, Reference_Provider.get_factory);
    editor.arrange((0, 0, 320, 3));
    editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null);
    stage_input_window_for_test(session, editor.all, 0, 0);
    editor.place_caret_at(1, 0, result);
    capture_caret(editor.all, caret);
    TE_Tester.input_state_for_test
      (editor.all, selection, composition_active, composition_bytes, replace_start, replace_end, attribute_count);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then caret.valid and then caret.position = 1 and then
       selection = Guiyom.Text_Input.Selection'(1, 1),
       "Shift fixture needs a valid collapsed origin. Result=" & TE.Viewport_Status'Image(result) &
       " anchor=" & Guiyom.Text_Input.Offset'Image(selection.anchor_offset));
    check(Guiyom.Events.Standard_Right, 1, 2, 0);
    check(Guiyom.Events.Standard_Right, 1, 3, 0);
    check(Guiyom.Events.Standard_Left, 1, 2, 0);
    check(Guiyom.Events.Standard_Left, 1, 1, 0);
    check(Guiyom.Events.Standard_Left, 1, 0, 0);
    check(Guiyom.Events.Standard_Right, 1, 1, 0);
    editor.place_caret_at(3, 0, result);
    wait_wheel_idle(session);
    check(Guiyom.Events.Standard_Down, 3, 6, 0);
    check(Guiyom.Events.Standard_Down, 3, 10, 0);
    check(Guiyom.Events.Standard_Up, 3, 6, 0);
    check(Guiyom.Events.Standard_Up, 3, 3, 0);
    cleanup;

    -- Detached one-line viewport exercises the same admitted worker without
    -- Window maintenance resizing the deliberately tiny fixture.
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    Document_Tester.open_synthetic(context, 13, "abcd" & ASCII.LF & "x" & ASCII.LF & "abcdef", False, status);
    editor := TE.create(context, Reference_Provider.get_factory);
    editor.arrange((0, 0, 320, 1));
    editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null);
    stage_input_window_for_test(session, editor.all, 0, 0);
    editor.place_caret_at(3, 0, result);
    check(Guiyom.Events.Standard_Down, 3, 6, 5);
    check(Guiyom.Events.Standard_Down, 3, 10, 7);
    check(Guiyom.Events.Standard_Up, 3, 6, 5);
    check(Guiyom.Events.Standard_Up, 3, 3, 0);
    check(Guiyom.Events.Standard_Right, 3, 4, 0);
    check(Guiyom.Events.Standard_Right, 3, 5, 5);
    check(Guiyom.Events.Standard_Left, 3, 4, 0);
    cleanup;

    Reference_Provider.set_content_line_heights(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    Document_Tester.open_synthetic(context, 13, "abcd" & ASCII.LF & "x" & ASCII.LF & "abcdef", False, status);
    editor := TE.create(context, Reference_Provider.get_factory);
    editor.arrange((0, 0, 320, 6));
    editor.set_viewport_anchor(0, 2, result);
    editor.on_focus_in(null);
    stage_input_window_for_test(session, editor.all, 0, 0);
    editor.place_caret_at(3, 0, result);
    check(Guiyom.Events.Standard_Down, 3, 6, 0, residual => 2);
    check(Guiyom.Events.Standard_Down, 3, 10, 0, residual => 2);
    check(Guiyom.Events.Standard_Up, 3, 6, 0, residual => 2);
    check(Guiyom.Events.Standard_Up, 3, 3, 0, residual => 2);
    cleanup;
    Reference_Provider.set_content_line_heights(False);
  exception
    when others => cleanup; Reference_Provider.set_content_line_heights(False); raise;
  end test_shift_arrow_atomic_selection;

  procedure test_committed_selection_presentation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    batch : Guiyom.Render_Commands.Batch;
    selected_count : Natural := 0;
    before_draw : Reference_Provider.Diagnostic_Snapshot;
    procedure cleanup is
    begin
      Reference_Provider.set_range_box_count (1);
      Reference_Provider.fail_create_on (0);
      Reference_Provider.fail_compute_on (0);
      Guiyom.Render_Commands.clear (batch);
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 7, "abc" & ASCII.LF & "def", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 2));
    editor.set_viewport_anchor (0, 0, result);
    editor.on_focus_in (null);
    stage_input_window_for_test (session, editor.all, 0, 0);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection := (anchor_offset => 1, focus_offset => 6);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, result);
    before_draw := Reference_Provider.diagnostics;
    Document_Tester.set_fail_reads_for_test (context, True);
    Reference_Provider.fail_compute_on (before_draw.compute_attempts + 1);
    editor.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
        selected_count := selected_count + 1;
        if selected_count = 1 then
          Clair.Test.Assertions.assert_true
            (reporter, Natural(command.selection_rectangles.Length) = 2 and then
             command.selection_rectangles(1).x = 1 and then command.selection_rectangles(1).width = 2 and then
             command.selection_rectangles(2).x = 3 and then command.selection_rectangles(2).width >= 1,
             "First selected paragraph must carry the clipped glyph range and a proven selected-LF marker.");
        else
          Clair.Test.Assertions.assert_true
            (reporter, Natural(command.selection_rectangles.Length) = 1 and then
             command.selection_rectangles(1).x = 0 and then command.selection_rectangles(1).width = 2 and then
             command.selected_para_y = 1,
             "Second selected paragraph must carry exact local range geometry.");
        end if;
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then result = TE.Presented and then selected_count = 2 and then
       Reference_Provider.diagnostics.compute_attempts = before_draw.compute_attempts,
       "Committed selection must publish bounded geometry and draw through immutable paragraph commands without source I/O or Layout construction.");
    Reference_Provider.fail_compute_on (0);
    Document_Tester.set_fail_reads_for_test (context, False);
    Guiyom.Render_Commands.clear (batch);
    editor.place_caret_at (2, 0, result);
    editor.draw (batch);
    selected_count := 0;
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then selected_count := selected_count + 1; end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then selected_count = 0 and then paragraph_command_count(batch) = 2,
       "Collapsing selection must immediately suppress old highlights while retaining valid normal paragraph text.");
    Guiyom.Render_Commands.clear (batch);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection := (0, 2);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    Reference_Provider.fail_create_on (Reference_Provider.diagnostics.create_attempts + 1, True);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then result = TE.Resource_Limited and then
       selected_paragraph_command_count(batch) = 0 and then paragraph_command_count(batch) = 2,
       "Selection staging allocation failure must preserve normal text and hide superseded selection geometry.");
    Reference_Provider.fail_create_on (0);
    Guiyom.Render_Commands.clear (batch);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then selected_paragraph_command_count(batch) = 1,
       "Selection geometry must recover after provider allocation failure.");
    Guiyom.Render_Commands.clear (batch);
    Reference_Provider.set_range_box_count (4_097);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Resource_Limited and then selected_paragraph_command_count(batch) = 1,
       "Excess provider selection boxes must reject candidate publication and preserve the previous exact selection.");
    Reference_Provider.set_range_box_count (1);
    Guiyom.Render_Commands.clear (batch);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.composition.active := True;
    transaction.composition.replacement_range := (0, 2);
    transaction.composition.text := UString.To_Unbounded_String ("XY");
    transaction.composition.selection := (0, 2);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then result = TE.Presented and then
       selected_paragraph_command_count(batch) = 0 and then caret_command_count(batch) > 0,
       "Composition projection must retire committed selection overlay and retain composition-local presentation.");
    Guiyom.Render_Commands.clear (batch);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.composition := (others => <>);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then result = TE.Presented and then
       selected_paragraph_command_count(batch) = 1,
       "Composition retirement must restore the current committed selection in document coordinates.");
    Guiyom.Render_Commands.clear (batch);
    Document.replace_range (context, Document.INITIAL_REVISION, 0, 0, "Z", status);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, status = Document.Success and then result = TE.Presented and then
       selected_paragraph_command_count(batch) = 0 and then paragraph_command_count(batch) = 2,
       "A new document viewport must not reinterpret an old selection bound to the previous revision.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_committed_selection_presentation;

  procedure test_committed_selection_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    procedure run_case
      (extent : Document.Offset; text : String; selection : Guiyom.Text_Input.Selection;
       expected_rectangles : Positive; expected_width : Guiyom.Coord)
    is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      status : Document.Status;
      result : TE.Viewport_Status;
      text_status : Guiyom.Text_Input.Status;
      transaction : Guiyom.Text_Input.Transaction;
      batch : Guiyom.Render_Commands.Batch;
      line : Line_Snapshot;
      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Document_Tester.open_synthetic (context, extent, text, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_focus_in (null);
      stage_input_window_for_test (session, editor.all, 0, 0);
      TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := selection;
      TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
      editor.set_viewport_anchor (0, 0, result);
      editor.draw (batch);
      capture_line (editor.all, 1, line);
      Clair.Test.Assertions.assert_true
        (reporter, text_status = Guiyom.Text_Input.Applied and then result = TE.Presented and then
         selected_paragraph_command_count(batch) = 1,
         "Reversed UTF-8, empty LF and large bounded segments must publish one selected paragraph.");
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
          Clair.Test.Assertions.assert_true
            (reporter, Natural(command.selection_rectangles.Length) = expected_rectangles and then
             (if expected_width /= 0 then command.selection_rectangles(1).width = expected_width
              else line.valid and then line.segment_end - line.segment_start <= TE_Tester.max_segment_bytes_for_test and then
                command.selection_rectangles(1).width = Guiyom.Coord(line.segment_end - line.segment_start)) and then command.selection_rectangles(1).y = 0,
             "Selection must map exact UTF-8 endpoints, mark only proven LF, and retain paragraph-local geometry. Extent=" &
             Document.Offset'Image(extent) & " width=" & Guiyom.Coord'Image(command.selection_rectangles(1).width));
        end if;
      end loop;
      cleanup;
    exception
      when others => cleanup; raise;
    end run_case;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    run_case (1, [1 => ASCII.LF], (1, 0), 1, 1);
    run_case (4, "A" & Character'Val(16#C3#) & Character'Val(16#A9#) & "B", (3, 1), 1, 1);
    run_case (2 ** 32, "a", (0, 2 ** 32), 1, 0);
    run_case (2 ** 42, "a", (2 ** 42, 0), 1, 0);
    Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
    initialized := False;
  exception
    when others =>
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); end if;
      raise;
  end test_committed_selection_boundaries;

  procedure test_selection_staging_sibling_progress
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    context : Document.Context;
    first, second : TE.Text_Editor_Access := null;
    document_status : Document.Status;
    result, admission : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    held : array (1 .. 10) of Boolean := [others => False];
    gate : aliased Blocking_Gate;
    batch : Guiyom.Render_Commands.Batch;
    pending, other_pending : Boolean;
    count, outstanding, credits, frames, waiting : Natural;

    procedure require (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end require;

    procedure select_range (editor : TE.Text_Editor_Access) is
      transaction : Guiyom.Text_Input.Transaction;
    begin
      TE_Tester.input_authority_for_test
        (editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (1, 6);
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      require(text_status = Guiyom.Text_Input.Applied, "Sibling selection uses live focused input authority.");
    end select_range;

    procedure cleanup is
    begin
      gate.release_all;
      Guiyom.Render_Commands.clear(batch);
      if first /= null then
        for index in held'Range loop
          if held(index) then
            held(index) := False;
            TE_Tester.release_staging_slot_for_test(first.all, index);
          end if;
        end loop;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      first := null; second := null;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
        initialized := False;
      end if;
      Document.close(context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (320, 128), "Ready selection siblings");
    Document_Tester.open_synthetic
      (context, 7, "abc" & ASCII.LF & "def", False, document_status);
    first := TE.create(context);
    second := TE.create(context);
    window.add_child(Guiyom.Widget.Widget_Access(first));
    window.add_child(Guiyom.Widget.Widget_Access(second));
    first.arrange((0, 0, 320, 128));
    second.arrange((0, 0, 320, 128));
    first.set_viewport_anchor(0, 0, result);
    second.set_viewport_anchor(0, 0, result);
    first.on_focus_in(null);
    second.on_focus_in(null);
    wait_wheel_idle(session);
    for index in held'Range loop
      count := TE_Tester.reserve_staging_slot_for_test(first.all);
      require(count = index, "The first Editor owns all ten real staging reservations.");
      held(index) := True;
    end loop;
    saturate_blocking_work(session, gate);
    select_range(first);
    select_range(second);
    TE_Tester.pending_restage_for_test(first.all, pending, admission);
    TE_Tester.pending_restage_for_test(second.all, other_pending, admission);
    require(pending and then other_pending,
      "One original Window owns both a staging-waiting node and a ready sibling.");
    gate.release_all;
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      TE_Tester.pending_restage_for_test(second.all, other_pending, admission);
      exit when not other_pending and then
        Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
      delay 0.001;
    end loop;
    second.draw(batch);
    require(selected_paragraph_command_count(batch) = 2,
      "A ready sibling passes the waiting suffix without a whole-list scan.");
    Guiyom.Render_Commands.clear(batch);
    TE_Tester.pending_restage_for_test(first.all, pending, admission);
    Guiyom.Session.Tester.blocking_credit_counts_for_test
      (session, outstanding, credits, frames, waiting);
    require(pending and then outstanding = 0 and then credits = 0 and then
      frames = 0 and then waiting = 0,
      "Only blocked staging remains; no repeated Session-credit work is armed.");
    held(1) := False;
    TE_Tester.release_staging_slot_for_test(first.all, 1);
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      TE_Tester.pending_restage_for_test(first.all, pending, admission);
      exit when not pending and then
        Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
      delay 0.001;
    end loop;
    first.draw(batch);
    require(not pending and then selected_paragraph_command_count(batch) = 2,
      "Actual returned capacity independently resumes the waiting sibling.");
    cleanup;
  exception when others => cleanup; raise;
  end test_selection_staging_sibling_progress;

  procedure test_selection_staging_readiness
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Race_Kind is
      (Basic, Offer_Gap, Return_Gap, Emitter_Replace, Emitter_Composition,
       Emitter_Reparent, Emitter_Retire, Cross_Session_Retire, Stale_Selection, Unresolved_Committed);

    procedure run_case (kind : Race_Kind; projected : Boolean := False) is
      session, session_b : aliased Guiyom.Session.Context;
      initialized, initialized_b, blocked, session_closed : Boolean := False;
      window, replacement : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      identity : Guiyom.Window_Identity;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      document_status : Document.Status;
      result, admission : TE.Viewport_Status;
      text_status : Guiyom.Text_Input.Status;
      batch : Guiyom.Render_Commands.Batch;
      held : array (1 .. 10) of Boolean := [others => False];
      pending, reserved, ready, emitting, failed, seed_valid, captured : Boolean;
      outstanding, credits, frames, waiting, count : Natural;
      state : Finalizer_State;
      gate : aliased Blocking_Gate;
      snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;

      procedure require (condition : Boolean; message : String) is
      begin
        Clair.Test.Assertions.assert_true
          (reporter, condition, Race_Kind'Image(kind) & ": " & message);
        if not condition then raise Program_Error with message; end if;
      end require;

      procedure select_range (first, last : Guiyom.Text_Input.Offset; composition : Boolean := projected) is
        transaction : Guiyom.Text_Input.Transaction;
      begin
        TE_Tester.input_authority_for_test
          (editor.all, transaction.expected_revision, transaction.activation_epoch);
        transaction.selection := (first, last);
        if composition then
          transaction.composition.active := True;
          transaction.composition.replacement_range := (0, 0);
          transaction.composition.text := UString.To_Unbounded_String("X");
          transaction.composition.selection := (1, 1);
        end if;
        TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
      end select_range;

      procedure resume is
      begin
        gate.release_all;
        if editor /= null then
          TE_Tester.set_selection_stage_pause_for_test (editor.all, False, False, False);
        end if;
      end resume;

      procedure pump is
      begin
        if kind = Cross_Session_Retire and then window.is_null then
          -- A parked Closing Session resumes through explicit finalization,
          -- not through its stopped ordinary event-source opportunity.
          if not session_closed then
            Guiyom.Session.finalize(session);
            session_closed := True;
          end if;
          TE_Tester.pending_restage_for_test(editor.all, pending, admission);
          return;
        end if;
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
          TE_Tester.pending_restage_for_test (editor.all, pending, admission);
          exit when not pending and then
            Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
          delay 0.001;
        end loop;
      end pump;

      procedure release_slot (index : Positive) is
      begin
        held(index) := False;
        TE_Tester.release_staging_slot_for_test (editor.all, index);
      end release_slot;

      procedure cleanup is
      begin
        resume;
        Guiyom.Render_Commands.clear (batch);
        if editor /= null then
          for index in held'Range loop
            if held(index) then release_slot(index); end if;
          end loop;
          pump;
        end if;
        if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
        if not replacement.is_null then Guiyom.Widget.Window.destroy(replacement); end if;
        editor := null;
        -- The reparented Editor may retain old Runtime paragraph resources
        -- after Session A itself is quiescent. Drain B before closing owner A.
        if initialized_b then
          Guiyom.Session.Reference_Runtime_Fixture.finalize(session_b);
          initialized_b := False;
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
          initialized := False;
        end if;
        Document.close(context);
      end cleanup;

      task type Action is
        entry start;
      end Action;
      task body Action is
      begin
        select
          accept start;
        or
          terminate;
        end select;
        if kind = Offer_Gap then select_range(1, 6);
        else release_slot(1);
        end if;
        state.finish(False);
      exception when others => state.finish(True);
      end Action;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources(True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 128), "Selection staging readiness");
      identity := Guiyom.Widget.Window.Tester.identity_for_test(window);
      Document_Tester.open_synthetic
        (context, 7, "abc" & ASCII.LF & "def", False, document_status);
      editor := TE.create(context);
      window.add_child(Guiyom.Widget.Widget_Access(editor));
      editor.arrange((0, 0, 320, 128));
      editor.set_viewport_anchor(0, 0, result);
      editor.on_focus_in(null);
      wait_wheel_idle(session);
      for index in held'Range loop
        count := TE_Tester.reserve_staging_slot_for_test(editor.all);
        require(count = index, "the actual ten inline slots are occupied");
        held(index) := True;
      end loop;

      if kind /= Offer_Gap and then kind /= Return_Gap then
        select_range(1, 6);
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
        require(text_status = Guiyom.Text_Input.Applied and then pending and then
          not reserved and then not ready and then not emitting and then not failed,
          "accepted input waits in the original Window with no false readiness");
        if projected then
          TE_Tester.pending_seed_for_test(editor.all, seed_valid, captured);
          require(seed_valid and then not captured and then
            TE_Tester.composition_references_for_test(editor.all) = 1,
            "full composition capture parks only scalar demand, without an unowned retain");
        end if;
        -- Selection may independently refresh the bounded native-input window.
        -- Drain that admitted work before observing the presentation obligation.
        wait_wheel_idle(session);
        Guiyom.Session.Tester.blocking_credit_counts_for_test
          (session, outstanding, credits, frames, waiting);
        require(outstanding = 0 and then credits = 0 and then frames = 0 and then waiting = 0,
          "staging pressure occupies neither Session worker nor admission credit");
        editor.draw(batch);
        require(selected_paragraph_command_count(batch) = 0,
          "accepted input immediately suppresses stale selection geometry");
        Guiyom.Render_Commands.clear(batch);
      end if;

      if kind = Basic or else kind = Stale_Selection or else kind = Unresolved_Committed then
        if kind = Basic then select_range(0, 2);
        elsif kind = Unresolved_Committed then select_range(0, 2, False);
        else select_range(0, 0);
        end if;
        release_slot(1);
      else
        TE_Tester.set_selection_stage_pause_for_test
          (editor.all, kind /= Offer_Gap and then kind /= Return_Gap,
           kind = Return_Gap, kind = Offer_Gap);
        declare
          action_task : Action;
        begin
          action_task.start;
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced(attempt);
            exit when TE_Tester.selection_stage_paused_for_test
              (editor.all, emitter => kind /= Offer_Gap and then kind /= Return_Gap,
               settlement => kind = Return_Gap) or else state.is_done;
            delay 0.001;
          end loop;
          require(not state.is_done, "the exact unlocked race boundary paused");
          if kind = Offer_Gap then
            release_slot(1);
          elsif kind = Return_Gap or else kind = Emitter_Replace then
            select_range(0, 2);
          elsif kind = Emitter_Composition then
            saturate_blocking_work(session, gate);
            release_slot(2);
            select_range(1, 6, True);
            require(TE_Tester.composition_references_for_test(editor.all) = 2,
              "the replacement composition retains its captured stage behind the existing emitter");
            count := TE_Tester.reserve_staging_slot_for_test(editor.all);
            require(count = 1, "the displaced committed slot is separately settled");
            held(count) := True;
            select_range(0, 2);
            TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
            require(reserved and then emitting and then not failed and then
              TE_Tester.reserve_staging_slot_for_test(editor.all) = 0,
              "active emitter replacement receives the exact composition slot without free capacity");
          elsif kind = Emitter_Reparent or else kind = Emitter_Retire or else
                kind = Cross_Session_Retire
          then
            if kind = Cross_Session_Retire then
              Guiyom.Session.Reference_Runtime_Fixture.initialize(session_b);
              initialized_b := True;
            end if;
            replacement := Guiyom.Widget.Window.create
              ((if initialized_b then session_b'Unchecked_Access else session'Unchecked_Access),
               (320, 128), "Replacement stage owner");
            replacement.add_child(Guiyom.Widget.Widget_Access(editor));
            editor.arrange((0, 0, 320, 128));
            if kind = Emitter_Retire or else kind = Cross_Session_Retire then
              Guiyom.Widget.Window.destroy(window);
              Guiyom.Session.Tester.capture_window_registry_entry_for_test
                (session, identity, snapshot);
              require(snapshot.cleanup_waiting and then snapshot.object_present,
                "old Window cleanup parks on its exact in-flight emitter");
              for opportunity in 1 .. 8 loop
                pragma Unreferenced(opportunity);
                Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
              end loop;
              Guiyom.Session.Tester.capture_window_registry_entry_for_test
                (session, identity, snapshot);
              require(snapshot.cleanup_waiting and then not snapshot.cleanup_work_queued,
                "a paused emitter does not poll cleanup or drop original Session lifetime");
              if kind = Cross_Session_Retire then
                begin Guiyom.Session.finalize(session);
                exception when Program_Error => blocked := True; end;
                require(blocked and then Guiyom.Session.Tester.runtime_lease_is_active_for_test(session),
                  "the original Session cannot finalize through the cross-Session emitter gap");
              end if;
            end if;
          end if;
          resume;
        exception when others => resume; raise;
        end;
        require(state.is_done and then not state.has_failed, "return/offer action settled once");
      end if;

      if kind /= Emitter_Retire and then kind /= Cross_Session_Retire then
        TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
        require(reserved and then ready and then not emitting and then not failed,
          "real slot return is reserved and claimable before its readiness hint");
        count := TE_Tester.reserve_staging_slot_for_test(editor.all);
        require(count = 0, "a fresh synchronous caller cannot steal returned capacity");
      end if;
      pump;
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      require(not pending, "the original owner settles without another input or timer");
      if kind = Cross_Session_Retire then
        require(not Guiyom.Session.Tester.runtime_lease_is_active_for_test(session),
          "original Session releases its own lifetime after exact emitter settlement");
      end if;
      editor.draw(batch);
      count := selected_paragraph_command_count(batch);
      require(
        (if projected and then
             (kind = Basic or else kind = Return_Gap or else
              kind = Emitter_Replace or else kind = Offer_Gap)
         then TE_Tester.projection_active_for_test(editor.all) and then
              paragraph_command_count(batch) = 2 and then caret_command_count(batch) > 0 and then
              TE_Tester.composition_references_for_test(editor.all) = 1
         else count =
           (if kind = Basic or else kind = Return_Gap or else
               kind = Emitter_Replace or else kind = Emitter_Composition or else
               kind = Unresolved_Committed then 1
            elsif kind = Offer_Gap then 2 else 0)),
        "only the latest current semantic selection or composition can publish");
      Guiyom.Render_Commands.clear(batch);
      cleanup;
      declare
        diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
      begin
        require(diagnostics.provider_references = 0 and then diagnostics.live_layouts = 0,
          "all reservations and Provider resources settle through normal teardown");
      end;
    exception when others => cleanup; raise;
    end run_case;
  begin
    for kind in Basic .. Stale_Selection loop run_case(kind); end loop;
    for kind in Race_Kind loop
      if kind /= Emitter_Composition and then kind /= Stale_Selection then
        run_case(kind, projected => True);
      end if;
    end loop;
  end test_selection_staging_readiness;

  procedure test_committed_selection_async_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    batch : Guiyom.Render_Commands.Batch;
    before, after : Viewport_Snapshot;
    selected_revision : Guiyom.Text_Input.Revision;
    activation : Guiyom.Text_Input.Activation_Epoch;
    pending : Boolean;
    admission : TE.Viewport_Status;
    procedure recover is
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        TE_Tester.pending_restage_for_test (editor.all, pending, admission);
        exit when not pending and then
          Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        delay 0.001;
      end loop;
      TE_Tester.pending_restage_for_test (editor.all, pending, admission);
      Clair.Test.Assertions.assert_false
        (reporter, pending, "Reserved selection recovery must settle its inline owner.");
      wait_wheel_idle (session);
    end recover;
    procedure select_range (first, last : Guiyom.Text_Input.Offset) is
    begin
      transaction := (others => <>);
      TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (first, last);
      TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    end select_range;
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
      Guiyom.Render_Commands.clear (batch);
      if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
      destroy_editor(editor);
      Document.close(context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'Unchecked_Access, initial_client_size => (320, 128), title => "Selection recovery");
    Document_Tester.open_synthetic(context, 7, "abc" & ASCII.LF & "def", False, status);
    editor := TE.create(context);
    window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.arrange((0, 0, 320, 128));
    editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null);
    wait_wheel_idle(session);
    select_range(1, 6);
    wait_wheel_idle(session);
    editor.draw(batch);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then selected_paragraph_command_count(batch) = 2,
       "Accepted selection-only input must asynchronously stage its visible overlay. Status=" &
       Guiyom.Text_Input.Status'Image(text_status) & " selected=" &
       Natural'Image(selected_paragraph_command_count(batch)) & " paragraphs=" & Natural'Image(paragraph_command_count(batch)));
    Guiyom.Render_Commands.clear(batch);
    capture(editor.all, before);
    saturate_blocking_work(session, gate);
    select_range(0, 2);
    editor.draw(batch);
    capture(editor.all, after);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then
       after.document_revision = before.document_revision and then
       after.published_generation = before.published_generation and then
       selected_paragraph_command_count(batch) = 0 and then paragraph_command_count(batch) = 2,
       "Rejected selection restage must preserve accepted input and valid text while suppressing old geometry.");
    Guiyom.Render_Commands.clear(batch);
    TE_Tester.pending_restage_for_test (editor.all, pending, admission);
    Clair.Test.Assertions.assert_true
      (reporter, pending and then admission = TE.Pending,
       "Rejected Session admission must retain one exact Window-owned selection seed.");
    -- Several rejected requests coalesce into the same inline owner.
    select_range (1, 6);
    select_range (0, 2);
    gate.release_all;
    recover;
    editor.draw(batch);
    Clair.Test.Assertions.assert_true
      (reporter, selected_paragraph_command_count(batch) = 1,
       "Returned Session capacity must automatically restore the latest selection without explicit viewport staging.");
    Guiyom.Render_Commands.clear(batch);
    TE_Tester.input_authority_for_test(editor.all, selected_revision, activation);
    editor.place_caret_at(1, 0, result);
    -- Force a revision collision without restoring the semantic fingerprint.
    TE_Tester.set_input_revision_for_test(editor.all, selected_revision);
    editor.draw(batch);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then selected_paragraph_command_count(batch) = 0 and then
       paragraph_command_count(batch) = 2,
       "A repeated input revision must not resurrect geometry for a different semantic selection.");
    Guiyom.Render_Commands.clear(batch);
    TE_Tester.pause_next_viewport_staging_for_test(editor.all);
    select_range(1, 6);
    Clair.Test.Assertions.assert_true
      (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all),
       "Selection staging must reach its deterministic publication pause.");
    editor.place_caret_at(2, 0, result);
    TE_Tester.resume_viewport_staging_for_test(editor.all);
    wait_wheel_idle(session);
    editor.draw(batch);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then selected_paragraph_command_count(batch) = 0 and then
       paragraph_command_count(batch) = 2,
       "Late selection geometry must remain suppressed after a newer collapsed caret wins.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_committed_selection_async_recovery;

  procedure test_selection_pending_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (allocation_failure, reparent, retire : Boolean; terminal_close : Boolean := False;
       composition, cross_session : Boolean := False) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session, session_b : aliased Guiyom.Session.Context;
      initialized, initialized_b : Boolean := False;
      window, replacement : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate, gate_b : aliased Blocking_Gate;
      status : Document.Status;
      result, admission : TE.Viewport_Status;
      text_status : Guiyom.Text_Input.Status;
      transaction : Guiyom.Text_Input.Transaction;
      batch : Guiyom.Render_Commands.Batch;
      pending : Boolean := False;
      procedure select_range (first, last : Guiyom.Text_Input.Offset) is
      begin
        transaction := (others => <>);
        TE_Tester.input_authority_for_test
          (editor.all, transaction.expected_revision, transaction.activation_epoch);
        transaction.selection := (first, last);
        if composition then
          transaction.composition.active := True;
          transaction.composition.replacement_range := (0, 0);
          transaction.composition.text := UString.To_Unbounded_String("X");
          transaction.composition.selection := (1, 1);
        end if;
        TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
      end select_range;
      procedure cleanup is
      begin
        gate.release_all; gate_b.release_all;
        Guiyom.Render_Commands.clear (batch);
        if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
        if not replacement.is_null then Guiyom.Widget.Window.destroy (replacement); end if;
        editor := null;
        if initialized_b then
          Guiyom.Session.Reference_Runtime_Fixture.finalize(session_b);
          initialized_b := False;
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 128), "Owned pending selection");
      Document_Tester.open_synthetic (context, 7, "abc" & ASCII.LF & "def", False, status);
      editor := TE.create (context);
      window.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.arrange ((0, 0, 320, 128));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_focus_in (null);
      wait_wheel_idle (session);
      saturate_blocking_work (session, gate);
      select_range (0, 2);
      TE_Tester.pending_restage_for_test (editor.all, pending, admission);
      Clair.Test.Assertions.assert_true
        (reporter, text_status = Guiyom.Text_Input.Applied and then pending,
         "Accepted semantic selection must retain one pending presentation under pressure.");
      if reparent then
        if cross_session then
          Guiyom.Session.Reference_Runtime_Fixture.initialize(session_b);
          initialized_b := True;
        end if;
        replacement := Guiyom.Widget.Window.create
          ((if cross_session then session_b'Unchecked_Access else session'Unchecked_Access), (320, 128), "New pending selection owner");
        replacement.add_child (Guiyom.Widget.Widget_Access(editor));
        editor.arrange ((0, 0, 320, 128));
        if cross_session then saturate_blocking_work(session_b, gate_b); end if;
        select_range (1, 6);
        TE_Tester.pending_restage_for_test (editor.all, pending, admission);
        Clair.Test.Assertions.assert_true
          (reporter, text_status = Guiyom.Text_Input.Applied and then pending and then
           admission = TE.Resource_Limited,
           "A current new-Window request must report occupied inline capacity, not fabricated Stale.");
      end if;
      if allocation_failure then TE_Tester.fail_next_restage_allocation_for_test (editor.all); end if;
      if terminal_close then Guiyom.Session.Tester.close_blocking_admission_for_test(session); end if;
      if retire then
        Guiyom.Widget.Window.destroy (window);
        editor := null;
      end if;
      gate.release_all; gate_b.release_all;
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
        if editor /= null then
          TE_Tester.pending_restage_for_test (editor.all, pending, admission);
        else
          pending := False;
        end if;
        exit when not pending and then
          Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, not pending and then
         Guiyom.Session.Tester.blocking_work_outstanding_for_test (session) = 0,
         "Allocation failure, owner replacement and retirement must settle pending ownership once.");
      if initialized_b then wait_wheel_idle(session_b); end if;
      if editor /= null then
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, selected_paragraph_command_count (batch) = 0,
           "Failed allocation or obsolete Window ownership must not publish stale selection geometry.");
        Guiyom.Render_Commands.clear (batch);
        editor.set_viewport_anchor (0, 0, result);
        editor.draw (batch);
        Clair.Test.Assertions.assert_true
          (reporter, result = TE.Presented and then
           (if composition then TE_Tester.projection_active_for_test(editor.all)
            else selected_paragraph_command_count (batch) = (if reparent then 2 else 1)),
           "Subsequent valid staging recovers the deliberately open allocation/migration scope.");
      end if;
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (True, False, False);
    check (False, True, False);
    check (False, False, True);
    check (False, False, False, terminal_close => True);
    check (True, False, False, composition => True);
    check (False, True, False, composition => True);
    check (False, False, True, composition => True);
    check (False, False, False, terminal_close => True, composition => True);
    check (False, True, False, composition => True, cross_session => True);
  end test_selection_pending_lifetime;

  type Credit_Failure_Work is new Guiyom.Session_Internals.Blocking_Work_Item with record
    cancellations : access Blocking_Gate := null;
  end record;
  overriding procedure run_blocking (self : in out Credit_Failure_Work);
  overriding procedure cancel_blocking_continuation (self : in out Credit_Failure_Work);
  overriding procedure run_blocking (self : in out Credit_Failure_Work) is
    pragma Unreferenced (self);
  begin
    raise Program_Error with "expected credit callback failure";
  end run_blocking;
  overriding procedure cancel_blocking_continuation (self : in out Credit_Failure_Work) is
  begin
    self.cancellations.mark_entered;
  end cancel_blocking_continuation;

  procedure test_window_blocking_credit_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    windows : array (1 .. 3) of Guiyom.Widget.Window.Handle :=
      [others => Guiyom.Widget.Window.NULL_HANDLE];
    ids : array (1 .. 3) of Guiyom.Window_Identity;
    initial_gate : aliased Blocking_Gate;
    settled_gate, failed_gate : Blocking_Gate;
    cancellation_gate : aliased Blocking_Gate;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    credit : aliased Boolean := False;
    closed, accepted, notice, duplicate : Boolean := False;
    status : Clair.Status.Code;
    admitted, reserved, frames, waiting, remaining : Natural := 0;
    old_identity : Guiyom.Window_Identity;

    procedure after_settle is
    begin settled_gate.mark_entered; settled_gate.wait_release; end after_settle;
    procedure after_failure is
    begin failed_gate.mark_entered; failed_gate.wait_release; end after_failure;
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end check;
    procedure counts (a, r, f, w : Natural; message : String) is
    begin
      Guiyom.Session.Tester.blocking_credit_counts_for_test
        (session, admitted, reserved, frames, waiting);
      check(admitted = a and then reserved = r and then frames = f and then waiting = w, message);
    end counts;
    procedure wait_gate (gate : in out Blocking_Gate; target : Natural) is
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt);
        exit when gate.entered_count = target;
        delay 0.001;
      end loop;
      check(gate.entered_count = target, "Workers reach the exact pre-completion gate.");
    end wait_gate;
    procedure allocate_item is
    begin
      check(item = null, "No earlier caller-owned item remains.");
      item := new Blocking_Test_Work'(gate => initial_gate'Unchecked_Access);
    end allocate_item;
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
      end if;
      initial_gate.release_all; settled_gate.release_all; failed_gate.release_all;
      if initialized then
        Guiyom.Session.Tester.return_window_credit_for_test(session, credit'Access);
      end if;
      if item /= null then Free_Blocking_Item(item); end if;
      for window of windows loop
        if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      end loop;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    check(Guiyom.Session.Tester.blocking_credit_generation_order_for_test(session),
      "Credit reservation, Visual hint and pop preserve nonwrapping wide-gap generations.");
    for index in windows'Range loop
      windows(index) := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 128), "credit FIFO");
      ids(index) := Guiyom.Widget.Window.Tester.identity_for_test(windows(index));
    end loop;
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test
      (session, after_settle'Unrestricted_Access);
    saturate_blocking_work(session, initial_gate);
    for identity of ids loop
      check(Guiyom.Session.Widget_Bridge.request_window_blocking_credit(session, identity),
        "Window credit obligation accepted.");
    end loop;
    counts(10, 0, 0, 3, "Ten allocations leave three FIFO waiters.");
    initial_gate.release_all; wait_gate(settled_gate, 2);
    counts(8, 2, 0, 1, "Two callbacks return real capacity before completion.");
    check(Guiyom.Session.Tester.blocking_completed_count_for_test(session) = 0,
      "Neither empty Clair marker has been published.");
    check(Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(1)) and then
      Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(2)) and then
      not Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(3)),
      "FIFO grants the first two Windows.");
    allocate_item;
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
    check(status = Clair.Status.OK and then not accepted and then item /= null,
      "Ordinary admission cannot steal reserved capacity."); Free_Blocking_Item(item);
    Guiyom.Session.Tester.claim_window_credit_for_test(session, ids(1), credit'Access, closed);
    check(credit and then not closed, "Claim owns an open frame credit.");
    counts(8, 2, 1, 1, "Claim preserves reserved count.");
    Guiyom.Session.Tester.return_window_credit_for_test(session, credit'Access);
    counts(8, 2, 0, 0, "Unused frame grants next FIFO waiter.");
    check(Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(3)),
      "Third Window received the returned capacity.");
    Guiyom.Session.Tester.claim_window_credit_for_test(session, ids(2), credit'Access, closed);
    Guiyom.Session.Widget_Bridge.cancel_window_blocking_credit(session, ids(3));
    check(Guiyom.Session.Widget_Bridge.request_window_blocking_credit(session, ids(2)),
      "Node can requeue while old frame exists.");
    counts(8, 2, 1, 0, "One independent node and frame share the explicit budget.");
    Guiyom.Session.Tester.return_window_credit_for_test(session, credit'Access);
    counts(8, 1, 0, 0, "Old frame return preserves reused node reservation.");
    check(Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(2)),
      "Frame never erases its reused node.");
    -- Actual registry slot reuse before old frame settlement.
    Guiyom.Session.Tester.claim_window_credit_for_test(session, ids(2), credit'Access, closed);
    old_identity := ids(2);
    Guiyom.Widget.Window.destroy(windows(2));
    Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
    windows(2) := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "reused credit slot");
    ids(2) := Guiyom.Widget.Window.Tester.identity_for_test(windows(2));
    check(Guiyom.Session.Tester.blocking_credit_index_for_test(ids(2)) =
      Guiyom.Session.Tester.blocking_credit_index_for_test(old_identity) and then
      ids(2) /= old_identity, "Registry reuses exact slot with a new generation.");
    check(Guiyom.Session.Widget_Bridge.request_window_blocking_credit(session, ids(2)),
      "New registry generation owns its own reservation.");
    Guiyom.Session.Tester.return_window_credit_for_test(session, credit'Access);
    counts(8, 1, 0, 0, "Old-generation frame settles independently.");
    check(Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, ids(2)),
      "Old-generation return cannot clear new-generation reservation.");
    allocate_item;
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
    check(status = Clair.Status.OK and then accepted and then item = null, "One ordinary slot remains.");
    allocate_item;
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
    check(status = Clair.Status.OK and then not accepted, "Counted credit cannot be stolen.");
    Free_Blocking_Item(item);
    Guiyom.Session.Tester.claim_window_credit_for_test(session, ids(2), credit'Access, closed);
    allocate_item;
    status := Guiyom.Session.Widget_Bridge.submit_reserved_blocking_work
      (session, item, credit'Access, accepted);
    check(status = Clair.Status.OK and then accepted and then item = null and then not credit,
      "Reserved submission atomically transfers Work and credit.");
    counts(10, 0, 0, 0, "All ten replacement allocations admitted.");
    check(Guiyom.Session.Tester.blocking_completed_count_for_test(session) = 0,
      "Replacement admission precedes both old completion publications.");
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
    settled_gate.release_all; wait_wheel_idle(session);
    counts(0, 0, 0, 0, "Every successful allocation settles before drain.");
    check(Guiyom.Session.Tester.blocking_completed_count_for_test(session) = 12,
      "Twelve completion slots cover two late callbacks and ten new items.");
    remaining := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
    check(remaining = 0, "Completion drain never decrements twice.");
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test
      (session, after_failure'Unrestricted_Access);
    item := new Credit_Failure_Work'(cancellations => cancellation_gate'Unchecked_Access);
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
    check(status = Clair.Status.OK and then accepted, "Failing callback admitted.");
    wait_gate(failed_gate, 1);
    counts(0, 0, 0, 0, "Successful cancellation returned failed allocation.");
    check(cancellation_gate.entered_count = 1 and then
      Guiyom.Session.Tester.blocking_failure_pending_for_test(session) and then
      Guiyom.Session.Tester.blocking_completed_count_for_test(session) = 0,
      "One cleanup and coalesced failure precede empty failure marker.");
    begin
      remaining := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
    exception when Program_Error => notice := True; end;
    check(notice, "Prior callback failure is reported once.");
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
    failed_gate.release_all; wait_wheel_idle(session);
    begin
      remaining := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
    exception when Program_Error => duplicate := True; end;
    check(not duplicate and then remaining = 0 and then cancellation_gate.entered_count = 1,
      "Settled failure marker repeats neither notice nor cleanup.");
    cleanup;
  exception when others => cleanup; raise;
  end test_window_blocking_credit_ownership;

  procedure test_selection_claim_replacement
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (before_claim : Boolean; composition : Boolean := False;
       newest_composition : Boolean := False; full_stage : Boolean := False;
       refill : Boolean := False; retain_failure : Boolean := False) is
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      gate : aliased Blocking_Gate;
      settled : Blocking_Gate;
      state : aliased Finalizer_State;
      status : Document.Status;
      result, admission : TE.Viewport_Status;
      text_status : Guiyom.Text_Input.Status;
      transaction : Guiyom.Text_Input.Transaction;
      pending : Boolean;
      batch : Guiyom.Render_Commands.Batch;
      held : array (1 .. 10) of Boolean := [others => False];
      index, admitted, credits, frames, waiting, occupied, quarantined : Natural;
      faulted : Boolean;
      reserved, ready, emitting, failed : Boolean;
      seed_valid, captured, saturated, unchanged : Boolean := False;
      retain_probe : TE_Tester.Composition_Retain_Probe;
      procedure pause_settled is
      begin settled.mark_entered; settled.wait_release; end pause_settled;
      procedure select_range (first, last : Guiyom.Text_Input.Offset) is
      begin
        transaction := (others => <>);
        TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
        transaction.selection := (first, last);
        if (composition and then first = 0) or else (newest_composition and then first = 1) then
          transaction.composition.active := True;
          transaction.composition.replacement_range := (0, 0);
          transaction.composition.text := UString.To_Unbounded_String("X");
          transaction.composition.selection := (1, 1);
        end if;
        TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      end select_range;
      task type Processor;
      task body Processor is
      begin
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
          TE_Tester.pending_restage_for_test(editor.all, pending, admission);
          exit when not pending;
          delay 0.001;
        end loop;
        state.finish(False);
      exception when others => state.finish(True); end Processor;
      procedure resume is
      begin
        if editor /= null then TE_Tester.set_restage_pause_for_test(editor.all, False, False); end if;
        if initialized then
          Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
        end if;
        gate.release_all; settled.release_all;
      end resume;
      procedure cleanup is
      begin
        resume;
        if saturated then
          TE_Tester.end_composition_retain_saturation_for_test(editor.all, retain_probe, unchanged);
          saturated := False;
        end if;
        Guiyom.Render_Commands.clear(batch);
        if editor /= null then
          for slot in held'Range loop
            if held(slot) then held(slot) := False; TE_Tester.release_staging_slot_for_test(editor.all, slot); end if;
          end loop;
        end if;
        if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False;
        end if;
        Document.close(context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources(True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
      window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "claimed selection");
      Document_Tester.open_synthetic(context, 7, "abc" & ASCII.LF & "def", False, status);
      editor := TE.create(context); window.add_child(Guiyom.Widget.Widget_Access(editor));
      editor.arrange((0, 0, 320, 128)); editor.set_viewport_anchor(0, 0, result);
      editor.on_focus_in(null); wait_wheel_idle(session);
      Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test
        (session, pause_settled'Unrestricted_Access);
      saturate_blocking_work(session, gate);
      select_range(0, 2);
      if (composition and then not newest_composition) or else full_stage then
        for count in 1 .. 9 loop
          pragma Unreferenced(count);
          index := TE_Tester.reserve_staging_slot_for_test(editor.all);
          if index = 0 then raise Program_Error with "claim fixture lost staging capacity"; end if;
          held(index) := True;
        end loop;
      end if;
      gate.release_all;
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt); exit when settled.entered_count = 2; delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true(reporter, settled.entered_count = 2,
        "Two settled workers expose real capacity before the claim race.");
      saturate_blocking_work(session, gate, occupy => False);
      TE_Tester.set_restage_pause_for_test(editor.all, before_claim, not before_claim);
      declare
        processor_task : Processor;
        pragma Unreferenced(processor_task);
      begin
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          exit when TE_Tester.restage_is_paused_for_test(editor.all, before_claim) or else state.is_done;
          delay 0.001;
        end loop;
        Clair.Test.Assertions.assert_true(reporter,
          TE_Tester.restage_is_paused_for_test(editor.all, before_claim),
          "Claim/clear boundary reaches its deterministic unlocked pause.");
        select_range(1, 6);
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        Clair.Test.Assertions.assert_true(reporter,
          text_status = Guiyom.Text_Input.Applied and then pending and then admission = TE.Pending,
          "Newest rejected seed survives both Claimed coalescing and Empty-node requeue.");
        if newest_composition then
          Clair.Test.Assertions.assert_true(reporter,
            TE_Tester.composition_references_for_test(editor.all) =
              (if full_stage and then (composition or else not before_claim) then 1 else 2),
            "The latest composition has a captured retain only when an existing stage owns it.");
          if full_stage then
            TE_Tester.pending_seed_for_test(editor.all, seed_valid, captured);
            Clair.Test.Assertions.assert_true(reporter,
              seed_valid and then
              captured = (not composition and then before_claim),
              "Full-slot replacement distinguishes scalar demand from an adopted empty stage.");
          end if;
        end if;
        if composition and then before_claim and then
           (not newest_composition or else refill)
        then
          -- The displaced composition returned its slot while Claimed. Fill
          -- that real capacity before the callback's final same-LCBS check.
          index := TE_Tester.reserve_staging_slot_for_test(editor.all);
          if index = 0 then raise Program_Error with "claimed replacement did not return old stage"; end if;
          held(index) := True;
        end if;
        if retain_failure then
          TE_Tester.begin_composition_retain_saturation_for_test(editor.all, retain_probe);
          saturated := True;
        end if;
        resume;
        if composition and then before_claim and then
           (not newest_composition or else refill)
        then
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced(attempt);
            TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
            Guiyom.Session.Tester.blocking_credit_counts_for_test(session, admitted, credits, frames, waiting);
            exit when not reserved and then not ready and then frames = 0 and then credits = 0 and then waiting = 0 and then admitted = 0;
            delay 0.001;
          end loop;
          TE_Tester.pending_restage_for_test(editor.all, pending, admission);
          Clair.Test.Assertions.assert_true(reporter,
            pending and then not reserved and then not ready and then not emitting and then not failed and then frames = 0 and then credits = 0 and then waiting = 0 and then admitted = 0,
            "A full-slot claimed replacement requeues its latest seed and returns the actual frame credit.");
          held(index) := False;
          TE_Tester.release_staging_slot_for_test(editor.all, index);
        end if;
      exception when others => resume; raise; end;
      if saturated then
        TE_Tester.end_composition_retain_saturation_for_test(editor.all, retain_probe, unchanged);
        saturated := False;
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        Clair.Test.Assertions.assert_true(reporter, unchanged and then not pending and then
          admission = TE.Limit_Exceeded,
          "Claimed retain saturation is terminal and never releases an unacquired composition hold.");
      end if;
      Clair.Test.Assertions.assert_false(reporter, state.has_failed,
        "Claim processing preserves exact ownership across newer publication.");
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        exit when not pending and then Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
        delay 0.001;
      end loop;
      editor.draw(batch);
      Clair.Test.Assertions.assert_true(reporter,
        (if retain_failure then not TE_Tester.projection_active_for_test(editor.all) and then
           TE_Tester.composition_references_for_test(editor.all) = 1
         elsif newest_composition then TE_Tester.projection_active_for_test(editor.all) and then
           paragraph_command_count(batch) = 2 and then caret_command_count(batch) > 0 and then
           TE_Tester.composition_references_for_test(editor.all) = 1
         else selected_paragraph_command_count(batch) = 2),
        "Only the newest selection or composition is published after either claim boundary race.");
      for slot in held'Range loop
        if held(slot) then held(slot) := False; TE_Tester.release_staging_slot_for_test(editor.all, slot); end if;
      end loop;
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      Guiyom.Session.Tester.blocking_credit_counts_for_test(session, admitted, credits, frames, waiting);
      Clair.Test.Assertions.assert_true(reporter,
        occupied = 0 and then quarantined = 0 and then not faulted and then
        admitted = 0 and then credits = 0 and then frames = 0 and then waiting = 0,
        "Latest-seed claim recovery settles every stage and actual Session credit.");
      cleanup;
    exception when others => cleanup; raise; end check;
  begin
    check(True); check(False); check(True, True); check(False, True);
    check(True, False, True); check(False, False, True);
    check(True, True, True); check(False, True, True);
    check(True, False, True, full_stage => True);
    check(False, False, True, full_stage => True);
    check(True, True, True, full_stage => True);
    check(False, True, True, full_stage => True);
    check(True, True, True, full_stage => True, refill => True);
    check(True, True, True, full_stage => True, retain_failure => True);
  end test_selection_claim_replacement;

  procedure test_selection_retryable_finalize
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    state : aliased Finalizer_State;
    identity : Guiyom.Window_Identity;
    object : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    initialized, rejected, acquired : Boolean := False;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "retryable admission");
    identity := Guiyom.Widget.Window.Tester.identity_for_test(window);
    Guiyom.Session.Tester.set_finalize_retryable_pause_for_test(session, True);
    declare
      finalizer : Session_Finalizer(session'Access, state'Access);
      pragma Unreferenced(finalizer);
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt);
        exit when Guiyom.Session.Tester.finalize_retryable_is_paused_for_test(session);
        delay 0.001;
      end loop;
      acquired := Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
        (session, identity, object, lease);
      Guiyom.Session.Widget_Bridge.release_window_call(lease);
      begin
        Guiyom.Session.finalize(session);
      exception when Program_Error => rejected := True; end;
      Clair.Test.Assertions.assert_true(reporter, acquired and then rejected,
        "Retryable preflight reopens live admission before rollback while excluding newer finalize.");
      Guiyom.Session.Tester.set_finalize_retryable_pause_for_test(session, False);
    exception
      when others => Guiyom.Session.Tester.set_finalize_retryable_pause_for_test(session, False); raise;
    end;
    Clair.Test.Assertions.assert_true(reporter, state.has_failed,
      "Live Window remains the retryable finalization blocker.");
    Guiyom.Widget.Window.destroy(window);
    Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False;
  exception
    when others =>
      Guiyom.Session.Tester.set_finalize_retryable_pause_for_test(session, False);
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); end if;
      raise;
  end test_selection_retryable_finalize;

  procedure test_restage_cleanup_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    status : Document.Status;
    quarantined, independent_cleanup : Boolean;
  begin
    Document_Tester.open_synthetic(context, 3, "abc", False, status);
    editor := TE.create(context, Reference_Provider.get_factory);
    TE_Tester.probe_restage_cleanup_failure_for_test(editor.all, quarantined, independent_cleanup);
    Clair.Test.Assertions.assert_true(reporter, quarantined and then independent_cleanup,
      "Seed release failure detaches by reference, settles independent Widget hold and quarantines once.");
    destroy_editor(editor); Document.close(context);
  exception when others => destroy_editor(editor); Document.close(context); raise;
  end test_restage_cleanup_failure;

  procedure test_same_window_restage_survives_prior_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    identity : Guiyom.Window_Identity;
    contexts : array (1 .. 2) of Document.Context;
    editors : array (1 .. 2) of TE.Text_Editor_Access := [others => null];
    document_status : Document.Status;
    result, admission : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    pending, accepted, observed_rearm : Boolean := False;
    batch : Guiyom.Render_Commands.Batch;
    selected, failures : Natural := 0;
    gate : aliased Blocking_Gate;
    settled : Blocking_Gate;
    cancellation : aliased Blocking_Gate;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    status : Clair.Status.Code;
    outstanding, reserved, frames, waiting : Natural;
    procedure after_settle is
    begin settled.mark_entered; settled.wait_release; end after_settle;
    procedure check (condition : Boolean; message : String) is
    begin
      Clair.Test.Assertions.assert_true(reporter, condition, message);
      if not condition then raise Program_Error with message; end if;
    end check;
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
      end if;
      gate.release_all; settled.release_all;
      if item /= null then Free_Blocking_Item(item); end if;
      Guiyom.Render_Commands.clear(batch);
      if not window.is_null then Guiyom.Widget.Window.destroy(window); end if;
      editors := [others => null];
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
      for context of contexts loop Document.close(context); end loop;
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics; Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "sibling recovery");
    identity := Guiyom.Widget.Window.Tester.identity_for_test(window);
    for index in editors'Range loop
      Document_Tester.open_synthetic(contexts(index), 7, "abc" & ASCII.LF & "def", False, document_status);
      editors(index) := TE.create(contexts(index));
      window.add_child(Guiyom.Widget.Widget_Access(editors(index)));
      editors(index).arrange((0, 0, 320, 128));
      editors(index).set_viewport_anchor(0, 0, result);
      editors(index).on_focus_in(null);
      wait_wheel_idle(session);
    end loop;
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, after_settle'Unrestricted_Access);
    saturate_blocking_work(session, gate);
    for editor of editors loop
      transaction := (others => <>);
      TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (1, 6);
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      check(text_status = Guiyom.Text_Input.Applied and then pending,
        "Each Editor owns its pending selection under the shared Window.");
    end loop;
    Guiyom.Session.Tester.blocking_credit_counts_for_test(session, outstanding, reserved, frames, waiting);
    check(outstanding = 10 and then waiting = 1, "Two Editors use one FIFO Window waiter.");
    gate.release_all;
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt); exit when settled.entered_count = 2; delay 0.001;
    end loop;
    check(settled.entered_count = 2, "Both callbacks reach the pre-publication gate.");
    item := new Credit_Failure_Work'(cancellations => cancellation'Unchecked_Access);
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
    check(status = Clair.Status.OK and then accepted, "Failing work uses one genuine free slot.");
    Guiyom.Session.Tester.set_blocking_work_after_settle_hook_for_test(session, null);
    settled.release_all; wait_wheel_idle(session);
    check(Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
      "A callback failure remains pending before the first Window resume.");
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      begin
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      exception
        when Program_Error =>
          failures := failures + 1;
          TE_Tester.pending_restage_for_test(editors(2).all, pending, admission);
          observed_rearm := pending and then
            Guiyom.Session.Tester.window_credit_is_reserved_for_test(session, identity);
          check(failures = 1 and then observed_rearm,
            "Failed first resume retains second Editor and rearms its Window before propagation.");
      end;
      editors(2).draw(batch); selected := selected_paragraph_command_count(batch);
      Guiyom.Render_Commands.clear(batch);
      exit when selected = 2;
      delay 0.001;
    end loop;
    check(failures = 1 and then observed_rearm and then selected = 2,
      "Second pending Editor recovers after one failure without new user input.");
    check(cancellation.entered_count = 1, "Failed callback cleanup is never repeated.");
    wait_wheel_idle(session);
    cleanup;
  exception when others => cleanup; raise;
  end test_same_window_restage_survives_prior_failure;

  procedure test_active_composition_admission_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (full_replacement : Boolean) is
    context : Document.Context;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    editor : TE.Text_Editor_Access := null;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result, admission : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    pending : Boolean := False;
    batch : Guiyom.Render_Commands.Batch;
    held : array (1 .. 10) of Boolean := [others => False];
    index, occupied, quarantined : Natural;
    reserved, ready, emitting, failed, faulted : Boolean;
    procedure apply (composition : Boolean) is
    begin
      transaction := (others => <>);
      TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (1, 6);
      if composition then
        transaction.composition.active := True;
        transaction.composition.replacement_range := (0, 0);
        transaction.composition.text := UString.To_Unbounded_String("X");
        transaction.composition.selection := (1, 1);
      end if;
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      Clair.Test.Assertions.assert_true(reporter,
        TE_Tester.composition_references_for_test(editor.all) = (if composition then 2 else 0),
        "Parked composition has exactly one semantic and one captured retain.");
    end apply;
    procedure cleanup is
    begin
      gate.release_all; Guiyom.Render_Commands.clear(batch);
      if editor /= null then
        for slot in held'Range loop
          if held(slot) then held(slot) := False; TE_Tester.release_staging_slot_for_test(editor.all, slot); end if;
        end loop;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
      Document.close(context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics; Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "composition admission recovery");
    Document_Tester.open_synthetic(context, 7, "abc" & ASCII.LF & "def", False, status);
    editor := TE.create(context); window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.arrange((0, 0, 320, 128)); editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null); wait_wheel_idle(session);
    saturate_blocking_work(session, gate);
    apply(True);
    TE_Tester.pending_restage_for_test(editor.all, pending, admission);
    Clair.Test.Assertions.assert_true(reporter,
      text_status = Guiyom.Text_Input.Applied and then pending and then admission = TE.Pending,
      "Captured active composition parks under genuine Session admission pressure.");
    apply(True);
    apply(False);
    apply(True);
    TE_Tester.pending_restage_for_test(editor.all, pending, admission);
    TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
    Clair.Test.Assertions.assert_true(reporter,
      pending and then admission = TE.Pending and then occupied = 1 and then quarantined = 0 and then not faulted,
      "Composition and committed replacements coalesce into one exact existing stage.");
    if full_replacement then
      for count in 1 .. 9 loop
        pragma Unreferenced(count);
        index := TE_Tester.reserve_staging_slot_for_test(editor.all);
        if index = 0 then raise Program_Error with "composition fixture lost capacity"; end if;
        held(index) := True;
      end loop;
      -- The old ready opportunity is already issued. Each new full-slot
      -- composition starts unresolved, then receives the displaced exact stage.
      apply(True);
      apply(True);
      apply(False);
      apply(True);
      apply(False);
      TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
      Clair.Test.Assertions.assert_true(reporter,
        reserved and then ready and then not emitting and then not failed and then
        TE_Tester.reserve_staging_slot_for_test(editor.all) = 0,
        "Full-capacity composition retirement transfers its exact reservation without a stealable gap.");
    end if;
    gate.release_all;
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      exit when not pending and then Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
      delay 0.001;
    end loop;
    editor.draw(batch);
    Clair.Test.Assertions.assert_true(reporter,
      not pending and then
      (if full_replacement then selected_paragraph_command_count(batch) = 2
       else TE_Tester.projection_active_for_test(editor.all) and then
         paragraph_command_count(batch) = 2 and then caret_command_count(batch) > 0) and then
      TE_Tester.composition_references_for_test(editor.all) = (if full_replacement then 0 else 1),
      "Returned Session credit automatically publishes only the latest committed or composition presentation.");
    cleanup;
  exception when others => cleanup; raise;
    end check;
  begin
    check(False);
    check(True);
  end test_active_composition_admission_recovery;

  procedure test_full_stage_composition_terminal
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Case_Kind is
      (Return_Retain, Offer_Retain, Reuse_Retain, Input_Change, Focus_Change,
       Theme_Change, Theme_Revision_Change, Factory_Change, Height_Change,
       Request_Change, Activation_Change, Selection_Change, Boundary_Change,
       Document_Binding_Change, Text_Scale_Change, Width_Change, Horizontal_Change, Source_Change,
       Initial_Reserve_Success, Initial_Reserve_Retain,
       Theme_At_Stage, Factory_At_Stage, Theme_Revision_At_Stage);
    procedure check (kind : Case_Kind) is
      initial_reserve : constant Boolean :=
        kind = Initial_Reserve_Success or else kind = Initial_Reserve_Retain;
      during_staging : constant Boolean :=
        kind = Theme_At_Stage or else kind = Factory_At_Stage or else
        kind = Theme_Revision_At_Stage;
      context : Document.Context;
      session : aliased Guiyom.Session.Context;
      initialized, saturated : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      editor : TE.Text_Editor_Access := null;
      gate : aliased Blocking_Gate;
      state : Finalizer_State;
      retain_probe : TE_Tester.Composition_Retain_Probe;
      held : array (1 .. 10) of Boolean := [others => False];
      document_status : Document.Status;
      result, admission : TE.Viewport_Status;
      text_status : Guiyom.Text_Input.Status;
      pending, valid, captured, reserved, ready, emitting, failed, faulted : Boolean;
      unchanged : Boolean := False;
      occupied, quarantined, outstanding, credits, frames, waiting, index : Natural;
      revision : Guiyom.Text_Input.Revision;
      activation : Guiyom.Text_Input.Activation_Epoch;
      before, after : Viewport_Snapshot;
      batch : Guiyom.Render_Commands.Batch;

      procedure require (condition : Boolean; message : String) is
      begin
        Clair.Test.Assertions.assert_true
          (reporter, condition, Case_Kind'Image(kind) & ": " & message);
        if not condition then raise Program_Error with message; end if;
      end require;

      procedure apply (composition : Boolean := True) is
        transaction : Guiyom.Text_Input.Transaction;
      begin
        TE_Tester.input_authority_for_test
          (editor.all, transaction.expected_revision, transaction.activation_epoch);
        transaction.selection := (1, 6);
        if composition then
          transaction.composition.active := True;
          transaction.composition.replacement_range := (0, 0);
          transaction.composition.text := UString.To_Unbounded_String("latest");
          transaction.composition.selection := (6, 6);
        end if;
        TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      end apply;

      procedure fill_slots (count : Positive) is
      begin
        for n in 1 .. count loop
          pragma Unreferenced(n);
          index := TE_Tester.reserve_staging_slot_for_test(editor.all);
          require(index /= 0, "the fixture owns each real remaining slot");
          held(index) := True;
        end loop;
      end fill_slots;

      procedure release_slot (slot : Positive) is
      begin
        held(slot) := False;
        TE_Tester.release_staging_slot_for_test(editor.all, slot);
      end release_slot;

      procedure restore_count is
      begin
        if saturated then
          TE_Tester.end_composition_retain_saturation_for_test
            (editor.all, retain_probe, unchanged);
          saturated := False;
        end if;
      end restore_count;

      procedure pump is
      begin
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
          TE_Tester.pending_restage_for_test(editor.all, pending, admission);
          exit when not pending and then
            Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
          delay 0.001;
        end loop;
      end pump;

      procedure cleanup is
      begin
        if editor /= null then
          TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
          TE_Tester.resume_viewport_staging_for_test(editor.all);
          restore_count;
        end if;
        gate.release_all;
        Guiyom.Render_Commands.clear(batch);
        if editor /= null then
          for slot in held'Range loop
            if held(slot) then release_slot(slot); end if;
          end loop;
        end if;
        if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize(session);
          initialized := False;
        end if;
        Document.close(context);
      end cleanup;

      task type Offering is
        entry start;
      end Offering;
      task body Offering is
      begin
        select accept start; or terminate; end select;
        apply;
        state.finish(False);
      exception when others => state.finish(True);
      end Offering;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources(True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 128), "terminal composition demand");
      Document_Tester.open_synthetic
        (context, 7, "abc" & ASCII.LF & "def", False, document_status);
      editor := TE.create(context);
      window.add_child(Guiyom.Widget.Widget_Access(editor));
      editor.arrange((0, 0, 320, 128));
      editor.set_viewport_anchor(0, 0, result);
      editor.on_focus_in(null); wait_wheel_idle(session);
      capture(editor.all, before);

      if kind = Reuse_Retain then
        saturate_blocking_work(session, gate);
        apply(False);
        fill_slots(9);
      else
        fill_slots(10);
      end if;

      if kind = Offer_Retain or else kind = Reuse_Retain or else initial_reserve then
        TE_Tester.set_selection_stage_pause_for_test
          (editor.all, False, False, not initial_reserve, reserve => initial_reserve);
        declare
          offering_task : Offering;
        begin
          offering_task.start;
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced(attempt);
            exit when TE_Tester.selection_stage_paused_for_test(editor.all, reserve => initial_reserve) or else state.is_done;
            delay 0.001;
          end loop;
          require(not state.is_done and then
            TE_Tester.selection_stage_paused_for_test(editor.all, reserve => initial_reserve),
            "unresolved capture reaches the exact pre-reserve or before-offer gate");
          if kind = Offer_Retain or else initial_reserve then release_slot(1); end if;
          if kind /= Initial_Reserve_Success then
            TE_Tester.begin_composition_retain_saturation_for_test(editor.all, retain_probe);
            saturated := True;
          end if;
          TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
        exception when others =>
          TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
          raise;
        end;
        require(state.is_done and then not state.has_failed and then
          text_status = Guiyom.Text_Input.Applied,
          "actual returned capacity preserves semantic acceptance through initial reserve and offer");
        restore_count;
        if kind /= Initial_Reserve_Success then
          require(unchanged, "initial reserve/offer/reuse never releases an unacquired composition hold");
        end if;
      else
        if during_staging then TE_Tester.pause_next_viewport_staging_for_test(editor.all); end if;
        apply;
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        TE_Tester.pending_seed_for_test(editor.all, valid, captured);
        require(text_status = Guiyom.Text_Input.Applied and then pending and then
          valid and then not captured and then
          TE_Tester.composition_references_for_test(editor.all) = 1,
          "full-slot capture begins as scalar-only unresolved composition demand");
        wait_wheel_idle(session);
        case kind is
          when Return_Retain =>
            TE_Tester.begin_composition_retain_saturation_for_test(editor.all, retain_probe);
            saturated := True;
          when Input_Change =>
            TE_Tester.input_authority_for_test(editor.all, revision, activation);
            TE_Tester.set_input_revision_for_test(editor.all, revision + 1);
          when Focus_Change =>
            TE_Tester.begin_focus_deactivation_for_test(editor.all);
          when Theme_Change =>
            TE_Tester.invalidate_theme_for_test(editor.all);
          when Theme_Revision_Change =>
            Guiyom.Widget.Window.Tester.set_theme_revision_for_test
              (window, Guiyom.Theme.Revision'Last);
          when Factory_Change =>
            editor.bind_text_layout_factory(null);
          when Height_Change =>
            editor.arrange((0, 0, 320, 64));
          when Request_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Request_Origin);
          when Activation_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Activation_Origin);
          when Selection_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Selection_Origin);
          when Boundary_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Boundary_Origin);
          when Document_Binding_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Document_Origin);
          when Text_Scale_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Text_Scale_Origin);
          when Width_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Width_Origin);
          when Horizontal_Change =>
            TE_Tester.perturb_pending_origin_for_test(editor.all, TE_Tester.Horizontal_Origin);
          when Source_Change =>
            Document.replace_range(context, Document.INITIAL_REVISION, 0, 0, "z", document_status);
            require(document_status = Document.Success, "external source revision changed off LCBS");
          when Offer_Retain | Reuse_Retain | Initial_Reserve_Success | Initial_Reserve_Retain |
               Theme_At_Stage | Factory_At_Stage | Theme_Revision_At_Stage => null;
        end case;
        release_slot(1);
        restore_count;
        if kind = Return_Retain then
          require(unchanged, "slot-return failure never releases an unacquired composition hold");
        end if;
      end if;

      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      TE_Tester.pending_seed_for_test(editor.all, valid, captured);
      TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
      if kind = Initial_Reserve_Success then
        null; -- The admitted worker may already have consumed its captured seed.
      elsif kind = Offer_Retain or else kind = Initial_Reserve_Retain then
        require(not pending and then not valid and then not captured and then
          admission = TE.Limit_Exceeded,
          "offer retain failure settles immediately without inventing a readiness source");
      elsif kind = Source_Change or else during_staging then
        require(pending and then valid and then captured and then reserved and then ready,
          "external source revision remains an off-LCBS worker validation");
      else
        require(pending and then not valid and then not captured and then reserved and then
          ready and then not emitting and then not failed,
          "stale or saturated adoption has one empty reserved cancellation opportunity");
        if kind = Return_Retain or else kind = Reuse_Retain then
          require(admission = TE.Limit_Exceeded,
            "retain saturation is terminal and distinct from slot pressure");
        end if;
      end if;
      if kind /= Source_Change and then not during_staging and then kind /= Initial_Reserve_Success then
        require(TE_Tester.composition_references_for_test(editor.all) = 1,
          "invalid demand owns no borrowed composition pointer or captured retain");
      end if;
      gate.release_all;
      if during_staging then
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
          exit when TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all, 0.001);
        end loop;
        require(TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all, 0.001),
          "late-adopted composition reaches the existing off-LCBS staging gate");
        case kind is
          when Theme_At_Stage => TE_Tester.invalidate_theme_for_test(editor.all);
          when Factory_At_Stage => editor.bind_text_layout_factory(null);
          when Theme_Revision_At_Stage =>
            Guiyom.Widget.Window.Tester.set_theme_revision_for_test(window, Guiyom.Theme.Revision'Last);
          when others => null;
        end case;
        TE_Tester.resume_viewport_staging_for_test(editor.all);
      end if;
      pump;
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      capture(editor.all, after);
      editor.draw(batch);
      require(not pending and then
        (if kind = Initial_Reserve_Success then
           TE_Tester.projection_active_for_test(editor.all) and then
           paragraph_command_count(batch) = 2 and then caret_command_count(batch) > 0 and then
           after.published_generation /= before.published_generation
         else not TE_Tester.projection_active_for_test(editor.all) and then
           selected_paragraph_command_count(batch) = 0 and then
           after.published_generation = before.published_generation) and then
        TE_Tester.composition_references_for_test(editor.all) = 1,
        "only current initial-reserve demand may publish; terminal or late-stale demand stays cancelled");
      Guiyom.Render_Commands.clear(batch);

      for slot in held'Range loop
        if held(slot) then release_slot(slot); end if;
      end loop;
      for opportunity in 1 .. 8 loop
        pragma Unreferenced(opportunity);
        Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      end loop;
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      Guiyom.Session.Tester.blocking_credit_counts_for_test
        (session, outstanding, credits, frames, waiting);
      require(not pending and then occupied = 0 and then quarantined = 0 and then
        not faulted and then outstanding = 0 and then credits = 0 and then
        frames = 0 and then waiting = 0,
        "later real returns do not retry a terminal demand or retain executor ownership");
      cleanup;
      declare
        diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
      begin
        require(diagnostics.provider_references = 0 and then diagnostics.live_layouts = 0 and then
          diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
          "normal teardown balances every known provider and paragraph lifetime");
      end;
    exception when others => cleanup; raise;
    end check;
  begin
    for kind in Case_Kind loop check(kind); end loop;
  end test_full_stage_composition_terminal;

  procedure test_composition_seed_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    use type System.Address;
    context : Document.Context;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    editor : TE.Text_Editor_Access := null;
    status : Document.Status;
    result, admission : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    held : array (1 .. 10) of Natural := [others => 0];
    gate : aliased Blocking_Gate;
    occupied, quarantined : Natural;
    faulted, raised : Boolean := False;
    pending, valid, captured, reserved, ready, emitting, failed : Boolean;
    procedure apply is
    begin
      transaction := (others => <>);
      TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (0, 2);
      transaction.composition.active := True;
      transaction.composition.replacement_range := (0, 0);
      transaction.composition.text := UString.To_Unbounded_String("X");
      transaction.composition.selection := (1, 1);
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
    end apply;
    procedure check_settled (expected_slots : Natural; message : String) is
    begin
      wait_wheel_idle(session);
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      Clair.Test.Assertions.assert_true
        (reporter, occupied = expected_slots and then quarantined = 0 and then not faulted and then
         TE_Tester.composition_references_for_test(editor.all) = 1, message);
    end check_settled;
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then
        TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
      end if;
      for slot of held loop
        if slot /= 0 then TE_Tester.release_staging_slot_for_test(editor.all, slot); slot := 0; end if;
      end loop;
      if not window.is_null then Guiyom.Widget.Window.destroy(window); editor := null; end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize(session); initialized := False; end if;
      Document.close(context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics; Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session); initialized := True;
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "composition seed admission");
    Document_Tester.open_synthetic(context, 7, "abc" & ASCII.LF & "def", False, status);
    editor := TE.create(context); window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.arrange((0, 0, 320, 128)); editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null); wait_wheel_idle(session);

    TE_Tester.set_composition_seed_fault_for_test(editor.all, allocation => True);
    apply;
    Clair.Test.Assertions.assert_true(reporter, text_status = Guiyom.Text_Input.Applied,
      "Pre-Work allocation pressure preserves semantic composition acceptance.");
    check_settled(0, "Failed initial Work allocation releases the captured hold and existing slot.");

    for slot of held loop slot := TE_Tester.reserve_staging_slot_for_test(editor.all); end loop;
    apply;
    Clair.Test.Assertions.assert_true(reporter, text_status = Guiyom.Text_Input.Applied,
      "Ten occupied stages cannot reject an already accepted composition transaction.");
    check_settled(10, "Saturated capture acquires no extra composition retain or slot.");
    TE_Tester.pending_restage_for_test(editor.all, pending, admission);
    TE_Tester.pending_seed_for_test(editor.all, valid, captured);
    TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
    Clair.Test.Assertions.assert_true(reporter,
      pending and then valid and then not captured and then not reserved and then
      not ready and then not emitting and then not failed and then admission = TE.Pending,
      "Full composition capture owns one scalar waiting demand in the original Window.");
    TE_Tester.release_staging_slot_for_test(editor.all, held(1)); held(1) := 0;
    TE_Tester.pending_seed_for_test(editor.all, valid, captured);
    TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
    Clair.Test.Assertions.assert_true(reporter,
      valid and then captured and then reserved and then ready and then
      not emitting and then not failed and then
      TE_Tester.composition_references_for_test(editor.all) = 2,
      "An actual slot return materializes composition into its single non-stealable owner.");
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      exit when not pending and then Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true(reporter,
      not pending and then TE_Tester.projection_active_for_test(editor.all),
      "Full-slot composition recovers without another input, timer or polling worker.");
    check_settled(9, "Recovered composition releases exactly its one stage retain.");
    for slot of held loop
      if slot /= 0 then TE_Tester.release_staging_slot_for_test(editor.all, slot); slot := 0; end if;
    end loop;

    TE_Tester.set_composition_seed_fault_for_test(editor.all, tail => True);
    begin apply; exception when Program_Error => raised := True; end;
    Clair.Test.Assertions.assert_true(reporter, raised, "A post-commit tail failure stays observable.");
    check_settled(0, "Earlier transaction-tail failure still settles the independent captured composition.");
    Clair.Test.Assertions.assert_true(reporter,
      TE_Tester.probe_focus_retain_saturation_for_test(editor.all),
      "Focus capture at the retain limit never consumes an unacquired composition hold.");
    check_settled(0, "Invalid focus seed settles its empty pre-reserved staging slot.");
    Clair.Test.Assertions.assert_true(reporter,
      TE_Tester.probe_seed_boundary_fence_for_test(editor.all),
      "A carrier-visible unsettled boundary prevents repeated cleanup from reacquiring authority.");
    check_settled(0, "Known marker-only fixture restoration returns exactly its original reservation.");

    saturate_blocking_work(session, gate);
    TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False, submit => True);
    declare
      state : Finalizer_State;
      captured : System.Address;
      task old_transaction;
      task body old_transaction is
        tx : Guiyom.Text_Input.Transaction;
        tx_status : Guiyom.Text_Input.Status;
      begin
        TE_Tester.input_authority_for_test(editor.all, tx.expected_revision, tx.activation_epoch);
        tx.selection := (0, 2);
        tx.composition.active := True;
        tx.composition.replacement_range := (0, 0);
        tx.composition.text := UString.To_Unbounded_String("old");
        tx.composition.selection := (3, 3);
        TE_Tester.apply_text_transaction_for_test(editor.all, tx, tx_status);
        state.finish(tx_status /= Guiyom.Text_Input.Applied);
      exception when others => state.finish(True);
      end old_transaction;
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt);
        exit when TE_Tester.selection_stage_paused_for_test(editor.all, submit => True);
        delay 0.001;
      end loop;
      if not TE_Tester.selection_stage_paused_for_test(editor.all, submit => True) then
        raise Program_Error with "composition replacement did not reach its capture gate";
      end if;
      captured := TE_Tester.composition_identity_for_test(editor.all);
      TE_Tester.set_composition_seed_fault_for_test(editor.all, allocation => True);
      apply;
      Clair.Test.Assertions.assert_true(reporter,
        text_status = Guiyom.Text_Input.Applied and then
        TE_Tester.composition_identity_for_test(editor.all) /= captured,
        "A newer accepted composition replaces semantic authority while the old seed remains captured.");
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      Clair.Test.Assertions.assert_true(reporter, occupied = 1 and then quarantined = 0 and then not faulted,
        "Replacement settles only the new rejected seed, preserving the exact older in-flight owner.");
      TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced(attempt); exit when state.is_done; delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true(reporter, state.is_done and then not state.has_failed,
        "The superseded captured composition settles normally after rejected admission.");
    exception
      when others =>
        TE_Tester.set_selection_stage_pause_for_test(editor.all, False, False, False);
        gate.release_all;
        raise;
    end;
    gate.release_all;
    check_settled(0, "Old captured ownership releases once without touching the newer composition.");
    apply;
    wait_wheel_idle(session);
    Clair.Test.Assertions.assert_true(reporter, text_status = Guiyom.Text_Input.Applied and then
      TE_Tester.projection_active_for_test(editor.all),
      "Admitted active composition reuses its captured staging owner and publishes normally.");
    check_settled(0, "Successful projection settles the single captured stage and retain.");
    cleanup;
  exception when others => cleanup; raise;
  end test_composition_seed_admission;

  procedure run_composition_seed_probe (mode : String) is
    context : Document.Context;
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    identity : Guiyom.Window_Identity;
    editor : TE.Text_Editor_Access;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result, admission : TE.Viewport_Status;
    pending, reserved, ready, emitting, failed : Boolean;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    occupied, quarantined, attempts, references, outstanding, credits, frames, waiting : Natural;
    faulted, exact, uncertain, raised, blocked : Boolean := False;
    primary, secondary : UString.Unbounded_String;
    first_message : UString.Unbounded_String;
    expected : System.Address;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean := False;
    work_status : Clair.Status.Code;
    release_fault : constant Natural := (if mode = "layout" then 0 elsif mode in "consumed" | "admitted" | "replacement-consumed" then 2 else 1);
    procedure require (condition : Boolean; message : String) is
    begin
      if not condition then
        Ada.Text_IO.Put_Line("Composition seed probe failed (" & mode & "): " & message);
        GNAT.OS_Lib.OS_Exit(1);
      end if;
    end require;
  begin
    Reference_Provider.reset_diagnostics; Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    window := Guiyom.Widget.Window.create(session'Unchecked_Access, (320, 128), "composition seed quarantine");
    identity := Guiyom.Widget.Window.Tester.identity_for_test(window);
    Document_Tester.open_synthetic(context, 7, "abc" & ASCII.LF & "def", False, status);
    editor := TE.create(context); window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.bind_text_layout_factory(Reference_Provider.get_factory);
    editor.arrange((0, 0, 320, 128)); editor.set_viewport_anchor(0, 0, result);
    editor.on_focus_in(null); wait_wheel_idle(session);
    references := Guiyom.Widget.Tester.active_reference_count_for_test(editor.all);
    if mode not in "admitted" | "layout" then
      saturate_blocking_work(session, gate);
    else
      TE_Tester.pause_next_viewport_staging_for_test(editor.all);
    end if;
    if mode = "layout" then
      Reference_Provider.fail_destroy_on(Reference_Provider.diagnostics.destroy_attempts + 1);
    end if;
    TE_Tester.set_composition_seed_fault_for_test
      (editor.all, release_fault, allocation => mode = "allocation", tail => mode = "tail");
    TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection := (0, 2);
    transaction.composition.active := True;
    transaction.composition.replacement_range := (0, 0);
    transaction.composition.text := UString.To_Unbounded_String("X");
    transaction.composition.selection := (1, 1);
    if mode = "rejection" then
      -- Fill and clean the first slot's diagnostic before its exact reuse.
      -- All Session workers remain gated, so no other stage can consume it.
      TE_Tester.set_composition_seed_fault_for_test(editor.all, allocation => True);
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      require(text_status = Guiyom.Text_Input.Applied, "clean allocation-pressure precursor");
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      require(occupied = 0 and then quarantined = 0 and then not faulted,
        "the precursor returns its existing stage before reuse");
      TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
      TE_Tester.set_composition_seed_fault_for_test(editor.all, release_fault);
    end if;
    begin
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
    exception
      when failure : others =>
        raised := True;
        first_message := UString.To_Unbounded_String(Ada.Exceptions.Exception_Message(failure));
    end;
    if mode in "replacement" | "replacement-consumed" then
      require(not raised and then TE_Tester.composition_references_for_test(editor.all) = 2,
        "the old composition is durably parked before replacement");
      expected := TE_Tester.composition_identity_for_test(editor.all);
      transaction := (others => <>);
      TE_Tester.input_authority_for_test(editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (1, 6);
      begin
        TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      exception
        when failure : others =>
          raised := True;
          first_message := UString.To_Unbounded_String(Ada.Exceptions.Exception_Message(failure));
      end;
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
      require(raised and then pending and then reserved and then TE_Tester.composition_references_for_test(editor.all) = 0,
        "new committed ownership survives the displaced composition cleanup failure");
      Guiyom.Session.Tester.close_blocking_admission_for_test(session);
      for opportunity in 1 .. 32 loop
        pragma Unreferenced(opportunity);
        begin Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        exception when Program_Error => null; end;
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        exit when not pending;
      end loop;
      require(not pending, "terminal cancellation independently settles the replacement seed");
    end if;
    if mode in "rejection" | "consumed" then
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
      require(not raised and then pending and then reserved and then ready and then
        TE_Tester.composition_references_for_test(editor.all) = 2,
        "the captured composition parks before explicit terminal cancellation");
      Guiyom.Session.Tester.close_blocking_admission_for_test(session);
      for opportunity in 1 .. 32 loop
        pragma Unreferenced(opportunity);
        begin
          Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
        exception
          when failure : others =>
            if not raised then
              raised := True;
              first_message := UString.To_Unbounded_String(Ada.Exceptions.Exception_Message(failure));
            end if;
        end;
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        exit when not pending;
      end loop;
    end if;
    if mode in "retry-allocation" | "retry-prior" then
      TE_Tester.pending_restage_for_test(editor.all, pending, admission);
      require(not raised and then pending and then TE_Tester.composition_references_for_test(editor.all) = 2,
        "retry fixture owns a parked captured composition");
      gate.release_all;
      wait_wheel_idle(session);
      if mode = "retry-allocation" then
        TE_Tester.fail_next_restage_allocation_for_test(editor.all);
        for opportunity in 1 .. 32 loop
          pragma Unreferenced(opportunity);
          begin
            Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
          exception
            when failure : others =>
              if not raised then
                raised := True;
                first_message := UString.To_Unbounded_String(Ada.Exceptions.Exception_Message(failure));
              end if;
          end;
          TE_Tester.pending_restage_for_test(editor.all, pending, admission);
          exit when not pending;
        end loop;
      else
        TE_Tester.set_restage_pause_for_test(editor.all, False, True);
        declare
          state : Finalizer_State;
          cancellations : aliased Blocking_Gate;
          task processor;
          task body processor is
            local_pending : Boolean;
            local_admission : TE.Viewport_Status;
          begin
            for opportunity in 1 .. 32 loop
              pragma Unreferenced(opportunity);
              Guiyom.Session.Tester.process_event_queue_opportunity_for_test(session);
              TE_Tester.pending_restage_for_test(editor.all, local_pending, local_admission);
              exit when not local_pending;
            end loop;
            state.finish(False);
          exception
            when failure : others =>
              first_message := UString.To_Unbounded_String(Ada.Exceptions.Exception_Message(failure));
              raised := True;
              state.finish(True);
          end processor;
        begin
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced(attempt);
            exit when TE_Tester.restage_is_paused_for_test(editor.all, False) or else state.is_done;
            delay 0.001;
          end loop;
          require(not state.is_done and then TE_Tester.restage_is_paused_for_test(editor.all, False),
            "claimed retry owns the exact stage and real frame credit before submission");
          item := new Credit_Failure_Work'(cancellations => cancellations'Unchecked_Access);
          work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
          require(work_status = Clair.Status.OK and then accepted and then item = null,
            "independent failure is admitted while the retry frame retains its credit");
          wait_wheel_idle(session);
          require(cancellations.entered_count = 1 and then
            Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
            "a single prior executor failure precedes reserved retry submission");
          TE_Tester.set_restage_pause_for_test(editor.all, False, False);
          for attempt in 1 .. 5_000 loop
            pragma Unreferenced(attempt);
            exit when state.is_done;
            delay 0.001;
          end loop;
          require(state.is_done and then state.has_failed and then cancellations.entered_count = 1 and then
            not Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
            "retry consumes the prior notice once and settles its secondary cleanup");
        exception
          when others =>
            TE_Tester.set_restage_pause_for_test(editor.all, False, False);
            raise;
        end;
      end if;
    end if;
    if mode in "admitted" | "layout" then
      require(not raised and then TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all),
        "accepted callback waits until the immediate transaction caller has settled");
      TE_Tester.resume_viewport_staging_for_test(editor.all);
    end if;
    gate.release_all;
    for attempt in 1 .. 5_000 loop
      pragma Unreferenced(attempt);
      exit when Guiyom.Session.Tester.blocking_work_is_idle_for_test(session);
      delay 0.001;
    end loop;
    if mode in "admitted" | "layout" then
      require(not raised and then Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
        "accepted Work reports its settled failure through one executor notice");
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      begin
        work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
      exception when Program_Error => raised := True; end;
      require(raised and then item /= null and then not accepted,
        "next admission reports one original callback failure before transferring new work");
      work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
      require(work_status = Clair.Status.OK and then accepted,
        "returned allocation permits an independent later admission without repeated notice");
      wait_wheel_idle(session);
    end if;
    require(raised, "failure remains visible");
    if mode = "allocation" then
      require(UString.To_String(first_message) = "injected initial restage allocation failure", "allocation cause stays primary");
    elsif mode = "tail" then
      require(UString.To_String(first_message) = "injected transaction restage tail failure", "transaction cause stays primary");
    elsif mode = "retry-allocation" then
      require(UString.To_String(first_message) = "injected reserved restage allocation failure", "retry allocation stays primary");
    elsif mode = "retry-prior" then
      require(UString.To_String(first_message) = "Guiyom.Session: previous blocking work item failed", "prior executor failure stays primary");
    end if;
    if mode not in "replacement" | "replacement-consumed" then
      expected := TE_Tester.composition_identity_for_test(editor.all);
    end if;
    TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
    TE_Tester.composition_seed_failure_for_test(editor.all, expected, exact, uncertain, attempts, primary, secondary);
    require(occupied = 1 and then quarantined = 1 and then faulted and then attempts = 1 and then
      (if mode = "layout" then not exact and then not uncertain else exact and then uncertain),
      "the existing stage retains only genuinely uncertain resources after one composition release");
    if mode = "layout" then
      require(UString.Length(primary) > 0 and then UString.Length(secondary) = 0,
        "the Layout failure remains primary while independent known cleanup succeeds");
      require(TE_Tester.composition_references_for_test(editor.all) = 1,
        "unrelated Layout uncertainty cannot suppress the independent captured-composition release");
    else
      require(UString.Length(secondary) > 0, "cleanup diagnostic remains available");
    end if;
    if mode in "allocation" | "tail" | "retry-allocation" | "retry-prior" then
      require(primary = first_message, "original cause and cleanup failure remain separate");
    elsif mode = "rejection" then
      require(UString.Length(primary) = 0,
        "a reused slot never attributes an earlier cleaned allocation failure to current cleanup");
    end if;
    require(Guiyom.Widget.Tester.active_reference_count_for_test(editor.all) = references + 1,
      "independent Work retain settles while exactly one stage barrier remains");
    Guiyom.Session.Tester.blocking_credit_counts_for_test(session, outstanding, credits, frames, waiting);
    require(outstanding = 0 and then credits = 0 and then frames = 0 and then waiting = 0,
      "no unadmitted or settled Work is fabricated as Session quarantine");
    begin Guiyom.Widget.Window.destroy(window); exception when Program_Error => null; end;
    for attempt in 1 .. 32 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.capture_window_registry_entry_for_test(session, identity, snapshot);
      exit when snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined;
      begin Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      exception when Program_Error => null; end;
    end loop;
    require(snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined and then snapshot.object_present,
      "Window teardown retains exact quarantined Editor");
    begin Guiyom.Session.finalize(session); exception when Program_Error => blocked := True; end;
    TE_Tester.composition_seed_failure_for_test(editor.all, expected, exact, uncertain, attempts, primary, secondary);
    require(blocked and then Guiyom.Session.Tester.runtime_lease_is_active_for_test(session) and then
      attempts = 1 and then (if mode = "layout" then not exact and then not uncertain else exact and then uncertain),
      "Runtime remains retained without retry after teardown");
    GNAT.OS_Lib.OS_Exit(0);
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line("Composition seed probe raised: " & Ada.Exceptions.Exception_Information(failure));
      GNAT.OS_Lib.OS_Exit(1);
  end run_composition_seed_probe;

  procedure test_composition_seed_terminal_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (mode : String) is
      arguments : GNAT.OS_Lib.Argument_List(1 .. 2) :=
        [new String'("--composition-seed-probe"), new String'(mode)];
      code : Integer;
    begin
      code := GNAT.OS_Lib.Spawn(Ada.Command_Line.Command_Name, arguments);
      for argument of arguments loop GNAT.OS_Lib.Free(argument); end loop;
      Clair.Test.Assertions.assert_true(reporter, code = 0,
        "Captured composition ownership survives isolated " & mode & " failure without retry.");
    exception
      when others =>
        for argument of arguments loop GNAT.OS_Lib.Free(argument); end loop;
        raise;
    end check;
  begin
    check("allocation"); check("rejection"); check("tail"); check("consumed"); check("admitted"); check("layout");
    check("retry-allocation"); check("retry-prior");
    check("replacement"); check("replacement-consumed");
  end test_composition_seed_terminal_ownership;

  procedure test_horizontal_caret_reveals_across_lf
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    goal_valid, goal_current : Boolean;
    goal_x : Guiyom.Coord;
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure press
      (key : Guiyom.Events.Standard_Key; expected_line, expected_position : Document.Offset; x : Guiyom.Coord) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      capture (editor.all, viewport);
      TE_Tester.vertical_goal_for_test (editor.all, goal_valid, goal_current, goal_x);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = expected_position and then
         caret.x = x and then caret.y = 0 and then viewport.first_line_start = expected_line and then not goal_valid,
         "Left/Right across an off-viewport LF must atomically reveal the exact target byte and reset vertical intent.");
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 8, "abc" & ASCII.LF & "def" & ASCII.LF, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (4, 0, result);
    editor.place_caret_at (0, 0, result);
    press (Guiyom.Events.Standard_Left, 0, 3, 3);
    press (Guiyom.Events.Standard_Right, 4, 4, 0);
    editor.place_caret_at (3, 0, result);
    press (Guiyom.Events.Standard_Right, 8, 8, 0);
    press (Guiyom.Events.Standard_Left, 4, 7, 3);
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (0, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    wait_wheel_idle (session);
    TE_Tester.vertical_goal_for_test (editor.all, goal_valid, goal_current, goal_x);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then goal_valid and then goal_current, "Horizontal crossing fixture must first retain a vertical goal.");
    press (Guiyom.Events.Standard_Left, 0, 3, 3);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_horizontal_caret_reveals_across_lf;

  procedure test_lf_reveal_utf8_empty_and_truncated_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String := Character'Val(16#F0#) & Character'Val(16#9F#) &
      Character'Val(16#98#) & Character'Val(16#80#);
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret, before : Caret_Snapshot;
    viewport, original : Viewport_Snapshot;
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure replace_document (size : Document.Offset; pattern : String; start : Document.Offset) is
    begin
      destroy_editor (editor);
      Document.close (context);
      Document_Tester.open_synthetic (context, size, pattern, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (start, 0, result);
      editor.place_caret_at (0, 0, result);
    end replace_document;
    procedure press
      (key : Guiyom.Events.Standard_Key; line_start, position : Document.Offset; x : Guiyom.Coord) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then viewport.first_line_start = line_start and then
         caret.valid and then caret.position = position and then caret.x = x and then caret.y = 0,
         "LF reveal must preserve empty lines and exact multibyte scalar boundaries.");
    end press;
    procedure assert_rejected_boundary (key : Guiyom.Events.Standard_Key) is
    begin
      capture (editor.all, original);
      capture_caret (editor.all, before);
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      caret.request_generation := before.request_generation;
      viewport.request_generation := original.request_generation;
      Clair.Test.Assertions.assert_true
        (reporter, viewport = original and then caret = before,
         "A missing LF or BOF/EOF must not become a false logical-line crossing.");
    end assert_rejected_boundary;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    replace_document (11, "A" & emoji & ASCII.LF & emoji & "Z", 6);
    press (Guiyom.Events.Standard_Left, 0, 5, 3);
    press (Guiyom.Events.Standard_Right, 6, 6, 0);
    replace_document (2, String'(1 .. 2 => ASCII.LF), 0);
    assert_rejected_boundary (Guiyom.Events.Standard_Left);
    press (Guiyom.Events.Standard_Right, 1, 1, 0);
    press (Guiyom.Events.Standard_Right, 2, 2, 0);
    assert_rejected_boundary (Guiyom.Events.Standard_Right);
    press (Guiyom.Events.Standard_Left, 1, 1, 0);
    press (Guiyom.Events.Standard_Left, 0, 0, 0);
    replace_document (3 * Document.MAX_READ_BYTES, "x", 0);
    editor.place_caret_at (Guiyom.Coord(TE_Tester.max_segment_bytes_for_test), 0, result);
    assert_rejected_boundary (Guiyom.Events.Standard_Right);
    editor.set_viewport_anchor (TE_Tester.max_segment_bytes_for_test, 0, result);
    editor.place_caret_at (0, 0, result);
    assert_rejected_boundary (Guiyom.Events.Standard_Left);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_lf_reveal_utf8_empty_and_truncated_boundaries;

  procedure test_hidden_caret_recovers_semantic_origin
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    pattern : constant String := "abcdef" & ASCII.LF & "x" & ASCII.LF & "abcdef";
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure wheel (lines : Integer) is
    begin
      accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, lines);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then not caret.valid, "Wheel fixture must invalidate derived caret geometry.");
    end wheel;
    procedure press
      (key : Guiyom.Events.Standard_Key; expected_line, expected_position : Document.Offset; x : Guiyom.Coord) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      capture (editor.all, viewport);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = expected_position and then
         caret.x = x and then caret.y = 0 and then viewport.first_line_start = expected_line,
         "Hidden-caret navigation must use the semantic selection origin and exact recovered or retained visual x.");
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (5, 0, result);
    editor.on_focus_in (null);
    wheel (2);
    press (Guiyom.Events.Standard_Down, 7, 8, 1);
    wheel (1);
    press (Guiyom.Events.Standard_Down, 9, 14, 5);
    wheel (-2);
    press (Guiyom.Events.Standard_Up, 7, 8, 1);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_hidden_caret_recovers_semantic_origin;

  procedure test_hidden_horizontal_caret_recovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    gate : aliased Blocking_Gate;
    held : array (1 .. 10) of Natural := [others => 0];
    before : Viewport_Snapshot;
    goal_valid, goal_current : Boolean;
    goal_x : Guiyom.Coord;
    procedure cleanup is
    begin
      gate.release_all;
      for slot of held loop
        if slot /= 0 then TE_Tester.release_staging_slot_for_test(editor.all, slot); slot := 0; end if;
      end loop;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure press
      (key : Guiyom.Events.Standard_Key; expected, anchor : Document.Offset;
       extend_selection : Boolean := False) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, key, extend_selection);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      capture (editor.all, viewport);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = expected and then
         caret.x = Guiyom.Coord(expected) and then caret.y = 0 and then
         viewport.first_line_start = 0 and then text_status = Guiyom.Text_Input.Applied and then
         snapshot.selection = (anchor_offset => Guiyom.Text_Input.Offset(anchor),
                               focus_offset => Guiyom.Text_Input.Offset(expected)),
         "Hidden Left/Right must recover exact semantic focus and preserve only the requested Shift anchor.");
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 20, "abcdef" & ASCII.LF, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (5, 0, result);
    editor.on_focus_in (null);
    accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 2);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then not caret.valid, "Wheel must hide the horizontal origin.");
    saturate_blocking_work (session, gate);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then text_status /= Guiyom.Text_Input.Pending,
       "Saturated admission must reject hidden navigation without installing an input barrier.");
    gate.release_all;
    wait_wheel_idle (session);
    press (Guiyom.Events.Standard_Left, 4, 4);
    editor.arrange ((0, 0, 320, 2));
    editor.set_viewport_anchor (14, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then not caret.valid, "Height restaging must hide the horizontal origin.");
    press (Guiyom.Events.Standard_Right, 5, 4, True);
    editor.set_viewport_anchor (14, 0, result);
    press (Guiyom.Events.Standard_Left, 4, 4, True);
    editor.set_viewport_anchor (14, 0, result);
    press (Guiyom.Events.Standard_Left, 3, 4, True);
    editor.set_viewport_anchor (14, 0, result);
    press (Guiyom.Events.Standard_Right, 4, 4);
    editor.set_viewport_anchor (14, 0, result);
    capture (editor.all, before);
    for slot of held loop slot := TE_Tester.reserve_staging_slot_for_test(editor.all); end loop;
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left, True);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_caret (editor.all, caret);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport = before and then not caret.valid and then
       text_status = Guiyom.Text_Input.Applied and then snapshot.selection = (4, 4),
       "All ten occupied stages must settle hidden movement without publishing a partial selection.");
    for slot of held loop TE_Tester.release_staging_slot_for_test(editor.all, slot); slot := 0; end loop;
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, viewport = before, "Discarded hidden reveal has no automatic resource retry.");
    press (Guiyom.Events.Standard_Left, 3, 4, True);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    wait_wheel_idle (session);
    TE_Tester.vertical_goal_for_test (editor.all, goal_valid, goal_current, goal_x);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then goal_valid and then goal_current and then goal_x = 3,
       "Vertical movement must establish a current preferred x before hidden horizontal recovery.");
    editor.set_viewport_anchor (14, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    TE_Tester.vertical_goal_for_test (editor.all, goal_valid, goal_current, goal_x);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then caret.valid and then caret.position = 9 and then
       caret.x = 2 and then not goal_valid and then not goal_current,
       "Successful hidden horizontal publication must reset the previous vertical goal atomically.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_hidden_horizontal_caret_recovery;

  procedure test_hidden_horizontal_fragmented_discovery
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    hold : Document.Hold;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted, complete : Boolean;
    anchors : Document.Line_Anchor_Array;
    count : Natural;
    next_offset : Document.Offset;
    revision : Document.Revision;
    gate : aliased Blocking_Gate;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    work_status : Clair.Status.Code;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    procedure cleanup is
    begin
      gate.release_all;
      if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      if item /= null then Free_Blocking_Item (item); end if;
      destroy_editor (editor);
      if Document.is_active (hold) then Document.release (hold); end if;
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 1_024, "x", False, status);
    for index in 0 .. 599 loop
      Document_Tester.remap_source (context, Document.Offset(index), 1, 0, 1);
    end loop;
    Document.acquire_hold (context, hold, status);
    Document.discover_previous_line_starts
      (hold, 599, anchors, count, next_offset, revision, complete, status);
    Clair.Test.Assertions.assert_true
      (reporter, status = Document.Success and then count = 0 and then not complete and then
       next_offset > 0 and then next_offset < 599,
       "Fragmented first-segment origin must require multiple reverse-discovery quanta.");
    Document.release (hold);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 1_024, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (600, 0, result);
    editor.on_focus_in (null);
    editor.set_viewport_anchor (0, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true (reporter, not caret.valid, "Fragmented semantic origin must be hidden.");
    occupy_blocking_workers (session, gate);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left, True);
    Clair.Test.Assertions.assert_true (reporter, accepted, "Fragmented hidden movement owns one admission.");
    for index in 1 .. 7 loop
      pragma Unreferenced (index);
      item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
      work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work (session, item, accepted);
      if work_status /= Clair.Status.OK or else not accepted or else item /= null then
        raise Program_Error with "Hidden horizontal fixture could not saturate admission";
      end if;
    end loop;
    for index in 1 .. 100 loop
      pragma Unreferenced (index);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right, True);
      Clair.Test.Assertions.assert_true
        (reporter, not accepted, "Repeated keys cannot replace the accepted hidden scalar target.");
    end loop;
    gate.release_all;
    Clair.Test.Assertions.assert_true
      (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Fragmented target discovery must continue without another input event.");
    for attempt in 1 .. 2_000 loop
      pragma Unreferenced (attempt);
      exit when gate.entered_count = 9;
      delay 0.001;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, gate.entered_count = 9, "Unrelated admitted work must progress before hidden reveal publication.");
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    capture (editor.all, viewport);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, caret.valid and then caret.position = 599 and then caret.x = 599 and then
       viewport.first_line_start = 0 and then text_status = Guiyom.Text_Input.Applied and then
       snapshot.selection = (600, 599),
       "Fragmented hidden discovery must atomically retain the original Shift anchor and exact adjacent scalar.");
    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
         "Fragmented continuation settles all existing provider and paragraph ownership.");
    end;
  exception
    when others => cleanup; raise;
  end test_hidden_horizontal_fragmented_discovery;

  procedure test_hidden_caret_document_authority_and_bounds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    before, after : Caret_Snapshot;
    viewport_before, viewport_after : Viewport_Snapshot;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure expect_no_move (key : Guiyom.Events.Standard_Key; message : String) is
    begin
      capture_caret (editor.all, before);
      capture (editor.all, viewport_before);
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      after.request_generation := before.request_generation;
      capture (editor.all, viewport_after);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, after = before and then viewport_after = viewport_before and then
         text_status /= Guiyom.Text_Input.Pending, message);
    end expect_no_move;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 12, "abc" & ASCII.LF, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (2, 0, result);
    editor.on_focus_in (null);
    editor.move_viewport_lines (2, result);
    expect_no_move (Guiyom.Events.Standard_Up, "Hidden caret inside the first logical line has no preceding line and must settle its barrier.");
    Document.replace_range (context, Document.INITIAL_REVISION, 0, 0, "z", status);
    editor.set_viewport_anchor (0, 0, result);
    Clair.Test.Assertions.assert_true (reporter, result = TE.Presented, "External-edit fixture must restore compatible viewport geometry.");
    expect_no_move (Guiyom.Events.Standard_Down, "A restaged viewport must not reinterpret a semantic selection still bound to an old document revision.");
    expect_no_move (Guiyom.Events.Standard_Left, "Hidden Left must reject an old semantic document revision.");
    expect_no_move (Guiyom.Events.Standard_Right, "Hidden Right must reject an old semantic document revision.");
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then text_status = Guiyom.Text_Input.Stale_Revision,
       "Hidden navigation must reject stale input/document binding before admission.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_hidden_caret_document_authority_and_bounds;

  procedure test_hidden_caret_exact_origin_and_limits
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String := Character'Val(16#F0#) & Character'Val(16#9F#) &
      Character'Val(16#98#) & Character'Val(16#80#);
    pattern : constant String := "abcdef" & ASCII.LF & "A" & emoji & "B" & ASCII.LF & "123456";
    procedure check (focus : Guiyom.Text_Input.Offset; key : Guiyom.Events.Standard_Key;
                     expected_line, expected_position : Document.Offset; x : Guiyom.Coord;
                     long_origin : Boolean := False; extend_selection : Boolean := False;
                     source : String := pattern; rejected : Boolean := False;
                     extreme : Boolean := False; long_source : String := "x") is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      transaction : Guiyom.Text_Input.Transaction;
      text_status : Guiyom.Text_Input.Status;
      viewport, original : Viewport_Snapshot;
      caret : Caret_Snapshot;
      snapshot : Guiyom.Text_Input.Snapshot;
      procedure cleanup is
      begin
        if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      if long_origin then
        Document_Tester.open_synthetic (context, (if extreme then 4 * 1_024 * 1_024 * 1_024 * 1_024 else 8 * Document.MAX_READ_BYTES),
           long_source, False, status);
      else
        Document_Tester.open_synthetic (context, Document.Offset(source'Length), source, False, status);
      end if;
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.on_focus_in (null);
      stage_input_window_for_test (session, editor.all, focus, focus);
      TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection :=
        (anchor_offset => (if long_origin then focus else 0), focus_offset => focus);
      TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
      Clair.Test.Assertions.assert_true
        (reporter, text_status = Guiyom.Text_Input.Applied, "Origin fixture must commit its exact semantic selection.");
      editor.set_viewport_anchor (0, 0, result);
      capture (editor.all, original);
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key, extend_selection);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      if (long_origin and then expected_position = 0) or else rejected then
        -- A failed stage may issue a request; it cannot change publication.
        viewport.request_generation := original.request_generation;
        Clair.Test.Assertions.assert_true
          (reporter, accepted = not rejected and then viewport = original and then not caret.valid and then
           text_status = Guiyom.Text_Input.Applied and then snapshot.selection.focus_offset = focus,
           "Unsupported segments and terminal document boundaries must settle unchanged without a persistent input barrier [" &
           Guiyom.Events.Standard_Key'Image(key) & Guiyom.Text_Input.Offset'Image(focus) & "].");
      else
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then viewport.first_line_start = expected_line and then
           caret.valid and then caret.position = expected_position and then caret.x = Guiyom.Coord'Min(x, 319) and then
           snapshot.selection.anchor_offset = (if extend_selection then (if long_origin then focus else 0) else Guiyom.Text_Input.Offset(expected_position)) and then
           snapshot.selection.focus_offset = Guiyom.Text_Input.Offset(expected_position),
           "Hidden recovery must respect LF boundaries, UTF-8 focus offsets, EOF, and non-collapsed selection focus.");
      end if;
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (7, Guiyom.Events.Standard_Down, 14, 14, 0);
    check (12, Guiyom.Events.Standard_Down, 14, 17, 3);
    check (20, Guiyom.Events.Standard_Up, 7, 13, 4);
    check (Guiyom.Text_Input.Offset(7 * Document.MAX_READ_BYTES) + 1,
           Guiyom.Events.Standard_Down, 0, 0, 0, long_origin => True);
    for extend_selection in Boolean loop
      check (8, Guiyom.Events.Standard_Right, 7, 12, 3, extend_selection => extend_selection);
      check (12, Guiyom.Events.Standard_Left, 7, 8, 1, extend_selection => extend_selection);
      check (7, Guiyom.Events.Standard_Left, 0, 6, 6, extend_selection => extend_selection);
      check (13, Guiyom.Events.Standard_Right, 14, 14, 0, extend_selection => extend_selection);
      check (14, Guiyom.Events.Standard_Left, 7, 13, 4, extend_selection => extend_selection);
      check (20, Guiyom.Events.Standard_Left, 14, 19, 5, extend_selection => extend_selection);
      check (19, Guiyom.Events.Standard_Right, 14, 20, 6, extend_selection => extend_selection);
      check (1, Guiyom.Events.Standard_Right, 2, 2, 0,
             source => ASCII.LF & ASCII.LF, extend_selection => extend_selection);
      check (1, Guiyom.Events.Standard_Left, 0, 0, 0,
             source => ASCII.LF & ASCII.LF, extend_selection => extend_selection);
      check (2, Guiyom.Events.Standard_Left, 1, 1, 0,
             source => ASCII.LF & ASCII.LF, extend_selection => extend_selection);
      check (0, Guiyom.Events.Standard_Left, 0, 0, 0,
             extend_selection => extend_selection, rejected => True);
      check (20, Guiyom.Events.Standard_Right, 0, 0, 0,
             extend_selection => extend_selection, rejected => True);
      check (Guiyom.Text_Input.Offset(7 * Document.MAX_READ_BYTES) + 1,
             Guiyom.Events.Standard_Left, 0, 0, 0,
             long_origin => True, extend_selection => extend_selection);
      check (Guiyom.Text_Input.Offset(7 * Document.MAX_READ_BYTES) + 1,
             Guiyom.Events.Standard_Right, 0, 0, 0,
             long_origin => True, extend_selection => extend_selection);
      -- Only the target must fit: an origin just outside can move inward
      -- onto the inclusive first-segment endpoint.
      check (Guiyom.Text_Input.Offset(TE_Tester.max_segment_bytes_for_test - 2),
             Guiyom.Events.Standard_Left, 0, TE_Tester.max_segment_bytes_for_test - 3,
             Guiyom.Coord(TE_Tester.max_segment_bytes_for_test - 3),
             long_origin => True, extend_selection => extend_selection);
      check (Guiyom.Text_Input.Offset(TE_Tester.max_segment_bytes_for_test - 2),
             Guiyom.Events.Standard_Right, 0, 0, 0,
             long_origin => True, extend_selection => extend_selection);
      check (Guiyom.Text_Input.Offset(TE_Tester.max_segment_bytes_for_test + 4),
             Guiyom.Events.Standard_Left, 0, TE_Tester.max_segment_bytes_for_test,
             Guiyom.Coord(TE_Tester.max_segment_bytes_for_test / 2),
             long_origin => True, extend_selection => extend_selection, long_source => emoji);
      check (4 * 1_024 * 1_024 * 1_024 * 1_024 - 1,
             Guiyom.Events.Standard_Left, 0, 0, 0,
             long_origin => True, extend_selection => extend_selection, extreme => True);
      check (4 * 1_024 * 1_024 * 1_024 * 1_024 - 1,
             Guiyom.Events.Standard_Right, 0, 0, 0,
             long_origin => True, extend_selection => extend_selection, extreme => True);
    end loop;
    declare
      multibyte : constant String := "A" & Character'Val(16#C3#) & Character'Val(16#A9#) &
        Character'Val(16#ED#) & Character'Val(16#95#) & Character'Val(16#9C#) & emoji & "B" & ASCII.CR & ASCII.LF;
    begin
      check (1, Guiyom.Events.Standard_Right, 0, 3, 2, source => multibyte);
      check (3, Guiyom.Events.Standard_Left, 0, 1, 1, source => multibyte);
      check (3, Guiyom.Events.Standard_Right, 0, 6, 3, source => multibyte);
      check (6, Guiyom.Events.Standard_Left, 0, 3, 2, source => multibyte);
      check (11, Guiyom.Events.Standard_Right, 0, 12, 7, source => multibyte);
      check (12, Guiyom.Events.Standard_Right, 13, 13, 0, source => multibyte);
    end;
  end test_hidden_caret_exact_origin_and_limits;

  procedure test_vertical_caret_reveals_adjacent_line
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret : Caret_Snapshot;
    viewport : Viewport_Snapshot;
    selection : Guiyom.Text_Input.Selection;
    composition_active : Boolean;
    composition_bytes, attribute_count : Natural;
    replace_start, replace_end : Guiyom.Text_Input.Offset;
    pattern : constant String := "abcdef" & ASCII.LF & "x" & ASCII.LF & "abcdef";
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure press
      (key : Guiyom.Events.Standard_Key; first_line, position : Document.Offset; x : Guiyom.Coord) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      TE_Tester.input_state_for_test
        (editor.all, selection, composition_active, composition_bytes, replace_start, replace_end, attribute_count);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = position and then
         caret.x = x and then caret.y = 0 and then viewport.first_line_start = first_line and then
         viewport.request_generation = viewport.published_generation and then
         selection.anchor_offset = Guiyom.Text_Input.Offset(position) and then selection.focus_offset = selection.anchor_offset,
         "An off-viewport vertical key must reveal the adjacent logical line and publish its preferred-x caret and collapsed selection together.");
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (5, 0, result);
    editor.on_focus_in (null);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Up);
    Clair.Test.Assertions.assert_true (reporter, not accepted, "BOF must not invent an adjacent logical line.");
    press (Guiyom.Events.Standard_Down, 7, 8, 1);
    press (Guiyom.Events.Standard_Down, 9, 14, 5);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    Clair.Test.Assertions.assert_true (reporter, not accepted, "A fully discovered EOF must not admit a nonexistent adjacent line.");
    press (Guiyom.Events.Standard_Up, 7, 8, 1);
    press (Guiyom.Events.Standard_Up, 0, 5, 5);
    destroy_editor (editor);
    Document.close (context);
    Document_Tester.open_synthetic (context, 2, "a" & ASCII.LF, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (1, 0, result);
    press (Guiyom.Events.Standard_Down, 2, 2, 0);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    Clair.Test.Assertions.assert_true (reporter, not accepted, "Trailing LF creates exactly one final empty line.");
    press (Guiyom.Events.Standard_Up, 0, 1, 1);
    cleanup;
  exception
    when others => cleanup; raise;
  end test_vertical_caret_reveals_adjacent_line;

  procedure test_caret_reveal_rejects_stale_publication
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Race_Kind is
      (Focus_Change, Pointer_Change, Same_Position_Pointer, Viewport_Change, Geometry_Change, Width_Change,
       Theme_Change, Factory_Change, Document_Change, Revision_Limit, Read_Failure, Create_Failure);
    procedure check (kind : Race_Kind; queued : Boolean; hidden : Boolean := False;
                     horizontal : Boolean := False; extend_selection : Boolean := False;
                     in_place : Boolean := False;
                     pointer_selection : Boolean := False; translated : Boolean := False) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      gate : aliased Blocking_Gate;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Caret_Snapshot;
      viewport_before, viewport_after : Viewport_Snapshot;
      old_selection, selection : Guiyom.Text_Input.Selection;
      old_goal_valid, old_goal_current, goal_valid, goal_current : Boolean;
      old_goal_x, goal_x : Guiyom.Coord;
      width, published_width, old_residual, residual : Guiyom.Extent;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      procedure capture_selection (value : out Guiyom.Text_Input.Selection) is
      begin
        TE_Tester.input_state_for_test
          (editor.all, value, composition_active, composition_bytes,
           replace_start, replace_end, attribute_count);
      end capture_selection;
      procedure cleanup is
      begin
        gate.release_all;
        Reference_Provider.fail_create_on (0);
        if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
        if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic
        (context, (if translated then 28 else 24), (if translated then "abcdef" & ASCII.LF else "abc" & ASCII.LF), False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, (if translated then 3 else 320), (if in_place then 3 else 1)));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at ((if horizontal then 3 else 2), 0, result);
      editor.on_focus_in (null);
      if translated then
        editor.place_caret_at (5, 0, result);
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
        wait_wheel_idle (session);
        TE_Tester.horizontal_state_for_test(editor.all, width, published_width, residual);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then residual = 2, "Race fixture must own a nonzero committed placement.");
      end if;
      if hidden then
        editor.move_viewport_lines (3, result);
      end if;
      if kind = Revision_Limit then
        TE_Tester.set_input_revision_for_test (editor.all, Guiyom.Text_Input.Revision'Last);
      end if;
      if queued then
        occupy_blocking_workers (session, gate);
      else
        TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      end if;
      if pointer_selection then
        accepted := TE_Tester.request_caret_async_for_test
          (editor.all, session'Unchecked_Access, 3, 0,
           extend_selection => True, pointer_qualified => True);
      else
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access,
           (if horizontal or translated then Guiyom.Events.Standard_Right
            else Guiyom.Events.Standard_Down),
           extend_selection => extend_selection);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then
         (queued or else TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all)),
         "Reveal race must pause accepted work outside LCBS [" & Race_Kind'Image(kind) & "].");
      case kind is
        when Focus_Change => editor.on_focus_out (null); editor.on_focus_in (null);
        when Pointer_Change => editor.place_caret_at (1, 0, result);
        when Same_Position_Pointer => editor.place_caret_at ((if translated then 2 elsif horizontal then 3 else 2), 0, result);
        when Viewport_Change =>
          -- Issue a newer request without requiring another paused stage.
          editor.set_viewport_anchor (Document.Offset'Last, 0, result);
        when Geometry_Change => editor.arrange ((0, 0, (if translated then 3 else 320), 2));
        when Width_Change => editor.arrange ((0, 0, (if translated then 4 else 319), (if in_place then 3 else 1)));
        when Theme_Change => TE_Tester.invalidate_theme_for_test (editor.all);
        when Factory_Change => Guiyom.Widget.bind_text_layout_factory (editor.all, null);
        when Document_Change =>
          Document.replace_range (context, Document.INITIAL_REVISION, 0, 0, "z", status);
        when Read_Failure => Document_Tester.set_fail_reads_for_test (context, True);
        when Create_Failure =>
          Reference_Provider.fail_create_on (Reference_Provider.diagnostics.create_attempts + 1, out_of_memory => True);
        when Revision_Limit => null;
      end case;
      capture_caret (editor.all, before);
      capture (editor.all, viewport_before);
      capture_selection (old_selection);
      TE_Tester.vertical_goal_for_test(editor.all, old_goal_valid, old_goal_current, old_goal_x);
      TE_Tester.horizontal_state_for_test(editor.all, width, published_width, old_residual);
      gate.release_all;
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture_caret (editor.all, after);
      capture (editor.all, viewport_after);
      capture_selection (selection);
      TE_Tester.vertical_goal_for_test(editor.all, goal_valid, goal_current, goal_x);
      TE_Tester.horizontal_state_for_test(editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, residual = old_residual and then after = before and then
         viewport_after.published_generation = viewport_before.published_generation and then
         viewport_after.first_line_start = viewport_before.first_line_start and then
         selection = old_selection and then goal_valid = old_goal_valid and then
         goal_current = old_goal_current and then goal_x = old_goal_x,
         "Stale, exhausted or failed reveal must preserve all committed viewport/caret/selection state [" &
         Race_Kind'Image(kind) & "].");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Race_Kind loop
      check (kind, False, translated => True);
      check (kind, True, translated => True);
      check (kind, False);
      check (kind, True);
      check (kind, False, hidden => True);
      check (kind, True, hidden => True);
      check (kind, False, horizontal => True);
      check (kind, True, horizontal => True);
      check (kind, False, extend_selection => True);
      check (kind, True, extend_selection => True);
      check (kind, False, hidden => True, extend_selection => True);
      check (kind, True, hidden => True, extend_selection => True);
      check (kind, False, horizontal => True, extend_selection => True);
      check (kind, True, horizontal => True, extend_selection => True);
      check (kind, False, hidden => True, horizontal => True);
      check (kind, True, hidden => True, horizontal => True);
      check (kind, False, hidden => True, horizontal => True, extend_selection => True);
      check (kind, True, hidden => True, horizontal => True, extend_selection => True);
      check (kind, False, extend_selection => True, in_place => True);
      check (kind, True, extend_selection => True, in_place => True);
      check (kind, False, pointer_selection => True);
      check (kind, True, pointer_selection => True);
    end loop;
  end test_caret_reveal_rejects_stale_publication;

  procedure test_caret_reveal_continuation_and_capacity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    -- Success spans >20 of the current 4 KiB discovery opportunities.
    -- Separate over-budget input below retains terminal rejection coverage.
    line_start : Document.Offset := 4_096 * 20 + 257;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    gate : aliased Blocking_Gate;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    work_status : Clair.Status.Code;
    viewport : Viewport_Snapshot;
    caret : Caret_Snapshot;
    procedure cleanup is
    begin
      gate.release_all;
      if item /= null then Free_Blocking_Item (item); end if;
      if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure check_direction (key : Guiyom.Events.Standard_Key; expected : Document.Offset) is
    begin
      occupy_blocking_workers (session, gate);
      TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, key);
      Clair.Test.Assertions.assert_true (reporter, accepted, "Long-line reveal must retain one Session admission.");
      for index in 1 .. 7 loop
        pragma Unreferenced (index);
        item := new Blocking_Test_Work'(gate => gate'Unchecked_Access);
        work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work (session, item, accepted);
        if work_status /= Clair.Status.OK or else not accepted or else item /= null then
          raise Program_Error with "Reveal fixture could not saturate admission";
        end if;
      end loop;
      for index in 1 .. 100 loop
        pragma Unreferenced (index);
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, key);
        Clair.Test.Assertions.assert_true
          (reporter, not accepted, "Repeated keys must not replace an admitted reveal or grow its queue.");
      end loop;
      -- A rejected pointer cannot retire the accepted keyboard request.
      accepted := TE_Tester.request_caret_async_for_test (editor.all, session'Unchecked_Access, 0, 0);
      Clair.Test.Assertions.assert_true (reporter, not accepted, "Saturated Session admission must reject a newer pointer.");
      gate.release_all;
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Discovery must reach staging after more than twenty bounded continuation quanta.");
      for attempt in 1 .. 2_000 loop
        pragma Unreferenced (attempt);
        exit when gate.entered_count >= 9;
        delay 0.001;
      end loop;
      capture (editor.all, viewport);
      Clair.Test.Assertions.assert_true
        (reporter, gate.entered_count >= 9 and then viewport.first_line_start /= expected,
         "Other admitted work and LCBS observations must progress before reveal publication.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      wait_wheel_idle (session);
      capture (editor.all, viewport);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, viewport.first_line_start = expected and then caret.valid and then
         caret.position = expected + 1 and then caret.x = 1 and then caret.y = 0,
         "The original reveal must complete after saturated continuation transfer without losing progress.");
    end check_direction;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, line_start + 2, "x", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, line_start - 1, line_start, String'(1 => ASCII.LF), status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (line_start, 0, result);
    editor.place_caret_at (1, 0, result);
    check_direction (Guiyom.Events.Standard_Up, 0);
    -- Forward discovery uses the same durable cursor after the one-shot gate.
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = line_start and then
       caret.valid and then caret.position = line_start + 1,
       "Forward discovery must retain progress across the same long line.");
    destroy_editor (editor);
    Document.close (context);
    line_start := Document.MAX_READ_BYTES * 20 + 257;
    Document_Tester.open_synthetic (context, line_start + 2, "x", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, line_start - 1, line_start, String'(1 => ASCII.LF), status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 2));
    editor.set_viewport_anchor (line_start, 0, result);
    editor.place_caret_at (1, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Up);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = line_start and then
       caret.valid and then caret.position = line_start + 1,
       "Exhausted aggregate discovery must terminate without publishing a partial reveal or spinning.");
    editor.place_caret_at (0, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    wait_wheel_idle (session);
    capture (editor.all, viewport);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then viewport.first_line_start = line_start and then
       caret.valid and then caret.position = line_start,
       "Left across LF into an unrepresented long-line end must preserve committed state after bounded discovery.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_caret_reveal_continuation_and_capacity;

  procedure test_caret_reveal_large_offsets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (base : Document.Offset; hidden : Boolean := False; extend_selection : Boolean := False) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      viewport : Viewport_Snapshot;
      caret : Caret_Snapshot;
      selection : Guiyom.Text_Input.Selection;
      composition_active : Boolean;
      composition_bytes, attribute_count : Natural;
      replace_start, replace_end : Guiyom.Text_Input.Offset;
      procedure check_selection (anchor : Document.Offset) is
      begin
        TE_Tester.input_state_for_test
          (editor.all, selection, composition_active, composition_bytes, replace_start, replace_end, attribute_count);
        Clair.Test.Assertions.assert_true
          (reporter, selection.focus_offset = Guiyom.Text_Input.Offset(caret.position) and then
           selection.anchor_offset = Guiyom.Text_Input.Offset(if extend_selection then anchor else caret.position),
           "Large-offset selection must retain exact semantic anchor/focus without truncation.");
      end check_selection;
      procedure cleanup is
      begin
        if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, base + 16, "a" & ASCII.LF, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (base, 0, result);
      editor.place_caret_at (1, 0, result);
      for direction in 1 .. 2 loop
        if hidden then editor.set_viewport_anchor (0, 0, result); end if;
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access,
           (if direction = 1 then Guiyom.Events.Standard_Down else Guiyom.Events.Standard_Up),
           extend_selection => extend_selection);
        wait_wheel_idle (session);
        capture (editor.all, viewport);
        capture_caret (editor.all, caret);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then viewport.first_line_start = base + (if direction = 1 then 2 else 0) and then
           caret.valid and then caret.position = viewport.first_line_start + 1,
           "Reveal must preserve exact global offsets near 4 GiB and 4 TiB.");
        check_selection(base + 1);
      end loop;
      editor.place_caret_at (0, 0, result);
      if hidden then editor.set_viewport_anchor (0, 0, result); end if;
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left, extend_selection);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      capture (editor.all, viewport);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = base - 1 and then viewport.first_line_start = base - 2,
         "Left LF reveal must preserve exact 64-bit previous-line offsets.");
      check_selection(base);
      if hidden then editor.set_viewport_anchor (0, 0, result); end if;
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right, extend_selection);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      capture (editor.all, viewport);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = base and then viewport.first_line_start = base,
         "Right LF reveal must preserve exact 64-bit next-line offsets.");
      check_selection(base);
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (4 * 1_024 * 1_024 * 1_024);
    check (4 * 1_024 * 1_024 * 1_024 * 1_024);
    check (4 * 1_024 * 1_024 * 1_024, hidden => True);
    check (4 * 1_024 * 1_024 * 1_024 * 1_024, hidden => True);
    check (4 * 1_024 * 1_024 * 1_024, extend_selection => True);
    check (4 * 1_024 * 1_024 * 1_024 * 1_024, extend_selection => True);
    check (4 * 1_024 * 1_024 * 1_024, hidden => True, extend_selection => True);
    check (4 * 1_024 * 1_024 * 1_024 * 1_024, hidden => True, extend_selection => True);
  end test_caret_reveal_large_offsets;

  procedure check_caret_reveal_shutdown_and_destroy
    (reporter : in out Clair.Test.Reporter.Context; hidden : Boolean; horizontal : Boolean := False; extend_selection : Boolean := False; translated : Boolean := False)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    line_start : constant Document.Offset := 4 * 4_096 + 257;
    before, after : Caret_Snapshot;
    width, published_width, old_residual, residual : Guiyom.Extent;
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        TE_Tester.resume_caret_staging_for_test (editor.all);
      end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, line_start + 2, "x", False, status);
    Document.replace_range
      (context, Document.INITIAL_REVISION, line_start - 1, line_start, String'(1 => ASCII.LF), status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, (if translated then 1 else 320), 1));
    editor.set_viewport_anchor (line_start, 0, result);
    editor.place_caret_at ((if translated then 1 elsif horizontal then 0 else 1), 0, result);
    if translated then
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then residual = 2, "Teardown fixture starts with nonzero horizontal placement.");
    end if;
    if hidden then editor.set_viewport_anchor (0, 0, result); end if;
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access,
       (if translated then Guiyom.Events.Standard_Left
        elsif horizontal then (if hidden then Guiyom.Events.Standard_Right else Guiyom.Events.Standard_Left)
        else Guiyom.Events.Standard_Up),
       extend_selection => extend_selection);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
       "Destroy fixture must hold the off-viewport candidate outside LCBS.");
    widget := Guiyom.Widget.Widget_Access(editor);
    Guiyom.Widget.destroy (widget);
    Clair.Test.Assertions.assert_true
      (reporter, widget /= null, "Destruction must remain pending while reveal owns staging resources.");
    TE_Tester.resume_viewport_staging_for_test (editor.all);
    wait_wheel_idle (session);
    Guiyom.Widget.destroy (widget);
    editor := TE.Text_Editor_Access(widget);
    Clair.Test.Assertions.assert_true (reporter, editor = null, "Settled reveal must permit exact final destruction.");

    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, (if translated then 1 else 320), 1));
    editor.set_viewport_anchor (line_start, 0, result);
    editor.place_caret_at ((if translated then 1 elsif horizontal then 0 else 1), 0, result);
    if translated then
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then residual = 2, "Teardown fixture starts with nonzero horizontal placement.");
    end if;
    if hidden then editor.set_viewport_anchor (0, 0, result); end if;
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access,
       (if translated then Guiyom.Events.Standard_Left
        elsif horizontal then (if hidden then Guiyom.Events.Standard_Right else Guiyom.Events.Standard_Left)
        else Guiyom.Events.Standard_Up),
       extend_selection => extend_selection);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
       "Shutdown fixture must retain the exact document before its first bounded discovery quantum.");
    capture_caret (editor.all, before);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, old_residual);
    declare
      state : aliased Finalizer_State;
      finalizer : Session_Finalizer (session'Unchecked_Access, state'Unchecked_Access);
      admission_closed : Boolean := False;
    begin
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        admission_closed := not Guiyom.Session.Tester.blocking_work_is_accepting_for_test (session);
        exit when admission_closed;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, admission_closed and then not state.is_done,
         "Session shutdown must close admission while the first reveal quantum is paused.");
      TE_Tester.resume_caret_staging_for_test (editor.all);
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        exit when state.is_done;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, state.is_done and then not state.has_failed,
         "Closing Session must cancel remaining discovery and drain the exact retained Work owner.");
    exception
      when others => TE_Tester.resume_caret_staging_for_test (editor.all); raise;
    end;
    initialized := False;
    capture_caret (editor.all, after);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter,
       (if translated and then not hidden then
          after.valid and then after.position = line_start + 1 and then after.x = 0 and then residual = 1
        else residual = old_residual and then after = before),
       "Session closing permits an admitted first quantum to complete atomically and cancels unrun continuations without publication.");
    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
         "Reveal destruction and Session cancellation must settle all provider resources.");
    end;
  exception
    when others => cleanup; raise;
  end check_caret_reveal_shutdown_and_destroy;

  procedure test_caret_reveal_shutdown_and_destroy
    (reporter : in out Clair.Test.Reporter.Context) is
  begin
    check_caret_reveal_shutdown_and_destroy (reporter, False, translated => True);
    check_caret_reveal_shutdown_and_destroy (reporter, True, translated => True, extend_selection => True);
    check_caret_reveal_shutdown_and_destroy (reporter, False);
    check_caret_reveal_shutdown_and_destroy (reporter, True);
    check_caret_reveal_shutdown_and_destroy (reporter, False, horizontal => True);
    check_caret_reveal_shutdown_and_destroy (reporter, True, horizontal => True);
    check_caret_reveal_shutdown_and_destroy (reporter, True, horizontal => True, extend_selection => True);
    check_caret_reveal_shutdown_and_destroy (reporter, False, extend_selection => True);
    check_caret_reveal_shutdown_and_destroy (reporter, True, extend_selection => True);
    check_caret_reveal_shutdown_and_destroy (reporter, False, horizontal => True, extend_selection => True);
  end test_caret_reveal_shutdown_and_destroy;

  procedure test_caret_reveal_utf8_and_segment_limit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String := Character'Val(16#F0#) & Character'Val(16#9F#) &
      Character'Val(16#98#) & Character'Val(16#80#);
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret, before : Caret_Snapshot;
    viewport, viewport_before : Viewport_Snapshot;
    width, published_width, old_residual, residual : Guiyom.Extent;
    pattern : constant String := "abcdef" & ASCII.LF & "A" & emoji & "B";
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Reference_Provider.set_content_line_heights (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (3, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then caret.valid and then caret.position = 12 and then
       caret.x = 3 and then caret.y = 0 and then caret.height = 5 and then viewport.first_line_start = 7,
       "Reveal must map UTF-16 hits to exact UTF-8 document positions and use the target line height.");
    destroy_editor (editor);
    Document.close (context);

    -- ASCII establishes a visual goal larger than a bounded emoji segment.
    -- A bounded complete row resolves the later target instead of clamping its first segment.
    declare
      first_line : constant String (1 .. Natural(TE_Tester.max_segment_bytes_for_test) - 8) := [others => 'x'];
      text : UString.Unbounded_String := UString.To_Unbounded_String (first_line & ASCII.LF);
    begin
      for index in 1 .. Natural(TE_Tester.max_segment_bytes_for_test) loop
        pragma Unreferenced (index);
        UString.Append (text, emoji);
      end loop;
      Document_Tester.open_synthetic
        (context, Document.Offset(UString.Length(text)), UString.To_String(text), False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 320, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (Guiyom.Coord(first_line'Length - 1), 0, result);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, old_residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then old_residual > 0, "Later-target fixture starts with measured nonzero placement.");
      capture (editor.all, viewport_before);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
      -- The committed caret request is the old publication even if admission
      -- races ahead; compare semantic geometry after the worker settles.
      wait_wheel_idle (session);
      capture_caret (editor.all, before);
      capture (editor.all, viewport);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then residual = old_residual and then viewport.published_generation > viewport_before.published_generation and then
         viewport.first_line_start = Document.Offset(first_line'Length + 1) and then before.valid and then
         before.position = Document.Offset(3 * first_line'Length + 1) and then before.x = 319,
         "A preferred x beyond the first segment resolves exact multibyte geometry in a bounded complete row.");
    end;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_caret_reveal_utf8_and_segment_limit;

  procedure test_staging_capacity_preserves_admitted_work
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    status : Document.Status;
    result : TE.Viewport_Status;
    before, after : Viewport_Snapshot;
    occupied, quarantined, presented : Natural := 0;
    faulted : Boolean;
    procedure cleanup is
    begin
      if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      subtype Loader is Viewport_Loader (editor, 0, 0);
      type Loader_Array is array (1 .. 10) of Loader;
      workers : Loader_Array;
    begin
      for attempt in 1 .. 2_000 loop
        exit when TE_Tester.captured_staging_count_for_test (editor.all) = 10;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.captured_staging_count_for_test (editor.all) = 10,
         "Ten concurrent admitted stages must reach bounded captured ownership outside LCBS.");
      capture (editor.all, before);
      editor.set_viewport_anchor (0, 0, result);
      capture (editor.all, after);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Resource_Limited and then after = before,
         "Saturated staging admission must reject before replacing any accepted request or publication.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      for worker of workers loop
        worker.await_result (result);
        if result = TE.Presented then presented := presented + 1; end if;
      end loop;
      TE_Tester.staging_owners_for_test (editor.all, occupied, quarantined, faulted);
      Clair.Test.Assertions.assert_true
        (reporter, presented = 1 and then occupied = 0 and then quarantined = 0 and then not faulted,
         "Only the newest admitted stage publishes, and every fixed slot becomes reusable.");
    exception
      when others => TE_Tester.resume_viewport_staging_for_test (editor.all); raise;
    end;
    cleanup;
    declare
      diagnostics : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.provider_references = 0 and then diagnostics.live_layouts = 0 and then
         diagnostics.create_successes = diagnostics.destroy_successes,
         "Saturation and concurrent supersession must release all provider/layout ownership.");
    end;
  exception
    when others => cleanup; raise;
  end test_staging_capacity_preserves_admitted_work;

  procedure run_selection_emitter_failure_probe
    (admitted_work : Boolean; compound_failure : Boolean := False) with No_Return;

  procedure run_selection_emitter_failure_probe
    (admitted_work : Boolean; compound_failure : Boolean := False) is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    identity : Guiyom.Window_Identity;
    context : Document.Context;
    editor : TE.Text_Editor_Access;
    status : Document.Status;
    result, admission : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    held : array (1 .. 10) of Boolean := [others => False];
    manual_count : constant Positive := (if admitted_work or else compound_failure then 9 else 10);
    index, occupied, quarantined, outstanding, credits, frames, waiting : Natural;
    pending, reserved, ready, emitting, failed, faulted : Boolean;
    raised, blocked, observed_failure : Boolean := False;
    snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    baseline, before_finalize, after_finalize : Reference_Provider.Diagnostic_Snapshot;

    procedure require (condition : Boolean; message : String) is
    begin
      if not condition then
        Ada.Text_IO.Put_Line ("Selection emitter probe failed: " & message);
        GNAT.OS_Lib.OS_Exit (1);
      end if;
    end require;

    procedure select_range (first, last : Guiyom.Text_Input.Offset) is
      transaction : Guiyom.Text_Input.Transaction;
    begin
      TE_Tester.input_authority_for_test
        (editor.all, transaction.expected_revision, transaction.activation_epoch);
      transaction.selection := (first, last);
      TE_Tester.apply_text_transaction_for_test(editor.all, transaction, text_status);
      require(text_status = Guiyom.Text_Input.Applied, "semantic selection is accepted");
    end select_range;

    procedure require_no_admission is
    begin
      Guiyom.Session.Tester.blocking_credit_counts_for_test
        (session, outstanding, credits, frames, waiting);
      require(outstanding = 0 and then credits = 0 and then frames = 0 and then waiting = 0,
        "all executor allocations and admission credits returned");
    end require_no_admission;

    procedure exercise_compound_failure is
      cancellations : aliased Blocking_Gate;
      state : Finalizer_State;
      item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
      work_status : Clair.Status.Code;
      accepted : Boolean := False;
      first_failure : Ada.Exceptions.Exception_Occurrence;
      failure_recorded : Boolean := False;
      references_before : constant Natural :=
        Guiyom.Widget.Tester.active_reference_count_for_test(editor.all);
    begin
      TE_Tester.set_selection_stage_pause_for_test
        (editor.all, False, False, False, submit => True);
      declare
        task first_submit;
        task body first_submit is
          transaction : Guiyom.Text_Input.Transaction;
          local_status : Guiyom.Text_Input.Status;
        begin
          TE_Tester.input_authority_for_test
            (editor.all, transaction.expected_revision, transaction.activation_epoch);
          transaction.selection := (1, 6);
          TE_Tester.apply_text_transaction_for_test(editor.all, transaction, local_status);
          state.finish(False);
        exception
          when failure : others =>
            Ada.Exceptions.Save_Occurrence(first_failure, failure);
            failure_recorded := True;
            state.finish(True);
        end first_submit;
      begin
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          exit when TE_Tester.selection_stage_paused_for_test(editor.all, submit => True)
            or else state.is_done;
          delay 0.001;
        end loop;
        require(not state.is_done and then
          TE_Tester.selection_stage_paused_for_test(editor.all, submit => True),
          "first request pauses after reserving its actual stage");
        TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
        require(occupied = 10 and then quarantined = 0 and then not faulted,
          "pre-admission request owns the tenth stage");
        select_range(0, 2);
        wait_wheel_idle(session);
        TE_Tester.pending_restage_for_test(editor.all, pending, admission);
        TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
        require(pending and then admission = TE.Pending and then not reserved and then
          not ready and then not emitting and then not failed,
          "newer accepted selection waits for the first request slot");
        Guiyom.Session.Tester.capture_window_registry_entry_for_test(session, identity, snapshot);
        require(snapshot.active_call_count = 1,
          "only the paused pre-admission request retains a Window lease");
        item := new Credit_Failure_Work'(cancellations => cancellations'Unchecked_Access);
        work_status := Guiyom.Session.Widget_Bridge.submit_blocking_work(session, item, accepted);
        require(work_status = Clair.Status.OK and then accepted and then item = null,
          "independent failing Work transfers to Session");
        wait_wheel_idle(session);
        require(cancellations.entered_count = 1 and then
          Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
          "one undrained prior failure will reject the initial submission");
        TE_Tester.fail_stage_emitter_for_test(editor.all);
        TE_Tester.set_selection_stage_pause_for_test
          (editor.all, False, False, False, submit => False);
        for attempt in 1 .. 5_000 loop
          pragma Unreferenced(attempt);
          exit when state.is_done;
          delay 0.001;
        end loop;
        require(state.is_done and then state.has_failed,
          "compound pre-admission failure returns without blocking");
      exception
        when others =>
          TE_Tester.set_selection_stage_pause_for_test
            (editor.all, False, False, False, submit => False);
          raise;
      end;
      require(failure_recorded and then
        Ada.Exceptions.Exception_Identity(first_failure) = Program_Error'Identity and then
        Ada.Exceptions.Exception_Message(first_failure) =
          "Guiyom.Session: previous blocking work item failed",
        "primary Session failure survives the later emitter cleanup failure");
      wait_wheel_idle(session);
      Guiyom.Session.Tester.capture_window_registry_entry_for_test(session, identity, snapshot);
      require(snapshot.state = Guiyom.Protocol.Window_Lifecycle.Live and then snapshot.active_call_count = 0,
        "independent cleanup releases the exact original Window lease");
      outstanding := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
      require(outstanding = 0 and then
        not Guiyom.Session.Tester.blocking_failure_pending_for_test(session) and then
        Guiyom.Session.Tester.blocking_work_is_accepting_for_test(session),
        "prior failure is consumed once without executor quarantine");
      require_no_admission;
      TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
      require(reserved and then failed and then not ready and then not emitting,
        "cleanup transfers the slot into the exact failed pending node");
      require(Guiyom.Widget.Tester.active_reference_count_for_test(editor.all) = references_before + 2,
        "only pending-seed and transferred-stage retains remain");
      require(cancellations.entered_count = 1, "independent failed Work cleanup is not repeated");
    end exercise_compound_failure;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources(True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize(session);
    window := Guiyom.Widget.Window.create
      (session'Unchecked_Access, (320, 128), "Selection emitter failure");
    identity := Guiyom.Widget.Window.Tester.identity_for_test(window);
    Document_Tester.open_synthetic
      (context, 7, "abc" & ASCII.LF & "def", False, status);
    require(status = Document.Success, "document opens");
    editor := TE.create(context);
    window.add_child(Guiyom.Widget.Widget_Access(editor));
    editor.bind_text_layout_factory(Reference_Provider.get_factory);
    editor.arrange((0, 0, 320, 128));
    editor.set_viewport_anchor(0, 0, result);
    require(result = TE.Presented, "baseline viewport publishes");
    editor.on_focus_in(null);
    wait_wheel_idle(session);
    baseline := Reference_Provider.diagnostics;
    for slot in 1 .. manual_count loop
      index := TE_Tester.reserve_staging_slot_for_test(editor.all);
      require(index = slot, "exact inline slot is reserved");
      held(slot) := True;
    end loop;

    if compound_failure then
      exercise_compound_failure;
    else
    if admitted_work then
      TE_Tester.pause_next_viewport_staging_for_test(editor.all);
      select_range(1, 6);
      require(TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all, timeout_secs => 5.0),
        "accepted Work reaches outside-LCBS pause");
      TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
      require(occupied = 10 and then quarantined = 0 and then not faulted,
        "accepted Work owns the tenth actual staging slot");
    end if;
    select_range(0, 2);
    TE_Tester.pending_restage_for_test(editor.all, pending, admission);
    TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
    require(pending and then admission = TE.Pending and then not reserved and then
      not ready and then not emitting and then not failed,
      "newest selection waits for actual staging capacity");
    TE_Tester.fail_stage_emitter_for_test(editor.all);

    if admitted_work then
      TE_Tester.resume_viewport_staging_for_test(editor.all);
      wait_wheel_idle(session);
      require(Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
        "known-settled failure publishes ordinary callback failure");
      begin
        outstanding := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
      exception when Program_Error => observed_failure := True; end;
      require(observed_failure, "ordinary callback failure is observed once");
      outstanding := Guiyom.Session.Tester.blocking_work_outstanding_for_test(session);
      require(outstanding = 0 and then not Guiyom.Session.Tester.blocking_failure_pending_for_test(session),
        "empty completion marker cannot repeat the failure");
      require(Guiyom.Session.Tester.blocking_work_is_accepting_for_test(session),
        "known-settled failure does not quarantine the executor");
    else
      held(1) := False;
      begin TE_Tester.release_staging_slot_for_test(editor.all, 1);
      exception when Program_Error => raised := True; end;
      require(raised, "direct emitter failure remains visible");
      wait_wheel_idle(session);
    end if;

    end if;
    require_no_admission;
    TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
    TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
    require(reserved and then not ready and then not emitting and then failed and then
      occupied = 10 and then quarantined = 0 and then not faulted,
      "terminal node retains its clean exact reservation");
    declare
      current : constant Reference_Provider.Diagnostic_Snapshot := Reference_Provider.diagnostics;
    begin
      require(current.live_layouts = baseline.live_layouts and then
        current.provider_references = baseline.provider_references,
        "completed Work releases temporary Layout and Provider ownership");
    end;
    for slot in held'Range loop
      if held(slot) then
        held(slot) := False;
        TE_Tester.release_staging_slot_for_test(editor.all, slot);
      end if;
    end loop;
    TE_Tester.selection_stage_for_test(editor.all, reserved, ready, emitting, failed);
    TE_Tester.staging_owners_for_test(editor.all, occupied, quarantined, faulted);
    require(reserved and then failed and then not emitting and then not ready and then
      occupied = 1 and then quarantined = 0 and then not faulted,
      "only the failed node reservation remains");
    require_no_admission;
    begin Guiyom.Widget.Window.destroy(window);
    exception when Program_Error => null; end;
    for attempt in 1 .. 32 loop
      pragma Unreferenced(attempt);
      Guiyom.Session.Tester.capture_window_registry_entry_for_test(session, identity, snapshot);
      exit when snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined;
      begin Guiyom.Session.Tester.process_maintenance_opportunity_for_test(session);
      exception when Program_Error => null; end;
    end loop;
    Guiyom.Session.Tester.capture_window_registry_entry_for_test(session, identity, snapshot);
    require(snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined and then snapshot.object_present,
      "original Window owns terminal emitter quarantine");
    before_finalize := Reference_Provider.diagnostics;
    begin Guiyom.Session.finalize(session);
    exception when Program_Error => blocked := True; end;
    after_finalize := Reference_Provider.diagnostics;
    require(blocked and then Guiyom.Session.Tester.runtime_lease_is_active_for_test(session) and then
      after_finalize.destroy_attempts = before_finalize.destroy_attempts and then
      after_finalize.release_attempts = before_finalize.release_attempts,
      "terminal ownership retains Runtime without destructive retry");
    GNAT.OS_Lib.OS_Exit(0);
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line("Selection emitter probe raised: " & Ada.Exceptions.Exception_Information(failure));
      GNAT.OS_Lib.OS_Exit(1);
  end run_selection_emitter_failure_probe;

  procedure run_staging_quarantine_probe
    (parked : Boolean; hidden_origin : Boolean := False;
     selection_emitter : Boolean := False; admitted_work : Boolean := False;
     compound_failure : Boolean := False) is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle;
    identity : Guiyom.Window_Identity;
    context : Document.Context;
    editor : TE.Text_Editor_Access;
    status : Document.Status;
    result : TE.Viewport_Status;
    snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    baseline, failed, after : Reference_Provider.Diagnostic_Snapshot;
    raised, blocked, faulted : Boolean := False;
    occupied, quarantined : Natural;
    accepted, idle : Boolean := False;
    procedure require (condition : Boolean; message : String) is
    begin
      if not condition then
        Ada.Text_IO.Put_Line ("Staging quarantine probe failed: " & message);
        GNAT.OS_Lib.OS_Exit (1);
      end if;
    end require;
  begin
    if selection_emitter then
      run_selection_emitter_failure_probe(admitted_work, compound_failure);
    end if;
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    window := Guiyom.Widget.Window.create (session'Unchecked_Access, (320, 96), "Terminal staging quarantine");
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    Document_Tester.open_synthetic
      (context, (if hidden_origin then 7 else 3),
       (if hidden_origin then "abc" & ASCII.LF & "abc" else "abc"), False, status);
    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.bind_text_layout_factory (Reference_Provider.get_factory);
    editor.arrange ((0, 0, 320, 1));
    editor.set_viewport_anchor (0, 0, result);
    require (result = TE.Presented, "baseline viewport");
    if hidden_origin then
      editor.place_caret_at (2, 0, result);
      editor.move_viewport_lines (1, result);
      require (result = TE.Presented, "hidden origin viewport");
    end if;
    baseline := Reference_Provider.diagnostics;
    Reference_Provider.fail_destroy_on (baseline.destroy_attempts + 1);
    if hidden_origin then
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
      require (accepted, "hidden origin admission");
      for attempt in 1 .. 5_000 loop
        idle := Guiyom.Session.Tester.blocking_work_is_idle_for_test (session);
        exit when idle;
        delay 0.001;
      end loop;
      require (idle, "faulted origin work drains");
      begin
        Guiyom.Widget.Window.destroy (window);
      exception
        when Program_Error => null;
      end;
    elsif parked then
      TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      declare
        state : Finalizer_State;
        task worker;
        task body worker is
        begin
          editor.set_viewport_anchor (0, 0, result);
          state.finish (False);
        exception
          when others => state.finish (True);
        end worker;
      begin
        require (TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all), "outside-LCBS pause");
        Guiyom.Widget.Window.destroy (window);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
        require (snapshot.cleanup_waiting, "exact Window wait registration");
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        for attempt in 1 .. 2_000 loop
          exit when state.is_done;
          delay 0.001;
        end loop;
        require (state.is_done and then state.has_failed, "destruction fault after parking");
      exception
        when others => GNAT.OS_Lib.OS_Exit (1);
      end;
      for attempt in 1 .. 32 loop
        begin
          Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
        exception
          when Program_Error => null;
        end;
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
        exit when snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined;
      end loop;
    else
      begin
        editor.set_viewport_anchor (0, 0, result);
      exception
        when Program_Error => raised := True;
      end;
      require (raised, "core failure propagation");
      begin
        Guiyom.Widget.Window.destroy (window);
      exception
        when Program_Error => null;
      end;
    end if;
    failed := Reference_Provider.diagnostics;
    Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
    TE_Tester.staging_owners_for_test (editor.all, occupied, quarantined, faulted);
    require
      (snapshot.state = Guiyom.Protocol.Window_Lifecycle.Quarantined and then
       snapshot.object_present and then occupied = 1 and then quarantined = 1 and then faulted,
       "terminal Registry and exact Widget ownership");
    begin
      Guiyom.Session.finalize (session);
    exception
      when Program_Error => blocked := True;
    end;
    after := Reference_Provider.diagnostics;
    require
      (blocked and then Guiyom.Session.Tester.runtime_lease_is_active_for_test (session) and then
       failed.destroy_attempts = baseline.destroy_attempts + 1 and then
       after.destroy_attempts = failed.destroy_attempts and then
       after.release_attempts = failed.release_attempts and then
       after.live_layouts = 1 and then after.provider_references > 0,
       "quarantine must retain Runtime/layout/provider without any destructive retry");
    -- Terminal uncertainty is intentionally unrecoverable. Process isolation
    -- verifies it without weakening production teardown or leaking into suites.
    GNAT.OS_Lib.OS_Exit (0);
  exception
    when failure : others =>
      Ada.Text_IO.Put_Line ("Staging quarantine probe raised: " & Ada.Exceptions.Exception_Information(failure));
      GNAT.OS_Lib.OS_Exit (1);
  end run_staging_quarantine_probe;

  procedure test_window_staging_terminal_quarantine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (parked : Boolean; hidden_origin : Boolean := False;
       selection_emitter : Boolean := False; admitted_work : Boolean := False;
       compound_failure : Boolean := False) is
      arguments : GNAT.OS_Lib.Argument_List (1 .. 2) :=
        [new String'("--staging-quarantine-probe"), new String'(if selection_emitter then
          (if compound_failure then "selection-compound"
           elsif admitted_work then "selection-work" else "selection-emitter")
          elsif hidden_origin then "origin" elsif parked then "parked" else "direct")];
      exit_code : Integer;
    begin
      exit_code := GNAT.OS_Lib.Spawn (Ada.Command_Line.Command_Name, arguments);
      for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
      Clair.Test.Assertions.assert_true
        (reporter, exit_code = 0, "A process-isolated Window staging fault must retain terminal ownership and Runtime.");
    exception
      when others =>
        for argument of arguments loop GNAT.OS_Lib.Free (argument); end loop;
        raise;
    end check;
  begin
    check (False);
    check (True);
    check (False, hidden_origin => True);
    check (False, selection_emitter => True);
    check (False, selection_emitter => True, admitted_work => True);
    check (False, selection_emitter => True, compound_failure => True);
  end test_window_staging_terminal_quarantine;

  procedure test_window_cleanup_waits_for_staging
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (nested, shutdown : Boolean; reparent : Boolean := False) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      retained : Guiyom.Widget.Widget_Access := null;
      container : Guiyom.Widget.Widget_Access := null;
      parent_finalized : aliased Natural := 0;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      replacement : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
      identity : Guiyom.Window_Identity;
      status : Document.Status;
      result, caret_result : TE.Viewport_Status;
      snapshot, after : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
      occupied, quarantined : Natural;
      faulted, blocked : Boolean := False;
      procedure cleanup is
      begin
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_viewport_staging_for_test (editor.all);
        end if;
        if not replacement.is_null then Guiyom.Widget.Window.destroy (replacement); end if;
        if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
        if retained /= null then
          Guiyom.Widget.release_live (retained);
          retained := null;
        end if;
        editor := null;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        Document.close (context);
      end cleanup;
    begin
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      window := Guiyom.Widget.Window.create
        (session'Unchecked_Access, (320, 96), "Text Editor staging teardown");
      identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
      Document_Tester.open_synthetic (context, 3, "abc", False, status);
      editor := TE.create (context);
      if nested then
        container := Guiyom.Widget.Tester.create_probe (parent_finalized'Unchecked_Access);
        window.add_child (container);
        container.add_child (Guiyom.Widget.Widget_Access(editor));
      else
        window.add_child (Guiyom.Widget.Widget_Access(editor));
      end if;
      editor.arrange ((0, 0, 320, 32));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (0, 0, result);
      retained := Guiyom.Widget.Widget_Access(editor);
      if not Guiyom.Widget.retain_live (retained) then
        raise Program_Error with "Window staging fixture could not retain editor";
      end if;
      TE_Tester.pause_next_viewport_staging_for_test (editor.all);
      TE_Tester.pause_next_caret_staging_for_test (editor.all);
      declare
        viewport_task : Viewport_Loader (editor, 0, 0);
        caret_task : Caret_Loader (editor, 1, 0);
      begin
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all) and then
           TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
           "Window teardown must observe two admitted outside-LCBS stages.");
        TE_Tester.staging_owners_for_test (editor.all, occupied, quarantined, faulted);
        Clair.Test.Assertions.assert_true
          (reporter, occupied = 2 and then quarantined = 0 and then not faulted,
           "Each concurrent stage must have one bounded owner.");
        if reparent then
          replacement := Guiyom.Widget.Window.create
            (session'Unchecked_Access, (320, 96), "Reparented staging teardown");
          replacement.add_child
            (if nested then container else Guiyom.Widget.Widget_Access(editor));
          Guiyom.Widget.Window.destroy (window);
          window := replacement;
          replacement := Guiyom.Widget.Window.NULL_HANDLE;
          identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
        end if;
        Guiyom.Widget.Window.destroy (window);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
        Clair.Test.Assertions.assert_true
          (reporter, snapshot.cleanup_waiting and then not snapshot.cleanup_work_queued and then
           snapshot.retirement_retain_owned and then
           not Guiyom.Session.Tester.cleanup_rearm_required_for_test (session),
           "Window teardown must park exact child ownership without repeatedly rearming maintenance.");
        Guiyom.Session.Tester.notify_cleanup_progress_for_test
          (session, identity, snapshot.cleanup_claim_id + 1);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, after);
        Clair.Test.Assertions.assert_true
          (reporter, after.cleanup_waiting and then after.cleanup_claim_id = snapshot.cleanup_claim_id,
           "A stale claim cannot wake the parked Window.");
        if shutdown then
          begin
            Guiyom.Session.finalize (session);
          exception
            when Program_Error => blocked := True;
          end;
          Clair.Test.Assertions.assert_true
            (reporter, blocked and then Guiyom.Session.Tester.runtime_lease_is_active_for_test (session),
             "Shutdown must retain Runtime while a detached child still owns active staging.");
        end if;
        TE_Tester.resume_caret_staging_for_test (editor.all);
        caret_task.await_result (caret_result);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, after);
        Clair.Test.Assertions.assert_true
          (reporter, caret_result = TE.Closed and then after.cleanup_waiting and then
           not Guiyom.Session.Tester.cleanup_rearm_required_for_test (session),
           "Settling one of two stages must not wake teardown prematurely.");
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        viewport_task.await_result (result);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, after);
        Clair.Test.Assertions.assert_true
          (reporter, result = TE.Closed and then not after.cleanup_waiting and then after.cleanup_work_queued,
           "Last-stage settlement must make the same cleanup obligation runnable.");
        Guiyom.Session.Tester.notify_cleanup_progress_for_test
          (session, identity, snapshot.cleanup_claim_id);
        Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
        Clair.Test.Assertions.assert_true
          (reporter, snapshot.cleanup_work_queued and then snapshot.cleanup_claim_id = after.cleanup_claim_id,
           "Duplicate notification must not create a second cleanup obligation.");
      exception
        when others =>
          TE_Tester.resume_caret_staging_for_test (editor.all);
          TE_Tester.resume_viewport_staging_for_test (editor.all);
          raise;
      end;
      cleanup;
      Clair.Test.Assertions.assert_true
        (reporter, not nested or else parent_finalized = 1,
         "Nested pending teardown must preserve and finalize the exact detached parent once.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (False, False);
    check (True, False);
    check (True, True);
    check (True, False, True);
  end test_window_cleanup_waits_for_staging;

  procedure test_window_cleanup_early_stage_notification
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    retained : Guiyom.Widget.Widget_Access := null;
    identity : Guiyom.Window_Identity;
    status : Document.Status;
    result : TE.Viewport_Status;
    snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    procedure cleanup is
    begin
      Guiyom.Session.Tester.resume_cleanup_wait_for_test (session);
      if editor /= null then TE_Tester.resume_viewport_staging_for_test (editor.all); end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if retained /= null then Guiyom.Widget.release_live (retained); retained := null; end if;
      editor := null;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      Document.close (context);
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create (session'Unchecked_Access, (320, 96), "Early staging notification");
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    Document_Tester.open_synthetic (context, 3, "abc", False, status);
    editor := TE.create (context);
    window.add_child (Guiyom.Widget.Widget_Access(editor));
    editor.arrange ((0, 0, 320, 32));
    editor.set_viewport_anchor (0, 0, result);
    retained := Guiyom.Widget.Widget_Access(editor);
    if not Guiyom.Widget.retain_live (retained) then raise Program_Error; end if;
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    Guiyom.Session.Tester.pause_next_cleanup_wait_for_test (session);
    declare
      loader : Viewport_Loader (editor, 0, 0);
      state : Finalizer_State;
      task closer is
        entry start;
      end closer;
      task body closer is
      begin
        select
          accept start;
        or
          terminate;
        end select;
        Guiyom.Widget.Window.destroy (window);
        state.finish (False);
      exception
        when others => state.finish (True);
      end closer;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test (editor.all),
         "Early notification fixture must stage outside LCBS.");
      closer.start;
      Clair.Test.Assertions.assert_true
        (reporter, Guiyom.Session.Tester.wait_for_cleanup_wait_pause_for_test (session),
         "Cleanup must pause after registering the waiter and before parking its claim.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
      Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Closed and then snapshot.cleanup_in_progress and then
         snapshot.cleanup_progress_notified and then not snapshot.cleanup_waiting,
         "An early completion must latch on the executing claim before parking.");
      Guiyom.Session.Tester.resume_cleanup_wait_for_test (session);
      for attempt in 1 .. 2_000 loop
        exit when state.is_done;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, state.is_done and then not state.has_failed,
         "An early completion must allow the cleanup caller to return.");
      Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
      Clair.Test.Assertions.assert_true
        (reporter, not snapshot.cleanup_waiting and then
         (snapshot.cleanup_work_queued or else not snapshot.object_present),
         "The early latch must leave cleanup runnable or already completed by the caller's remaining budget.");
    exception
      when others =>
        TE_Tester.resume_viewport_staging_for_test (editor.all);
        Guiyom.Session.Tester.resume_cleanup_wait_for_test (session);
        raise;
    end;
    cleanup;
  exception
    when others => cleanup; raise;
  end test_window_cleanup_early_stage_notification;

  procedure test_window_cleanup_busy_finalizer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized, claimed : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    widget : Guiyom.Widget.Widget_Access := null;
    identity : Guiyom.Window_Identity;
    finalized : aliased Natural := 0;
    snapshot : Guiyom.Session.Tester.Window_Registry_Entry_Snapshot;
    procedure cleanup is
    begin
      if claimed then Guiyom.Widget.Tester.release_finalizer_for_test (widget.all); claimed := False; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      widget := null;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create (session'Unchecked_Access, (320, 96), "Busy child finalizer");
    identity := Guiyom.Widget.Window.Tester.identity_for_test (window);
    widget := Guiyom.Widget.Tester.create_probe (finalized'Unchecked_Access);
    window.add_child (widget);
    claimed := Guiyom.Widget.Tester.claim_finalizer_for_test (widget.all);
    Guiyom.Widget.Window.destroy (window);
    Guiyom.Session.Tester.capture_window_registry_entry_for_test (session, identity, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, claimed and then not snapshot.cleanup_waiting and then snapshot.cleanup_work_queued,
       "An independently claimed finalizer has no progress waiter and must retain retryable child ownership.");
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, finalized = 1, "A retried Window close must finalize the formerly busy child exactly once.");
  exception
    when others => cleanup; raise;
  end test_window_cleanup_busy_finalizer;

  procedure test_staging_cleanup_quarantine
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Failure_Kind is (Destroy_Status, Destroy_Storage, Release_Status, Release_Storage, Compute_And_Destroy);
    procedure check (caret_path : Boolean; kind : Failure_Kind) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      widget : Guiyom.Widget.Widget_Access := null;
      status : Document.Status;
      result : TE.Viewport_Status;
      before, after : Viewport_Snapshot;
      diagnostics, failed_diagnostics : Reference_Provider.Diagnostic_Snapshot;
      raised, storage_raised, admission_rejected, finalize_rejected : Boolean := False;
      occupied, quarantined : Natural;
      faulted : Boolean;
      primary_message : UString.Unbounded_String;
      procedure cleanup is
      begin
        Reference_Provider.fail_destroy_on (0);
        Reference_Provider.fail_release_on (0);
        Reference_Provider.fail_compute_on (0);
        if editor /= null then TE_Tester.repair_staging_for_test (editor.all); end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Document_Tester.open_synthetic (context, 3, "abc", False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((x => 0, y => 0, width => 320, height => 1));
      if caret_path then
        editor.set_viewport_anchor (0, 0, result);
        editor.place_caret_at (0, 0, result);
      end if;
      capture (editor.all, before);
      diagnostics := Reference_Provider.diagnostics;
      if kind = Release_Status or else kind = Release_Storage then
        Reference_Provider.fail_release_on
          (diagnostics.release_attempts + (if caret_path then 2 else 1), kind = Release_Storage);
      else
        Reference_Provider.fail_destroy_on (diagnostics.destroy_attempts + 1, kind = Destroy_Storage);
        if kind = Compute_And_Destroy then
          Reference_Provider.fail_compute_on (diagnostics.compute_attempts + 1);
        end if;
      end if;
      begin
        if caret_path then editor.place_caret_at (1, 0, result);
        else editor.set_viewport_anchor (0, 0, result); end if;
      exception
        when failure : others =>
          raised := True;
          storage_raised := Ada.Exceptions.Exception_Identity(failure) = Storage_Error'Identity;
          primary_message := UString.To_Unbounded_String (Ada.Exceptions.Exception_Message(failure));
      end;
      failed_diagnostics := Reference_Provider.diagnostics;
      TE_Tester.staging_owners_for_test (editor.all, occupied, quarantined, faulted);
      Clair.Test.Assertions.assert_true
        (reporter, raised and then faulted and then occupied = 1 and then quarantined = 1 and then
         failed_diagnostics.destroy_attempts = diagnostics.destroy_attempts + 1 and then
         failed_diagnostics.provider_references > 0 and then
         storage_raised = (kind = Destroy_Storage or else kind = Release_Storage),
         "Destructive failure must retain one exact owner and supplying lifetime without retry or reclassification.");
      if kind = Compute_And_Destroy then
        Clair.Test.Assertions.assert_true
          (reporter, UString.To_String(primary_message) = "reference text layout injected compute failure",
           "Cleanup failure must preserve the original shaping exception.");
      end if;
      capture (editor.all, after);
      if kind = Release_Status or else kind = Release_Storage then
        Clair.Test.Assertions.assert_true
          (reporter, after.published_generation /= 0 and then failed_diagnostics.live_layouts = 0,
           "Provider cleanup failure after commit must retain its lease without pretending viewport publication rolled back.");
      else
        Clair.Test.Assertions.assert_true
          (reporter, after.published_generation = before.published_generation and then
           failed_diagnostics.live_layouts = 1 and then
           failed_diagnostics.destroy_successes = diagnostics.destroy_successes,
           "Uncertain layout destruction must preserve the exact layout and prior viewport publication.");
      end if;
      begin
        editor.set_viewport_anchor (0, 0, result);
      exception
        when Program_Error => admission_rejected := True;
      end;
      widget := Guiyom.Widget.Widget_Access(editor);
      begin
        Guiyom.Widget.destroy (widget);
      exception
        when Program_Error => finalize_rejected := True;
      end;
      diagnostics := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, admission_rejected and then finalize_rejected and then widget /= null and then
         diagnostics.destroy_attempts = failed_diagnostics.destroy_attempts and then
         diagnostics.release_attempts = failed_diagnostics.release_attempts,
         "Quarantine must close incompatible admission and finalization without replaying destructive cleanup.");
      cleanup;
      diagnostics := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, diagnostics.live_layouts = 0 and then diagnostics.provider_references = 0 and then
         diagnostics.create_successes = diagnostics.destroy_successes and then
         diagnostics.paragraph_resource_creates = diagnostics.paragraph_resource_releases,
         "Explicit fixture repair of non-consuming failures must release every retained dependency exactly once.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Destroy_Status .. Compute_And_Destroy loop
      check (False, kind);
      check (True, kind);
    end loop;
  end test_staging_cleanup_quarantine;

  procedure test_vertical_goal_authority
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Case_Kind is
      (Failed_Shaping, Same_Position_Pointer, Horizontal_Edge, Focus_Change, Theme_Change,
       Factory_Change, Scale_Change, Document_Change, Selection_Change,
       Wheel_Change, Height_Change, Exhausted_Revision, Stale_Publication);
    procedure check (kind : Case_Kind) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      root : Guiyom.Widget.Widget_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted, failed, valid, current : Boolean := False;
      x : Guiyom.Coord;
      before, after : Caret_Snapshot;
      transaction : Guiyom.Text_Input.Transaction;
      text_status : Guiyom.Text_Input.Status;
      pattern : constant String :=
        (if kind = Horizontal_Edge then "abcdef" & ASCII.LF & "x"
         else "abcdef" & ASCII.LF & "x" & ASCII.LF & "abcdef");
      procedure cleanup is
      begin
        Reference_Provider.fail_compute_on (0);
        if editor /= null then
          TE_Tester.resume_caret_staging_for_test (editor.all);
        end if;
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        if root /= null then
          Guiyom.Widget.destroy (root);
          editor := null;
        else
          destroy_editor (editor);
        end if;
        Document.close (context);
      end cleanup;
      procedure assert_goal (expected_valid, expected_current : Boolean; message : String) is
      begin
        TE_Tester.vertical_goal_for_test (editor.all, valid, current, x);
        Clair.Test.Assertions.assert_true
          (reporter, valid = expected_valid and then current = expected_current and then
           (not expected_valid or else x = 5), message & " [" & Case_Kind'Image(kind) & "]");
      end assert_goal;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (scales => (display_scale => Guiyom.UNIT_SCALE,
                    text_scale_factor => Guiyom.UNIT_SCALE, font_scale => Guiyom.UNIT_SCALE));
      root.all.bind_text_layout_factory (Reference_Provider.get_factory);
      editor := TE.create (context);
      root.all.add_child (Guiyom.Widget.Widget_Access(editor));
      editor.arrange ((x => 0, y => 0, width => 320, height => 3));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (5, 0, result);
      editor.on_focus_in (null);
      if kind = Exhausted_Revision then
        TE_Tester.set_input_revision_for_test (editor.all, Guiyom.Text_Input.Revision'Last - 1);
      end if;
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
      wait_wheel_idle (session);
      capture_caret (editor.all, before);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then before.valid and then before.position = 8,
         "The authority fixture must publish the short-line caret.");
      assert_goal (True, True, "The first vertical move must own the original visual x.");
      case kind is
        when Failed_Shaping =>
          Reference_Provider.fail_compute_on (Reference_Provider.diagnostics.compute_attempts + 1);
          begin
            editor.place_caret_at (0, 1, result);
          exception
            when Program_Error => failed := True;
          end;
          Reference_Provider.fail_compute_on (0);
          capture_caret (editor.all, after);
          after.request_generation := before.request_generation;
          Clair.Test.Assertions.assert_true
            (reporter, failed and then after = before,
             "Failed pointer shaping must preserve the previously published caret.");
          assert_goal (True, True, "Failed shaping must preserve vertical intent.");
        when Same_Position_Pointer =>
          editor.place_caret_at (1, 1, result);
          Clair.Test.Assertions.assert_true (reporter, result = TE.Presented, "Same-position pointer refresh must publish.");
          assert_goal (False, False, "Even same-selection pointer placement must reset vertical intent.");
        when Horizontal_Edge =>
          accepted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
          wait_wheel_idle (session);
          capture_caret (editor.all, after);
          after.request_generation := before.request_generation;
          Clair.Test.Assertions.assert_true
            (reporter, after = before, "Unavailable horizontal movement must leave the published caret intact.");
          assert_goal (True, True, "Unavailable horizontal movement must preserve vertical intent.");
          accepted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Up);
          wait_wheel_idle (session);
          capture_caret (editor.all, after);
          Clair.Test.Assertions.assert_true
            (reporter, accepted and then after.position = 5 and then after.x = 5,
             "Vertical movement after a rejected horizontal edge must restore the preferred column.");
        when Focus_Change =>
          editor.on_focus_out (null);
          editor.on_focus_in (null);
          assert_goal (False, False, "Focus retirement must clear vertical intent.");
        when Theme_Change =>
          TE_Tester.invalidate_theme_for_test (editor.all);
          assert_goal (False, False, "Theme invalidation must clear visual intent.");
        when Factory_Change =>
          root.all.bind_text_layout_factory (null);
          assert_goal (False, False, "Factory replacement must clear visual intent.");
        when Scale_Change =>
          Guiyom.Widget.Tester.set_root_scales_for_test
            (root, (display_scale => Guiyom.UNIT_SCALE, text_scale_factor => (3, 2), font_scale => (3, 2)));
          assert_goal (True, False, "Changed text scale must make saved visual intent incompatible.");
        when Document_Change =>
          Document.replace_range (context, Document.INITIAL_REVISION, 0, 0, "z", status);
          Clair.Test.Assertions.assert_true (reporter, status = Document.Success, "Document mutation must commit.");
          assert_goal (True, False, "A changed document revision must reject saved intent.");
        when Selection_Change =>
          stage_input_window_for_test (session, editor.all, 8, 8);
          TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
          transaction.selection := (anchor_offset => 7, focus_offset => 8);
          TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
          Clair.Test.Assertions.assert_true (reporter, text_status = Guiyom.Text_Input.Applied, "Selection transaction must commit.");
          assert_goal (False, False, "Committed selection transactions must retire vertical intent.");
        when Wheel_Change =>
          accepted := TE_Tester.request_wheel_async_for_test (editor.all, session'Unchecked_Access, 1);
          wait_wheel_idle (session);
          capture_caret (editor.all, after);
          Clair.Test.Assertions.assert_true
            (reporter, accepted and then not after.valid,
             "Wheel publication must invalidate derived caret geometry.");
          assert_goal (True, True, "Wheel viewport replacement must preserve semantic vertical intent.");
        when Height_Change =>
          editor.arrange ((x => 0, y => 0, width => 320, height => 2));
          editor.set_viewport_anchor (0, 0, result);
          capture_caret (editor.all, after);
          Clair.Test.Assertions.assert_true
            (reporter, result = TE.Presented and then not after.valid,
             "Height restaging must invalidate derived caret geometry.");
          assert_goal (True, True, "Viewport height changes must preserve vertical intent.");
        when Exhausted_Revision =>
          accepted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
          wait_wheel_idle (session);
          capture_caret (editor.all, after);
          after.request_generation := before.request_generation;
          Clair.Test.Assertions.assert_true
            (reporter, accepted and then after = before, "Exhausted changed-selection publication must preserve the caret.");
          assert_goal (True, True, "Revision exhaustion must preserve the prior vertical goal.");
          editor.place_caret_at (1, 1, result);
          Clair.Test.Assertions.assert_true (reporter, result = TE.Presented, "Same-selection refresh remains valid at exhaustion.");
          assert_goal (False, False, "Successful pointer refresh at exhaustion must reset the goal.");
        when Stale_Publication =>
          TE_Tester.pause_next_caret_staging_for_test (editor.all);
          accepted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Down);
          Clair.Test.Assertions.assert_true
            (reporter, accepted and then TE_Tester.wait_for_caret_staging_pause_for_test (editor.all),
             "Stale-goal fixture must pause outside LCBS.");
          editor.on_focus_out (null);
          editor.on_focus_in (null);
          TE_Tester.resume_caret_staging_for_test (editor.all);
          wait_wheel_idle (session);
          assert_goal (False, False, "Stale vertical work must not revive a retired goal.");
      end case;
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    for kind in Case_Kind loop
      check (kind);
    end loop;
  end test_vertical_goal_authority;

  procedure test_vertical_caret_keeps_preferred_x
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    caret : Caret_Snapshot;
    pattern : constant String := "abcdef" & ASCII.LF & "x" & ASCII.LF & "abcdef";
    procedure cleanup is
    begin
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure press
      (key : Guiyom.Events.Standard_Key; position : Document.Offset;
       x, y : Guiyom.Coord; message : String)
    is
      accepted : Boolean;
    begin
      accepted := TE_Tester.request_caret_key_async_for_test (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = position and then
         caret.x = x and then caret.y = y and then
         caret.request_generation = caret.published_generation, message);
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((x => 0, y => 0, width => 320, height => 3));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (5, 0, result);
    editor.on_focus_in (null);
    press (Guiyom.Events.Standard_Down, 8, 1, 1, "Down must clamp geometry to the short line.");
    press (Guiyom.Events.Standard_Up, 5, 5, 0, "Direction reversal through a short line must restore the preferred x.");
    press (Guiyom.Events.Standard_Down, 8, 1, 1, "Returning to the short line must preserve vertical intent.");
    press (Guiyom.Events.Standard_Down, 14, 5, 2, "Long-short-long movement must recover the original visual column.");
    press (Guiyom.Events.Standard_Up, 8, 1, 1, "Up must clamp geometry while retaining the preferred x.");
    press (Guiyom.Events.Standard_Up, 5, 5, 0, "Up through a short line must recover the original column.");

    press (Guiyom.Events.Standard_Left, 4, 4, 0, "Horizontal movement must establish its own caret position.");
    press (Guiyom.Events.Standard_Down, 8, 1, 1, "Vertical movement after Left must use the new horizontal column.");
    press (Guiyom.Events.Standard_Down, 13, 4, 2, "A successful Left must replace the previous vertical goal.");
    editor.place_caret_at (4, 0, result);
    press (Guiyom.Events.Standard_Right, 5, 5, 0, "Right must establish its own caret position.");
    press (Guiyom.Events.Standard_Down, 8, 1, 1, "Vertical movement after Right must use the new horizontal column.");
    press (Guiyom.Events.Standard_Down, 14, 5, 2, "A successful Right must replace the previous vertical goal.");
    editor.place_caret_at (0, 1, result);
    press (Guiyom.Events.Standard_Down, 9, 0, 2, "A successful pointer placement must replace the vertical goal.");
    press (Guiyom.Events.Standard_Up, 7, 0, 1, "Pointer-established x must survive direction changes.");
    press (Guiyom.Events.Standard_Up, 0, 0, 0, "Pointer-established x must remain stable through the short line.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_vertical_caret_keeps_preferred_x;

  procedure test_later_segment_navigation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret : Caret_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
    prefix : constant String := [1 .. stride => 'a'];
    pattern : constant String :=
      prefix & "bc" & ASCII.LF & "x" & ASCII.LF & ASCII.LF &
      prefix & "de";
    width, published_width, residual : Guiyom.Extent;
    paragraph_count : Natural := 0;
    goal_valid, goal_current : Boolean;
    goal_x : Guiyom.Coord;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    before_draw : Reference_Provider.Diagnostic_Snapshot;

    procedure cleanup is
    begin
      Reference_Provider.fail_compute_on (0);
      Guiyom.Render_Commands.clear (batch);
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;

    procedure press
      (key : Guiyom.Events.Standard_Key;
       position : Document.Offset;
       x, y : Guiyom.Coord;
       expected_h : Guiyom.Extent)
    is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then
         caret.position = position and then caret.x = x and then
         caret.y = y and then residual = expected_h,
         "Later-segment navigation preserves exact scalar and row geometry.");
      if key in Guiyom.Events.Standard_Up | Guiyom.Events.Standard_Down then
        TE_Tester.vertical_goal_for_test
          (editor.all, goal_valid, goal_current, goal_x);
        Clair.Test.Assertions.assert_true
          (reporter, goal_valid and then goal_current and then
           goal_x = Guiyom.Coord(stride + 1),
           "Short and empty rows preserve the unscrolled vertical goal.");
      end if;
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 4));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (Guiyom.Coord(stride), 0, result);
    editor.on_focus_in (null);
    press (Guiyom.Events.Standard_Right, Document.Offset(stride + 1),
           7, 0, Guiyom.Extent(stride - 6));

    -- Draw must retain even the completely offscreen and zero-width cells.
    before_draw := Reference_Provider.diagnostics;
    Document_Tester.set_fail_reads_for_test (context, True);
    Reference_Provider.fail_compute_on (before_draw.compute_attempts + 1);
    editor.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Paragraph then
        paragraph_count := paragraph_count + 1;
        Clair.Test.Assertions.assert_true
          (reporter,
           command.para_x =
             (if paragraph_count in 2 | 6 then 6
              else -Guiyom.Coord(residual)) and then
           command.para_y =
             (if paragraph_count <= 2 then 0
              elsif paragraph_count = 3 then 1
              elsif paragraph_count = 4 then 2 else 3),
           "Every complete-row paragraph uses its measured common origin.");
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, paragraph_count = 6 and then
       Reference_Provider.diagnostics.compute_attempts =
         before_draw.compute_attempts,
       "Drawing retains all cells without source reads or fresh shaping.");
    Document_Tester.set_fail_reads_for_test (context, False);
    Reference_Provider.fail_compute_on (0);
    Guiyom.Render_Commands.clear (batch);

    press (Guiyom.Events.Standard_Left, Document.Offset(stride),
           6, 0, Guiyom.Extent(stride - 6));
    Clair.Test.Assertions.assert_true
      (reporter, caret.affinity = Guiyom.Text_Layout.Downstream,
       "Left onto a later paragraph start keeps downstream seam affinity.");
    press (Guiyom.Events.Standard_Left, Document.Offset(stride - 1),
           5, 0, Guiyom.Extent(stride - 6));
    press (Guiyom.Events.Standard_Right, Document.Offset(stride),
           6, 0, Guiyom.Extent(stride - 6));
    Clair.Test.Assertions.assert_true
      (reporter, caret.affinity = Guiyom.Text_Layout.Upstream,
       "Right onto a preceding paragraph end keeps upstream seam affinity.");
    press (Guiyom.Events.Standard_Right, Document.Offset(stride + 1),
           7, 0, Guiyom.Extent(stride - 6));
    press (Guiyom.Events.Standard_Down, Document.Offset(stride + 4),
           0, 1, 1);
    press (Guiyom.Events.Standard_Down, Document.Offset(stride + 5),
           0, 2, 0);
    press (Guiyom.Events.Standard_Down, Document.Offset(2 * stride + 7),
           7, 3, Guiyom.Extent(stride - 6));
    press (Guiyom.Events.Standard_Up, Document.Offset(stride + 5),
           0, 2, 0);
    press (Guiyom.Events.Standard_Up, Document.Offset(stride + 4),
           1, 1, 0);
    press (Guiyom.Events.Standard_Up, Document.Offset(stride + 1),
           7, 0, Guiyom.Extent(stride - 6));

    editor.place_caret_at (6, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then
       caret.position = Document.Offset(stride) and then caret.x = 6 and then
       caret.affinity = Guiyom.Text_Layout.Downstream,
       "The half-open pointer seam belongs to the following positive cell.");
    editor.place_caret_at (5, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then
       caret.position = Document.Offset(stride - 1) and then caret.x = 5,
       "Pointer input before the seam selects the preceding cell.");
    editor.place_caret_at (7, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access,
       Guiyom.Events.Standard_Right, True);
    wait_wheel_idle (session);
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then text_status = Guiyom.Text_Input.Applied
       and then snapshot.selection =
         (Document.Offset(stride + 1), Document.Offset(stride + 2)),
       "Shift movement in a later cell retains its exact semantic anchor.");

    -- Pointer placement never pans; keyboard reveal can then reach H=0.
    TE_Tester.horizontal_state_for_test
      (editor.all, width, published_width, residual);
    editor.place_caret_at (-Guiyom.Coord(residual), 0, result);
    press (Guiyom.Events.Standard_Right, 1, 0, 0, 1);
    press (Guiyom.Events.Standard_Left, 0, 0, 0, 0);
    press (Guiyom.Events.Standard_Right, 1, 1, 0, 0);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, paragraph_command_count (batch) = 4,
       "A successful H=0 keyboard reveal exits to the prefix representation.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_later_segment_navigation;

  procedure test_zero_width_middle_cell
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
    text : constant String := String'(1 .. stride => 'a') &
      String'(1 .. stride => 'b') & "cc";
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    caret : Caret_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    count : Natural := 0;
    counts : Reference_Provider.Diagnostic_Snapshot;

    procedure cleanup is
    begin
      Reference_Provider.fail_compute_on (0);
      Guiyom.Render_Commands.clear (batch);
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;

    procedure press
      (key      : Guiyom.Events.Standard_Key;
       position : Document.Offset;
       affinity : Guiyom.Text_Layout.Text_Affinity)
    is
      accepted : Boolean;
    begin
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then
         caret.position = position and then caret.affinity = affinity and then
         caret.x = 7,
         "Zero-width text stays reachable with exact seam affinity.");
    end press;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Reference_Provider.set_content_geometry
      (Reference_Provider.Zero_Width_Middle);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(text'Length), text, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (Guiyom.Coord(stride), 0, result);
    editor.on_focus_in (null);
    press (Guiyom.Events.Standard_Right, Document.Offset(stride + 1),
           Guiyom.Text_Layout.Downstream);
    press (Guiyom.Events.Standard_Right, Document.Offset(stride + 2),
           Guiyom.Text_Layout.Downstream);
    counts := Reference_Provider.diagnostics;
    Document_Tester.set_fail_reads_for_test (context, True);
    Reference_Provider.fail_compute_on (counts.compute_attempts + 1);
    editor.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Paragraph then
        count := count + 1;
        Clair.Test.Assertions.assert_true
          (reporter, command.para_x =
           (if count = 1 then 7 - Guiyom.Coord(stride) else 7),
           "Zero-width middle and following cells keep the same origin.");
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, count = 3 and then
       Reference_Provider.diagnostics.compute_attempts =
         counts.compute_attempts,
       "Nonempty zero-width and offscreen cells stay retained and drawn.");
    Guiyom.Render_Commands.clear (batch);
    Reference_Provider.fail_compute_on (0);
    Document_Tester.set_fail_reads_for_test (context, False);
    editor.place_caret_at (7, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then
       caret.position = Document.Offset(2 * stride) and then
       caret.affinity = Guiyom.Text_Layout.Downstream,
       "The positive following cell owns the coincident pointer seam.");
    press (Guiyom.Events.Standard_Left, Document.Offset(2 * stride - 1),
           Guiyom.Text_Layout.Downstream);
    press (Guiyom.Events.Standard_Right, Document.Offset(2 * stride),
           Guiyom.Text_Layout.Upstream);
    press (Guiyom.Events.Standard_Right, Document.Offset(2 * stride + 1),
           Guiyom.Text_Layout.Downstream);
    cleanup;
    counts := Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, counts.live_layouts = 0 and then
       counts.live_paragraph_resources = 0 and then
       counts.provider_references = 0,
       "Zero-width row teardown releases every retained resource.");
  exception
    when others => cleanup; raise;
  end test_zero_width_middle_cell;

  procedure test_adversarial_cell_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (mode : Reference_Provider.Content_Geometry) is
      use type Reference_Provider.Content_Geometry;
      succeeds : constant Boolean := mode in
        Reference_Provider.Negative_Ink | Reference_Provider.Exact_Coord_Sum;
      stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
      text : constant String := String'(1 .. stride => 'a') & "b";
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Viewport_Snapshot;
      old_caret, new_caret : Caret_Snapshot;
      old_input, new_input : Guiyom.Text_Input.Snapshot;
      text_status : Guiyom.Text_Input.Status;
      width, published_width, old_h, new_h : Guiyom.Extent;
      old_valid, old_current, new_valid, new_current : Boolean;
      old_goal, new_goal : Guiyom.Coord;
      old_counts, new_counts : Reference_Provider.Diagnostic_Snapshot;
      batch : Guiyom.Render_Commands.Batch;
      paragraphs : Natural := 0;

      procedure cleanup is
      begin
        Guiyom.Render_Commands.clear (batch);
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_geometry (mode);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic
        (context, Document.Offset(text'Length), text, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 8, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (Guiyom.Coord(stride), 0, result);
      editor.on_focus_in (null);
      capture (editor.all, before);
      capture_caret (editor.all, old_caret);
      TE_Tester.capture_text_snapshot_for_test
        (editor.all, old_input, text_status);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, old_h);
      TE_Tester.vertical_goal_for_test
        (editor.all, old_valid, old_current, old_goal);
      old_counts := Reference_Provider.diagnostics;
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access,
         Guiyom.Events.Standard_Right, True);
      wait_wheel_idle (session);
      capture (editor.all, after);
      capture_caret (editor.all, new_caret);
      TE_Tester.capture_text_snapshot_for_test
        (editor.all, new_input, text_status);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, new_h);
      TE_Tester.vertical_goal_for_test
        (editor.all, new_valid, new_current, new_goal);
      new_counts := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then old_caret.valid and then
         before.paragraph_resource_count = 1,
         "Adversarial geometry starts from one valid prefix publication.");
      if succeeds then
        Clair.Test.Assertions.assert_true
          (reporter, after.paragraph_resource_count = 2 and then
           new_caret.valid and then new_caret.x = 7 and then
           new_caret.position = Document.Offset(stride + 1) and then
           new_input.selection =
             (Document.Offset(stride), Document.Offset(stride + 1)) and then
           new_h = (if mode = Reference_Provider.Exact_Coord_Sum
                    then Guiyom.Extent(Guiyom.Coord'Last - 7)
                    else Guiyom.Extent(stride - 8)),
           "Legal negative ink and exact Coord-limit sums publish atomically.");
        editor.draw (batch);
        for command of batch.commands loop
          if command.action in Guiyom.Render_Commands.Draw_Paragraph |
            Guiyom.Render_Commands.Draw_Selected_Paragraph
          then
            paragraphs := paragraphs + 1;
            if paragraphs = 2 and then mode = Reference_Provider.Negative_Ink
            then
              Clair.Test.Assertions.assert_true
                (reporter,
                 command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph
                 and then command.selected_para_x = 8 and then
                 Natural(command.selection_rectangles.Length) = 1 and then
                 command.selection_rectangles.First_Element.x = -2 and then
                 command.selection_rectangles.First_Element.width = 1,
                 "Negative selection ink stays paragraph-local and unclamped.");
            end if;
          end if;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, paragraphs = 2,
           "Extreme or overhanging geometry never omits retained cells.");
      else
        Clair.Test.Assertions.assert_true
          (reporter,
           after.published_generation = before.published_generation and then
           after.line_count = before.line_count and then
           after.staged_bytes = before.staged_bytes and then
           after.paragraph_resource_count = before.paragraph_resource_count
           and then new_caret.valid = old_caret.valid and then
           new_caret.position = old_caret.position and then
           new_caret.x = old_caret.x and then new_caret.y = old_caret.y and then
           new_caret.affinity = old_caret.affinity and then
           new_input.selection = old_input.selection and then
           new_h = old_h and then new_valid = old_valid and then
           new_current = old_current and then new_goal = old_goal,
           "Unsupported caret and overflowing sums preserve all publication.");
        Clair.Test.Assertions.assert_true
          (reporter, new_counts.live_layouts = old_counts.live_layouts and then
           new_counts.live_paragraph_resources =
             old_counts.live_paragraph_resources,
           "Rejected geometry returns every unpublished resource.");
        Guiyom.Session.Tester.process_maintenance_opportunity_for_test
          (session);
        wait_wheel_idle (session);
        Clair.Test.Assertions.assert_true
          (reporter, Reference_Provider.diagnostics.compute_attempts =
           new_counts.compute_attempts,
           "Geometry rejection does not automatically retry.");
      end if;
      cleanup;
      new_counts := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, new_counts.live_layouts = 0 and then
         new_counts.live_paragraph_resources = 0 and then
         new_counts.provider_references = 0,
         "Adversarial fixture teardown releases all resources.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (Reference_Provider.Negative_Ink);
    check (Reference_Provider.Negative_Caret);
    check (Reference_Provider.Exact_Coord_Sum);
    check (Reference_Provider.Overflowing_Coord_Sum);
  end test_adversarial_cell_geometry;

  procedure test_invalid_provider_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check
      (mode      : Reference_Provider.Content_Geometry;
       direction : Guiyom.Text_Layout.Text_Direction;
       point     : Guiyom.Coord)
    is
      use type Reference_Provider.Content_Geometry;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      status : Document.Status;
      result : TE.Viewport_Status;
      before, after : Viewport_Snapshot;
      old_caret, new_caret : Caret_Snapshot;
      raised : Boolean := False;
      old_counts, new_counts : Reference_Provider.Diagnostic_Snapshot;
      procedure cleanup is
      begin
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_geometry (mode, direction);
      Document_Tester.open_synthetic
        (context, 4, "a" & ASCII.LF & "bb", False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 8, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (0, 0, result);
      if mode /= Reference_Provider.Invalid_Cell_Width then
        editor.set_viewport_anchor (2, 0, result);
      end if;
      capture (editor.all, before);
      capture_caret (editor.all, old_caret);
      old_counts := Reference_Provider.diagnostics;
      begin
        if mode = Reference_Provider.Invalid_Cell_Width then
          editor.set_viewport_anchor (2, 0, result);
        else
          -- Both affinities and directions must validate the selected box,
          -- even when only its start coordinate supplies the caret endpoint.
          editor.place_caret_at (point, 0, result);
        end if;
      exception
        when Program_Error => raised := True;
      end;
      capture (editor.all, after);
      capture_caret (editor.all, new_caret);
      new_counts := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, raised and then
         after.published_generation = before.published_generation and then
         after.first_line_start = before.first_line_start and then
         after.line_count = before.line_count and then
         new_caret.valid = old_caret.valid and then
         new_caret.position = old_caret.position and then
         new_counts.live_layouts = old_counts.live_layouts and then
         new_counts.live_paragraph_resources =
           old_counts.live_paragraph_resources,
         "Invalid provider geometry raises without partial publication.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (Reference_Provider.Invalid_Cell_Width,
           Guiyom.Text_Layout.Left_To_Right, 0);
    for direction in Guiyom.Text_Layout.Text_Direction loop
      check (Reference_Provider.Invalid_Range_Width, direction, 0);
      check (Reference_Provider.Invalid_Range_Width, direction, 2);
      check (Reference_Provider.Invalid_Range_Edge, direction, 0);
      check (Reference_Provider.Invalid_Range_Edge, direction, 2);
    end loop;
  end test_invalid_provider_geometry;

  procedure test_later_segment_utf8_boundaries
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
    emoji : constant String :=
      Character'Val(16#F0#) & Character'Val(16#9F#) &
      Character'Val(16#98#) & Character'Val(16#80#);
    prefix : constant String := [1 .. stride - 1 => 'a'];
    pattern : constant String := prefix & emoji & "bc" & ASCII.LF;

    procedure check (near : Document.Offset) is
      base : constant Document.Offset :=
        near - near mod Document.Offset(pattern'Length);
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      caret : Caret_Snapshot;
      width, published_width, residual : Guiyom.Extent;

      procedure cleanup is
      begin
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;

      procedure press
        (key : Guiyom.Events.Standard_Key;
         offset : Natural;
         x : Guiyom.Coord) is
      begin
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, key);
        wait_wheel_idle (session);
        capture_caret (editor.all, caret);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then caret.valid and then
           caret.position = base + Document.Offset(offset) and then
           caret.x = x,
           "UTF-8 grid correction preserves scalar-safe later-cell movement.");
      end press;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic
        (context, base + Document.Offset(pattern'Length),
         pattern, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 4, 1));
      editor.set_viewport_anchor (base, 0, result);
      editor.place_caret_at (Guiyom.Coord(stride + 1), 0, result);
      editor.on_focus_in (null);
      press (Guiyom.Events.Standard_Right, stride + 4, 3);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, residual = Guiyom.Extent(stride - 1),
         "The supplementary scalar contributes UTF-16 geometry, not bytes.");
      press (Guiyom.Events.Standard_Left, stride + 3, 2);
      press (Guiyom.Events.Standard_Left, stride - 1, 0);
      press (Guiyom.Events.Standard_Right, stride + 3, 2);
      press (Guiyom.Events.Standard_Right, stride + 4, 3);
      editor.place_caret_at (2, 0, result);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then
         caret.position = base + Document.Offset(stride + 3) and then
         caret.affinity = Guiyom.Text_Layout.Downstream,
         "Corrected UTF-8 segment seams round-trip through pointer geometry.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (0);
    check (Document.Offset(2 ** 32));
    check (Document.Offset(2 ** 42));
  end test_later_segment_utf8_boundaries;

  procedure test_exact_paragraph_cap_at_eof
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    status : Document.Status;
    result : TE.Viewport_Status;
    viewport : Viewport_Snapshot;
    count : constant Natural := TE_Tester.max_viewport_paragraphs_for_test;
    procedure cleanup is
    begin
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Document_Tester.open_synthetic
      (context, Document.Offset(count - 1), String'(1 => ASCII.LF), False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, Guiyom.Coord(count + 1)));
    editor.set_viewport_anchor (0, 0, result);
    capture (editor.all, viewport);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then viewport.line_count = count and then
       viewport.paragraph_resource_count = count,
       "Exactly 256 paragraphs at EOF complete the viewport without a fictitious 257th admission.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_exact_paragraph_cap_at_eof;

  procedure test_later_segment_resource_limits
    (reporter : in out Clair.Test.Reporter.Context)
  is
    type Limit_Kind is (Retained_Bytes, Paragraphs, Hidden_Discovery);

    procedure check (kind : Limit_Kind) is
      stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
      prefix : constant String := [1 .. stride => 'a'];
      text : UString.Unbounded_String;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Viewport_Snapshot;
      caret_before, caret_after : Caret_Snapshot;
      snapshot_before, snapshot_after : Guiyom.Text_Input.Snapshot;
      text_status : Guiyom.Text_Input.Status;
      transaction : Guiyom.Text_Input.Transaction;
      width, published_width, old_h, new_h : Guiyom.Extent;
      old_valid, old_current, new_valid, new_current : Boolean;
      old_goal, new_goal : Guiyom.Coord;
      old_counts, new_counts : Reference_Provider.Diagnostic_Snapshot;
      focus : constant Document.Offset := Document.Offset(2 ** 22) + 32;

      procedure cleanup is
      begin
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      case kind is
        when Retained_Bytes =>
          text := UString.To_Unbounded_String (prefix & "bc" & ASCII.LF);
        when Paragraphs =>
          text := UString.To_Unbounded_String
            (prefix & "bc" & ASCII.LF &
             String'(1 .. TE_Tester.max_viewport_paragraphs_for_test - 1
                     => ASCII.LF));
        when Hidden_Discovery =>
          text := UString.To_Unbounded_String ("a");
      end case;
      if kind = Retained_Bytes then
        -- The source fixture's pattern is itself bounded to 1 MiB. Construct
        -- the oversized logical row from a short pattern and bounded insert.
        Document_Tester.open_synthetic
          (context, TE_Tester.max_viewport_staged_bytes_for_test, "z", False, status);
        Clair.Test.Assertions.assert_true
          (reporter, status = Document.Success, "The retained-byte source fixture must open.");
        Document.replace_range
          (context, Document.INITIAL_REVISION, 0, 0, UString.To_String(text), status);
      else
        Document_Tester.open_synthetic
          (context,
           (if kind = Hidden_Discovery then Document.Offset(2 ** 42)
            else Document.Offset(UString.Length(text))),
           UString.To_String(text), False, status);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, status = Document.Success, "The resource-limit source fixture must be valid.");
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange
        ((0, 0, 8,
          (if kind = Retained_Bytes then 2
           elsif kind = Paragraphs then
             Guiyom.Extent(TE_Tester.max_viewport_paragraphs_for_test)
           else 1)));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (Guiyom.Coord(stride), 0, result);
      editor.on_focus_in (null);
      if kind = Hidden_Discovery then
        stage_input_window_for_test (session, editor.all, focus, focus);
        TE_Tester.input_authority_for_test
          (editor.all, transaction.expected_revision,
           transaction.activation_epoch);
        transaction.selection := (focus, focus);
        TE_Tester.apply_text_transaction_for_test
          (editor.all, transaction, text_status);
        Clair.Test.Assertions.assert_true
          (reporter, text_status = Guiyom.Text_Input.Applied,
           "The bounded discovery fixture admits its distant semantic caret.");
        editor.set_viewport_anchor (0, 0, result);
      end if;
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented,
         "A rejected promotion starts from a complete prefix publication.");
      capture (editor.all, before);
      capture_caret (editor.all, caret_before);
      TE_Tester.capture_text_snapshot_for_test
        (editor.all, snapshot_before, text_status);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, old_h);
      TE_Tester.vertical_goal_for_test
        (editor.all, old_valid, old_current, old_goal);
      old_counts := Reference_Provider.diagnostics;
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access,
         (if kind = Hidden_Discovery then Guiyom.Events.Standard_Left
          else Guiyom.Events.Standard_Right));
      wait_wheel_idle (session);
      capture (editor.all, after);
      capture_caret (editor.all, caret_after);
      TE_Tester.capture_text_snapshot_for_test
        (editor.all, snapshot_after, text_status);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, new_h);
      TE_Tester.vertical_goal_for_test
        (editor.all, new_valid, new_current, new_goal);
      new_counts := Reference_Provider.diagnostics;
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then
         after.published_generation = before.published_generation and then
         after.first_line_start = before.first_line_start and then
         after.line_count = before.line_count and then
         after.staged_bytes = before.staged_bytes and then
         after.paragraph_resource_count = before.paragraph_resource_count
         and then caret_after.valid = caret_before.valid and then
         caret_after.position = caret_before.position and then
         caret_after.x = caret_before.x and then
         caret_after.y = caret_before.y and then
         snapshot_after.selection = snapshot_before.selection and then
         new_h = old_h and then new_valid = old_valid and then
         new_current = old_current and then new_goal = old_goal,
         "Exhaustion preserves viewport, caret, selection, H and goal.");
      Clair.Test.Assertions.assert_true
        (reporter,
         new_counts.live_layouts = old_counts.live_layouts and then
         new_counts.live_paragraph_resources =
           old_counts.live_paragraph_resources and then
         new_counts.compute_attempts - old_counts.compute_attempts <=
           2 * TE_Tester.max_viewport_paragraphs_for_test,
         "Rejected work returns resources within the fixed shaping bound.");
      Guiyom.Session.Tester.process_maintenance_opportunity_for_test (session);
      wait_wheel_idle (session);
      Clair.Test.Assertions.assert_true
        (reporter, Reference_Provider.diagnostics.compute_attempts =
         new_counts.compute_attempts,
         "A discarded bounded candidate does not restart on maintenance.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (Retained_Bytes);
    check (Paragraphs);
    check (Hidden_Discovery);
  end test_later_segment_resource_limits;

  procedure test_later_segment_row_heights
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (taller : Boolean) is
      stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
      emoji : constant String :=
        Character'Val(16#F0#) & Character'Val(16#9F#) &
        Character'Val(16#98#) & Character'Val(16#80#);
      text : UString.Unbounded_String;
      first_width : Natural := stride;
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      before, after : Viewport_Snapshot;
      caret : Caret_Snapshot;
      width, published_width, residual : Guiyom.Extent;

      procedure cleanup is
      begin
        if initialized then
          Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
          initialized := False;
        end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Reference_Provider.set_content_line_heights (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      if taller then
        for index in 1 .. stride / 4 loop
          pragma Unreferenced (index);
          UString.Append (text, emoji);
        end loop;
        UString.Append (text, String'(1 .. stride mod 4 => 'a'));
        first_width := 2 * (stride / 4) + stride mod 4;
        UString.Append (text, String'(1 .. stride => 'b'));
      else
        text := UString.To_Unbounded_String
          (String'(1 .. stride => 'a') & "bc");
      end if;
      Document_Tester.open_synthetic
        (context, Document.Offset(UString.Length(text)),
         UString.To_String(text), False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 8, 1));
      editor.set_viewport_anchor (0, 0, result);
      editor.place_caret_at (Guiyom.Coord(first_width), 0, result);
      editor.on_focus_in (null);
      capture (editor.all, before);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      capture (editor.all, after);
      capture_caret (editor.all, caret);
      TE_Tester.horizontal_state_for_test
        (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then
         caret.height = Guiyom.Extent(first_width + 1) and then
         (if taller then
            after.published_generation = before.published_generation and then
            caret.position = Document.Offset(stride) and then residual = 0
          else
            after.paragraph_resource_count = 2 and then
            caret.position = Document.Offset(stride + 1) and then
            caret.x = 7),
         "Rows keep first height; taller later segments reject atomically.");
      cleanup;
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (False);
    check (True);
  end test_later_segment_row_heights;

  procedure test_later_segment_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    stride : constant Natural := Natural(TE_Tester.segment_stride_for_test);
    text : constant String := String'(1 .. stride => 'a') & "bc";
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    transaction : Guiyom.Text_Input.Transaction;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    batch : Guiyom.Render_Commands.Batch;
    before_draw : Reference_Provider.Diagnostic_Snapshot;

    procedure cleanup is
    begin
      Reference_Provider.fail_compute_on (0);
      Guiyom.Render_Commands.clear (batch);
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(text'Length), text, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 8, 1));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (Guiyom.Coord(stride), 0, result);
    editor.on_focus_in (null);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    wait_wheel_idle (session);
    stage_input_window_for_test
      (session, editor.all, Document.Offset(stride + 1),
       Document.Offset(stride + 1));
    TE_Tester.input_authority_for_test
      (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection :=
      (Document.Offset(stride + 1), Document.Offset(stride + 1));
    transaction.composition.active := True;
    transaction.composition.replacement_range :=
      (Document.Offset(stride + 1), Document.Offset(stride + 1));
    transaction.composition.text := UString.To_Unbounded_String ("XY");
    transaction.composition.selection := (2, 2);
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'(Guiyom.Text_Input.Highlight, 0, 2));
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'(Guiyom.Text_Input.Underline, 0, 2));
    TE_Tester.apply_text_transaction_for_test
      (editor.all, transaction, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then text_status = Guiyom.Text_Input.Applied,
       "Later-cell composition uses the exact accepted semantic authority.");
    editor.set_viewport_anchor (0, 0, result);
    before_draw := Reference_Provider.diagnostics;
    Document_Tester.set_fail_reads_for_test (context, True);
    Reference_Provider.fail_compute_on (before_draw.compute_attempts + 1);
    editor.draw (batch);
    TE_Tester.capture_text_snapshot_for_test
      (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then
       text_status = Guiyom.Text_Input.Applied and then
       paragraph_command_count (batch) = 2 and then
       caret_command_count (batch) = 3 and then
       nth_float_rect (batch, 1).rx_f = 7.0 and then
       nth_float_rect (batch, 1).rw_f = 2.0 and then
       nth_float_rect (batch, 2).rx_f = 7.0 and then
       nth_float_rect (batch, 3).rx_f = 9.0 and then
       snapshot.caret.available and then snapshot.caret.rectangle.x = 9 and then
       Reference_Provider.diagnostics.compute_attempts =
         before_draw.compute_attempts,
       "Complete-row composition translates later-cell geometry exactly once.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_later_segment_composition;

  procedure test_horizontal_viewport_translation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    accepted : Boolean;
    caret, before_caret : Caret_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    width, published_width, residual : Guiyom.Extent;
    goal_valid, goal_current : Boolean;
    goal_x : Guiyom.Coord;
    native_snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    held : array (1 .. 10) of Natural := [others => 0];
    gate : aliased Blocking_Gate;
    pattern : constant String :=
      "abcdef" & ASCII.LF & "x" & ASCII.LF & ASCII.LF & "abcdef";
    procedure cleanup is
    begin
      gate.release_all;
      for slot of held loop
        if slot /= 0 then TE_Tester.release_staging_slot_for_test (editor.all, slot); slot := 0; end if;
      end loop;
      Guiyom.Render_Commands.clear (batch);
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure assert_origins (x : Guiyom.Coord) is
      count : Natural := 0;
    begin
      Guiyom.Render_Commands.clear (batch);
      editor.draw (batch);
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Draw_Paragraph then
          count := count + 1;
          Clair.Test.Assertions.assert_true
            (reporter, command.para_x = x,
             "All first-segment rows, including short and empty rows, share one horizontal origin.");
        end if;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, count = 4, "Horizontal placement must retain every visible first-segment row.");
    end assert_origins;
    procedure vertical
      (key : Guiyom.Events.Standard_Key; position : Document.Offset;
       x, y : Guiyom.Coord; h : Guiyom.Extent) is
    begin
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, key);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      TE_Tester.vertical_goal_for_test (editor.all, goal_valid, goal_current, goal_x);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then caret.position = position and then
         caret.x = x and then caret.y = y and then residual = h and then
         goal_valid and then goal_current and then goal_x = 4,
         "Long-short-empty-long navigation retains the unscrolled preferred x while minimally changing placement.");
      assert_origins (-Guiyom.Coord(h));
    end vertical;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic
      (context, Document.Offset(pattern'Length), pattern, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 3, 4));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (2, 0, result);
    editor.on_focus_in (null);
    for position in 3 .. 5 loop
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then caret.valid and then
         caret.position = Document.Offset(position) and then caret.x = 2 and then
         caret.request_generation = caret.published_generation,
         "Right must minimally translate the shared viewport so the complete caret fits its width.");
    end loop;
    assert_origins (-3);
    editor.place_caret_at (1, 0, result);
    capture_caret (editor.all, caret);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then caret.valid and then
       caret.position = 4 and then caret.x = 1,
       "Pointer placement must inverse-map Widget x without changing horizontal placement.");
    assert_origins (-3);
    before_caret := caret;
    editor.place_caret_at (Guiyom.Coord'Last, 0, result);
    capture_caret (editor.all, caret);
    caret.request_generation := before_caret.request_generation;
    TE_Tester.capture_text_snapshot_for_test (editor.all, native_snapshot, text_status);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Invalid_Range and then caret = before_caret and then
       native_snapshot.selection = (4, 4) and then residual = 3,
       "An overflowing inverse pointer transform rejects before geometry narrowing and preserves committed placement and selection.");
    editor.place_caret_at (Guiyom.Coord'First, 0, result);
    capture_caret (editor.all, caret);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then caret.position = 0 and then caret.x = -3 and then residual = 3,
       "The representable negative inverse-transform boundary clamps to the first segment without panning.");
    editor.place_caret_at (1, 0, result);
    vertical (Guiyom.Events.Standard_Down, 8, 0, 1, 1);
    vertical (Guiyom.Events.Standard_Down, 9, 0, 2, 0);
    vertical (Guiyom.Events.Standard_Down, 14, 2, 3, 2);
    vertical (Guiyom.Events.Standard_Up, 9, 0, 2, 0);
    vertical (Guiyom.Events.Standard_Up, 8, 1, 1, 0);
    vertical (Guiyom.Events.Standard_Up, 4, 2, 0, 2);
    TE_Tester.capture_text_snapshot_for_test (editor.all, native_snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, text_status = Guiyom.Text_Input.Applied and then native_snapshot.caret.available and then
       native_snapshot.caret.rectangle.x = 2,
       "Native ordinary caret geometry must already be Widget-local after one translation.");
    for slot of held loop slot := TE_Tester.reserve_staging_slot_for_test (editor.all); end loop;
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right, True);
    wait_wheel_idle (session);
    TE_Tester.capture_text_snapshot_for_test (editor.all, native_snapshot, text_status);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then text_status = Guiyom.Text_Input.Applied and then
       native_snapshot.selection = (4, 4) and then residual = 2,
       "All-ten-stage pressure must preserve the exact selection and nonzero placement.");
    for slot of held loop TE_Tester.release_staging_slot_for_test (editor.all, slot); slot := 0; end loop;
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true (reporter, residual = 2, "Returning stage capacity cannot retry a discarded horizontal candidate.");
    saturate_blocking_work (session, gate);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    Clair.Test.Assertions.assert_true (reporter, not accepted, "Session pressure cannot admit a new horizontal reveal.");
    gate.release_all;
    wait_wheel_idle (session);
    editor.arrange ((0, 0, 0, 4));
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    wait_wheel_idle (session);
    TE_Tester.capture_text_snapshot_for_test (editor.all, native_snapshot, text_status);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted and then text_status = Guiyom.Text_Input.Applied and then
       native_snapshot.selection = (4, 4) and then not native_snapshot.caret.available and then residual = 2,
       "Zero-width keyboard reveal must leave semantic selection and committed horizontal placement unchanged.");
    editor.arrange ((0, 0, 1, 4));
    editor.set_viewport_anchor (0, 0, result);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then caret.valid and then caret.position = 5 and then caret.x = 0 and then residual = 5,
       "A one-unit viewport reveals exactly the whole one-unit caret rectangle.");
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then caret.position = 4 and then caret.x = 0 and then residual = 4,
       "A one-unit reverse reveal changes placement by the exact minimum.");
    cleanup;
  exception
    when others => cleanup; raise;
  end test_horizontal_viewport_translation;

  procedure test_translated_utf8_and_large_offsets
    (reporter : in out Clair.Test.Reporter.Context)
  is
    emoji : constant String := Character'Val(16#F0#) & Character'Val(16#9F#) &
      Character'Val(16#98#) & Character'Val(16#80#);
    pattern : constant String := "A" & emoji & "BC" & ASCII.LF;
    procedure check (base : Document.Offset) is
      context : Document.Context;
      editor : TE.Text_Editor_Access := null;
      session : aliased Guiyom.Session.Context;
      initialized : Boolean := False;
      status : Document.Status;
      result : TE.Viewport_Status;
      accepted : Boolean;
      caret : Caret_Snapshot;
      width, published_width, residual : Guiyom.Extent;
      procedure cleanup is
      begin
        if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
        destroy_editor (editor);
        Document.close (context);
      end cleanup;
    begin
      Reference_Provider.reset_diagnostics;
      Reference_Provider.set_emit_paragraph_resources (True);
      Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
      initialized := True;
      Document_Tester.open_synthetic (context, base + 16, pattern, False, status);
      editor := TE.create (context, Reference_Provider.get_factory);
      editor.arrange ((0, 0, 2, 2));
      editor.set_viewport_anchor (base, 0, result);
      editor.place_caret_at (0, 0, result);
      for step in 1 .. 3 loop
        accepted := TE_Tester.request_caret_key_async_for_test
          (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
        wait_wheel_idle (session);
        capture_caret (editor.all, caret);
        Clair.Test.Assertions.assert_true
          (reporter, accepted and then caret.valid and then
           caret.position = base + (if step = 1 then 1 elsif step = 2 then 5 else 6) and then caret.x = 1,
           "Translated scalar navigation keeps exact UTF-8 boundaries at zero, 4 GiB and 4 TiB.");
      end loop;
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, width = 2 and then published_width = 2 and then residual = 3,
         "Supplementary-scalar width is measured in geometry rather than document bytes.");
      editor.place_caret_at (0, 0, result);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then caret.valid and then caret.position = base + 5 and then caret.x = 0,
         "Translated hit testing must round-trip an exact post-emoji boundary without narrowing the document offset.");
      cleanup;
    exception when others => cleanup; raise;
    end check;
  begin
    check (0);
    check (Document.Offset(2 ** 32));
    check (Document.Offset(2 ** 42));
  end test_translated_utf8_and_large_offsets;

  procedure test_translated_bidi_pointer_roundtrip
    (reporter : in out Clair.Test.Reporter.Context)
  is
    fixture : Guiyom.Rendering_Profile.Skia.Test_Fixture.Context;
    lease : Guiyom.Rendering_Profile.Profile_Lease;
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    profile_status : Clair.Status.Code;
    context : Document.Context;
    wide, narrow : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized, accepted, translated : Boolean := False;
    wide_accepted, narrow_accepted, reached_terminal : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    wide_caret, narrow_caret : Caret_Snapshot;
    width, published_width, residual : Guiyom.Extent;
    pattern : constant String := "abc " &
      Character'Val(16#D7#) & Character'Val(16#90#) &
      Character'Val(16#D7#) & Character'Val(16#91#) &
      Character'Val(16#D7#) & Character'Val(16#92#) & " xyz";
    procedure cleanup is
    begin
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (wide);
      destroy_editor (narrow);
      Document.close (context);
      finish_profile (fixture, lease);
    end cleanup;
  begin
    start_profile (fixture, lease, factory, profile_status);
    Clair.Test.Assertions.assert_true (reporter, profile_status = Clair.Status.OK, "BiDi fixture acquires the native paragraph provider.");
    if profile_status /= Clair.Status.OK then cleanup; return; end if;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, Document.Offset(pattern'Length), pattern, False, status);
    wide := TE.create (context, factory);
    narrow := TE.create (context, factory);
    wide.arrange ((0, 0, 512, 40));
    narrow.arrange ((0, 0, 3, 40));
    wide.set_viewport_anchor (0, 0, result);
    narrow.set_viewport_anchor (0, 0, result);
    wide.place_caret_at (0, 0, result);
    narrow.place_caret_at (0, 0, result);
    for step in 1 .. 10 loop
      wide_accepted := TE_Tester.request_caret_key_async_for_test
        (wide.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      narrow_accepted := TE_Tester.request_caret_key_async_for_test
        (narrow.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      wait_wheel_idle (session);
      accepted := wide_accepted and then narrow_accepted;
      capture_caret (wide.all, wide_caret);
      capture_caret (narrow.all, narrow_caret);
      TE_Tester.horizontal_state_for_test (narrow.all, width, published_width, residual);
      translated := translated or else residual > 0;
      -- The number of visual BiDi stops may vary with native shaping.
      -- Admit a common rejection only when both caret owners reached EOF.
      reached_terminal :=
        not wide_accepted and then not narrow_accepted and then
        wide_caret.valid and then narrow_caret.valid and then
        wide_caret.position = Document.Offset(pattern'Length) and then
        narrow_caret.position = Document.Offset(pattern'Length);
      Clair.Test.Assertions.assert_true
        (reporter, (accepted or else reached_terminal) and then
         wide_caret.valid and then narrow_caret.valid and then
         wide_caret.position = narrow_caret.position and then wide_caret.affinity = narrow_caret.affinity and then
         wide_caret.x = narrow_caret.x + Guiyom.Coord(residual) and then narrow_caret.x in 0 .. 2,
         "Mixed-direction native shaping must retain the same boundary and affinity through horizontal translation." &
          " step=" & Integer'Image(step) &
          " accepted=" & Boolean'Image(accepted) &
          " wide_accepted=" & Boolean'Image(wide_accepted) &
          " narrow_accepted=" & Boolean'Image(narrow_accepted) &
          " reached_terminal=" & Boolean'Image(reached_terminal) &
          " extent=" & Integer'Image(pattern'Length) &
          " wide_valid=" & Boolean'Image(wide_caret.valid) &
          " narrow_valid=" & Boolean'Image(narrow_caret.valid) &
          " wide_pos=" & Document.Offset'Image(wide_caret.position) &
          " narrow_pos=" & Document.Offset'Image(narrow_caret.position) &
          " wide_affinity=" &
            Guiyom.Text_Layout.Text_Affinity'Image(wide_caret.affinity) &
          " narrow_affinity=" &
            Guiyom.Text_Layout.Text_Affinity'Image(narrow_caret.affinity) &
          " wide_x=" & Guiyom.Coord'Image(wide_caret.x) &
          " narrow_x=" & Guiyom.Coord'Image(narrow_caret.x) &
          " H=" & Guiyom.Extent'Image(residual) &
          " width=" & Guiyom.Extent'Image(width) &
          " published_width=" & Guiyom.Extent'Image(published_width) &
          " wide_gen=" &
            Interfaces.Unsigned_64'Image(wide_caret.published_generation) &
          " narrow_gen=" &
            Interfaces.Unsigned_64'Image(narrow_caret.published_generation));
      wide.place_caret_at (narrow_caret.x + Guiyom.Coord(residual), narrow_caret.y, result);
      narrow.place_caret_at (narrow_caret.x, narrow_caret.y, result);
      capture_caret (wide.all, wide_caret);
      capture_caret (narrow.all, narrow_caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then wide_caret.position = narrow_caret.position and then
         wide_caret.affinity = narrow_caret.affinity and then
         wide_caret.x = narrow_caret.x + Guiyom.Coord(residual),
         "Inverse-mapped BiDi pointer hits must equal an unscrolled hit, including boundary affinity." &
          " step=" & Integer'Image(step) &
          " result=" & TE.Viewport_Status'Image(result) &
          " wide_pos=" & Document.Offset'Image(wide_caret.position) &
          " narrow_pos=" & Document.Offset'Image(narrow_caret.position) &
          " wide_affinity=" &
            Guiyom.Text_Layout.Text_Affinity'Image(wide_caret.affinity) &
          " narrow_affinity=" &
            Guiyom.Text_Layout.Text_Affinity'Image(narrow_caret.affinity) &
          " wide_x=" & Guiyom.Coord'Image(wide_caret.x) &
          " narrow_x=" & Guiyom.Coord'Image(narrow_caret.x) &
          " H=" & Guiyom.Extent'Image(residual));
      exit when reached_terminal;
    end loop;
    Clair.Test.Assertions.assert_true (reporter, translated, "BiDi roundtrip must exercise a genuinely translated viewport.");
    cleanup;
  exception when others => cleanup; raise;
  end test_translated_bidi_pointer_roundtrip;

  procedure test_translated_selection_and_composition
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized, accepted : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    text_status : Guiyom.Text_Input.Status;
    transaction : Guiyom.Text_Input.Transaction;
    snapshot : Guiyom.Text_Input.Snapshot;
    caret : Caret_Snapshot;
    batch : Guiyom.Render_Commands.Batch;
    width, published_width, residual : Guiyom.Extent;
    selected_count : Natural := 0;
    before_draw : Reference_Provider.Diagnostic_Snapshot;
    procedure cleanup is
    begin
      Reference_Provider.fail_compute_on (0);
      Guiyom.Render_Commands.clear (batch);
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 8, "abcdef" & ASCII.LF & "x", False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 3, 2));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (2, 0, result);
    editor.on_focus_in (null);
    for step in 1 .. 3 loop
      pragma Unreferenced (step);
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right, True);
      wait_wheel_idle (session);
    end loop;
    capture_caret (editor.all, caret);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    editor.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
        selected_count := selected_count + 1;
        Clair.Test.Assertions.assert_true
          (reporter, command.selected_para_x = -3 and then
           Natural(command.selection_rectangles.Length) = 1 and then
           command.selection_rectangles(1).x = 2 and then command.selection_rectangles(1).width = 3,
           "Shift reveal translates the selected paragraph once while its committed rectangles remain paragraph-local.");
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then caret.valid and then caret.position = 5 and then caret.x = 2 and then
       snapshot.selection = (2, 5) and then selected_count = 1,
       "Shift reveal publishes the retained anchor, focus, selected geometry and placement together.");
    Guiyom.Render_Commands.clear (batch);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
    wait_wheel_idle (session);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, accepted and then text_status = Guiyom.Text_Input.Applied and then
       snapshot.selection = (6, 6) and then residual = 4 and then snapshot.caret.rectangle.x = 2,
       "An ordinary translating Right must collapse a previous Shift selection.");

    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, -1);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "Selection admits left wheel placement.");
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 0,
       Guiyom.Events.Logical_Distance, 1);
    wait_wheel_idle (session);
    Clair.Test.Assertions.assert_true
      (reporter, accepted, "Selection admits right wheel placement.");
    stage_input_window_for_test (session, editor.all, 1, 8);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.selection := (1, 8);
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, result);
    editor.draw (batch);
    selected_count := 0;
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Selected_Paragraph then
        selected_count := selected_count + 1;
        Clair.Test.Assertions.assert_true
          (reporter, command.selected_para_x = -4 and then
           (if selected_count = 1 then Natural(command.selection_rectangles.Length) = 2 and then
             command.selection_rectangles(1).x = 1 and then command.selection_rectangles(1).width = 5 and then
             command.selection_rectangles(2).x = 6 and then command.selection_rectangles(2).width >= 1
            else Natural(command.selection_rectangles.Length) = 1 and then
             command.selection_rectangles(1).x = 0 and then command.selection_rectangles(1).width = 1),
           "Translated glyph ranges and LF markers retain local coordinates on every selected row.");
      end if;
    end loop;
    Clair.Test.Assertions.assert_true (reporter, selected_count = 2, "The translated selection must include its short second row.");
    Guiyom.Render_Commands.clear (batch);
    stage_input_window_for_test (session, editor.all, 1, 8);
    TE_Tester.input_authority_for_test (editor.all, transaction.expected_revision, transaction.activation_epoch);
    transaction.composition.active := True;
    transaction.composition.replacement_range := (1, 4);
    transaction.composition.text := UString.To_Unbounded_String ("XY");
    transaction.composition.selection := (2, 2);
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'(Guiyom.Text_Input.Highlight, 0, 2));
    transaction.composition.attributes.Append
      (Guiyom.Text_Input.Presentation'(Guiyom.Text_Input.Underline, 0, 2));
    TE_Tester.apply_text_transaction_for_test (editor.all, transaction, text_status);
    editor.set_viewport_anchor (0, 0, result);
    accepted := TE_Tester.request_wheel_async_for_test
      (editor.all, session'Unchecked_Access, 1,
       Guiyom.Events.Logical_Distance, 1);
    Clair.Test.Assertions.assert_true
      (reporter, not accepted,
       "Active composition rejects the whole wheel pair.");
    before_draw := Reference_Provider.diagnostics;
    Document_Tester.set_fail_reads_for_test (context, True);
    Reference_Provider.fail_compute_on (before_draw.compute_attempts + 1);
    editor.draw (batch);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then text_status = Guiyom.Text_Input.Applied and then
       paragraph_command_count (batch) = 2 and then caret_command_count (batch) = 3 and then
       nth_float_rect(batch, 1).rx_f = -3.0 and then nth_float_rect(batch, 1).rw_f = 2.0 and then
       nth_float_rect(batch, 2).rx_f = -3.0 and then nth_float_rect(batch, 2).rw_f = 2.0 and then
       nth_float_rect(batch, 3).rx_f = -1.0 and then
       snapshot.caret.available and then snapshot.caret.rectangle.x = -1 and then
       Reference_Provider.diagnostics.compute_attempts = before_draw.compute_attempts,
       "Composition highlight, underline, draw caret and native caret each translate once without source reads or Layout construction.");
    Document_Tester.set_fail_reads_for_test (context, False);
    Reference_Provider.fail_compute_on (0);
    editor.arrange ((0, 0, 4, 2));
    Guiyom.Render_Commands.clear (batch);
    editor.draw (batch);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, paragraph_command_count(batch) = 0 and then not snapshot.caret.available and then residual = 4,
       "Width-only arrange suppresses incompatible composition and native geometry without resetting placement.");
    editor.set_viewport_anchor (0, 0, result);
    Guiyom.Render_Commands.clear (batch);
    editor.draw (batch);
    TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Presented and then paragraph_command_count(batch) = 2 and then
       snapshot.caret.available and then snapshot.caret.rectangle.x = -1,
       "Explicit restaging uses current width and preserves the numerical horizontal placement.");
    cleanup;
  exception when others => cleanup; raise;
  end test_translated_selection_and_composition;

  procedure test_horizontal_width_and_competing_stages
    (reporter : in out Clair.Test.Reporter.Context)
  is
    context : Document.Context;
    editor : TE.Text_Editor_Access := null;
    session : aliased Guiyom.Session.Context;
    initialized, accepted : Boolean := False;
    status : Document.Status;
    result : TE.Viewport_Status;
    caret : Caret_Snapshot;
    before, after : Viewport_Snapshot;
    width, published_width, residual : Guiyom.Extent;
    batch : Guiyom.Render_Commands.Batch;
    snapshot : Guiyom.Text_Input.Snapshot;
    text_status : Guiyom.Text_Input.Status;
    failed : Boolean;
    task type Admission_Caller (keyboard : Boolean) is
      entry await_result (accepted, failed : out Boolean);
    end Admission_Caller;
    task body Admission_Caller is
      admitted, did_fail : Boolean := False;
    begin
      begin
        if keyboard then
          admitted := TE_Tester.request_caret_key_async_for_test
            (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
        else
          admitted := TE_Tester.request_caret_async_for_test
            (editor.all, session'Unchecked_Access, 1, 0, extend_selection => True);
        end if;
      exception when others => did_fail := True;
      end;
      select
        accept await_result (accepted, failed : out Boolean) do
          accepted := admitted; failed := did_fail;
        end await_result;
      or
        terminate;
      end select;
    end Admission_Caller;
    procedure cleanup is
    begin
      if editor /= null then
        TE_Tester.resume_caret_admission_for_test (editor.all);
        TE_Tester.resume_caret_staging_for_test (editor.all);
        TE_Tester.resume_viewport_staging_for_test (editor.all);
      end if;
      Guiyom.Render_Commands.clear (batch);
      if initialized then Guiyom.Session.Reference_Runtime_Fixture.finalize (session); initialized := False; end if;
      destroy_editor (editor);
      Document.close (context);
    end cleanup;
    procedure restore_origin is
    begin
      editor.arrange ((0, 0, 3, 2));
      editor.set_viewport_anchor (0, 0, result);
      -- Pointer coordinates are Widget-local; committed H is two here.
      editor.place_caret_at (2, 0, result);
      capture_caret (editor.all, caret);
      Clair.Test.Assertions.assert_true
        (reporter, result = TE.Presented and then caret.position = 4 and then caret.x = 2,
         "The race fixture restores the same translated caret under fresh width authority.");
    end restore_origin;
  begin
    Reference_Provider.reset_diagnostics;
    Reference_Provider.set_emit_paragraph_resources (True);
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    Document_Tester.open_synthetic (context, 14, "abcdef" & ASCII.LF, False, status);
    editor := TE.create (context, Reference_Provider.get_factory);
    editor.arrange ((0, 0, 3, 2));
    editor.set_viewport_anchor (0, 0, result);
    editor.place_caret_at (5, 0, result);
    editor.on_focus_in (null);
    accepted := TE_Tester.request_caret_key_async_for_test
      (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Left);
    wait_wheel_idle (session);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true (reporter, accepted and then residual = 2, "Width races start with committed placement.");

    for keyboard in Boolean loop
      restore_origin;
      capture (editor.all, before);
      TE_Tester.pause_next_caret_admission_for_test (editor.all);
      declare
        caller : Admission_Caller (keyboard);
      begin
        Clair.Test.Assertions.assert_true
          (reporter, TE_Tester.wait_for_caret_admission_pause_for_test(editor.all),
           "Width race pauses after Session transfer and before logical admission.");
        editor.arrange ((0, 0, 4, 2));
        TE_Tester.resume_caret_admission_for_test (editor.all);
        caller.await_result (accepted, failed);
      end;
      wait_wheel_idle (session);
      TE_Tester.capture_text_snapshot_for_test (editor.all, snapshot, text_status);
      capture (editor.all, after);
      TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then not failed and then text_status = Guiyom.Text_Input.Applied and then
         snapshot.selection = (4, 4) and then not snapshot.caret.available and then residual = 2 and then
         after.published_generation = before.published_generation,
         "Width replacement fences both keyboard and coordinate selection across the submit-to-marker gap.");
    end loop;
    restore_origin;
    capture (editor.all, before);
    TE_Tester.pause_next_caret_staging_for_test (editor.all);
    declare
      loader : Caret_Loader (editor, 1, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_caret_staging_pause_for_test(editor.all), "Pointer staging captures the old width.");
      editor.arrange ((0, 0, 4, 2));
      TE_Tester.resume_caret_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture_caret (editor.all, caret);
    capture (editor.all, after);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    editor.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Stale and then not caret.valid and then
       after.published_generation = before.published_generation and then residual = 2 and then
       paragraph_command_count(batch) = 0,
       "Width-only resize fences a paused pointer hit and incompatible drawing without publishing a new placement.");
    restore_origin;
    capture (editor.all, before);
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 7, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all), "Viewport staging captures the old width.");
      editor.arrange ((0, 0, 4, 2));
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    capture (editor.all, after);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Stale and then after.published_generation = before.published_generation and then
       after.first_line_start = before.first_line_start and then residual = 2,
       "Width-only resize fences paused explicit viewport staging even when height is unchanged.");
    restore_origin;
    TE_Tester.pause_next_viewport_staging_for_test (editor.all);
    declare
      loader : Viewport_Loader (editor, 7, 0);
    begin
      Clair.Test.Assertions.assert_true
        (reporter, TE_Tester.wait_for_viewport_staging_pause_for_test(editor.all), "Competing stage starts with the old placement.");
      accepted := TE_Tester.request_caret_key_async_for_test
        (editor.all, session'Unchecked_Access, Guiyom.Events.Standard_Right);
      for attempt in 1 .. 5_000 loop
        pragma Unreferenced (attempt);
        exit when TE_Tester.captured_staging_count_for_test(editor.all) >= 2;
        delay 0.001;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, accepted and then TE_Tester.captured_staging_count_for_test(editor.all) >= 2,
         "The newer same-size reveal owns a distinct existing stage before release.");
      TE_Tester.resume_viewport_staging_for_test (editor.all);
      loader.await_result (result);
    end;
    wait_wheel_idle (session);
    capture_caret (editor.all, caret);
    capture (editor.all, after);
    TE_Tester.horizontal_state_for_test (editor.all, width, published_width, residual);
    Clair.Test.Assertions.assert_true
      (reporter, result = TE.Stale and then caret.valid and then caret.position = 5 and then
       caret.x = 2 and then residual = 3 and then after.first_line_start = 0,
       "An older same-size viewport cannot overwrite the newer atomic caret and horizontal placement.");
    cleanup;
  exception when others => cleanup; raise;
  end test_horizontal_width_and_competing_stages;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor horizontal drag pans and selects atomically",
       test_horizontal_selection_autoscroll'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor horizontal drag preserves bounded authority",
       test_horizontal_drag_matrix'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel coalescing is pair-atomic and bounded",
       test_horizontal_wheel_pair_coalescing'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel uses checked provider cell geometry",
       test_horizontal_wheel_cell_geometry'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor horizontal wheel pairs preserve bounds",
       test_horizontal_wheel_pairs'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor horizontal wheel promotion is failure atomic",
       test_horizontal_wheel_promotion'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor diagonal stop belongs to its bounded quantum",
       test_horizontal_wheel_chunk_stop'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor width and competing stages fence horizontal placement",
       test_horizontal_width_and_competing_stages'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor translated selection and composition use one origin",
       test_translated_selection_and_composition'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor translated UTF-8 geometry preserves extreme offsets",
       test_translated_utf8_and_large_offsets'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor native BiDi pointer geometry round-trips translation",
       test_translated_bidi_pointer_roundtrip'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor shares horizontal translation across first-segment rows",
       test_horizontal_viewport_translation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Full-stage composition adoption rejects stale and retain-saturated demand",
       test_full_stage_composition_terminal'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Composition seed capture owns pre-admission cleanup",
       test_composition_seed_admission'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Composition seed uncertainty stays in exact existing Editor storage",
       test_composition_seed_terminal_ownership'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Ready selection siblings pass staging-waiting nodes without polling",
       test_selection_staging_sibling_progress'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Committed selection survives exact staging readiness and retirement races",
       test_selection_staging_readiness'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Captured composition admission recovers through the existing stage owner",
       test_active_composition_admission_recovery'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Same Window pending selections survive an isolated prior failure",
       test_same_window_restage_survives_prior_failure'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Restage seed cleanup keeps exact exceptional ownership",
       test_restage_cleanup_failure'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Selection recovery claim and latest-seed replacement races",
       test_selection_claim_replacement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Rejected finalize preserves owned selection admission",
       test_selection_retryable_finalize'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Session Window credits preserve FIFO and exceptional ownership",
       test_window_blocking_credit_ownership'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Native pointer final-epoch completion authority",
       test_pointer_final_epoch_completion'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor Shift selection rejects failures atomically",
       test_shift_selection_failure_atomicity'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor Shift arrows atomically extend and reverse selection",
       test_shift_arrow_atomic_selection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor paints committed selection through bounded paragraph regions",
       test_committed_selection_presentation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor committed selection normalizes UTF-8 and bounded line endings",
       test_committed_selection_boundaries'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor committed selection survives admission and stale publication",
       test_committed_selection_async_recovery'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor pending selection has exact allocation and Window lifetime",
       test_selection_pending_lifetime'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor Left/Right reveal exact offsets across logical LF",
       test_horizontal_caret_reveals_across_lf'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor LF reveal verifies scalar and segment boundaries",
       test_lf_reveal_utf8_empty_and_truncated_boundaries'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor keyboard navigation recovers hidden semantic caret",
       test_hidden_caret_recovers_semantic_origin'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor hidden Left/Right recovers semantic focus and Shift anchor",
       test_hidden_horizontal_caret_recovery'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor hidden horizontal discovery preserves fragmented bounded admission",
       test_hidden_horizontal_fragmented_discovery'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor hidden caret respects document authority and boundaries",
       test_hidden_caret_document_authority_and_bounds'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor hidden caret preserves exact semantic origin",
       test_hidden_caret_exact_origin_and_limits'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor vertical keys reveal adjacent off-viewport lines",
       test_vertical_caret_reveals_adjacent_line'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor reveal publication rejects stale and exhausted authority",
       test_caret_reveal_rejects_stale_publication'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor reveal continuation preserves bounded admission",
       test_caret_reveal_continuation_and_capacity'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor reveal preserves large document offsets",
       test_caret_reveal_large_offsets'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor reveal drains during destruction and Session shutdown",
       test_caret_reveal_shutdown_and_destroy'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor reveal maps UTF-8 and refuses false long-line clamping",
       test_caret_reveal_utf8_and_segment_limit'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor staging capacity preserves admitted requests",
       test_staging_capacity_preserves_admitted_work'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window cleanup retains early staging notifications",
       test_window_cleanup_early_stage_notification'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window staging uncertainty retains terminal ownership",
       test_window_staging_terminal_quarantine'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window cleanup parks while Text_Editor staging owns dependencies",
       test_window_cleanup_waits_for_staging'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Window cleanup preserves independently claimed finalizers",
       test_window_cleanup_busy_finalizer'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor staging cleanup retains uncertain ownership",
       test_staging_cleanup_quarantine'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor vertical goal publication preserves authority",
       test_vertical_goal_authority'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor vertical caret movement retains preferred visual x",
       test_vertical_caret_keeps_preferred_x'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor selection autoscroll advances bounded visible edges",
       test_selection_autoscroll_edges'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor selection autoscroll fences admission and pressure",
       test_selection_autoscroll_races'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor selection autoscroll stops at exact bounds",
       test_selection_autoscroll_bounds'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor native Shift-click preserves semantic anchors",
       test_native_shift_click_selection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor native drag preserves press and bounded endpoints",
       test_native_drag_coalescing'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor native drag fences retirement and replacement",
       test_native_drag_retirement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor native drag closes admission and retirement races",
       test_native_drag_admission_races'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor coordinate selection keeps semantic authority",
       test_pointer_coordinate_selection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor pointer selection fences every staging boundary",
       test_pointer_selection_retirement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor pointer selection preserves accepted intent",
       test_pointer_selection_replacement'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor focus retirement closes caret submit-to-marker races",
       test_caret_admission_focus_race'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor caret work cannot cross focus activations",
       test_caret_focus_activation_fences'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor pointer admission respects focus and closing epochs",
       test_pointer_focus_admission_and_closing_epoch'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor caret exhaustion preserves a non-collapsed selection",
       test_caret_revision_exhaustion_preserves_selection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor caret revision exhaustion preserves atomic publication",
       test_caret_revision_exhaustion_is_atomic'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor distance cleanup retains ambiguous dependent ownership",
       test_distance_measurement_quarantine'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor distance measurement rejects changed text-scale authority",
       test_distance_scale_publication'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor logical-distance wheel uses unequal line heights",
       test_distance_wheel_unequal_heights'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor shared line-layout failure preserves cleanup ownership",
       test_line_layout_failure_ownership'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor line wheel advances its semantic viewport",
       test_vertical_line_wheel_dispatch'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel bursts preserve bounded large-offset intent",
       test_line_wheel_bursts_and_large_offsets'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel resumes long discovery under Session saturation",
       test_line_wheel_pending_and_saturation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel cannot adopt a newer viewport request",
       test_line_wheel_stale_publication'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel bounds and retirement preserve ownership",
       test_line_wheel_limits_and_teardown'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel invalidation rejects stale publication",
       test_line_wheel_invalidation'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel staging budgets terminate without spin",
       test_line_wheel_staging_budget'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor wheel continuation drains during Session shutdown",
       test_line_wheel_session_shutdown'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor retained Hold addresses 4 GiB and 4 TiB positions",
       test_large_offsets_and_retained_document'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor stable shaping grid preserves UTF-8 boundaries",
       test_utf8_segment_grid_and_ceiling'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor staging crosses bounded document fragmentation",
       test_fragmented_staging_and_render'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor dense and empty lines preserve bounded viewport geometry",
       test_dense_lines_residual_and_repeated_viewport'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor paragraph entry ceiling publishes atomically",
       test_paragraph_entry_limit_is_atomic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor newline-free 4 TiB discovery is bounded",
       test_newline_free_4tib_discovery_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor aggregate staged-text ceiling publishes atomically",
       test_aggregate_staged_text_limit_is_atomic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor staging releases LCBS and rejects stale revision",
       test_stale_revision_and_LCBS_release'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor rejects stale text-scale publication",
       test_text_scale_transition_rejects_stale_publication'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor teardown rejects retained in-flight publication",
       test_destroy_while_staging'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor semantic vertical navigation clamps bounded anchors",
       test_semantic_vertical_navigation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor large-offset navigation resumes long predecessors",
       test_large_offset_and_pending_vertical_navigation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor alternating vertical navigation remains bounded",
       test_alternating_vertical_navigation_stays_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor navigation rejects stale geometry and teardown",
       test_vertical_navigation_races_and_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor caret maps UTF-16 hits and clamps visible lines",
       test_caret_hit_mapping_and_line_clamping'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor caret preserves large offsets and stable long-line segments",
       test_caret_large_offsets_and_stable_long_segment'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor caret rejects stale document geometry Theme and teardown",
       test_caret_stale_races_and_teardown'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor repeated caret hits release temporary layouts",
       test_repeated_caret_hits_release_temporary_layouts'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor semantic input window is viewport-independent",
       test_input_window_staging_is_viewport_independent'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor input snapshot authority tracks focus and document",
       test_input_snapshot_authority_tracks_focus_and_document'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor Cim key text and callback ingress shares bounded authority",
       test_cim_ingress_integration'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor Cim-declined XKB key commits through text ingress",
       test_unconsumed_xkb_printable_key_commits_text'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor Cim-declined edit keys use bounded text authority",
       test_unconsumed_edit_keys_use_bounded_text_authority'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor Window focus projects exact Cim input-context authority",
       test_window_cim_focus_projection'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor repeated focus asynchronously stages its initial viewport",
       test_repeated_window_focus_stages_initial_viewport'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor composition projection is bounded and overflow-safe",
       test_composition_projection_is_bounded_and_overflow_safe'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor composition changes asynchronously restage and re-anchor viewport",
       test_composition_change_restages_and_reanchors_viewport'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor stale admitted restage revokes transition frame",
       test_admitted_restage_stale_failure_revokes_transition_frame'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor stale restage preserves newer complete publication",
       test_stale_restage_preserves_newer_complete_publication'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor composition presentation paints local selection and attributes",
       test_composition_presentation_paints_local_ranges'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor projected viewport stages composition without hidden bytes",
       test_projected_viewport_stages_composition_without_hidden_bytes'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor composition projection read skips hidden range",
       test_composition_projection_read_skips_hidden_range'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor transaction atomically commits document and input",
       test_text_transaction_commits_document_and_input_atomically'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor transaction rejects post-edit scalar split",
       test_text_transaction_rejects_post_edit_scalar_split'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor transaction preserves external storage failure",
       test_text_transaction_preserves_external_storage_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor transaction rejects document change after snapshot",
       test_text_transaction_rejects_document_change_after_snapshot'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor semantic input window rejects stale document revision",
       test_input_window_staging_rejects_stale_revision'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor asynchronous caret admission is ordered and bounded",
       test_async_caret_admission_is_ordered_and_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor keyboard caret navigation is scalar-safe and bounded",
       test_keyboard_caret_navigation_is_bounded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Text_Editor asynchronous caret teardown drains through Session shutdown",
       test_async_caret_teardown_and_session_shutdown'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor later segments share bounded complete-row placement",
       test_later_segment_navigation'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor adversarial cell geometry preserves publication",
       test_adversarial_cell_geometry'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor invalid provider geometry is a contract error",
       test_invalid_provider_geometry'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor nonempty zero-width cells remain reachable",
       test_zero_width_middle_cell'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor later cells preserve UTF-8 and extreme offsets",
       test_later_segment_utf8_boundaries'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor exact paragraph cap accepts proven EOF",
       test_exact_paragraph_cap_at_eof'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor later-cell resource limits preserve publication",
       test_later_segment_resource_limits'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor later paragraphs preserve the first row height",
       test_later_segment_row_heights'Access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Text_Editor later-cell composition uses complete rows",
       test_later_segment_composition'Access);
  end run;

end Tests.Text_Editor;
