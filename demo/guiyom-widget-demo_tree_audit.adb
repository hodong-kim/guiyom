-- ============================================================================
-- guiyom-widget-demo_tree_audit.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Tags;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Streams.Stream_IO;
with Ada.Strings.Fixed;
with Guiyom.Theme.Guiyom;
with Ada.Environment_Variables;
with Guiyom_Test_Thread_CPU;
with Guiyom_Test_Heap_Snapshot;
with Ada.Real_Time;
with Clair.Event_Loop;
with Clair.Status;
with Interfaces;
with GNAT.OS_Lib;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Text_Layout_Factory;
with Guiyom.Widget.Window_Impl;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Scroll_Bar;
with Guiyom.Widget.Scroll_Bar.Prepared;
with Ada.Text_IO;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Boundary_Lifetime;
with Guiyom.Widget.Scroll.Prepared;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Scroll_Viewport.Prepared;

package body Guiyom.Widget.Demo_Tree_Audit is
  use type Ada.Tags.Tag;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  -- Audit-only, stack-resident ceiling; it does not change Window admission.
  MAX_AUDIT_NODES : constant Positive := 1_024;
  MAX_AUDIT_DEPTH : constant Positive := 64;
  type Page_Ordinal is range -1 ..
    Guiyom_Demo.Page_Id'Pos(Guiyom_Demo.Page_Id'Last);

  type Snapshot_Node is record
    tag : Ada.Tags.Tag := Ada.Tags.No_Tag;
    parent : Natural := 0;
    position : Natural := 0;
    depth : Natural := 0;
    page : Page_Ordinal := -1;
    visible : Boolean := False;
  end record;
  type Snapshot_Array is array
    (Positive range 1 .. MAX_AUDIT_NODES) of Snapshot_Node;
  MAX_AUDIT_VIEWPORTS : constant Positive := 7;
  type Viewport_Array is array (Positive range 1 .. MAX_AUDIT_VIEWPORTS)
    of Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;

  procedure print
    (root : not null Widget_Access;
     pages : Guiyom_Demo.Page_Array)
  is
    entries : Snapshot_Array;
    count : Natural := 0;
    maximum_depth : Natural := 0;
    token : Boundary_Lease;
    viewports : Viewport_Array := [others => null];
    viewport_count : Natural := 0;

    procedure capture
      (node : not null Widget_Access;
       parent : Widget_Access;
       parent_index, position, depth : Natural;
       inherited_page : Page_Ordinal)
    is
      page : Page_Ordinal := inherited_page;
      index : Positive;
      child_position : Natural := 0;
    begin
      if count = MAX_AUDIT_NODES or else depth > MAX_AUDIT_DEPTH then
        raise Constraint_Error with "Demo tree audit budget exhausted";
      end if;
      if (parent /= null and then node.parent /= parent) or else
        node.is_lock_boundary or else
        node.cached_lock_target /= root.cached_lock_target or else
        not Guiyom.Boundary_Lifetime."="
          (node.cached_lock_generation, root.cached_lock_generation) or else
        node.lifecycle_state /=
          Guiyom.Protocol.Widget_Lifecycle.Alive or else
        node.reclaim_requested
      then
        raise Program_Error with "Demo tree audit owner/lifetime mismatch";
      end if;
      for p in Guiyom_Demo.Page_Id loop
        if pages(p) = node then
          if inherited_page /= -1 then
            raise Program_Error with "Demo page nested inside another page";
          end if;
          page := Guiyom_Demo.Page_Id'Pos(p);
        end if;
      end loop;
      if node.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
        if viewport_count = MAX_AUDIT_VIEWPORTS then
          raise Constraint_Error with "Demo audit Viewport budget exhausted";
        end if;
        viewport_count := viewport_count + 1;
        viewports(viewport_count) :=
          Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(node);
      end if;
      count := count + 1;
      index := count;
      maximum_depth := Natural'Max(maximum_depth, depth);
      entries(index) :=
        (tag => node.all'Tag, parent => parent_index,
         position => position, depth => depth,
         page => page, visible => node.is_visible);
      for child of node.children loop
        child_position := child_position + 1;
        if child = null then
          raise Program_Error with "Demo tree contains null child";
        end if;
        capture(child, node, index, child_position, depth + 1, page);
      end loop;
    end capture;
  begin
    -- Capture only fixed-size scalar values while the original LCBS is held.
    -- Never emit Text_IO, call Providers, or retain borrowed Widgets past it.
    root.acquire(token);
    begin
      capture(root, null, 0, 1, 0, -1);
      if viewport_count /= MAX_AUDIT_VIEWPORTS then
        raise Program_Error with "Demo audit Viewport count changed";
      end if;
      declare
        pairs : Guiyom.Widget.Scroll.Prepared.Context_Pairs
          (1 .. MAX_AUDIT_VIEWPORTS);
        guard : Guiyom.Widget.Scroll.Prepared.Multi_Guard;
      begin
        for i in pairs'Range loop
          pairs(i) :=
            (horizontal => viewports(i).get_horizontal_scroll_context,
             vertical => viewports(i).get_vertical_scroll_context);
        end loop;
        -- The original LCBS keeps all borrowed owners alive. This is an
        -- observation-only 14-axis proof with the production lock order.
        Guiyom.Widget.Scroll.Prepared.acquire_pairs(pairs, guard);
        for i in pairs'Range loop
          declare
            observed : constant Guiyom.Widget.Scroll.Prepared.Pair_Observation
              := Guiyom.Widget.Scroll.Prepared.observe_pair(guard, i);
            pragma Unreferenced(observed);
          begin
            null;
          end;
        end loop;
        Guiyom.Widget.Scroll.Prepared.release_pairs(guard);
      end;
    exception
      when others =>
        Guiyom.Widget.release(token);
        raise;
    end;
    Guiyom.Widget.release(token);

    Ada.Text_IO.Put_Line
      ("DD08_ROOT|" & count'Image & "|" & maximum_depth'Image);
    Ada.Text_IO.Put_Line
      ("DD08_AXES|" & viewport_count'Image & "|" &
       Natural'Image(2 * viewport_count));
    for p in Guiyom_Demo.Page_Id loop
      declare
        id : constant Page_Ordinal := Guiyom_Demo.Page_Id'Pos(p);
        page_nodes : Natural := 0;
      begin
        for i in 1 .. count loop
          if entries(i).page = id then
            page_nodes := page_nodes + 1;
          end if;
        end loop;
        if page_nodes = 0 then
          raise Program_Error with "Demo page absent from Window tree";
        end if;
        Ada.Text_IO.Put_Line
          ("DD08_PAGE|" & Guiyom_Demo.Page_Id'Image(p) &
           "|" & page_nodes'Image);
      end;
    end loop;
    for i in 1 .. count loop
      declare
        item : Snapshot_Node renames entries(i);
      begin
        Ada.Text_IO.Put_Line
          ("DD08_NODE|" & i'Image & "|" & item.parent'Image &
           "|" & item.position'Image & "|" & item.depth'Image &
           "|" & item.page'Image & "|" &
           Boolean'Image(item.visible) & "|" &
           Ada.Tags.Expanded_Name(item.tag));
      end;
    end loop;
  end print;
  -- Only fixed phase tokens and Page_Id images reach this helper. All callers
  -- are outside Widget and Scroll-axis guards; requests complete synchronously.
  procedure write_heap_phase (filename : String) is
  begin
    if not Ada.Environment_Variables.Exists("GUIYOM_DD08_MASSIF_DIR") or else
      not Guiyom_Test_Heap_Snapshot.available
    then
      raise Program_Error with "Demo heap observer unavailable";
    end if;
    Guiyom_Test_Heap_Snapshot.write_snapshot
      (Ada.Environment_Variables.Value("GUIYOM_DD08_MASSIF_DIR") &
       "/" & filename & ".massif");
  end write_heap_phase;

  procedure observations_closed (mode : Observation_Mode) is
  begin
    case mode is
      when Functional_Only => null;
      when Transition_Retained =>
        write_heap_phase("application-closed");
        Ada.Text_IO.Put_Line
          ("DD08_TRANSITION_HEAP|application-closed|3|18|-1|-1|-1|CLOSED");
        Ada.Text_IO.Put_Line("DD08_TRANSITION_PASS");
      when Native_Transitions | Native_Campaign | Transition_CPU =>
        Ada.Text_IO.Put_Line("DD08_TRANSITION_PASS");
      when Caller_CPU => Ada.Text_IO.Put_Line("DD08_DEMO_CPU_PASS");
      when Requested_Live =>
        write_heap_phase("application-closed");
        Ada.Text_IO.Put_Line
          ("DD08_DEMO_HEAP|application-closed|NONE|-1|-1|-1|0");
        Ada.Text_IO.Put_Line("DD08_DEMO_HEAP_PASS");
    end case;
  end observations_closed;

  procedure probe_admission (mode : Observation_Mode := Functional_Only) is
    package Windows renames Guiyom.Widget.Window_Impl;
    package Bridge renames Guiyom.Session.Widget_Bridge;
    package Axes renames Guiyom.Widget.Scroll;
    package Bars renames Guiyom.Widget.Scroll_Bar;
    use type Guiyom.Text_Layout_Factory.Factory_Access;
    use type Guiyom.Session.Context_Access;
    use type Axes.Context_Access;
    use type Axes.Snapshot;
    -- Diagnostic storage only; neither bound changes production admission.
    MAX_AXES : constant := 32;
    type Node_State is record
      address, parent : Widget_Access := null;
      tag : Ada.Tags.Tag := Ada.Tags.No_Tag;
      revision : Interfaces.Unsigned_64 := 0;
      visible : Boolean := False;
      geometry : Guiyom.Rect;
      measurement : Guiyom.Measure_Result;
      axis, second_axis : Natural := 0;
    end record;
    type Node_States is array (Positive range 1 .. MAX_AUDIT_NODES)
      of Node_State;
    type Axis_State is record
      context : Axes.Context_Access := null;
      value : Axes.Snapshot;
      revision : Interfaces.Unsigned_64 := 0;
    end record;
    type Axis_States is array (Positive range 1 .. MAX_AXES) of Axis_State;
    type State is record
      nodes : Node_States;
      axes : Axis_States;
      count, axis_count, views, lists, bars, rows, manual_axis : Natural := 0;
      unverified_manual_bar : Natural := 0;
      navigation_ready : Boolean := False;
    end record;
    context : Guiyom.Session.Context_Access;
    identity : Guiyom.Window_Identity;
    owner : Widget_Access;
    ref : Windows.Ref;
    call_lease : Bridge.Window_Call_Lease;
    call_held : Boolean := False;
    before, after : State;
    width, height : Guiyom.Coord;
    transition_cost : constant Boolean := mode in Transition_CPU | Transition_Retained;
    transitioning : constant Boolean := mode in Native_Transitions | Native_Campaign
      | Transition_CPU | Transition_Retained;
    cost_sequence : Natural := 0;
    transition_refused : Boolean := False;
    transition_settle_passes : Natural := 0;

    procedure require (ok : Boolean; message : String) is
    begin
      if not ok then
        raise Program_Error with "Demo admission probe: " & message;
      end if;
    end require;

    procedure release_call is
    begin
      if call_held then
        call_held := False;
        begin
          Bridge.release_window_call(call_lease);
        exception
          when others => GNAT.OS_Lib.OS_Exit(1);
        end;
      end if;
    end release_call;

    procedure wait_for_native_realization is
      use type Ada.Real_Time.Time;
      use type Clair.Status.Code;
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(10);
      ready, dispatched : Boolean;
      calls : Natural := 0;
      status : Clair.Status.Code;
    begin
      -- Main registered its ordinary Session Event_Source and owns cleanup.
      -- Each iteration delivers actual native events through the existing loop.
      loop
        Bridge.acquire_window_call(context.all, identity, owner, call_lease);
        call_held := True;
        ref := Windows.from_widget(owner);
        ready := Windows.test_is_realized(ref, call_lease) and then
          Windows.get_width(ref, call_lease) > 0 and then
          Windows.get_height(ref, call_lease) > 0;
        release_call;
        exit when ready;
        require(Ada.Real_Time.Clock < deadline, "native realization timeout");
        -- No Registry call lease, Widget guard or axis guard crosses dispatch.
        status := Clair.Event_Loop.iterate
          (Guiyom_Demo.app.main_loop, timeout => 10, dispatched => dispatched);
        require(status = Clair.Status.OK, "native event iteration failed");
        if dispatched then calls := calls + 1; end if;
      end loop;
      Ada.Text_IO.Put_Line("DD08_ADMISSION_NATIVE_READY|" & calls'Image);
    end wait_for_native_realization;

    procedure snapshot (result : out State) is
      token : Boundary_Lease;
      locked : Boolean := False;
      main_seen : Boolean := False;
      manual_bar : Widget_Access := null;
      failed_index : Natural := 0;
      failed_code : Natural := 0;
      procedure metadata_require (condition : Boolean; code : Positive) is
      begin
        if not condition then
          failed_index := result.count + 1;
          failed_code := code;
          raise Program_Error with "DD08 admission original root metadata";
        end if;
      end metadata_require;
      procedure unlock is
      begin
        if locked then
          locked := False;
          begin
            Guiyom.Widget.release(token);
          exception
            when others => GNAT.OS_Lib.OS_Exit(1);
          end;
        end if;
      end unlock;
      procedure visit (node, parent : Widget_Access; depth : Natural) is
        shared : Boolean;
      begin
        metadata_require(node /= null and then result.count < MAX_AUDIT_NODES
          and then depth <= MAX_AUDIT_DEPTH, 1);
        -- Boundary roots deliberately have no cached publication to themselves.
        -- Prove the actual held boundary, then each descendant publication,
        -- before reading logical state under that original boundary authority.
        node.boundary_publication_mutex.lock;
        begin
          if node = owner then
            shared := node.is_lock_boundary and then token.target = owner
              and then Guiyom.Boundary_Lifetime."="
                (token.generation, Guiyom.Boundary_Lifetime.current_generation
                   (owner.boundary_lifetime, owner.all'Address));
          else
            shared := not node.is_lock_boundary and then
              node.cached_lock_target = owner and then
              Guiyom.Boundary_Lifetime."="
                (node.cached_lock_generation, token.generation);
          end if;
        exception
          when others =>
            node.boundary_publication_mutex.unlock;
            raise;
        end;
        node.boundary_publication_mutex.unlock;
        metadata_require(shared, 2);
        metadata_require(node.parent = parent, 3);
        metadata_require
          (node.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive, 4);
        metadata_require(not node.reclaim_requested, 5);
        for i in 1 .. result.count loop
          require(result.nodes(i).address /= node, "duplicate tree member");
        end loop;
        result.count := result.count + 1;
        result.nodes(result.count).address := node;
        result.nodes(result.count).parent := parent;
        if node = Widget_Access(Guiyom_Demo.app.main_layout) then
          require(parent = owner, "main layout not original Window child");
          main_seen := True;
        end if;
        for child of node.children loop
          visit(child, node, depth + 1);
        end loop;
      end visit;
      procedure add_axis
        (item : Axes.Context_Access; index : out Natural) is
        lease : Axes.Context_Lease;
        held : Boolean := False;
        observed : Guiyom.Widget.Scroll.Prepared.Observation;
        procedure release_axis is
        begin
          if held then
            held := False;
            begin
              Axes.release(lease);
            exception
              when others => GNAT.OS_Lib.OS_Exit(1);
            end;
          end if;
        end release_axis;
      begin
        require(item /= null, "null axis owner");
        Axes.acquire(item.all, lease);
        held := True;
        for i in 1 .. result.axis_count loop
          if Guiyom.Widget.Scroll.Prepared.same_context
            (lease, result.axes(i).context.all)
          then
            index := i;
            release_axis;
            return;
          end if;
        end loop;
        require(result.axis_count < MAX_AXES, "diagnostic axis budget");
        observed := Guiyom.Widget.Scroll.Prepared.observe(lease);
        result.axis_count := result.axis_count + 1;
        index := result.axis_count;
        result.axes(result.axis_count).context := item;
        result.axes(result.axis_count).value := observed.value;
        result.axes(result.axis_count).revision := observed.revision;
        release_axis;
      exception
        when others => release_axis; raise;
      end add_axis;
    begin
      result.count := 0;
      result.axis_count := 0;
      result.views := 0;
      result.lists := 0;
      result.bars := 0;
      result.rows := 0;
      result.unverified_manual_bar := 0;
      result.navigation_ready := False;
      owner.acquire(token);
      locked := True;
      visit(owner, null, 0);
      require(main_seen, "main layout absent");
      -- No private type-specific access precedes the complete metadata pass.
      -- Construction may leave real sidebar expansion animations pending.
      -- Only a fresh, fully proved current member authorizes this private query.
      declare
        sidebar : Widget_Access := null;
      begin
        for i in 1 .. result.count loop
          if result.nodes(i).address = Widget_Access(Guiyom_Demo.app.sidebar) then
            sidebar := result.nodes(i).address;
          end if;
        end loop;
        require(sidebar /= null and then sidebar.parent /= null and then
          sidebar.parent.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag and then
          Natural(sidebar.parent.children.length) = 1 and then
          sidebar.parent.children(1) = sidebar, "current sidebar ownership shape");
        result.navigation_ready :=
          Guiyom.Widget.Scroll_Viewport.Prepared.navigation_shape_locked(sidebar);
      end;
      for i in 1 .. result.count loop
        declare
          node : constant Widget_Access := result.nodes(i).address;
        begin
          result.nodes(i).tag := node.all'Tag;
          result.nodes(i).revision := node.layout_input_revision;
          result.nodes(i).visible := node.is_visible;
          result.nodes(i).geometry := node.get_geometry;
          result.nodes(i).measurement := node.get_measure_result;
          result.nodes(i).axis := 0;
          result.nodes(i).second_axis := 0;
          require(node.text_layout_factory = owner.text_layout_factory,
            "mixed original-root text factories");
          if node.all'Tag = Guiyom.Widget.Scroll_Viewport.Object'Tag then
            declare
              view : constant Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access :=
                Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access(node);
            begin
              result.views := result.views + 1;
              add_axis(view.get_horizontal_scroll_context, result.nodes(i).axis);
              add_axis(view.get_vertical_scroll_context, result.nodes(i).second_axis);
            end;
          elsif node.all'Tag = Guiyom.Widget.List_View.Object'Tag then
            result.lists := result.lists + 1;
            result.rows := result.rows + Natural(node.children.length);
            add_axis(Guiyom.Widget.List_View.List_View_Access(node).
              get_vertical_scroll_context, result.nodes(i).axis);
          end if;
        end;
      end loop;
      -- Identify the known manual Bar by current, fully proved tree shape.
      -- The vertical-only Prepared helper cannot prove its horizontal binding.
      declare
        page : Widget_Access := null;
        row : Widget_Access;
      begin
        for i in 1 .. result.count loop
          if result.nodes(i).address =
            Guiyom_Demo.app.pages(Guiyom_Demo.Progress_Scroll_Page)
          then
            page := result.nodes(i).address;
          end if;
        end loop;
        require(page /= null and then Natural(page.children.length) >= 6,
          "manual Bar page shape");
        row := page.children(6);
        require(row.all'Tag = Guiyom.Widget.Layout.Row.Object'Tag and then
          Natural(row.children.length) = 2, "manual Bar Row shape");
        manual_bar := row.children(1);
        require(manual_bar.all'Tag = Bars.Object'Tag, "manual Bar exact tag");
      end;
      -- The application owns this Context throughout the diagnostic call.
      add_axis(Guiyom_Demo.app.manual_scroll'unchecked_access, result.manual_axis);
      for i in 1 .. result.count loop
        if result.nodes(i).tag = Bars.Object'Tag then
          declare
            matches : Natural := 0;
          begin
            result.bars := result.bars + 1;
            for j in 1 .. result.axis_count loop
              if Guiyom.Widget.Scroll_Bar.Prepared.targets_context_locked
                (Bars.Scroll_Bar_Access(result.nodes(i).address),
                 result.axes(j).context)
              then
                matches := matches + 1;
                result.nodes(i).axis := j;
              end if;
            end loop;
            if result.nodes(i).address = manual_bar then
              require(matches = 0 and then result.unverified_manual_bar = 0,
                "manual Bar unexpectedly matches vertical binding proof");
              result.unverified_manual_bar := i;
              -- axis stays zero: construction provenance is not an observed
              -- runtime Context identity proof for this horizontal Bar.
            else
              require(matches = 1, "Bar axis missing or ambiguous");
            end if;
          end;
        end if;
      end loop;
      require(result.unverified_manual_bar /= 0, "manual Bar absent");
      unlock;
    exception
      when others =>
        unlock;
        -- Fixed scalar diagnostics only; never print under the root guard.
        if failed_code /= 0 then
          Ada.Text_IO.Put_Line("DD08_ADMISSION_METADATA_FAILURE|" &
            failed_index'Image & "|" & failed_code'Image);
        end if;
        raise;
    end snapshot;

    procedure wait_for_navigation_settlement is
      use type Ada.Real_Time.Time;
      use type Clair.Status.Code;
      deadline : constant Ada.Real_Time.Time :=
        Ada.Real_Time.Clock + Ada.Real_Time.Seconds(10);
      ready, dispatched : Boolean;
      calls : Natural := 0;
      status : Clair.Status.Code;
    begin
      loop
        Bridge.acquire_window_call(context.all, identity, owner, call_lease);
        call_held := True;
        ref := Windows.from_widget(owner);
        ready := Windows.test_is_realized(ref, call_lease) and then
          Windows.get_width(ref, call_lease) > 0 and then
          Windows.get_height(ref, call_lease) > 0;
        if ready then
          snapshot(before);
          ready := before.navigation_ready;
        end if;
        release_call;
        exit when ready;
        require(Ada.Real_Time.Clock < deadline, "native sidebar settlement timeout");
        -- Both snapshot's root guard and the Registry call lease are gone.
        -- Existing native animation dispatch establishes readiness itself.
        status := Clair.Event_Loop.iterate
          (Guiyom_Demo.app.main_loop, timeout => 10, dispatched => dispatched);
        require(status = Clair.Status.OK, "sidebar event iteration failed");
        if dispatched then calls := calls + 1; end if;
      end loop;
      Ada.Text_IO.Put_Line("DD08_ADMISSION_NAVIGATION_READY|" & calls'Image);
    end wait_for_navigation_settlement;

    procedure report (phase : String; value : State) is
    begin
      Ada.Text_IO.Put_Line("DD08_ADMISSION_CENSUS|" & phase & "|" &
        value.count'Image & "|" & Natural'Image(value.count - 1) & "|" &
        value.views'Image & "|" & value.lists'Image & "|" &
        value.axis_count'Image & "|" & value.bars'Image & "|" &
        value.rows'Image & "|" & value.manual_axis'Image);
      Ada.Text_IO.Put_Line("DD08_ADMISSION_MANUAL_BAR_UNVERIFIED|" & phase &
        "|" & value.unverified_manual_bar'Image);
      for i in 1 .. value.axis_count loop
        Ada.Text_IO.Put_Line("DD08_ADMISSION_AXIS|" & phase & "|" &
          i'Image & "|" & value.axes(i).revision'Image & "|" &
          value.axes(i).value.offset'Image & "|" &
          value.axes(i).value.viewport_extent'Image & "|" &
          value.axes(i).value.content_extent'Image & "|" &
          value.axes(i).value.line_step'Image);
      end loop;
      for i in 1 .. value.count loop
        if value.nodes(i).axis /= 0 then
          Ada.Text_IO.Put_Line("DD08_ADMISSION_BINDING|" & phase & "|" &
            i'Image & "|" & value.nodes(i).axis'Image & "|" &
            value.nodes(i).second_axis'Image & "|" &
            Ada.Tags.Expanded_Name(value.nodes(i).tag));
        end if;
      end loop;
    end report;

    procedure semantic_parity (expected, actual : State; phase : String) is
    begin
      require(expected.count = actual.count and then
        expected.axis_count = actual.axis_count and then
        expected.unverified_manual_bar = actual.unverified_manual_bar,
        "GREEN census changed: " & phase);
      for i in 1 .. expected.count loop
        if expected.nodes(i).address /= actual.nodes(i).address or else
          expected.nodes(i).parent /= actual.nodes(i).parent or else
          expected.nodes(i).tag /= actual.nodes(i).tag or else
          expected.nodes(i).visible /= actual.nodes(i).visible or else
          expected.nodes(i).geometry /= actual.nodes(i).geometry or else
          expected.nodes(i).measurement /= actual.nodes(i).measurement or else
          expected.nodes(i).axis /= actual.nodes(i).axis or else
          expected.nodes(i).second_axis /= actual.nodes(i).second_axis
        then
          Ada.Text_IO.Put_Line("DD08_ADMISSION_GREEN_NODE_FAILURE|" & phase &
            "|" & i'Image);
          raise Program_Error with "Demo admission GREEN Legacy parity";
        end if;
      end loop;
      for i in 1 .. expected.axis_count loop
        require(expected.axes(i).context = actual.axes(i).context and then
          expected.axes(i).value = actual.axes(i).value,
          "GREEN axis scalar parity: " & phase & i'Image);
      end loop;
    end semantic_parity;

    procedure observe_heap
      (phase, page : String; value : State; warm_calls : Natural := 0)
    is
    begin
      if mode /= Requested_Live then return; end if;
      write_heap_phase
        (if page = "NONE" then phase else phase & "-" & page);
      Ada.Text_IO.Put_Line("DD08_DEMO_HEAP|" & phase & "|" & page & "|" &
        Natural'Image(value.count - 1) & "|" & value.rows'Image & "|" &
        value.axis_count'Image & "|" & warm_calls'Image);
    end observe_heap;

    procedure require_warm_unchanged is
    begin
      snapshot(after);
      require(before.count = after.count and then
        before.axis_count = after.axis_count and then
        before.unverified_manual_bar = after.unverified_manual_bar,
        "GREEN warm census changed");
      for i in 1 .. before.count loop
        require(before.nodes(i) = after.nodes(i), "GREEN warm Widget changed");
      end loop;
      for i in 1 .. before.axis_count loop
        require(before.axes(i) = after.axes(i), "GREEN warm axis changed");
      end loop;
    end require_warm_unchanged;

    procedure observe_transition_heap
      (phase : String; cycle, sequence : Natural; value : State; outcome : String)
    is
      suffix : constant String :=
        (if phase = "restored" then "-" & Ada.Strings.Fixed.Trim(cycle'Image, Ada.Strings.Both)
         else "");
    begin
      if mode /= Transition_Retained then return; end if;
      -- The complete snapshot has already released its Widget and axis guards.
      -- These are restored endpoints, not per-transition peaks or warm deltas.
      write_heap_phase(phase & suffix);
      Ada.Text_IO.Put_Line("DD08_TRANSITION_HEAP|" & phase & "|" & cycle'Image &
        "|" & sequence'Image & "|" & Natural'Image(value.count - 1) &
        "|" & value.rows'Image & "|" & value.axis_count'Image & "|" & outcome);
    end observe_transition_heap;

    procedure attempt (phase : String; warm_count : Natural := 3) is
      prepared, deferred : Boolean;
      settle_passes : Natural := 0;

      procedure cpu_record
        (kind, outcome : String; calls : Positive; cpu_nanoseconds, resolution : Long_Long_Integer) is
      begin
        Ada.Text_IO.Put_Line("DD08_TRANSITION_CPU|" & cost_sequence'Image &
          "|" & phase & "|" & kind & "|" & outcome & "|" & calls'Image &
          "|" & cpu_nanoseconds'Image & "|" & resolution'Image);
      end cpu_record;

      procedure prepare_once (kind : String) is
        started, stopped, resolution : Long_Long_Integer;
      begin
        if mode = Transition_CPU then
          require(Guiyom_Test_Thread_CPU.available, "native caller CPU observer unavailable");
          resolution := Guiyom_Test_Thread_CPU.reported_resolution_nanoseconds;
          require(resolution > 0, "invalid native CPU resolution");
          started := Guiyom_Test_Thread_CPU.now_nanoseconds;
          require(started >= 0, "negative native CPU sample");
        end if;
        Windows.test_prepare_label_root_layout(ref, call_lease, prepared, deferred);
        if mode = Transition_CPU then
          stopped := Guiyom_Test_Thread_CPU.now_nanoseconds;
          require(stopped >= started, "native CPU clock moved backwards");
          cpu_record(kind, (if prepared then "ADMITTED" else "REFUSED"),
                     1, stopped - started, resolution);
        end if;
      end prepare_once;
    begin
      transition_refused := False;
      transition_settle_passes := 0;
      snapshot(before);
      if not transitioning then report(phase, before); end if;
      require(before.navigation_ready, "settled sidebar premise changed");
      if transitioning and then before.count - 1 > MAX_PREPARED_TREE_NODES then
        -- The retained real pool may exceed the unchanged production budget.
        -- Prove a single clean refusal, not warm admission or forced shrinkage.
        Windows.invalidate_layout(ref, call_lease);
        snapshot(after);
        semantic_parity(before, after, phase & "-capacity-invalidate");
        before := after;
        require(Windows.test_is_layout_pending(ref, call_lease), "capacity obligation missing");
        prepare_once("POST_LEGACY_PREPARE");
        require(not prepared and then not deferred and then
          Windows.test_is_layout_pending(ref, call_lease), "unclean capacity refusal");
        require_warm_unchanged;
        transition_refused := True;
        return;
      end if;
      require(before.count - 1 <= MAX_PREPARED_TREE_NODES,
        "GREEN actual census exceeds approved global budget");
      -- The immediately preceding real Legacy layout is the scalar oracle.
      -- POST_LEGACY_PREPARE times this invalidated Prepared call, not the first
      -- native Theme/resize cold work: native readiness may already paint/layout.
      Windows.invalidate_layout(ref, call_lease);
      snapshot(after);
      semantic_parity(before, after, phase & "-invalidate");
      require(Windows.test_is_layout_pending(ref, call_lease),
        "GREEN cold invalidation missing");
      -- No diagnostic Widget or axis guard spans a real preparation attempt.
      prepare_once("POST_LEGACY_PREPARE");
      if not prepared or else deferred then
        Ada.Text_IO.Put_Line("DD08_ADMISSION_GREEN_COLD_FLAGS|" & phase &
          "|prepared=" & prepared'Image & "|deferred=" & deferred'Image &
          "|pending=" & Boolean'Image(Windows.test_is_layout_pending(ref, call_lease)));
      end if;
      require(prepared and then not deferred, "GREEN cold admission: " & phase);
      snapshot(after);
      semantic_parity(before, after, phase & "-cold");
      if Windows.test_is_layout_pending(ref, call_lease) then
        -- Actual offset notification may leave a fresh root obligation. This
        -- separately counted pass is not warm and is never an unbounded retry.
        settle_passes := 1;
        prepare_once("SETTLE");
        require(prepared and then not deferred, "GREEN settle admission: " & phase);
        snapshot(after);
        semantic_parity(before, after, phase & "-settle");
      end if;
      require(not Windows.test_is_layout_pending(ref, call_lease),
        "GREEN root did not settle: " & phase);
      before := after;
      if warm_count > 0 then observe_heap("cold", phase, before); end if;
      if mode = Functional_Only or else (transitioning and then not transition_cost) then
        for iteration in 1 .. warm_count loop
          Windows.test_prepare_label_root_layout(ref, call_lease, prepared, deferred);
          require(prepared and then not deferred and then
            not Windows.test_is_layout_pending(ref, call_lease),
            "GREEN warm admission: " & phase);
          require_warm_unchanged;
        end loop;
      elsif warm_count > 0 then
        declare
          use type Ada.Real_Time.Time;
          start_wall : Ada.Real_Time.Time;
          start_cpu, stop_cpu, resolution, wall_ns : Long_Long_Integer;
        begin
          if mode in Caller_CPU | Transition_CPU then
            require(Guiyom_Test_Thread_CPU.available,
              "native caller CPU observer unavailable");
            resolution := Guiyom_Test_Thread_CPU.reported_resolution_nanoseconds;
            require(resolution > 0, "invalid native CPU resolution");
            start_wall := Ada.Real_Time.Clock;
            start_cpu := Guiyom_Test_Thread_CPU.now_nanoseconds;
            require(start_cpu >= 0, "negative native CPU sample");
          end if;
          -- Caller warm-loop CPU includes these loop/control/flag checks.
          -- Full census, reporting and heap requests remain outside the interval.
          for iteration in 1 .. warm_count loop
            Windows.test_prepare_label_root_layout(ref, call_lease, prepared, deferred);
            if not prepared or else deferred or else
              Windows.test_is_layout_pending(ref, call_lease)
            then raise Program_Error with "Demo measured warm admission changed";
            end if;
          end loop;
          if mode in Caller_CPU | Transition_CPU then
            stop_cpu := Guiyom_Test_Thread_CPU.now_nanoseconds;
            require(stop_cpu >= start_cpu, "native CPU clock moved backwards");
            wall_ns := Long_Long_Integer
              (Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - start_wall) * 1.0E9);
            require(wall_ns >= 0, "wall clock moved backwards");
            require_warm_unchanged;
            if mode = Transition_CPU then
              cpu_record("WARM", "ADMITTED", warm_count, stop_cpu - start_cpu, resolution);
            else
              Ada.Text_IO.Put_Line("DD08_DEMO_CPU|" & phase & "|" &
                warm_count'Image & "|" & Long_Long_Integer'Image(stop_cpu - start_cpu) &
                "|" & resolution'Image & "|" & wall_ns'Image);
            end if;
          else
            require_warm_unchanged;
          end if;
          observe_heap("warm", phase, after, warm_count);
        end;
      end if;
      transition_settle_passes := settle_passes;
      if not transitioning then
        Ada.Text_IO.Put_Line("DD08_ADMISSION_GREEN_PAGE|" & phase & "|" &
          settle_passes'Image & "|" & warm_count'Image);
      end if;
    end attempt;

    procedure layout is
      limits : constant Guiyom.Measure_Constraints :=
        (horizontal => (Guiyom.Extent(width),
                         Guiyom.finite_limit(Guiyom.Extent(width))),
         vertical => (Guiyom.Extent(height),
                       Guiyom.finite_limit(Guiyom.Extent(height))));
    begin
      Windows.measure(ref, call_lease, limits);
      Windows.arrange(ref, call_lease, (0, 0, width, height));
    end layout;

    procedure transition_campaign is
      use type Ada.Real_Time.Time;
      use type Clair.Status.Code;
      use type Ada.Directories.File_Kind;
      use type GNAT.OS_Lib.File_Descriptor;
      original_theme : constant Guiyom.Theme.Definition := owner.get_theme;
      original_observed : constant Guiyom.Optional_Client_Size :=
        Windows.get_observed_client_size(ref, call_lease);
      original_size : Guiyom.Size;
      original_scales : constant Guiyom.Scale_Set := Windows.get_scales(ref, call_lease);
      start : Ada.Real_Time.Time;
      sequence, admitted, refused, maximum_descendants : Natural := 0;
      ipc : constant String := Ada.Environment_Variables.Value
        ("GUIYOM_DD08_TRANSITION_DIR");

      function number (value : Natural) return String is
        (Ada.Strings.Fixed.Trim(value'Image, Ada.Strings.Both));

      function elapsed return Long_Long_Integer is
        (Long_Long_Integer
           (Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - start) * 1.0E9));

      procedure pump is
        dispatched : Boolean;
        status : Clair.Status.Code;
      begin
        require(not call_held, "transition dispatch with a call lease");
        status := Clair.Event_Loop.iterate
          (Guiyom_Demo.app.main_loop, timeout => 10, dispatched => dispatched);
        require(status = Clair.Status.OK, "transition native event failure: status=" &
          status'Image & " dispatched=" & dispatched'Image & " sequence=" & sequence'Image);
      end pump;

      procedure reacquire is
      begin
        require(not call_held, "duplicate transition call lease");
        Bridge.acquire_window_call(context.all, identity, owner, call_lease);
        call_held := True;
        ref := Windows.from_widget(owner);
      end reacquire;

      procedure request_scale (dpi : Positive) is
        stem : constant String := ipc & "/request-" & number(sequence);
        temporary : constant String := stem & ".tmp";
        destination : constant String := stem & ".txt";
        payload : constant String := number(sequence) & "|" & number(dpi) & ASCII.LF;
        fd : GNAT.OS_Lib.File_Descriptor := GNAT.OS_Lib.Invalid_FD;
        closed : Boolean;
        written : Integer;
      begin
        require(not call_held and then not Ada.Directories.Exists(destination),
          "transition request path reused");
        fd := GNAT.OS_Lib.Create_New_File(temporary, GNAT.OS_Lib.Binary);
        require(fd /= GNAT.OS_Lib.Invalid_FD, "transition exclusive request create");
        written := GNAT.OS_Lib.Write(fd, payload'Address, payload'Length);
        declare
          consumed : constant GNAT.OS_Lib.File_Descriptor := fd;
        begin
          fd := GNAT.OS_Lib.Invalid_FD;
          GNAT.OS_Lib.Close(consumed, closed);
        end;
        require(closed and then written = payload'Length, "transition request write/close");
        require(not Ada.Directories.Exists(destination), "transition request collision");
        Ada.Directories.Rename(temporary, destination);
        Ada.Text_IO.Put_Line("DD08_TRANSITION_REQUEST|" & number(sequence) & "|" & number(dpi));
        Ada.Text_IO.Flush;
      exception
        when others =>
          if fd /= GNAT.OS_Lib.Invalid_FD then
            declare
              consumed : constant GNAT.OS_Lib.File_Descriptor := fd;
            begin
              fd := GNAT.OS_Lib.Invalid_FD;
              GNAT.OS_Lib.Close(consumed, closed);
            end;
          end if;
          raise;
      end request_scale;

      procedure wait_for_state (dpi : Positive; requested : Guiyom.Size) is
        use type Ada.Directories.File_Size;
        ack : constant String := ipc & "/ack-" & number(sequence) & ".txt";
        expected : constant String := number(sequence) & "|" & number(dpi);
        deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(10);
        acknowledged : Boolean := False;
        ready : Boolean;
        sampled : Boolean := False;
        navigation_checked, navigation_ready : Boolean := False;
        observed : Guiyom.Optional_Client_Size;
        scales : Guiyom.Scale_Set;
        target_scales : constant Guiyom.Scale_Set :=
          (display_scale => (1, 1),
           text_scale_factor => (if dpi = 192 then (2, 1) else (1, 1)),
           font_scale => (if dpi = 192 then (2, 1) else (1, 1)));
      begin
        loop
          if Ada.Real_Time.Clock >= deadline then
            -- Only copied scalar observations are reported; no call lease is held.
            begin
              Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                "TRANSITION_WAIT_TIMEOUT|seq" & sequence'Image &
                "|ack" & acknowledged'Image & "|sampled" & sampled'Image &
                "|nav_checked" & navigation_checked'Image &
                "|nav_ready" & navigation_ready'Image);
              if sampled then
                Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                  "TRANSITION_WAIT_SCALES|display" & scales.display_scale.numerator'Image &
                  "/" & scales.display_scale.denominator'Image &
                  "|text" & scales.text_scale_factor.numerator'Image &
                  "/" & scales.text_scale_factor.denominator'Image &
                  "|font" & scales.font_scale.numerator'Image &
                  "/" & scales.font_scale.denominator'Image & "|dpi" & dpi'Image);
                Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                  "TRANSITION_WAIT_CLIENT|present" & observed.present'Image &
                  "|requested" & requested.width'Image & "," & requested.height'Image);
                if observed.present then
                  Ada.Text_IO.Put_Line(Ada.Text_IO.Standard_Error,
                    "TRANSITION_WAIT_OBSERVED|" & observed.value.width'Image &
                    "|" & observed.value.height'Image);
                end if;
              end if;
            exception
              when others => null; -- Diagnostic failure cannot replace the timeout.
            end;
            require(False, "transition native acknowledgement timeout");
          end if;
          if not acknowledged and then Ada.Directories.Exists(ack) then
            require(not GNAT.OS_Lib.Is_Symbolic_Link(ack) and then
              Ada.Directories.Kind(ack) = Ada.Directories.Ordinary_File and then
              Ada.Directories.Size(ack) = Ada.Directories.File_Size(expected'Length + 1),
              "transition invalid acknowledgement file");
            declare
              use type Ada.Streams.Stream_Element;
              use type Ada.Streams.Stream_Element_Offset;
              file : Ada.Streams.Stream_IO.File_Type;
              payload : constant String := expected & ASCII.LF;
              buffer : Ada.Streams.Stream_Element_Array
                (1 .. Ada.Streams.Stream_Element_Offset(payload'Length));
              last : Ada.Streams.Stream_Element_Offset;
              close_attempted : Boolean := False;
            begin
              Ada.Streams.Stream_IO.Open(file, Ada.Streams.Stream_IO.In_File, ack);
              Ada.Streams.Stream_IO.Read(file, buffer, last);
              require(last = buffer'Last and then Ada.Streams.Stream_IO.End_Of_File(file),
                "transition malformed acknowledgement size");
              for i in payload'Range loop
                require(buffer(Ada.Streams.Stream_Element_Offset(i)) =
                  Ada.Streams.Stream_Element(Character'Pos(payload(i))),
                  "transition stale/malformed acknowledgement bytes");
              end loop;
              close_attempted := True;
              Ada.Streams.Stream_IO.Close(file);
            exception
              when failure : others =>
                declare
                  primary : Ada.Exceptions.Exception_Occurrence;
                begin
                  Ada.Exceptions.Save_Occurrence(primary, failure);
                  if not close_attempted and then Ada.Streams.Stream_IO.Is_Open(file) then
                    begin
                      Ada.Streams.Stream_IO.Close(file);
                    exception
                      when others => null; -- Failed run; never retry uncertain close.
                    end;
                  end if;
                  Ada.Exceptions.Reraise_Occurrence(primary);
                end;
            end;
            acknowledged := True;
          end if;
          reacquire;
          observed := Windows.get_observed_client_size(ref, call_lease);
          scales := Windows.get_scales(ref, call_lease);
          sampled := True;
          navigation_checked := False;
          navigation_ready := False;
          ready := acknowledged and then observed.present and then
            observed.value = requested and then scales = target_scales;
          if ready then
            snapshot(before);
            navigation_checked := True;
            navigation_ready := before.navigation_ready;
            ready := navigation_ready;
            if ready then
              width := observed.value.width;
              height := observed.value.height;
            end if;
          end if;
          exit when ready; -- Return with the same proved call lease, no dispatch.
          release_call;
          pump;
        end loop;
      end wait_for_state;

      procedure settle_legacy_fallback (phase : String) is
        deadline : constant Ada.Real_Time.Time := Ada.Real_Time.Clock + Ada.Real_Time.Seconds(10);
      begin
        if not transition_refused then return; end if;
        -- The single attempted Prepared transaction already proved unchanged
        -- state and retained obligation. Only real native paint may consume it.
        loop
          require(Ada.Real_Time.Clock < deadline, "native Legacy fallback timeout");
          release_call;
          pump;
          reacquire;
          exit when not Windows.test_is_layout_pending(ref, call_lease);
        end loop;
        snapshot(after);
        semantic_parity(before, after, phase & "-native-fallback");
      end settle_legacy_fallback;

      procedure totals (marker : String; cycle : Positive; active_ns : Long_Long_Integer) is
      begin
        Ada.Text_IO.Put_Line(marker & "|" & number(cycle) & "|" & number(sequence) &
          "|" & active_ns'Image & "|" & number(admitted) & "|" & number(refused) &
          "|" & number(maximum_descendants));
      end totals;
    begin
      require(ipc'Length in 1 .. 4000 and then
        not GNAT.OS_Lib.Is_Symbolic_Link(ipc) and then
        Ada.Directories.Kind(ipc) = Ada.Directories.Directory,
        "invalid transition IPC directory");
      -- The supervisor creates and verifies every component of this private
      -- directory. Only the two producers write their distinct immutable files.
      require(original_observed.present and then original_observed.value.width > 0 and then
        original_observed.value.height > 0, "missing original native client observation");
      original_size := original_observed.value;
      require(original_size.width = width and then original_size.height = height,
        "original native and allocated client sizes disagree");
      require(original_scales = Guiyom.Scale_Set'((1, 1), (1, 1), (1, 1)),
        "transition startup scales must be native1/1");
      if transition_cost then
        Ada.Text_IO.Put_Line("DD08_TRANSITION_COST|" &
          (if mode = Transition_CPU then "CPU" else "RETAINED") & "|3|128");
        snapshot(before);
        observe_transition_heap("native-ready", 0, 0, before, "NATIVE");
      end if;
      release_call;
      start := Ada.Real_Time.Clock;
      for cycle in 1 .. 1_000 loop
        for state in 1 .. 6 loop
          declare
            dpi : constant Positive := (if state in 3 .. 5 then 192 else 96);
            theme : constant Guiyom.Theme.Definition :=
              (if state in 1 | 5 then Guiyom.Theme.Guiyom.light
               elsif state in 2 .. 4 then Guiyom.Theme.Guiyom.dark else original_theme);
            requested : constant Guiyom.Size :=
              (if state = 4 then (640, 480) elsif state = 5 then (1200, 900) else original_size);
            theme_name : constant String :=
              (if state in 1 | 5 then "LIGHT" elsif state in 2 .. 4 then "DARK" else "ORIGINAL");
            scales : Guiyom.Scale_Set;
            request_started : Ada.Real_Time.Time;
            request_wall_ns : Long_Long_Integer;
          begin
            sequence := sequence + 1;
            require(sequence <= 6_000, "transition sequence bound");
            cost_sequence := sequence;
            if transition_cost then request_started := Ada.Real_Time.Clock; end if;
            Guiyom_Demo.app.win.set_theme(theme);
            require(Guiyom_Demo.app.win.request_client_size(requested),
              "native client resize unsupported");
            request_scale(dpi);
            wait_for_state(dpi, requested);
            if transition_cost then
              request_wall_ns := Long_Long_Integer
                (Ada.Real_Time.To_Duration(Ada.Real_Time.Clock - request_started) * 1.0E9);
              require(request_wall_ns >= 0, "native readiness wall clock moved backwards");
            end if;
            scales := Windows.get_scales(ref, call_lease);
            Ada.Text_IO.Put_Line("DD08_TRANSITION_STATE|" & number(sequence) &
              "|" & number(cycle) & "|" & number(state) & "|" & theme_name & "|" & number(dpi) &
              "|" & requested.width'Image & "|" & requested.height'Image &
              "|" & width'Image & "|" & height'Image &
              "|" & scales.display_scale.numerator'Image & "|" & scales.display_scale.denominator'Image &
              "|" & scales.text_scale_factor.numerator'Image & "|" & scales.text_scale_factor.denominator'Image &
              "|" & scales.font_scale.numerator'Image & "|" & scales.font_scale.denominator'Image);
            if transition_cost then
              -- Includes request, IPC, dispatch and strict readiness proof.
              -- It is not caller CPU or an end-user presentation latency.
              Ada.Text_IO.Put_Line("DD08_TRANSITION_WALL|" & number(sequence) &
                "|" & request_wall_ns'Image);
            end if;
            for page in Guiyom_Demo.Page_Id loop
              Guiyom_Demo.app.content.set_visible_child(Guiyom_Demo.app.pages(page));
              layout;
              attempt(Guiyom_Demo.Page_Id'Image(page),
                warm_count => (if transition_cost then 128 else 3));
              settle_legacy_fallback(Guiyom_Demo.Page_Id'Image(page));
              maximum_descendants := Natural'Max(maximum_descendants, after.count - 1);
              if transition_refused then refused := refused + 1; else admitted := admitted + 1; end if;
              Ada.Text_IO.Put_Line("DD08_TRANSITION_PAGE|" & number(sequence) &
                "|" & Guiyom_Demo.Page_Id'Image(page) & "|" &
                (if transition_refused then "CAPACITY_REFUSED" else "ADMITTED") &
                "|" & number(after.count - 1) & "|" & number(after.rows) &
                "|" & number(after.axis_count) & "|" & number(transition_settle_passes) &
                "|" & (if transition_refused then "0" elsif transition_cost then "128" else "3"));
            end loop;
            -- Identical Theme is a real public no-op contract; native serial
            -- retransmission is deliberately not treated as revision identity.
            snapshot(before);
            declare
              was_pending : constant Boolean := Windows.test_is_layout_pending(ref, call_lease);
            begin
              Windows.set_theme(ref, call_lease, theme);
              require_warm_unchanged;
              require(Windows.test_is_layout_pending(ref, call_lease) = was_pending,
                "equal Theme changed pending layout");
            end;
            if state = 6 then
              Guiyom_Demo.app.content.set_visible_child(Guiyom_Demo.app.pages(Guiyom_Demo.Overview_Page));
              layout;
              attempt((if transition_cost then "OVERVIEW_RESTORED" else "overview-restored"),
                warm_count => (if transition_cost then 128 else 3));
              settle_legacy_fallback("overview-restored");
              Ada.Text_IO.Put_Line("DD08_TRANSITION_RESTORED|" & number(cycle) & "|" & number(sequence) &
                "|" & number(after.count - 1) & "|" & number(after.rows) & "|" & number(after.axis_count) &
                "|" & (if transition_refused then "CAPACITY_REFUSED" else "ADMITTED"));
              -- Native resize clamping can legitimately change historical
              -- offsets. Record them; same-input Legacy parity above is the oracle.
              for axis in 1 .. after.axis_count loop
                Ada.Text_IO.Put_Line("DD08_TRANSITION_RESTORED_AXIS|" & number(cycle) &
                  "|" & number(axis) & "|" & after.axes(axis).revision'Image &
                  "|" & after.axes(axis).value.offset'Image &
                  "|" & after.axes(axis).value.viewport_extent'Image &
                  "|" & after.axes(axis).value.content_extent'Image &
                  "|" & after.axes(axis).value.line_step'Image);
              end loop;
              observe_transition_heap("restored", cycle, sequence, after,
                (if transition_refused then "CAPACITY_REFUSED" else "ADMITTED"));
            end if;
            release_call;
          end;
        end loop;
        declare
          active_ns : constant Long_Long_Integer := elapsed;
        begin
          totals("DD08_TRANSITION_CYCLE", cycle, active_ns);
          if mode = Native_Transitions or else
            (transition_cost and then cycle = 3) or else
            (mode = Native_Campaign and then cycle >= 3 and then active_ns >= 300_000_000_000)
          then
            totals("DD08_TRANSITION_DONE", cycle, active_ns);
            return;
          end if;
        end;
      end loop;
      raise Program_Error with "transition campaign cycle bound before duration";
    end transition_campaign;

  begin
    require(Windows.find_owning_window_identity
      (Widget_Access(Guiyom_Demo.app.main_layout), context, identity),
      "missing original Window identity");
    require(context /= null, "missing original Window Session");
    wait_for_native_realization;
    wait_for_navigation_settlement;
    Bridge.acquire_window_call(context.all, identity, owner, call_lease);
    call_held := True;
    ref := Windows.from_widget(owner);
    require(Windows.test_is_realized(ref, call_lease), "unrealized Window");
    require(owner.get_text_layout_factory /= null, "missing Window factory");
    width := Windows.get_width(ref, call_lease);
    height := Windows.get_height(ref, call_lease);
    require(width > 0 and then height > 0, "missing actual client allocation");
    if transitioning then
      transition_campaign;
      return;
    end if;
    if mode /= Functional_Only then
      Ada.Text_IO.Put_Line("DD08_DEMO_WORKLOAD|" & width'Image & "|" &
        height'Image & "|128");
    end if;
    snapshot(before);
    report("native-ready", before);
    observe_heap("native-ready", "NONE", before);
    -- Materialize the actual List before checking every complete page state.
    Guiyom_Demo.app.content.set_visible_child
      (Guiyom_Demo.app.pages(Guiyom_Demo.List_Page));
    layout;
    snapshot(before);
    require(before.lists > 0 and then before.rows > 0,
      "List rows did not materialize through actual Window layout");
    report("green-list-materialized", before);
    observe_heap("list-materialized", "NONE", before);
    for page in Guiyom_Demo.Page_Id loop
      Guiyom_Demo.app.content.set_visible_child(Guiyom_Demo.app.pages(page));
      layout;
      attempt(Guiyom_Demo.Page_Id'Image(page),
        warm_count => (if mode = Functional_Only then 3 else 128));
    end loop;
    Guiyom_Demo.app.content.set_visible_child
      (Guiyom_Demo.app.pages(Guiyom_Demo.Overview_Page));
    layout;
    attempt("overview-restored", warm_count => 0);
    observe_heap("overview-restored", "NONE", after);
    release_call;
    if mode = Functional_Only then
      Ada.Text_IO.Put_Line("DD08_ADMISSION_PROBE_GREEN_PASS");
    end if;
  exception
    when others => release_call; raise;
  end probe_admission;
end Guiyom.Widget.Demo_Tree_Audit;
