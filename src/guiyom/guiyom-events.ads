-- ============================================================================
-- guiyom-events.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.IO;
with Clair.Bounded_Queue;
with Clair.Status;
private with Guiyom.Wakeup;
with Interfaces;
with Guiyom.Window_Control;
with Interfaces.C;
with System;

package Guiyom.Events is

  type Event_Type is
    (None,
     -- Native surface creation has completed.
     Window_Realized,
     -- Redraw is required because the window content became stale.
     Window_Redraw_Needed,
     Window_Close,
     Window_Resize,
     Mouse_Button_Press,
     Mouse_Button_Release,
     Mouse_Wheel,
     Mouse_Motion,
     Mouse_Enter,
     Mouse_Leave,
     -- Input was cancelled by the system rather than released normally.
     Mouse_Cancel,
     Key_Press,
     Key_Release,
     -- A source explicitly cancelled this individual key transition.
     Key_Cancel,
     Focus_In,
     Focus_Out,
     -- Session input continuity was lost; held input state is invalid.
     Input_Reset,
     -- Periodic recovery event.
     Recovery_Tick,
     -- Critical backend or display failure.
     System_Error)
  with convention => c;

  type Mouse_Button_Kind is
    (Left,
     Middle,
     Right,
     Other)
  with convention => c;

  type Event_Source is
    (Synthetic_Input,
     Native_Input)
  with convention => c;

  type Input_Model_Id is new Interfaces.Unsigned_64;
  type Input_Model_Value is new Interfaces.Unsigned_64;

  NO_INPUT_MODEL : constant Input_Model_Id := 0;

  -- Stable Guiyom-owned schema identities.  A value identifies the meaning of
  -- one bounded observation, not the Display backend which produced it.
  X11_SOURCE_KEY_MODEL_V1 : constant Input_Model_Id := 1;
  XKB_LOGICAL_KEY_MODEL_V1 : constant Input_Model_Id := 2;
  X11_CORE_MODIFIER_MODEL_V1 : constant Input_Model_Id := 3;
  EVDEV_SOURCE_KEY_MODEL_V1 : constant Input_Model_Id := 4;

  -- XKB modifier schema V1 bit order:
  --   0..7  = Shift, Lock, Control, Mod1, Mod2, Mod3, Mod4, Mod5
  --   8..15 = NumLock, Alt, LevelThree, LevelFive, Meta, Super, Hyper,
  --           ScrollLock
  -- A producer must leave a bit out of model_known when its active/inactive
  -- state cannot be established without conflating overlapping virtual maps.
  XKB_MODIFIER_MODEL_V1 : constant Input_Model_Id := 5;
  WIN32_SOURCE_KEY_MODEL_V1 : constant Input_Model_Id := 6;
  WIN32_LOGICAL_KEY_MODEL_V1 : constant Input_Model_Id := 7;
  WIN32_MODIFIER_MODEL_V1 : constant Input_Model_Id := 8;

  -- Retired Windows character-as-key compatibility schema.  Keep the stable
  -- identity as an ABI/documentation tombstone; no production source emits it.
  WIN32_CHARACTER_COMPAT_MODEL_V1 : constant Input_Model_Id := 9;

  -- AppKit virtual keyCode; single Unicode scalar from charactersIgnoringModifiers
  -- (Shift still applies); device-independent NSEvent modifier flags, respectively.
  -- Empty or multi-scalar strings have no logical-model observation. Modifier V1
  -- defines bits 16..23 only; Command remains model-specific, distinct from Ctrl.
  COCOA_SOURCE_KEY_MODEL_V1 : constant Input_Model_Id := 10;
  COCOA_LOGICAL_KEY_MODEL_V1 : constant Input_Model_Id := 11;
  COCOA_MODIFIER_MODEL_V1 : constant Input_Model_Id := 12;

  type Observation_Coverage is
    (Unavailable,
     Partial,
     Complete)
  with convention => c;
  for Observation_Coverage'size use Interfaces.C.unsigned'size;

  -- Relation to the containing key or button transition, when proven by
  -- the source; ingress-copy order alone does not establish that relation.
  type Modifier_State_Position is
    (Relation_Unspecified,
     Before_Transition,
     After_Transition)
  with convention => c;
  for Modifier_State_Position'size use Interfaces.C.unsigned'size;

  type Standard_Modifier_Mask is new Interfaces.Unsigned_32;

  STANDARD_MOD_SHIFT : constant Standard_Modifier_Mask := 16#01#;
  STANDARD_MOD_CTRL  : constant Standard_Modifier_Mask := 16#02#;
  STANDARD_MOD_ALT   : constant Standard_Modifier_Mask := 16#04#;
  STANDARD_MOD_ALL   : constant Standard_Modifier_Mask :=
    STANDARD_MOD_SHIFT or STANDARD_MOD_CTRL or STANDARD_MOD_ALT;

  type Standard_Key is
    (No_Standard_Key,
     Standard_Backspace,
     Standard_Tab,
     Standard_Enter,
     Standard_Escape,
     Standard_Space,
     Standard_Home,
     Standard_Left,
     Standard_Up,
     Standard_Right,
     Standard_Down,
     Standard_End,
     Standard_Delete,
     Standard_Shift,
     Standard_Control,
     Standard_Alt)
  with convention => c;
  for Standard_Key'size use Interfaces.C.unsigned'size;

  type Source_Key_Observation is record
    model_id : Input_Model_Id := NO_INPUT_MODEL;
    value    : Input_Model_Value := 0;
  end record
  with convention => c_pass_by_copy;

  type Logical_Key_Observation is record
    standard : Standard_Key := No_Standard_Key;
    model_id : Input_Model_Id := NO_INPUT_MODEL;
    value    : Input_Model_Value := 0;
    coverage : Observation_Coverage := Unavailable;
  end record
  with convention => c_pass_by_copy;

  type Modifier_Observation is record
    standard_known  : Standard_Modifier_Mask := 0;
    standard_active : Standard_Modifier_Mask := 0;
    model_id        : Input_Model_Id := NO_INPUT_MODEL;
    model_known     : Interfaces.Unsigned_64 := 0;
    model_active    : Interfaces.Unsigned_64 := 0;
    model_coverage  : Observation_Coverage := Unavailable;
    state_position  : Modifier_State_Position := Relation_Unspecified;
  end record
  with convention => c_pass_by_copy;

  function is_valid (value : Source_Key_Observation) return Boolean;

  function is_valid (value : Logical_Key_Observation) return Boolean;

  function is_valid (value : Modifier_Observation) return Boolean;

  function is_standard_modifier_active
    (value    : Modifier_Observation;
     modifier : Standard_Modifier_Mask)
  return Boolean;

  type Mouse_Button_Event is record
    x     : Guiyom.Coord;
    y     : Guiyom.Coord;
    which : Mouse_Button_Kind;
    -- Immutable ingress observation; unknown is not observed inactive.
    modifiers : Modifier_Observation;
  end record
  with convention => c_pass_by_copy;

  type Scroll_Unit is (Scroll_Lines, Logical_Distance) with Convention => C;
  for Scroll_Unit'size use Interfaces.C.unsigned'size;

  -- Positive deltas advance content offsets. Logical_Distance uses the same
  -- logical space as Widget geometry; it is independent of raster density and
  -- the consumer's line/row step. Fractional native units are accumulated by
  -- the observing backend before publishing integer coordinates.
  type Mouse_Wheel_Event is record
    x       : Guiyom.Coord;
    y       : Guiyom.Coord;
    delta_x : Guiyom.Coord;
    delta_y : Guiyom.Coord;
    unit    : Scroll_Unit := Scroll_Lines;
  end record
  with convention => c_pass_by_copy;

  type Mouse_Motion_Event is record
    x : Guiyom.Coord;
    y : Guiyom.Coord;
  end record
  with convention => c_pass_by_copy;

  -- Scalar provenance for immutable native creation completion. This is not
  -- queue sequence, visibility or presentation authority.
  type Window_Realized_Event is record
    source_generation : Interfaces.Unsigned_64 := 0;
    attempt : Interfaces.Unsigned_64 := 0;
  end record
  with convention => c_pass_by_copy;

  type Window_Resize_Event is record
    observation : Guiyom.Window_Surface_Observation;
  end record
  with convention => c_pass_by_copy;

  type Key_Event is record
    source_key  : Source_Key_Observation;
    logical_key : Logical_Key_Observation;
    modifiers   : Modifier_Observation;
  end record
  with convention => c_pass_by_copy;

  function is_valid (value : Key_Event) return Boolean;

  function is_standard_key
    (value : Key_Event;
     key   : Standard_Key)
  return Boolean;

  type System_Error_Event is record
    code     : Integer;
    is_fatal : Boolean;
  end record
  with convention => c_pass_by_copy;

  pragma warnings (off, "discriminated record has no direct equivalent in C");

  type Event (kind : Event_Type := None) is record
    window_id : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    timestamp : Long_Long_Integer := 0;
    source    : Event_Source := Synthetic_Input;
    -- A native text service consumed the default key action. Listeners still
    -- receive the complete key observation; Widgets must not edit/traverse twice.
    text_service_consumed : Boolean := False;

    -- Framework-issued monotonically increasing sequence number.
    sequence_id : Interfaces.Unsigned_64 := 0;

    -- Native anchored presentation authority, independent of queue/recovery
    -- sequence_id. Zero is unqualified, not a wildcard for anchored input.
    presentation_revision : Guiyom.Window_Control.Control_Revision := 0;

    case kind is
      when Mouse_Button_Press | Mouse_Button_Release =>
        button : Mouse_Button_Event;

      when Mouse_Wheel =>
        wheel : Mouse_Wheel_Event;

      when Window_Realized =>
        realized : Window_Realized_Event;

      when Window_Resize =>
        resize : Window_Resize_Event;

      when Mouse_Motion =>
        motion : Mouse_Motion_Event;

      when Mouse_Enter | Mouse_Leave | Focus_In | Focus_Out =>
        null;

      when Key_Press | Key_Release | Key_Cancel =>
        key : Key_Event;

      when System_Error =>
        error : System_Error_Event;

      when others =>
        null;
    end case;
  end record
  with convention => c_pass_by_copy;

  pragma warnings (on);

  package Queue is

    type Context is limited private;

    -- Queue-lifetime FIFO delivery identity, independent of recovery causality
    -- sequence_id. Dispatch completion is not asynchronous editor completion.
    subtype Delivery_Id is Interfaces.Unsigned_64;
    NO_DELIVERY : constant Delivery_Id := 0;

    function initialize
      (self              : in out Context;
       capacity          : Natural;
       reserved_capacity : Natural := 0)
    return Clair.Status.Code;

    function finalize (self : in out Context) return Clair.Status.Code;

    function enqueue
      (self    : in out Context;
       item    : in Event;
       success : out Boolean)
    return Clair.Status.Code;

    function enqueue
      (self     : in out Context;
       item     : in Event;
       success  : out Boolean;
       delivery : out Delivery_Id) return Clair.Status.Code;

    -- Uses capacity reserved from ordinary producers. This admission path is
    -- restricted to durable Window_Realized lifecycle completion retries.
    function enqueue_reserved
      (self    : in out Context;
       item    : in Event;
       success : out Boolean)
    return Clair.Status.Code;

    -- On source failure and again after its backend quiesces, make queued
    -- native observations inert without removing FIFO positions or advancing
    -- delivery credits. Synthetic input and FIFO/lifecycle positions survive.
    -- The Session calls this before admitting replacement native resources.
    procedure invalidate_native_observations (self : in out Context);

    function dequeue
      (self    : in out Context;
       item    : out Event;
       success : out Boolean)
    return Clair.Status.Code;

    function dequeue
      (self     : in out Context;
       item     : out Event;
       success  : out Boolean;
       delivery : out Delivery_Id) return Clair.Status.Code;

    -- The single consumer calls this after dispatch, outside its Widget locks.
    -- Identities belong only to this initialized Queue lifetime.
    procedure complete_delivery (self : in out Context; delivery : Delivery_Id);
    function delivery_completed
      (self : in out Context; delivery : Delivery_Id) return Boolean;

    -- Signals a processing opportunity without adding a queue item.
    function signal (self : in out Context) return Clair.Status.Code;

    -- Signals only when no queued item already owns the processing
    -- opportunity. This keeps signal-only work coalesced with FIFO readiness.
    function signal_if_empty (self : in out Context) return Clair.Status.Code;

    function get_event_fd (self : Context) return Clair.IO.Descriptor;

    -- Native-handle targets expose the borrowed queue wakeup handle here.
    -- Descriptor-based targets return Null_Address.
    function get_native_handle (self : Context) return System.Address;

  private

    package Storage is new Clair.Bounded_Queue (Event);

    type Context is limited record
      mutex              : Guiyom.Mutex;
      queue              : Storage.Context;
      wakeup             : Guiyom.Wakeup.Context;
      capacity           : Natural := 0;
      reserved_capacity  : Natural := 0;
      is_initialized     : Boolean := False;
      admitted_delivery  : Delivery_Id := NO_DELIVERY;
      dequeued_delivery  : Delivery_Id := NO_DELIVERY;
      completed_delivery : Delivery_Id := NO_DELIVERY;
    end record;

  end Queue;

end Guiyom.Events;
