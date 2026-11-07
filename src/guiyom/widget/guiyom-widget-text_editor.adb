-- ============================================================================
-- guiyom-widget-text_editor.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Fonts;
with Ada.Unchecked_Deallocation;
with Clair.Log;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Validated_UTF8_Storage;
with Guiyom.Widget.Window;
with Interfaces.C;
with System;
with System.Address_To_Access_Conversions;

package body Guiyom.Widget.Text_Editor is
  use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Progress_Notifier;

  package UString renames Ada.Strings.Unbounded;
  package UTF8_Storage renames Guiyom.Widget.Validated_UTF8_Storage;

  use type Ada.Real_Time.Time;
  use type Ada.Exceptions.Exception_Id;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Widget.Window.Presentation.Selection_Restage_State;
  use type Guiyom.Widget.Window.Presentation.Selection_Restage_Node_Access;
  package Presentation renames Guiyom.Widget.Window.Presentation;
  use type Composition_State_Access;
  use type Guiyom.Protocol.Pointer_Capture.Claim;

  function retain_composition (state : Composition_State_Access) return Boolean
    renames Guiyom.Text_Input.Composition_Storage.retain;

  procedure release_composition (state : in out Composition_State_Access)
  is
    owned : constant Composition_State_Access := state;
  begin
    state := null;
    Guiyom.Text_Input.Composition_Storage.release (owned);
  end release_composition;

  CARET_MINIMUM_PHYSICAL_WIDTH : constant Float := 1.0;
  INPUT_WINDOW_PREFERRED_BEFORE_BYTES :
    constant Guiyom.Text_Document.Offset := 4_096;
  INPUT_WINDOW_PREFERRED_AFTER_BYTES :
    constant Guiyom.Text_Document.Offset := 4_096;

  use type Clair.Status.Code;
  use type Cim.C.Text.Status;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Text_Document.Status;
  use type Guiyom.Events.Mouse_Button_Kind;
  use type Guiyom.Events.Scroll_Unit;
  use type Guiyom.Events.Standard_Key;
  use type Guiyom.Session.Context_Access;
  use type Guiyom.Session_Internals.Blocking_Work_Item_Access;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Text_Affinity;
  use type Guiyom.Text_Layout.Text_Direction;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Text_Input.Selection;
  use type Guiyom.Text_Input.Status;

  IME_CURSOR_RECT_WIDTH : constant Interfaces.C.unsigned := 2;

  package Text_Editor_Conversions is new
    System.Address_To_Access_Conversions (Object'Class);

  function to_text_editor (value : System.Address) return Text_Editor_Access is
  begin
    return Text_Editor_Access (Text_Editor_Conversions.To_Pointer (value));
  end to_text_editor;

  function to_system_address (self : Text_Editor_Access) return System.Address is
  begin
    return Text_Editor_Conversions.To_Address
      (Text_Editor_Conversions.Object_Pointer (self));
  end to_system_address;

  function clamped_c_int (value : Guiyom.Coord) return Interfaces.C.int is
  begin
    if value < Guiyom.Coord (Interfaces.C.int'First) then
      return Interfaces.C.int'First;
    elsif value > Guiyom.Coord (Interfaces.C.int'Last) then
      return Interfaces.C.int'Last;
    end if;
    return Interfaces.C.int (value);
  end clamped_c_int;

  function clamped_c_unsigned
    (value : Guiyom.Physical_Extent) return Interfaces.C.unsigned is
  begin
    if value > Guiyom.Physical_Extent (Interfaces.C.unsigned'Last) then
      return Interfaces.C.unsigned'Last;
    end if;
    return Interfaces.C.unsigned (value);
  end clamped_c_unsigned;

  function saturating_add_coord
    (left  : Guiyom.Coord;
     right : Guiyom.Coord) return Guiyom.Coord is
  begin
    if right > 0 and then left > Guiyom.Coord'Last - right then
      return Guiyom.Coord'Last;
    elsif right < 0 and then left < Guiyom.Coord'First - right then
      return Guiyom.Coord'First;
    end if;
    return left + right;
  end saturating_add_coord;

  function viewport_x_is_representable
    (x : Guiyom.Coord; residual : Guiyom.Extent) return Boolean is
    (x >= Guiyom.Coord'First + residual);

  function segment_x_is_representable
    (x : Guiyom.Coord; residual : Guiyom.Extent) return Boolean is
    (x <= Guiyom.Coord'Last - residual);

  function viewport_x
    (x : Guiyom.Coord; residual : Guiyom.Extent) return Guiyom.Coord is
  begin
    if not viewport_x_is_representable (x, residual) then
      raise Program_Error with "Text Editor: unvalidated horizontal presentation";
    end if;
    return x - residual;
  end viewport_x;

  function segment_x
    (x : Guiyom.Coord; residual : Guiyom.Extent) return Guiyom.Coord is
  begin
    if not segment_x_is_representable (x, residual) then
      raise Program_Error with "Text Editor: unvalidated horizontal hit coordinate";
    end if;
    return x + residual;
  end segment_x;

  procedure reveal_horizontal_residual
    (x : Guiyom.Coord; width, current : Guiyom.Extent;
     candidate : out Guiyom.Extent; result : out Viewport_Status) is
  begin
    candidate := current;
    if width = 0 then
      result := Not_Ready;
    elsif x < 0 then
      result := Unsupported;
    else
      -- Compare the representable rightmost caret origin, never x + 1.
      if x < current then
        candidate := x;
      elsif x - current > width - 1 then
        candidate := x - (width - 1);
      end if;
      result := Presented;
    end if;
  end reveal_horizontal_residual;

  function capture_cursor_geometry_locked
    (self : in out Object) return Guiyom.Text_Input.Caret_Geometry
  is
    result : Guiyom.Text_Input.Caret_Geometry;
    scales : constant Guiyom.Scale_Set := self.get_scales;
    abs_x, abs_y : Guiyom.Coord;
  begin
    if self.published_generation = NO_GENERATION or else
       self.published_factory_generation /= self.factory_generation or else
       self.published_theme_generation /= self.theme_generation or else
       self.published_text_scale_factor /= scales.text_scale_factor or else
       self.published_document_revision /= self.input_document_revision or else
       self.published_viewport_width /= self.viewport_width or else
       self.viewport_width = 0 or else
       self.published_viewport_height /= self.viewport_height
    then
      return result;
    end if;

    if self.composition /= null then
      if not self.published_projection_active or else
         self.published_input_revision /= self.input_revision or else
         not self.published_composition_caret.valid
      then
        return result;
      end if;
      result.rectangle :=
        (x => viewport_x (self.published_composition_caret.x, self.horizontal_residual),
         y => self.published_composition_caret.y, width => 1,
         height => self.published_composition_caret.line_height);
    else
      if self.published_projection_active or else not self.caret.valid or else
         self.caret.published_generation /= self.published_generation or else
         self.caret.document_revision /= self.input_document_revision or else
         self.caret.request_generation /= self.caret_request_generation or else
         Guiyom.Text_Input.Offset (self.caret.position) /=
           self.input_selection.focus_offset
      then
        return result;
      end if;
      result.rectangle :=
        (x => self.caret.x, y => self.caret.y, width => 1,
         height => self.caret.height);
    end if;

    if result.rectangle.height <= 0 then
      return (others => <>);
    end if;
    self.get_absolute_position (abs_x, abs_y);
    result.rectangle.x := saturating_add_coord (abs_x, result.rectangle.x);
    result.rectangle.y := saturating_add_coord (abs_y, result.rectangle.y);
    result.available := True;
    return result;
  end capture_cursor_geometry_locked;

  procedure notify_cursor_rect_to_cim_locked (self : in out Object) is
  begin
    -- Capture current provenance, parent position and display scale together at
    -- flush time, then leave LCBS before calling the foreign input context.
    self.cim_cursor_rect_pending := True;
  end notify_cursor_rect_to_cim_locked;

  procedure flush_cursor_rect_to_cim (self : in out Object)
  is
    token       : Guiyom.Widget.Lock_Token;
    acquired    : Boolean := False;
    rect        : aliased Cim.CimRect;
    have_update : Boolean := False;
  begin
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;

    begin
      if self.cim_cursor_rect_pending then
        declare
          geometry : constant Guiyom.Text_Input.Caret_Geometry :=
            capture_cursor_geometry_locked (self);
          scales : constant Guiyom.Scale_Set := self.get_scales;
        begin
          if geometry.available then
            rect :=
              (x => clamped_c_int (Guiyom.Coord (Guiyom.to_physical_nearest
                 (geometry.rectangle.x, scales.display_scale))),
               y => clamped_c_int (Guiyom.Coord (Guiyom.to_physical_nearest
                 (geometry.rectangle.y, scales.display_scale))),
               width => IME_CURSOR_RECT_WIDTH,
               height => clamped_c_unsigned (Guiyom.to_physical_extent_ceiling
                 (geometry.rectangle.height, scales.display_scale)));
            have_update := True;
          end if;
          self.cim_cursor_rect_pending := False;
        end;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if not have_update then
      return;
    end if;

    begin
      Guiyom.Widget.Text_Input_Cim.set_cursor_pos (self.cim_context, rect);
    exception
      when others =>
        Guiyom.Widget.try_acquire (self, token, acquired);
        if acquired then
          self.cim_cursor_rect_pending := True;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
  end flush_cursor_rect_to_cim;

  function build_cim_key_event
    (event_type : Cim.CimKeyEventType;
     key        : Guiyom.Events.Key_Event) return Cim.CimKeyEvent is
  begin
    return Guiyom.Widget.Text_Input_Cim.build_key_event (event_type, key);
  end build_cim_key_event;

  procedure apply_cim_text_transaction
    (self        : in out Object;
     transaction : Cim.C.Text.Transaction_Access;
     status      : out Cim.C.Text.Status)
  is
    owned_transaction : Guiyom.Text_Input.Transaction;
    text_status       : Guiyom.Text_Input.Status;
  begin
    status := Guiyom.Widget.Text_Input_Cim.copy_transaction
      (transaction, owned_transaction);
    if status /= Cim.C.Text.Ok then
      return;
    end if;

    apply_text_transaction_internal
      (self, owned_transaction, require_focus => False, status => text_status);
    status := Guiyom.Widget.Text_Input_Cim.to_cim_text_status (text_status);
  exception
    when Storage_Error =>
      status := Cim.C.Text.Allocation_Failed;
  end apply_cim_text_transaction;

  procedure capture_cim_text_snapshot
    (self     : in out Object;
     snapshot : Cim.C.Text.Snapshot_Access;
     status   : out Cim.C.Text.Status)
  is
    owned_snapshot : Guiyom.Text_Input.Snapshot;
    text_status    : Guiyom.Text_Input.Status;
  begin
    capture_text_snapshot_internal
      (self,
       require_focus => False,
       snapshot      => owned_snapshot,
       status        => text_status);
    if text_status /= Guiyom.Text_Input.Applied then
      status := Guiyom.Widget.Text_Input_Cim.to_cim_text_status (text_status);
      return;
    end if;

    Guiyom.Widget.Text_Input_Cim.publish_snapshot
      (self.cim_context, owned_snapshot, snapshot, status);
  exception
    when Storage_Error =>
      status := Cim.C.Text.Allocation_Failed;
  end capture_cim_text_snapshot;

  function cb_apply_text_transaction
    (ic          : Cim.CimIcHandle;
     transaction : Cim.C.Text.Transaction_Access;
     user_data   : System.Address) return Cim.C.Text.Status
  with Convention => C;

  function cb_apply_text_transaction
    (ic          : Cim.CimIcHandle;
     transaction : Cim.C.Text.Transaction_Access;
     user_data   : System.Address) return Cim.C.Text.Status
  is
    editor : constant Text_Editor_Access := to_text_editor (user_data);
    status : Cim.C.Text.Status;
    pragma Unreferenced (ic);
  begin
    if editor = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    editor.apply_cim_text_transaction (transaction, status);
    return status;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
    when failure : others =>
      Clair.Log.error
        ("Guiyom: exception in Text_Editor Cim transaction callback - " &
         Ada.Exceptions.Exception_Information (failure));
      return Cim.C.Text.Internal_Error;
  end cb_apply_text_transaction;

  function cb_capture_text_snapshot
    (ic        : Cim.CimIcHandle;
     snapshot  : Cim.C.Text.Snapshot_Access;
     user_data : System.Address) return Cim.C.Text.Status
  with Convention => C;

  function cb_capture_text_snapshot
    (ic        : Cim.CimIcHandle;
     snapshot  : Cim.C.Text.Snapshot_Access;
     user_data : System.Address) return Cim.C.Text.Status
  is
    editor : constant Text_Editor_Access := to_text_editor (user_data);
    status : Cim.C.Text.Status;
    pragma Unreferenced (ic);
  begin
    if editor = null then
      return Cim.C.Text.Invalid_Argument;
    end if;

    editor.capture_cim_text_snapshot (snapshot, status);
    return status;
  exception
    when Storage_Error =>
      return Cim.C.Text.Allocation_Failed;
    when failure : others =>
      Clair.Log.error
        ("Guiyom: exception in Text_Editor Cim snapshot callback - " &
         Ada.Exceptions.Exception_Information (failure));
      return Cim.C.Text.Internal_Error;
  end cb_capture_text_snapshot;

  CIM_TEXT_CB : aliased constant Cim.C.Text.Callbacks :=
    (apply_transaction => cb_apply_text_transaction'Access,
     capture_snapshot  => cb_capture_text_snapshot'Access,
     reserved          => [others => System.NULL_ADDRESS]);

  -- Text_Editor consumes the Cim 3 transaction/snapshot surface. Legacy
  -- whole-buffer/preedit callbacks intentionally remain absent: synthesizing
  -- their single-line ownership model would violate the large-document contract.
  CIM_CB : aliased constant Cim.CimCallbacks :=
    (commit             => null,
     preedit_changed    => null,
     preedit_end        => null,
     preedit_start      => null,
     get_surround       => null,
     delete_surround    => null,
     candidate_show     => null,
     candidate_hide     => null,
     candidate_changed  => null,
     candidate_selected => null,
     reserved           => [others => System.NULL_ADDRESS]);

  protected type Work_Admission is
    procedure admit;
    entry wait_until_admitted;
  private
    admitted : Boolean := False;
  end Work_Admission;

  protected body Work_Admission is
    procedure admit is
    begin
      admitted := True;
    end admit;

    entry wait_until_admitted when admitted is
    begin
      null;
    end wait_until_admitted;
  end Work_Admission;

  function capture_caret_authority_locked (self : Object) return Caret_Input_Authority is
    (captured => True, focused => self.is_focused,
     activation => self.activation_epoch, revision => self.input_revision,
     selection => self.input_selection);

  function capture_caret_publication_locked
    (self : Object; request_id : Generation;
     boundary : Guiyom.Widget.Widget_Access;
     theme_revision : Guiyom.Theme.Revision;
     text_scale : Guiyom.Rational_Scale;
     pointer_request : Boolean) return Viewport_Stage_Requirements
  is
  begin
    return
      (require_published_provenance => True,
       require_measurement_provenance => True,
       factory_generation => self.factory_generation,
       theme_generation => self.theme_generation,
       theme_revision => theme_revision, text_scale => text_scale,
       boundary => boundary, published_generation => self.published_generation,
       request_generation => self.request_generation,
       document_revision => self.published_document_revision,
       viewport_width => self.viewport_width,
       horizontal_residual => self.horizontal_residual,
       complete_rows => self.complete_rows,
       viewport_height => self.viewport_height,
       reveal =>
         (require_geometry => False, pointer_request => pointer_request,
          request_id => request_id,
          authority => capture_caret_authority_locked (self),
          extend_selection => True, others => <>),
       others => <>);
  end capture_caret_publication_locked;

  function vertical_goal_is_current_locked
    (self : Object; boundary : Guiyom.Widget.Widget_Access;
     theme_revision : Guiyom.Theme.Revision;
     text_scale : Guiyom.Rational_Scale) return Boolean is
    (self.vertical_goal.valid and then
     self.vertical_goal.document_revision =
       Guiyom.Text_Document.current_revision (self.document_hold) and then
     self.vertical_goal.input_revision = self.input_revision and then
     self.vertical_goal.factory_generation = self.factory_generation and then
     self.vertical_goal.theme_generation = self.theme_generation and then
     self.vertical_goal.theme_revision = theme_revision and then
     self.vertical_goal.text_scale = text_scale and then
     self.vertical_goal.boundary = boundary);

  procedure retire_caret_authority_locked (self : in out Object) is
  begin
    self.vertical_goal := Vertical_Goal_State'(others => <>);
    self.caret_retired_generation := self.caret_issue_generation;
    self.pointer_caret_generation := NO_GENERATION;
    self.pointer_retired_generation := self.caret_issue_generation;
    self.pointer_drag := Pointer_Drag_State'(others => <>);
    if self.async_caret_generation /= NO_GENERATION and then
       self.async_caret_generation <= self.caret_retired_generation
    then
      self.async_caret_generation := NO_GENERATION;
    end if;
    if self.keyboard_caret_generation /= NO_GENERATION and then
       self.keyboard_caret_generation <= self.caret_retired_generation
    then
      self.keyboard_caret_generation := NO_GENERATION;
    end if;
  end retire_caret_authority_locked;

  -- A resolved move is private until the viewport publisher commits its
  -- caret, semantic selection and selection presentation together.
  type Resolved_Caret_Move is record
    valid : Boolean := False;
    requirements : Viewport_Stage_Requirements;
    first_line_start : Guiyom.Text_Document.Offset := 0;
    vertical_residual : Guiyom.Extent := 0;
  end record;

  type Caret_Reveal_Phase is
    (Resolve_Horizontal_Target, Discover_Origin, Measure_Origin,
     Verify_Line_Boundary, Discover_Adjacent_Line, Stage_Current_Viewport);

  function pointer_request_current_locked
    (self : Object; request : Generation; required : Boolean) return Boolean is
    (not required or else request > self.pointer_retired_generation);



  type Caret_Work is limited new Guiyom.Session_Internals.Blocking_Work_Item with record
    owner      : Text_Editor_Access := null;
    session    : Guiyom.Session.Context_Access := null;
    x          : Guiyom.Coord := 0;
    y          : Guiyom.Coord := 0;
    key        : Guiyom.Events.Standard_Key := Guiyom.Events.No_Standard_Key;
    extend_selection : Boolean := False;
    request_generation : Generation := NO_GENERATION;
    authority : Caret_Input_Authority;
    pointer_request : Boolean := False;
    native_drag : Boolean := False;
    pending_endpoint : Boolean := False;
    endpoint_x : Guiyom.Coord := 0;
    endpoint_y : Guiyom.Coord := 0;
    reveal_requirements : Viewport_Stage_Requirements;
    discovery_cursor : Guiyom.Text_Document.Offset := 0;
    origin_line_start : Guiyom.Text_Document.Offset := 0;
    origin_vertical_residual : Guiyom.Extent := 0;
    reveal_phase : Caret_Reveal_Phase := Discover_Adjacent_Line;
    budget : aliased Placement_Budget;
    origin_boundary_checked : Boolean := False;
    goal_known : Boolean := False;
    document : Guiyom.Text_Document.Hold;
    document_acquired : Boolean := False;
    more : Boolean := False;
    retirement_started : Boolean := False;
    admission  : Work_Admission;
  end record;
  type Caret_Work_Access is access all Caret_Work;

  overriding procedure run_blocking (self : in out Caret_Work);
  overriding procedure query_blocking_continuation
    (self : Caret_Work; pending : in out Boolean);
  overriding procedure cancel_blocking_continuation (self : in out Caret_Work);

  procedure Free_Caret_Work is new Ada.Unchecked_Deallocation
    (Object => Caret_Work,
     Name   => Caret_Work_Access);

  DRAG_REPEAT_INTERVAL : constant Ada.Real_Time.Time_Span :=
    Ada.Real_Time.Milliseconds (50);

  function drag_direction (self : Object; y : Guiyom.Coord)
    return Guiyom.Events.Standard_Key is
    (if self.viewport_height = 0 then Guiyom.Events.No_Standard_Key
     elsif y < 0 then Guiyom.Events.Standard_Up
     elsif y >= Guiyom.Coord(self.viewport_height) then Guiyom.Events.Standard_Down
     else Guiyom.Events.No_Standard_Key);

  function horizontal_drag_direction
    (self : Object; x : Guiyom.Coord) return Guiyom.Events.Standard_Key is
    (if self.viewport_width = 0 then Guiyom.Events.No_Standard_Key
     elsif x < 0 then Guiyom.Events.Standard_Left
     elsif x >= Guiyom.Coord(self.viewport_width)
     then Guiyom.Events.Standard_Right
     else Guiyom.Events.No_Standard_Key);

  function horizontal_allocation_stop
    (lines : Viewport_Line_Array; count : Natural; width : Guiyom.Extent)
    return Guiyom.Extent
  is
    maximum_end : Guiyom.Extent := 0;
  begin
    if width = 0 then
      raise Program_Error with "Text Editor: zero-width allocation stop";
    end if;
    for index in 1 .. count loop
      declare
        line : Viewport_Line_State renames lines(index);
      begin
        if line.row_end then
          if line.x < 0 or else
             line.width > Guiyom.Extent(Guiyom.Coord'Last - line.x)
          then
            raise Program_Error with "Text Editor: invalid horizontal cell";
          end if;
          maximum_end := Guiyom.Extent'Max
            (maximum_end, Guiyom.Extent(line.x) + line.width);
        end if;
      end;
    end loop;
    return (if maximum_end > width - 1
            then maximum_end - (width - 1) else 0);
  end horizontal_allocation_stop;

  function drag_held_locked (self : Object) return Boolean is
    (Guiyom.Protocol.Pointer_Capture.held_locked
       (self.pointer_authority, self.pointer_drag.claim));

  procedure update_drag_point_locked
    (self : in out Object; x, y : Guiyom.Coord)
  is
    direction : constant Guiyom.Events.Standard_Key :=
      drag_direction (self, y);
    horizontal : constant Guiyom.Events.Standard_Key :=
      horizontal_drag_direction (self, x);
  begin
    if direction = Guiyom.Events.No_Standard_Key and then
       horizontal = Guiyom.Events.No_Standard_Key
    then
      self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
    elsif direction /= drag_direction (self, self.pointer_drag.y) or else
          horizontal /=
            horizontal_drag_direction (self, self.pointer_drag.x) or else
          self.pointer_drag.next_at = Ada.Real_Time.Time_Last
    then
      self.pointer_drag.next_at := Ada.Real_Time.Clock + DRAG_REPEAT_INTERVAL;
    end if;
    self.pointer_drag.x := x;
    self.pointer_drag.y := y;
  end update_drag_point_locked;

  procedure schedule_pointer_drag (self : in out Object) is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean;
    snapshot : Pointer_Drag_State;
    deadline : Ada.Real_Time.Time;
    now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
    procedure disarm_matching is
    begin
      Guiyom.Widget.try_acquire (self, token, acquired);
      if acquired then
        if self.pointer_drag = snapshot then
          self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
        end if;
        Guiyom.Widget.release (token);
      end if;
    end disarm_matching;
  begin
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then return; end if;
    snapshot := self.pointer_drag;
    if snapshot.next_at = Ada.Real_Time.Time_Last or else not drag_held_locked (self) then
      Guiyom.Widget.release (token);
      return;
    end if;
    -- An overdue intent belongs to the linked worker's next publication
    -- boundary. Never expose a past deadline as a spinning Window wake.
    deadline := (if snapshot.next_at <= now then now + DRAG_REPEAT_INTERVAL else snapshot.next_at);
    Guiyom.Widget.release (token);
    begin
      if self.request_temporal_deadline (deadline) then return; end if;
    exception
      when others =>
        begin disarm_matching; exception when others => null; end;
        raise;
    end;
    disarm_matching;
  end schedule_pointer_drag;

  function prepare_drag_scroll_locked
    (self : in out Object; work : in out Caret_Work) return Boolean
  is
    direction : Guiyom.Events.Standard_Key :=
      drag_direction (self, self.pointer_drag.y);
    horizontal : constant Guiyom.Events.Standard_Key :=
      horizontal_drag_direction (self, self.pointer_drag.x);
    horizontal_progress : Boolean := False;
    now : constant Ada.Real_Time.Time := Ada.Real_Time.Clock;
  begin
    if self.pointer_drag.next_at = Ada.Real_Time.Time_Last or else
       self.pointer_drag.next_at > now or else not drag_held_locked (self)
    then
      return False;
    elsif self.published_line_count = 0
    then
      self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
      return False;
    end if;
    if (direction = Guiyom.Events.Standard_Up and then
        self.published_first_line_start = 0 and then
        self.published_vertical_residual = 0) or else
       (direction = Guiyom.Events.Standard_Down and then
        self.published_lines(self.published_line_count).segment_end =
          Guiyom.Text_Document.extent (self.document_hold))
    then
      direction := Guiyom.Events.No_Standard_Key;
    end if;
    if horizontal = Guiyom.Events.Standard_Left then
      horizontal_progress := self.horizontal_residual /= 0;
    elsif horizontal = Guiyom.Events.Standard_Right then
      horizontal_progress := not self.complete_rows or else
        self.horizontal_residual < horizontal_allocation_stop
          (self.published_lines, self.published_line_count,
           self.viewport_width);
    end if;
    -- A vertical step may expose wider rows. Do not discard its horizontal
    -- component merely because the current rows are already at their stop.
    if direction = Guiyom.Events.No_Standard_Key and then
       not horizontal_progress
    then
      self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
      return False;
    end if;
    if horizontal = Guiyom.Events.No_Standard_Key and then
       not segment_x_is_representable
         (self.pointer_drag.x, self.horizontal_residual)
    then
      self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
      return False;
    end if;
    work.key := direction;
    work.x := self.pointer_drag.x;
    work.y := self.pointer_drag.y;
    work.pending_endpoint := False;
    work.reveal_requirements.reveal.enabled := True;
    work.reveal_requirements.reveal.require_geometry := False;
    work.reveal_requirements.reveal.extend_selection := True;
    if horizontal /= Guiyom.Events.No_Standard_Key then
      work.reveal_requirements.horizontal_distance :=
        (if horizontal = Guiyom.Events.Standard_Left
         then -Guiyom.DEFAULT_SCROLL_STEP else Guiyom.DEFAULT_SCROLL_STEP);
      work.reveal_requirements.reveal.mode := Reveal_Viewport_Point;
      work.reveal_requirements.reveal.point_x :=
        Guiyom.Coord'Max
          (0, Guiyom.Coord'Min
            (work.x, Guiyom.Coord(self.viewport_width - 1)));
      work.reveal_requirements.reveal.point_y :=
        Guiyom.Coord'Max
          (0, Guiyom.Coord'Min
            (work.y, Guiyom.Coord(self.viewport_height - 1)));
    else
      work.reveal_requirements.reveal.goal_x :=
        segment_x (work.x, self.horizontal_residual);
      work.reveal_requirements.reveal.mode :=
        (if direction = Guiyom.Events.Standard_Down
         then Reveal_Viewport_Bottom else Reveal_Visual_Goal);
    end if;
    if direction = Guiyom.Events.No_Standard_Key then
      work.reveal_phase := Stage_Current_Viewport;
      work.origin_line_start := self.published_first_line_start;
      work.origin_vertical_residual := self.published_vertical_residual;
    else
      work.reveal_phase := Discover_Adjacent_Line;
      work.discovery_cursor :=
        (if direction = Guiyom.Events.Standard_Up and then
            self.published_first_line_start /= 0
         then self.published_first_line_start - 1
         else self.published_first_line_start);
    end if;
    self.pointer_drag.next_at := now + DRAG_REPEAT_INTERVAL;
    return True;
  end prepare_drag_scroll_locked;

  function coalesce_pointer_endpoint_locked
    (self : in out Object; claim : Guiyom.Protocol.Pointer_Capture.Claim;
     x, y : Guiyom.Coord) return Boolean
  is
  begin
    if self.pointer_drag.claim /= claim or else self.pointer_drag.work = null then
      return False;
    end if;
    declare
      work : constant Caret_Work_Access := Caret_Work_Access(self.pointer_drag.work);
    begin
      if self.caret_request_generation /= work.request_generation or else
         not pointer_request_current_locked (self, work.request_generation, True) or else
         work.request_generation <= self.caret_retired_generation
      then
        return False;
      end if;
      -- The in-flight coordinates and authority remain immutable. In
      -- particular, motion in the commit-to-adoption interval is still valid.
      work.endpoint_x := x;
      work.endpoint_y := y;
      work.pending_endpoint := True;
      return True;
    end;
  end coalesce_pointer_endpoint_locked;

  -- Temporary measurement ownership stays with the already-admitted work item.
  -- Ambiguous cleanup retains this dependent pair in Session quarantine.
  type Measurement_Owner is limited record
    factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
    provider : Guiyom.Text_Layout_Provider.Provider_Access := null;
    layout : aliased Guiyom.Text_Layout.Layout_Access := null;
    provider_acquired : Boolean := False;
    uncertain : Boolean := False;
  end record;

  type Wheel_Work is limited new Guiyom.Session_Internals.Blocking_Work_Item with record
    owner : Text_Editor_Access := null;
    request_id : Generation := NO_GENERATION;
    chunk_delta : Integer := 0;
    chunk_x : Integer := 0;
    unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
    more : Boolean := False;
    admission : Work_Admission;
    measurement : Measurement_Owner;
  end record;
  type Wheel_Work_Access is access all Wheel_Work;
  overriding procedure run_blocking (self : in out Wheel_Work);
  overriding procedure query_blocking_continuation
    (self : Wheel_Work; pending : in out Boolean);
  overriding procedure cancel_blocking_continuation (self : in out Wheel_Work);
  procedure Free_Wheel_Work is new Ada.Unchecked_Deallocation
    (Object => Wheel_Work, Name => Wheel_Work_Access);

  type Input_Window_Work is limited new
    Guiyom.Session_Internals.Blocking_Work_Item with record
    owner      : Text_Editor_Access := null;
    selection  : Guiyom.Text_Input.Selection;
    request_generation : Generation := NO_GENERATION;
    admission  : Work_Admission;
  end record;
  type Input_Window_Work_Access is access all Input_Window_Work;

  overriding procedure run_blocking (self : in out Input_Window_Work);

  procedure Free_Input_Window_Work is new Ada.Unchecked_Deallocation
    (Object => Input_Window_Work,
     Name   => Input_Window_Work_Access);

  type Viewport_Restage_Work is limited new
    Guiyom.Session_Internals.Blocking_Work_Item with record
    owner : Text_Editor_Access := null;
    seed  : Viewport_Restage_Seed;
    settled_failure : Boolean := False;
    stage_boundary_settled : aliased Boolean := True;
    cleanup_uncertain : Boolean := False;
    cleanup_failure_recorded : Boolean := False;
    cleanup_failure : Ada.Exceptions.Exception_Occurrence;
    uncertain_owner : Text_Editor_Access := null;
  end record;
  type Viewport_Restage_Work_Access is access all Viewport_Restage_Work;

  overriding procedure run_blocking (self : in out Viewport_Restage_Work);
  overriding procedure cancel_blocking_continuation (self : in out Viewport_Restage_Work);

  procedure Free_Viewport_Restage_Work is new Ada.Unchecked_Deallocation
    (Object => Viewport_Restage_Work,
     Name   => Viewport_Restage_Work_Access);

  function map_document_failure
    (status : Guiyom.Text_Document.Status) return Viewport_Status is
  begin
    case status is
      when Guiyom.Text_Document.Success =>
        return Presented;
      when Guiyom.Text_Document.Closed =>
        return Closed;
      when Guiyom.Text_Document.Invalid_State =>
        return Not_Ready;
      when Guiyom.Text_Document.Invalid_Range |
           Guiyom.Text_Document.Invalid_Path =>
        return Invalid_Range;
      when Guiyom.Text_Document.Invalid_UTF8 =>
        return Invalid_UTF8;
      when Guiyom.Text_Document.Resource_Limited =>
        return Resource_Limited;
      when Guiyom.Text_Document.Limit_Exceeded =>
        return Limit_Exceeded;
      when Guiyom.Text_Document.Stale_Revision =>
        return Stale;
      when Guiyom.Text_Document.Not_Found |
           Guiyom.Text_Document.Access_Denied |
           Guiyom.Text_Document.Io_Failure |
           Guiyom.Text_Document.Already_Exists =>
        return Io_Failure;
    end case;
  end map_document_failure;

  function exact_utf16_offset
    (data        : UString.Unbounded_String;
     byte_offset : Natural)
  return Natural
  is
  begin
    return UTF8_Storage.exact_utf16_offset (data, byte_offset);
  end exact_utf16_offset;

  function byte_offset_from_hit
    (data : UString.Unbounded_String;
     hit  : Guiyom.Text_Layout.Text_Hit) return Natural
  is
    utf16_extent : constant Natural :=
      exact_utf16_offset (data, UString.Length (data));
  begin
    if hit.position > utf16_extent then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: typography hit position is out of range";
    end if;

    declare
      mapping : constant UTF8_Storage.Offset_Mapping :=
        UTF8_Storage.utf16_offset_to_byte_offsets (data, hit.position);
    begin
      if mapping.lower = mapping.upper then
        return mapping.lower;
      elsif hit.affinity = Guiyom.Text_Layout.Upstream then
        return mapping.lower;
      else
        return mapping.upper;
      end if;
    end;
  end byte_offset_from_hit;

  function checked_box_end
    (box : Guiyom.Text_Layout.Text_Box) return Guiyom.Coord is
  begin
    if box.bounds.width < 0 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: typography returned negative range width";
    elsif box.bounds.x >= 0 and then
          box.bounds.width > Guiyom.Coord'Last - box.bounds.x
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: typography range edge overflow";
    end if;
    return box.bounds.x + box.bounds.width;
  end checked_box_end;

  procedure swap_presentation_spans
    (target : in out Viewport_Presentation_Span_Vectors.Vector;
     source : in out Viewport_Presentation_Span_Vectors.Vector)
  is
    temporary : Viewport_Presentation_Span_Vectors.Vector;
  begin
    Viewport_Presentation_Span_Vectors.Move
      (Target => temporary, Source => target);
    Viewport_Presentation_Span_Vectors.Move
      (Target => target, Source => source);
    Viewport_Presentation_Span_Vectors.Move
      (Target => source, Source => temporary);
  end swap_presentation_spans;

  function caret_x_for_layout
    (layout      : not null Guiyom.Text_Layout.Layout_Access;
     data        : UString.Unbounded_String;
     byte_offset : Natural;
     affinity    : Guiyom.Text_Layout.Text_Affinity) return Guiyom.Coord
  is
    byte_length : constant Natural := UString.Length (data);
    caret_utf16 : Natural;
    adjacent    : Natural;
    range_start : Natural;
    range_end   : Natural;
    use_start   : Boolean;
  begin
    if byte_offset > byte_length then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: caret byte offset exceeds staged segment";
    elsif byte_length = 0 then
      return 0;
    end if;

    caret_utf16 := exact_utf16_offset (data, byte_offset);
    use_start :=
      byte_offset = 0 or else
      (byte_offset < byte_length and then
       affinity = Guiyom.Text_Layout.Downstream);

    if use_start then
      adjacent := UTF8_Storage.next_offset (data, byte_offset);
      if adjacent <= byte_offset then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: invalid following UTF-8 scalar";
      end if;
      range_start := caret_utf16;
      range_end   := exact_utf16_offset (data, adjacent);
    else
      adjacent := UTF8_Storage.previous_offset (data, byte_offset);
      if adjacent >= byte_offset then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: invalid preceding UTF-8 scalar";
      end if;
      range_start := exact_utf16_offset (data, adjacent);
      range_end   := caret_utf16;
    end if;

    if range_start >= range_end then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: empty caret geometry scalar range";
    end if;

    declare
      boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
        layout.get_rects_for_range
          (start_idx   => range_start,
           end_idx     => range_end,
           height_mode => Guiyom.Text_Layout.Max,
           width_mode  => Guiyom.Text_Layout.Max);
    begin
      if boxes'Length = 0 then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: typography returned no caret range geometry";
      end if;

      declare
        box : constant Guiyom.Text_Layout.Text_Box :=
          boxes (if use_start then boxes'First else boxes'Last);
        -- A start-edge caret still consumes provider range geometry. Validate
        -- the whole selected box before choosing either directional endpoint.
        box_end : constant Guiyom.Coord := checked_box_end (box);
      begin
        if use_start = (box.direction = Guiyom.Text_Layout.Left_To_Right) then
          return box.bounds.x;
        else
          return box_end;
        end if;
      end;
    end;
  end caret_x_for_layout;

  function line_bottom
    (line : Viewport_Line_State) return Guiyom.Coord is
  begin
    if line.height = 0 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: committed line has zero height";
    elsif line.y >= 0 and then
          line.height > Guiyom.Extent (Guiyom.Coord'Last - line.y)
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: committed line geometry overflow";
    end if;
    return line.y + Guiyom.Coord (line.height);
  end line_bottom;

  procedure validate_boundary
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     position          : Guiyom.Text_Document.Offset;
     is_boundary       : out Boolean;
     result            : out Viewport_Status)
  is
    captured : Guiyom.Text_Document.Revision;
    status   : Guiyom.Text_Document.Status;
  begin
    Guiyom.Text_Document.validate_scalar_boundary
      (hold, position, is_boundary, captured, status);
    if status /= Guiyom.Text_Document.Success then
      result := map_document_failure (status);
    elsif captured /= expected_revision then
      result := Stale;
    else
      result := Presented;
    end if;
  end validate_boundary;

  procedure adjust_forward_to_boundary
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Document.Offset;
     nominal           : Guiyom.Text_Document.Offset;
     adjusted          : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status)
  is
    candidate   : Guiyom.Text_Document.Offset := nominal;
    is_boundary : Boolean := False;
  begin
    adjusted := nominal;
    if nominal > document_extent then
      result := Invalid_Range;
      return;
    elsif nominal = document_extent then
      validate_boundary
        (hold, expected_revision, nominal, is_boundary, result);
      if result = Presented and then is_boundary then
        adjusted := nominal;
      elsif result = Presented then
        result := Invalid_UTF8;
      end if;
      return;
    end if;

    for correction in 0 .. 3 loop
      validate_boundary
        (hold, expected_revision, candidate, is_boundary, result);
      if result /= Presented then
        return;
      elsif is_boundary then
        adjusted := candidate;
        return;
      end if;

      exit when correction = 3 or else candidate = document_extent;
      candidate := candidate + 1;
    end loop;

    result := Invalid_UTF8;
  end adjust_forward_to_boundary;

  procedure resolve_segment_bounds
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Document.Offset;
     line_start        : Guiyom.Text_Document.Offset;
     horizontal_anchor : Guiyom.Text_Document.Offset;
     segment_start     : out Guiyom.Text_Document.Offset;
     segment_end       : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status)
  is
    line_boundary   : Boolean := False;
    anchor_boundary : Boolean := False;
    relative        : Guiyom.Text_Document.Offset;
    ordinal         : Guiyom.Text_Document.Offset;
    grid_start      : Guiyom.Text_Document.Offset;
    grid_end        : Guiyom.Text_Document.Offset;
  begin
    segment_start := 0;
    segment_end   := 0;
    result        := Invalid_Range;

    if line_start > horizontal_anchor or else
       horizontal_anchor > document_extent
    then
      return;
    end if;

    validate_boundary
      (hold, expected_revision, line_start, line_boundary, result);
    if result /= Presented then
      return;
    elsif not line_boundary then
      result := Invalid_Range;
      return;
    end if;

    validate_boundary
      (hold, expected_revision, horizontal_anchor, anchor_boundary, result);
    if result /= Presented then
      return;
    elsif not anchor_boundary then
      result := Invalid_Range;
      return;
    end if;

    relative   := horizontal_anchor - line_start;
    ordinal    := relative / SEGMENT_STRIDE;
    grid_start := line_start + ordinal * SEGMENT_STRIDE;

    adjust_forward_to_boundary
      (hold,
       expected_revision,
       document_extent,
       grid_start,
       segment_start,
       result);
    if result /= Presented then
      return;
    end if;

    if SEGMENT_STRIDE > document_extent - grid_start then
      grid_end := document_extent;
    else
      grid_end := grid_start + SEGMENT_STRIDE;
    end if;

    adjust_forward_to_boundary
      (hold,
       expected_revision,
       document_extent,
       grid_end,
       segment_end,
       result);
    if result /= Presented then
      return;
    end if;

    if segment_start > horizontal_anchor or else
       horizontal_anchor > segment_end or else
       segment_end < segment_start or else
       segment_end - segment_start > MAX_SEGMENT_BYTES
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: invalid stable shaping segment";
    end if;
  end resolve_segment_bounds;

  function charge_read
    (remaining : access Guiyom.Text_Document.Offset;
     amount : Guiyom.Text_Document.Offset) return Boolean is
  begin
    if remaining = null then return True; end if;
    if amount > remaining.all then return False; end if;
    remaining.all := remaining.all - amount;
    return True;
  end charge_read;

  procedure stage_segment_text
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     segment_start     : Guiyom.Text_Document.Offset;
     segment_limit     : Guiyom.Text_Document.Offset;
     text              : out UString.Unbounded_String;
     segment_end       : out Guiyom.Text_Document.Offset;
     result            : out Viewport_Status;
     read_budget       : access Guiyom.Text_Document.Offset := null)
  is
    cursor   : Guiyom.Text_Document.Offset := segment_start;
    data     : UString.Unbounded_String;
    next     : Guiyom.Text_Document.Offset;
    captured : Guiyom.Text_Document.Revision;
    complete  : Boolean;
    status    : Guiyom.Text_Document.Status;
    requested : Guiyom.Text_Document.Offset := 0;
  begin
    text        := UString.Null_Unbounded_String;
    segment_end := segment_start;
    result      := Presented;

    if segment_limit < segment_start or else
       segment_limit - segment_start > MAX_SEGMENT_BYTES
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: staged segment exceeds byte ceiling";
    end if;

    while cursor < segment_limit loop
      requested := Guiyom.Text_Document.Offset'Min
        (segment_limit - cursor, SEGMENT_READ_QUANTUM);
      if not charge_read (read_budget, requested) then
        result := Resource_Limited;
        return;
      end if;
      Guiyom.Text_Document.read
        (hold,
         cursor,
         requested,
         data,
         next,
         captured,
         complete,
         status);

      if status /= Guiyom.Text_Document.Success then
        result := map_document_failure (status);
        return;
      elsif captured /= expected_revision then
        result := Stale;
        return;
      elsif next <= cursor or else next > cursor + requested then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: document read made invalid progress";
      elsif complete /= (next = cursor + requested) then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: document read completion is inconsistent";
      end if;

      declare
        chunk       : constant String := UString.To_String (data);
        prefix_size : Natural := chunk'Length;
        found_lf    : Boolean := False;
      begin
        for index in chunk'Range loop
          if chunk(index) = Character'Val (10) then
            prefix_size := index - chunk'First;
            found_lf    := True;
            exit;
          end if;
        end loop;

        if prefix_size /= 0 then
          if UString.Length (text) >
               Natural(MAX_SEGMENT_BYTES) - prefix_size
          then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: staged text budget exceeded";
          end if;
          UString.Append
            (text, chunk(chunk'First .. chunk'First + prefix_size - 1));
        end if;

        if found_lf then
          segment_end := cursor + Guiyom.Text_Document.Offset(prefix_size);
          exit;
        end if;
      end;

      cursor      := next;
      segment_end := cursor;

    end loop;

    if Clair.Unicode.UTF8.validate (UString.To_String (text)) /= Clair.Status.OK then
      result := Invalid_UTF8;
    end if;
  exception
    when Storage_Error =>
      text        := UString.Null_Unbounded_String;
      segment_end := segment_start;
      result      := Resource_Limited;
  end stage_segment_text;

  function next_activation_epoch
    (current : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch is
  begin
    if current = Guiyom.Text_Input.Activation_Epoch'Last then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: activation epoch exhausted";
    end if;
    return current + 1;
  end next_activation_epoch;

  procedure advance_input_revision (self : in out Object) is
  begin
    if self.input_revision = Guiyom.Text_Input.Revision'Last then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: input revision exhausted";
    end if;
    self.input_revision := self.input_revision + 1;
  end advance_input_revision;

  function current_input_selection
    (self : Object) return Guiyom.Text_Input.Selection is
  begin
    return self.input_selection;
  end current_input_selection;

  procedure build_composition_projection
    (document_extent : Guiyom.Text_Input.Offset;
     composition     : Guiyom.Text_Input.Composition;
     projection      : out Composition_Projection;
     status          : out Guiyom.Text_Input.Status)
  is
    replacement_start : constant Guiyom.Text_Input.Offset :=
      composition.replacement_range.start_offset;
    replacement_end : constant Guiyom.Text_Input.Offset :=
      composition.replacement_range.end_offset;
    composition_bytes : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(UString.Length (composition.text));
    removed_bytes : Guiyom.Text_Input.Offset;
    retained_bytes : Guiyom.Text_Input.Offset;
    projected_cursor : Guiyom.Text_Input.Offset := 0;

    procedure append_span
      (kind         : Projection_Source_Kind;
       source_start : Guiyom.Text_Input.Offset;
       source_end   : Guiyom.Text_Input.Offset)
    is
      length : constant Guiyom.Text_Input.Offset := source_end - source_start;
    begin
      if length = 0 then
        return;
      elsif projection.span_count = projection.spans'Length then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: composition projection span overflow";
      end if;

      projection.span_count := projection.span_count + 1;
      projection.spans (projection.span_count) :=
        (kind            => kind,
         projected_start => projected_cursor,
         projected_end   => projected_cursor + length,
         source_start    => source_start,
         source_end      => source_end);
      projected_cursor := projected_cursor + length;
    end append_span;
  begin
    projection := (others => <>);
    status := Guiyom.Text_Input.Applied;

    if not composition.active then
      projection.projected_extent := document_extent;
      if document_extent /= 0 then
        append_span (Committed_Text, 0, document_extent);
      end if;
      return;
    elsif replacement_start > replacement_end or else
          replacement_end > document_extent
    then
      status := Guiyom.Text_Input.Invalid_Range;
      return;
    end if;

    removed_bytes := replacement_end - replacement_start;
    retained_bytes := document_extent - removed_bytes;
    if composition_bytes >
       Guiyom.Text_Input.Offset'Last - retained_bytes
    then
      status := Guiyom.Text_Input.Limit_Exceeded;
      return;
    end if;

    projection.active := True;
    append_span (Committed_Text, 0, replacement_start);
    append_span (Composition_Text, 0, composition_bytes);
    append_span (Committed_Text, replacement_end, document_extent);
    projection.projected_extent := retained_bytes + composition_bytes;

    if projected_cursor /= projection.projected_extent then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: composition projection extent mismatch";
    end if;
  end build_composition_projection;

  procedure read_composition_projection
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     composition       : Guiyom.Text_Input.Composition;
     projection        : Composition_Projection;
     projected_start   : Guiyom.Text_Input.Offset;
     requested_bytes   : Guiyom.Text_Input.Offset;
     text              : out UString.Unbounded_String;
     next_projected    : out Guiyom.Text_Input.Offset;
     complete          : out Boolean;
     result            : out Viewport_Status)
  is
    cursor     : Guiyom.Text_Input.Offset := projected_start;
    target_end : Guiyom.Text_Input.Offset;
    found      : Boolean;
  begin
    text := UString.Null_Unbounded_String;
    next_projected := projected_start;
    complete := False;
    result := Presented;

    if projected_start > projection.projected_extent or else
       requested_bytes > projection.projected_extent - projected_start
    then
      result := Invalid_Range;
      return;
    elsif requested_bytes > Guiyom.Text_Input.Offset(MAX_SEGMENT_BYTES) then
      result := Limit_Exceeded;
      return;
    elsif Guiyom.Text_Document.current_revision (hold) /= expected_revision then
      result := Stale;
      return;
    end if;

    target_end := projected_start + requested_bytes;
    while cursor < target_end loop
      found := False;
      for index in 1 .. projection.span_count loop
        declare
          span : Projection_Span renames projection.spans (index);
        begin
          if cursor >= span.projected_start and then
             cursor < span.projected_end
          then
            found := True;
            declare
              available : constant Guiyom.Text_Input.Offset :=
                span.projected_end - cursor;
              take : constant Guiyom.Text_Input.Offset :=
                Guiyom.Text_Input.Offset'Min
                  (available, target_end - cursor);
              source_cursor : constant Guiyom.Text_Input.Offset :=
                span.source_start + (cursor - span.projected_start);
            begin
              if span.kind = Committed_Text then
                declare
                  data : UString.Unbounded_String;
                  next_source : Guiyom.Text_Document.Offset;
                  captured : Guiyom.Text_Document.Revision;
                  source_complete : Boolean;
                  document_status : Guiyom.Text_Document.Status;
                begin
                  Guiyom.Text_Document.read
                    (hold,
                     Guiyom.Text_Document.Offset(source_cursor),
                     Guiyom.Text_Document.Offset(take),
                     data,
                     next_source,
                     captured,
                     source_complete,
                     document_status);
                  if document_status /= Guiyom.Text_Document.Success then
                    result := map_document_failure (document_status);
                    return;
                  elsif captured /= expected_revision then
                    result := Stale;
                    return;
                  elsif next_source <= Guiyom.Text_Document.Offset(source_cursor)
                    or else next_source >
                      Guiyom.Text_Document.Offset(source_cursor + take)
                  then
                    raise Program_Error with
                      "Guiyom.Widget.Text_Editor: projected read made invalid document progress";
                  end if;

                  UString.Append (text, UString.To_String (data));
                  cursor := cursor + Guiyom.Text_Input.Offset
                    (next_source - Guiyom.Text_Document.Offset(source_cursor));
                  if not source_complete then
                    next_projected := cursor;
                    return;
                  end if;
                end;
              else
                declare
                  first : constant Positive := Positive(Natural(source_cursor) + 1);
                  last  : constant Natural := Natural(source_cursor + take);
                begin
                  UString.Append
                    (text, UString.Slice (composition.text, first, last));
                  cursor := cursor + take;
                end;
              end if;
            end;
            exit;
          end if;
        end;
      end loop;

      if not found then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: projected read lost its source span";
      end if;
    end loop;

    if Guiyom.Text_Document.current_revision (hold) /= expected_revision then
      text := UString.Null_Unbounded_String;
      next_projected := projected_start;
      result := Stale;
      return;
    end if;

    next_projected := cursor;
    complete := cursor = target_end;
  exception
    when Storage_Error =>
      text := UString.Null_Unbounded_String;
      next_projected := projected_start;
      complete := False;
      result := Resource_Limited;
  end read_composition_projection;

  procedure map_document_to_composition_projection
    (composition     : Guiyom.Text_Input.Composition;
     document_offset : Guiyom.Text_Document.Offset;
     projected       : out Guiyom.Text_Input.Offset;
     exact           : out Boolean)
  is
    replacement_start : constant Guiyom.Text_Input.Offset :=
      composition.replacement_range.start_offset;
    replacement_end : constant Guiyom.Text_Input.Offset :=
      composition.replacement_range.end_offset;
    composition_bytes : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(UString.Length (composition.text));
    value : constant Guiyom.Text_Input.Offset :=
      Guiyom.Text_Input.Offset(document_offset);
  begin
    exact := True;
    if value <= replacement_start then
      projected := value;
    elsif value >= replacement_end then
      projected :=
        replacement_start + composition_bytes + (value - replacement_end);
    else
      projected := replacement_start;
      exact := False;
    end if;
  end map_document_to_composition_projection;

  procedure document_line_start_valid
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Document.Offset;
     position          : Guiyom.Text_Document.Offset;
     valid             : out Boolean;
     result            : out Viewport_Status)
  is
    data     : UString.Unbounded_String;
    next     : Guiyom.Text_Document.Offset;
    captured : Guiyom.Text_Document.Revision;
    complete : Boolean;
    status   : Guiyom.Text_Document.Status;
  begin
    valid := False;
    result := Presented;
    if position > document_extent then
      result := Invalid_Range;
      return;
    elsif position = 0 then
      valid := True;
      return;
    end if;

    Guiyom.Text_Document.read
      (hold, position - 1, 1, data, next, captured, complete, status);
    if status /= Guiyom.Text_Document.Success then
      result := map_document_failure (status);
    elsif captured /= expected_revision then
      result := Stale;
    elsif not complete or else next /= position or else UString.Length (data) /= 1 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: line-boundary read made invalid progress";
    else
      valid := UString.Element (data, 1) = Character'Val (10);
    end if;
  end document_line_start_valid;

  procedure projected_line_start_valid
    (hold              : in out Guiyom.Text_Document.Hold;
     expected_revision : Guiyom.Text_Document.Revision;
     composition       : Guiyom.Text_Input.Composition;
     projection        : Composition_Projection;
     position          : Guiyom.Text_Input.Offset;
     valid             : out Boolean;
     result            : out Viewport_Status)
  is
    data     : UString.Unbounded_String;
    next     : Guiyom.Text_Input.Offset;
    complete : Boolean;
  begin
    valid := False;
    result := Presented;
    if position > projection.projected_extent then
      result := Invalid_Range;
      return;
    elsif position = 0 then
      valid := True;
      return;
    end if;

    read_composition_projection
      (hold,
       expected_revision,
       composition,
       projection,
       position - 1,
       1,
       data,
       next,
       complete,
       result);
    if result /= Presented then
      return;
    elsif not complete or else next /= position or else UString.Length (data) /= 1 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: projected line-boundary read made invalid progress";
    end if;
    valid := UString.Element (data, 1) = Character'Val (10);
  end projected_line_start_valid;

  procedure text_snapshot_handler
    (target   : Guiyom.Widget.Widget_Access;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status);

  procedure text_transaction_handler
    (target      : Guiyom.Widget.Widget_Access;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status);

  procedure capture_text_snapshot_internal
    (self          : in out Object;
     require_focus : Boolean;
     snapshot      : out Guiyom.Text_Input.Snapshot;
     status        : out Guiyom.Text_Input.Status)
  is
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    selection : Guiyom.Text_Input.Selection;
    revision_before : Guiyom.Text_Document.Revision;
    revision_after  : Guiyom.Text_Document.Revision;
    document_extent : Guiyom.Text_Document.Offset;
  begin
    snapshot := (others => <>);
    status := Guiyom.Text_Input.Stale_Activation;

    -- Capture revision/extent without Widget LCBS. A concurrent document mutation
    -- is a stale observation, not permission to silently rebind an existing
    -- input revision to different document content.
    revision_before := Guiyom.Text_Document.current_revision (self.document_hold);
    document_extent := Guiyom.Text_Document.extent (self.document_hold);
    revision_after := Guiyom.Text_Document.current_revision (self.document_hold);
    if revision_before = Guiyom.Text_Document.NO_REVISION or else
       revision_before /= revision_after
    then
      status := Guiyom.Text_Input.Stale_Revision;
      return;
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;

    begin
      selection := current_input_selection (self);
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (require_focus and then not self.is_focused) or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION
      then
        status := Guiyom.Text_Input.Stale_Activation;
      elsif self.keyboard_caret_generation /= NO_GENERATION or else
            (self.async_caret_generation /= NO_GENERATION and then
             self.async_caret_generation = self.caret_request_generation)
      then
        status := Guiyom.Text_Input.Pending;
      elsif self.input_revision = Guiyom.Text_Input.Revision'Last then
        status := Guiyom.Text_Input.Limit_Exceeded;
      elsif self.input_document_revision /= revision_before then
        status := Guiyom.Text_Input.Stale_Revision;
      elsif self.input_window.valid and then
            self.input_window.selection = selection and then
            self.input_window.document_revision = revision_before
      then
        snapshot :=
          (text             => self.input_window.text,
           text_start       =>
             Guiyom.Text_Input.Offset (self.input_window.text_start),
           document_extent  =>
             Guiyom.Text_Input.Offset (self.input_window.document_extent),
           revision         => self.input_revision,
           activation_epoch => self.activation_epoch,
           selection        => selection,
           others           => <>);
        status := Guiyom.Text_Input.Applied;
      else
        -- Focus/selection authority must not depend on an asynchronous
        -- surrounding-window read finishing first. Publish the smallest valid
        -- zero-byte window at the exact focus. Rich surrounding text replaces
        -- it asynchronously when available; the input revision and document
        -- revision binding remain identical.
        snapshot :=
          (text             => UString.Null_Unbounded_String,
           text_start       => selection.focus_offset,
           document_extent  => Guiyom.Text_Input.Offset (document_extent),
           revision         => self.input_revision,
           activation_epoch => self.activation_epoch,
           selection        => selection,
           others           => <>);
        status := Guiyom.Text_Input.Applied;
      end if;

      if status = Guiyom.Text_Input.Applied then
        snapshot.multiline := True;
        if self.composition /= null then
          snapshot.composition := self.composition.value;
        end if;
        snapshot.caret := capture_cursor_geometry_locked (self);
      end if;

      if status = Guiyom.Text_Input.Applied and then
         not Guiyom.Text_Input.snapshot_mapping_valid (snapshot)
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: input snapshot violates global mapping";
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_text_snapshot_internal;

  procedure text_snapshot_handler
    (target   : Guiyom.Widget.Widget_Access;
     snapshot : out Guiyom.Text_Input.Snapshot;
     status   : out Guiyom.Text_Input.Status) is
  begin
    snapshot := (others => <>);
    status := Guiyom.Text_Input.Stale_Activation;
    if target = null or else not (target.all in Object'Class) then
      return;
    end if;

    capture_text_snapshot_internal
      (Object(target.all),
       require_focus => True,
       snapshot      => snapshot,
       status        => status);
  end text_snapshot_handler;

  function accept_generated_text
    (self : in out Object;
     text : String) return Boolean
  is
    snapshot    : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    status      : Guiyom.Text_Input.Status;
    start_pos   : Guiyom.Text_Input.Offset;
    end_pos     : Guiyom.Text_Input.Offset;
    text_bytes  : Guiyom.Text_Input.Offset;
    caret_pos   : Guiyom.Text_Input.Offset;
  begin
    if text'Length = 0 or else
       Interfaces.Unsigned_64 (text'Length) >
         Interfaces.Unsigned_64 (Guiyom.Text_Input.MAX_TRANSACTION_TEXT_BYTES)
    then
      return False;
    end if;

    if Clair.Unicode.UTF8.validate (text) /= Clair.Status.OK then
      return False;
    end if;

    capture_text_snapshot_internal
      (self,
       require_focus => True,
       snapshot      => snapshot,
       status        => status);
    if status /= Guiyom.Text_Input.Applied then
      return False;
    end if;

    start_pos := Guiyom.Text_Input.Offset'Min
      (snapshot.selection.anchor_offset, snapshot.selection.focus_offset);
    end_pos := Guiyom.Text_Input.Offset'Max
      (snapshot.selection.anchor_offset, snapshot.selection.focus_offset);
    text_bytes := Guiyom.Text_Input.Offset (text'Length);
    if text_bytes > Guiyom.Text_Input.Offset'Last - start_pos then
      return False;
    end if;
    caret_pos := start_pos + text_bytes;

    transaction.expected_revision := snapshot.revision;
    transaction.activation_epoch := snapshot.activation_epoch;
    transaction.edits.Append
      (Guiyom.Text_Input.Edit'
         (target      => (start_offset => start_pos, end_offset => end_pos),
          replacement => UString.To_Unbounded_String (text)));
    transaction.selection :=
      (anchor_offset => caret_pos, focus_offset => caret_pos);

    apply_text_transaction_internal
      (self, transaction, require_focus => True, status => status);
    return status = Guiyom.Text_Input.Applied;
  exception
    when Storage_Error =>
      return False;
  end accept_generated_text;

  function accept_unconsumed_edit_key
    (self : in out Object;
     key  : Guiyom.Events.Standard_Key) return Boolean
  is
    snapshot    : Guiyom.Text_Input.Snapshot;
    transaction : Guiyom.Text_Input.Transaction;
    status      : Guiyom.Text_Input.Status;
    start_pos   : Guiyom.Text_Input.Offset;
    end_pos     : Guiyom.Text_Input.Offset;
    target_start : Guiyom.Text_Input.Offset;
    target_end   : Guiyom.Text_Input.Offset;
    caret_pos    : Guiyom.Text_Input.Offset;
    replacement  : UString.Unbounded_String;
    expected_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;

    function adjacent_boundary
      (position : Guiyom.Text_Input.Offset;
       backward : Boolean;
       boundary_position : out Guiyom.Text_Input.Offset) return Boolean
    is
      candidate : Guiyom.Text_Input.Offset := position;
      is_boundary : Boolean := False;
      observed_revision : Guiyom.Text_Document.Revision :=
        Guiyom.Text_Document.NO_REVISION;
      document_status : Guiyom.Text_Document.Status;
    begin
      boundary_position := position;
      for byte_step in 1 .. 4 loop
        pragma Unreferenced (byte_step);
        if backward then
          if candidate = 0 then
            return False;
          end if;
          candidate := candidate - 1;
        else
          if candidate >= snapshot.document_extent then
            return False;
          end if;
          candidate := candidate + 1;
        end if;

        Guiyom.Text_Document.validate_scalar_boundary
          (self.document_hold,
           Guiyom.Text_Document.Offset (candidate),
           is_boundary,
           observed_revision,
           document_status);
        if document_status /= Guiyom.Text_Document.Success or else
           observed_revision /= expected_document_revision
        then
          return False;
        elsif is_boundary then
          boundary_position := candidate;
          return True;
        end if;
      end loop;
      return False;
    end adjacent_boundary;
  begin
    if key not in Guiyom.Events.Standard_Backspace |
                  Guiyom.Events.Standard_Delete |
                  Guiyom.Events.Standard_Enter
    then
      return False;
    end if;

    capture_text_snapshot_internal
      (self,
       require_focus => True,
       snapshot      => snapshot,
       status        => status);
    if status /= Guiyom.Text_Input.Applied then
      return False;
    end if;

    start_pos := Guiyom.Text_Input.Offset'Min
      (snapshot.selection.anchor_offset, snapshot.selection.focus_offset);
    end_pos := Guiyom.Text_Input.Offset'Max
      (snapshot.selection.anchor_offset, snapshot.selection.focus_offset);
    target_start := start_pos;
    target_end := end_pos;

    if key = Guiyom.Events.Standard_Enter then
      if start_pos = Guiyom.Text_Input.Offset'Last then
        return False;
      end if;
      replacement := UString.To_Unbounded_String
        (String'(1 => Character'Val (10)));
      caret_pos := start_pos + 1;
    else
      replacement := UString.Null_Unbounded_String;
      caret_pos := start_pos;
      if start_pos = end_pos then
        expected_document_revision :=
          Guiyom.Text_Document.current_revision (self.document_hold);
        if expected_document_revision = Guiyom.Text_Document.NO_REVISION then
          return False;
        end if;

        if key = Guiyom.Events.Standard_Backspace then
          if start_pos = 0 then
            return True;
          elsif not adjacent_boundary
              (start_pos, backward => True,
               boundary_position => target_start)
          then
            return False;
          end if;
          target_end := start_pos;
          caret_pos := target_start;
        else
          if end_pos >= snapshot.document_extent then
            return True;
          elsif not adjacent_boundary
              (end_pos, backward => False,
               boundary_position => target_end)
          then
            return False;
          end if;
          target_start := end_pos;
          caret_pos := end_pos;
        end if;
      end if;
    end if;

    transaction.expected_revision := snapshot.revision;
    transaction.activation_epoch := snapshot.activation_epoch;
    transaction.edits.Append
      (Guiyom.Text_Input.Edit'
         (target =>
            (start_offset => target_start,
             end_offset   => target_end),
          replacement => replacement));
    transaction.selection :=
      (anchor_offset => caret_pos, focus_offset => caret_pos);

    apply_text_transaction_internal
      (self, transaction, require_focus => True, status => status);
    return status = Guiyom.Text_Input.Applied;
  exception
    when Storage_Error =>
      return False;
  end accept_unconsumed_edit_key;

  function text_input_focus_handler
    (target              : Guiyom.Widget.Widget_Access;
     owner_boundary      : Guiyom.Widget.Widget_Access;
     action              : Guiyom.Widget.Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch;

  function generated_text_handler
    (target : Guiyom.Widget.Widget_Access;
     text   : String) return Boolean is
  begin
    if target = null or else not (target.all in Object'Class) then
      return False;
    end if;
    return accept_generated_text (Object (target.all), text);
  end generated_text_handler;

  function map_document_text_status
    (value : Guiyom.Text_Document.Status)
  return Guiyom.Text_Input.Status is
  begin
    case value is
      when Guiyom.Text_Document.Success =>
        return Guiyom.Text_Input.Applied;
      when Guiyom.Text_Document.Invalid_Range =>
        return Guiyom.Text_Input.Invalid_Range;
      when Guiyom.Text_Document.Invalid_UTF8 =>
        return Guiyom.Text_Input.Invalid_UTF8;
      when Guiyom.Text_Document.Limit_Exceeded =>
        return Guiyom.Text_Input.Limit_Exceeded;
      when Guiyom.Text_Document.Stale_Revision =>
        return Guiyom.Text_Input.Stale_Revision;
      when Guiyom.Text_Document.Resource_Limited =>
        return Guiyom.Text_Input.Resource_Limited;
      when Guiyom.Text_Document.Not_Found |
           Guiyom.Text_Document.Access_Denied |
           Guiyom.Text_Document.Io_Failure =>
        return Guiyom.Text_Input.External_Failure;
      when Guiyom.Text_Document.Closed |
           Guiyom.Text_Document.Invalid_State |
           Guiyom.Text_Document.Invalid_Path |
           Guiyom.Text_Document.Already_Exists =>
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: impossible document transaction status";
    end case;
  end map_document_text_status;

  procedure request_viewport_restage_async
    (self     : in out Object;
     seed     : in out Viewport_Restage_Seed;
     admitted : access Boolean := null);

  procedure reserve_staging_locked
    (self : in out Object; owner : out Staging_Owner_Access;
     retained : in out Boolean);

  procedure release_staging_composition (owner : in out Staging_Owner) is
  begin
    if owner.composition_uncertain then
      raise Program_Error with "Text Editor: composition release is quarantined";
    elsif owner.composition = null then
      return;
    end if;
    -- Detach usable authority before destruction, retaining only its exact
    -- uncertain identity. A failing release is never invoked a second time.
    owner.composition_uncertain := True;
    owner.composition_release_attempts_for_test := owner.composition_release_attempts_for_test + 1;
    if owner.composition_release_fault_for_test = 1 then
      raise Program_Error with "injected non-consuming composition release failure";
    end if;
    Guiyom.Text_Input.Composition_Storage.release (owner.composition);
    if owner.composition_release_fault_for_test = 2 then
      raise Program_Error with "injected consumed composition release failure";
    end if;
    owner.composition := null;
    owner.composition_uncertain := False;
  exception
    when others =>
      owner.uncertain := True;
      raise;
  end release_staging_composition;

  procedure note_restage_failure
    (seed : Viewport_Restage_Seed;
     failure : Ada.Exceptions.Exception_Occurrence) is
  begin
    if seed.stage /= null then
      begin
        Ada.Exceptions.Save_Occurrence (seed.stage.primary_failure, failure);
      exception when others => null; end;
    end if;
  end note_restage_failure;

  procedure release_viewport_restage_seed
    (self : in out Object; seed : in out Viewport_Restage_Seed;
     boundary_settled : access Boolean := null)
  is
    failed, recorded : Boolean := False;
    first : Ada.Exceptions.Exception_Occurrence;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        failed := True;
        begin
          Ada.Exceptions.Save_Occurrence (first, failure);
          recorded := True;
        exception when others => null; end;
      end if;
    end remember;
  begin
    if not seed.boundary_settled or else
       (boundary_settled /= null and then not boundary_settled.all)
    then
      if boundary_settled /= null then boundary_settled.all := False; end if;
      raise Program_Error with "Text Editor: seed boundary is quarantined";
    end if;
    if seed.composition /= null and then seed.stage = null then
      raise Program_Error with "Text Editor: composition seed has no durable owner";
    end if;
    seed.valid := False;
    seed.composition := null;
    if seed.stage /= null then
      begin
        release_staging_composition (seed.stage.all);
      exception
        when failure : others =>
          remember (failure);
          if not seed.stage.cleanup_failure_recorded then
            begin
              Ada.Exceptions.Save_Occurrence (seed.stage.cleanup_failure, failure);
              seed.stage.cleanup_failure_recorded := True;
            exception when others => null; end;
          end if;
      end;
      begin
        -- Publish exact Editor-owned quarantine even when Session never
        -- accepted the Work allocation. This is not a release retry.
        finish_staging (self, seed.stage'Access, seed.boundary_settled'Access);
      exception
        when failure : others => remember (failure);
      end;
    end if;
    if boundary_settled /= null then boundary_settled.all := seed.boundary_settled; end if;
    if seed.stage = null and then seed.boundary_settled then seed := (others => <>); end if;
    if failed then
      if recorded then Ada.Exceptions.Reraise_Occurrence (first); end if;
      raise Program_Error with "Text Editor: composition seed settlement failed";
    end if;
  end release_viewport_restage_seed;

  function seed_boundary_fence_for_test (self : in out Object) return Boolean is
    seed : Viewport_Restage_Seed;
    original : Staging_Owner_Access;
    result : Viewport_Status;
    settled : aliased Boolean := True;
    failures : Natural := 0;
  begin
    reserve_staging(self, seed.stage'Access, result);
    if result /= Presented then return False; end if;
    original := seed.stage;
    seed.boundary_settled := False;
    for attempt in 1 .. 2 loop
      pragma Unreferenced(attempt);
      begin release_viewport_restage_seed(self, seed, settled'Access);
      exception when Program_Error => failures := failures + 1; end;
    end loop;
    declare
      preserved : constant Boolean := failures = 2 and then not settled and then
        seed.stage = original and then original.composition_release_attempts_for_test = 0;
    begin
      -- This fixture set only a marker; no actual release was attempted.
      -- Clearing that known test input is not production quarantine recovery.
      seed.boundary_settled := True; settled := True;
      release_viewport_restage_seed(self, seed, settled'Access);
      return preserved;
    end;
  end seed_boundary_fence_for_test;

  function restage_origin_is_current_locked
    (self : in out Object; token : Guiyom.Widget.Lock_Token;
     seed : Viewport_Restage_Seed) return Boolean
  is
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    if not seed.valid or else self.staging_faulted or else
       self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       token.target = null or else token.target /= seed.boundary or else
       token.generation /= seed.boundary_generation or else
       self.request_generation /= seed.request_generation or else
       self.viewport_width /= seed.viewport_width or else
       self.horizontal_residual /= seed.horizontal_residual or else
       self.complete_rows /= seed.complete_rows or else
       self.viewport_height /= seed.viewport_height or else
       self.input_revision /= seed.input_revision or else
       capture_caret_authority_locked (self) /= seed.authority or else
       self.factory_generation /= seed.factory_generation or else
       self.theme_generation /= seed.theme_generation or else
       (seed.expected_document_revision /= Guiyom.Text_Document.NO_REVISION and then
        self.input_document_revision /= seed.expected_document_revision) or else
       (self.composition /= null and then
        self.composition.document_revision /= self.input_document_revision)
    then
      return False;
    end if;
    token.target.all.capture_theme_locked (theme, revision);
    token.target.all.capture_scales_locked (scales);
    return revision = seed.theme_revision and then
      scales.text_scale_factor = seed.text_scale;
  end restage_origin_is_current_locked;

  function restage_seed_is_current_locked
    (self : in out Object; token : Guiyom.Widget.Lock_Token;
     seed : Viewport_Restage_Seed) return Boolean is
    (restage_origin_is_current_locked (self, token, seed) and then
     (seed.stage = null or else self.composition = seed.composition));

  -- Only a newly reserved or transferred empty stage may acquire current
  -- composition. Scalar provenance, never an old borrowed pointer, authorizes it.
  -- Failure is terminal for this demand; its empty reservation still settles.
  procedure resolve_restage_composition_locked
    (self : in out Object; token : Guiyom.Widget.Lock_Token;
     seed : in out Viewport_Restage_Seed; result : out Viewport_Status)
  is
    current : Boolean;
  begin
    if seed.stage = null or else seed.composition /= null or else
       seed.stage.composition /= null or else seed.stage.composition_uncertain
    then
      raise Program_Error with "Text Editor: deferred capture has no empty stage";
    end if;
    current := restage_origin_is_current_locked (self, token, seed);
    seed.valid := False;
    result := Stale;
    if not current then return; end if;
    result := Limit_Exceeded;
    if not retain_composition (self.composition) then return; end if;
    seed.stage.composition := self.composition;
    seed.composition := self.composition;
    if self.composition /= null then
      seed.stage.composition_release_fault_for_test := self.fail_seed_release_for_test;
      self.fail_seed_release_for_test := 0;
    end if;
    seed.valid := True;
    result := Presented;
  exception
    when others =>
      seed.valid := False;
      raise;
  end resolve_restage_composition_locked;

  procedure reserve_restage_seed
    (self : in out Object; seed : in out Viewport_Restage_Seed;
     result : out Viewport_Status)
  is
    token : Guiyom.Widget.Lock_Token;
    acquired, retained, capacity : Boolean := False;
    procedure release_boundary is
    begin
      acquired := False;
      seed.boundary_settled := False;
      Guiyom.Widget.release (token);
      seed.boundary_settled := True;
    end release_boundary;
  begin
    if seed.stage /= null or else seed.composition /= null then
      raise Program_Error with "Text Editor: deferred reservation already captured";
    end if;
    result := Closed;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then seed.valid := False; return; end if;
    if self.staging_faulted then
      raise Program_Error with "Text Editor: staging ownership is quarantined";
    elsif not restage_origin_is_current_locked (self, token, seed) then
      seed.valid := False;
      result := Stale;
    else
      for slot of self.staging_slots loop
        capacity := capacity or else not slot.occupied;
      end loop;
      result := Resource_Limited;
      if capacity then
        retained := Guiyom.Widget.retain_live_locked (self'Unchecked_Access, token);
        if retained then
          reserve_staging_locked (self, seed.stage, retained);
          resolve_restage_composition_locked (self, token, seed, result);
        else
          seed.valid := False;
          result := Limit_Exceeded;
        end if;
      end if;
    end if;
    if result /= Presented then self.restage_admission_status := result; end if;
    release_boundary;
    if retained then
      retained := False;
      Guiyom.Widget.release_live (self'Unchecked_Access);
    end if;
  exception
    when failure : others =>
      if acquired then
        begin release_boundary; exception when others => null; end;
      end if;
      if retained and then seed.boundary_settled then
        retained := False;
        begin Guiyom.Widget.release_live (self'Unchecked_Access);
        exception when others => null; end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end reserve_restage_seed;

  procedure capture_viewport_restage_seed_locked
    (self                       : in out Object;
     token                      : Guiyom.Widget.Lock_Token;
     anchor_hint                : Guiyom.Text_Document.Offset;
     expected_document_revision : Guiyom.Text_Document.Revision;
     seed                       : out Viewport_Restage_Seed;
     initialize_request         : Boolean := False)
  is
    retained, capacity : Boolean := False;
    theme : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
    result : Viewport_Status;
  begin
    seed := (others => <>);
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.viewport_height = 0 or else
       self.input_revision = Guiyom.Text_Input.NO_REVISION
    then
      return;
    elsif self.request_generation = NO_GENERATION and then not initialize_request then
      return;
    end if;

    -- Initial presentation is a logical viewport request, not layout work.
    -- Commit only the bounded request identity/anchor under LCBS; actual
    -- document discovery and shaping still run through the existing Session
    -- blocking-work owner after this boundary is released.
    token.target.all.capture_theme_locked (theme, revision);
    token.target.all.capture_scales_locked (scales);
    if self.request_generation = NO_GENERATION then
      self.request_generation := INITIAL_GENERATION;
      self.requested_first_line_start := anchor_hint;
      self.requested_vertical_residual := 0;
    end if;
    seed :=
      (valid                      => True,
       anchor_hint                => anchor_hint,
       vertical_residual          => self.requested_vertical_residual,
       request_generation         => self.request_generation,
       viewport_width => self.viewport_width,
       horizontal_residual => self.horizontal_residual,
       complete_rows => self.complete_rows,
       viewport_height            => self.viewport_height,
       expected_document_revision => expected_document_revision,
       input_revision             => self.input_revision,
       authority                  => capture_caret_authority_locked (self),
       boundary                   => token.target,
       boundary_generation        => token.generation,
       factory_generation         => self.factory_generation,
       theme_generation           => self.theme_generation,
       theme_revision             => revision,
       text_scale                 => scales.text_scale_factor,
       others                     => <>);

    if self.composition /= null then
      if self.staging_faulted then
        raise Program_Error with "Text Editor: composition staging is quarantined";
      end if;
      for slot of self.staging_slots loop
        capacity := capacity or else not slot.occupied;
      end loop;
      if not capacity then
        -- Retain only scalar intent until an actual existing slot returns.
        self.restage_admission_status := Resource_Limited;
        return;
      end if;
      retained := Guiyom.Widget.retain_live_locked (self'Unchecked_Access, token);
      if not retained then
        seed.valid := False;
        self.restage_admission_status := Limit_Exceeded;
        return;
      end if;
      reserve_staging_locked (self, seed.stage, retained);
      if seed.stage = null or else retained then
        raise Program_Error with "Text Editor: reserved composition capacity changed";
      end if;
      resolve_restage_composition_locked (self, token, seed, result);
      if result /= Presented then self.restage_admission_status := result; end if;
    end if;
  end capture_viewport_restage_seed_locked;

  function presentation_transition_is_current
    (self : Object) return Boolean is
    (self.presentation_transition_revision /=
       Guiyom.Text_Input.NO_REVISION and then
     self.presentation_transition_revision = self.input_revision);

  procedure revoke_transition_presentation
    (self             : in out Object;
     revision         : Guiyom.Text_Input.Revision;
     boundary_settled : in out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    revoked : Boolean := False;
  begin
    if not boundary_settled then
      raise Program_Error with "Text Editor: transition boundary is quarantined";
    elsif revision = Guiyom.Text_Input.NO_REVISION then
      return;
    end if;

    -- Revocation is failure settlement, not speculative staging.
    -- Callers reach here after transaction LCBS is released or from the
    -- existing Session blocking-work owner, so settlement must not be lost
    -- on transient boundary contention.
    boundary_settled := False;
    Guiyom.Widget.acquire (self, token);
    begin
      if self.presentation_transition_revision = revision then
        self.presentation_transition_revision := Guiyom.Text_Input.NO_REVISION;
        self.published_document_revision := Guiyom.Text_Document.NO_REVISION;
        revoked := True;
      end if;
    exception
      when failure : others =>
        begin
          Guiyom.Widget.release (token);
          boundary_settled := True;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    Guiyom.Widget.release (token);
    boundary_settled := True;

    -- Repaint reacquires authority internally and exposes no settlement
    -- receipt on failure. Do not assume that an exception is only a failed
    -- notification: preserve the existing quarantine fence until it returns.
    if revoked then
      boundary_settled := False;
      self.repaint;
      boundary_settled := True;
    end if;
  end revoke_transition_presentation;

  procedure apply_text_transaction_internal
    (self          : in out Object;
     transaction   : Guiyom.Text_Input.Transaction;
     require_focus : Boolean;
     status        : out Guiyom.Text_Input.Status)
  is
    edit_count : constant Natural := Natural(transaction.edits.length);
    document_edits : Guiyom.Text_Document.Edit_Array
      (1 .. Natural'Max (1, edit_count));
    boundaries : Guiyom.Text_Document.Boundary_Array (1 .. 4);
    boundary_count : Natural := 2;
    prepared : Guiyom.Text_Document.Prepared_Edits;
    document_status : Guiyom.Text_Document.Status;
    observed_input_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    observed_activation : Guiyom.Text_Input.Activation_Epoch :=
      Guiyom.Text_Input.NO_ACTIVATION;
    observed_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    current_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    candidate_composition : Composition_State_Access := null;
    previous_composition  : Composition_State_Access := null;
    document_changes : Boolean := False;
    resulting_document_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    restage_seed : Viewport_Restage_Seed;
    restage_required : Boolean := False;
    text_restage_required : Boolean := False;
    restage_admitted : aliased Boolean := False;
    transition_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    commit_available : Boolean := False;
    index    : Positive := 1;
    cleanup_attempted, previous_release_attempted : Boolean := False;
    cleanup_failed : Boolean := False;
    committed : Boolean := False;
    boundary_settled : aliased Boolean := True;

    procedure release_boundary is
    begin
      acquired := False;
      boundary_settled := False;
      Guiyom.Widget.release (token);
      boundary_settled := True;
    end release_boundary;

    procedure cleanup_candidates is
      failed, recorded : Boolean := False;
      first : Ada.Exceptions.Exception_Occurrence;
      procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          failed := True;
          begin
            Ada.Exceptions.Save_Occurrence (first, failure);
            recorded := True;
          exception when others => null; end;
        end if;
      end remember;
    begin
      if cleanup_attempted or else not boundary_settled then return; end if;
      cleanup_attempted := True;
      -- Settle the captured obligation independently of transaction candidates.
      begin
        release_viewport_restage_seed (self, restage_seed, boundary_settled'Access);
      exception when failure : others => remember (failure); end;
      if boundary_settled then
        begin release_composition (candidate_composition);
        exception when failure : others => remember (failure); end;
        if not previous_release_attempted then
          previous_release_attempted := True;
          begin release_composition (previous_composition);
          exception when failure : others => remember (failure); end;
        end if;
      end if;
      if failed then
        cleanup_failed := True;
        if recorded then Ada.Exceptions.Reraise_Occurrence (first); end if;
        raise Program_Error with "Text Editor: transaction cleanup failed";
      end if;
    end cleanup_candidates;

    function remap_viewport_anchor
      (anchor : Guiyom.Text_Document.Offset)
       return Guiyom.Text_Document.Offset
    is
      mapped : Guiyom.Text_Input.Offset := Guiyom.Text_Input.Offset(anchor);
    begin
      for edit of transaction.edits loop
        declare
          start_offset : constant Guiyom.Text_Input.Offset :=
            edit.target.start_offset;
          end_offset : constant Guiyom.Text_Input.Offset :=
            edit.target.end_offset;
          replacement_length : constant Guiyom.Text_Input.Offset :=
            Guiyom.Text_Input.Offset(UString.Length (edit.replacement));
          suffix : Guiyom.Text_Input.Offset;
        begin
          if mapped < start_offset then
            null;
          elsif mapped >= end_offset then
            suffix := mapped - end_offset;
            if replacement_length >
                 Guiyom.Text_Input.Offset'Last - start_offset or else
               suffix >
                 Guiyom.Text_Input.Offset'Last -
                   (start_offset + replacement_length)
            then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: committed edit cannot remap viewport anchor";
            end if;
            mapped := start_offset + replacement_length + suffix;
          else
            mapped := start_offset;
          end if;
        end;
      end loop;
      return Guiyom.Text_Document.Offset(mapped);
    end remap_viewport_anchor;
  begin
    status := Guiyom.Text_Input.validate_transaction_shape (transaction);
    if status /= Guiyom.Text_Input.Applied then
      return;
    end if;

    begin
      if transaction.composition.active then
        candidate_composition :=
          new Composition_State'
            (reference_count   => 1,
             document_revision => Guiyom.Text_Document.NO_REVISION,
             value             => transaction.composition);
      end if;

      if edit_count = 0 then
        document_edits (1) :=
          (start_offset => 0,
           end_offset   => 0,
           replacement  => UString.Null_Unbounded_String);
      else
        for edit of transaction.edits loop
          document_edits (index) :=
            (start_offset => Guiyom.Text_Document.Offset
               (edit.target.start_offset),
             end_offset   => Guiyom.Text_Document.Offset
               (edit.target.end_offset),
             replacement  => edit.replacement);
          if edit.target.start_offset /= edit.target.end_offset or else
             UString.Length (edit.replacement) /= 0
          then
            document_changes := True;
          end if;
          index := index + 1;
        end loop;
      end if;
    exception
      when failure : Storage_Error =>
        begin cleanup_candidates;
        exception when others => Ada.Exceptions.Reraise_Occurrence (failure); end;
        status := Guiyom.Text_Input.Resource_Limited;
        return;
    end;

    boundaries (1) := Guiyom.Text_Document.Offset
      (transaction.selection.anchor_offset);
    boundaries (2) := Guiyom.Text_Document.Offset
      (transaction.selection.focus_offset);
    if transaction.composition.active then
      boundary_count := 4;
      boundaries (3) := Guiyom.Text_Document.Offset
        (transaction.composition.replacement_range.start_offset);
      boundaries (4) := Guiyom.Text_Document.Offset
        (transaction.composition.replacement_range.end_offset);
    end if;

    -- Document authority is sampled outside Widget LCBS. The prepared mutation
    -- and nonblocking commit gate below revalidate it before publication.
    current_document_revision :=
      Guiyom.Text_Document.current_revision (self.document_hold);
    if current_document_revision = Guiyom.Text_Document.NO_REVISION then
      cleanup_candidates;
      status := Guiyom.Text_Input.Stale_Revision;
      return;
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup_candidates;
      status := Guiyom.Text_Input.Stale_Activation;
      return;
    end if;
    begin
      if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         (require_focus and then not self.is_focused) or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION or else
         transaction.activation_epoch /= self.activation_epoch
      then
        status := Guiyom.Text_Input.Stale_Activation;
      elsif transaction.expected_revision /= self.input_revision then
        status := Guiyom.Text_Input.Stale_Revision;
      elsif self.keyboard_caret_generation /= NO_GENERATION or else
            (self.async_caret_generation /= NO_GENERATION and then
             self.async_caret_generation = self.caret_request_generation)
      then
        status := Guiyom.Text_Input.Pending;
      elsif self.input_revision = Guiyom.Text_Input.Revision'Last then
        status := Guiyom.Text_Input.Limit_Exceeded;
      elsif self.input_document_revision /= current_document_revision then
        status := Guiyom.Text_Input.Stale_Revision;
      else
        observed_input_revision := self.input_revision;
        observed_activation := self.activation_epoch;
        observed_document_revision := self.input_document_revision;
        status := Guiyom.Text_Input.Applied;
      end if;
    exception
      when failure : others =>
        begin release_boundary; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    release_boundary;
    if status /= Guiyom.Text_Input.Applied then
      cleanup_candidates;
      return;
    end if;

    Guiyom.Text_Document.prepare_edits
      (self.document_hold,
       observed_document_revision,
       document_edits,
       boundaries (1 .. boundary_count),
       prepared,
       document_status);
    if document_status /= Guiyom.Text_Document.Success then
      cleanup_candidates;
      status := map_document_text_status (document_status);
      return;
    end if;

    resulting_document_revision := observed_document_revision;
    if document_changes then
      if observed_document_revision = Guiyom.Text_Document.Revision'Last then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: prepared document edit cannot advance revision";
      end if;
      resulting_document_revision := observed_document_revision + 1;
    end if;

    loop
      commit_available := False;
      Guiyom.Widget.try_acquire (self, token, acquired);
      if not acquired then
        cleanup_candidates;
        status := Guiyom.Text_Input.Stale_Activation;
        return;
      end if;

      begin
        if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
           (require_focus and then not self.is_focused) or else
           self.activation_epoch /= observed_activation or else
           transaction.activation_epoch /= observed_activation
        then
          status := Guiyom.Text_Input.Stale_Activation;
        elsif self.keyboard_caret_generation /= NO_GENERATION or else
              (self.async_caret_generation /= NO_GENERATION and then
               self.async_caret_generation = self.caret_request_generation)
        then
          status := Guiyom.Text_Input.Pending;
        elsif self.input_revision /= observed_input_revision or else
              transaction.expected_revision /= observed_input_revision or else
              self.input_document_revision /= observed_document_revision
        then
          status := Guiyom.Text_Input.Stale_Revision;
        else
          Guiyom.Text_Document.try_commit_prepared_edits
            (self.document_hold,
             prepared,
             commit_available,
             document_status);
          if commit_available then
            if document_status = Guiyom.Text_Document.Success then
              if candidate_composition /= null then
                candidate_composition.document_revision :=
                  resulting_document_revision;
              end if;
              previous_composition := self.composition;
              self.composition := candidate_composition;
              candidate_composition := null;
              committed := True;
              self.vertical_goal := Vertical_Goal_State'(others => <>);
              self.input_selection := transaction.selection;
              self.input_document_revision := resulting_document_revision;
              self.caret := Caret_State'(others => <>);
              self.cim_cursor_rect_pending := False;
              advance_input_revision (self);
              text_restage_required :=
                document_changes or else
                previous_composition /= null or else
                self.composition /= null;
              restage_required := text_restage_required or else
                transaction.selection.anchor_offset /= transaction.selection.focus_offset;
              if text_restage_required then
                -- Preserve the last complete frame only while the exact
                -- current semantic revision receives an admitted replacement
                -- stage. The outside-LCBS admission/failure paths below revoke
                -- this fence if no bounded replacement owns forward progress.
                self.presentation_transition_revision := self.input_revision;
                transition_revision := self.input_revision;
              end if;
              if restage_required then
                -- Selection-only changes retain valid text. The old overlay is
                -- immediately suppressed by its separate input provenance.
                capture_viewport_restage_seed_locked
                  (self, token,
                   remap_viewport_anchor (self.requested_first_line_start),
                   resulting_document_revision,
                   restage_seed);
              end if;
              status := Guiyom.Text_Input.Applied;
            else
              status := map_document_text_status (document_status);
            end if;
          end if;
        end if;
      exception
        when failure : others =>
          begin release_boundary; exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence (failure);
      end;
      release_boundary;

      exit when status /= Guiyom.Text_Input.Applied or else commit_available;
      delay 0.0;
    end loop;

    if status = Guiyom.Text_Input.Applied then
      previous_release_attempted := True;
      release_composition (previous_composition);
      if self.fail_restage_tail_for_test then
        self.fail_restage_tail_for_test := False;
        raise Program_Error with "injected transaction restage tail failure";
      end if;
      if restage_required then
        request_viewport_restage_async
          (self,
           restage_seed,
           (if text_restage_required then restage_admitted'Access else null));
      end if;
      if text_restage_required and then not restage_admitted then
        revoke_transition_presentation
          (self, transition_revision, boundary_settled);
      end if;
      request_current_input_window_async (self);
      self.repaint;
    else
      cleanup_candidates;
    end if;
  exception
    when failure : others =>
      note_restage_failure (restage_seed, failure);
      if acquired then
        begin release_boundary; exception when others => null; end;
      end if;
      begin
        revoke_transition_presentation
          (self, transition_revision, boundary_settled);
      exception
        when cleanup_failure : others =>
          -- Preserve the initiating failure and still settle independent known
          -- ownership. A failed boundary release leaves cleanup fenced off.
          if restage_seed.stage /= null and then
             not restage_seed.stage.cleanup_failure_recorded
          then
            begin
              Ada.Exceptions.Save_Occurrence
                (restage_seed.stage.cleanup_failure, cleanup_failure);
              restage_seed.stage.cleanup_failure_recorded := True;
            exception when others => null; end;
          end if;
      end;
      begin
        cleanup_candidates;
      exception
        when others => Ada.Exceptions.Reraise_Occurrence (failure);
      end;
      if Ada.Exceptions.Exception_Identity (failure) = Storage_Error'Identity and then
         not committed and then not cleanup_failed and then boundary_settled
      then
        status := Guiyom.Text_Input.Resource_Limited;
      else
        Ada.Exceptions.Reraise_Occurrence (failure);
      end if;
  end apply_text_transaction_internal;

  procedure text_transaction_handler
    (target      : Guiyom.Widget.Widget_Access;
     transaction : Guiyom.Text_Input.Transaction;
     status      : out Guiyom.Text_Input.Status) is
  begin
    status := Guiyom.Text_Input.Stale_Activation;
    if target = null or else not (target.all in Object'Class) then
      return;
    end if;

    apply_text_transaction_internal
      (Object(target.all), transaction, require_focus => True, status => status);
  end text_transaction_handler;

  function create
    (document : Guiyom.Text_Document.Context;
     factory  : Guiyom.Text_Layout_Factory.Factory_Access := null)
  return Text_Editor_Access
  is
    editor : constant Text_Editor_Access := new Object;
    widget : Guiyom.Widget.Widget_Access;
    status : Guiyom.Text_Document.Status;
  begin
    Guiyom.Text_Document.acquire_hold (document, editor.document_hold, status);
    if status /= Guiyom.Text_Document.Success then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: document must be open";
    end if;

    editor.input_document_revision :=
      Guiyom.Text_Document.current_revision (editor.document_hold);
    if editor.input_document_revision = Guiyom.Text_Document.NO_REVISION then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: document has no revision";
    end if;

    editor.generated_text_handler := generated_text_handler'Access;
    editor.text_snapshot_handler := text_snapshot_handler'Access;
    editor.text_transaction_handler := text_transaction_handler'Access;
    editor.text_input_focus_handler := text_input_focus_handler'Access;
    editor.set_focusable (True);

    if factory /= null then
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(editor.all), factory);
    end if;

    Guiyom.Widget.Text_Input_Cim.initialize
      (editor.cim_context,
       CIM_CB'Access,
       CIM_TEXT_CB'Access,
       to_system_address (editor));

    return editor;
  exception
    when others =>
      widget := Guiyom.Widget.Widget_Access(editor);
      Guiyom.Widget.destroy (widget);
      raise;
  end create;

  procedure reset_staging_owner (owner : in out Staging_Owner) is
  begin
    Ada.Exceptions.Save_Occurrence (owner.primary_failure, Ada.Exceptions.Null_Occurrence);
    owner.factory := null;
    owner.provider := null;
    owner.cleanup_failure_recorded := False;
    owner.composition_release_attempts_for_test := 0;
    owner.composition_release_fault_for_test := 0;
  end reset_staging_owner;

  -- Caller owns current LCBS and a separately acquired Widget retain. A
  -- successful reservation transfers that retain to the existing inline slot.
  procedure reserve_staging_locked
    (self : in out Object; owner : out Staging_Owner_Access;
     retained : in out Boolean)
  is
  begin
    owner := null;
    if not retained then
      raise Program_Error with "Text Editor: staging reservation has no retain";
    elsif self.staging_faulted then
      raise Program_Error with "Text Editor: staging ownership is quarantined";
    end if;
    for slot of self.staging_slots loop
      if not slot.occupied then
        if slot.quarantined or else slot.owner.uncertain or else
           slot.owner.layout /= null or else slot.owner.provider_acquired or else
           Guiyom.Text_Document.is_active (slot.owner.document) or else
           not Guiyom.Render_Resources.is_null (slot.owner.resource) or else
           Guiyom.Render_Resources.length (slot.owner.resources) /= 0 or else
           slot.owner.composition /= null or else slot.owner.composition_uncertain
        then
          raise Program_Error with "Text Editor: idle staging slot still owns dependencies";
        end if;
        reset_staging_owner (slot.owner);
        slot.occupied := True;
        slot.quarantined := False;
        owner := slot.owner'Unchecked_Access;
        retained := False;
        return;
      end if;
    end loop;
  end reserve_staging_locked;

  procedure reserve_staging
    (self : in out Object; owner_ref : not null access Staging_Owner_Access;
     result : out Viewport_Status)
  is
    owner : Staging_Owner_Access renames owner_ref.all;
    widget : constant Guiyom.Widget.Widget_Access := self'Unchecked_Access;
    token : Guiyom.Widget.Lock_Token;
    acquired, retained : Boolean := False;
  begin
    owner := null;
    result := Resource_Limited;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then result := Closed; return; end if;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if acquired then
      reserve_staging_locked (self, owner, retained);
      if owner /= null then result := Presented; end if;
      Guiyom.Widget.release (token);
      acquired := False;
    else
      result := Closed;
    end if;
    if retained then
      retained := False;
      Guiyom.Widget.release_live (widget);
    end if;
  exception
    when others =>
      if acquired then Guiyom.Widget.release (token); end if;
      if retained then Guiyom.Widget.release_live (widget); end if;
      raise;
  end reserve_staging;

  procedure finish_staging
    (self : in out Object; owner_ref : not null access Staging_Owner_Access;
     boundary_settled : access Boolean := null)
  is
    completed : aliased Boolean := False;
    owner : Staging_Owner_Access renames owner_ref.all;
    token : Guiyom.Widget.Lock_Token;
    slot_index : Natural := 0;
    quarantined, transferred, any_occupied : Boolean := False;
    emitter : Presentation.Selection_Restage_Node_Access := null;
    waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
    pause_emitter : Boolean := False;

    procedure publish_completion is
    begin
      if boundary_settled /= null then boundary_settled.all := completed; end if;
    end publish_completion;

    procedure take_waiter_locked is
    begin
      waiter := self.staging_waiter;
      self.staging_waiter := Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
    end take_waiter_locked;

    -- Called under exact Editor LCBS. The node mutex remains innermost.
    -- If the old retain already settled, the lock-free retain operation
    -- reserves a new one before this slot can ever be advertised free.
    procedure offer_progress_locked (retain_settled : Boolean) is
      node : constant Presentation.Selection_Restage_Node_Access :=
        self.pending_restage'Unchecked_Access;
      can_transfer : Boolean;
      candidate : Viewport_Restage_Seed;
      result : Viewport_Status;
    begin
      node.mutex.lock;
      begin
        if node.state = Presentation.Queued and then not node.emitter_failed and then
           self.pending_restage_seed.stage = null
        then
          can_transfer := not self.staging_faulted and then not quarantined and then
            self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive;
          if can_transfer and then retain_settled then
            can_transfer := Guiyom.Widget.retain_live_locked
              (self'Unchecked_Access, token);
          end if;
          if can_transfer then
            reset_staging_owner (owner.all);
            -- This local view borrows the caller-owned slot until all
            -- fallible capture completes. It is never a cleanup owner.
            candidate := self.pending_restage_seed;
            candidate.stage := owner;
            begin
              resolve_restage_composition_locked (self, token, candidate, result);
              if result /= Presented then self.restage_admission_status := result; end if;
            exception
              when others =>
                self.pending_restage_seed.valid := False;
                raise;
            end;
            self.pending_restage_seed := candidate;
            owner := null;
            transferred := True;
          else
            -- Retain saturation has no readiness event. This opportunity
            -- cancels the demand once, even if that count later decreases.
            self.pending_restage_seed.valid := False;
            self.restage_admission_status :=
              (if self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
                  not self.staging_faulted then Limit_Exceeded else Closed);
          end if;
          -- A dead/faulted Editor also wakes once, solely to cancel its node.
          -- Replacement may have reused an active emitter, or that emitter
          -- may already have issued the ready opportunity. Neither case needs
          -- a second emitter; both must still receive this exact reservation.
          if not node.ready and then not node.emitter_active then
            node.emitter_active := True;
            emitter := node;
            pause_emitter := self.pause_stage_emitter_for_test;
          end if;
        end if;
      exception
        when others => node.mutex.unlock; raise;
      end;
      node.mutex.unlock;
    end offer_progress_locked;

    procedure notify_progress is
      captured : constant Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter := waiter;
    begin
      waiter := Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
      if emitter /= null then
        -- The fenced original-Window node and reserved slot keep this test
        -- pause safe across reparent/retirement. No Editor access follows emit.
        if pause_emitter then
          self.stage_emitter_paused_for_test := True;
          while self.pause_stage_emitter_for_test loop delay 0.001; end loop;
          self.stage_emitter_paused_for_test := False;
        end if;
        declare
          current : constant Presentation.Selection_Restage_Node_Access := emitter;
        begin
          emitter := null;
          begin
            Presentation.emit_selection_staging_ready (current, completed'Access);
          exception
            when failure : others =>
              if completed and then captured.notify /= null then
                begin captured.notify (captured.owner, captured.identity, captured.claim_id);
                exception when others => null; end;
              end if;
              Ada.Exceptions.Reraise_Occurrence (failure);
          end;
        end;
      end if;
      publish_completion;
      if completed and then captured.notify /= null then
        captured.notify (captured.owner, captured.identity, captured.claim_id);
      end if;
    end notify_progress;
  begin
    publish_completion;
    if owner = null then
      raise Program_Error with "Text Editor: staging completion lost its owner";
    end if;
    self.acquire (token);
    begin
      for index in self.staging_slots'Range loop
        if self.staging_slots(index).occupied and then
           self.staging_slots(index).owner'Unchecked_Access = owner
        then
          slot_index := index;
          quarantined := owner.uncertain or else owner.layout /= null or else
            owner.provider_acquired or else Guiyom.Text_Document.is_active (owner.document) or else
            not Guiyom.Render_Resources.is_null (owner.resource) or else
            Guiyom.Render_Resources.length (owner.resources) /= 0 or else owner.composition /= null;
          if quarantined then
            self.staging_slots(index).quarantined := True;
            self.staging_faulted := True;
            take_waiter_locked;
          end if;
          exit;
        end if;
      end loop;
      if slot_index = 0 then
        raise Program_Error with "Text Editor: staging completion has no registered owner";
      end if;
      offer_progress_locked (False);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    completed := True;
    publish_completion;
    if transferred then
      -- Actual owner/retain transfer: no free capacity is exposed to steal.
      owner := null;
      notify_progress;
      return;
    elsif quarantined then
      owner := null;
      notify_progress;
      raise Program_Error with "Text Editor: staging completion retains quarantined ownership";
    end if;

    -- The slot remains occupied until its physical retain has settled.
    completed := False;
    publish_completion;
    begin
      Guiyom.Widget.release_live (self'Unchecked_Access);
    exception
      when failure : others =>
        self.acquire (token);
        self.staging_slots(slot_index).quarantined := True;
        self.staging_faulted := True;
        owner.uncertain := True;
        Ada.Exceptions.Save_Occurrence (owner.primary_failure, failure);
        take_waiter_locked;
        offer_progress_locked (False);
        Guiyom.Widget.release (token);
        owner := null;
        begin notify_progress; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    if self.pause_stage_settlement_for_test then
      self.stage_settlement_paused_for_test := True;
      while self.pause_stage_settlement_for_test loop delay 0.001; end loop;
      self.stage_settlement_paused_for_test := False;
    end if;
    self.acquire (token);
    begin
      if not self.staging_slots(slot_index).occupied or else
         self.staging_slots(slot_index).owner'Unchecked_Access /= owner
      then
        raise Program_Error with "Text Editor: staging slot changed before settlement";
      end if;
      -- Close publication between the first check and retain settlement.
      if emitter = null then offer_progress_locked (True); end if;
      if not transferred then
        self.staging_slots(slot_index).occupied := False;
        self.staging_slots(slot_index).quarantined := False;
        owner := null;
        for slot of self.staging_slots loop
          any_occupied := any_occupied or else slot.occupied;
        end loop;
        if not any_occupied then take_waiter_locked; end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    completed := True;
    publish_completion;
    owner := null;
    notify_progress;
  exception
    when failure : others =>
      publish_completion;
      if emitter /= null then
        -- A broken LCBS release is terminal retained authority, not a
        -- retryable readiness hint. No Registry/Widget calls follow it.
        emitter.mutex.lock;
        emitter.emitter_failed := True;
        emitter.emitter_active := False;
        emitter.mutex.unlock;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end finish_staging;

  procedure destroy_staging_layout (owner : in out Staging_Owner) is
    status : Clair.Status.Code;
  begin
    if owner.uncertain then
      return;
    elsif owner.layout = null then
      return;
    elsif owner.factory = null then
      raise Program_Error with "Text Editor: staging layout lost its factory";
    end if;
    owner.uncertain := True;
    status := owner.factory.destroy_layout (owner.layout);
    if status /= Clair.Status.OK or else owner.layout /= null then
      raise Program_Error with "Text Editor: staging layout cleanup failed";
    end if;
    owner.uncertain := False;
  end destroy_staging_layout;

  procedure release_staging_provider (owner : in out Staging_Owner) is
    status : Clair.Status.Code;
  begin
    if owner.uncertain or else not owner.provider_acquired then
      return;
    end if;
    owner.uncertain := True;
    status := owner.provider.release;
    if status /= Clair.Status.OK then
      raise Program_Error with "Text Editor: staging provider release failed";
    end if;
    owner.provider_acquired := False;
    owner.uncertain := False;
  end release_staging_provider;

  -- Caller owns the provider lease and any returned layout, including failure
  -- cleanup. The by-reference slot publishes ownership before any raising
  -- layout configuration call. Keep document segmentation and no-wrap line
  -- geometry identical for viewport construction and unpublished measurement.
  procedure build_document_line_layout
    (hold              : in out Guiyom.Text_Document.Hold;
     revision          : Guiyom.Text_Document.Revision;
     document_extent   : Guiyom.Text_Document.Offset;
     line_start        : Guiyom.Text_Document.Offset;
     factory           : not null Guiyom.Text_Layout_Factory.Factory_Access;
     font              : Guiyom.Fonts.Description;
     color             : Guiyom.Color_RGBA;
     byte_budget       : Guiyom.Text_Document.Offset;
     layout            : not null access Guiyom.Text_Layout.Layout_Access;
     segment_start     : out Guiyom.Text_Document.Offset;
     segment_limit     : out Guiyom.Text_Document.Offset;
     segment_end       : out Guiyom.Text_Document.Offset;
     text_bytes        : out Guiyom.Text_Document.Offset;
     extents           : out Guiyom.Text_Layout.Extents;
     status            : out Viewport_Status;
     segment_anchor    : Guiyom.Text_Document.Offset := 0;
     read_budget       : access Guiyom.Text_Document.Offset := null;
     layout_budget     : access Natural := null)
  is
    text : UString.Unbounded_String;
    factory_status : Clair.Status.Code;
  begin
    if layout.all /= null then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: line layout destination is not empty";
    end if;
    segment_start := 0;
    segment_limit := 0;
    segment_end := 0;
    text_bytes := 0;
    extents := (width => 0, height => 0);
    -- At most ten <=8-byte scalar-boundary probes in stable-grid resolution.
    -- Charge before work, including candidates abandoned by promotion.
    if not charge_read (read_budget, 80) or else
       (layout_budget /= null and then layout_budget.all = 0)
    then
      status := Resource_Limited; return;
    end if;
    if layout_budget /= null then layout_budget.all := layout_budget.all - 1; end if;
    resolve_segment_bounds
      (hold, revision, document_extent, line_start,
       Guiyom.Text_Document.Offset'Max (line_start, segment_anchor),
       segment_start, segment_limit, status);
    if status /= Presented then
      return;
    end if;
    stage_segment_text
      (hold, revision, segment_start, segment_limit, text, segment_end, status, read_budget);
    if status /= Presented then
      return;
    end if;
    text_bytes := Guiyom.Text_Document.Offset(UString.Length (text));
    if text_bytes > byte_budget then
      status := Resource_Limited;
      return;
    end if;
    factory_status := factory.create_layout (layout.all);
    if factory_status = Clair.Status.OUT_OF_MEMORY then
      status := Resource_Limited;
      return;
    elsif factory_status /= Clair.Status.OK or else layout.all = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: text layout creation failed";
    end if;
    layout.all.set_text (UString.To_String (text));
    layout.all.set_font_description (font);
    layout.all.set_text_color (color);
    layout.all.set_wrap_mode (Guiyom.Text_Layout.None);
    layout.all.set_max_width (-1);
    extents := layout.all.get_extents;
    if extents.width < 0 or else extents.height <= 0 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: typography returned invalid line extents";
    end if;
    status := Presented;
  end build_document_line_layout;

  procedure stage_viewport_anchor_owned
    (self              : in out Object;
     first_line_start  : Guiyom.Text_Document.Offset;
     vertical_residual : Guiyom.Extent;
     requirements      : Viewport_Stage_Requirements;
     result            : out Viewport_Status;
     produced_generation : out Generation;
     owner : not null access Staging_Owner;
     publication : access Viewport_Stage_Requirements := null;
     budget : access Placement_Budget := null)
  is
    Abort_Viewport : exception;
    Require_Complete_Rows : exception;
    Resolve_Viewport_Point : exception;

    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;

    work_hold : Guiyom.Text_Document.Hold renames owner.document;
    document_status : Guiyom.Text_Document.Status :=
      Guiyom.Text_Document.Invalid_State;
    expected_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    document_extent : Guiyom.Text_Document.Offset := 0;

    factory : Guiyom.Text_Layout_Factory.Factory_Access renames owner.factory;
    provider : Guiyom.Text_Layout_Provider.Provider_Access renames owner.provider;
    provider_acquired : Boolean renames owner.provider_acquired;
    factory_status : Clair.Status.Code := Clair.Status.OK;

    captured_factory_generation : Generation := NO_GENERATION;
    captured_theme_generation   : Generation := NO_GENERATION;
    captured_request_generation : Generation := NO_GENERATION;
    captured_viewport_width : Guiyom.Extent := 0;
    captured_horizontal_residual : Guiyom.Extent := 0;
    captured_complete_rows : Boolean := False;
    candidate_complete_rows : Boolean := False;
    local_budget : aliased Placement_Budget;
    active_budget : constant access Placement_Budget :=
      (if budget = null then local_budget'Access else budget);
    read_budget : Guiyom.Text_Document.Offset renames active_budget.read_bytes;
    layout_budget : Natural renames active_budget.layouts;
    candidate_horizontal_residual : Guiyom.Extent := 0;
    measuring_point : Boolean :=
      requirements.reveal.enabled and then
      requirements.reveal.mode = Reveal_Viewport_Point;
    reveal_goal_x : Guiyom.Coord := requirements.reveal.goal_x;
    captured_viewport_height     : Guiyom.Extent := 0;
    captured_theme               : Guiyom.Theme.Definition;
    captured_theme_revision      : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    captured_scales              : Guiyom.Scale_Set;
    captured_font                : Guiyom.Fonts.Description;
    captured_theme_boundary : Guiyom.Widget.Widget_Access := null;
    pause_staging : Boolean := False;

    captured_composition : Composition_State_Access renames owner.composition;
    captured_input_revision : Guiyom.Text_Input.Revision :=
      Guiyom.Text_Input.NO_REVISION;
    candidate_projection : Composition_Projection;
    projection_status : Guiyom.Text_Input.Status := Guiyom.Text_Input.Applied;
    candidate_projection_active : Boolean := False;

    candidate_resources : Guiyom.Render_Resources.Paragraph_Reference_List renames owner.resources;
    candidate_lines     : Viewport_Line_Array;
    candidate_line_count : Natural := 0;
    candidate_staged_bytes : Guiyom.Text_Document.Offset := 0;
    candidate_discovery_bytes : Guiyom.Text_Document.Offset := 0;
    candidate_presentation_spans :
      Viewport_Presentation_Span_Vectors.Vector;
    candidate_composition_caret : Composition_Caret_State;
    candidate_selection : Selection_Presentation_State;
    captured_selection : Guiyom.Text_Input.Selection;
    captured_selection_document_revision : Guiyom.Text_Document.Revision;
    candidate_reveal_caret : Caret_State;
    candidate_reveal_selection : Guiyom.Text_Input.Selection;

    MAX_COMPOSITION_PRESENTATION_RANGES : constant Positive :=
      Guiyom.Text_Input.MAX_PREEDIT_ATTRIBUTES + 1;
    type Composition_Presentation_Range_Array is
      array (1 .. MAX_COMPOSITION_PRESENTATION_RANGES) of
        Guiyom.Text_Input.Text_Range;
    highlight_ranges : Composition_Presentation_Range_Array;
    highlight_range_count : Natural := 0;
    underline_ranges : Composition_Presentation_Range_Array;
    underline_range_count : Natural := 0;
    composition_caret_local : Guiyom.Text_Input.Offset := 0;
    composition_caret_active : Boolean := False;

    candidate_layout : Guiyom.Text_Layout.Layout_Access renames owner.layout;
    candidate_resource : Guiyom.Render_Resources.Paragraph_Reference renames owner.resource;
    candidate_extents : Guiyom.Text_Layout.Extents := (width => 0, height => 0);
    staged_text : UString.Unbounded_String;

    stable_start : Guiyom.Text_Document.Offset := 0;
    stable_limit : Guiyom.Text_Document.Offset := 0;
    actual_end   : Guiyom.Text_Document.Offset := 0;
    current_line_start : Guiyom.Text_Document.Offset := first_line_start;
    current_x : Guiyom.Coord := 0;
    current_row_end : Boolean := False;
    current_y : Guiyom.Coord := -Guiyom.Coord(vertical_residual);
    covered_height : Guiyom.Extent := 0;
    viewport_complete : Boolean := False;

    anchors      : Guiyom.Text_Document.Line_Anchor_Array;
    anchor_count : Natural := 0;
    anchor_index : Natural := 0;
    discovery_cursor : Guiyom.Text_Document.Offset := first_line_start;

    projected_first_line_start : Guiyom.Text_Input.Offset := 0;
    projected_current_line_start : Guiyom.Text_Input.Offset := 0;
    projected_actual_end : Guiyom.Text_Input.Offset := 0;
    projected_discovery_cursor : Guiyom.Text_Input.Offset := 0;
    projected_line_found_lf : Boolean := False;

    cleanup_failed : Boolean := False;
    cleanup_attempted : Boolean := False;
    first_cleanup_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember_cleanup_failure
      (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not cleanup_failed then
        cleanup_failed := True;
        begin
          Ada.Exceptions.Save_Occurrence (first_cleanup_failure, failure);
          Ada.Exceptions.Save_Occurrence (owner.cleanup_failure, failure);
          owner.cleanup_failure_recorded := True;
        exception when others => null; end;
      end if;
    end remember_cleanup_failure;

    function reveal_authority_is_current return Boolean is
      (not requirements.reveal.enabled or else
       (self.composition = null and then not self.published_projection_active and then
        self.caret_request_generation = requirements.reveal.request_id and then
        requirements.reveal.request_id > self.caret_retired_generation and then
        pointer_request_current_locked
          (self, requirements.reveal.request_id,
           requirements.reveal.pointer_request) and then
        capture_caret_authority_locked (self) = requirements.reveal.authority and then
        self.published_generation = requirements.published_generation and then
        (if not requirements.reveal.require_geometry then
           self.input_document_revision = requirements.document_revision
         else
         (self.caret.valid and then
          self.caret.published_generation = requirements.published_generation and then
          self.caret.document_revision = requirements.document_revision))));

    function input_requirement_is_current return Boolean is
      theme : Guiyom.Theme.Definition;
      revision : Guiyom.Theme.Revision;
      scales : Guiyom.Scale_Set;
    begin
      if not requirements.require_input_provenance then
        return True;
      elsif capture_caret_authority_locked (self) /= requirements.input_authority or else
            self.composition /= requirements.composition or else
            token.target = null or else token.target /= requirements.boundary or else
            token.generation /= requirements.input_boundary_generation or else
            self.factory_generation /= requirements.factory_generation or else
            self.theme_generation /= requirements.theme_generation
      then
        return False;
      end if;
      token.target.all.capture_theme_locked (theme, revision);
      token.target.all.capture_scales_locked (scales);
      return revision = requirements.theme_revision and then
        scales.text_scale_factor = requirements.text_scale;
    end input_requirement_is_current;

    function measurement_requirement_is_current return Boolean is
      theme : Guiyom.Theme.Definition;
      revision : Guiyom.Theme.Revision;
      scales : Guiyom.Scale_Set;
    begin
      if not requirements.require_measurement_provenance then
        return True;
      elsif token.target = null or else token.target /= requirements.boundary or else
            self.factory_generation /= requirements.factory_generation or else
            self.theme_generation /= requirements.theme_generation
      then
        return False;
      end if;
      token.target.all.capture_theme_locked (theme, revision);
      token.target.all.capture_scales_locked (scales);
      return revision = requirements.theme_revision and then
        scales.text_scale_factor = requirements.text_scale and then
        self.published_text_scale_factor = requirements.text_scale;
    end measurement_requirement_is_current;

    procedure abort_with (status : Viewport_Status) is
    begin
      result := status;
      raise Abort_Viewport;
    end abort_with;

    procedure destroy_candidate_layout is
    begin
      destroy_staging_layout (owner.all);
    end destroy_candidate_layout;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      begin
        destroy_candidate_layout;
      exception
        when failure : others =>
          remember_cleanup_failure (failure);
      end;

      begin
        Guiyom.Render_Resources.clear (candidate_resource);
      exception
        when failure : others =>
          remember_cleanup_failure (failure);
      end;

      begin
        Guiyom.Render_Resources.clear (candidate_resources);
      exception
        when failure : others =>
          remember_cleanup_failure (failure);
      end;

      if Guiyom.Text_Document.is_active (work_hold) then
        begin
          Guiyom.Text_Document.release (work_hold);
        exception
          when failure : others =>
            remember_cleanup_failure (failure);
        end;
      end if;

      begin
        release_staging_provider (owner.all);
      exception
        when failure : others => remember_cleanup_failure (failure);
      end;

      begin
        release_staging_composition (owner.all);
      exception
        when failure : others => remember_cleanup_failure (failure);
      end;

      if retained then
        retained := False;
        begin
          Guiyom.Widget.release_live (widget);
        exception
          when failure : others => remember_cleanup_failure (failure);
        end;
      end if;
      if cleanup_failed then owner.uncertain := True; end if;
    end cleanup;

    procedure raise_cleanup_failure_if_any is
    begin
      if cleanup_failed then
        Ada.Exceptions.Reraise_Occurrence (first_cleanup_failure);
      end if;
    end raise_cleanup_failure_if_any;

    procedure next_line_anchor
      (next_start : out Guiyom.Text_Document.Offset;
       available  : out Boolean;
       status     : out Viewport_Status)
    is
      next_offset : Guiyom.Text_Document.Offset;
      captured    : Guiyom.Text_Document.Revision;
      complete    : Boolean;
      read_status : Guiyom.Text_Document.Status;
      requested   : Guiyom.Text_Document.Offset;
    begin
      next_start := 0;
      available  := False;
      status     := Presented;

      loop
        if anchor_index /= 0 and then anchor_index <= anchor_count then
          next_start := anchors (anchor_index);
          anchor_index := anchor_index + 1;
          available := True;
          return;
        end if;

        anchor_count := 0;
        anchor_index := 0;

        if discovery_cursor = document_extent then
          return;
        elsif discovery_cursor > document_extent then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: line discovery passed document extent";
        elsif candidate_discovery_bytes >= MAX_VIEWPORT_DISCOVERY_BYTES then
          status := Resource_Limited;
          return;
        end if;

        requested := Guiyom.Text_Document.Offset'Min
          (LINE_DISCOVERY_READ_QUANTUM,
           document_extent - discovery_cursor);
        requested := Guiyom.Text_Document.Offset'Min
          (requested,
           MAX_VIEWPORT_DISCOVERY_BYTES - candidate_discovery_bytes);
        if requested = 0 then
          status := Resource_Limited;
          return;
        end if;

        declare
          call_start : constant Guiyom.Text_Document.Offset := discovery_cursor;
        begin
          if not charge_read (read_budget'Access, requested) then
            status := Resource_Limited; return;
          end if;
          Guiyom.Text_Document.discover_line_starts
            (work_hold,
             call_start,
             requested,
             anchors,
             anchor_count,
             next_offset,
             captured,
             complete,
             read_status);

          if read_status /= Guiyom.Text_Document.Success then
            status := map_document_failure (read_status);
            return;
          elsif captured /= expected_revision then
            status := Stale;
            return;
          elsif next_offset <= call_start or else
                next_offset > call_start + requested
          then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: line discovery made invalid progress";
          end if;

          candidate_discovery_bytes :=
            candidate_discovery_bytes + requested;
          discovery_cursor := next_offset;

          if anchor_count /= 0 then
            anchor_index := 1;
          elsif complete and then discovery_cursor /= call_start + requested then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: complete line discovery has invalid end";
          end if;
        end;
      end loop;
    end next_line_anchor;

    procedure add_merged_presentation_range
      (ranges       : in out Composition_Presentation_Range_Array;
       range_count  : in out Natural;
       start_offset : Guiyom.Text_Input.Offset;
       end_offset   : Guiyom.Text_Input.Offset)
    is
      merged_start : Guiyom.Text_Input.Offset := start_offset;
      merged_end   : Guiyom.Text_Input.Offset := end_offset;
      index        : Natural := 1;
    begin
      if start_offset >= end_offset then
        return;
      end if;

      while index <= range_count loop
        if ranges(index).end_offset < merged_start or else
           merged_end < ranges(index).start_offset
        then
          index := index + 1;
        else
          merged_start := Guiyom.Text_Input.Offset'Min
            (merged_start, ranges(index).start_offset);
          merged_end := Guiyom.Text_Input.Offset'Max
            (merged_end, ranges(index).end_offset);
          ranges(index) := ranges(range_count);
          range_count := range_count - 1;
        end if;
      end loop;

      if range_count = MAX_COMPOSITION_PRESENTATION_RANGES then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: composition presentation range budget exceeded";
      end if;

      range_count := range_count + 1;
      ranges(range_count) :=
        (start_offset => merged_start, end_offset => merged_end);
    end add_merged_presentation_range;

    function add_cell_origin (local_x : Guiyom.Coord) return Guiyom.Coord;
    procedure advance_row (line_height : Guiyom.Extent; first_row : Boolean);

    procedure prepare_composition_presentation is
      selection_start : Guiyom.Text_Input.Offset;
      selection_end   : Guiyom.Text_Input.Offset;
    begin
      highlight_range_count := 0;
      underline_range_count := 0;
      composition_caret_active := False;
      candidate_composition_caret := (others => <>);

      if captured_composition = null then
        return;
      end if;

      for attribute of captured_composition.value.attributes loop
        case attribute.kind is
          when Guiyom.Text_Input.Highlight =>
            add_merged_presentation_range
              (highlight_ranges,
               highlight_range_count,
               attribute.start_offset,
               attribute.end_offset);
          when Guiyom.Text_Input.Underline =>
            add_merged_presentation_range
              (underline_ranges,
               underline_range_count,
               attribute.start_offset,
               attribute.end_offset);
        end case;
      end loop;

      selection_start := Guiyom.Text_Input.Offset'Min
        (captured_composition.value.selection.anchor_offset,
         captured_composition.value.selection.focus_offset);
      selection_end := Guiyom.Text_Input.Offset'Max
        (captured_composition.value.selection.anchor_offset,
         captured_composition.value.selection.focus_offset);

      if selection_start = selection_end then
        composition_caret_active := True;
        composition_caret_local :=
          captured_composition.value.selection.focus_offset;
      else
        add_merged_presentation_range
          (highlight_ranges,
           highlight_range_count,
           selection_start,
           selection_end);
      end if;
    end prepare_composition_presentation;

    function composition_projected_offset
      (local_offset : Guiyom.Text_Input.Offset)
       return Guiyom.Text_Input.Offset
    is
      base : constant Guiyom.Text_Input.Offset :=
        captured_composition.value.replacement_range.start_offset;
    begin
      if local_offset > Guiyom.Text_Input.Offset'Last - base then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: composition presentation offset overflow";
      end if;
      return base + local_offset;
    end composition_projected_offset;

    procedure append_presentation_boxes
      (kind                    : Viewport_Presentation_Kind;
       presentation_range      : Guiyom.Text_Input.Text_Range;
       layout                  : not null Guiyom.Text_Layout.Layout_Access;
       data                    : UString.Unbounded_String;
       line_projected_start    : Guiyom.Text_Input.Offset;
       line_projected_end      : Guiyom.Text_Input.Offset;
       line_y                  : Guiyom.Coord;
       line_height             : Guiyom.Extent;
       status                  : in out Viewport_Status)
    is
      projected_start : constant Guiyom.Text_Input.Offset :=
        composition_projected_offset (presentation_range.start_offset);
      projected_end : constant Guiyom.Text_Input.Offset :=
        composition_projected_offset (presentation_range.end_offset);
      clipped_start : Guiyom.Text_Input.Offset;
      clipped_end   : Guiyom.Text_Input.Offset;
    begin
      if status /= Presented or else
         projected_start >= line_projected_end or else
         projected_end <= line_projected_start
      then
        return;
      end if;

      clipped_start := Guiyom.Text_Input.Offset'Max
        (projected_start, line_projected_start);
      clipped_end := Guiyom.Text_Input.Offset'Min
        (projected_end, line_projected_end);
      if clipped_start >= clipped_end then
        return;
      end if;

      declare
        local_start : constant Guiyom.Text_Input.Offset :=
          clipped_start - line_projected_start;
        local_end : constant Guiyom.Text_Input.Offset :=
          clipped_end - line_projected_start;
        text_bytes : constant Natural := UString.Length (data);
      begin
        if local_end > Guiyom.Text_Input.Offset(text_bytes) or else
           local_start > local_end
        then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: projected presentation range exceeds staged line";
        end if;

        declare
          start_utf16 : constant Natural :=
            exact_utf16_offset (data, Natural(local_start));
          end_utf16 : constant Natural :=
            exact_utf16_offset (data, Natural(local_end));
          boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
            layout.get_rects_for_range
              (start_idx   => start_utf16,
               end_idx     => end_utf16,
               height_mode => Guiyom.Text_Layout.Max,
               width_mode  => Guiyom.Text_Layout.Max);
          color : constant Guiyom.Color_RGBA :=
            (if kind = Composition_Highlight
             then captured_theme.palette.Primary_Bg (Guiyom.Theme.Hovered)
             else captured_theme.palette.Text);
        begin
          if boxes'Length >
             MAX_VIEWPORT_PRESENTATION_SPANS -
               Natural(candidate_presentation_spans.Length)
          then
            status := Resource_Limited;
            return;
          end if;

          for box of boxes loop
            declare
              ignored_end : Guiyom.Coord;
            begin
              ignored_end := checked_box_end (box);
              pragma Unreferenced (ignored_end);

              if box.bounds.width > 0 then
                candidate_presentation_spans.Append
                  (Viewport_Presentation_Span'
                     (kind        => kind,
                      x           => add_cell_origin (box.bounds.x),
                      y           => line_y,
                      width       => Guiyom.Widget.to_extent (box.bounds.width),
                      line_height => line_height,
                      color       => color));
              end if;
            end;
          end loop;
        end;
      end;
    end append_presentation_boxes;

    procedure stage_projected_presentation
      (layout               : not null Guiyom.Text_Layout.Layout_Access;
       data                 : UString.Unbounded_String;
       line_projected_start : Guiyom.Text_Input.Offset;
       line_projected_end   : Guiyom.Text_Input.Offset;
       line_y               : Guiyom.Coord;
       line_height          : Guiyom.Extent;
       status               : in out Viewport_Status)
    is
    begin
      for index in 1 .. highlight_range_count loop
        append_presentation_boxes
          (Composition_Highlight,
           highlight_ranges(index),
           layout,
           data,
           line_projected_start,
           line_projected_end,
           line_y,
           line_height,
           status);
        exit when status /= Presented;
      end loop;

      if status /= Presented then
        return;
      end if;

      for index in 1 .. underline_range_count loop
        append_presentation_boxes
          (Composition_Underline,
           underline_ranges(index),
           layout,
           data,
           line_projected_start,
           line_projected_end,
           line_y,
           line_height,
           status);
        exit when status /= Presented;
      end loop;

      if status /= Presented or else
         not composition_caret_active or else
         candidate_composition_caret.valid
      then
        return;
      end if;

      declare
        projected_caret : constant Guiyom.Text_Input.Offset :=
          composition_projected_offset (composition_caret_local);
      begin
        if projected_caret < line_projected_start or else
           projected_caret > line_projected_end or else
           (projected_caret = line_projected_end and then
            candidate_complete_rows and then not current_row_end)
        then
          return;
        end if;

        declare
          local_caret : constant Guiyom.Text_Input.Offset :=
            projected_caret - line_projected_start;
        begin
          if local_caret > Guiyom.Text_Input.Offset(UString.Length(data)) then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: composition caret exceeds staged line";
          end if;

          candidate_composition_caret :=
            (valid       => True,
             x           => add_cell_origin (caret_x_for_layout
               (layout,
                data,
                Natural(local_caret),
                Guiyom.Text_Layout.Downstream)),
             y           => line_y,
             line_height => line_height,
             color       => captured_theme.palette.Text);
        end;
      end;
    end stage_projected_presentation;

    procedure stage_projected_current_line (status : out Viewport_Status)
    is
      cursor : Guiyom.Text_Input.Offset;
      projected_segment_start : Guiyom.Text_Input.Offset := projected_current_line_start;
      grid_end : Guiyom.Text_Input.Offset := projected_current_line_start;
      row_height : Guiyom.Extent := 0;
      first_row : constant Boolean := candidate_line_count = 0;
      segment_limit : Guiyom.Text_Input.Offset;
      data : UString.Unbounded_String;
      next : Guiyom.Text_Input.Offset;
      complete : Boolean;
      line_height : Guiyom.Extent;
      text_bytes : Guiyom.Text_Document.Offset;
    begin
      status := Presented;
      current_x := 0;
      loop
      if candidate_line_count = MAX_VIEWPORT_PARAGRAPHS or else layout_budget = 0 then
        status := Resource_Limited; return;
      end if;
      cursor := projected_segment_start;
      staged_text := UString.Null_Unbounded_String;
      projected_actual_end := projected_segment_start;
      projected_line_found_lf := False;

      if grid_end > candidate_projection.projected_extent then
        status := Invalid_Range; return;
      end if;
      grid_end := grid_end + Guiyom.Text_Input.Offset'Min
        (candidate_projection.projected_extent - grid_end,
         Guiyom.Text_Input.Offset(SEGMENT_STRIDE));
      segment_limit := grid_end;

      while cursor < segment_limit loop
        declare
          requested : constant Guiyom.Text_Input.Offset :=
            Guiyom.Text_Input.Offset'Min
              (segment_limit - cursor,
               Guiyom.Text_Input.Offset(SEGMENT_READ_QUANTUM));
        begin
          if not charge_read (read_budget'Access, Guiyom.Text_Document.Offset(requested)) then
            status := Resource_Limited; return;
          end if;
          read_composition_projection
            (work_hold,
             expected_revision,
             captured_composition.value,
             candidate_projection,
             cursor,
             requested,
             data,
             next,
             complete,
             status);
        end;
        if status /= Presented then
          return;
        elsif next <= cursor or else next > segment_limit then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: projected viewport read made invalid progress";
        end if;

        declare
          chunk : constant String := UString.To_String (data);
          prefix_size : Natural := chunk'Length;
        begin
          for index in chunk'Range loop
            if chunk(index) = Character'Val (10) then
              prefix_size := index - chunk'First;
              projected_line_found_lf := True;
              exit;
            end if;
          end loop;

          if prefix_size /= 0 then
            if UString.Length (staged_text) >
                 Natural(MAX_SEGMENT_BYTES) - prefix_size
            then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: projected staged text budget exceeded";
            end if;
            UString.Append
              (staged_text, chunk(chunk'First .. chunk'First + prefix_size - 1));
          end if;

          if projected_line_found_lf then
            projected_actual_end :=
              cursor + Guiyom.Text_Input.Offset(prefix_size);
            exit;
          end if;
        end;

        cursor := next;
        projected_actual_end := cursor;
      end loop;

      if segment_limit = candidate_projection.projected_extent and then
         Clair.Unicode.UTF8.validate (UString.To_String (staged_text)) /= Clair.Status.OK
      then
        status := Invalid_UTF8; return;
      elsif not projected_line_found_lf and then
         Clair.Unicode.UTF8.validate (UString.To_String (staged_text)) /=
           Clair.Status.OK
      then
        declare
          original : constant String := UString.To_String (staged_text);
          repaired : Boolean := False;
        begin
          for correction in 1 .. 3 loop
            exit when correction > original'Length;
            declare
              keep : constant Natural := original'Length - correction;
              prefix : constant String :=
                (if keep = 0 then ""
                 else original(original'First .. original'First + keep - 1));
            begin
              if Clair.Unicode.UTF8.validate (prefix) = Clair.Status.OK then
                staged_text := UString.To_Unbounded_String (prefix);
                projected_actual_end :=
                  projected_segment_start +
                  Guiyom.Text_Input.Offset(keep);
                repaired := True;
                exit;
              end if;
            end;
          end loop;
          if not repaired then
            status := Invalid_UTF8;
            return;
          end if;
        end;
      elsif projected_line_found_lf and then
            Clair.Unicode.UTF8.validate (UString.To_String (staged_text)) /=
              Clair.Status.OK
      then
        status := Invalid_UTF8;
        return;
      end if;

      text_bytes :=
        Guiyom.Text_Document.Offset(UString.Length (staged_text));
      if text_bytes > MAX_VIEWPORT_STAGED_BYTES - candidate_staged_bytes then
        status := Resource_Limited;
        return;
      end if;

      layout_budget := layout_budget - 1;
      factory_status := factory.create_layout (candidate_layout);
      if factory_status = Clair.Status.OUT_OF_MEMORY then
        status := Resource_Limited;
        return;
      elsif factory_status /= Clair.Status.OK or else candidate_layout = null then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: projected text layout creation failed";
      end if;

      candidate_layout.set_text (UString.To_String (staged_text));
      candidate_layout.set_font_description (captured_font);
      candidate_layout.set_text_color (captured_theme.palette.Text);
      candidate_layout.set_wrap_mode (Guiyom.Text_Layout.None);
      candidate_layout.set_max_width (-1);
      candidate_extents := candidate_layout.get_extents;
      if candidate_extents.width < 0 or else candidate_extents.height <= 0 then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: projected typography returned invalid line extents";
      end if;
      line_height := Guiyom.Widget.to_extent (candidate_extents.height);

      if row_height = 0 then
        row_height := line_height;
        if first_row and then vertical_residual >= row_height then
          status := Invalid_Range; return;
        end if;
      elsif line_height > row_height then
        status := Unsupported; return;
      end if;
      current_row_end := projected_line_found_lf or else
        projected_actual_end = candidate_projection.projected_extent;
      if not current_row_end then
        if not charge_read (read_budget'Access, 1) then
          status := Resource_Limited; return;
        end if;
        read_composition_projection
          (work_hold, expected_revision, captured_composition.value, candidate_projection,
           projected_actual_end, 1, data, next, complete, status);
        if status /= Presented then return; end if;
        if not complete or else next /= projected_actual_end + 1 then
          status := Resource_Limited; return;
        end if;
        projected_line_found_lf := UString.To_String (data) = [1 => Character'Val (10)];
        current_row_end := projected_line_found_lf;
      end if;

      stage_projected_presentation
        (candidate_layout,
         staged_text,
         projected_segment_start,
         projected_actual_end,
         current_y,
         row_height,
         status);
      if status /= Presented then
        return;
      end if;

      candidate_layout.retain_paragraph_resource (candidate_resource);
      destroy_candidate_layout;

      candidate_line_count := candidate_line_count + 1;
      candidate_staged_bytes := candidate_staged_bytes + text_bytes;
      candidate_lines (candidate_line_count) :=
        (line_start              => 0,
         segment_start           => 0,
         segment_end             => 0,
         projected_line_start    => projected_current_line_start,
         projected_segment_start => projected_segment_start,
         projected_segment_end   => projected_actual_end,
         document_mapping_valid  => False,
         y                       => current_y,
         x                       => current_x,
         width                   => Guiyom.Widget.to_extent (candidate_extents.width),
         row_end                 => current_row_end,
         height                  => row_height, others => <>);
      Guiyom.Render_Resources.append_move
        (candidate_resources, candidate_resource);

      if candidate_complete_rows then
        current_x := add_cell_origin (candidate_extents.width);
      end if;
      exit when not candidate_complete_rows or else current_row_end;
      if projected_actual_end <= projected_segment_start then
        raise Program_Error with "Text Editor: projected row made no source progress";
      end if;
      projected_segment_start := projected_actual_end;
      end loop;
      advance_row (row_height, first_row);
    end stage_projected_current_line;

    procedure next_projected_line_anchor
      (next_start : out Guiyom.Text_Input.Offset;
       available  : out Boolean;
       status     : out Viewport_Status)
    is
      data : UString.Unbounded_String;
      next : Guiyom.Text_Input.Offset;
      complete : Boolean;
      requested : Guiyom.Text_Input.Offset;
    begin
      next_start := 0;
      available := False;
      status := Presented;

      while projected_discovery_cursor < candidate_projection.projected_extent loop
        if candidate_discovery_bytes >= MAX_VIEWPORT_DISCOVERY_BYTES then
          status := Resource_Limited;
          return;
        end if;

        requested := Guiyom.Text_Input.Offset'Min
          (Guiyom.Text_Input.Offset(LINE_DISCOVERY_READ_QUANTUM),
           candidate_projection.projected_extent -
             projected_discovery_cursor);
        requested := Guiyom.Text_Input.Offset'Min
          (requested,
           Guiyom.Text_Input.Offset
             (MAX_VIEWPORT_DISCOVERY_BYTES - candidate_discovery_bytes));
        if requested = 0 then
          status := Resource_Limited;
          return;
        end if;

        declare
          call_start : constant Guiyom.Text_Input.Offset :=
            projected_discovery_cursor;
        begin
          if not charge_read (read_budget'Access, Guiyom.Text_Document.Offset(requested)) then
            status := Resource_Limited; return;
          end if;
          read_composition_projection
            (work_hold,
             expected_revision,
             captured_composition.value,
             candidate_projection,
             call_start,
             requested,
             data,
             next,
             complete,
             status);
          if status /= Presented then
            return;
          elsif next <= call_start or else
                next > call_start + requested
          then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: projected line discovery made invalid progress";
          end if;

          candidate_discovery_bytes :=
            candidate_discovery_bytes +
            Guiyom.Text_Document.Offset(next - call_start);
          projected_discovery_cursor := next;

          declare
            chunk : constant String := UString.To_String (data);
          begin
            for index in chunk'Range loop
              if chunk(index) = Character'Val (10) then
                next_start :=
                  call_start +
                  Guiyom.Text_Input.Offset(index - chunk'First + 1);
                projected_discovery_cursor := next_start;
                available := True;
                return;
              end if;
            end loop;
          end;
        end;
      end loop;
    end next_projected_line_anchor;

    procedure prepare_selection_presentation
      (selection : Guiyom.Text_Input.Selection) is
    begin
      candidate_selection :=
        (valid => selection.anchor_offset /= selection.focus_offset,
         input_revision => captured_input_revision,
         document_revision => expected_revision, source_selection => selection,
         background => captured_theme.palette.selection_bg,
         foreground => captured_theme.palette.selection_fg);
    end prepare_selection_presentation;

    procedure stage_committed_selection
      (line_height : Guiyom.Extent; status : out Viewport_Status)
    is
      selection_start : constant Guiyom.Text_Input.Offset := Guiyom.Text_Input.Offset'Min
        (candidate_selection.source_selection.anchor_offset, candidate_selection.source_selection.focus_offset);
      selection_end : constant Guiyom.Text_Input.Offset := Guiyom.Text_Input.Offset'Max
        (candidate_selection.source_selection.anchor_offset, candidate_selection.source_selection.focus_offset);
      clipped_start : constant Guiyom.Text_Input.Offset := Guiyom.Text_Input.Offset'Max
        (selection_start, Guiyom.Text_Input.Offset(stable_start));
      clipped_end : constant Guiyom.Text_Input.Offset := Guiyom.Text_Input.Offset'Min
        (selection_end, Guiyom.Text_Input.Offset(actual_end));
      may_select_lf : constant Boolean :=
        selection_start <= Guiyom.Text_Input.Offset(actual_end) and then
        selection_end > Guiyom.Text_Input.Offset(actual_end) and then actual_end < document_extent;
      data : UString.Unbounded_String;
    begin
      status := Presented;
      if not candidate_selection.valid or else
         (clipped_start >= clipped_end and then not may_select_lf)
      then
        return;
      end if;
      declare
        capabilities : constant Guiyom.Text_Layout_Provider.Capabilities := provider.get_capabilities;
      begin
        if not capabilities.supports_range_geometry then status := Unsupported; return; end if;
      end;
      data := UString.To_Unbounded_String (candidate_layout.get_text);
      if clipped_start < clipped_end then
        declare
          boxes : constant Guiyom.Text_Layout.Text_Box_Array :=
            candidate_layout.get_rects_for_range
              (exact_utf16_offset (data, Natural(clipped_start - Guiyom.Text_Input.Offset(stable_start))),
               exact_utf16_offset (data, Natural(clipped_end - Guiyom.Text_Input.Offset(stable_start))),
               Guiyom.Text_Layout.Max, Guiyom.Text_Layout.Max);
        begin
          if boxes'Length > MAX_VIEWPORT_PRESENTATION_SPANS - Natural(candidate_presentation_spans.Length) then
            status := Resource_Limited; return;
          end if;
          for box of boxes loop
            declare
              ignored_end : constant Guiyom.Coord := checked_box_end (box);
              pragma Unreferenced (ignored_end);
            begin
              if box.bounds.width > 0 then
                candidate_presentation_spans.Append
                  (Viewport_Presentation_Span'
                     (kind => Committed_Selection, x => box.bounds.x, y => current_y,
                      width => Guiyom.Widget.to_extent (box.bounds.width), line_height => line_height,
                      color => candidate_selection.background));
              end if;
            end;
          end loop;
        end;
      end if;
      if may_select_lf then
        declare
          probe : UString.Unbounded_String;
          probe_next : Guiyom.Text_Document.Offset;
          probe_revision : Guiyom.Text_Document.Revision;
          probe_complete : Boolean;
          marker_x : Guiyom.Coord;
        begin
          -- A bounded segment ending is not necessarily a line ending.
          if not charge_read (read_budget'Access, 1) then
            status := Resource_Limited; return;
          end if;
          Guiyom.Text_Document.read
            (work_hold, actual_end, 1, probe, probe_next, probe_revision,
             probe_complete, document_status);
          if document_status /= Guiyom.Text_Document.Success then
            status := map_document_failure (document_status); return;
          elsif probe_revision /= expected_revision then
            status := Stale; return;
          elsif not probe_complete or else probe_next /= actual_end + 1 then
            raise Program_Error with "Text Editor: selected LF probe made invalid progress";
          elsif UString.To_String (probe) /= [1 => Character'Val (10)] then
            return;
          end if;
          if Natural(candidate_presentation_spans.Length) = MAX_VIEWPORT_PRESENTATION_SPANS then
            status := Resource_Limited; return;
          end if;
          marker_x := caret_x_for_layout
            (candidate_layout, data, UString.Length(data), Guiyom.Text_Layout.Upstream);
          if marker_x = Guiyom.Coord'Last then status := Limit_Exceeded; return; end if;
          candidate_presentation_spans.Append
            (Viewport_Presentation_Span'
               (kind => Selected_Line_Break, x => marker_x, y => current_y,
                width => 1, line_height => line_height, color => candidate_selection.background));
        end;
      end if;
    end stage_committed_selection;

    function add_cell_origin (local_x : Guiyom.Coord) return Guiyom.Coord is
    begin
      if local_x > Guiyom.Coord'Last - current_x then
        abort_with (Limit_Exceeded);
      end if;
      return current_x + local_x;
    end add_cell_origin;

    procedure advance_row (line_height : Guiyom.Extent; first_row : Boolean) is
      visible : constant Guiyom.Extent :=
        (if first_row then line_height - vertical_residual else line_height);
    begin
      if visible >= captured_viewport_height - covered_height then
        covered_height := captured_viewport_height;
        viewport_complete := True;
      else
        covered_height := covered_height + visible;
        current_y := Guiyom.Coord(covered_height);
      end if;
    end advance_row;

    procedure prepare_reveal_caret
      (line_height : Guiyom.Extent; status : in out Viewport_Status)
    is
      data : UString.Unbounded_String;
      hit : Guiyom.Text_Layout.Text_Hit;
      local_offset : Natural;
      boundary_valid : Boolean;
      procedure request_complete_rows is
      begin
        -- This fallback is keyboard-only. Pointer panning selects its
        -- representation before staging and cannot widen it on a failed hit.
        if requirements.reveal.horizontal_reveal then
          raise Require_Complete_Rows;
        end if;
        status := Resource_Limited;
      end request_complete_rows;
    begin
      if measuring_point or else not requirements.reveal.enabled or else
         candidate_reveal_caret.valid
      then
        return;
      elsif requirements.reveal.mode = Reveal_Viewport_Bottom then
        -- Earlier no-wrap logical rows have the same intersection for the
        -- provisional anchor-to-EOF selection as for this final bottom focus.
        -- Resolve before staging this row's selection and LF marker.
        if line_height < captured_viewport_height - covered_height and then
           actual_end /= document_extent
        then
          return;
        end if;
      elsif requirements.reveal.mode = Reveal_Viewport_Point then
        -- Compare within the visible row, avoiding point_y - negative_y
        -- overflow. EOF owns points below the final visible text row.
        if actual_end /= document_extent then
          if current_y < 0 then
            if Guiyom.Extent(requirements.reveal.point_y) >=
               line_height - vertical_residual
            then
              return;
            end if;
          elsif requirements.reveal.point_y >= current_y and then
                Guiyom.Extent(requirements.reveal.point_y - current_y) >=
                  line_height
          then
            return;
          end if;
        end if;
      elsif requirements.reveal.target_line_known then
        if current_line_start /= requirements.reveal.target_line_start then return; end if;
      elsif current_line_start /= first_line_start then
        return;
      end if;
      if requirements.reveal.mode /= Reveal_Exact_Offset and then
         not current_row_end and then
         (candidate_extents.width = 0 or else
          reveal_goal_x >= add_cell_origin (candidate_extents.width))
      then
        if not candidate_complete_rows then request_complete_rows; end if;
        return;
      end if;
      declare
        capabilities : constant Guiyom.Text_Layout_Provider.Capabilities := provider.get_capabilities;
      begin
        if not capabilities.supports_range_geometry or else
           (requirements.reveal.mode /= Reveal_Exact_Offset and then not capabilities.supports_hit_testing)
        then
          status := Unsupported;
          return;
        end if;
      end;
      data := UString.To_Unbounded_String (candidate_layout.get_text);
      if requirements.reveal.mode = Reveal_Exact_Offset then
        if requirements.reveal.target_offset < stable_start or else
           requirements.reveal.target_offset > actual_end
        then
          if not candidate_complete_rows and then
             requirements.reveal.target_offset > actual_end and then not current_row_end
          then
            request_complete_rows;
          end if;
          return;
        elsif requirements.reveal.target_offset = actual_end and then
              not current_row_end and then requirements.reveal.affinity_known and then
              requirements.reveal.target_affinity = Guiyom.Text_Layout.Downstream
        then
          if not candidate_complete_rows then request_complete_rows; end if;
          return;
        end if;
        if not charge_read (read_budget'Access, 8) then
          status := Resource_Limited; return;
        end if;
        validate_boundary
          (work_hold, expected_revision, requirements.reveal.target_offset, boundary_valid, status);
        if status /= Presented then return; end if;
        if not boundary_valid then status := Invalid_Range; return; end if;
        local_offset := Natural(requirements.reveal.target_offset - stable_start);
        hit :=
          (position => exact_utf16_offset (data, local_offset),
           affinity => (if requirements.reveal.affinity_known then requirements.reveal.target_affinity
                        elsif local_offset /= 0 and then local_offset = UString.Length(data)
                        then Guiyom.Text_Layout.Upstream else Guiyom.Text_Layout.Downstream));
      else
        hit := candidate_layout.get_text_position_at_coordinate
          (reveal_goal_x - current_x, 0);
        local_offset := byte_offset_from_hit (data, hit);
        if candidate_complete_rows then
          if local_offset = 0 and then stable_start /= current_line_start then
            hit.affinity := Guiyom.Text_Layout.Downstream;
          elsif local_offset = UString.Length(data) and then not current_row_end then
            hit.affinity := Guiyom.Text_Layout.Upstream;
          end if;
        end if;
      end if;
      if Guiyom.Text_Document.Offset(local_offset) > actual_end - stable_start then
        raise Program_Error with "Text Editor: reveal hit exceeds staged segment";
      end if;
      candidate_reveal_caret :=
        (valid => True,
         position => stable_start + Guiyom.Text_Document.Offset(local_offset),
         affinity => hit.affinity,
         x => add_cell_origin (caret_x_for_layout (candidate_layout, data, local_offset, hit.affinity)),
         y => current_y, height => line_height, color => captured_theme.palette.Text,
         request_generation => requirements.reveal.request_id,
         published_generation => captured_request_generation,
         document_revision => expected_revision);
      candidate_reveal_selection :=
        (anchor_offset =>
           (if requirements.reveal.extend_selection then requirements.reveal.authority.selection.anchor_offset
            else Guiyom.Text_Input.Offset(candidate_reveal_caret.position)),
         focus_offset => Guiyom.Text_Input.Offset(candidate_reveal_caret.position));
      if requirements.reveal.extend_selection then
        prepare_selection_presentation (candidate_reveal_selection);
      end if;
    end prepare_reveal_caret;

    procedure stage_current_line (status : out Viewport_Status)
    is
      text_bytes : Guiyom.Text_Document.Offset;
      row_height : Guiyom.Extent := 0;
      segment_anchor : Guiyom.Text_Document.Offset := current_line_start;
      first_span, span_count : Natural;
      first_row : constant Boolean := candidate_line_count = 0;
      probe : UString.Unbounded_String;
      probe_next : Guiyom.Text_Document.Offset;
      probe_revision : Guiyom.Text_Document.Revision;
      probe_complete : Boolean;
      probe_status : Guiyom.Text_Document.Status;
    begin
      status := Presented;
      current_x := 0;
      loop
        if candidate_line_count = MAX_VIEWPORT_PARAGRAPHS then
          status := Resource_Limited; return;
        end if;
        build_document_line_layout
          (work_hold, expected_revision, document_extent, current_line_start,
           factory, captured_font, captured_theme.palette.Text,
           MAX_VIEWPORT_STAGED_BYTES - candidate_staged_bytes,
           candidate_layout'Access, stable_start, stable_limit, actual_end, text_bytes,
           candidate_extents, status, segment_anchor, read_budget'Access, layout_budget'Access);
        if status /= Presented then return; end if;
        if row_height = 0 then
          row_height := Guiyom.Widget.to_extent (candidate_extents.height);
          if first_row and then vertical_residual >= row_height then
            status := Invalid_Range; return;
          end if;
        elsif Guiyom.Widget.to_extent (candidate_extents.height) > row_height then
          -- No global font-height assumption: changing an admitted row's
          -- height would invalidate vertical placement and reveal geometry.
          status := Unsupported; return;
        end if;
        current_row_end := actual_end < stable_limit or else actual_end = document_extent;
        if not current_row_end then
          if not charge_read (read_budget'Access, 1) then
            status := Resource_Limited; return;
          end if;
          Guiyom.Text_Document.read
            (work_hold, actual_end, 1, probe, probe_next, probe_revision,
             probe_complete, probe_status);
          if probe_status /= Guiyom.Text_Document.Success then
            status := map_document_failure (probe_status); return;
          elsif probe_revision /= expected_revision then
            status := Stale; return;
          elsif not probe_complete or else probe_next /= actual_end + 1 then
            status := Resource_Limited; return;
          end if;
          current_row_end := UString.To_String (probe) = [1 => Character'Val (10)];
        end if;

        prepare_reveal_caret (row_height, status);
        if status /= Presented then return; end if;
        first_span := Natural(candidate_presentation_spans.Length) + 1;
        if not measuring_point then
          stage_committed_selection (row_height, status);
        end if;
        if status /= Presented then return; end if;
        span_count := Natural(candidate_presentation_spans.Length) + 1 - first_span;
        if span_count = 0 then first_span := 0; end if;
        candidate_layout.retain_paragraph_resource (candidate_resource);
        destroy_candidate_layout;

        candidate_line_count := candidate_line_count + 1;
        candidate_staged_bytes := candidate_staged_bytes + text_bytes;
        candidate_lines (candidate_line_count) :=
          (line_start              => current_line_start,
           segment_start           => stable_start,
           segment_end             => actual_end,
           projected_line_start    => Guiyom.Text_Input.Offset(current_line_start),
           projected_segment_start => Guiyom.Text_Input.Offset(stable_start),
           projected_segment_end   => Guiyom.Text_Input.Offset(actual_end),
           document_mapping_valid  => True,
           x                       => current_x,
           width                   => Guiyom.Widget.to_extent (candidate_extents.width),
           row_end                 => current_row_end,
           y                       => current_y,
           height                  => row_height,
           selection_first_span    => first_span,
           selection_span_count    => span_count);
        Guiyom.Render_Resources.append_move (candidate_resources, candidate_resource);
        if candidate_complete_rows then
          current_x := add_cell_origin (candidate_extents.width);
        end if;
        exit when not candidate_complete_rows or else current_row_end;
        if actual_end <= segment_anchor then
          raise Program_Error with "Text Editor: complete row made no source progress";
        end if;
        segment_anchor := actual_end;
      end loop;
      advance_row (row_height, first_row);
    end stage_current_line;

    procedure resolve_horizontal_placement is
    begin
      candidate_horizontal_residual := captured_horizontal_residual;
      if requirements.horizontal_distance = 0 then return; end if;
      if captured_viewport_width = 0 then abort_with (Unsupported); end if;
      if requirements.horizontal_distance < 0 then
        candidate_horizontal_residual := captured_horizontal_residual -
          Guiyom.Extent'Min
            (captured_horizontal_residual,
             Guiyom.Extent(-requirements.horizontal_distance));
      else
        if not candidate_complete_rows then
          raise Program_Error with "Text Editor: pan lacks complete rows";
        end if;
        declare
          stop : constant Guiyom.Extent := horizontal_allocation_stop
            (candidate_lines, candidate_line_count, captured_viewport_width);
        begin
          -- This local allocation stop is not a document or ink extent.
          -- Never move an already over-stop displacement backwards.
          if captured_horizontal_residual < stop then
            candidate_horizontal_residual := captured_horizontal_residual +
              Guiyom.Extent'Min
                (stop - captured_horizontal_residual,
                 Guiyom.Extent(requirements.horizontal_distance));
          end if;
        end;
      end if;
    end resolve_horizontal_placement;

    procedure reset_private_candidate is
    begin
      -- Both promotion and point placement discard private resources only.
      -- Every abandoned read/Layout remains charged to the shared budget.
      destroy_candidate_layout;
      Guiyom.Render_Resources.clear (candidate_resource);
      Guiyom.Render_Resources.clear (candidate_resources);
      candidate_presentation_spans.Clear;
      candidate_line_count := 0;
      candidate_staged_bytes := 0;
      candidate_reveal_caret := (others => <>);
      current_line_start := first_line_start;
      current_x := 0;
      current_y := -Guiyom.Coord(vertical_residual);
      covered_height := 0;
      viewport_complete := False;
      discovery_cursor := first_line_start;
      anchor_count := 0;
      anchor_index := 0;
      if requirements.reveal.enabled and then
         requirements.reveal.extend_selection
      then
        candidate_reveal_selection :=
          (anchor_offset =>
             requirements.reveal.authority.selection.anchor_offset,
           focus_offset => Guiyom.Text_Input.Offset
             (if requirements.reveal.mode = Reveal_Exact_Offset
              then requirements.reveal.target_offset else document_extent));
        prepare_selection_presentation (candidate_reveal_selection);
      end if;
    end reset_private_candidate;

  begin
    produced_generation := NO_GENERATION;
    if requirements.reveal.enabled and then
       (not requirements.require_measurement_provenance or else
        requirements.reveal.request_id = NO_GENERATION or else
        not requirements.reveal.authority.captured or else
        (vertical_residual /= 0 and then
         not requirements.reveal.target_line_known and then
         requirements.reveal.mode /= Reveal_Viewport_Point))
    then
      raise Program_Error with "Text Editor: incomplete caret reveal authority";
    end if;
    if requirements.require_measurement_provenance and then
       (not requirements.require_published_provenance or else
        requirements.boundary = null or else
        requirements.factory_generation = NO_GENERATION or else
        requirements.theme_generation = NO_GENERATION or else
        requirements.published_generation = NO_GENERATION or else
        requirements.request_generation = NO_GENERATION)
    then
      raise Program_Error with "Text Editor: incomplete distance measurement authority";
    end if;
    if requirements.require_published_provenance and then
       requirements.require_input_provenance
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: viewport stage has conflicting provenance";
    elsif requirements.require_published_provenance then
      if requirements.published_generation = NO_GENERATION or else
         requirements.request_generation = NO_GENERATION or else
         requirements.document_revision = Guiyom.Text_Document.NO_REVISION or else
         requirements.viewport_height = 0 or else
         requirements.input_revision /= Guiyom.Text_Input.NO_REVISION or else
         requirements.composition /= null
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: invalid published viewport provenance";
      end if;
    elsif requirements.require_input_provenance then
      if requirements.published_generation /= NO_GENERATION or else
         requirements.request_generation = NO_GENERATION or else
         requirements.document_revision = Guiyom.Text_Document.NO_REVISION or else
         requirements.viewport_height = 0 or else
         requirements.input_revision = Guiyom.Text_Input.NO_REVISION
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: invalid input viewport provenance";
      end if;
    elsif requirements /= NO_VIEWPORT_STAGE_REQUIREMENTS then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: unowned viewport provenance";
    end if;

    result := Not_Ready;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      result := Closed;
      return;
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup;
      raise_cleanup_failure_if_any;
      result := Closed;
      return;
    end if;

    begin
      if self.staging_faulted then
        raise Program_Error with "Text Editor: staging ownership is quarantined";
      elsif not input_requirement_is_current or else
            not measurement_requirement_is_current or else
            not reveal_authority_is_current
      then
        result := Stale;
      elsif requirements.require_published_provenance and then
         (self.published_generation /= requirements.published_generation or else
          self.request_generation /= requirements.request_generation or else
          self.published_document_revision /= requirements.document_revision or else
          self.published_viewport_width /= requirements.viewport_width or else
          self.published_viewport_height /= requirements.viewport_height or else
          self.viewport_width /= requirements.viewport_width or else
          self.horizontal_residual /= requirements.horizontal_residual or else
       self.complete_rows /= requirements.complete_rows or else
          self.viewport_height /= requirements.viewport_height or else
          self.published_line_count = 0 or else
          self.published_factory_generation /= self.factory_generation or else
          self.published_theme_generation /= self.theme_generation)
      then
        result := Stale;
      elsif requirements.require_input_provenance and then
            (self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
             self.request_generation /= requirements.request_generation or else
             self.viewport_width /= requirements.viewport_width or else
             self.horizontal_residual /= requirements.horizontal_residual or else
       self.complete_rows /= requirements.complete_rows or else
             self.viewport_height /= requirements.viewport_height or else
             self.input_revision /= requirements.input_revision or else
             self.composition /= requirements.composition)
      then
        result := Stale;
      elsif self.request_generation = Generation'Last then
        result := Limit_Exceeded;
      elsif self.layout_factory = null or else self.viewport_height = 0 then
        result := Not_Ready;
      else
        self.request_generation := self.request_generation + 1;
        self.requested_first_line_start  := first_line_start;
        self.requested_vertical_residual := vertical_residual;

        captured_request_generation := self.request_generation;
        captured_factory_generation := self.factory_generation;
        captured_theme_generation   := self.theme_generation;
        captured_viewport_width := self.viewport_width;
        captured_horizontal_residual := self.horizontal_residual;
        captured_complete_rows := self.complete_rows;
        candidate_complete_rows :=
          requirements.horizontal_distance > 0 or else
          (self.complete_rows and then
            not (requirements.reveal.enabled and then
                 requirements.reveal.horizontal_reveal and then
                 self.horizontal_residual = 0));
        candidate_horizontal_residual := self.horizontal_residual;
        captured_viewport_height    := self.viewport_height;
        factory                      := self.layout_factory;
        pause_staging                := self.pause_viewport_staging_for_test;
        captured_input_revision        := self.input_revision;
        captured_selection             := self.input_selection;
        captured_selection_document_revision := self.input_document_revision;
        if captured_composition = null then
          if retain_composition (self.composition) then
            captured_composition := self.composition;
          else
            result := Limit_Exceeded;
          end if;
        elsif not requirements.require_input_provenance or else
              captured_composition /= requirements.composition or else
              captured_composition /= self.composition or else
              owner.composition_uncertain
        then
          raise Program_Error with "Text Editor: staging cannot replace captured composition ownership";
        end if;

        captured_theme_boundary := token.target;
        if captured_theme_boundary = null then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: viewport staging has no LCBS boundary";
        end if;
        captured_theme_boundary.all.capture_theme_locked
          (captured_theme, captured_theme_revision);
        captured_theme_boundary.all.capture_scales_locked (captured_scales);
        captured_font := Guiyom.Fonts.scale_description
          (captured_theme.typography.default_font,
           captured_scales.text_scale_factor);

        provider := Guiyom.Text_Layout_Provider.Provider_Access(factory);
        if result /= Limit_Exceeded then
          factory_status := provider.acquire;
        else
          factory_status := Clair.Status.INVALID_STATE;
        end if;
        if factory_status = Clair.Status.OK then
          provider_acquired := True;
          Guiyom.Text_Document.acquire_hold
            (self.document_hold, work_hold, document_status);
          if document_status = Guiyom.Text_Document.Success then
            result := Presented;
          else
            result := map_document_failure (document_status);
          end if;
        elsif factory_status = Clair.Status.OUT_OF_MEMORY then
          result := Resource_Limited;
        elsif result = Limit_Exceeded then
          null;
        elsif factory_status = Clair.Status.INVALID_STATE then
          result := Not_Ready;
        else
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: text layout provider acquire failed";
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if result /= Presented then
      abort_with (result);
    end if;

    expected_revision := Guiyom.Text_Document.current_revision (work_hold);
    if requirements.document_revision /= Guiyom.Text_Document.NO_REVISION and then
       expected_revision /= requirements.document_revision
    then
      abort_with (Stale);
    elsif captured_composition /= null and then
          captured_composition.document_revision /= expected_revision
    then
      abort_with (Stale);
    end if;
    document_extent := Guiyom.Text_Document.extent (work_hold);
    if Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      abort_with (Stale);
    elsif first_line_start > document_extent then
      abort_with (Invalid_Range);
    end if;

    if captured_composition = null and then not requirements.reveal.enabled and then
       captured_selection_document_revision = expected_revision and then
       captured_selection.anchor_offset /= captured_selection.focus_offset
    then
      prepare_selection_presentation (captured_selection);
    elsif requirements.reveal.enabled and then requirements.reveal.extend_selection and then
          requirements.reveal.mode in Reveal_Exact_Offset |
            Reveal_Viewport_Bottom | Reveal_Visual_Goal | Reveal_Viewport_Point
    then
      -- Exact endpoints are known; visual/bottom reveal uses a provisional EOF
      -- endpoint only for earlier rows. Its final row replaces this scalar
      -- before producing any selection-dependent geometry.
      candidate_reveal_selection :=
        (anchor_offset => requirements.reveal.authority.selection.anchor_offset,
         focus_offset => Guiyom.Text_Input.Offset
           (if requirements.reveal.mode /= Reveal_Exact_Offset then document_extent
            else requirements.reveal.target_offset));
      prepare_selection_presentation (candidate_reveal_selection);
    end if;

    if captured_composition /= null then
      build_composition_projection
        (Guiyom.Text_Input.Offset(document_extent),
         captured_composition.value,
         candidate_projection,
         projection_status);
      if projection_status = Guiyom.Text_Input.Invalid_Range then
        abort_with (Invalid_Range);
      elsif projection_status = Guiyom.Text_Input.Limit_Exceeded then
        abort_with (Limit_Exceeded);
      elsif projection_status /= Guiyom.Text_Input.Applied then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: unexpected composition projection status";
      end if;

      declare
        exact : Boolean;
        valid_line_start : Boolean;
      begin
        map_document_to_composition_projection
          (captured_composition.value,
           first_line_start,
           projected_first_line_start,
           exact);
        if not exact then
          abort_with (Stale);
        end if;
        if not charge_read (read_budget'Access, 8) then abort_with (Resource_Limited); end if;
        projected_line_start_valid
          (work_hold,
           expected_revision,
           captured_composition.value,
           candidate_projection,
           projected_first_line_start,
           valid_line_start,
           result);
        if result /= Presented then
          abort_with (result);
        elsif not valid_line_start then
          abort_with (Stale);
        end if;
      end;

      prepare_composition_presentation;
      candidate_projection_active := True;
      projected_current_line_start := projected_first_line_start;
      projected_discovery_cursor := projected_first_line_start;
    end if;

    if pause_staging then
      self.viewport_staging_paused_for_test := True;
      while self.pause_viewport_staging_for_test loop
        delay 0.001;
      end loop;
      -- The test observation is a latch; only the next explicit arm resets it.
    end if;

    if candidate_projection_active then
      loop
        stage_projected_current_line (result);
        if result /= Presented then
          abort_with (result);
        elsif viewport_complete then
          exit;
        elsif projected_actual_end = candidate_projection.projected_extent then
          viewport_complete := True;
          exit;
        elsif candidate_line_count = MAX_VIEWPORT_PARAGRAPHS then
          abort_with (Resource_Limited);
        elsif projected_line_found_lf then
          projected_current_line_start := projected_actual_end + 1;
          projected_discovery_cursor := projected_current_line_start;
        else
          if projected_discovery_cursor < projected_actual_end then
            projected_discovery_cursor := projected_actual_end;
          end if;
          declare
            next_start : Guiyom.Text_Input.Offset;
            available : Boolean;
          begin
            next_projected_line_anchor (next_start, available, result);
            if result /= Presented then
              abort_with (result);
            elsif not available then
              viewport_complete := True;
              exit;
            elsif next_start <= projected_current_line_start or else
                  next_start > candidate_projection.projected_extent
            then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: projected line anchor is not monotonic";
            end if;
            projected_current_line_start := next_start;
          end;
        end if;
      end loop;
    else
      loop
        begin
      loop
        stage_current_line (result);
        if result /= Presented then
          abort_with (result);
        elsif viewport_complete then
          exit;
        elsif actual_end = document_extent then
          viewport_complete := True;
          exit;
        elsif candidate_line_count = MAX_VIEWPORT_PARAGRAPHS then
          abort_with (Resource_Limited);
        elsif current_row_end and then actual_end < document_extent then
          current_line_start := actual_end + 1;
          discovery_cursor   := current_line_start;
          anchor_count       := 0;
          anchor_index       := 0;
        else
          if discovery_cursor < actual_end then
            discovery_cursor := actual_end;
            anchor_count := 0;
            anchor_index := 0;
          end if;

          declare
            next_start : Guiyom.Text_Document.Offset;
            available  : Boolean;
          begin
            next_line_anchor (next_start, available, result);
            if result /= Presented then
              abort_with (result);
            elsif not available then
              viewport_complete := True;
              exit;
            elsif next_start <= current_line_start or else
                  next_start > document_extent
            then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: discovered line anchor is not monotonic";
            end if;
            current_line_start := next_start;
          end;
        end if;
      end loop;
          if measuring_point then
            resolve_horizontal_placement;
            if not segment_x_is_representable
              (requirements.reveal.point_x, candidate_horizontal_residual)
            then
              abort_with (Invalid_Range);
            end if;
            reveal_goal_x := segment_x
              (requirements.reveal.point_x, candidate_horizontal_residual);
            measuring_point := False;
            raise Resolve_Viewport_Point;
          end if;
          exit;
        exception
          when Resolve_Viewport_Point =>
            reset_private_candidate;
            if self.pause_drag_placement_for_test then
              self.drag_placement_paused_for_test := True;
              while self.pause_drag_placement_for_test loop
                delay 0.001;
              end loop;
              self.drag_placement_paused_for_test := False;
            end if;
          when Require_Complete_Rows =>
            if candidate_complete_rows then
              raise Program_Error with "Text Editor: repeated complete-row promotion";
            end if;
            candidate_complete_rows := True;
            reset_private_candidate;
        end;
      end loop;
    end if;

    declare
      measured_horizontal : constant Guiyom.Extent :=
        candidate_horizontal_residual;
    begin
      resolve_horizontal_placement;
      if requirements.reveal.mode = Reveal_Viewport_Point and then
         candidate_horizontal_residual /= measured_horizontal
      then
        -- Repeated provider measurements need not promise identical cells.
        -- A changed stop cannot retarget an already resolved selection.
        abort_with (Unsupported);
      end if;
    end;

    if candidate_reveal_caret.valid then
      if requirements.reveal.horizontal_reveal then
        reveal_horizontal_residual
          (candidate_reveal_caret.x, captured_viewport_width,
           captured_horizontal_residual, candidate_horizontal_residual, result);
        if result /= Presented then abort_with (result); end if;
      end if;
      if not viewport_x_is_representable (candidate_reveal_caret.x, candidate_horizontal_residual) then
        abort_with (Invalid_Range);
      end if;
      candidate_reveal_caret.x := viewport_x
        (candidate_reveal_caret.x, candidate_horizontal_residual);
    end if;
    for index in 1 .. candidate_line_count loop
      if not viewport_x_is_representable (candidate_lines(index).x, candidate_horizontal_residual) then
        abort_with (Invalid_Range);
      end if;
    end loop;
    for span of candidate_presentation_spans loop
      if span.kind in Composition_Highlight | Composition_Underline and then
         not viewport_x_is_representable (span.x, candidate_horizontal_residual)
      then
        abort_with (Invalid_Range);
      end if;
    end loop;
    for index in 1 .. candidate_line_count loop
      declare
        line : Viewport_Line_State renames candidate_lines(index);
      begin
        for offset in 1 .. line.selection_span_count loop
          declare
            span : Viewport_Presentation_Span renames
              candidate_presentation_spans(line.selection_first_span + offset - 1);
          begin
            if span.x > Guiyom.Coord'Last - line.x or else
               not viewport_x_is_representable (line.x + span.x, candidate_horizontal_residual)
            then abort_with (Invalid_Range); end if;
          end;
        end loop;
      end;
    end loop;
    if candidate_composition_caret.valid and then
       not viewport_x_is_representable (candidate_composition_caret.x, candidate_horizontal_residual)
    then
      abort_with (Invalid_Range);
    end if;

    if requirements.reveal.enabled and then
       not candidate_reveal_caret.valid
    then
      -- A bounded segment/discovery limit is not a visible bottom certificate.
      abort_with (Resource_Limited);
    elsif Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      abort_with (Stale);
    elsif not viewport_complete or else candidate_line_count = 0 or else
          Guiyom.Render_Resources.length (candidate_resources) /=
            candidate_line_count
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: incomplete viewport candidate reached publish";
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      abort_with (Closed);
    end if;

    begin
      declare
        current_theme          : Guiyom.Theme.Definition;
        current_theme_revision : Guiyom.Theme.Revision;
        current_scales         : Guiyom.Scale_Set;
        current_boundary       : constant Guiyom.Widget.Widget_Access := token.target;
      begin
        if current_boundary = null then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: publish has no LCBS boundary";
        end if;
        current_boundary.all.capture_theme_locked
          (current_theme, current_theme_revision);
        current_boundary.all.capture_scales_locked (current_scales);

        if self.staging_faulted then
          raise Program_Error with "Text Editor: staging ownership is quarantined";
        elsif self.request_generation /= captured_request_generation or else
           self.requested_first_line_start /= first_line_start or else
           self.requested_vertical_residual /= vertical_residual or else
           self.factory_generation /= captured_factory_generation or else
           self.theme_generation /= captured_theme_generation or else
           self.viewport_width /= captured_viewport_width or else
           self.horizontal_residual /= captured_horizontal_residual or else
           self.complete_rows /= captured_complete_rows or else
           self.viewport_height /= captured_viewport_height or else
           self.layout_factory /= factory or else
           current_boundary /= captured_theme_boundary or else
           current_theme_revision /= captured_theme_revision or else
           current_scales.text_scale_factor /=
             captured_scales.text_scale_factor or else
           Guiyom.Text_Document.current_revision (work_hold) /= expected_revision or else
           self.composition /= captured_composition or else
           (candidate_projection_active and then
            self.input_revision /= captured_input_revision) or else
           not reveal_authority_is_current or else
           not input_requirement_is_current
        then
          result := Stale;
        elsif requirements.reveal.enabled and then not candidate_reveal_caret.valid then
          raise Program_Error with "Text Editor: complete reveal has no prepared caret";
        elsif requirements.reveal.enabled and then
              candidate_reveal_selection /= current_input_selection (self) and then
              self.input_revision = Guiyom.Text_Input.Revision'Last
        then
          result := Limit_Exceeded;
        else
          Guiyom.Render_Resources.swap
            (self.paragraph_resources, candidate_resources);
          swap_presentation_spans
            (self.published_presentation_spans,
             candidate_presentation_spans);
          self.published_composition_caret := candidate_composition_caret;
          self.published_selection := candidate_selection;
          self.published_lines := candidate_lines;
          self.published_line_count := candidate_line_count;
          self.published_staged_bytes := candidate_staged_bytes;
          self.published_generation := captured_request_generation;
          produced_generation := captured_request_generation;
          self.published_factory_generation := captured_factory_generation;
          self.published_theme_generation := captured_theme_generation;
          self.published_text_scale_factor :=
            captured_scales.text_scale_factor;
          self.published_document_revision := expected_revision;
          self.published_input_revision :=
            (if candidate_projection_active
             then captured_input_revision
             else Guiyom.Text_Input.NO_REVISION);
          self.published_projection_active := candidate_projection_active;
          -- This complete, fully validated publication replaces the frame
          -- retained by any earlier transition. Its retirement cannot depend on
          -- current input revision: selection-only input may have advanced it
          -- while an older text replacement still owns a queued worker.
          self.presentation_transition_revision :=
            Guiyom.Text_Input.NO_REVISION;
          self.published_first_line_start := first_line_start;
          self.published_vertical_residual := vertical_residual;
          self.published_viewport_width := captured_viewport_width;
          self.horizontal_residual := candidate_horizontal_residual;
          self.complete_rows := candidate_complete_rows;
          self.published_viewport_height := captured_viewport_height;
          if requirements.reveal.enabled then
            self.caret := candidate_reveal_caret;
            if candidate_reveal_selection /= current_input_selection (self) then
              self.input_selection := candidate_reveal_selection;
              advance_input_revision (self);
            end if;
            if self.published_selection.valid then
              self.published_selection.input_revision := self.input_revision;
            end if;
            if requirements.reveal.pointer_request or else
               (requirements.reveal.mode = Reveal_Exact_Offset and then
                not requirements.reveal.retain_vertical_goal)
            then
              self.vertical_goal := Vertical_Goal_State'(others => <>);
            else
              self.vertical_goal :=
                (valid => True, x => requirements.reveal.goal_x,
                 document_revision => expected_revision, input_revision => self.input_revision,
                 factory_generation => captured_factory_generation,
                 theme_generation => captured_theme_generation, theme_revision => captured_theme_revision,
                 text_scale => captured_scales.text_scale_factor, boundary => captured_theme_boundary);
            end if;
          else
            self.caret := Caret_State'(others => <>);
          end if;
          notify_cursor_rect_to_cim_locked (self);
          if publication /= null then
            publication.all := capture_caret_publication_locked
              (self, requirements.reveal.request_id, current_boundary,
               current_theme_revision, current_scales.text_scale_factor,
               requirements.reveal.pointer_request);
          end if;
          result := Presented;
        end if;
      end;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if result = Presented then
      Guiyom.Widget.Object'class(self).invalidate_layout;
      flush_cursor_rect_to_cim (self);
    end if;

    cleanup;
    raise_cleanup_failure_if_any;
  exception
    when Abort_Viewport =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      cleanup;
      raise_cleanup_failure_if_any;
    when failure : Storage_Error =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      result := Resource_Limited;
      cleanup;
      if owner.uncertain then Ada.Exceptions.Reraise_Occurrence (failure); end if;
      raise_cleanup_failure_if_any;
    when failure : others =>
      if acquired then
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      cleanup;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end stage_viewport_anchor_owned;

  procedure stage_viewport_anchor
    (self : in out Object; first_line_start : Guiyom.Text_Document.Offset;
     vertical_residual : Guiyom.Extent; requirements : Viewport_Stage_Requirements;
     result : out Viewport_Status; produced_generation : out Generation;
     publication : access Viewport_Stage_Requirements := null;
     budget : access Placement_Budget := null)
  is
    owner : aliased Staging_Owner_Access := null;
  begin
    produced_generation := NO_GENERATION;
    reserve_staging (self, owner'Access, result);
    if result /= Presented then return; end if;
    begin
      stage_viewport_anchor_owned
        (self, first_line_start, vertical_residual, requirements, result, produced_generation, owner, publication, budget);
    exception
      when failure : others =>
        begin
          Ada.Exceptions.Save_Occurrence (owner.primary_failure, failure);
          finish_staging (self, owner'Access);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    finish_staging (self, owner'Access);
  end stage_viewport_anchor;


  procedure stage_viewport_anchor
    (self              : in out Object;
     first_line_start  : Guiyom.Text_Document.Offset;
     vertical_residual : Guiyom.Extent;
     requirements      : Viewport_Stage_Requirements;
     result            : out Viewport_Status)
  is
    produced_generation : Generation;
  begin
    stage_viewport_anchor
      (self, first_line_start, vertical_residual, requirements, result,
       produced_generation);
  end stage_viewport_anchor;

  procedure restage_viewport_from_seed
    (self   : in out Object;
     seed   : Viewport_Restage_Seed;
     result : out Viewport_Status;
     owner : Staging_Owner_Access := null)
  is
    produced_generation : Generation;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    work_hold : Guiyom.Text_Document.Hold;
    document_status : Guiyom.Text_Document.Status :=
      Guiyom.Text_Document.Invalid_State;
    expected_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    document_extent : Guiyom.Text_Document.Offset := 0;
    projection : Composition_Projection;
    projection_status : Guiyom.Text_Input.Status := Guiyom.Text_Input.Applied;
    candidate : Guiyom.Text_Document.Offset := 0;
    resolved  : Guiyom.Text_Document.Offset := 0;
    residual  : Guiyom.Extent := seed.vertical_residual;
    valid     : Boolean := False;
    reanchored : Boolean := False;
    anchors : Guiyom.Text_Document.Line_Anchor_Array;
    anchor_count : Natural := 0;
    next_offset : Guiyom.Text_Document.Offset := 0;
    captured_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    complete : Boolean := False;

    procedure cleanup is
    begin
      if Guiyom.Text_Document.is_active (work_hold) then
        Guiyom.Text_Document.release (work_hold);
      end if;
    end cleanup;

    procedure line_start_valid
      (position : Guiyom.Text_Document.Offset;
       is_valid : out Boolean;
       status   : out Viewport_Status)
    is
      projected : Guiyom.Text_Input.Offset := 0;
      exact     : Boolean := False;
    begin
      if seed.composition = null then
        document_line_start_valid
          (work_hold,
           expected_revision,
           document_extent,
           position,
           is_valid,
           status);
        return;
      end if;

      map_document_to_composition_projection
        (seed.composition.value, position, projected, exact);
      if not exact then
        is_valid := False;
        status := Presented;
        return;
      end if;

      projected_line_start_valid
        (work_hold,
         expected_revision,
         seed.composition.value,
         projection,
         projected,
         is_valid,
         status);
    end line_start_valid;
  begin
    result := Not_Ready;
    if not seed.valid then
      return;
    elsif seed.stage = null then
      raise Program_Error with "Text Editor: unresolved restage reached rendering";
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      result := Closed;
      return;
    end if;

    begin
      if not restage_seed_is_current_locked (self, token, seed) then
        result := Stale;
      else
        Guiyom.Text_Document.acquire_hold
          (self.document_hold, work_hold, document_status);
        if document_status = Guiyom.Text_Document.Success then
          result := Presented;
        else
          result := map_document_failure (document_status);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if result /= Presented then
      cleanup;
      return;
    end if;

    expected_revision := Guiyom.Text_Document.current_revision (work_hold);
    if seed.expected_document_revision /= Guiyom.Text_Document.NO_REVISION and then
       expected_revision /= seed.expected_document_revision
    then
      result := Stale;
      cleanup;
      return;
    elsif seed.composition /= null and then
          seed.composition.document_revision /= expected_revision
    then
      result := Stale;
      cleanup;
      return;
    end if;

    document_extent := Guiyom.Text_Document.extent (work_hold);
    if Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      result := Stale;
      cleanup;
      return;
    end if;

    if seed.composition /= null then
      build_composition_projection
        (Guiyom.Text_Input.Offset(document_extent),
         seed.composition.value,
         projection,
         projection_status);
      if projection_status = Guiyom.Text_Input.Invalid_Range then
        result := Invalid_Range;
        cleanup;
        return;
      elsif projection_status = Guiyom.Text_Input.Limit_Exceeded then
        result := Limit_Exceeded;
        cleanup;
        return;
      elsif projection_status /= Guiyom.Text_Input.Applied then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: unexpected restage projection status";
      end if;
    end if;

    candidate := Guiyom.Text_Document.Offset'Min
      (seed.anchor_hint, document_extent);
    reanchored := candidate /= seed.anchor_hint;
    line_start_valid (candidate, valid, result);
    if result /= Presented then
      cleanup;
      return;
    end if;

    if valid then
      resolved := candidate;
    elsif candidate = 0 then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: byte zero rejected as a viewport line anchor";
    else
      Guiyom.Text_Document.discover_previous_line_starts
        (work_hold,
         candidate,
         anchors,
         anchor_count,
         next_offset,
         captured_revision,
         complete,
         document_status);
      if document_status /= Guiyom.Text_Document.Success then
        result := map_document_failure (document_status);
        cleanup;
        return;
      elsif captured_revision /= expected_revision then
        result := Stale;
        cleanup;
        return;
      end if;

      for index in 1 .. anchor_count loop
        line_start_valid (anchors(index), valid, result);
        if result /= Presented then
          cleanup;
          return;
        elsif valid then
          resolved := anchors(index);
          reanchored := resolved /= seed.anchor_hint;
          exit;
        end if;
      end loop;

      if not valid then
        if complete then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: bounded re-anchor reached byte zero without a valid anchor";
        end if;
        result := Pending;
        cleanup;
        return;
      end if;
    end if;

    if reanchored then
      residual := 0;
    end if;

    cleanup;
    declare
      requirements : constant Viewport_Stage_Requirements :=
        (require_published_provenance => False,
        require_input_provenance     => True,
        published_generation         => NO_GENERATION,
        request_generation           => seed.request_generation,
        document_revision            => expected_revision,
        viewport_width => seed.viewport_width,
        horizontal_residual => seed.horizontal_residual,
        complete_rows => seed.complete_rows,
        viewport_height              => seed.viewport_height,
        input_revision               => seed.input_revision,
        composition                  => seed.composition,
        input_authority              => seed.authority,
        factory_generation           => seed.factory_generation,
        theme_generation             => seed.theme_generation,
        theme_revision               => seed.theme_revision,
        text_scale                   => seed.text_scale,
        boundary                     => seed.boundary,
        input_boundary_generation    => seed.boundary_generation,
        others                       => <>);
    begin
      if owner = null then
        stage_viewport_anchor (self, resolved, residual, requirements, result);
      else
        stage_viewport_anchor_owned
          (self, resolved, residual, requirements, result,
           produced_generation, owner);
      end if;
    end;
  exception
    when others =>
      if acquired then
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      cleanup;
      raise;
  end restage_viewport_from_seed;

  procedure set_viewport_anchor
    (self              : in out Object;
     first_line_start  : Guiyom.Text_Document.Offset;
     vertical_residual : Guiyom.Extent;
     result            : out Viewport_Status) is
  begin
    stage_viewport_anchor
      (self,
       first_line_start,
       vertical_residual,
       NO_VIEWPORT_STAGE_REQUIREMENTS,
       result);
  end set_viewport_anchor;

  procedure clear_navigation_locked (self : in out Object) is
  begin
    self.navigation := Navigation_State'(others => <>);
  end clear_navigation_locked;

  function committed_viewport_is_compatible_locked
    (self : Object) return Boolean is
    (self.composition = null and then
     not self.published_projection_active and then
     self.published_generation /= NO_GENERATION and then
     self.published_line_count /= 0 and then
     self.viewport_height /= 0 and then
     self.published_viewport_width = self.viewport_width and then
     self.published_viewport_height = self.viewport_height and then
     self.published_factory_generation = self.factory_generation and then
     self.published_theme_generation = self.theme_generation and then
     self.published_document_revision /= Guiyom.Text_Document.NO_REVISION and then
     Guiyom.Render_Resources.length (self.paragraph_resources) =
       self.published_line_count);

  function editor_row_first
    (self : Object; index : Positive) return Positive
  is
    first : Positive := index;
  begin
    while first > 1 and then
      self.published_lines(first - 1).line_start =
        self.published_lines(index).line_start
    loop
      first := first - 1;
    end loop;
    return first;
  end editor_row_first;

  function editor_row_last
    (self : Object; index : Positive) return Positive
  is
    last : Positive := index;
  begin
    while last < self.published_line_count and then
      self.published_lines(last + 1).line_start =
        self.published_lines(index).line_start
    loop
      last := last + 1;
    end loop;
    return last;
  end editor_row_last;

  function editor_cell_at_x_locked
    (self : Object; row : Positive; x : Guiyom.Coord) return Positive
  is
    first : constant Positive := editor_row_first (self, row);
    last : constant Positive := editor_row_last (self, row);
    fallback : Positive := first;
  begin
    -- Positive-width source-order cells own half-open pointer intervals.
    -- Zero-width paragraphs remain retained/drawn and keyboard-reachable.
    -- Outside the row, the first/last positive cell receives the provider's
    -- ordinary edge hit. An all-zero-width row uses its first paragraph.
    for index in first .. last loop
      declare
        line : Viewport_Line_State renames self.published_lines(index);
      begin
        if line.width /= 0 then
          if x < line.x or else x - line.x < line.width then
            return index;
          end if;
          fallback := index;
        end if;
      end;
    end loop;
    return fallback;
  end editor_cell_at_x_locked;

  function caret_line_index_locked
    (self : Object) return Natural
  is
  begin
    if not self.caret.valid or else
       self.caret.published_generation /= self.published_generation or else
       self.caret.document_revision /= self.published_document_revision
    then
      return 0;
    end if;

    for index in 1 .. self.published_line_count loop
      if self.caret.y = self.published_lines(index).y and then
         self.caret.position >= self.published_lines(index).segment_start and then
         self.caret.position <= self.published_lines(index).segment_end
      then
        if self.caret.affinity = Guiyom.Text_Layout.Downstream and then
           self.caret.position = self.published_lines(index).segment_end and then
           index < self.published_line_count and then
           self.published_lines(index + 1).line_start =
             self.published_lines(index).line_start and then
           self.published_lines(index + 1).segment_start = self.caret.position
        then
          null;
        else
          return index;
        end if;
      end if;
    end loop;

    return 0;
  end caret_line_index_locked;

  function caret_needs_reveal_locked
    (self : Object; key : Guiyom.Events.Standard_Key) return Boolean
  is
    index : constant Natural := caret_line_index_locked (self);
  begin
    if index = 0 then return True; end if;
    case key is
      when Guiyom.Events.Standard_Up =>
        return editor_row_first (self, Positive(index)) = 1;
      when Guiyom.Events.Standard_Down =>
        return editor_row_last (self, Positive(index)) = self.published_line_count;
      when Guiyom.Events.Standard_Left =>
        if self.caret.position > self.published_lines(index).segment_start then
          return False;
        elsif index = 1 then
          return True;
        end if;
        return not
          ((self.published_lines(index - 1).line_start =
              self.published_lines(index).line_start and then
            self.published_lines(index - 1).segment_end =
              self.published_lines(index).segment_start) or else
           (self.published_lines(index - 1).segment_end <
              Guiyom.Text_Document.Offset'Last and then
            self.published_lines(index - 1).segment_end + 1 =
              self.published_lines(index).line_start));
      when Guiyom.Events.Standard_Right =>
        if self.caret.position < self.published_lines(index).segment_end then
          return False;
        elsif index = self.published_line_count then
          return True;
        end if;
        return not
          ((self.published_lines(index + 1).line_start =
              self.published_lines(index).line_start and then
            self.published_lines(index).segment_end =
              self.published_lines(index + 1).segment_start) or else
           (self.published_lines(index).segment_end <
              Guiyom.Text_Document.Offset'Last and then
            self.published_lines(index).segment_end + 1 =
              self.published_lines(index + 1).line_start));
      when others =>
        return False;
    end case;
  end caret_needs_reveal_locked;

  function keyboard_caret_move_available_locked
    (self : Object;
     key  : Guiyom.Events.Standard_Key) return Boolean
  is
    index : constant Natural := caret_line_index_locked (self);
  begin
    if self.viewport_width = 0 then return False; end if;
    if index = 0 then
      if self.input_document_revision /= self.published_document_revision then
        return False;
      end if;
      case key is
        when Guiyom.Events.Standard_Left | Guiyom.Events.Standard_Up =>
          return self.input_selection.focus_offset /= 0;
        when Guiyom.Events.Standard_Right | Guiyom.Events.Standard_Down =>
          return self.input_selection.focus_offset <
            Guiyom.Text_Input.Offset(Guiyom.Text_Document.extent (self.document_hold));
        when others => return False;
      end case;
    end if;

    case key is
      when Guiyom.Events.Standard_Left =>
        return self.caret.position /= 0;
      when Guiyom.Events.Standard_Right =>
        return self.caret.position < Guiyom.Text_Document.extent (self.document_hold);
      when Guiyom.Events.Standard_Up =>
        return editor_row_first (self, Positive(index)) > 1 or else
          self.published_lines(index).line_start /= 0;
      when Guiyom.Events.Standard_Down =>
        declare
          last : constant Positive := editor_row_last (self, Positive(index));
        begin
          return last < self.published_line_count or else
            self.published_lines(last).segment_end <
              Guiyom.Text_Document.extent (self.document_hold);
        end;
      when others =>
        return False;
    end case;
  end keyboard_caret_move_available_locked;

  function navigation_origin_is_current_locked
    (self  : Object;
     state : Navigation_State) return Boolean is
    (state.active and then
     self.composition = null and then
     self.published_generation = state.origin_published_generation and then
     self.request_generation = state.origin_request_generation and then
     self.published_document_revision = state.origin_document_revision and then
     self.viewport_width = state.origin_viewport_width and then
     self.published_viewport_width = state.origin_viewport_width and then
     self.horizontal_residual = state.origin_horizontal_residual and then
     self.complete_rows = state.origin_complete_rows and then
     self.viewport_height = state.origin_viewport_height and then
     self.published_viewport_height = state.origin_viewport_height and then
     self.published_factory_generation = self.factory_generation and then
     self.published_theme_generation = self.theme_generation and then
     self.published_line_count /= 0 and then
     Guiyom.Render_Resources.length (self.paragraph_resources) =
       self.published_line_count);

  procedure move_viewport_internal
    (self   : in out Object;
     amount  : Integer;
     expected_wheel_generation : Generation;
     result : out Viewport_Status;
     resumable : out Boolean;
     produced_generation : out Generation;
     consumed_units : out Natural;
     measurement : in out Measurement_Owner;
     unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
     horizontal_amount : Integer := 0)
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;

    state : Navigation_State;
    proceed : Boolean := False;
    pause_discovery : Boolean := False;

    work_hold : Guiyom.Text_Document.Hold;
    document_status : Guiyom.Text_Document.Status :=
      Guiyom.Text_Document.Invalid_State;
    document_extent : Guiyom.Text_Document.Offset := 0;
    captured_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;

    anchors      : Guiyom.Text_Document.Line_Anchor_Array;
    anchor_count : Natural := 0;
    next_offset  : Guiyom.Text_Document.Offset := 0;
    complete     : Boolean := False;

    maximum_lines : constant Integer := Integer(MAX_VIEWPORT_PARAGRAPHS);

    measure_factory : Guiyom.Text_Layout_Factory.Factory_Access renames measurement.factory;
    measure_provider : Guiyom.Text_Layout_Provider.Provider_Access renames measurement.provider;
    provider_acquired : Boolean renames measurement.provider_acquired;
    measure_layout : Guiyom.Text_Layout.Layout_Access renames measurement.layout;
    measure_theme : Guiyom.Theme.Definition;
    measure_theme_revision : Guiyom.Theme.Revision;
    measure_scales : Guiyom.Scale_Set;
    measure_font : Guiyom.Fonts.Description;
    factory_status : Clair.Status.Code;
    layout_cleanup_attempted : Boolean := False;
    cleanup_attempted : Boolean := False;
    cleanup_failed : Boolean := False;
    first_cleanup_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember_cleanup_failure (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not cleanup_failed then
        Ada.Exceptions.Save_Occurrence (first_cleanup_failure, failure);
        cleanup_failed := True;
      end if;
    end remember_cleanup_failure;

    function measurement_is_current_locked return Boolean is
      theme : Guiyom.Theme.Definition;
      revision : Guiyom.Theme.Revision;
      scales : Guiyom.Scale_Set;
    begin
      if unit = Guiyom.Events.Scroll_Lines then
        return True;
      elsif token.target = null or else token.target /= state.origin_boundary or else
            self.factory_generation /= state.origin_factory_generation or else
            self.theme_generation /= state.origin_theme_generation
      then
        return False;
      end if;
      token.target.all.capture_theme_locked (theme, revision);
      token.target.all.capture_scales_locked (scales);
      return revision = state.origin_theme_revision and then
        scales.text_scale_factor = state.origin_text_scale and then
        self.published_text_scale_factor = state.origin_text_scale;
    end measurement_is_current_locked;

    procedure destroy_measure_layout is
    begin
      if measurement.uncertain then
        raise Program_Error with "Text Editor: uncertain measurement cleanup cannot be retried";
      end if;
      if measure_layout /= null and then not layout_cleanup_attempted then
        layout_cleanup_attempted := True;
        measurement.uncertain := True;
        factory_status := measure_factory.destroy_layout (measure_layout);
        if factory_status /= Clair.Status.OK or else measure_layout /= null then
          raise Program_Error with "Text Editor: distance layout cleanup failed";
        end if;
        measurement.uncertain := False;
      end if;
    end destroy_measure_layout;

    function owns_in_flight_navigation_locked return Boolean is
      (self.navigation.active and then
       self.navigation.in_flight and then
       self.navigation.owner_generation = state.owner_generation and then
       self.navigation.unit = state.unit and then
       self.navigation.requested_delta = state.requested_delta and then
       self.navigation.origin_published_generation =
         state.origin_published_generation and then
       self.navigation.origin_request_generation =
         state.origin_request_generation);

    procedure release_token_if_needed is
    begin
      if acquired then
        acquired := False;
        Guiyom.Widget.release (token);
      end if;
    end release_token_if_needed;

    procedure clear_owned_navigation is
      local_token : Guiyom.Widget.Lock_Token;
      local_acquired : Boolean := False;
    begin
      Guiyom.Widget.try_acquire (self, local_token, local_acquired);
      if not local_acquired then
        return;
      end if;
      begin
        if owns_in_flight_navigation_locked then
          clear_navigation_locked (self);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (local_token);
          raise;
      end;
      Guiyom.Widget.release (local_token);
    end clear_owned_navigation;

    procedure cleanup (propagate_failure : Boolean := True) is
    begin
      if not cleanup_attempted then
        cleanup_attempted := True;
        begin
          release_token_if_needed;
        exception
          when failure : others => remember_cleanup_failure (failure);
        end;
        begin
          destroy_measure_layout;
        exception
          when failure : others => remember_cleanup_failure (failure);
        end;
        if provider_acquired and then not measurement.uncertain then
          measurement.uncertain := True;
          begin
            factory_status := measure_provider.release;
            if factory_status /= Clair.Status.OK then
              raise Program_Error with "Text Editor: distance provider release failed";
            end if;
            provider_acquired := False;
            measurement.uncertain := False;
          exception
            when failure : others => remember_cleanup_failure (failure);
          end;
        end if;
        if Guiyom.Text_Document.is_active (work_hold) then
          begin
            Guiyom.Text_Document.release (work_hold);
          exception
            when failure : others => remember_cleanup_failure (failure);
          end;
        end if;
        if retained then
          retained := False;
          begin
            Guiyom.Widget.release_live (widget);
          exception
            when failure : others => remember_cleanup_failure (failure);
          end;
        end if;
      end if;
      if propagate_failure and then cleanup_failed then
        Ada.Exceptions.Reraise_Occurrence (first_cleanup_failure);
      end if;
    end cleanup;

    procedure pause_if_requested is
    begin
      if not pause_discovery then
        return;
      end if;
      self.viewport_staging_paused_for_test := True;
      while self.pause_viewport_staging_for_test loop
        delay 0.001;
      end loop;
      -- Another concurrent staging completion cannot retract this test signal.
    end pause_if_requested;

    procedure mark_failure (status : Viewport_Status) is
    begin
      result := status;
      clear_owned_navigation;
    end mark_failure;

    procedure consume_anchors is
    begin
      for index in 1 .. anchor_count loop
        exit when state.remaining_lines = 0;
        state.target_line_start := anchors (index);
        state.remaining_lines := state.remaining_lines - 1;
        state.moved_lines := state.moved_lines + 1;
      end loop;
    end consume_anchors;

    procedure advance_distance is
      discovered : Boolean := False;
      measured : Boolean := False;
      segment_start, segment_limit, segment_end, text_bytes : Guiyom.Text_Document.Offset;
      extents : Guiyom.Text_Layout.Extents;

      procedure clamp_forward is
      begin
        -- Crossing consumed the distance to the nonexistent next line. Restore
        -- its final unit so the terminal paragraph residual stays below height.
        if state.consumed_distance = 0 or else state.target_height = 0 then
          raise Program_Error with "Text Editor: invalid terminal distance clamp";
        end if;
        state.consumed_distance := state.consumed_distance - 1;
        state.remaining_distance := state.remaining_distance + 1;
        state.target_residual := state.target_height - 1;
        state.distance_complete := True;
      end clamp_forward;
    begin
      loop
        exit when state.distance_complete;
        case state.distance_phase is
          when Consume_Distance =>
            if state.remaining_distance = 0 then
              state.distance_complete := True;
            elsif amount > 0 then
              if state.target_height = 0 or else state.target_residual >= state.target_height then
                raise Program_Error with "Text Editor: invalid measured distance origin";
              end if;
              declare
                available : constant Guiyom.Extent := state.target_height - state.target_residual;
              begin
                if Guiyom.Extent(state.remaining_distance) < available then
                  state.target_residual := state.target_residual + Guiyom.Extent(state.remaining_distance);
                  state.consumed_distance := state.consumed_distance + state.remaining_distance;
                  state.remaining_distance := 0;
                  state.distance_complete := True;
                else
                  state.remaining_distance := state.remaining_distance - Natural(available);
                  state.consumed_distance := state.consumed_distance + Natural(available);
                  state.target_residual := 0;
                  state.search_cursor := state.target_segment_end;
                  state.distance_phase := Discover_Adjacent;
                end if;
              end;
            elsif Guiyom.Extent(state.remaining_distance) <= state.target_residual then
              state.target_residual := state.target_residual - Guiyom.Extent(state.remaining_distance);
              state.consumed_distance := state.consumed_distance + state.remaining_distance;
              state.remaining_distance := 0;
              state.distance_complete := True;
            else
              state.remaining_distance := state.remaining_distance - Natural(state.target_residual);
              state.consumed_distance := state.consumed_distance + Natural(state.target_residual);
              state.target_residual := 0;
              if state.target_line_start = 0 then
                state.distance_complete := True;
              else
                state.search_cursor := state.target_line_start - 1;
                state.distance_phase := Discover_Adjacent;
              end if;
            end if;

          when Discover_Adjacent =>
            exit when discovered;
            discovered := True;
            if amount > 0 then
              if state.search_cursor > document_extent then
                raise Program_Error with "Text Editor: distance discovery passed document extent";
              elsif state.search_cursor = document_extent then
                clamp_forward;
                exit;
              end if;
              Guiyom.Text_Document.discover_line_starts
                (work_hold, state.search_cursor, document_extent - state.search_cursor,
                 anchors, anchor_count, next_offset, captured_revision, complete, document_status);
            else
              Guiyom.Text_Document.discover_previous_line_starts
                (work_hold, state.search_cursor, anchors, anchor_count,
                 next_offset, captured_revision, complete, document_status);
            end if;
            if document_status /= Guiyom.Text_Document.Success then
              mark_failure (map_document_failure (document_status));
              return;
            elsif captured_revision /= state.origin_document_revision then
              mark_failure (Stale);
              return;
            elsif anchor_count /= 0 then
              if (amount > 0 and then anchors(1) <= state.target_line_start) or else
                 (amount < 0 and then anchors(1) >= state.target_line_start)
              then
                raise Program_Error with "Text Editor: nonmonotonic distance anchor";
              end if;
              state.target_line_start := anchors(1);
              state.target_residual := 0;
              state.target_height := 0;
              if state.remaining_distance = 0 then
                state.distance_complete := True;
              else
                state.distance_phase := Measure_Adjacent;
              end if;
            elsif complete then
              if amount < 0 then
                raise Program_Error with "Text Editor: backward distance discovery omitted BOF";
              end if;
              clamp_forward;
            else
              if (amount > 0 and then
                  (next_offset <= state.search_cursor or else next_offset > document_extent)) or else
                 (amount < 0 and then next_offset >= state.search_cursor)
              then
                raise Program_Error with "Text Editor: distance discovery made invalid progress";
              end if;
              state.search_cursor := next_offset;
            end if;

          when Measure_Adjacent =>
            exit when measured;
            measured := True;
            build_document_line_layout
              (work_hold, state.origin_document_revision, document_extent, state.target_line_start,
               measure_factory, measure_font, measure_theme.palette.Text,
               MAX_VIEWPORT_STAGED_BYTES, measure_layout'Access,
               segment_start, segment_limit, segment_end, text_bytes, extents, result);
            if result /= Presented then
              mark_failure (if result = Pending then Resource_Limited else result);
              return;
            end if;
            state.target_height := Guiyom.Widget.to_extent (extents.height);
            state.target_segment_end := segment_end;
            destroy_measure_layout;
            -- Backward discovery approaches the predecessor from its lower
            -- boundary. This unpublished boundary value is consumed before any
            -- target publication, whose residual remains strictly below height.
            state.target_residual := (if amount < 0 then state.target_height else 0);
            state.distance_phase := Consume_Distance;
        end case;
      end loop;
      result := Presented;
    exception
      when Storage_Error =>
        if measurement.uncertain then
          raise;
        end if;
        mark_failure (Resource_Limited);
    end advance_distance;

    procedure finish_discovery is
    begin
      Guiyom.Widget.try_acquire (self, token, acquired);
      if not acquired then
        result := Closed;
        return;
      end if;

      begin
        if not owns_in_flight_navigation_locked or else
           not navigation_origin_is_current_locked (self, state) or else
           not measurement_is_current_locked or else
           Guiyom.Text_Document.current_revision (work_hold) /=
             state.origin_document_revision
        then
          if owns_in_flight_navigation_locked then
            clear_navigation_locked (self);
          end if;
          result := Stale;
        elsif (unit = Guiyom.Events.Scroll_Lines and then state.remaining_lines /= 0) or else
              (unit = Guiyom.Events.Logical_Distance and then not state.distance_complete)
        then
          state.in_flight := False;
          self.navigation := state;
          result := Pending;
          resumable := True;
        else
          -- Keep the request marked in-flight while the resolved target stages.
          -- Concurrent navigation therefore cannot replace its continuation
          -- between semantic resolution and exact viewport publication.
          self.navigation := state;
          result := Presented;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
    end finish_discovery;

    procedure finish_resolved_navigation is
      local_token : Guiyom.Widget.Lock_Token;
      local_acquired : Boolean := False;
    begin
      Guiyom.Widget.try_acquire (self, local_token, local_acquired);
      if not local_acquired then
        return;
      end if;
      begin
        if owns_in_flight_navigation_locked then
          clear_navigation_locked (self);
        end if;
      exception
        when others =>
          Guiyom.Widget.release (local_token);
          raise;
      end;
      Guiyom.Widget.release (local_token);
    end finish_resolved_navigation;

  begin
    if measurement.uncertain or else measure_layout /= null or else provider_acquired then
      raise Program_Error with "Text Editor: distance quantum has unsettled measurement ownership";
    end if;
    result := Not_Ready;
    resumable := False;
    produced_generation := NO_GENERATION;
    consumed_units := 0;
    if amount < -maximum_lines or else amount > maximum_lines then
      result := Limit_Exceeded;
      return;
    end if;

    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      result := Closed;
      return;
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup;
      result := Closed;
      return;
    end if;

    begin
      if unit = Guiyom.Events.Logical_Distance then
        if token.target = null then
          raise Program_Error with "Text Editor: distance navigation has no LCBS boundary";
        end if;
        token.target.all.capture_theme_locked (measure_theme, measure_theme_revision);
        token.target.all.capture_scales_locked (measure_scales);
        measure_font := Guiyom.Fonts.scale_description
          (measure_theme.typography.default_font, measure_scales.text_scale_factor);
      end if;
      if unit = Guiyom.Events.Logical_Distance and then
         self.published_text_scale_factor /= measure_scales.text_scale_factor
      then
        result := Stale;
      elsif expected_wheel_generation /= NO_GENERATION and then
         (self.wheel.phase /= Wheel_Active or else
          self.wheel.request_id /= expected_wheel_generation or else
          self.wheel.unit /= unit or else
          self.request_generation /= self.wheel.origin_request_generation or else
          self.published_generation /= self.wheel.origin_published_generation or else
          not committed_viewport_is_compatible_locked (self) or else
          (self.navigation.active and then
           self.navigation.owner_generation /= expected_wheel_generation))
      then
        result := Stale;
      elsif expected_wheel_generation /= NO_GENERATION and then
            self.navigation.in_flight
      then
        raise Program_Error with
          "Text Editor: wheel navigation already has an executing owner";
      elsif amount = 0 and then horizontal_amount = 0 then
        if committed_viewport_is_compatible_locked (self) then
          result := Presented;
        else
          result := Not_Ready;
        end if;
      elsif self.navigation.in_flight then
        result := Pending;
      elsif not committed_viewport_is_compatible_locked (self) then
        clear_navigation_locked (self);
        result := Not_Ready;
      else
        if self.navigation.active and then
           self.navigation.owner_generation = expected_wheel_generation and then
           self.navigation.unit = unit and then
           self.navigation.requested_delta = amount and then
           navigation_origin_is_current_locked (self, self.navigation)
        then
          self.navigation.in_flight := True;
          state := self.navigation;
          state.in_flight := True;
        else
          clear_navigation_locked (self);
          state := Navigation_State'
            (owner_generation            => expected_wheel_generation,
             unit                        => unit,
             active                      => True,
             in_flight                   => True,
             requested_delta             => amount,
             origin_request_generation   => self.request_generation,
             origin_published_generation => self.published_generation,
             origin_document_revision    => self.published_document_revision,
             origin_viewport_width => self.viewport_width,
             origin_horizontal_residual => self.horizontal_residual,
             origin_complete_rows => self.complete_rows,
             origin_viewport_height      => self.viewport_height,
             target_line_start           => self.published_first_line_start,
             target_residual             => self.published_vertical_residual,
             search_cursor               => 0,
             remaining_lines             => 0,
             moved_lines                 => 0,
             others                      => <>);

          if unit = Guiyom.Events.Logical_Distance then
            state.remaining_distance := Natural(abs amount);
            state.target_residual := self.published_vertical_residual;
            state.target_height := self.published_lines(1).height;
            state.target_segment_end :=
              self.published_lines(editor_row_last (self, 1)).segment_end;
            state.origin_factory_generation := self.factory_generation;
            state.origin_theme_generation := self.theme_generation;
            state.origin_theme_revision := measure_theme_revision;
            state.origin_text_scale := measure_scales.text_scale_factor;
            state.origin_boundary := token.target;
          elsif amount > 0 then
            state.remaining_lines := Natural(amount);
            declare
              row : Positive := 1;
              last : Positive;
            begin
              while state.remaining_lines /= 0 loop
                last := editor_row_last (self, row);
                exit when last = self.published_line_count;
                row := last + 1;
                state.target_line_start := self.published_lines(row).line_start;
                state.remaining_lines := state.remaining_lines - 1;
                state.moved_lines := state.moved_lines + 1;
              end loop;
              if state.remaining_lines /= 0 then
                state.search_cursor :=
                  self.published_lines(self.published_line_count).segment_end;
              end if;
            end;
          else
            state.remaining_lines := Natural(-amount);
            if self.published_first_line_start = 0 then
              state.remaining_lines := 0;
            else
              -- The LF immediately before the current line is excluded; the
              -- backward primitive searches for the preceding logical start.
              state.search_cursor := self.published_first_line_start - 1;
            end if;
          end if;

          self.navigation := state;
        end if;

        if unit = Guiyom.Events.Logical_Distance then
          if not measurement_is_current_locked then
            clear_navigation_locked (self);
            result := Stale;
          else
            measure_factory := self.layout_factory;
            measure_provider := Guiyom.Text_Layout_Provider.Provider_Access(measure_factory);
            factory_status := measure_provider.acquire;
            if factory_status = Clair.Status.OK then
              provider_acquired := True;
            elsif factory_status = Clair.Status.OUT_OF_MEMORY then
              result := Resource_Limited;
            elsif factory_status = Clair.Status.INVALID_STATE then
              result := Not_Ready;
            else
              raise Program_Error with "Text Editor: distance provider acquire failed";
            end if;
          end if;
        end if;
        pause_discovery := self.pause_viewport_staging_for_test;
        if unit = Guiyom.Events.Scroll_Lines or else provider_acquired then
          Guiyom.Text_Document.acquire_hold
            (self.document_hold, work_hold, document_status);
        end if;
        if document_status = Guiyom.Text_Document.Success then
          proceed := True;
          result := Presented;
        else
          clear_navigation_locked (self);
          if unit = Guiyom.Events.Scroll_Lines or else provider_acquired then
            result := map_document_failure (document_status);
          end if;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if not proceed then
      cleanup;
      return;
    end if;

    pause_if_requested;

    captured_revision := Guiyom.Text_Document.current_revision (work_hold);
    if captured_revision /= state.origin_document_revision then
      mark_failure (Stale);
      cleanup;
      return;
    end if;
    document_extent := Guiyom.Text_Document.extent (work_hold);
    if Guiyom.Text_Document.current_revision (work_hold) /=
         state.origin_document_revision
    then
      mark_failure (Stale);
      cleanup;
      return;
    end if;

    if unit = Guiyom.Events.Logical_Distance then
      advance_distance;
      if result /= Presented then
        cleanup;
        return;
      end if;
    elsif state.remaining_lines /= 0 then
      if amount > 0 then
        if state.search_cursor > document_extent then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: forward navigation passed document extent";
        elsif state.search_cursor = document_extent then
          state.remaining_lines := 0;
        else
          Guiyom.Text_Document.discover_line_starts
            (work_hold,
             state.search_cursor,
             document_extent - state.search_cursor,
             anchors,
             anchor_count,
             next_offset,
             captured_revision,
             complete,
             document_status);
          if document_status /= Guiyom.Text_Document.Success then
            mark_failure (map_document_failure (document_status));
            cleanup;
            return;
          elsif captured_revision /= state.origin_document_revision then
            mark_failure (Stale);
            cleanup;
            return;
          elsif next_offset <= state.search_cursor or else
                next_offset > document_extent
          then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: forward navigation made invalid progress";
          end if;

          consume_anchors;
          if state.remaining_lines /= 0 then
            if complete then
              state.remaining_lines := 0;
            else
              state.search_cursor := next_offset;
            end if;
          end if;
        end if;
      else
        Guiyom.Text_Document.discover_previous_line_starts
          (work_hold,
           state.search_cursor,
           anchors,
           anchor_count,
           next_offset,
           captured_revision,
           complete,
           document_status);
        if document_status /= Guiyom.Text_Document.Success then
          mark_failure (map_document_failure (document_status));
          cleanup;
          return;
        elsif captured_revision /= state.origin_document_revision then
          mark_failure (Stale);
          cleanup;
          return;
        elsif not complete and then next_offset >= state.search_cursor then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: backward navigation made invalid progress";
        end if;

        consume_anchors;
        if state.remaining_lines /= 0 then
          if complete then
            state.remaining_lines := 0;
          else
            state.search_cursor := next_offset;
          end if;
        end if;
      end if;
    end if;

    finish_discovery;
    if result /= Presented then
      cleanup;
      return;
    end if;

    consumed_units := (if unit = Guiyom.Events.Logical_Distance then
                      state.consumed_distance else state.moved_lines);
    if consumed_units = 0 and then horizontal_amount = 0 then
      finish_resolved_navigation;
      cleanup;
      result := Presented;
      return;
    end if;

    if unit = Guiyom.Events.Logical_Distance and then self.pause_distance_publication_for_test then
      self.distance_publication_paused_for_test := True;
      while self.pause_distance_publication_for_test loop
        delay 0.001;
      end loop;
      self.distance_publication_paused_for_test := False;
    end if;

    -- The semantic target was derived from the exact committed publication.
    -- Require that publication, request generation, document revision, and
    -- viewport height to remain authoritative when the new viewport request is
    -- admitted. stage_viewport_anchor performs all expensive source/layout work
    -- outside LCBS and revalidates its own factory/Theme/lifecycle authority.
    stage_viewport_anchor
      (self,
       state.target_line_start,
       (if unit = Guiyom.Events.Logical_Distance or else consumed_units = 0
        then state.target_residual else 0),
       (require_measurement_provenance => unit = Guiyom.Events.Logical_Distance,
        factory_generation           => state.origin_factory_generation,
        theme_generation             => state.origin_theme_generation,
        theme_revision               => state.origin_theme_revision,
        text_scale                   => state.origin_text_scale,
        boundary                     => state.origin_boundary,
        require_published_provenance => True,
        require_input_provenance     => False,
        published_generation         => state.origin_published_generation,
        request_generation           => state.origin_request_generation,
        document_revision            => state.origin_document_revision,
        viewport_width => state.origin_viewport_width,
        horizontal_residual => state.origin_horizontal_residual,
        complete_rows => state.origin_complete_rows,
        viewport_height              => state.origin_viewport_height,
        input_revision               => Guiyom.Text_Input.NO_REVISION,
        composition                  => null,
        horizontal_distance => Guiyom.Coord(horizontal_amount) *
          (if unit = Guiyom.Events.Scroll_Lines
           then Guiyom.DEFAULT_SCROLL_STEP else 1), others => <>),
       result,
       produced_generation);
    finish_resolved_navigation;
    cleanup;
  exception
    when failure : others =>
      begin
        release_token_if_needed;
      exception
        when cleanup_failure : others => remember_cleanup_failure (cleanup_failure);
      end;
      begin
        clear_owned_navigation;
      exception
        when cleanup_failure : others => remember_cleanup_failure (cleanup_failure);
      end;
      cleanup (propagate_failure => False);
      Ada.Exceptions.Reraise_Occurrence (failure);
  end move_viewport_internal;

  procedure move_viewport_lines
    (self : in out Object;
     lines : Integer;
     result : out Viewport_Status)
  is
    resumable : Boolean;
    produced_generation : Generation;
    moved_lines : Natural;
    measurement : Measurement_Owner;
  begin
    move_viewport_internal
      (self, lines, NO_GENERATION, result, resumable, produced_generation, moved_lines, measurement);
  end move_viewport_lines;

  function caret_reveal_origin_is_current_locked
    (self : Object; required : Viewport_Stage_Requirements;
     boundary : Guiyom.Widget.Widget_Access) return Boolean
  is
    theme : Guiyom.Theme.Definition;
    theme_revision : Guiyom.Theme.Revision;
    scales : Guiyom.Scale_Set;
  begin
    if not committed_viewport_is_compatible_locked (self) or else
       self.caret_request_generation /= required.reveal.request_id or else
       required.reveal.request_id <= self.caret_retired_generation or else
       not pointer_request_current_locked
         (self, required.reveal.request_id,
          required.reveal.pointer_request) or else
       capture_caret_authority_locked (self) /= required.reveal.authority or else
       self.published_generation /= required.published_generation or else
       self.request_generation /= required.request_generation or else
       self.published_document_revision /= required.document_revision or else
       self.viewport_width /= required.viewport_width or else
       self.horizontal_residual /= required.horizontal_residual or else
       self.complete_rows /= required.complete_rows or else
       self.viewport_height /= required.viewport_height or else
       self.factory_generation /= required.factory_generation or else
       self.theme_generation /= required.theme_generation or else
       boundary = null or else boundary /= required.boundary or else
       (if required.reveal.require_geometry then caret_line_index_locked (self) = 0
        else self.input_document_revision /= required.document_revision)
    then
      return False;
    end if;
    boundary.all.capture_theme_locked (theme, theme_revision);
    boundary.all.capture_scales_locked (scales);
    return theme_revision = required.theme_revision and then
      scales.text_scale_factor = required.text_scale and then
      self.published_text_scale_factor = required.text_scale;
  end caret_reveal_origin_is_current_locked;

  procedure place_caret_at_owned
    (self              : in out Object;
     x                 : Guiyom.Coord;
     y                 : Guiyom.Coord;
     key               : Guiyom.Events.Standard_Key;
     issued_generation : Generation;
     issue_generation  : Boolean;
     result            : out Viewport_Status;
     expected_authority : Caret_Input_Authority;
     owner : not null access Staging_Owner;
     resolved : access Resolved_Caret_Move := null;
     origin : Viewport_Stage_Requirements := NO_VIEWPORT_STAGE_REQUIREMENTS;
     pointer_request : Boolean := False;
     publication : access Viewport_Stage_Requirements := null;
     budget : access Placement_Budget := null)
  is
    Abort_Caret : exception;
    local_budget : aliased Placement_Budget;
    active_budget : constant access Placement_Budget :=
      (if budget = null then local_budget'Access else budget);

    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    retained : Boolean := False;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;

    work_hold : Guiyom.Text_Document.Hold renames owner.document;
    document_status : Guiyom.Text_Document.Status :=
      Guiyom.Text_Document.Invalid_State;
    expected_revision : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;

    factory : Guiyom.Text_Layout_Factory.Factory_Access renames owner.factory;
    provider : Guiyom.Text_Layout_Provider.Provider_Access renames owner.provider;
    provider_acquired : Boolean renames owner.provider_acquired;
    capabilities : Guiyom.Text_Layout_Provider.Capabilities;
    factory_status : Clair.Status.Code := Clair.Status.OK;

    captured_factory_generation : Generation := NO_GENERATION;
    captured_theme_generation   : Generation := NO_GENERATION;
    captured_request_generation : Generation := NO_GENERATION;
    captured_published_generation : Generation := NO_GENERATION;
    captured_caret_request_generation : Generation := NO_GENERATION;
    captured_viewport_width : Guiyom.Extent := 0;
    captured_horizontal_residual : Guiyom.Extent := 0;
    captured_complete_rows : Boolean := False;
    needs_visual_goal_handoff : Boolean := False;
    candidate_horizontal_residual : Guiyom.Extent := 0;
    captured_viewport_height : Guiyom.Extent := 0;
    captured_theme : Guiyom.Theme.Definition;
    captured_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    captured_scales : Guiyom.Scale_Set;
    captured_font   : Guiyom.Fonts.Description;
    captured_theme_boundary : Guiyom.Widget.Widget_Access := null;

    selected_index : Positive := 1;
    selected_line  : Viewport_Line_State;
    current_line_index : Natural := 0;
    captured_caret : Caret_State;
    captured_vertical_x : Guiyom.Coord := 0;
    captured_authority : Caret_Input_Authority;
    keyboard_noop  : Boolean := False;
    keyboard_cross_line : Boolean := False;
    local_y        : Guiyom.Coord := 0;
    pause_staging  : Boolean := False;
    owns_staging_pause : Boolean := False;

    staged_text : UString.Unbounded_String;
    actual_end  : Guiyom.Text_Document.Offset := 0;
    candidate_layout : Guiyom.Text_Layout.Layout_Access renames owner.layout;
    candidate_hit : Guiyom.Text_Layout.Text_Hit;
    candidate_byte_offset : Natural := 0;
    candidate_position : Guiyom.Text_Document.Offset := 0;
    candidate_x : Guiyom.Coord := 0;
    local_x : Guiyom.Coord := 0;
    candidate_extents : Guiyom.Text_Layout.Extents;

    cleanup_failed : Boolean := False;
    cleanup_attempted : Boolean := False;
    first_cleanup_failure : Ada.Exceptions.Exception_Occurrence;

    procedure remember_cleanup_failure
      (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not cleanup_failed then
        Ada.Exceptions.Save_Occurrence (first_cleanup_failure, failure);
        Ada.Exceptions.Save_Occurrence (owner.cleanup_failure, failure);
        owner.cleanup_failure_recorded := True;
        cleanup_failed := True;
      end if;
    end remember_cleanup_failure;

    procedure abort_with (status : Viewport_Status) is
    begin
      result := status;
      raise Abort_Caret;
    end abort_with;

    procedure destroy_candidate_layout is
    begin
      destroy_staging_layout (owner.all);
    end destroy_candidate_layout;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      begin
        destroy_candidate_layout;
      exception
        when failure : others =>
          remember_cleanup_failure (failure);
      end;

      if Guiyom.Text_Document.is_active (work_hold) then
        begin
          Guiyom.Text_Document.release (work_hold);
        exception
          when failure : others =>
            remember_cleanup_failure (failure);
        end;
      end if;

      begin
        release_staging_provider (owner.all);
      exception
        when failure : others => remember_cleanup_failure (failure);
      end;

      if retained then
        if owns_staging_pause then
          self.caret_staging_paused_for_test := False;
          owns_staging_pause := False;
        end if;
        retained := False;
        begin
          Guiyom.Widget.release_live (widget);
        exception
          when failure : others => remember_cleanup_failure (failure);
        end;
      end if;
      if cleanup_failed then owner.uncertain := True; end if;
    end cleanup;

    procedure raise_cleanup_failure_if_any is
    begin
      if cleanup_failed then
        Ada.Exceptions.Reraise_Occurrence (first_cleanup_failure);
      end if;
    end raise_cleanup_failure_if_any;

    procedure select_committed_line_locked is
      bottom : Guiyom.Coord;
      row : Positive := 1;
      row_x : Guiyom.Coord;
    begin
      if not segment_x_is_representable (x, self.horizontal_residual) then
        abort_with (Invalid_Range);
      end if;
      row_x := segment_x (x, self.horizontal_residual);
      if y >= self.published_lines(1).y then
        loop
          bottom := line_bottom (self.published_lines(row));
          exit when y < bottom or else
            editor_row_last (self, row) = self.published_line_count;
          row := editor_row_last (self, row) + 1;
        end loop;
      end if;

      selected_index := editor_cell_at_x_locked (self, row, row_x);
      selected_line := self.published_lines(selected_index);
      bottom := line_bottom (selected_line);
      if y <= selected_line.y then
        local_y := 0;
      elsif y >= bottom then
        local_y := Guiyom.Coord (selected_line.height - 1);
      else
        local_y := y - selected_line.y;
      end if;
    end select_committed_line_locked;

    procedure select_keyboard_line_locked is
      previous_line : Viewport_Line_State;
      next_line : Viewport_Line_State;
      row_edge : Positive;
    begin
      captured_caret := self.caret;
      current_line_index := 0;

      if not captured_caret.valid or else
         captured_caret.published_generation /= self.published_generation or else
         captured_caret.document_revision /= self.published_document_revision
      then
        return;
      end if;
      current_line_index := caret_line_index_locked (self);
      if current_line_index = 0 then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: committed caret has no published line";
      end if;
      selected_index := Positive(current_line_index);
      selected_line := self.published_lines(selected_index);

      case key is
        when Guiyom.Events.Standard_Left =>
          if captured_caret.position > selected_line.segment_start then
            null;
          elsif current_line_index > 1 then
            previous_line := self.published_lines(current_line_index - 1);
            if previous_line.line_start = selected_line.line_start and then
               previous_line.segment_end = selected_line.segment_start
            then
              selected_index := Positive(current_line_index - 1);
              selected_line := previous_line;
            elsif previous_line.segment_end < Guiyom.Text_Document.Offset'Last and then
                  previous_line.segment_end + 1 = selected_line.line_start
            then
              selected_index := Positive(current_line_index - 1);
              selected_line := previous_line;
              keyboard_cross_line := True;
            else
              keyboard_noop := True;
            end if;
          else
            keyboard_noop := True;
          end if;
        when Guiyom.Events.Standard_Right =>
          if captured_caret.position < selected_line.segment_end then
            null;
          elsif current_line_index < self.published_line_count then
            next_line := self.published_lines(current_line_index + 1);
            if next_line.line_start = selected_line.line_start and then
               next_line.segment_start = selected_line.segment_end
            then
              selected_index := Positive(current_line_index + 1);
              selected_line := next_line;
            elsif selected_line.segment_end < Guiyom.Text_Document.Offset'Last and then
                  selected_line.segment_end + 1 = next_line.line_start
            then
              selected_index := Positive(current_line_index + 1);
              selected_line := next_line;
              keyboard_cross_line := True;
            else
              keyboard_noop := True;
            end if;
          else
            keyboard_noop := True;
          end if;
        when Guiyom.Events.Standard_Up =>
          row_edge := editor_row_first (self, Positive(current_line_index));
          if row_edge > 1 then
            selected_index := row_edge - 1;
            selected_line := self.published_lines(selected_index);
          else
            keyboard_noop := True;
          end if;
        when Guiyom.Events.Standard_Down =>
          row_edge := editor_row_last (self, Positive(current_line_index));
          if row_edge < self.published_line_count then
            selected_index := row_edge + 1;
            selected_line := self.published_lines(selected_index);
          else
            keyboard_noop := True;
          end if;
        when others =>
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: unsupported keyboard caret request";
      end case;
    end select_keyboard_line_locked;

  begin
    result := Not_Ready;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      result := Closed;
      return;
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup;
      raise_cleanup_failure_if_any;
      result := Closed;
      return;
    end if;

    begin
      captured_authority := capture_caret_authority_locked (self);
      if not pointer_request_current_locked (self, issued_generation, pointer_request) or else
         (expected_authority.captured and then expected_authority /= captured_authority) or else
         (not issue_generation and then issued_generation <= self.caret_retired_generation) or else
         ((resolved /= null or else origin.require_published_provenance) and then
          not caret_reveal_origin_is_current_locked (self, origin, token.target))
      then
        result := Stale;
      elsif not committed_viewport_is_compatible_locked (self) then
        result := Not_Ready;
      else
        if key = Guiyom.Events.No_Standard_Key then
          select_committed_line_locked;
        else
          select_keyboard_line_locked;
        end if;

        if key /= Guiyom.Events.No_Standard_Key and then
           not captured_caret.valid
        then
          result := Not_Ready;
        elsif keyboard_noop then
          result := Presented;
        elsif issue_generation and then
              self.caret_issue_generation = Generation'Last
        then
          result := Limit_Exceeded;
        elsif not issue_generation and then
              (issued_generation = NO_GENERATION or else
               self.caret_request_generation /= issued_generation)
        then
          result := Stale;
        else
          if issue_generation then
            self.caret_issue_generation := self.caret_issue_generation + 1;
            self.caret_request_generation := self.caret_issue_generation;
            captured_caret_request_generation := self.caret_request_generation;
          else
            captured_caret_request_generation := issued_generation;
          end if;
          captured_request_generation := self.request_generation;
          captured_published_generation := self.published_generation;
          captured_factory_generation := self.factory_generation;
          captured_theme_generation := self.theme_generation;
          captured_viewport_width := self.viewport_width;
          captured_horizontal_residual := self.horizontal_residual;
          captured_complete_rows := self.complete_rows;
          candidate_horizontal_residual := self.horizontal_residual;
          captured_viewport_height := self.viewport_height;
          expected_revision := self.published_document_revision;
          factory := self.layout_factory;
          pause_staging := self.pause_caret_staging_for_test;

          captured_theme_boundary := token.target;
          if captured_theme_boundary = null then
            raise Program_Error with
              "Guiyom.Widget.Text_Editor: caret staging has no LCBS boundary";
          end if;
          captured_theme_boundary.all.capture_theme_locked
            (captured_theme, captured_theme_revision);
          captured_theme_boundary.all.capture_scales_locked (captured_scales);
          captured_vertical_x := segment_x (captured_caret.x, captured_horizontal_residual);
          if (key = Guiyom.Events.Standard_Up or else key = Guiyom.Events.Standard_Down) and then
             vertical_goal_is_current_locked
               (self, captured_theme_boundary, captured_theme_revision, captured_scales.text_scale_factor)
          then
            captured_vertical_x := self.vertical_goal.x;
          end if;
          if key = Guiyom.Events.Standard_Up or else key = Guiyom.Events.Standard_Down then
            selected_index := editor_cell_at_x_locked
              (self, selected_index, captured_vertical_x);
            selected_line := self.published_lines(selected_index);
            needs_visual_goal_handoff := not captured_complete_rows and then
              not selected_line.row_end and then
              (selected_line.width = 0 or else
               (captured_vertical_x >= selected_line.x and then
                captured_vertical_x - selected_line.x >= selected_line.width));
          end if;
          if self.published_text_scale_factor /=
               captured_scales.text_scale_factor
          then
            result := Stale;
          else
            captured_font := Guiyom.Fonts.scale_description
              (captured_theme.typography.default_font,
               captured_scales.text_scale_factor);

            provider := Guiyom.Text_Layout_Provider.Provider_Access(factory);
            factory_status := provider.acquire;
            if factory_status = Clair.Status.OK then
              provider_acquired := True;
              Guiyom.Text_Document.acquire_hold
                (self.document_hold, work_hold, document_status);
              if document_status = Guiyom.Text_Document.Success then
                result := Presented;
              else
                result := map_document_failure (document_status);
              end if;
            elsif factory_status = Clair.Status.OUT_OF_MEMORY then
              result := Resource_Limited;
            elsif factory_status = Clair.Status.INVALID_STATE then
              result := Not_Ready;
            else
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: caret provider acquire failed";
            end if;
          end if;
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if keyboard_noop and then result = Presented then
      cleanup;
      raise_cleanup_failure_if_any;
      return;
    elsif result /= Presented then
      abort_with (result);
    end if;

    if pause_staging then
      owns_staging_pause := True;
      self.caret_staging_paused_for_test := True;
      while self.pause_caret_staging_for_test loop
        delay 0.001;
      end loop;
      self.caret_staging_paused_for_test := False;
      owns_staging_pause := False;
    end if;

    if Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      abort_with (Stale);
    end if;

    if key = Guiyom.Events.No_Standard_Key and then
       not segment_x_is_representable (x, captured_horizontal_residual)
    then
      abort_with (Invalid_Range);
    end if;

    capabilities := provider.get_capabilities;
    if not capabilities.supports_hit_testing or else
       not capabilities.supports_range_geometry
    then
      abort_with (Unsupported);
    end if;

    if needs_visual_goal_handoff and then resolved = null then
      abort_with (Unsupported);
    end if;
    if not needs_visual_goal_handoff then
      stage_segment_text
        (work_hold,
         expected_revision,
         selected_line.segment_start,
         selected_line.segment_end,
         staged_text,
         actual_end,
         result, active_budget.read_bytes'Access);
      if result /= Presented then
        abort_with (result);
      elsif actual_end /= selected_line.segment_end then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: caret segment no longer matches publication";
      end if;

      if active_budget.layouts = 0 then abort_with (Resource_Limited); end if;
      active_budget.layouts := active_budget.layouts - 1;
      factory_status := factory.create_layout (candidate_layout);
      if factory_status = Clair.Status.OUT_OF_MEMORY then
        abort_with (Resource_Limited);
      elsif factory_status /= Clair.Status.OK or else candidate_layout = null then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: caret layout creation failed";
      end if;

      candidate_layout.set_text (UString.To_String (staged_text));
      candidate_layout.set_font_description (captured_font);
      candidate_layout.set_text_color
        (captured_theme.palette.Text);
      candidate_layout.set_wrap_mode (Guiyom.Text_Layout.None);
      candidate_layout.set_max_width (-1);
      candidate_extents := candidate_layout.get_extents;
      if candidate_extents.width < 0 or else candidate_extents.height <= 0 then
        raise Program_Error with "Text Editor: invalid interaction paragraph extents";
      end if;
      -- Later paragraphs are top-aligned and may be shorter than row height.
      local_y := Guiyom.Coord'Min (local_y, candidate_extents.height - 1);

      if key = Guiyom.Events.Standard_Left or else
         key = Guiyom.Events.Standard_Right
      then
        declare
          text_length : constant Natural := UString.Length (staged_text);
          local_position : Natural;
        begin
          if keyboard_cross_line then
            candidate_byte_offset :=
              (if key = Guiyom.Events.Standard_Left then text_length else 0);
          else
            if captured_caret.position < selected_line.segment_start or else
               captured_caret.position > selected_line.segment_end or else
               captured_caret.position - selected_line.segment_start >
                 Guiyom.Text_Document.Offset(Natural'Last)
            then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: keyboard caret position is out of segment";
            end if;

            local_position := Natural
              (captured_caret.position - selected_line.segment_start);
            if local_position > text_length then
              raise Program_Error with
                "Guiyom.Widget.Text_Editor: keyboard caret offset exceeds staged text";
            end if;

            if key = Guiyom.Events.Standard_Left then
              candidate_byte_offset :=
                UTF8_Storage.previous_offset (staged_text, local_position);
            else
              candidate_byte_offset :=
                UTF8_Storage.next_offset (staged_text, local_position);
            end if;
          end if;

          candidate_hit :=
            (position => exact_utf16_offset (staged_text, candidate_byte_offset),
             affinity =>
               (if text_length /= 0 and then candidate_byte_offset = text_length
                then Guiyom.Text_Layout.Upstream
                else Guiyom.Text_Layout.Downstream));
        end;
      else
        local_x :=
          (if key = Guiyom.Events.Standard_Up or else key = Guiyom.Events.Standard_Down
           then captured_vertical_x else segment_x (x, captured_horizontal_residual));
        if selected_line.x < 0 then
          raise Program_Error with "Text Editor: negative source-order cell origin";
        elsif not viewport_x_is_representable (local_x, Guiyom.Extent(selected_line.x)) then
          abort_with (Invalid_Range);
        end if;
        local_x := viewport_x (local_x, Guiyom.Extent(selected_line.x));
        candidate_hit := candidate_layout.get_text_position_at_coordinate
          (local_x,
           (if key = Guiyom.Events.Standard_Up or else
               key = Guiyom.Events.Standard_Down
            then 0 else local_y));
        candidate_byte_offset := byte_offset_from_hit (staged_text, candidate_hit);
      end if;

      if Guiyom.Text_Document.Offset (candidate_byte_offset) >
           Guiyom.Text_Document.Offset'Last - selected_line.segment_start
      then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: caret document position overflow";
      end if;
      candidate_position :=
        selected_line.segment_start +
        Guiyom.Text_Document.Offset (candidate_byte_offset);
      if captured_complete_rows then
        if candidate_byte_offset = 0 and then
           selected_line.segment_start /= selected_line.line_start
        then
          candidate_hit.affinity := Guiyom.Text_Layout.Downstream;
        elsif candidate_byte_offset = UString.Length (staged_text) and then
              not selected_line.row_end
        then
          candidate_hit.affinity := Guiyom.Text_Layout.Upstream;
        end if;
      end if;
      candidate_x := caret_x_for_layout
        (candidate_layout,
         staged_text,
         candidate_byte_offset,
         candidate_hit.affinity);
      if selected_line.x < 0 then
        raise Program_Error with "Text Editor: negative source-order cell origin";
      elsif not segment_x_is_representable (candidate_x, Guiyom.Extent(selected_line.x)) then
        abort_with (Invalid_Range);
      end if;
      candidate_x := segment_x (candidate_x, Guiyom.Extent(selected_line.x));

      if key /= Guiyom.Events.No_Standard_Key then
        reveal_horizontal_residual
          (candidate_x, captured_viewport_width, captured_horizontal_residual,
           candidate_horizontal_residual, result);
        if result /= Presented then abort_with (result); end if;
      end if;
      if not viewport_x_is_representable (candidate_x, candidate_horizontal_residual) then
        abort_with (Invalid_Range);
      end if;

      -- A temporary interaction Layout never crosses back into Widget LCBS.
      destroy_candidate_layout;

    end if;

    if Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      abort_with (Stale);
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      abort_with (Closed);
    end if;

    begin
      declare
        current_theme : Guiyom.Theme.Definition;
        current_theme_revision : Guiyom.Theme.Revision;
        current_scales : Guiyom.Scale_Set;
        current_boundary : constant Guiyom.Widget.Widget_Access := token.target;
      begin
        if current_boundary = null then
          raise Program_Error with
            "Guiyom.Widget.Text_Editor: caret publish has no LCBS boundary";
        end if;
        current_boundary.all.capture_theme_locked
          (current_theme, current_theme_revision);
        current_boundary.all.capture_scales_locked (current_scales);

        if self.staging_faulted then
          raise Program_Error with "Text Editor: staging ownership is quarantined";
        elsif not pointer_request_current_locked (self, issued_generation, pointer_request) or else
           ((resolved /= null or else origin.require_published_provenance) and then
            not caret_reveal_origin_is_current_locked (self, origin, token.target)) or else
           captured_caret_request_generation <= self.caret_retired_generation or else
           capture_caret_authority_locked (self) /= captured_authority or else
           self.caret_request_generation /= captured_caret_request_generation or else
           self.request_generation /= captured_request_generation or else
           self.published_generation /= captured_published_generation or else
           self.factory_generation /= captured_factory_generation or else
           self.theme_generation /= captured_theme_generation or else
           self.viewport_width /= captured_viewport_width or else
           self.horizontal_residual /= captured_horizontal_residual or else
           self.complete_rows /= captured_complete_rows or else
           self.viewport_height /= captured_viewport_height or else
           self.published_viewport_width /= captured_viewport_width or else
           self.published_viewport_height /= captured_viewport_height or else
           self.published_document_revision /= expected_revision or else
           self.layout_factory /= factory or else
           current_boundary /= captured_theme_boundary or else
           current_theme_revision /= captured_theme_revision or else
           current_scales.text_scale_factor /=
             captured_scales.text_scale_factor or else
           self.published_text_scale_factor /=
             captured_scales.text_scale_factor or else
           (key /= Guiyom.Events.No_Standard_Key and then
            (not self.caret.valid or else
             self.caret.request_generation /= captured_caret.request_generation or else
             self.caret.position /= captured_caret.position or else
             self.caret.affinity /= captured_caret.affinity or else
             self.caret.x /= captured_caret.x or else
             self.caret.y /= captured_caret.y)) or else
           selected_index > self.published_line_count or else
           self.published_lines (selected_index) /= selected_line or else
           Guiyom.Render_Resources.length (self.paragraph_resources) /=
             self.published_line_count or else
           Guiyom.Text_Document.current_revision (work_hold) /= expected_revision
        then
          result := Stale;
        elsif resolved /= null and then
              (needs_visual_goal_handoff or else
               origin.reveal.extend_selection or else
               candidate_horizontal_residual /= captured_horizontal_residual or else
               (key /= Guiyom.Events.No_Standard_Key and then
                captured_complete_rows and then captured_horizontal_residual = 0))
        then
          resolved.all :=
            (valid => True,
             first_line_start => self.published_first_line_start,
             vertical_residual => self.published_vertical_residual,
             requirements => origin);
          resolved.requirements.reveal :=
            (enabled => True,
             require_geometry => origin.reveal.require_geometry,
             pointer_request => origin.reveal.pointer_request,
             horizontal_reveal => key /= Guiyom.Events.No_Standard_Key,
             request_id => captured_caret_request_generation,
             authority => captured_authority, goal_x => captured_vertical_x,
             point_x => 0, point_y => 0,
             mode => (if needs_visual_goal_handoff then Reveal_Visual_Goal
                      else Reveal_Exact_Offset),
             target_offset => candidate_position,
             extend_selection => origin.reveal.extend_selection, target_line_known => True,
             target_line_start => selected_line.line_start,
             affinity_known => not needs_visual_goal_handoff,
             target_affinity => (if needs_visual_goal_handoff then Guiyom.Text_Layout.Downstream
                                 else candidate_hit.affinity),
             retain_vertical_goal => key in Guiyom.Events.Standard_Up | Guiyom.Events.Standard_Down);
          result := Presented;
        else
          declare
            candidate_selection : constant Guiyom.Text_Input.Selection :=
              (anchor_offset => Guiyom.Text_Input.Offset(candidate_position),
               focus_offset  => Guiyom.Text_Input.Offset(candidate_position));
            selection_changes : constant Boolean :=
              candidate_selection /= current_input_selection (self);
          begin
            -- Capacity belongs to the same atomic publication as the semantic
            -- selection and its derived caret. Do not mutate either before a
            -- changed selection can receive its new authority revision.
            if selection_changes and then self.input_revision = Guiyom.Text_Input.Revision'Last then
              result := Limit_Exceeded;
            else
              self.caret :=
                (valid                => True,
                 position             => candidate_position,
                 affinity             => candidate_hit.affinity,
                 x                    => viewport_x (candidate_x, captured_horizontal_residual),
                 y                    => selected_line.y,
                 height               => selected_line.height,
                 color                => captured_theme.palette.Text,
                 request_generation   => captured_caret_request_generation,
                 published_generation => captured_published_generation,
                 document_revision    => expected_revision);
              self.input_selection := candidate_selection;
              if selection_changes then
                advance_input_revision (self);
              end if;
              if key = Guiyom.Events.Standard_Up or else key = Guiyom.Events.Standard_Down then
                self.vertical_goal :=
                  (valid => True, x => captured_vertical_x,
                   document_revision => expected_revision, input_revision => self.input_revision,
                   factory_generation => captured_factory_generation,
                   theme_generation => captured_theme_generation, theme_revision => captured_theme_revision,
                   text_scale => captured_scales.text_scale_factor, boundary => captured_theme_boundary);
              else
                self.vertical_goal := Vertical_Goal_State'(others => <>);
              end if;
              notify_cursor_rect_to_cim_locked (self);
              if publication /= null then
                publication.all := capture_caret_publication_locked
                  (self, captured_caret_request_generation, current_boundary,
                   current_theme_revision, current_scales.text_scale_factor,
                   pointer_request);
              end if;
              result := Presented;
            end if;
          end;
        end if;
      end;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if result = Presented and then (resolved = null or else not resolved.valid) then
      flush_cursor_rect_to_cim (self);
      self.repaint;
      request_current_input_window_async (self);
    end if;

    cleanup;
    raise_cleanup_failure_if_any;
  exception
    when Abort_Caret =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      cleanup;
      raise_cleanup_failure_if_any;
    when failure : Storage_Error =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      result := Resource_Limited;
      cleanup;
      if owner.uncertain then Ada.Exceptions.Reraise_Occurrence (failure); end if;
      raise_cleanup_failure_if_any;
    when failure : others =>
      if acquired then
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      cleanup;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end place_caret_at_owned;

  procedure place_caret_at_internal
    (self : in out Object; x, y : Guiyom.Coord; key : Guiyom.Events.Standard_Key;
     issued_generation : Generation; issue_generation : Boolean;
     result : out Viewport_Status; expected_authority : Caret_Input_Authority;
     resolved : access Resolved_Caret_Move := null;
     origin : Viewport_Stage_Requirements := NO_VIEWPORT_STAGE_REQUIREMENTS;
     pointer_request : Boolean := False;
     publication : access Viewport_Stage_Requirements := null;
     budget : access Placement_Budget := null)
  is
    owner : aliased Staging_Owner_Access := null;
  begin
    reserve_staging (self, owner'Access, result);
    if result /= Presented then return; end if;
    begin
      place_caret_at_owned
        (self, x, y, key, issued_generation, issue_generation, result, expected_authority, owner, resolved, origin, pointer_request, publication, budget);
    exception
      when failure : others =>
        begin
          Ada.Exceptions.Save_Occurrence (owner.primary_failure, failure);
          finish_staging (self, owner'Access);
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    finish_staging (self, owner'Access);
  end place_caret_at_internal;


  procedure place_caret_at
    (self   : in out Object;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord;
     result : out Viewport_Status) is
  begin
    place_caret_at_internal
      (self,
       x,
       y,
       Guiyom.Events.No_Standard_Key,
       NO_GENERATION,
       True,
       result,
       NO_CARET_AUTHORITY);
  end place_caret_at;

  function complete_utf8_prefix_length
    (data : UString.Unbounded_String) return Natural
  is
    length_value : constant Natural := UString.Length (data);
    position     : Natural := length_value;
    continuation_count : Natural := 0;
    lead_value   : Natural;
    expected     : Natural := 1;
  begin
    if length_value = 0 then
      return 0;
    end if;

    while position > 0 loop
      declare
        value : constant Natural :=
          Character'Pos (UString.Element (data, Positive (position)));
      begin
        exit when value < 16#80# or else value > 16#BF#;
      end;
      continuation_count := continuation_count + 1;
      if continuation_count = 4 then
        return length_value;
      end if;
      position := position - 1;
    end loop;

    if position = 0 then
      return length_value;
    end if;

    lead_value :=
      Character'Pos (UString.Element (data, Positive (position)));
    if lead_value < 16#80# then
      expected := 1;
    elsif lead_value in 16#C2# .. 16#DF# then
      expected := 2;
    elsif lead_value in 16#E0# .. 16#EF# then
      expected := 3;
    elsif lead_value in 16#F0# .. 16#F4# then
      expected := 4;
    else
      return length_value;
    end if;

    if expected > continuation_count + 1 then
      return position - 1;
    end if;
    return length_value;
  end complete_utf8_prefix_length;

  procedure stage_input_window
    (self               : in out Object;
     selection          : Guiyom.Text_Input.Selection;
     request_generation : Generation;
     result             : out Viewport_Status)
  is
    work_hold          : Guiyom.Text_Document.Hold;
    document_status    : Guiyom.Text_Document.Status;
    expected_revision  : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    observed_revision  : Guiyom.Text_Document.Revision :=
      Guiyom.Text_Document.NO_REVISION;
    document_extent    : Guiyom.Text_Document.Offset := 0;
    preferred_start    : Guiyom.Text_Document.Offset := 0;
    fallback_start     : Guiyom.Text_Document.Offset := 0;
    candidate_start    : Guiyom.Text_Document.Offset := 0;
    candidate_end      : Guiyom.Text_Document.Offset := 0;
    candidate_text     : UString.Unbounded_String;
    token              : Guiyom.Widget.Lock_Token;
    acquired           : Boolean := False;
    pause_staging      : Boolean := False;
    boundary           : Boolean := False;

    procedure cleanup is
    begin
      Guiyom.Text_Document.release (work_hold);
    end cleanup;

    procedure observe_boundary
      (position    : Guiyom.Text_Document.Offset;
       is_boundary : out Boolean;
       status      : out Viewport_Status)
    is
    begin
      Guiyom.Text_Document.validate_scalar_boundary
        (work_hold,
         position,
         is_boundary,
         observed_revision,
         document_status);
      if document_status /= Guiyom.Text_Document.Success then
        status := map_document_failure (document_status);
      elsif observed_revision /= expected_revision then
        status := Stale;
      else
        status := Presented;
      end if;
    end observe_boundary;

    procedure choose_preferred_start
      (start  : out Guiyom.Text_Document.Offset;
       status : out Viewport_Status)
    is
      nominal : Guiyom.Text_Document.Offset;
      probe   : Guiyom.Text_Document.Offset;
    begin
      start := selection.focus_offset;
      if selection.focus_offset > INPUT_WINDOW_PREFERRED_BEFORE_BYTES then
        nominal :=
          selection.focus_offset - INPUT_WINDOW_PREFERRED_BEFORE_BYTES;
      else
        nominal := 0;
      end if;

      for step_index in 0 .. 3 loop
        probe := nominal + Guiyom.Text_Document.Offset (step_index);
        exit when probe > selection.focus_offset;
        observe_boundary (probe, boundary, status);
        if status /= Presented then
          return;
        elsif boundary then
          start := probe;
          return;
        end if;
      end loop;

      start := selection.focus_offset;
      status := Presented;
    end choose_preferred_start;

    procedure choose_fallback_start
      (start  : out Guiyom.Text_Document.Offset;
       status : out Viewport_Status)
    is
      probe : Guiyom.Text_Document.Offset;
    begin
      if selection.focus_offset = 0 then
        start := 0;
        status := Presented;
        return;
      end if;

      for step_index in 1 .. 4 loop
        exit when Guiyom.Text_Document.Offset(step_index) >
          selection.focus_offset;
        probe := selection.focus_offset -
          Guiyom.Text_Document.Offset(step_index);
        observe_boundary (probe, boundary, status);
        if status /= Presented then
          return;
        elsif boundary then
          start := probe;
          return;
        end if;
      end loop;

      status := Invalid_UTF8;
    end choose_fallback_start;

    procedure read_candidate
      (start          : Guiyom.Text_Document.Offset;
       minimal_only   : Boolean;
       text           : out UString.Unbounded_String;
       end_offset     : out Guiyom.Text_Document.Offset;
       status         : out Viewport_Status)
    is
      request_bytes   : Guiyom.Text_Document.Offset;
      next_offset     : Guiyom.Text_Document.Offset;
      complete        : Boolean;
      prefix_length   : Natural;
      original_length : Natural;
    begin
      text := UString.Null_Unbounded_String;
      end_offset := start;
      if start > document_extent then
        status := Invalid_Range;
        return;
      end if;

      if minimal_only then
        request_bytes := selection.focus_offset - start;
      else
        request_bytes := selection.focus_offset - start;
        if document_extent - selection.focus_offset >
           INPUT_WINDOW_PREFERRED_AFTER_BYTES
        then
          request_bytes :=
            request_bytes + INPUT_WINDOW_PREFERRED_AFTER_BYTES;
        else
          request_bytes :=
            request_bytes + document_extent - selection.focus_offset;
        end if;

        if request_bytes > Guiyom.Text_Document.Offset
             (Guiyom.Text_Input.MAX_SNAPSHOT_TEXT_BYTES)
        then
          request_bytes := Guiyom.Text_Document.Offset
            (Guiyom.Text_Input.MAX_SNAPSHOT_TEXT_BYTES);
        end if;
      end if;

      if request_bytes = 0 then
        status := Presented;
        return;
      end if;

      Guiyom.Text_Document.read
        (work_hold,
         start,
         request_bytes,
         text,
         next_offset,
         observed_revision,
         complete,
         document_status);
      if document_status /= Guiyom.Text_Document.Success then
        status := map_document_failure (document_status);
        return;
      elsif observed_revision /= expected_revision then
        status := Stale;
        return;
      end if;

      original_length := UString.Length (text);
      prefix_length := complete_utf8_prefix_length (text);
      if prefix_length < original_length then
        UString.Delete (text, prefix_length + 1, original_length);
      end if;

      if Clair.Unicode.UTF8.validate (UString.To_String (text)) /=
         Clair.Status.OK
      then
        status := Invalid_UTF8;
        return;
      end if;

      end_offset :=
        start + Guiyom.Text_Document.Offset (UString.Length (text));
      if end_offset > next_offset or else end_offset > document_extent then
        raise Program_Error with
          "Guiyom.Widget.Text_Editor: input window read mapping is inconsistent";
      elsif end_offset < selection.focus_offset then
        status := Pending;
      else
        status := Presented;
      end if;
    end read_candidate;

    procedure publish_candidate is
    begin
      Guiyom.Widget.try_acquire (self, token, acquired);
      if not acquired then
        result := Closed;
        return;
      end if;

      begin
        if self.input_window_request_generation /= request_generation or else
           Guiyom.Text_Document.current_revision (work_hold) /=
             expected_revision
        then
          result := Stale;
        elsif selection = self.input_selection and then
              self.input_document_revision /= expected_revision
        then
          -- A fresh semantic window may be the first observation of an
          -- external document mutation. Rebinding document authority must
          -- invalidate every snapshot issued for the previous document
          -- revision; never reuse the same input revision across that change.
          if expected_revision < self.input_document_revision then
            result := Stale;
          elsif self.input_revision = Guiyom.Text_Input.Revision'Last then
            result := Limit_Exceeded;
          else
            advance_input_revision (self);
            self.input_document_revision := expected_revision;
            self.input_window :=
              (valid              => True,
               text               => candidate_text,
               text_start         => candidate_start,
               document_extent    => document_extent,
               selection          => selection,
               document_revision  => expected_revision,
               request_generation => request_generation);
            result := Presented;
          end if;
        else
          self.input_window :=
            (valid              => True,
             text               => candidate_text,
             text_start         => candidate_start,
             document_extent    => document_extent,
             selection          => selection,
             document_revision  => expected_revision,
             request_generation => request_generation);
          result := Presented;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
    end publish_candidate;
  begin
    result := Not_Ready;
    if request_generation = NO_GENERATION then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: input window has no request generation";
    end if;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      result := Closed;
      return;
    end if;
    begin
      if self.input_window_request_generation /= request_generation then
        result := Stale;
      else
        pause_staging := self.pause_input_window_staging_for_test;
        Guiyom.Text_Document.acquire_hold
          (self.document_hold, work_hold, document_status);
        if document_status = Guiyom.Text_Document.Success then
          result := Presented;
        else
          result := map_document_failure (document_status);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if result /= Presented then
      cleanup;
      return;
    end if;

    expected_revision := Guiyom.Text_Document.current_revision (work_hold);
    document_extent := Guiyom.Text_Document.extent (work_hold);
    if Guiyom.Text_Document.current_revision (work_hold) /= expected_revision then
      result := Stale;
      cleanup;
      return;
    elsif selection.anchor_offset > document_extent or else
          selection.focus_offset > document_extent
    then
      result := Invalid_Range;
      cleanup;
      return;
    end if;

    observe_boundary (selection.focus_offset, boundary, result);
    if result /= Presented then
      cleanup;
      return;
    elsif not boundary then
      result := Invalid_Range;
      cleanup;
      return;
    end if;

    if selection.anchor_offset /= selection.focus_offset then
      observe_boundary (selection.anchor_offset, boundary, result);
      if result /= Presented then
        cleanup;
        return;
      elsif not boundary then
        result := Invalid_Range;
        cleanup;
        return;
      end if;
    end if;

    choose_preferred_start (preferred_start, result);
    if result = Presented then
      read_candidate
        (preferred_start,
         False,
         candidate_text,
         candidate_end,
         result);
    end if;

    if result = Pending or else result = Invalid_UTF8 then
      choose_fallback_start (fallback_start, result);
      if result = Presented then
        read_candidate
          (fallback_start,
           True,
           candidate_text,
           candidate_end,
           result);
        candidate_start := fallback_start;
      end if;
    elsif result = Presented then
      candidate_start := preferred_start;
    end if;

    if result /= Presented then
      cleanup;
      return;
    elsif candidate_end < selection.focus_offset or else
          Guiyom.Text_Document.Offset (UString.Length (candidate_text)) >
            Guiyom.Text_Document.Offset
              (Guiyom.Text_Input.MAX_SNAPSHOT_TEXT_BYTES)
    then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: invalid bounded input window candidate";
    end if;

    if pause_staging then
      self.input_window_staging_paused_for_test := True;
      while self.pause_input_window_staging_for_test loop
        delay 0.001;
      end loop;
      self.input_window_staging_paused_for_test := False;
    end if;

    publish_candidate;
    cleanup;
  exception
    when Storage_Error =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      self.input_window_staging_paused_for_test := False;
      result := Resource_Limited;
      cleanup;
    when others =>
      if acquired then
        begin
          Guiyom.Widget.release (token);
        exception
          when others =>
            null;
        end;
      end if;
      self.input_window_staging_paused_for_test := False;
      cleanup;
      raise;
  end stage_input_window;

  overriding procedure cancel_blocking_continuation (self : in out Viewport_Restage_Work) is
    owner : Text_Editor_Access;
    transition_revision : constant Guiyom.Text_Input.Revision :=
      self.seed.input_revision;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not self.cleanup_uncertain then
        self.cleanup_uncertain := True;
        if not self.settled_failure then
          begin
            Ada.Exceptions.Save_Occurrence(self.cleanup_failure, failure);
            self.cleanup_failure_recorded := True;
          exception when others => null; end;
        end if;
      end if;
    end remember;
    procedure raise_cleanup_failure is
    begin
      if self.cleanup_failure_recorded then
        Ada.Exceptions.Reraise_Occurrence(self.cleanup_failure);
      end if;
      raise Program_Error with "Text Editor: restage cleanup ownership is uncertain";
    end raise_cleanup_failure;
  begin
    if self.cleanup_uncertain then
      -- Session retains this exact allocation. Never retry an uncertain release.
      raise_cleanup_failure;
    end if;
    if self.owner /= null then
      begin
        -- Session may cancel an admitted replacement before run_blocking.  A
        -- successful publication has already cleared this exact revision, so
        -- the same settlement is a no-op on the normal completion path.
        revoke_transition_presentation
          (self.owner.all, transition_revision, self.stage_boundary_settled);
      exception
        when failure : others =>
          remember (failure);
      end;
    end if;

    begin
      if self.owner /= null then
        release_viewport_restage_seed
          (self.owner.all, self.seed, self.stage_boundary_settled'Access);
      elsif self.seed.stage /= null or else self.seed.composition /= null then
        raise Program_Error with "Text Editor: seed cleanup lost its Editor";
      end if;
    exception
      when failure : others =>
        if not self.stage_boundary_settled or else self.seed.stage /= null then
          remember (failure);
          if not self.stage_boundary_settled then raise_cleanup_failure; end if;
        else
          -- Completed transfer includes exact Editor-slot quarantine. The
          -- Session allocation no longer owns that composition or barrier.
          self.settled_failure := True;
          begin
            Ada.Exceptions.Save_Occurrence (self.cleanup_failure, failure);
            self.cleanup_failure_recorded := True;
          exception when others => null; end;
        end if;
    end;
    owner := self.owner;
    self.owner := null;
    if owner /= null then
      self.uncertain_owner := owner;
      begin
        Guiyom.Widget.release_live(Guiyom.Widget.Widget_Access(owner));
        self.uncertain_owner := null;
      exception
        when failure : others => remember(failure);
      end;
    end if;
    if self.cleanup_uncertain then
      raise_cleanup_failure;
    end if;
  end cancel_blocking_continuation;

  overriding procedure run_blocking (self : in out Viewport_Restage_Work) is
    result : Viewport_Status;
  begin
    if self.owner = null then
      raise Program_Error with "Text Editor: viewport restage work has no owner";
    end if;
    begin
      restage_viewport_from_seed
        (self.owner.all, self.seed, result,
         self.seed.stage);
    exception
      when failure : others =>
        -- One cancellation/settlement path revokes unsuccessful continuity and
        -- releases independent ownership without replacing the primary failure.
        note_restage_failure (self.seed, failure);
        begin
          self.cancel_blocking_continuation;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence(failure);
    end;
    self.cancel_blocking_continuation;
    if self.settled_failure then
      if self.cleanup_failure_recorded then
        Ada.Exceptions.Reraise_Occurrence(self.cleanup_failure);
      end if;
      raise Program_Error with "Text Editor: settled staging notification failed";
    end if;
  end run_blocking;

  function make_restage_cleanup_failure_for_test
    (self : in out Object) return Guiyom.Session_Internals.Blocking_Work_Item_Access
  is
    work : Viewport_Restage_Work_Access := new Viewport_Restage_Work;
    result : Viewport_Status;
  begin
    reserve_staging (self, work.seed.stage'Access, result);
    if result /= Presented then
      raise Program_Error with "restage cleanup fixture requires a stage";
    end if;
    if not Guiyom.Widget.retain_live(Guiyom.Widget.Widget_Access'(self'Unchecked_Access)) then
      Free_Viewport_Restage_Work(work);
      raise Program_Error with "restage cleanup fixture requires live Editor";
    end if;
    work.owner := self'Unchecked_Access;
    work.seed.composition := new Composition_State;
    work.seed.stage.composition := work.seed.composition;
    -- Deliberate fixture-only non-consuming release failure. The exact
    -- allocation is repaired only after the synchronous fixture has settled.
    work.seed.composition.reference_count := 0;
    return Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
  end make_restage_cleanup_failure_for_test;

  procedure release_restage_cleanup_failure_for_test
    (self : in out Object;
     item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     independent_cleanup : out Boolean)
  is
    work : Viewport_Restage_Work_Access := Viewport_Restage_Work_Access(item);
    composition : Composition_State_Access;
    owner : aliased Staging_Owner_Access := null;
    token : Guiyom.Widget.Lock_Token;
  begin
    independent_cleanup := work.settled_failure and then not work.cleanup_uncertain and then
      work.owner = null and then work.uncertain_owner = null and then
      work.seed.composition = null and then work.seed.stage = null;
    if not independent_cleanup then
      raise Program_Error with "restage cleanup fixture lost independent cleanup";
    end if;
    self.acquire (token);
    for slot of self.staging_slots loop
      if slot.occupied and then slot.quarantined and then
         slot.owner.composition_uncertain and then slot.owner.composition /= null
      then
        owner := slot.owner'Unchecked_Access;
      end if;
    end loop;
    Guiyom.Widget.release (token);
    if owner = null or else not owner.composition_uncertain then
      raise Program_Error with "restage cleanup fixture lost its stage";
    end if;
    composition := owner.composition;
    composition.reference_count := 1;
    Guiyom.Text_Input.Composition_Storage.release(composition);
    owner.composition := null;
    owner.composition_uncertain := False;
    owner.uncertain := False;
    finish_staging (self, owner'Access);
    self.acquire (token);
    self.staging_faulted := False;
    Guiyom.Widget.release (token);
    Free_Viewport_Restage_Work(work);
    item := null;
  end release_restage_cleanup_failure_for_test;

  procedure record_restage_owner_unavailable
    (self : in out Object; seed : in out Viewport_Restage_Seed)
  is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean;
  begin
    Guiyom.Widget.try_acquire (self, token, acquired);
    if acquired then
      if self.request_generation = seed.request_generation and then
         capture_caret_authority_locked (self) = seed.authority
      then
        self.restage_admission_status := Not_Ready;
      end if;
      seed.boundary_settled := False;
      Guiyom.Widget.release (token);
      seed.boundary_settled := True;
    end if;
  end record_restage_owner_unavailable;

  procedure offer_rejected_restage
    (self : in out Object;
     work : not null Viewport_Restage_Work_Access;
     lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease;
     parked, ready : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    previous : Viewport_Restage_Seed;
    previous_settlement_attempted : Boolean := False;
    appended, candidate_retained, capacity : Boolean := False;
    can_park : Boolean := True;
    adoption_result : Viewport_Status := Limit_Exceeded;
    node : constant Presentation.Selection_Restage_Node_Access :=
      self.pending_restage'Unchecked_Access;
    procedure release_boundary is
    begin
      acquired := False;
      work.seed.boundary_settled := False;
      previous.boundary_settled := False;
      Guiyom.Widget.release (token);
      work.seed.boundary_settled := True;
      previous.boundary_settled := True;
    end release_boundary;
    procedure settle_previous is
    begin
      if not previous_settlement_attempted then
        previous_settlement_attempted := True;
        begin
          release_viewport_restage_seed (self, previous);
        exception
          when others =>
            work.seed.boundary_settled :=
              work.seed.boundary_settled and then previous.boundary_settled;
            raise;
        end;
      end if;
    end settle_previous;
    procedure release_candidate is
    begin
      if candidate_retained and then work.seed.boundary_settled then
        candidate_retained := False;
        Guiyom.Widget.release_live (self'Unchecked_Access);
      end if;
    end release_candidate;
  begin
    parked := False;
    ready := False;
    if self.pause_restage_offer_for_test then
      self.restage_offer_paused_for_test := True;
      while self.pause_restage_offer_for_test loop delay 0.001; end loop;
      self.restage_offer_paused_for_test := False;
    end if;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then return; end if;
    self.restage_admission_status := Stale;
    -- Capture already owns every composition retain through seed.stage.
    if work.seed.composition /= null and then work.seed.stage = null then
      raise Program_Error with "Text Editor: rejected composition lost its stage";
    elsif token.target /= lease.object then
      self.restage_admission_status := Not_Ready;
    elsif restage_seed_is_current_locked (self, token, work.seed) then
      node.mutex.lock;
      begin
        if node.emitter_failed then
          raise Program_Error with "Text Editor: pending staging emitter is quarantined";
        end if;
        if node.state = Presentation.Empty or else
           (node.window = lease.object and then node.identity = lease.identity)
        then
          if work.seed.stage = null and then
             (self.pending_restage_seed.stage = null or else
              self.pending_restage_seed.composition /= null)
          then
            for slot of self.staging_slots loop
              capacity := capacity or else not slot.occupied;
            end loop;
            if capacity then
              candidate_retained := Guiyom.Widget.retain_live_locked
                (self'Unchecked_Access, token);
              can_park := candidate_retained;
              if candidate_retained then
                reserve_staging_locked (self, work.seed.stage, candidate_retained);
                resolve_restage_composition_locked
                  (self, token, work.seed, adoption_result);
                can_park := work.seed.valid;
              else
                work.seed.valid := False;
              end if;
            end if;
          end if;
        end if;
        if not can_park then
          -- Failed retain acquisition is not a slot-return readiness source.
          self.restage_admission_status := adoption_result;
        elsif node.state = Presentation.Empty then
          node.window := lease.object;
          node.identity := lease.identity;
          node.ready := work.seed.stage /= null;
          node.editor := Guiyom.Widget.Widget_Access(work.owner);
          node.state := Presentation.Queued;
          begin
            Presentation.append_selection_restage_locked
              (lease, token, node, appended);
          exception
            when others =>
              node.state := Presentation.Empty;
              node.window := null;
              node.session := null;
              node.ready := False;
              node.identity := Guiyom.NULL_WINDOW_IDENTITY;
              node.editor := null;
              node.next := null;
              raise;
          end;
          if appended then
            self.pending_restage_seed := work.seed;
            work.seed := (others => <>);
            work.owner := null;
            parked := True;
            self.restage_admission_status := Pending;
          else
            self.restage_admission_status := Not_Ready;
            node.state := Presentation.Empty;
            node.window := null;
            node.session := null;
            node.ready := False;
            node.identity := Guiyom.NULL_WINDOW_IDENTITY;
            node.editor := null;
          end if;
        elsif node.window = lease.object and then node.identity = lease.identity then
          -- Claimed keeps ownership until the callback takes the latest seed.
          previous := self.pending_restage_seed;
          self.pending_restage_seed := work.seed;
          work.seed := (others => <>);
          if self.pending_restage_seed.stage = null and then
             previous.composition = null
          then
            self.pending_restage_seed.stage := previous.stage;
            previous.stage := null;
            if self.pending_restage_seed.stage /= null then
              resolve_restage_composition_locked
                (self, token, self.pending_restage_seed, adoption_result);
            end if;
          end if;
          parked := True;
          self.restage_admission_status :=
            (if self.pending_restage_seed.valid then Pending else adoption_result);
          if node.state = Presentation.Queued then
            Presentation.set_selection_restage_ready_locked
              (lease, token, node, self.pending_restage_seed.stage /= null);
          end if;
        else
          self.restage_admission_status := Resource_Limited;
          -- The original Window keeps the occupied inline node after reparent.
        end if;
        ready := parked and then node.state = Presentation.Queued and then
          node.ready and then not node.emitter_active;
      exception
        when others => node.mutex.unlock; raise;
      end;
      node.mutex.unlock;
    end if;
    release_boundary;
    release_candidate;
    settle_previous;
  exception
    when failure : others =>
      note_restage_failure (work.seed, failure);
      note_restage_failure (previous, failure);
      if acquired then
        begin release_boundary; exception when others => null; end;
      end if;
      begin release_candidate; exception when others => null; end;
      begin settle_previous; exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end offer_rejected_restage;

  procedure resume_selection_presentation
    (widget : not null Guiyom.Widget.Widget_Access;
     window : not null Guiyom.Widget.Widget_Access;
     session : not null Guiyom.Session.Context_Access;
     lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary_settled : not null access Boolean;
     credit : not null access Boolean;
     cancelled : Boolean)
  is
    self : constant Text_Editor_Access := Text_Editor_Access(widget);
    node : constant Presentation.Selection_Restage_Node_Access :=
      self.pending_restage'Unchecked_Access;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    seed : Viewport_Restage_Seed;
    staging_faulted : Boolean := False;
    owned : Boolean := False;
    claim_attempted, requeued : Boolean := False;
    candidate_retained : Boolean := False;
    work : Viewport_Restage_Work_Access := null;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean := False;
    status : Clair.Status.Code;
    cleanup_boundary_settled : aliased Boolean := True;

    procedure release_boundary is
    begin
      acquired := False;
      cleanup_boundary_settled := False;
      boundary_settled.all := False;
      seed.boundary_settled := False;
      Guiyom.Widget.release (token);
      seed.boundary_settled := True;
      cleanup_boundary_settled := True;
      boundary_settled.all := True;
    end release_boundary;

    procedure take_claim (may_requeue : Boolean := False) is
      capacity, appended, validated : Boolean := False;
      adoption_result : Viewport_Status;
      procedure take_owned_locked is
      begin
        seed := self.pending_restage_seed;
        self.pending_restage_seed := (others => <>);
        owned := True;
        node.state := Presentation.Empty;
        node.editor := null;
        node.window := null;
        node.session := null;
        node.ready := False;
        node.identity := Guiyom.NULL_WINDOW_IDENTITY;
      end take_owned_locked;
    begin
      claim_attempted := True;
      node.mutex.lock;
      begin
        if node.state /= Presentation.Claimed or else node.editor /= widget or else
           node.window /= window
        then
          raise Program_Error with "Text Editor: claimed restage ownership changed";
        end if;
        if self.pending_restage_seed.composition /= null and then
           self.pending_restage_seed.stage = null
        then
          raise Program_Error with "Text Editor: claimed composition lost its stage";
        end if;
        validated := True;
        if may_requeue and then self.pending_restage_seed.stage = null and then
           token.target = window and then
           restage_seed_is_current_locked (self.all, token, self.pending_restage_seed)
        then
          for slot of self.staging_slots loop
            capacity := capacity or else not slot.occupied;
          end loop;
          if capacity then
            candidate_retained := Guiyom.Widget.retain_live_locked (widget, token);
            if candidate_retained then
              reserve_staging_locked
                (self.all, self.pending_restage_seed.stage, candidate_retained);
              resolve_restage_composition_locked
                (self.all, token, self.pending_restage_seed, adoption_result);
              if adoption_result /= Presented then
                self.restage_admission_status := adoption_result;
              end if;
            else
              self.pending_restage_seed.valid := False;
              self.restage_admission_status := Limit_Exceeded;
            end if;
          else
            -- Final real-capacity check and reappend share exact original
            -- Window LCBS. A concurrent return cannot fall between them.
            node.ready := False;
            node.state := Presentation.Queued;
            begin
              Presentation.append_selection_restage_locked
                (lease, token, node, appended);
            exception
              when others =>
                node.state := Presentation.Claimed;
                take_owned_locked;
                raise;
            end;
            if appended then
              requeued := True;
            else
              node.state := Presentation.Claimed;
            end if;
          end if;
        end if;
        if not requeued then
          -- Ownership-only transfer remains valid after logical death.
          take_owned_locked;
        end if;
      exception
        when others =>
          -- Failed reservation or append must not strand an unlinked claim.
          -- No access follows a successful take or requeue.
          if validated and then not owned and then not requeued then
            take_owned_locked;
          end if;
          node.mutex.unlock;
          raise;
      end;
      node.mutex.unlock;
    end take_claim;

    procedure cleanup is
      failed, recorded : Boolean := False;
      first : Ada.Exceptions.Exception_Occurrence;
      captured : Text_Editor_Access;
      settled : Boolean renames cleanup_boundary_settled;
      procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          failed := True;
          begin
            Ada.Exceptions.Save_Occurrence (first, failure);
            recorded := True;
          exception when others => null; end;
        end if;
      end remember;
      procedure raise_failure is
      begin
        if recorded then Ada.Exceptions.Reraise_Occurrence (first); end if;
        raise Program_Error with "Text Editor: restage cleanup failure could not be recorded";
      end raise_failure;
    begin
      if not cleanup_boundary_settled or else not seed.boundary_settled or else
         (work /= null and then not work.seed.boundary_settled)
      then
        cleanup_boundary_settled := False;
        raise Program_Error with "Text Editor: cleanup boundary is quarantined";
      end if;
      if work /= null then
        begin release_viewport_restage_seed (self.all, work.seed, settled'Access);
        exception when failure : others =>
          remember(failure);
          if not settled then raise_failure; end if;
        end;
        captured := work.owner;
        work.owner := null;
        if captured /= null then
          begin Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(captured));
          exception when failure : others => remember(failure); end;
        end if;
        if work.seed.stage = null then
          Free_Viewport_Restage_Work (work);
        end if;
      end if;
      begin release_viewport_restage_seed (self.all, seed, settled'Access);
      exception when failure : others =>
        remember(failure);
        if not settled then raise_failure; end if;
      end;
      if candidate_retained then
        candidate_retained := False;
        begin Guiyom.Widget.release_live (widget);
        exception when failure : others => remember(failure); end;
      end if;
      if owned then
        owned := False;
        begin Guiyom.Widget.release_live (widget);
        exception when failure : others => remember(failure); end;
      end if;
      if failed then raise_failure; end if;
    end cleanup;
  begin
    if widget.all not in Object'Class then
      raise Program_Error with "Text Editor: pending restage target type changed";
    end if;
    if self.pause_restage_claim_for_test then
      self.restage_claim_paused_for_test := True;
      while self.pause_restage_claim_for_test loop delay 0.001; end loop;
      self.restage_claim_paused_for_test := False;
    end if;
    Guiyom.Widget.try_acquire (self.all, token, acquired);
    begin
      if acquired then staging_faulted := self.staging_faulted; end if;
      take_claim (acquired and then not cancelled and then not staging_faulted);
    exception
      when others =>
        if acquired then release_boundary; end if;
        raise;
    end;
    declare
      had_boundary : constant Boolean := acquired;
    begin
      if acquired then release_boundary; end if;
      if candidate_retained then
        candidate_retained := False;
        Guiyom.Widget.release_live (widget);
      end if;
      -- After transfer or requeue this frame never touches the inline node.
      if requeued then return; end if;
      if cancelled or else not had_boundary or else staging_faulted or else
         not seed.valid or else seed.stage = null
      then
        cleanup;
        return;
      end if;
    end;
    if not credit.all then
      raise Program_Error with "Text Editor: restage attempt has no reserved credit";
    end if;
    if self.pause_restage_submit_for_test then
      self.restage_submit_paused_for_test := True;
      while self.pause_restage_submit_for_test loop delay 0.001; end loop;
      self.restage_submit_paused_for_test := False;
    end if;
    begin
      if self.fail_restage_allocation_for_test then
        self.fail_restage_allocation_for_test := False;
        raise Storage_Error with "injected reserved restage allocation failure";
      end if;
      work := new Viewport_Restage_Work;
    exception
      when failure : Storage_Error =>
        note_restage_failure (seed, failure);
        begin cleanup;
        exception when others => Ada.Exceptions.Reraise_Occurrence (failure); end;
        return;
    end;
    work.owner := self;
    owned := False;
    work.seed := seed;
    seed := (others => <>);
    item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
    status := Guiyom.Session.Widget_Bridge.submit_reserved_blocking_work
      (session.all, item, credit, accepted);
    if status = Clair.Status.OK and then accepted then
      work := null;
    end if;
    cleanup;
  exception
    when failure : others =>
      if work /= null then note_restage_failure (work.seed, failure); end if;
      note_restage_failure (seed, failure);
      if not claim_attempted and then cleanup_boundary_settled then
        -- Boundary acquisition failed, but the exact claimed immutable carrier
        -- still has a known structural owner and must not be stranded.
        begin take_claim; exception when others => null; end;
      end if;
      begin cleanup; exception when others => null; end;
      boundary_settled.all := cleanup_boundary_settled;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end resume_selection_presentation;

  procedure request_viewport_restage_async
    (self     : in out Object;
     seed     : in out Viewport_Restage_Seed;
     admitted : access Boolean := null)
  is
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'Unchecked_Access);
    window : Guiyom.Widget.Window.Handle;
    session : Guiyom.Session.Context_Access;
    window_object : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    work : Viewport_Restage_Work_Access := null;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    retained : Boolean := False;
    accepted : Boolean := False;
    parked, ready : Boolean := False;
    staging_result : Viewport_Status := Presented;
    requested : Boolean;
    lease_release_attempted : Boolean := False;
    status : Clair.Status.Code;
    cleanup_boundary_settled : aliased Boolean := True;

    procedure cleanup is
      failed, recorded : Boolean := False;
      first : Ada.Exceptions.Exception_Occurrence;
      captured : Text_Editor_Access;
      settled : Boolean renames cleanup_boundary_settled;
      procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          failed := True;
          begin
            Ada.Exceptions.Save_Occurrence (first, failure);
            recorded := True;
          exception when others => null; end;
        end if;
      end remember;
      procedure raise_failure is
      begin
        if recorded then Ada.Exceptions.Reraise_Occurrence (first); end if;
        raise Program_Error with "Text Editor: restage cleanup failure could not be recorded";
      end raise_failure;
    begin
      if not cleanup_boundary_settled or else not seed.boundary_settled or else
         (work /= null and then not work.seed.boundary_settled)
      then
        cleanup_boundary_settled := False;
        raise Program_Error with "Text Editor: cleanup boundary is quarantined";
      end if;
      if work /= null then
        begin release_viewport_restage_seed (self, work.seed, settled'Access);
        exception when failure : others =>
          remember(failure);
          if not settled then raise_failure; end if;
        end;
        captured := work.owner;
        work.owner := null;
        if captured /= null then
          begin Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(captured));
          exception when failure : others => remember(failure); end;
        end if;
        if work.seed.stage = null then
          Free_Viewport_Restage_Work (work);
        end if;
      end if;
      begin release_viewport_restage_seed (self, seed, settled'Access);
      exception when failure : others =>
        remember(failure);
        if not settled then raise_failure; end if;
      end;
      if retained then
        retained := False;
        begin Guiyom.Widget.release_live (self_ref);
        exception when failure : others => remember(failure); end;
      end if;
      if not lease_release_attempted then
        lease_release_attempted := True;
        begin Guiyom.Session.Widget_Bridge.release_window_call (lease);
        exception when failure : others => remember(failure); end;
      end if;
      if failed then raise_failure; end if;
    end cleanup;
  begin
    if admitted /= null then
      admitted.all := False;
    end if;
    if not seed.valid then release_viewport_restage_seed (self, seed, cleanup_boundary_settled'Access); return; end if;
    window := Guiyom.Widget.Window.find_owning_window (self_ref);
    if window.is_null then
      record_restage_owner_unavailable (self, seed);
      release_viewport_restage_seed (self, seed, cleanup_boundary_settled'Access); return;
    end if;
    session := window.get_session;
    if session = null then
      record_restage_owner_unavailable (self, seed);
      release_viewport_restage_seed (self, seed, cleanup_boundary_settled'Access); return;
    end if;
    if not Presentation.try_acquire_window
      (window, window_object, lease)
    then
      record_restage_owner_unavailable (self, seed);
      release_viewport_restage_seed (self, seed, cleanup_boundary_settled'Access);
      return;
    end if;
    if window_object /= lease.object then
      raise Program_Error with "Text Editor: Window admission returned mismatched storage";
    end if;
    begin
      if self.fail_restage_allocation_for_test then
        self.fail_restage_allocation_for_test := False;
        raise Storage_Error with "injected initial restage allocation failure";
      end if;
      work := new Viewport_Restage_Work;
    exception
      when failure : Storage_Error =>
        note_restage_failure (seed, failure);
        begin cleanup;
        exception when others => Ada.Exceptions.Reraise_Occurrence (failure); end;
        return;
    end;
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then cleanup; return; end if;
    work.owner := Text_Editor_Access'(self'Unchecked_Access);
    retained := False;
    work.seed := seed;
    seed := (others => <>);
    if work.seed.stage = null then
      if self.pause_initial_restage_reserve_for_test then
        self.initial_restage_reserve_paused_for_test := True;
        while self.pause_initial_restage_reserve_for_test loop delay 0.001; end loop;
        self.initial_restage_reserve_paused_for_test := False;
      end if;
      reserve_restage_seed (self, work.seed, staging_result);
    end if;
    if staging_result = Presented then
      if self.pause_initial_restage_submit_for_test then
        self.initial_restage_submit_paused_for_test := True;
        while self.pause_initial_restage_submit_for_test loop delay 0.001; end loop;
        self.initial_restage_submit_paused_for_test := False;
      end if;
      item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session.all, item, accepted);
    elsif staging_result = Resource_Limited then
      status := Clair.Status.OK;
    else
      cleanup;
      return;
    end if;
    if status = Clair.Status.OK and then accepted then
      if admitted /= null then
        admitted.all := True;
      end if;
      work := null;
    elsif status = Clair.Status.OK then
      offer_rejected_restage (self, work, lease, parked, ready);
      if parked and then ready then
        requested := Guiyom.Session.Widget_Bridge.request_window_blocking_credit
          (session.all, lease.identity);
        if not requested then
          raise Program_Error with "Text Editor: live pending restage lost Session readiness";
        end if;
      end if;
    end if;
    cleanup;
  exception
    when failure : others =>
      if work /= null then note_restage_failure (work.seed, failure); end if;
      note_restage_failure (seed, failure);
      begin cleanup; exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end request_viewport_restage_async;

  overriding procedure run_blocking (self : in out Input_Window_Work) is
    result : Viewport_Status;
    owner  : Text_Editor_Access := self.owner;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: input-window work has no owner";
    end if;

    self.admission.wait_until_admitted;
    stage_input_window
      (owner.all, self.selection, self.request_generation, result);
    self.owner := null;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
  exception
    when others =>
      if self.owner /= null then
        owner := self.owner;
        self.owner := null;
        Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
      end if;
      raise;
  end run_blocking;

  procedure request_input_window_async
    (self      : in out Object;
     session   : not null Guiyom.Session.Context_Access;
     selection : Guiyom.Text_Input.Selection;
     accepted  : out Boolean)
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    work     : Input_Window_Work_Access := null;
    item     : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    retained : Boolean := False;
    issued_request : Generation := NO_GENERATION;
    pool_accepted : Boolean := False;
    transferred   : Boolean := False;
    status        : Clair.Status.Code := Clair.Status.OK;

    procedure cleanup_rejected is
    begin
      if work /= null then
        if work.owner /= null then
          Guiyom.Widget.release_live
            (Guiyom.Widget.Widget_Access(work.owner));
          work.owner := null;
        end if;
        Free_Input_Window_Work (work);
      elsif retained then
        Guiyom.Widget.release_live (widget);
      end if;
      retained := False;
    end cleanup_rejected;
  begin
    accepted := False;
    begin
      work := new Input_Window_Work;
    exception
      when Storage_Error =>
        return;
    end;

    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      Free_Input_Window_Work (work);
      return;
    end if;
    work.owner := Text_Editor_Access'(self'unchecked_access);
    retained := False;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup_rejected;
      return;
    end if;
    begin
      if self.input_window_issue_generation /= Generation'Last then
        self.input_window_issue_generation :=
          self.input_window_issue_generation + 1;
        issued_request := self.input_window_issue_generation;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if issued_request = NO_GENERATION then
      cleanup_rejected;
      return;
    end if;

    work.selection := selection;
    work.request_generation := issued_request;
    item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
    begin
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session.all, item, pool_accepted);
    exception
      when others =>
        cleanup_rejected;
        raise;
    end;

    if status = Clair.Status.OK and then pool_accepted then
      transferred := True;
      accepted := True;
      Guiyom.Widget.try_acquire (self, token, acquired);
      if not acquired then
        work.admission.admit;
        work := null;
        return;
      end if;
      begin
        if issued_request > self.input_window_request_generation then
          self.input_window_request_generation := issued_request;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          work.admission.admit;
          work := null;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
      work.admission.admit;
      work := null;
      return;
    end if;

    cleanup_rejected;
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      if transferred then
        if work /= null then
          work.admission.admit;
          work := null;
        end if;
      else
        cleanup_rejected;
      end if;
      raise;
  end request_input_window_async;

  procedure finish_caret_work (self : in out Caret_Work) is
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean;
    notify_status : Clair.Status.Code;
    owner : constant Text_Editor_Access := self.owner;
  begin
    self.more := False;
    if owner = null then return; end if;
    if self.retirement_started then
      raise Program_Error with "Text Editor: ambiguous caret work retirement";
    end if;
    self.retirement_started := True;
    Guiyom.Widget.try_acquire (owner.all, token, acquired);
    if acquired then
      if owner.pointer_drag.work =
           Guiyom.Session_Internals.Blocking_Work_Item_Access'(self'Unchecked_Access)
      then
        owner.pointer_drag := Pointer_Drag_State'(others => <>);
      end if;
      if owner.async_caret_generation = self.request_generation then
        owner.async_caret_generation := NO_GENERATION;
      end if;
      if owner.keyboard_caret_generation = self.request_generation then
        owner.keyboard_caret_generation := NO_GENERATION;
      end if;
      if owner.pointer_caret_generation = self.request_generation then
        owner.pointer_caret_generation := NO_GENERATION;
      end if;
      Guiyom.Widget.release (token);
    end if;
    if self.document_acquired then
      Guiyom.Text_Document.release (self.document);
      self.document_acquired := False;
    end if;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
    self.owner := null;
    notify_status := Guiyom.Session.Widget_Bridge.notify_input_completion (self.session.all);
    if notify_status /= Clair.Status.OK then
      raise Program_Error with "Text Editor: input completion notification failed";
    end if;
  end finish_caret_work;

  procedure measure_hidden_caret_origin
    (work : in out Caret_Work; goal_x : out Guiyom.Coord; result : out Viewport_Status)
  is
    editor : constant Text_Editor_Access := work.owner;
    required : Viewport_Stage_Requirements renames work.reveal_requirements;
    owner : aliased Staging_Owner_Access := null;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    font : Guiyom.Fonts.Description;
    theme : Guiyom.Theme.Definition;
    theme_revision : Guiyom.Theme.Revision;
    factory_status : Clair.Status.Code;
    segment_start, segment_limit, segment_end, text_bytes : Guiyom.Text_Document.Offset;
    extents : Guiyom.Text_Layout.Extents;
    data : UString.Unbounded_String;
    cell_x : Guiyom.Coord := 0;
    row_height : Guiyom.Coord := 0;
    anchor : Guiyom.Text_Document.Offset := work.origin_line_start;
    position : constant Guiyom.Text_Document.Offset :=
      Guiyom.Text_Document.Offset(required.reveal.authority.selection.focus_offset);
    failed : Boolean := False;
    first_failure : Ada.Exceptions.Exception_Occurrence;
    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_failure, failure);
        Ada.Exceptions.Save_Occurrence (owner.cleanup_failure, failure);
        owner.cleanup_failure_recorded := True;
        failed := True;
      end if;
    end remember;
    procedure cleanup is
    begin
      begin
        destroy_staging_layout (owner.all);
      exception
        when failure : others => remember (failure);
      end;
      begin
        release_staging_provider (owner.all);
      exception
        when failure : others => remember (failure);
      end;
      begin
        finish_staging (editor.all, owner'Access);
      exception
        when failure : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence (first_failure, failure);
            failed := True;
          end if;
      end;
      if failed then Ada.Exceptions.Reraise_Occurrence (first_failure); end if;
    end cleanup;
    procedure prepare is
    begin
      Guiyom.Widget.try_acquire (editor.all, token, acquired);
      if not acquired then result := Closed; return; end if;
      begin
        if not caret_reveal_origin_is_current_locked (editor.all, required, token.target) then
          result := Stale;
        elsif editor.layout_factory = null then
          result := Not_Ready;
        else
          token.target.all.capture_theme_locked (theme, theme_revision);
          font := Guiyom.Fonts.scale_description
            (theme.typography.default_font, required.text_scale);
          owner.factory := editor.layout_factory;
          owner.provider := Guiyom.Text_Layout_Provider.Provider_Access(owner.factory);
          factory_status := owner.provider.acquire;
          if factory_status = Clair.Status.OK then
            owner.provider_acquired := True;
            result := Presented;
          elsif factory_status = Clair.Status.OUT_OF_MEMORY then
            result := Resource_Limited;
          elsif factory_status = Clair.Status.INVALID_STATE then
            result := Not_Ready;
          else
            raise Program_Error with "Text Editor: origin provider acquire failed";
          end if;
        end if;
      exception
        when others => Guiyom.Widget.release (token); acquired := False; raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
      if result /= Presented then return; end if;
      loop
        build_document_line_layout
          (work.document, required.document_revision, Guiyom.Text_Document.extent (work.document),
           work.origin_line_start, owner.factory, font, theme.palette.Text,
           MAX_VIEWPORT_STAGED_BYTES, owner.layout'Access,
           segment_start, segment_limit, segment_end, text_bytes, extents, result,
           anchor, work.budget.read_bytes'Access, work.budget.layouts'Access);
        if result /= Presented then return; end if;
        if row_height = 0 then row_height := extents.height;
        elsif extents.height > row_height then result := Unsupported; return;
        end if;
        if position >= segment_start and then position <= segment_end then
          if position < segment_end or else segment_end < segment_limit or else
             segment_end = Guiyom.Text_Document.extent (work.document)
          then exit; end if;
          declare
            next_byte : UString.Unbounded_String;
            next_offset : Guiyom.Text_Document.Offset;
            revision : Guiyom.Text_Document.Revision;
            complete : Boolean;
            status : Guiyom.Text_Document.Status;
          begin
            if not charge_read (work.budget.read_bytes'Access, 1) then
              result := Resource_Limited; return;
            end if;
            Guiyom.Text_Document.read
              (work.document, segment_end, 1, next_byte, next_offset, revision, complete, status);
            if status /= Guiyom.Text_Document.Success then result := map_document_failure (status); return;
            elsif revision /= required.document_revision then result := Stale; return;
            elsif not complete or else next_offset /= segment_end + 1 then result := Resource_Limited; return;
            end if;
            exit when UString.To_String (next_byte) = [1 => Character'Val (10)];
          end;
        end if;
        if position < segment_start or else segment_end < segment_limit or else
           segment_end <= anchor
        then
          result := Resource_Limited; return;
        elsif extents.width > Guiyom.Coord'Last - cell_x then
          result := Limit_Exceeded; return;
        end if;
        cell_x := cell_x + extents.width;
        anchor := segment_end;
        destroy_staging_layout (owner.all);
      end loop;
      declare
        capabilities : constant Guiyom.Text_Layout_Provider.Capabilities := owner.provider.get_capabilities;
      begin
        if not capabilities.supports_range_geometry then
          result := Unsupported;
          return;
        end if;
      end;
      data := UString.To_Unbounded_String (owner.layout.get_text);
      -- exact_utf16_offset inside caret_x_for_layout rejects a split scalar;
      -- discovery has already validated the original semantic boundary.
      goal_x := caret_x_for_layout
        (owner.layout, data, Natural(position - segment_start), Guiyom.Text_Layout.Downstream);
      if goal_x > Guiyom.Coord'Last - cell_x then result := Limit_Exceeded; return; end if;
      goal_x := goal_x + cell_x;
      if Guiyom.Text_Document.current_revision (work.document) /= required.document_revision then
        result := Stale;
      end if;
    end prepare;
  begin
    goal_x := 0;
    reserve_staging (editor.all, owner'Access, result);
    if result /= Presented then return; end if;
    begin
      prepare;
    exception
      when Storage_Error => result := Resource_Limited;
      when failure : others =>
        Ada.Exceptions.Save_Occurrence (owner.primary_failure, failure);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (failure);
    end;
    cleanup;
  end measure_hidden_caret_origin;

  procedure reveal_adjacent_caret_line
    (work : in out Caret_Work; result : out Viewport_Status;
     publication : access Viewport_Stage_Requirements) is
    owner : constant Text_Editor_Access := work.owner;
    required : Viewport_Stage_Requirements renames work.reveal_requirements;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    document_status : Guiyom.Text_Document.Status;
    anchors : Guiyom.Text_Document.Line_Anchor_Array;
    count : Natural;
    next_offset : Guiyom.Text_Document.Offset;
    revision : Guiyom.Text_Document.Revision;
    complete : Boolean;
    doc_extent : Guiyom.Text_Document.Offset;
    produced : Generation;
    current : Boolean;
    boundary_valid : Boolean;
    goal_x : Guiyom.Coord;
    delimiter : UString.Unbounded_String;
    procedure discover (forward : Boolean) is
      amount : constant Guiyom.Text_Document.Offset := Guiyom.Text_Document.Offset'Min
        (LINE_DISCOVERY_READ_QUANTUM,
         (if forward then doc_extent - work.discovery_cursor else work.discovery_cursor));
      data : UString.Unbounded_String;
      start : Guiyom.Text_Document.Offset;
    begin
      count := 0;
      anchors := [others => 0];
      complete := False;
      document_status := Guiyom.Text_Document.Resource_Limited;
      if work.budget.discovery_calls = 0 or else
         not charge_read (work.budget.read_bytes'Access, amount)
      then
        result := Resource_Limited; return;
      end if;
      work.budget.discovery_calls := work.budget.discovery_calls - 1;
      if forward then
        start := work.discovery_cursor;
        Guiyom.Text_Document.read
          (work.document, start, amount, data, next_offset, revision, complete, document_status);
      else
        start := work.discovery_cursor - amount;
        next_offset := start;
        -- Read the bounded suffix completely before scanning it backwards.
        -- A fragmented forward read cannot certify an unexamined later gap.
        declare
          cursor : Guiyom.Text_Document.Offset := start;
          chunk : UString.Unbounded_String;
          after_chunk : Guiyom.Text_Document.Offset;
          first : Boolean := True;
        begin
          while cursor < work.discovery_cursor loop
            if not first and then not charge_read
              (work.budget.read_bytes'Access, work.discovery_cursor - cursor)
            then
              result := Resource_Limited;
              document_status := Guiyom.Text_Document.Resource_Limited;
              return;
            end if;
            first := False;
            Guiyom.Text_Document.read
              (work.document, cursor, work.discovery_cursor - cursor, chunk,
               after_chunk, revision, complete, document_status);
            if document_status /= Guiyom.Text_Document.Success or else
               revision /= required.document_revision
            then return; end if;
            if after_chunk <= cursor or else after_chunk > work.discovery_cursor then
              raise Program_Error with "Text Editor: reverse suffix made invalid progress";
            end if;
            UString.Append (data, chunk);
            cursor := after_chunk;
          end loop;
          if amount = 0 then
            document_status := Guiyom.Text_Document.Success;
            revision := Guiyom.Text_Document.current_revision (work.document);
          end if;
        end;
      end if;
      if document_status /= Guiyom.Text_Document.Success then return; end if;
      declare
        text : constant String := UString.To_String (data);
      begin
        if forward then
          for index in text'Range loop
            if text(index) = Character'Val (10) then
              count := 1; anchors(1) := start + Guiyom.Text_Document.Offset(index - text'First + 1);
              return;
            end if;
          end loop;
          complete := next_offset = doc_extent;
        else
          for index in reverse text'Range loop
            if text(index) = Character'Val (10) then
              count := 1; anchors(1) := start + Guiyom.Text_Document.Offset(index - text'First + 1);
              return;
            end if;
          end loop;
          complete := next_offset = 0;
          if complete then count := 1; anchors(1) := 0; end if;
        end if;
      end;
    end discover;
    procedure begin_adjacent_discovery is
    begin
      if work.key = Guiyom.Events.Standard_Up and then work.origin_line_start = 0 then
        work.more := False;
      else
        work.discovery_cursor :=
          (if work.key = Guiyom.Events.Standard_Up
           then work.origin_line_start - 1 else work.origin_line_start);
        work.reveal_phase := Discover_Adjacent_Line;
        work.more := True;
      end if;
    end begin_adjacent_discovery;
  begin
    work.more := False;
    result := Not_Ready;
    Guiyom.Widget.try_acquire (owner.all, token, acquired);
    if not acquired then return; end if;
    begin
      current := caret_reveal_origin_is_current_locked (owner.all, required, token.target);
      if current and then not work.document_acquired then
        Guiyom.Text_Document.acquire_hold (owner.document_hold, work.document, document_status);
        work.document_acquired := document_status = Guiyom.Text_Document.Success;
        current := work.document_acquired;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    if not current or else
       Guiyom.Text_Document.current_revision (work.document) /= required.document_revision
    then
      return;
    end if;
    if owner.pause_caret_staging_for_test then
      owner.caret_staging_paused_for_test := True;
      while owner.pause_caret_staging_for_test loop
        delay 0.001;
      end loop;
      owner.caret_staging_paused_for_test := False;
    end if;
    doc_extent := Guiyom.Text_Document.extent (work.document);
    if work.reveal_phase = Stage_Current_Viewport then
      stage_viewport_anchor
        (owner.all, work.origin_line_start, work.origin_vertical_residual,
         required, result, produced, publication, work.budget'Access);
      if result = Presented then
        request_current_input_window_async (owner.all);
      end if;
      return;
    end if;
    if work.reveal_phase = Resolve_Horizontal_Target then
      declare
        target : Guiyom.Text_Document.Offset :=
          Guiyom.Text_Document.Offset(work.authority.selection.focus_offset);
      begin
        if not charge_read (work.budget.read_bytes'Access, 8) then result := Resource_Limited; return; end if;
        validate_boundary
          (work.document, required.document_revision, target, boundary_valid, result);
        if result /= Presented then return; end if;
        if not boundary_valid then result := Invalid_Range; return; end if;
        -- Each validated scalar spans at most four bytes. Probe only the
        -- adjacent scalar, using the document's bounded UTF-8 authority.
        for byte_step in 1 .. 4 loop
          pragma Unreferenced (byte_step);
          if work.key = Guiyom.Events.Standard_Left then
            if target = 0 then return; end if;
            target := target - 1;
          else
            if target >= doc_extent then return; end if;
            target := target + 1;
          end if;
          if not charge_read (work.budget.read_bytes'Access, 8) then result := Resource_Limited; return; end if;
          validate_boundary
            (work.document, required.document_revision, target, boundary_valid, result);
          if result /= Presented then return; end if;
          if boundary_valid then
            required.reveal.target_offset := target;
            work.discovery_cursor := target;
            work.origin_boundary_checked := True;
            work.reveal_phase := Discover_Origin;
            work.more := True;
            return;
          end if;
        end loop;
        raise Program_Error with "Text Editor: validated UTF-8 scalar exceeds four bytes";
      end;
    elsif work.reveal_phase = Verify_Line_Boundary then
      if not charge_read (work.budget.read_bytes'Access, 1) then result := Resource_Limited; return; end if;
      Guiyom.Text_Document.read
        (work.document, work.discovery_cursor, 1, delimiter, next_offset, revision,
         complete, document_status);
      if document_status /= Guiyom.Text_Document.Success or else
         revision /= required.document_revision or else not complete or else
         next_offset /= work.discovery_cursor + 1 or else
         UString.To_String (delimiter) /= [1 => Character'Val (10)]
      then
        return;
      end if;
      if work.key = Guiyom.Events.Standard_Right then
        stage_viewport_anchor
          (owner.all, required.reveal.target_offset, 0, required, result, produced, publication, work.budget'Access);
        if result = Presented then request_current_input_window_async (owner.all); end if;
      else
        -- discovery_cursor is the proven LF byte, so reverse discovery
        -- excludes it and cannot rediscover the current logical line.
        work.reveal_phase := Discover_Adjacent_Line;
        work.more := True;
      end if;
      return;
    elsif work.reveal_phase = Discover_Origin then
      if not work.origin_boundary_checked then
        if not charge_read (work.budget.read_bytes'Access, 8) then result := Resource_Limited; return; end if;
        validate_boundary
          (work.document, required.document_revision,
           Guiyom.Text_Document.Offset(work.authority.selection.focus_offset),
           boundary_valid, result);
        if result /= Presented or else not boundary_valid then return; end if;
        work.origin_boundary_checked := True;
      end if;
      discover (False);
      if document_status /= Guiyom.Text_Document.Success or else revision /= required.document_revision then
        return;
      elsif count /= 0 then
        work.origin_line_start := anchors(1);
        if required.reveal.mode = Reveal_Exact_Offset then
          stage_viewport_anchor
            (owner.all, work.origin_line_start, 0, required, result, produced, publication, work.budget'Access);
          if result = Presented then request_current_input_window_async (owner.all); end if;
          -- A discarded stage has no retained candidate and is terminal;
          -- discovery, measurement and any promotion share this work budget.
        elsif work.goal_known then
          begin_adjacent_discovery;
        else
          work.reveal_phase := Measure_Origin;
          work.more := True;
        end if;
      elsif complete then
        raise Program_Error with "Text Editor: origin discovery omitted BOF";
      else
        if next_offset >= work.discovery_cursor then
          raise Program_Error with "Text Editor: origin discovery made invalid progress";
        end if;
        work.discovery_cursor := next_offset;
        work.more := True;
      end if;
      return;
    elsif work.reveal_phase = Measure_Origin then
      measure_hidden_caret_origin (work, goal_x, result);
      if result = Presented then
        required.reveal.goal_x := goal_x;
        work.goal_known := True;
        begin_adjacent_discovery;
      end if;
      return;
    end if;
    if work.key = Guiyom.Events.Standard_Down then
      if work.discovery_cursor >= doc_extent then return; end if;
      discover (True);
    else
      discover (False);
    end if;
    if document_status /= Guiyom.Text_Document.Success or else revision /= required.document_revision then
      return;
    elsif count /= 0 then
      stage_viewport_anchor (owner.all, anchors(1), 0, required, result, produced, publication, work.budget'Access);
      if result = Presented then
        request_current_input_window_async (owner.all);
      end if;
      -- Viewport staging owns no durable partial candidate on Pending. A
      -- discarded stage must terminate, never rescan forever as a continuation.
    elsif not complete then
      if (work.key = Guiyom.Events.Standard_Down and then
          (next_offset <= work.discovery_cursor or else next_offset > doc_extent)) or else
         ((work.key = Guiyom.Events.Standard_Up or else work.key = Guiyom.Events.Standard_Left) and then
          next_offset >= work.discovery_cursor)
      then
        raise Program_Error with "Text Editor: caret discovery made invalid progress";
      end if;
      work.discovery_cursor := next_offset;
      work.more := True;
    end if;
  end reveal_adjacent_caret_line;

  procedure continue_pointer_drag_work
    (self : in out Caret_Work; publication : Viewport_Stage_Requirements;
     result : Viewport_Status)
  is
    owner : constant Text_Editor_Access := self.owner;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean;
  begin
    self.more := False;
    Guiyom.Widget.try_acquire (owner.all, token, acquired);
    if not acquired then return; end if;
    begin
      if owner.pointer_drag.work =
           Guiyom.Session_Internals.Blocking_Work_Item_Access'(self'Unchecked_Access)
      then
        if result = Presented and then publication.require_published_provenance and then
           caret_reveal_origin_is_current_locked (owner.all, publication, token.target)
        then
          -- A successful publication ends this placement. A subsequent
          -- endpoint/auto-scroll step gets fresh bounds, never an unresolved
          -- discovery or a discarded candidate.
          self.budget := (others => <>);
          -- Adopt only the receipt produced inside our own atomic publisher.
          owner.pointer_drag.established := True;
          owner.pointer_drag.requirements := publication;
          self.authority := publication.reveal.authority;
          self.reveal_requirements := publication;
          self.key := Guiyom.Events.No_Standard_Key;
          if prepare_drag_scroll_locked (owner.all, self) then
            self.more := True;
          elsif self.pending_endpoint then
            self.x := self.endpoint_x;
            self.y := self.endpoint_y;
            self.pending_endpoint := False;
            self.extend_selection := True;
            self.more := True;
          else
            -- Motion and retirement share this LCBS linearization point:
            -- no callback can append to an item that has chosen to retire.
            owner.pointer_drag.work := null;
          end if;
        else
          -- Failed press resolution never adopts the previous semantic anchor.
          owner.pointer_drag := Pointer_Drag_State'(others => <>);
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    schedule_pointer_drag (owner.all);
  end continue_pointer_drag_work;

  overriding procedure run_blocking (self : in out Caret_Work) is
    result : Viewport_Status;
    resolved : aliased Resolved_Caret_Move;
    produced : Generation;
    publication : aliased Viewport_Stage_Requirements;
  begin
    if self.owner = null then
      raise Program_Error with "Guiyom.Widget.Text_Editor: caret work has no owner";
    end if;
    self.admission.wait_until_admitted;
    self.more := False;
    if self.reveal_requirements.reveal.enabled then
      reveal_adjacent_caret_line (self, result, publication'Access);
    elsif self.extend_selection or else self.key /= Guiyom.Events.No_Standard_Key then
      place_caret_at_internal
        (self.owner.all, self.x, self.y, self.key, self.request_generation,
         False, result, self.authority, resolved'Access,
         self.reveal_requirements, self.pointer_request, budget => self.budget'Access);
      if result = Presented and then resolved.valid then
        stage_viewport_anchor
          (self.owner.all, resolved.first_line_start, resolved.vertical_residual,
           resolved.requirements, result, produced,
           (if self.native_drag then publication'Access else null), budget => self.budget'Access);
        if result = Presented then request_current_input_window_async (self.owner.all); end if;
      end if;
    else
      place_caret_at_internal
        (self.owner.all, self.x, self.y, self.key, self.request_generation,
         False, result, self.authority,
         origin => self.reveal_requirements,
         pointer_request => self.pointer_request,
         publication => (if self.native_drag then publication'Access else null), budget => self.budget'Access);
    end if;
    if self.native_drag and then not self.more then
      continue_pointer_drag_work (self, publication, result);
      if not self.more and then self.owner.pause_drag_retirement_for_test then
        self.owner.drag_retirement_paused_for_test := True;
        while self.owner.pause_drag_retirement_for_test loop delay 0.001; end loop;
        self.owner.drag_retirement_paused_for_test := False;
      end if;
    end if;
    if not self.more then finish_caret_work (self); end if;
  exception
    when failure : others =>
      if not self.retirement_started then
        begin
          finish_caret_work (self);
        exception
          when others => null;
        end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end run_blocking;

  overriding procedure query_blocking_continuation
    (self : Caret_Work; pending : in out Boolean) is
  begin
    pending := self.more;
  end query_blocking_continuation;

  overriding procedure cancel_blocking_continuation (self : in out Caret_Work) is
  begin
    finish_caret_work (self);
  end cancel_blocking_continuation;

  procedure request_caret_work_async
    (self     : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     key      : Guiyom.Events.Standard_Key;
     accepted : out Boolean;
     extend_selection : Boolean := False;
     pointer_origin : Guiyom.Widget.Pointer_Context := Guiyom.Widget.NO_POINTER_CONTEXT;
     drag_press : Boolean := False;
     drag_continue : Boolean := False;
     auto_scroll : Boolean := False)
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
    work     : Caret_Work_Access := null;
    item     : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    retained : Boolean := False;
    issued   : Boolean := False;
    issued_request : Generation := NO_GENERATION;
    pool_accepted : Boolean := False;
    transferred   : Boolean := False;
    status        : Clair.Status.Code := Clair.Status.OK;
    drag_origin : Viewport_Stage_Requirements;
    coalesced : Boolean := False;
    drag_deadline : Ada.Real_Time.Time := Ada.Real_Time.Time_Last;

    procedure cleanup_rejected is
    begin
      if work /= null then
        if work.owner /= null then
          Guiyom.Widget.release_live
            (Guiyom.Widget.Widget_Access(work.owner));
          work.owner := null;
        end if;
        Free_Caret_Work (work);
      elsif retained then
        Guiyom.Widget.release_live (widget);
      end if;
      retained := False;
    end cleanup_rejected;

    procedure clear_keyboard_issue is
    begin
      if key = Guiyom.Events.No_Standard_Key or else
         issued_request = NO_GENERATION
      then
        return;
      end if;

      Guiyom.Widget.try_acquire (self, token, acquired);
      if acquired then
        if self.keyboard_caret_generation = issued_request then
          self.keyboard_caret_generation := NO_GENERATION;
        end if;
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
    end clear_keyboard_issue;
  begin
    accepted := False;
    begin
      work := new Caret_Work;
    exception
      when Storage_Error =>
        return;
    end;

    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      Free_Caret_Work (work);
      return;
    end if;
    work.owner := Text_Editor_Access'(self'unchecked_access);
    retained := False;

    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      cleanup_rejected;
      return;
    end if;
    begin
      -- Another motion may have linked work after the ingress snapshot.
      -- Recheck under LCBS before attempting an independent Session admission.
      coalesced := drag_continue and then not auto_scroll and then
         self.pointer_drag.x = x and then self.pointer_drag.y = y and then
         pointer_origin.mode = Guiyom.Widget.Held_Motion and then
         Guiyom.Widget.pointer_context_current_locked (self, pointer_origin) and then
         coalesce_pointer_endpoint_locked (self, pointer_origin.claim, x, y);
      if not coalesced and then
         (pointer_origin.target = null or else
          Guiyom.Widget.pointer_context_current_locked (self, pointer_origin)) and then
         (not drag_press or else pointer_origin.mode = Guiyom.Widget.Press_Action) and then
         (not drag_continue or else
          (pointer_origin.mode = Guiyom.Widget.Held_Motion and then
           self.pointer_drag.established and then
           self.pointer_drag.work = null and then
           self.pointer_drag.claim = pointer_origin.claim and then
           self.pointer_drag.x = x and then self.pointer_drag.y = y and then
           (not auto_scroll or else self.pointer_drag.next_at <= Ada.Real_Time.Clock) and then
           caret_reveal_origin_is_current_locked
             (self, self.pointer_drag.requirements, token.target))) and then
         committed_viewport_is_compatible_locked (self) and then
         self.caret_issue_generation /= Generation'Last and then
         (key = Guiyom.Events.No_Standard_Key or else
          (self.keyboard_caret_generation = NO_GENERATION and then
           keyboard_caret_move_available_locked (self, key)))
      then
        work.authority := capture_caret_authority_locked (self);
        work.pointer_request := pointer_origin.target /= null;
        work.native_drag := drag_press or else drag_continue;
        if drag_continue then
          drag_origin := self.pointer_drag.requirements;
          drag_deadline := self.pointer_drag.next_at;
        end if;
        declare
          index : constant Natural := caret_line_index_locked (self);
          needs_reveal : constant Boolean :=
            key /= Guiyom.Events.No_Standard_Key and then
            caret_needs_reveal_locked (self, key);
          theme : Guiyom.Theme.Definition;
          theme_revision : Guiyom.Theme.Revision;
          scales : Guiyom.Scale_Set;
        begin
          -- All coordinates and keys retain the admitted viewport transform.
          if token.target = null then
            raise Program_Error with "Text Editor: reveal admission has no LCBS boundary";
          end if;
          token.target.all.capture_theme_locked (theme, theme_revision);
          token.target.all.capture_scales_locked (scales);
          work.reveal_requirements :=
            (require_published_provenance => True,
             require_measurement_provenance => True,
             factory_generation => self.factory_generation,
             theme_generation => self.theme_generation,
             theme_revision => theme_revision, text_scale => scales.text_scale_factor,
             boundary => token.target, published_generation => self.published_generation,
             request_generation => self.request_generation,
             document_revision => self.published_document_revision,
             viewport_width => self.viewport_width,
             horizontal_residual => self.horizontal_residual,
       complete_rows => self.complete_rows,
             viewport_height => self.viewport_height, others => <>);
          work.goal_known := vertical_goal_is_current_locked
            (self, token.target, theme_revision, scales.text_scale_factor);
          work.reveal_requirements.reveal :=
            (enabled => needs_reveal,
             -- Coordinates depend on the committed hit-test viewport, not
             -- on a previous visible caret. Keyboard moves may need it.
             require_geometry =>
               key /= Guiyom.Events.No_Standard_Key and then index /= 0,
             pointer_request => work.pointer_request,
             horizontal_reveal => key /= Guiyom.Events.No_Standard_Key,
             authority => work.authority, request_id => NO_GENERATION,
             extend_selection => extend_selection,
             goal_x => (if work.goal_known then self.vertical_goal.x
                        else segment_x (self.caret.x, self.horizontal_residual)),
             others => <>);
          if needs_reveal then
            if key = Guiyom.Events.Standard_Left or else key = Guiyom.Events.Standard_Right then
              work.reveal_requirements.reveal.mode := Reveal_Exact_Offset;
              if index = 0 or else
                 (key = Guiyom.Events.Standard_Right and then
                  not self.published_lines(index).row_end)
              then
                -- A prefix endpoint need not be LF or a one-byte scalar.
                work.reveal_phase := Resolve_Horizontal_Target;
              else
                work.reveal_phase := Verify_Line_Boundary;
                work.reveal_requirements.reveal.target_offset :=
                  (if key = Guiyom.Events.Standard_Left then self.caret.position - 1 else self.caret.position + 1);
                work.discovery_cursor :=
                  (if key = Guiyom.Events.Standard_Left then self.caret.position - 1 else self.caret.position);
              end if;
            elsif index = 0 then
              work.reveal_phase := Discover_Origin;
              work.discovery_cursor := Guiyom.Text_Document.Offset(work.authority.selection.focus_offset);
              -- Invalid derived geometry is never a substitute for measurement.
              if not work.goal_known then work.reveal_requirements.reveal.goal_x := 0; end if;
            else
              work.discovery_cursor :=
                (if key = Guiyom.Events.Standard_Up
                 then self.published_lines(index).line_start - 1
                 else self.published_lines(index).line_start);
            end if;
          end if;
        end;
        if drag_continue then work.reveal_requirements := drag_origin; end if;
        self.caret_issue_generation := self.caret_issue_generation + 1;
        issued_request := self.caret_issue_generation;
        if work.reveal_requirements.require_published_provenance then
          work.reveal_requirements.reveal.request_id := issued_request;
        end if;
        if key /= Guiyom.Events.No_Standard_Key then
          self.keyboard_caret_generation := issued_request;
        end if;
        issued := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        acquired := False;
        raise;
    end;
    Guiyom.Widget.release (token);
    acquired := False;

    if coalesced then
      cleanup_rejected;
      accepted := True;
      return;
    elsif not issued then
      cleanup_rejected;
      return;
    end if;

    work.session := session;
    work.x := x;
    work.y := y;
    work.key := key;
    work.extend_selection := extend_selection;
    work.request_generation := issued_request;
    item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
    begin
      status := Guiyom.Session.Widget_Bridge.submit_blocking_work
        (session.all, item, pool_accepted);
    exception
      when others =>
        clear_keyboard_issue;
        cleanup_rejected;
        raise;
    end;

    if status = Clair.Status.OK and then pool_accepted then
      transferred := True;
      accepted := True;
      if self.pause_caret_admission_for_test then
        self.caret_admission_paused_for_test := True;
        while self.pause_caret_admission_for_test and then
          (not self.filter_caret_admission_pause_for_test or else
           work.x = self.caret_admission_pause_x_for_test)
        loop
          delay 0.001;
        end loop;
        self.caret_admission_paused_for_test := False;
      end if;
      Guiyom.Widget.try_acquire (self, token, acquired);
      if not acquired then
        work.admission.admit;
        work := null;
        return;
      end if;
      begin
        -- Session acceptance transfers lifetime. This exact marker decides
        -- logical admission; a competing re-admission is stale, not permission
        -- to overwrite a newer linked endpoint. Release after Held capture
        -- does not revoke already accepted intent; explicit retirement does.
        if pointer_request_current_locked
             (self, issued_request, pointer_origin.target /= null) and then
           issued_request > self.caret_retired_generation and then
           work.authority = capture_caret_authority_locked (self) and then
           issued_request > self.caret_request_generation and then
           (not drag_continue or else
            (self.pointer_drag.work = null and then self.pointer_drag.established and then
             self.pointer_drag.claim = pointer_origin.claim and then
             self.pointer_drag.requirements = drag_origin and then
             self.pointer_drag.x = x and then self.pointer_drag.y = y and then
             (not auto_scroll or else
              (self.pointer_drag.next_at = drag_deadline and then
               drag_deadline /= Ada.Real_Time.Time_Last and then
               Guiyom.Widget.pointer_context_current_locked (self, pointer_origin))) and then
             caret_reveal_origin_is_current_locked (self, drag_origin, token.target)))
        then
          self.caret_request_generation := issued_request;
          self.async_caret_generation := issued_request;
          self.pointer_caret_generation :=
            (if pointer_origin.target = null then NO_GENERATION else issued_request);
          if work.native_drag then
            if drag_press then
              self.pointer_drag :=
                (claim => pointer_origin.claim, x => x, y => y, others => <>);
            end if;
            self.pointer_drag.established := drag_continue;
            self.pointer_drag.requirements := work.reveal_requirements;
            self.pointer_drag.work := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
            if auto_scroll and then not prepare_drag_scroll_locked (self, work.all) then
              -- A genuine terminal edge still allows the latest ordinary
              -- coordinate endpoint to settle without rearming a timer.
              null;
            end if;
          else
            self.pointer_drag := Pointer_Drag_State'(others => <>);
          end if;
        elsif self.keyboard_caret_generation = issued_request then
          -- Session owns this stale job, but it must not install an input
          -- barrier or clear a newer request while it drains.
          self.keyboard_caret_generation := NO_GENERATION;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          work.admission.admit;
          work := null;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
      work.admission.admit;
      work := null;
      return;
    end if;

    clear_keyboard_issue;
    cleanup_rejected;
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
      if transferred then
        if work /= null then
          work.admission.admit;
          work := null;
        end if;
      else
        clear_keyboard_issue;
        cleanup_rejected;
      end if;
      raise;
  end request_caret_work_async;

  procedure request_current_input_window_async (self : in out Object)
  is
    window   : Guiyom.Widget.Window.Handle;
    session  : Guiyom.Session.Context_Access;
    token    : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    selection : Guiyom.Text_Input.Selection;
    accepted : Boolean;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'Unchecked_Access);
  begin
    Guiyom.Widget.try_acquire (self, token, acquired);
    if not acquired then
      return;
    end if;
    begin
      if not self.is_focused or else
         self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION
      then
        Guiyom.Widget.release (token);
        return;
      end if;
      selection := current_input_selection (self);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    window := Guiyom.Widget.Window.find_owning_window (self_ref);
    if window.is_null then
      return;
    end if;
    session := window.get_session;
    if session /= null then
      request_input_window_async (self, session, selection, accepted);
    end if;
  end request_current_input_window_async;

  procedure request_caret_async
    (self    : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     x        : Guiyom.Coord;
     y        : Guiyom.Coord;
     accepted : out Boolean) is
  begin
    request_caret_work_async
      (self, session, x, y, Guiyom.Events.No_Standard_Key, accepted);
  end request_caret_async;

  procedure request_caret_key_async
    (self     : in out Object;
     session  : not null Guiyom.Session.Context_Access;
     key      : Guiyom.Events.Standard_Key;
     accepted : out Boolean;
     extend_selection : Boolean := False) is
  begin
    if key not in Guiyom.Events.Standard_Left |
                  Guiyom.Events.Standard_Up |
                  Guiyom.Events.Standard_Right |
                  Guiyom.Events.Standard_Down
    then
      accepted := False;
      return;
    end if;

    request_caret_work_async (self, session, 0, 0, key, accepted, extend_selection);
  end request_caret_key_async;

  overriding procedure query_blocking_continuation
    (self : Wheel_Work; pending : in out Boolean) is
  begin
    pending := self.more;
  end query_blocking_continuation;

  overriding procedure cancel_blocking_continuation (self : in out Wheel_Work)
  is
    owner : constant Text_Editor_Access := self.owner;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
  begin
    self.more := False;
    if owner = null then
      return;
    end if;
    Guiyom.Widget.try_acquire (owner.all, token, acquired);
    if acquired then
      if owner.wheel.request_id = self.request_id and then
         owner.wheel.phase /= Wheel_Idle
      then
        owner.wheel.phase := Wheel_Idle;
        owner.wheel.remaining_y := 0;
        owner.wheel.remaining_x := 0;
        owner.wheel.last_status := Closed;
        if owner.navigation.owner_generation = self.request_id then
          clear_navigation_locked (owner.all);
        end if;
      end if;
      Guiyom.Widget.release (token);
    end if;
    if self.measurement.uncertain or else self.measurement.layout /= null or else
       self.measurement.provider_acquired
    then
      raise Program_Error with
        "Text Editor: retained distance measurement requires ownership quarantine";
    end if;
    self.owner := null;
    Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
  end cancel_blocking_continuation;

  overriding procedure run_blocking (self : in out Wheel_Work)
  is
    owner : constant Text_Editor_Access := self.owner;
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    proceed : Boolean := False;
    result : Viewport_Status := Closed;
    resumable : Boolean := False;
    produced : Generation := NO_GENERATION;
    moved : Natural := 0;

    function distance_scale_is_current_locked return Boolean is
      scales : Guiyom.Scale_Set;
    begin
      if self.unit = Guiyom.Events.Scroll_Lines then
        return True;
      elsif token.target = null then
        return False;
      end if;
      token.target.all.capture_scales_locked (scales);
      return scales.text_scale_factor = owner.published_text_scale_factor;
    end distance_scale_is_current_locked;

    procedure finish_locked (status : Viewport_Status) is
    begin
      owner.wheel.phase := Wheel_Idle;
      owner.wheel.remaining_y := 0;
      owner.wheel.remaining_x := 0;
      owner.wheel.last_status := status;
      if owner.navigation.owner_generation = self.request_id then
        clear_navigation_locked (owner.all);
      end if;
    end finish_locked;
  begin
    if owner = null then
      raise Program_Error with "Text Editor: wheel work has no retained owner";
    end if;
    self.admission.wait_until_admitted;
    self.more := False;
    Guiyom.Widget.try_acquire (owner.all, token, acquired);
    if acquired then
      begin
        if owner.wheel.phase = Wheel_Active and then
           owner.wheel.request_id = self.request_id
        then
          if owner.wheel.remaining_y = 0 and then
             owner.wheel.remaining_x = 0
          then
            raise Program_Error with "Text Editor: active wheel work has no remaining delta";
          end if;
          if self.chunk_delta = 0 and then self.chunk_x = 0 then
            declare
              count : constant Integer := Integer
                (Long_Long_Integer'Min
                   (abs owner.wheel.remaining_y,
                    Long_Long_Integer(MAX_VIEWPORT_PARAGRAPHS)));
            begin
              self.chunk_delta :=
                (if owner.wheel.remaining_y > 0 then count else -count);
              -- X needs bounded arithmetic/staging, not distance discovery.
              -- Freeze it with this Y quantum; later Y-only quanta retain H.
              self.chunk_x := Integer(owner.wheel.remaining_x);
            end;
          end if;
          proceed := True;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
    end if;

    if proceed then
      move_viewport_internal
        (owner.all, self.chunk_delta, self.request_id, result, resumable, produced, moved,
         self.measurement, self.unit, self.chunk_x);
      if owner.pause_wheel_completion_for_test then
        owner.wheel_completion_paused_for_test := True;
        while owner.pause_wheel_completion_for_test loop
          delay 0.001;
        end loop;
        owner.wheel_completion_paused_for_test := False;
      end if;
      Guiyom.Widget.try_acquire (owner.all, token, acquired);
      if acquired then
        begin
          if owner.wheel.phase = Wheel_Active and then
             owner.wheel.request_id = self.request_id
          then
            if result = Presented then
              if not committed_viewport_is_compatible_locked (owner.all) or else
                 not distance_scale_is_current_locked or else
                 Guiyom.Text_Document.current_revision (owner.document_hold) /=
                   owner.published_document_revision or else
                 (produced /= NO_GENERATION and then
                  (owner.request_generation /= produced or else
                   owner.published_generation /= produced)) or else
                 (produced = NO_GENERATION and then
                  (owner.request_generation /= owner.wheel.origin_request_generation or else
                   owner.published_generation /= owner.wheel.origin_published_generation))
              then
                finish_locked (Stale);
              else
                if moved < Natural(abs self.chunk_delta) then
                  -- Proven BOF/EOF consumes only vertical intent.
                  owner.wheel.remaining_y := 0;
                else
                  owner.wheel.remaining_y := owner.wheel.remaining_y -
                    Wheel_Delta_Count(self.chunk_delta);
                end if;
                owner.wheel.remaining_x := owner.wheel.remaining_x -
                  Wheel_Delta_Count(self.chunk_x);
                if produced /= NO_GENERATION then
                  owner.wheel.origin_request_generation := produced;
                  owner.wheel.origin_published_generation := produced;
                elsif moved /= 0 or else self.chunk_x /= 0 then
                  raise Program_Error with
                    "Text Editor: moved wheel work has no publication";
                end if;
                self.chunk_delta := 0;
                self.chunk_x := 0;
                if owner.wheel.remaining_y = 0 and then
                   owner.wheel.remaining_x = 0
                then
                  finish_locked (Presented);
                else
                  owner.wheel.last_status := Pending;
                  self.more := True;
                end if;
              end if;
            elsif result = Pending and then resumable then
              if owner.request_generation = owner.wheel.origin_request_generation and then
                 owner.published_generation = owner.wheel.origin_published_generation and then
                 owner.navigation.active and then not owner.navigation.in_flight and then
                 owner.navigation.owner_generation = self.request_id and then
                 owner.navigation.requested_delta = self.chunk_delta and then
                 owner.navigation.unit = self.unit and then
                 committed_viewport_is_compatible_locked (owner.all) and then
                 distance_scale_is_current_locked and then
                 Guiyom.Text_Document.current_revision (owner.document_hold) =
                   owner.published_document_revision
              then
                owner.wheel.last_status := Pending;
                self.more := True;
              else
                finish_locked (Stale);
              end if;
            else
              -- Viewport staging discards its candidate on budget exhaustion;
              -- unlike discovery Pending, it has no durable progress to resume.
              finish_locked (if result = Pending then Resource_Limited else result);
            end if;
          end if;
        exception
          when others =>
            Guiyom.Widget.release (token);
            acquired := False;
            raise;
        end;
        Guiyom.Widget.release (token);
        acquired := False;
      end if;
    end if;
    if self.measurement.uncertain or else self.measurement.layout /= null or else
       self.measurement.provider_acquired
    then
      raise Program_Error with "Text Editor: wheel returned with unsettled measurement ownership";
    end if;
    if not self.more then
      self.owner := null;
      Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
    end if;
  end run_blocking;

  function request_wheel_async
    (self : in out Object;
     session : not null Guiyom.Session.Context_Access;
     amount : Integer;
     unit : Guiyom.Events.Scroll_Unit := Guiyom.Events.Scroll_Lines;
     horizontal_amount : Integer := 0)
  return Boolean
  is
    widget : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'Unchecked_Access);
    token : Guiyom.Widget.Lock_Token;
    acquired : Boolean := False;
    retained : Boolean := False;
    reserved : Boolean := False;
    coalesced : Boolean := False;
    issued : Generation := NO_GENERATION;
    work : Wheel_Work_Access := null;
    item : Guiyom.Session_Internals.Blocking_Work_Item_Access := null;
    accepted : Boolean := False;
    transferred : Boolean := False;
    status : Clair.Status.Code;

    function direction (value : Integer) return Integer is
      (if value > 0 then 1 elsif value < 0 then -1 else 0);

    function compatible
      (value : Integer;
       previous : Integer)
    return Boolean is
      (value = 0 or else previous = 0 or else direction (value) = previous);

    procedure rollback (outcome : Viewport_Status) is
      local_token : Guiyom.Widget.Lock_Token;
      local_acquired : Boolean := False;
    begin
      if not reserved then
        return;
      end if;
      Guiyom.Widget.try_acquire (self, local_token, local_acquired);
      if local_acquired then
        if self.wheel.phase = Wheel_Reserving and then self.wheel.request_id = issued then
          self.wheel.phase := Wheel_Idle;
          self.wheel.remaining_y := 0;
          self.wheel.remaining_x := 0;
          self.wheel.last_status := outcome;
        end if;
        Guiyom.Widget.release (local_token);
      end if;
    end rollback;

    procedure release_rejected is
      owner : Text_Editor_Access;
    begin
      if work /= null then
        owner := work.owner;
        work.owner := null;
        if owner /= null then
          Guiyom.Widget.release_live (Guiyom.Widget.Widget_Access(owner));
        end if;
        Free_Wheel_Work (work);
      elsif retained then
        Guiyom.Widget.release_live (widget);
      end if;
      retained := False;
    end release_rejected;
  begin
    if (amount = 0 and then horizontal_amount = 0) or else
       Long_Long_Integer(amount) not in Wheel_Delta_Count or else
       Long_Long_Integer(horizontal_amount) not in Wheel_Delta_Count
    then
      return False;
    end if;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      return False;
    end if;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if acquired then
      begin
        if horizontal_amount /= 0 and then self.viewport_width = 0 then
          null;
        elsif self.wheel.phase = Wheel_Active then
          if self.wheel.unit = unit and then
             committed_viewport_is_compatible_locked (self) and then
             self.request_generation = self.wheel.origin_request_generation and then
             self.published_generation = self.wheel.origin_published_generation and then
             compatible (amount, self.wheel.direction_y) and then
             compatible (horizontal_amount, self.wheel.direction_x)
          then
            declare
              combined_y : constant Long_Long_Integer :=
                self.wheel.remaining_y + Long_Long_Integer(amount);
              combined_x : constant Long_Long_Integer :=
                self.wheel.remaining_x + Long_Long_Integer(horizontal_amount);
            begin
              if combined_y in Wheel_Delta_Count and then
                 combined_x in Wheel_Delta_Count
              then
                self.wheel.remaining_y := combined_y;
                self.wheel.remaining_x := combined_x;
                if amount /= 0 then
                  self.wheel.direction_y := direction (amount);
                end if;
                if horizontal_amount /= 0 then
                  self.wheel.direction_x := direction (horizontal_amount);
                end if;
                coalesced := True;
              end if;
            end;
          end if;
        elsif self.wheel.phase = Wheel_Idle and then
              not self.navigation.active and then
              committed_viewport_is_compatible_locked (self) and then
              self.wheel_issue_generation /= Generation'Last
        then
          self.wheel_issue_generation := self.wheel_issue_generation + 1;
          issued := self.wheel_issue_generation;
          self.wheel :=
            (phase => Wheel_Reserving, request_id => issued, unit => unit,
             remaining_y => Wheel_Delta_Count(amount),
             remaining_x => Wheel_Delta_Count(horizontal_amount),
             direction_x => direction (horizontal_amount),
             direction_y => direction (amount),
             origin_request_generation => self.request_generation,
             origin_published_generation => self.published_generation,
             last_status => Pending);
          reserved := True;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          acquired := False;
          raise;
      end;
      Guiyom.Widget.release (token);
      acquired := False;
    end if;
    if not reserved then
      release_rejected;
      return coalesced;
    end if;
    begin
      work := new Wheel_Work;
    exception
      when Storage_Error =>
        rollback (Resource_Limited);
        release_rejected;
        return False;
    end;
    work.owner := Text_Editor_Access'(self'Unchecked_Access);
    work.request_id := issued;
    work.unit := unit;
    retained := False;
    item := Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
    status := Guiyom.Session.Widget_Bridge.submit_blocking_work (session.all, item, accepted);
    if status /= Clair.Status.OK or else not accepted then
      rollback (if status = Clair.Status.INVALID_STATE then Closed else Resource_Limited);
      release_rejected;
      return False;
    end if;
    transferred := True;
    Guiyom.Widget.try_acquire (self, token, acquired);
    if acquired then
      if self.wheel.phase = Wheel_Reserving and then self.wheel.request_id = issued then
        self.wheel.phase := Wheel_Active;
      end if;
      Guiyom.Widget.release (token);
      acquired := False;
    end if;
    work.admission.admit;
    work := null;
    return True;
  exception
    when others =>
      if acquired then
        Guiyom.Widget.release (token);
      end if;
      if transferred then
        work.admission.admit;
        work := null;
      else
        rollback (Resource_Limited);
        release_rejected;
      end if;
      raise;
  end request_wheel_async;

  function prepare_distance_work_for_test
    (self : in out Object;
     amount : Integer;
     horizontal : Integer := 0)
  return Guiyom.Session_Internals.Blocking_Work_Item_Access
  is
    widget : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access'(self'Unchecked_Access);
    token : Guiyom.Widget.Lock_Token;
    work : Wheel_Work_Access := null;
    retained : Boolean := False;
  begin
    if amount = 0 or else
       Long_Long_Integer(amount) not in Wheel_Delta_Count or else
       Long_Long_Integer(horizontal) not in Wheel_Delta_Count
    then
      raise Program_Error with "Text Editor: invalid distance fixture pair";
    end if;
    retained := Guiyom.Widget.retain_live (widget);
    if not retained then
      raise Program_Error with "Text Editor: distance fixture needs a live Widget";
    end if;
    work := new Wheel_Work;
    self.acquire (token);
    begin
      if self.wheel.phase /= Wheel_Idle or else self.navigation.active or else
         not committed_viewport_is_compatible_locked (self) or else
         self.wheel_issue_generation = Generation'Last
      then
        raise Program_Error with "Text Editor: distance fixture needs an idle published viewport";
      end if;
      self.wheel_issue_generation := self.wheel_issue_generation + 1;
      self.wheel :=
        (phase => Wheel_Active, request_id => self.wheel_issue_generation,
         remaining_y => Wheel_Delta_Count(amount),
         remaining_x => Wheel_Delta_Count(horizontal),
         direction_x => (if horizontal > 0 then 1
                         elsif horizontal < 0 then -1 else 0),
         direction_y => (if amount > 0 then 1 else -1),
         unit => Guiyom.Events.Logical_Distance,
         origin_request_generation => self.request_generation,
         origin_published_generation => self.published_generation, last_status => Pending);
      work.owner := Text_Editor_Access'(self'Unchecked_Access);
      work.request_id := self.wheel_issue_generation;
      work.unit := Guiyom.Events.Logical_Distance;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    work.admission.admit;
    retained := False;
    return Guiyom.Session_Internals.Blocking_Work_Item_Access(work);
  exception
    when others =>
      if work /= null then
        Free_Wheel_Work (work);
      end if;
      if retained then
        Guiyom.Widget.release_live (widget);
      end if;
      raise;
  end prepare_distance_work_for_test;

  procedure dispose_distance_work_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access)
  is
    work : Wheel_Work_Access;
    status : Clair.Status.Code;
  begin
    if item = null then
      return;
    elsif not (item.all in Wheel_Work) then
      raise Program_Error with "Text Editor: foreign distance fixture ownership";
    end if;
    work := Wheel_Work_Access(item);
    -- Test-only explicit repair: caller disabled an injected failure known to
    -- have left the allocation and lease untouched. Production never retries.
    if work.measurement.layout /= null then
      status := work.measurement.factory.destroy_layout (work.measurement.layout);
      if status /= Clair.Status.OK or else work.measurement.layout /= null then
        raise Program_Error with "Text Editor: distance fixture layout repair failed";
      end if;
    end if;
    if work.measurement.provider_acquired then
      status := work.measurement.provider.release;
      if status /= Clair.Status.OK then
        raise Program_Error with "Text Editor: distance fixture provider repair failed";
      end if;
      work.measurement.provider_acquired := False;
    end if;
    work.measurement.uncertain := False;
    cancel_blocking_continuation (work.all);
    Free_Wheel_Work (work);
    item := null;
  end dispose_distance_work_for_test;

  overriding procedure on_mouse_wheel
    (self : in out Object;
     ev : access constant Guiyom.Events.Event)
  is
    window : Guiyom.Widget.Window.Handle;
    session : Guiyom.Session.Context_Access;
    accepted : Boolean;
    pragma Unreferenced (accepted);
  begin
    if (ev.wheel.delta_y = 0 and then ev.wheel.delta_x = 0) or else
       Long_Long_Integer(ev.wheel.delta_y) not in Wheel_Delta_Count or else
       Long_Long_Integer(ev.wheel.delta_x) not in Wheel_Delta_Count
    then
      return;
    end if;
    window := Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access'(self'Unchecked_Access));
    if window.is_null then
      return;
    end if;
    session := window.get_session;
    if session /= null then
      accepted := request_wheel_async
        (self, session, Integer(ev.wheel.delta_y), ev.wheel.unit,
         Integer(ev.wheel.delta_x));
    end if;
  end on_mouse_wheel;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
    pragma Unreferenced (repaint_needed);
  begin
    if scope = Guiyom.Widget.Keyboard_Input then return; end if;
    -- Includes an issued native request in the submit-to-publication gap,
    -- without revoking independently accepted keyboard/programmatic requests.
    self.pointer_retired_generation := self.caret_issue_generation;
    self.pointer_drag := Pointer_Drag_State'(others => <>);
    if self.pointer_caret_generation /= NO_GENERATION and then
      self.async_caret_generation = self.pointer_caret_generation and then
      self.caret_request_generation = self.pointer_caret_generation
    then
      self.caret_retired_generation := Generation'Max
        (self.caret_retired_generation, self.pointer_caret_generation);
      self.async_caret_generation := NO_GENERATION;
    end if;
    self.pointer_caret_generation := NO_GENERATION;
  end on_input_retired_locked;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    window           : Guiyom.Widget.Window.Handle;
    session          : Guiyom.Session.Context_Access;
    accepted         : Boolean;
    current          : Boolean;
    token            : Guiyom.Widget.Lock_Token;
    focus_transition : Guiyom.Widget.Focus_Transition;
    self_ref         : constant Guiyom.Widget.Widget_Access
                     := Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    if ev.button.which /= Guiyom.Events.Left then
      return;
    end if;

    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, current);
    if not current then return; end if;
    begin
      if self.is_focusable then
        Guiyom.Widget.request_widget_focus_locked
          (self, self_ref,
           transition => focus_transition,
           indicator_policy => Guiyom.Widget.Hide_Indicator);
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.complete_focus_transition (focus_transition);
    window := Guiyom.Widget.Window.find_owning_window (self_ref);
    if window.is_null then return; end if;

    session := window.get_session;
    if session /= null then
      request_caret_work_async
        (self, session, ev.button.x, ev.button.y,
         Guiyom.Events.No_Standard_Key, accepted,
         extend_selection => Guiyom.Events.is_standard_modifier_active
           (ev.button.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT),
         pointer_origin => pointer_context, drag_press => True);
    end if;
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding procedure on_mouse_motion
    (self : in out Object;
     ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
    admit : Boolean := False;
    accepted : Boolean;
    window : Guiyom.Widget.Window.Handle;
    session : Guiyom.Session.Context_Access;
  begin
    if pointer_context.mode /= Guiyom.Widget.Held_Motion then return; end if;
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    begin
      if self.pointer_drag.claim = pointer_context.claim then
        update_drag_point_locked (self, ev.motion.x, ev.motion.y);
        if coalesce_pointer_endpoint_locked
             (self, pointer_context.claim, ev.motion.x, ev.motion.y)
        then
          null;
        elsif self.pointer_drag.work = null then
          admit := self.pointer_drag.established and then
            caret_reveal_origin_is_current_locked
              (self, self.pointer_drag.requirements, token.target);
        end if;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    schedule_pointer_drag (self);
    if not admit then return; end if;
    window := Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access'(self'Unchecked_Access));
    if window.is_null then return; end if;
    session := window.get_session;
    if session /= null then
      request_caret_work_async
        (self, session, ev.motion.x, ev.motion.y,
         Guiyom.Events.No_Standard_Key, accepted, extend_selection => True,
         pointer_origin => pointer_context, drag_continue => True);
    end if;
  end on_mouse_motion;

  overriding procedure on_button_release
    (self : in out Object; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    if ev.button.which /= Guiyom.Events.Left then return; end if;
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, current);
    if not current then return; end if;
    if self.pointer_drag.claim = pointer_context.claim then
      self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
    end if;
    Guiyom.Widget.release (token);
  end on_button_release;

  overriding procedure on_temporal_detached_locked (self : in out Object) is
  begin
    self.pointer_drag.next_at := Ada.Real_Time.Time_Last;
  end on_temporal_detached_locked;

  overriding procedure on_pointer_repeat_tick
    (self : in out Object; context : Guiyom.Widget.Pointer_Context)
  is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
    due : Boolean := False;
    x, y : Guiyom.Coord := 0;
    window : Guiyom.Widget.Window.Handle;
    session : Guiyom.Session.Context_Access;
    accepted : Boolean;
  begin
    Guiyom.Widget.acquire_pointer_context (self, context, token, current);
    if not current then return; end if;
    begin
      if self.pointer_drag.claim = context.claim and then
         self.pointer_drag.next_at /= Ada.Real_Time.Time_Last and then
         self.pointer_drag.next_at <= Ada.Real_Time.Clock and then
         self.pointer_drag.work = null
      then
        due := self.pointer_drag.established and then
          caret_reveal_origin_is_current_locked
            (self, self.pointer_drag.requirements, token.target);
        if not due then self.pointer_drag.next_at := Ada.Real_Time.Time_Last; end if;
        x := self.pointer_drag.x;
        y := self.pointer_drag.y;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    if due then
      window := Guiyom.Widget.Window.find_owning_window
        (Guiyom.Widget.Widget_Access'(self'Unchecked_Access));
      if not window.is_null then
        session := window.get_session;
        if session /= null then
          request_caret_work_async
            (self, session, x, y, Guiyom.Events.No_Standard_Key, accepted,
             extend_selection => True, pointer_origin => context,
             drag_continue => True, auto_scroll => True);
        end if;
      end if;
    end if;
    -- Rejected allocation/Session admission preserves only the exact local
    -- intent, with one later retry opportunity and no retained idle worker.
    schedule_pointer_drag (self);
  end on_pointer_repeat_tick;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    cim_ev   : aliased constant Cim.CimKeyEvent :=
      build_cim_key_event (Cim.CIM_KEY_EVENT_PRESS, ev.key);
    key      : Guiyom.Events.Standard_Key := Guiyom.Events.No_Standard_Key;
    window   : Guiyom.Widget.Window.Handle;
    session  : Guiyom.Session.Context_Access;
    accepted : Boolean;
    self_ref : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    flush_cursor_rect_to_cim (self);
    if Guiyom.Widget.Text_Input_Cim.filter_key_event
         (self.cim_context, cim_ev'Unchecked_Access)
    then
      flush_cursor_rect_to_cim (self);
      return;
    end if;
    flush_cursor_rect_to_cim (self);

    if Guiyom.Events.is_standard_modifier_active
         (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_CTRL) or else
       Guiyom.Events.is_standard_modifier_active
         (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_ALT)
    then
      return;
    end if;

    if Guiyom.Events.is_standard_key (ev.key, Guiyom.Events.Standard_Left) then
      key := Guiyom.Events.Standard_Left;
    elsif Guiyom.Events.is_standard_key (ev.key, Guiyom.Events.Standard_Up) then
      key := Guiyom.Events.Standard_Up;
    elsif Guiyom.Events.is_standard_key (ev.key, Guiyom.Events.Standard_Right) then
      key := Guiyom.Events.Standard_Right;
    elsif Guiyom.Events.is_standard_key (ev.key, Guiyom.Events.Standard_Down) then
      key := Guiyom.Events.Standard_Down;
    elsif Guiyom.Events.is_standard_key
            (ev.key, Guiyom.Events.Standard_Backspace) or else
          Guiyom.Events.is_standard_key
            (ev.key, Guiyom.Events.Standard_Delete) or else
          Guiyom.Events.is_standard_key
            (ev.key, Guiyom.Events.Standard_Enter)
    then
      declare
        accepted_edit : constant Boolean :=
          accept_unconsumed_edit_key (self, ev.key.logical_key.standard);
        pragma Unreferenced (accepted_edit);
      begin
        null;
      end;
      return;
    else
      declare
        encoded : Clair.Unicode.UTF8.Encoded_Scalar;
      begin
        if Guiyom.Widget.Text_Input_Cim.encode_compatibility_text
             (ev.key, encoded)
        then
          declare
            accepted_text : constant Boolean :=
              accept_generated_text
                (self, encoded.bytes (1 .. encoded.length));
            pragma Unreferenced (accepted_text);
          begin
            null;
          end;
        end if;
      end;
      return;
    end if;

    window := Guiyom.Widget.Window.find_owning_window (self_ref);
    if window.is_null then
      return;
    end if;

    session := window.get_session;
    if session /= null then
      request_caret_key_async
        (self, session, key, accepted,
         Guiyom.Events.is_standard_modifier_active (ev.key.modifiers, Guiyom.Events.STANDARD_MOD_SHIFT));
    end if;
  end on_key_press;

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    cim_ev : aliased constant Cim.CimKeyEvent :=
      build_cim_key_event (Cim.CIM_KEY_EVENT_RELEASE, ev.key);
    consumed : Boolean;
    pragma Unreferenced (consumed);
  begin
    flush_cursor_rect_to_cim (self);
    consumed := Guiyom.Widget.Text_Input_Cim.filter_key_event
      (self.cim_context, cim_ev'Unchecked_Access);
    flush_cursor_rect_to_cim (self);
  end on_key_release;

  function text_input_focus_handler
    (target              : Guiyom.Widget.Widget_Access;
     owner_boundary      : Guiyom.Widget.Widget_Access;
     action              : Guiyom.Widget.Text_Input_Focus_Action;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch
  is
    self : Text_Editor_Access := null;
    token : Guiyom.Widget.Lock_Token;
    activation : Guiyom.Text_Input.Activation_Epoch
               := Guiyom.Text_Input.NO_ACTIVATION;
    provider_state : Guiyom.Widget.Text_Input_Provider_State
                   := Guiyom.Widget.Provider_Unreserved;
    provider_active : Boolean := False;
    detached_composition : Composition_State_Access := null;
    restage_seed : Viewport_Restage_Seed;

    function current_activation return Boolean is
      (self.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive and then
       self.is_focused and then token.target = owner_boundary and then
       self.activation_epoch = activation);
  begin
    if target = null or else not (target.all in Object'Class) then
      return Guiyom.Text_Input.NO_ACTIVATION;
    end if;
    self := Text_Editor_Access(target);

    if action /= Guiyom.Widget.Retire_Provider_Focus then
      self.acquire (token);
      begin
        activation := self.activation_epoch;
        if activation = Guiyom.Text_Input.NO_ACTIVATION or else
           owner_boundary = null or else not current_activation
        then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        end if;

        if action = Guiyom.Widget.Reserve_Provider_Focus then
          if expected_activation /= Guiyom.Text_Input.NO_ACTIVATION or else
             self.cim_provider_state /= Guiyom.Widget.Provider_Unreserved
          then
            raise Program_Error with "Text_Editor: duplicate provider owner";
          end if;
          self.cim_provider_state := Guiyom.Widget.Provider_Reserved;
          Guiyom.Widget.release (token);
          return activation;
        end if;

        if expected_activation /= activation or else
           self.cim_provider_state = Guiyom.Widget.Provider_Unreserved
        then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        elsif self.cim_provider_state = Guiyom.Widget.Provider_Entered then
          Guiyom.Widget.release (token);
          return activation;
        end if;
        notify_cursor_rect_to_cim_locked (self.all);
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      request_current_input_window_async (self.all);
      flush_cursor_rect_to_cim (self.all);

      self.acquire (token);
      begin
        if not current_activation then
          Guiyom.Widget.release (token);
          return Guiyom.Text_Input.NO_ACTIVATION;
        end if;
        -- From this point Focus_In may have taken effect even if it raises.
        -- The already-published Window hold owns exact retirement.
        self.cim_provider_state := Guiyom.Widget.Provider_Entered;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      Guiyom.Widget.Text_Input_Cim.set_focus (self.cim_context, True);
      flush_cursor_rect_to_cim (self.all);

      self.acquire (token);
      provider_active := current_activation;
      Guiyom.Widget.release (token);
      return (if provider_active
              then activation else Guiyom.Text_Input.NO_ACTIVATION);
    end if;

    self.acquire (token);
    begin
      provider_state := self.cim_provider_state;
      provider_active := provider_state /= Guiyom.Widget.Provider_Unreserved
        and then expected_activation /= Guiyom.Text_Input.NO_ACTIVATION
        and then self.activation_epoch = expected_activation;
      activation := self.activation_epoch;
      if provider_active and then
         provider_state = Guiyom.Widget.Provider_Entered
      then
        notify_cursor_rect_to_cim_locked (self.all);
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if not provider_active then
      return Guiyom.Text_Input.NO_ACTIVATION;
    end if;

    if provider_state = Guiyom.Widget.Provider_Entered then
      flush_cursor_rect_to_cim (self.all);
      Guiyom.Widget.Text_Input_Cim.set_focus (self.cim_context, False);
      self.acquire (token);
      if self.activation_epoch = activation then
        self.cim_provider_state := Guiyom.Widget.Provider_Reserved;
      end if;
      Guiyom.Widget.release (token);
      flush_cursor_rect_to_cim (self.all);
    end if;

    self.acquire (token);
    begin
      if self.activation_epoch /= activation then
        -- Context destruction may have completed while the foreign call
        -- drained. Never clear a replacement activation through this tail.
        Guiyom.Widget.release (token);
        return Guiyom.Text_Input.NO_ACTIVATION;
      end if;
      self.cim_provider_state := Guiyom.Widget.Provider_Unreserved;
      if not self.is_focused and then self.activation_epoch = activation then
        self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
        detached_composition := self.composition;
        self.composition := null;
        if detached_composition /= null then
          capture_viewport_restage_seed_locked
            (self.all, token,
             self.requested_first_line_start,
             Guiyom.Text_Document.NO_REVISION,
             restage_seed);
        end if;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    release_composition (detached_composition);
    if restage_seed.valid then
      request_viewport_restage_async (self.all, restage_seed);
    end if;
    self.repaint;
    return Guiyom.Text_Input.NO_ACTIVATION;
  end text_input_focus_handler;

  overriding function preflight_focus_state_locked
    (self    : in out Object;
     focused : Boolean)
  return Boolean is
  begin
    if focused and then not self.is_focused then
      if self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION then
        declare
          following : constant Guiyom.Text_Input.Activation_Epoch
                    := next_activation_epoch (self.next_activation_epoch);
          pragma Unreferenced (following);
        begin
          null;
        end;
      else
        -- Closing native callbacks still own this exact activation. A new
        -- focus request is unadmitted until provider retirement completes.
        return False;
      end if;
    end if;
    return True;
  end preflight_focus_state_locked;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    if focused then
      if not effects.was_focused then
        if self.activation_epoch = Guiyom.Text_Input.NO_ACTIVATION then
          if self.input_revision = Guiyom.Text_Input.Revision'Last then
            self.input_revision := Guiyom.Text_Input.INITIAL_REVISION;
          end if;
          self.activation_epoch      := self.next_activation_epoch;
          self.next_activation_epoch := self.next_activation_epoch + 1;
        end if;
        retire_caret_authority_locked (self);
      end if;
    else
      if effects.was_focused then retire_caret_authority_locked (self); end if;
      if self.cim_provider_state = Guiyom.Widget.Provider_Unreserved then
        self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
        effects.composition   := self.composition;
        self.composition      := null;
        effects.refresh_text  := effects.composition /= null;
      end if;
    end if;
    notify_cursor_rect_to_cim_locked (self);
  end commit_focus_state_locked;

  overriding procedure settle_focus_effects
    (self    : in out Object;
     effects : in out Guiyom.Widget.Focus_Effects)
  is
    refresh : constant Boolean := effects.refresh_text;
    failed, recorded : Boolean := False;
    first_error : Ada.Exceptions.Exception_Occurrence;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        failed := True;
        begin
          Ada.Exceptions.Save_Occurrence (first_error, failure);
          recorded := True;
        exception when others => null; end;
      else
        begin
          Guiyom.Widget.note_focus_failure
            (effects.failures, Guiyom.Widget.Focus_Effects_Cleanup, failure);
        exception when others => null; end;
      end if;
    end remember;

    procedure request_restage
      (anchor_hint          : Guiyom.Text_Document.Offset;
       initialize_request   : Boolean;
       focused_missing      : Boolean := False;
       use_requested_anchor : Boolean := False)
    is
      token    : Guiyom.Widget.Lock_Token;
      acquired : Boolean := False;
      seed     : Viewport_Restage_Seed;
      selected_anchor : Guiyom.Text_Document.Offset := anchor_hint;
      boundary_settled : aliased Boolean := True;
    begin
      Guiyom.Widget.try_acquire (self, token, acquired);
      if acquired then
        begin
          if focused_missing and then
             (not self.is_focused or else self.published_line_count /= 0)
          then
            Guiyom.Widget.release (token);
            acquired := False;
            return;
          end if;
          if use_requested_anchor or else
             (initialize_request and then
              self.request_generation /= NO_GENERATION)
          then
            -- A focus round trip invalidates the old input provenance.  If an
            -- unpublished request already exists, re-admit that exact current
            -- anchor instead of resetting application intent to byte zero.
            selected_anchor := self.requested_first_line_start;
          end if;
          capture_viewport_restage_seed_locked
            (self, token, selected_anchor,
             Guiyom.Text_Document.NO_REVISION, seed,
             initialize_request => initialize_request);
        exception
          when failure : others =>
            acquired := False;
            boundary_settled := False;
            begin
              Guiyom.Widget.release (token);
              boundary_settled := True;
            exception
              when cleanup_failure : others =>
                begin
                  Guiyom.Widget.note_focus_failure
                    (effects.failures, Guiyom.Widget.Focus_Effects_Cleanup,
                     cleanup_failure);
                exception when others => null; end;
            end;
            Ada.Exceptions.Reraise_Occurrence (failure);
        end;
        acquired := False;
        boundary_settled := False;
        Guiyom.Widget.release (token);
        boundary_settled := True;

        -- Invalid capture may still own an empty reservation after bounded
        -- retain saturation. The request settles that carrier too.
        request_viewport_restage_async (self, seed);
      end if;
    exception
      when failure : others =>
        remember (failure);
        note_restage_failure (seed, failure);
        if boundary_settled then
          begin
            release_viewport_restage_seed
              (self, seed, boundary_settled'Access);
          exception
            when cleanup_failure : others => remember (cleanup_failure);
          end;
        end if;
    end request_restage;
  begin
    effects.refresh_text := False;
    begin
      Guiyom.Widget.settle_focus_effects (Guiyom.Widget.Object(self), effects);
    exception
      when failure : others =>
        remember (failure);
    end;

    if refresh then
      request_restage
        (0,
         initialize_request   => False,
         use_requested_anchor => True);
    end if;

    -- The first real focus after arrangement is the natural application
    -- admission point for a previously unstaged editor.  The request helper
    -- commits only bounded scalar authority under LCBS and sends all source /
    -- layout work through the existing Session blocking-work owner.  Detached
    -- test/editor objects retain the historical explicit-staging behavior.
    if not Guiyom.Widget.Window.find_owning_window
      (Guiyom.Widget.Widget_Access'(self'Unchecked_Access)).is_null
    then
      request_restage
        (0, initialize_request => True, focused_missing => True);
    end if;

    if failed then
      if recorded then Ada.Exceptions.Reraise_Occurrence (first_error); end if;
      raise Program_Error with "Text Editor: focus settlement failed";
    end if;
  end settle_focus_effects;

  function layout_intrinsic_locked
    (self : Object; text_scale_factor : Guiyom.Rational_Scale)
    return Guiyom.Measure_Result
  is
    height : Guiyom.Extent := 0;
  begin
    if self.published_line_count /= 0 and then
       self.published_document_revision /=
         Guiyom.Text_Document.NO_REVISION and then
       self.published_factory_generation = self.factory_generation and then
       self.published_theme_generation = self.theme_generation and then
       self.published_text_scale_factor = text_scale_factor and then
       (presentation_transition_is_current (self) or else
        ((not self.published_projection_active or else
          (self.composition /= null and then
           self.published_input_revision = self.input_revision)) and then
         (self.published_projection_active or else self.composition = null)))
    then
      height := self.published_lines (1).height;
    end if;

    -- The viewport candidate is presentation state, not complete document
    -- geometry. Publishing its aggregate width/height as intrinsic content size
    -- would recreate the giant-content model rejected by TE-A3. One current line
    -- height remains the bounded minimum useful editor envelope.
    return
      (minimum   => (width => 0, height => height),
       preferred => (width => 0, height => height));
  end layout_intrinsic_locked;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result
  is
    pragma Unreferenced (constraints);
  begin
    return layout_intrinsic_locked (self, self.get_scales.text_scale_factor);
  end on_measure;

  procedure apply_layout_allocation_locked
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    new_width : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.width);
    new_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocated_rect.height);
  begin
    if self.viewport_width /= new_width or else self.viewport_height /= new_height then
      self.caret := Caret_State'(others => <>);
      self.cim_cursor_rect_pending := False;
    end if;
    self.viewport_width := new_width;
    self.viewport_height := new_height;
  end apply_layout_allocation_locked;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect) is
  begin
    apply_layout_allocation_locked (self, allocated_rect);
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    resource : Guiyom.Render_Resources.Paragraph_Reference;
    width      : constant Guiyom.Coord := self.get_width;
    height     : constant Guiyom.Coord := self.get_height;
    view_scale : constant Guiyom.Scale_Set := self.get_scales;
  begin
    if width <= 0 or else height <= 0 then
      return;
    end if;

    -- The document viewport remains opaque even without a staged paragraph.
    -- Paint only its allocated extent, independently of document length.
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action         => Guiyom.Render_Commands.Rect,
          rx             => 0, ry => 0,
          rw             => width, rh => height,
          r_fill_color   => self.get_theme.palette.view_background,
          r_border_color => Guiyom.COLOR_TRANSPARENT,
          r_border_width => 0));

    if self.published_line_count = 0 or else
       self.published_document_revision =
         Guiyom.Text_Document.NO_REVISION or else
       self.published_factory_generation /= self.factory_generation or else
       self.published_theme_generation /= self.theme_generation or else
       self.published_text_scale_factor /= view_scale.text_scale_factor or else
       self.published_viewport_width /= Guiyom.Widget.to_extent (width) or else
       self.published_viewport_height /= Guiyom.Widget.to_extent (height) or else
       (not presentation_transition_is_current (self) and then
        ((self.published_projection_active and then
          (self.composition = null or else
           self.published_input_revision /= self.input_revision)) or else
         (not self.published_projection_active and then self.composition /= null) or else
         (not self.published_projection_active and then
          self.published_composition_caret.valid))) or else
       Guiyom.Render_Resources.length (self.paragraph_resources) /=
         self.published_line_count
    then
      return;
    end if;

    batch.commands.append
      (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Save));
    batch.commands.append
      (Guiyom.Render_Commands.Command'
         (action => Guiyom.Render_Commands.Clip_Rect,
          cx => 0,
          cy => 0,
          cw => width,
          ch => height));

    begin
      for span of self.published_presentation_spans loop
        if span.kind = Composition_Highlight then
          batch.commands.Append
            (Guiyom.Render_Commands.Command'
               (action        => Guiyom.Render_Commands.Rect_As_Float,
                rx_f          => Float(viewport_x (span.x, self.horizontal_residual)),
                ry_f          => Float(span.y),
                rw_f          => Float(span.width),
                rh_f          => Float(span.line_height),
                rf_fill_color => span.color));
        end if;
      end loop;

      for index in 1 .. self.published_line_count loop
        Guiyom.Render_Resources.acquire
          (self.paragraph_resources, index, resource);
        begin
          declare
            line : Viewport_Line_State renames self.published_lines(index);
          begin
            if not self.published_projection_active and then self.published_selection.valid and then
               self.published_selection.input_revision = self.input_revision and then
               self.published_selection.source_selection = self.input_selection and then
               self.published_selection.document_revision = self.input_document_revision and then
               self.published_selection.document_revision = self.published_document_revision and then
               line.selection_span_count /= 0
            then
              declare
                rectangles : Guiyom.Render_Commands.Rectangle_Vectors.Vector;
              begin
                for offset in 0 .. line.selection_span_count - 1 loop
                  declare
                    span : Viewport_Presentation_Span renames
                      self.published_presentation_spans(line.selection_first_span + offset);
                  begin
                    if span.kind not in Committed_Selection | Selected_Line_Break or else span.y /= line.y then
                      raise Program_Error with "Text Editor: invalid published selection span";
                    end if;
                    rectangles.Append (Guiyom.Rect'
                      (x => span.x, y => 0, width => Guiyom.Coord(span.width),
                       height => Guiyom.Coord(span.line_height)));
                  end;
                end loop;
                Guiyom.Render_Commands.append_draw_selected_paragraph
                  (batch, resource, viewport_x (line.x, self.horizontal_residual), line.y, rectangles,
                   self.published_selection.background, self.published_selection.foreground);
              end;
            else
              Guiyom.Render_Commands.append_draw_paragraph
                (batch, resource, viewport_x (line.x, self.horizontal_residual), line.y);
            end if;
          end;
          Guiyom.Render_Resources.clear (resource);
        exception
          when others =>
            Guiyom.Render_Resources.clear (resource);
            raise;
        end;
      end loop;

      declare
        scale_value : constant Float :=
          Float(view_scale.display_scale.numerator) /
          Float(view_scale.display_scale.denominator);
        minimum_stroke : constant Float :=
          Float'Max (1.0, CARET_MINIMUM_PHYSICAL_WIDTH / scale_value);
      begin
        for span of self.published_presentation_spans loop
          if span.kind = Composition_Underline then
            declare
              stroke_height : constant Float :=
                Float'Min (Float(span.line_height), minimum_stroke);
            begin
              batch.commands.Append
                (Guiyom.Render_Commands.Command'
                   (action        => Guiyom.Render_Commands.Rect_As_Float,
                    rx_f          => Float(viewport_x (span.x, self.horizontal_residual)),
                    ry_f          => Float(span.y) +
                      Float(span.line_height) - stroke_height,
                    rw_f          => Float(span.width),
                    rh_f          => stroke_height,
                    rf_fill_color => span.color));
            end;
          end if;
        end loop;

        if self.published_projection_active and then
           self.is_focused and then
           self.published_composition_caret.valid
        then
          batch.commands.Append
            (Guiyom.Render_Commands.Command'
               (action        => Guiyom.Render_Commands.Rect_As_Float,
                rx_f          => Float(viewport_x (self.published_composition_caret.x, self.horizontal_residual)),
                ry_f          => Float(self.published_composition_caret.y),
                rw_f          => minimum_stroke,
                rh_f          => Float
                  (self.published_composition_caret.line_height),
                rf_fill_color => self.published_composition_caret.color));
        end if;

        if not self.published_projection_active and then
           self.is_focused and then self.caret.valid and then
           self.caret.published_generation = self.published_generation and then
           self.caret.document_revision = self.published_document_revision and then
           self.caret.height /= 0
        then
          batch.commands.Append
            (Guiyom.Render_Commands.Command'
               (action        => Guiyom.Render_Commands.Rect_As_Float,
                rx_f          => Float(self.caret.x),
                ry_f          => Float(self.caret.y),
                rw_f          => minimum_stroke,
                rh_f          => Float(self.caret.height),
                rf_fill_color => self.caret.color));
        end if;
      end;

      batch.commands.append
        (Guiyom.Render_Commands.Command'(action => Guiyom.Render_Commands.Restore));
    exception
      when others =>
        Guiyom.Render_Resources.clear (resource);
        raise;
    end;
  end on_draw;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access) is
  begin
    if self.layout_factory /= previous then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: text layout factory ownership mismatch";
    elsif self.factory_generation = Generation'Last then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: factory generation exhausted";
    end if;

    self.layout_factory      := current;
    self.factory_generation  := self.factory_generation + 1;
    self.vertical_goal := Vertical_Goal_State'(others => <>);
    self.caret := Caret_State'(others => <>);
    self.cim_cursor_rect_pending := False;
  end on_text_layout_factory_changed;

  overriding procedure invalidate_theme_cache_locked (self : in out Object) is
  begin
    if self.theme_generation = Generation'Last then
      raise Program_Error with
        "Guiyom.Widget.Text_Editor: Theme generation exhausted";
    end if;
    self.theme_generation := self.theme_generation + 1;
    self.vertical_goal := Vertical_Goal_State'(others => <>);
    self.caret := Caret_State'(others => <>);
    self.cim_cursor_rect_pending := False;
  end invalidate_theme_cache_locked;

  overriding function owned_resources_ready_for_finalize (self : in out Object) return Boolean is
    token : Guiyom.Widget.Lock_Token;
    ready : Boolean := True;
  begin
    self.acquire (token);
    begin
      if self.staging_faulted then
        raise Program_Error with "Text Editor: finalization encountered quarantined staging ownership";
      end if;
      for slot of self.staging_slots loop
        if slot.occupied then
          ready := False;
        end if;
      end loop;
      if not ready then
        self.staging_waiter := self.destroy_waiter;
        self.destroy_registered_waiter := self.destroy_waiter;
      else
        self.destroy_registered_waiter := Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return ready;
  end owned_resources_ready_for_finalize;

  overriding procedure on_finalize_owned_resources (self : in out Object) is
    token          : Guiyom.Widget.Lock_Token;
    first_failure  : Ada.Exceptions.Exception_Occurrence;
    failed         : Boolean := False;

    procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence (first_failure, failure);
        failed := True;
      end if;
    end remember;
  begin
    -- Close same-IC client admission before any callback-visible owner state is
    -- released. Cim destroy is the callback-lifetime quiescence boundary; if it
    -- fails, retain the document/composition resources for a resumable retry.
    Guiyom.Widget.Text_Input_Cim.close_admission (self.cim_context);
    self.acquire (token);
    begin
      self.is_focused := False;
      self.activation_epoch := Guiyom.Text_Input.NO_ACTIVATION;
      self.cim_cursor_rect_pending := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    Guiyom.Widget.Text_Input_Cim.destroy (self.cim_context);
    self.acquire (token);
    self.cim_provider_state := Guiyom.Widget.Provider_Unreserved;
    Guiyom.Widget.release (token);

    begin
      Guiyom.Render_Resources.clear (self.paragraph_resources);
    exception
      when failure : others =>
        remember (failure);
    end;

    begin
      self.published_presentation_spans.Clear;
      self.published_composition_caret := (others => <>);
      self.published_selection := (others => <>);
    exception
      when failure : others =>
        remember (failure);
    end;

    begin
      release_composition (self.composition);
    exception
      when failure : others =>
        remember (failure);
    end;

    begin
      Guiyom.Text_Document.release (self.document_hold);
    exception
      when failure : others =>
        remember (failure);
    end;

    if failed then
      Ada.Exceptions.Reraise_Occurrence (first_failure);
    end if;
  end on_finalize_owned_resources;

end Guiyom.Widget.Text_Editor;
