-- ============================================================================
-- guiyom-window_control.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

-- Backend-neutral Window control values shared by application-visible events,
-- backend extension contracts, and the internal transition protocol. This
-- package owns no mutable state and defines no transition authority.
package Guiyom.Window_Control is

  type Control_Revision is new Interfaces.Unsigned_64;
  INITIAL_CONTROL_REVISION : constant Control_Revision := 0;

  subtype Size_Control_Revision is Guiyom.Window_Size_Control_Revision;
  INITIAL_SIZE_CONTROL_REVISION : constant Size_Control_Revision :=
    Guiyom.INITIAL_WINDOW_SIZE_CONTROL_REVISION;

  type Position_Control_Revision is new Interfaces.Unsigned_64;
  INITIAL_POSITION_CONTROL_REVISION : constant Position_Control_Revision := 0;

  type Configuration_Revision is new Interfaces.Unsigned_64;
  INITIAL_CONFIGURATION_REVISION : constant Configuration_Revision := 0;

  subtype Surface_Observation_Sequence is
    Guiyom.Window_Surface_Observation_Sequence;
  INITIAL_SURFACE_OBSERVATION_SEQUENCE : constant
    Surface_Observation_Sequence :=
      Guiyom.INITIAL_WINDOW_SURFACE_OBSERVATION_SEQUENCE;

  type Command_Identity is record
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    revision : Control_Revision := INITIAL_CONTROL_REVISION;
  end record;

  type Visibility_Snapshot is record
    identity        : Command_Identity;
    visible         : Boolean := False;
    modal           : Boolean := False;
    parent_handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
  end record;

  subtype Client_Maximum_Kind is Guiyom.Client_Maximum_Kind;
  Unbounded_Client_Maximum : constant Client_Maximum_Kind :=
    Guiyom.Unbounded_Client_Maximum;
  Finite_Client_Maximum : constant Client_Maximum_Kind :=
    Guiyom.Finite_Client_Maximum;
  subtype Client_Maximum is Guiyom.Client_Maximum;
  subtype Client_Axis_Limits is Guiyom.Client_Axis_Limits;
  subtype Client_Size_Limits is Guiyom.Client_Size_Limits;
  DEFAULT_CLIENT_SIZE_LIMITS : constant Client_Size_Limits :=
    Guiyom.DEFAULT_CLIENT_SIZE_LIMITS;
  subtype Optional_Client_Size is Guiyom.Optional_Client_Size;

  -- Surface logical extent availability is distinct from native size-control
  -- intent. An explicitly observed zero extent therefore remains representable.
  type Optional_Logical_Size
    (present : Boolean := False)
  is record
    case present is
      when False =>
        null;
      when True =>
        value : Guiyom.Size;
    end case;
  end record;

  type Optional_Physical_Size
    (present : Boolean := False)
  is record
    case present is
      when False =>
        null;
      when True =>
        value : Guiyom.Physical_Size;
    end case;
  end record;

  type Surface_Configuration is record
    revision : Configuration_Revision :=
      INITIAL_CONFIGURATION_REVISION;
    scales : Guiyom.Scale_Set := (others => Guiyom.UNIT_SCALE);
    logical_client_size : Optional_Logical_Size;
    physical_render_size : Optional_Physical_Size;
    presentation_available : Boolean := False;
  end record;

  -- Immutable strict-content admission evidence, never a live Widget reference.
  type Content_Readiness is record
    required : Boolean := False;
    ready : Boolean := False;
    source_generation : Interfaces.Unsigned_64 := 0;
    observation_sequence : Surface_Observation_Sequence := 0;
    configuration_revision : Guiyom.Window_Control.Configuration_Revision := 0;
    physical_extent : Guiyom.Physical_Size := (width => 0, height => 0);
  end record;

  subtype Surface_Observation is Guiyom.Window_Surface_Observation;

  type Pending_Client_Size_Request
    (present : Boolean := False)
  is record
    case present is
      when False =>
        null;
      when True =>
        value    : Guiyom.Size;
        revision : Size_Control_Revision;
    end case;
  end record;

  type Size_Control_Snapshot is record
    handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    revision       : Size_Control_Revision := INITIAL_SIZE_CONTROL_REVISION;
    requested_size : Pending_Client_Size_Request;
    limits         : Client_Size_Limits := DEFAULT_CLIENT_SIZE_LIMITS;
    resizable      : Boolean := True;
    fixed_anchor   : Optional_Client_Size;
  end record;

  type Position_Target_Kind is
    (Logical_Position, Anchored_Position, Invalidated_Anchor);

  -- One position authority, including revision-bearing cancellation. Native
  -- anchors never round-trip through caller-selected logical display scales.
  type Position_Target
    (kind : Position_Target_Kind := Logical_Position) is record
    case kind is
      when Logical_Position =>
        x : Guiyom.Coord := 0;
        y : Guiyom.Coord := 0;
      when Anchored_Position =>
        anchor : Guiyom.Desktop_Anchor;
      when Invalidated_Anchor =>
        null;
    end case;
  end record;

  type Optional_Position_Target
    (present : Boolean := False)
  is record
    case present is
      when False =>
        null;
      when True =>
        value : Position_Target;
    end case;
  end record;

  type Position_Control_Snapshot is record
    handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    revision : Position_Control_Revision := INITIAL_POSITION_CONTROL_REVISION;
    target   : Optional_Position_Target;
  end record;

end Guiyom.Window_Control;
