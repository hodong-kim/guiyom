-- ============================================================================
-- guiyom-protocol-window_control.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Window_Control;
with Guiyom.Protocol.Widget_Lifecycle;

package Guiyom.Protocol.Window_Control is

  use type Guiyom.Protocol.Widget_Lifecycle.State;

  -- Window control transition protocol.
  --
  -- This package owns no Window state and acquires no synchronization object.
  -- The caller must hold the effective Window LCBS boundary before invoking any
  -- procedure whose name ends in _locked.
  --
  -- Guiyom.Window_Handle already contains the resource-slot generation.  The
  -- Visibility and size-control revisions order independent command streams
  -- within one handle lifetime.  Configuration revision orders committed
  -- Surface observations independently from both command domains.
  -- Backend-neutral Window control values are owned by Guiyom.Window_Control.
  -- This protocol package adds validation and LCBS transition/commit authority.
  subtype Control_Revision is Guiyom.Window_Control.Control_Revision;
  subtype Size_Control_Revision is Guiyom.Window_Control.Size_Control_Revision;
  subtype Position_Control_Revision is
    Guiyom.Window_Control.Position_Control_Revision;
  subtype Configuration_Revision is Guiyom.Window_Control.Configuration_Revision;
  subtype Surface_Observation_Sequence is
    Guiyom.Window_Control.Surface_Observation_Sequence;

  INITIAL_CONTROL_REVISION : constant Control_Revision :=
    Guiyom.Window_Control.INITIAL_CONTROL_REVISION;
  INITIAL_SIZE_CONTROL_REVISION : constant Size_Control_Revision :=
    Guiyom.Window_Control.INITIAL_SIZE_CONTROL_REVISION;
  INITIAL_POSITION_CONTROL_REVISION : constant Position_Control_Revision :=
    Guiyom.Window_Control.INITIAL_POSITION_CONTROL_REVISION;
  INITIAL_CONFIGURATION_REVISION : constant Configuration_Revision :=
    Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION;
  INITIAL_SURFACE_OBSERVATION_SEQUENCE : constant
    Surface_Observation_Sequence :=
      Guiyom.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;

  subtype Command_Identity is Guiyom.Window_Control.Command_Identity;
  subtype Visibility_Snapshot is Guiyom.Window_Control.Visibility_Snapshot;

  subtype Client_Maximum_Kind is Guiyom.Window_Control.Client_Maximum_Kind;
  Unbounded_Client_Maximum : constant Client_Maximum_Kind :=
    Guiyom.Window_Control.Unbounded_Client_Maximum;
  Finite_Client_Maximum : constant Client_Maximum_Kind :=
    Guiyom.Window_Control.Finite_Client_Maximum;
  subtype Client_Maximum is Guiyom.Window_Control.Client_Maximum;
  subtype Client_Axis_Limits is Guiyom.Window_Control.Client_Axis_Limits;
  subtype Client_Size_Limits is Guiyom.Window_Control.Client_Size_Limits;
  DEFAULT_CLIENT_SIZE_LIMITS : constant Client_Size_Limits :=
    Guiyom.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
  subtype Optional_Client_Size is Guiyom.Window_Control.Optional_Client_Size;
  subtype Optional_Logical_Size is Guiyom.Window_Control.Optional_Logical_Size;
  subtype Optional_Physical_Size is Guiyom.Window_Control.Optional_Physical_Size;
  subtype Surface_Configuration is Guiyom.Window_Control.Surface_Configuration;
  subtype Surface_Observation is Guiyom.Window_Control.Surface_Observation;
  subtype Pending_Client_Size_Request is
    Guiyom.Window_Control.Pending_Client_Size_Request;
  subtype Size_Control_Snapshot is Guiyom.Window_Control.Size_Control_Snapshot;
  subtype Position_Target is Guiyom.Window_Control.Position_Target;
  subtype Optional_Position_Target is
    Guiyom.Window_Control.Optional_Position_Target;
  subtype Position_Control_Snapshot is
    Guiyom.Window_Control.Position_Control_Snapshot;

  function is_valid (configuration : Surface_Configuration) return Boolean;
  procedure validate (configuration : Surface_Configuration);

  function is_renderable (configuration : Surface_Configuration) return Boolean;

  function is_valid (observation : Surface_Observation) return Boolean;
  procedure validate (observation : Surface_Observation);

  function compose_scales
    (display_scale     : Guiyom.Rational_Scale;
     text_scale_factor : Guiyom.Rational_Scale) return Guiyom.Scale_Set;

  function is_valid (limits : Client_Size_Limits) return Boolean;
  procedure validate (limits : Client_Size_Limits);

  function is_valid_native_client_size (size : Guiyom.Size) return Boolean;

  function is_within_limits
    (size   : Guiyom.Size;
     limits : Client_Size_Limits) return Boolean;

  procedure validate (snapshot : Size_Control_Snapshot);

  procedure validate (snapshot : Position_Control_Snapshot);

  procedure commit_surface_configuration_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     current                 : in out Surface_Configuration;
     scales                  : Guiyom.Scale_Set;
     logical_client_size     : Optional_Logical_Size;
     physical_render_size    : Optional_Physical_Size;
     presentation_available : Boolean;
     changed                 : out Boolean);

  procedure commit_surface_observation_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     current                 : in out Surface_Configuration;
     last_sequence           : in out Surface_Observation_Sequence;
     current_size_control_revision : Size_Control_Revision;
     pending                 : in out Pending_Client_Size_Request;
     observation             : Surface_Observation;
     accepted                : out Boolean;
     configuration_changed   : out Boolean;
     layout_changed          : out Boolean);

  -- Commits a visibility request and captures every value required to create
  -- the corresponding Show_Window or Hide_Window command.
  --
  -- A repeated visibility request still receives a new revision because an
  -- already-visible Show request may retain command-level semantics such as an
  -- activation request.  changed reports only whether logical visibility was
  -- modified and may be used independently for repaint scheduling.
  procedure commit_visibility_locked
    (lifecycle         : Guiyom.Protocol.Widget_Lifecycle.State;
     handle            : Guiyom.Window_Handle;
     revision          : in out Control_Revision;
     visible           : in out Boolean;
     modal             : Boolean;
     parent_handle     : Guiyom.Window_Handle;
     activation_mode   : Guiyom.Activation_Mode;
     requested_visible : Boolean;
     snapshot          : out Visibility_Snapshot;
     changed           : out Boolean);

  -- Updates modal policy captured by a subsequent visibility command. A
  -- changed modal relationship is admitted only while the Window is hidden;
  -- policy-only mutation does not consume the DCTR control revision.
  procedure commit_modal_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     visible                 : Boolean;
     modal                   : in out Boolean;
     requested_modal         : Boolean;
     changed                 : out Boolean);

  -- Updates the activation policy captured by a subsequent explicit Show.
  -- Policy-only mutation does not consume the DCTR control revision.
  procedure commit_activation_locked
    (lifecycle       : Guiyom.Protocol.Widget_Lifecycle.State;
     activation_mode : in out Guiyom.Activation_Mode;
     requested_mode  : Guiyom.Activation_Mode;
     changed         : out Boolean);

  procedure commit_client_size_request_locked
    (lifecycle     : Guiyom.Protocol.Widget_Lifecycle.State;
     handle        : Guiyom.Window_Handle;
     revision      : in out Size_Control_Revision;
     pending       : in out Pending_Client_Size_Request;
     limits        : Client_Size_Limits;
     resizable     : Boolean;
     fixed_anchor  : in out Optional_Client_Size;
     requested     : Guiyom.Size;
     snapshot      : out Size_Control_Snapshot);

  procedure commit_size_limits_locked
    (lifecycle    : Guiyom.Protocol.Widget_Lifecycle.State;
     handle       : Guiyom.Window_Handle;
     revision     : in out Size_Control_Revision;
     pending      : Pending_Client_Size_Request;
     limits       : in out Client_Size_Limits;
     resizable    : Boolean;
     fixed_anchor : Optional_Client_Size;
     requested    : Client_Size_Limits;
     snapshot     : out Size_Control_Snapshot;
     changed      : out Boolean);

  procedure commit_resizable_locked
    (lifecycle    : Guiyom.Protocol.Widget_Lifecycle.State;
     handle       : Guiyom.Window_Handle;
     revision     : in out Size_Control_Revision;
     pending      : Pending_Client_Size_Request;
     observed     : Optional_Logical_Size;
     initial      : Guiyom.Size;
     limits       : Client_Size_Limits;
     resizable    : in out Boolean;
     fixed_anchor : in out Optional_Client_Size;
     requested    : Boolean;
     snapshot     : out Size_Control_Snapshot;
     changed      : out Boolean);

  procedure capture_size_control_locked
    (lifecycle    : Guiyom.Protocol.Widget_Lifecycle.State;
     handle       : Guiyom.Window_Handle;
     revision     : Size_Control_Revision;
     pending      : Pending_Client_Size_Request;
     limits       : Client_Size_Limits;
     resizable    : Boolean;
     fixed_anchor : Optional_Client_Size;
     snapshot     : out Size_Control_Snapshot);

  procedure commit_position_request_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : in out Position_Control_Revision;
     target    : in out Optional_Position_Target;
     x         : Guiyom.Coord;
     y         : Guiyom.Coord;
     snapshot  : out Position_Control_Snapshot);

  procedure commit_anchor_request_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle : Guiyom.Window_Handle;
     revision : in out Position_Control_Revision;
     target : in out Optional_Position_Target;
     anchor : Guiyom.Desktop_Anchor;
     invalidate : Boolean;
     snapshot : out Position_Control_Snapshot);

  procedure capture_position_control_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : Position_Control_Revision;
     target    : Optional_Position_Target;
     snapshot  : out Position_Control_Snapshot);

  procedure observe_client_size_locked
    (lifecycle       : Guiyom.Protocol.Widget_Lifecycle.State;
     revision        : Size_Control_Revision;
     pending         : in out Pending_Client_Size_Request;
     observed        : in out Optional_Logical_Size;
     size            : Guiyom.Size;
     applied_revision : Size_Control_Revision;
     layout_changed  : out Boolean);

  -- Captures the identity of a Destroy_Window command after logical lifecycle
  -- transition to Destroying but before the handle is cleared from the Window.
  procedure capture_destroy_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : in out Control_Revision;
     identity  : out Command_Identity);

end Guiyom.Protocol.Window_Control;
