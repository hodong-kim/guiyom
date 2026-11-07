-- ============================================================================
-- guiyom.ads
-- Copyright (c) 2025,2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;
private with System;

package Guiyom is
  pragma preelaborate;

  ----------------------------------------------------------------------------
  -- [HiDPI Core] Coordinate System
  ----------------------------------------------------------------------------

  -- Pure 64-bit logical integer coordinate
  type Coord is new Interfaces.Integer_64;

  -- [Safety 1] denominator safety: strictly positive to prevent Division by
  -- Zero
  subtype Positive_64 is Interfaces.Integer_64
    range 1 .. Interfaces.Integer_64'last;

  -- Exact positive rational scale.  Invalid external observations can be
  -- represented temporarily and must be rejected before publication or use.
  type Rational_Scale is record
    numerator   : Interfaces.Integer_64 := 1;
    denominator : Positive_64           := 1;
  end record;

  UNIT_SCALE : constant Rational_Scale := (1, 1);

  function is_valid (scale : Rational_Scale) return Boolean;
  procedure validate (scale : Rational_Scale);

  -- Physical-pixel coordinates remain 64-bit until a concrete backend performs
  -- its own checked narrowing to a native API type.
  type Physical_Coord is new Interfaces.Integer_64;
  subtype Physical_Extent is
    Physical_Coord range 0 .. Physical_Coord'last;

  -- Default typographic scale and mathematical constants.
  DEFAULT_FONT_SIZE : constant Coord := 14;
  -- Default logical scroll distance for one mouse-wheel tick.
  DEFAULT_SCROLL_STEP : constant Coord := 40;
  PHI               : constant       := 1.6180339887498948482;

  ----------------------------------------------------------------------------
  -- [Geometric Structures]
  ----------------------------------------------------------------------------

  -- Representation of a 2D axis-aligned rectangle in logical space.
  type Rect is record
    x : Coord := 0;
    y : Coord := 0;
    width  : Coord := 0;
    height : Coord := 0;
  end record;

  -- Immutable native decoration intent for an ordinary top-level Window.
  type Window_Decoration_Mode is (Decorated, Undecorated);

  -- Backend-neutral semantic role selected once at Window creation.
  type Window_Creation_Role is
    (Ordinary_Window,
     Non_Activating_Auxiliary_Window,
     Ordinary_Menu_Window);

  -- One strong creation policy crosses DCTR/LCBS/EBRA. Auxiliary presentation does
  -- not expose independently mutable native-hint booleans.
  type Window_Creation_Policy
    (role : Window_Creation_Role := Ordinary_Window)
  is record
    case role is
      when Ordinary_Window =>
        decoration_mode : Window_Decoration_Mode := Decorated;
      when Non_Activating_Auxiliary_Window | Ordinary_Menu_Window =>
        null;
    end case;
  end record;

  DEFAULT_WINDOW_CREATION_POLICY : constant Window_Creation_Policy :=
    (role => Ordinary_Window, decoration_mode => Decorated);

  -- Result of querying the finite logical desktop area usable for ordinary
  -- top-level placement at one logical desktop point.  `Unavailable` means the
  -- backend supports the query but no valid area can be resolved for that
  -- point/current environment; `Unsupported` means the selected backend does
  -- not implement this contract; `Failed` reports a native/environment query
  -- failure.  `area` is meaningful only for `Available`.
  type Usable_Area_Query_Status is
    (Usable_Area_Available,
     Usable_Area_Unavailable,
     Usable_Area_Unsupported,
     Usable_Area_Failed);

  type Usable_Area_Query_Result is record
    status : Usable_Area_Query_Status := Usable_Area_Unsupported;
    area   : Rect := (others => 0);
  end record;

  -- Representation of a rectangle in physical device coordinates.
  type Physical_Rect is record
    x : Physical_Coord := 0;
    y : Physical_Coord := 0;
    width  : Physical_Extent := 0;
    height : Physical_Extent := 0;
  end record;

  -- Exact dimensions of a physical raster target.  This type is deliberately
  -- distinct from logical Size even when both currently use integer extents.
  -- Copied coordinate provenance, not an owning handle. Imported anchors are
  -- valid only while their source Session storage remains alive and for the
  -- captured Display incarnation. Platform importers define the native space.
  type Desktop_Anchor is private;
  NO_DESKTOP_ANCHOR : constant Desktop_Anchor;

  type Anchor_Import_Status is
    (Anchor_Available, Anchor_Unavailable, Anchor_Unsupported, Anchor_Failed);
  type Anchor_Import_Result is record
    status : Anchor_Import_Status := Anchor_Unavailable;
    anchor : Desktop_Anchor;
  end record;

  type Physical_Size is record
    width  : Physical_Extent := 0;
    height : Physical_Extent := 0;
  end record;

  -- Non-negative logical extent used for measured dimensions.
  subtype Extent is Coord range 0 .. Coord'last;

  -- Geometric dimensions in logical coordinate space.
  type Size is record
    width  : Extent := 0;
    height : Extent := 0;
  end record;

  -- Persistent native Window client-size limits. These application-facing
  -- values describe policy only; Window_Control owns revision/order semantics.
  type Client_Maximum_Kind is
    (Unbounded_Client_Maximum,
     Finite_Client_Maximum);

  type Client_Maximum
    (kind : Client_Maximum_Kind := Unbounded_Client_Maximum)
  is record
    case kind is
      when Unbounded_Client_Maximum =>
        null;
      when Finite_Client_Maximum =>
        value : Extent;
    end case;
  end record;

  type Client_Axis_Limits is record
    minimum : Extent := 0;
    maximum : Client_Maximum :=
      (kind => Unbounded_Client_Maximum);
  end record;

  type Client_Size_Limits is record
    horizontal : Client_Axis_Limits;
    vertical   : Client_Axis_Limits;
  end record;

  DEFAULT_CLIENT_SIZE_LIMITS : constant Client_Size_Limits :=
    (horizontal =>
       (minimum => 0,
        maximum => (kind => Unbounded_Client_Maximum)),
     vertical =>
       (minimum => 0,
        maximum => (kind => Unbounded_Client_Maximum)));

  type Optional_Client_Size
    (present : Boolean := False)
  is record
    case present is
      when False =>
        null;
      when True =>
        value : Size;
    end case;
  end record;

  -- Immutable native Window surface observation carried by resize events.
  -- The value is backend-neutral; Window_Control owns validation and commit
  -- semantics while Events owns application-visible delivery.
  type Window_Size_Control_Revision is new Interfaces.Unsigned_64;
  INITIAL_WINDOW_SIZE_CONTROL_REVISION : constant
    Window_Size_Control_Revision := 0;

  type Window_Surface_Observation_Sequence is new Interfaces.Unsigned_64;
  INITIAL_WINDOW_SURFACE_OBSERVATION_SEQUENCE : constant
    Window_Surface_Observation_Sequence := 0;

  type Window_Surface_Observation is record
    -- Exact Display lifetime; zero is an unqualified synthetic observation.
    source_generation : Interfaces.Unsigned_64 := 0;
    -- Negative receipt, cleared by content admission or Hide.
    rejected_show_revision : Interfaces.Unsigned_64 := 0;
    sequence : Window_Surface_Observation_Sequence :=
      INITIAL_WINDOW_SURFACE_OBSERVATION_SEQUENCE;
    -- Native scale observations are intentionally bounded to signed 32-bit
    -- components rather than widening the fixed Event payload. Canonical
    -- committed scales are widened to Rational_Scale before use.
    display_scale_numerator       : Interfaces.Integer_32 := 1;
    display_scale_denominator     : Interfaces.Integer_32 := 1;
    text_scale_factor_numerator   : Interfaces.Integer_32 := 1;
    text_scale_factor_denominator : Interfaces.Integer_32 := 1;
    logical_extent_available  : Boolean := False;
    logical_width             : Interfaces.Integer_64 := 0;
    logical_height            : Interfaces.Integer_64 := 0;
    physical_extent_available : Boolean := False;
    physical_width            : Interfaces.Integer_64 := 0;
    physical_height           : Interfaces.Integer_64 := 0;
    presentation_available    : Boolean := False;
    applied_size_control_revision : Window_Size_Control_Revision :=
      INITIAL_WINDOW_SIZE_CONTROL_REVISION;
  end record
  with convention => c_pass_by_copy;

  -- Checked integer snapping operations.  Callers select the rounding purpose
  -- explicitly; general drawing is not required to snap to this integer grid.
  function to_physical_floor
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord;

  function to_physical_ceiling
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord;

  function to_physical_nearest
    (logical : Coord;
     scale   : Rational_Scale) return Physical_Coord;

  -- Converts an observed physical coordinate back to logical space using
  -- checked nearest rounding.  Exact halves round away from zero.
  function to_logical_nearest
    (physical : Physical_Coord;
     scale    : Rational_Scale) return Coord;

  function to_physical_extent_ceiling
    (logical : Extent;
     scale   : Rational_Scale) return Physical_Extent;

  -- Converts rectangle edges independently, rounding the minimum edges down
  -- and maximum edges up so the physical result conservatively covers the
  -- complete logical rectangle.
  function to_physical_rect_outward
    (logical : Rect;
     scale   : Rational_Scale) return Physical_Rect;

  --! Persistent per-axis size intent.  Absence and explicit finite values
  --! are represented by state rather than numeric sentinels.
  type Optional_Extent_Kind is (Unspecified_Extent, Finite_Extent);

  type Optional_Extent
    (kind : Optional_Extent_Kind := Unspecified_Extent)
  is record
    case kind is
      when Unspecified_Extent =>
        null;
      when Finite_Extent =>
        value : Extent;
    end case;
  end record;

  type Policy_Maximum_Kind is
    (Unspecified_Maximum,
     Finite_Maximum,
     Unbounded_Maximum);

  type Policy_Maximum
    (kind : Policy_Maximum_Kind := Unspecified_Maximum)
  is record
    case kind is
      when Unspecified_Maximum | Unbounded_Maximum =>
        null;
      when Finite_Maximum =>
        value : Extent;
    end case;
  end record;

  type Axis_Size_Policy is record
    minimum   : Optional_Extent := (kind => Unspecified_Extent);
    preferred : Optional_Extent := (kind => Unspecified_Extent);
    maximum   : Policy_Maximum := (kind => Unspecified_Maximum);
  end record;

  type Size_Policy is record
    horizontal : Axis_Size_Policy;
    vertical   : Axis_Size_Policy;
  end record;

  DEFAULT_SIZE_POLICY : constant Size_Policy :=
    (horizontal =>
       (minimum   => (kind => Unspecified_Extent),
        preferred => (kind => Unspecified_Extent),
        maximum   => (kind => Unspecified_Maximum)),
     vertical =>
       (minimum   => (kind => Unspecified_Extent),
        preferred => (kind => Unspecified_Extent),
        maximum   => (kind => Unspecified_Maximum)));

  --! Return a policy with finite minimum values on both axes.
  function minimum_size
    (width  : Extent;
     height : Extent) return Size_Policy;

  --! Return a policy with finite preferred values on both axes.
  function preferred_size
    (width  : Extent;
     height : Extent) return Size_Policy;

  --! Return a policy with finite maximum values on both axes.
  function maximum_size
    (width  : Extent;
     height : Extent) return Size_Policy;

  --! Set minimum, preferred, and maximum to one finite size.
  function fixed_size
    (width  : Extent;
     height : Extent) return Size_Policy;

  --! Validate the explicit ordering relations on both policy axes.
  function is_valid (policy : Size_Policy) return Boolean;
  procedure validate (policy : Size_Policy);

  -- Explicit upper bound for one measured axis.  Unbounded is represented by
  -- state rather than a numeric sentinel.
  type Limit_Kind is (Finite, Unbounded);

  type Extent_Limit (kind : Limit_Kind := Unbounded) is record
    case kind is
      when Finite =>
        value : Extent;
      when Unbounded =>
        null;
    end case;
  end record;

  type Axis_Constraints is record
    minimum : Extent := 0;
    maximum : Extent_Limit := (kind => Unbounded);
  end record;

  type Measure_Constraints is record
    horizontal : Axis_Constraints;
    vertical   : Axis_Constraints;
  end record;

  type Measure_Result is record
    minimum   : Size;
    preferred : Size;
  end record;

  function finite_limit (value : Extent) return Extent_Limit;
  function unbounded_limit return Extent_Limit;

  function is_valid (constraints : Measure_Constraints) return Boolean;
  procedure validate (constraints : Measure_Constraints);

  function is_valid (result : Measure_Result) return Boolean;
  procedure validate (result : Measure_Result);

  -- The Scale Trinity in Rational Form
  type Scale_Set is record
    display_scale     : Rational_Scale;
    text_scale_factor : Rational_Scale;
    font_scale        : Rational_Scale;
  end record;

  DEFAULT_SCALE : constant Scale_Set :=
    (display_scale     => (2, 1),
     text_scale_factor => (1, 1),
     font_scale        => (2, 1));

  -- Computes the minimal bounding box containing the union of two rects.
  function union_rect
    (a : Rect;
     b : Rect)
  return Rect;

  ----------------------------------------------------------------------------
  -- [Visual & Rendering]
  ----------------------------------------------------------------------------

  type Color_RGBA is record
    red   : Interfaces.Unsigned_8;
    green : Interfaces.Unsigned_8;
    blue  : Interfaces.Unsigned_8;
    alpha : Interfaces.Unsigned_8;
  end record;

  COLOR_TRANSPARENT : constant Color_RGBA := (0, 0, 0, 0);
  COLOR_BLACK       : constant Color_RGBA := (0, 0, 0, 255);
  COLOR_WHITE       : constant Color_RGBA := (255, 255, 255, 255);

  type Renderer_Kind is (Skia, Cairo, Software, None);

  ----------------------------------------------------------------------------
  -- [System Limits & Handles]
  ----------------------------------------------------------------------------

  -- Fixed per-Runtime active Session-lease capacity. Besides bounding Runtime
  -- lifecycle accounting, this bounds one embedded raster-capacity waiter per
  -- Session without adding a dynamically growing Runtime registry.
  MAX_RUNTIME_SESSIONS : constant := 1024;

  -- Fixed per-Session capacity; do not replace this bound with implicit growth.
  -- Keep bounded window state small enough for multi-Session caller stacks.
  MAX_WINDOW_HANDLES : constant := 1024;

  type Window_Handle is new Interfaces.Unsigned_64;
  NULL_WINDOW_HANDLE : constant Window_Handle := 0;

  -- Session-local public Window identity.  This is deliberately distinct from
  -- the Display/native Window_Handle generation domain.
  type Window_Identity is new Interfaces.Unsigned_64;
  NULL_WINDOW_IDENTITY : constant Window_Identity := 0;

  -- Controls whether showing a native window should request activation.
  type Activation_Mode is
    (Activate,
     No_Activate);

  -- Thresholds for resource reclamation and bounded event storage/batches.
  -- MAX_EVENTS_PER_CYCLE does not define Session callback admission; Session
  -- host-loop callbacks use their own processing-opportunity contract.
  GC_THRESHOLD         : constant := 512;
  MAX_EVENTS_PER_CYCLE : constant := 64;

  MAX_FRAMES_IN_FLIGHT : constant := 4;
  type Frame_Index is mod MAX_FRAMES_IN_FLIGHT;

  -- Configured raster-allocation byte ceiling carried by one immutable
  -- Runtime generation. It is independent of physical raster extent limits.
  subtype Raster_Allocation_Byte_Count is Interfaces.Unsigned_64;
  DEFAULT_RASTER_ALLOCATION_BYTE_BUDGET :
    constant Raster_Allocation_Byte_Count := 1_073_741_824;

  -- A binary semaphore for thread-safe mutual exclusion.
  protected type Mutex is
    entry lock;
    procedure unlock;
  private
    is_locked : Boolean := False;
  end Mutex;

private

  type Anchor_Space_Kind is (No_Anchor_Space, X11_Root_Pixels);
  type Desktop_Anchor is record
    space : Anchor_Space_Kind := No_Anchor_Space;
    source_session : System.Address := System.Null_Address;
    source_generation : Interfaces.Unsigned_64 := 0;
    native_root : Interfaces.Unsigned_32 := 0;
    rectangle : Physical_Rect;
  end record;
  NO_DESKTOP_ANCHOR : constant Desktop_Anchor := (others => <>);

  -- Atomic 64-bit word stored in a display present slot.
  --
  -- The word encodes a non-zero validity bit, a window-resource generation, and
  -- a renderer frame-buffer index.  Present slots keep only the latest
  -- committed frame per logical window slot.
  type Present_Slot_Word is new Interfaces.Unsigned_64
  with atomic => True, volatile => True;

end Guiyom;
