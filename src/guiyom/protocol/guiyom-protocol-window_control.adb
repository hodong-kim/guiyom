-- ============================================================================
-- guiyom-protocol-window_control.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Window_Control is

  use type Guiyom.Window_Control.Position_Target_Kind;

  use type Interfaces.Integer_32;
  use type Interfaces.Integer_64;
  use type Guiyom.Window_Control.Control_Revision;
  use type Guiyom.Window_Control.Position_Control_Revision;
  use type Guiyom.Window_Control.Configuration_Revision;
  use type Guiyom.Window_Control.Optional_Logical_Size;
  use type Guiyom.Window_Control.Optional_Physical_Size;

  function greatest_common_divisor
    (left  : Interfaces.Integer_64;
     right : Interfaces.Integer_64) return Interfaces.Integer_64
  is
    a    : Interfaces.Integer_64 := left;
    b    : Interfaces.Integer_64 := right;
    rest : Interfaces.Integer_64;
  begin
    while b /= 0 loop
      rest := a rem b;
      a    := b;
      b    := rest;
    end loop;
    return a;
  end greatest_common_divisor;

  function compose_scales
    (display_scale     : Guiyom.Rational_Scale;
     text_scale_factor : Guiyom.Rational_Scale) return Guiyom.Scale_Set
  is
    display_num : Interfaces.Integer_64 := display_scale.numerator;
    display_den : Interfaces.Integer_64 :=
      Interfaces.Integer_64(display_scale.denominator);
    text_num : Interfaces.Integer_64 := text_scale_factor.numerator;
    text_den : Interfaces.Integer_64 :=
      Interfaces.Integer_64(text_scale_factor.denominator);
    divisor : Interfaces.Integer_64;
  begin
    Guiyom.validate (display_scale);
    Guiyom.validate (text_scale_factor);

    divisor := greatest_common_divisor (display_num, text_den);
    display_num := display_num / divisor;
    text_den    := text_den / divisor;

    divisor := greatest_common_divisor (text_num, display_den);
    text_num   := text_num / divisor;
    display_den := display_den / divisor;

    if display_num > Interfaces.Integer_64'last / text_num or else
       display_den > Interfaces.Integer_64'last / text_den
    then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: scale product exceeds exact range";
    end if;

    return
      (display_scale     => display_scale,
       text_scale_factor => text_scale_factor,
       font_scale        =>
         (numerator => display_num * text_num,
          denominator =>
            Guiyom.Positive_64(display_den * text_den)));
  end compose_scales;

  procedure require_alive_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State) is
  begin
    if lifecycle /= Guiyom.Protocol.Widget_Lifecycle.Alive then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: " &
        "control transition requires an Alive window";
    end if;
  end require_alive_locked;

  procedure require_valid_handle_locked (handle : Guiyom.Window_Handle) is
  begin
    if handle = Guiyom.NULL_WINDOW_HANDLE then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: " &
        "control transition requires a valid window handle";
    end if;
  end require_valid_handle_locked;

  procedure advance_revision_locked (revision : in out Control_Revision) is
  begin
    if revision = Control_Revision'last then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: control revision exhausted";
    end if;

    revision := revision + 1;
  end advance_revision_locked;

  procedure advance_size_revision_locked
    (revision : in out Size_Control_Revision) is
  begin
    if revision = Size_Control_Revision'last then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: size-control revision exhausted";
    end if;

    revision := revision + 1;
  end advance_size_revision_locked;

  procedure advance_position_revision_locked
    (revision : in out Position_Control_Revision) is
  begin
    if revision = Position_Control_Revision'last then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: position-control revision exhausted";
    end if;

    revision := revision + 1;
  end advance_position_revision_locked;

  procedure advance_configuration_revision_locked
    (revision : in out Configuration_Revision) is
  begin
    if revision = Configuration_Revision'last then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: configuration revision exhausted";
    end if;

    revision := revision + 1;
  end advance_configuration_revision_locked;

  function is_valid_axis (axis : Client_Axis_Limits) return Boolean is
  begin
    case axis.maximum.kind is
      when Unbounded_Client_Maximum =>
        return True;
      when Finite_Client_Maximum =>
        return axis.maximum.value > 0 and then
          axis.minimum <= axis.maximum.value;
    end case;
  end is_valid_axis;

  function is_valid (limits : Client_Size_Limits) return Boolean is
  begin
    return is_valid_axis (limits.horizontal) and then
      is_valid_axis (limits.vertical);
  end is_valid;

  procedure validate (limits : Client_Size_Limits) is
  begin
    if not is_valid (limits) then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: invalid client-size limits";
    end if;
  end validate;

  function is_valid_native_client_size (size : Guiyom.Size) return Boolean is
  begin
    return size.width > 0 and then size.height > 0;
  end is_valid_native_client_size;

  function is_positive_physical_size (size : Guiyom.Physical_Size)
  return Boolean is
  begin
    return size.width > 0 and then size.height > 0;
  end is_positive_physical_size;

  function scales_are_coherent (scales : Guiyom.Scale_Set) return Boolean is
  begin
    if not Guiyom.is_valid (scales.display_scale) or else
       not Guiyom.is_valid (scales.text_scale_factor) or else
       not Guiyom.is_valid (scales.font_scale)
    then
      return False;
    end if;

    declare
      expected : constant Guiyom.Scale_Set :=
        compose_scales (scales.display_scale, scales.text_scale_factor);
    begin
      return expected.font_scale.numerator =
        scales.font_scale.numerator and then
        expected.font_scale.denominator = scales.font_scale.denominator;
    end;
  exception
    when Constraint_Error =>
      return False;
  end scales_are_coherent;

  function is_renderable (configuration : Surface_Configuration)
  return Boolean is
  begin
    return scales_are_coherent (configuration.scales) and then
      configuration.presentation_available and then
      configuration.logical_client_size.present and then
      configuration.physical_render_size.present and then
      is_valid_native_client_size
        (configuration.logical_client_size.value) and then
      is_positive_physical_size (configuration.physical_render_size.value);
  end is_renderable;

  function is_valid (configuration : Surface_Configuration) return Boolean is
  begin
    if not scales_are_coherent (configuration.scales) then
      return False;
    elsif configuration.presentation_available and then
          not is_renderable (configuration)
    then
      return False;
    end if;

    return True;
  end is_valid;

  procedure validate (configuration : Surface_Configuration) is
  begin
    if not is_valid (configuration) then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: invalid Surface configuration";
    end if;
  end validate;

  function is_valid (observation : Surface_Observation) return Boolean is
  begin
    if observation.sequence = INITIAL_SURFACE_OBSERVATION_SEQUENCE or else
       observation.display_scale_numerator <= 0 or else
       observation.display_scale_denominator <= 0 or else
       observation.text_scale_factor_numerator <= 0 or else
       observation.text_scale_factor_denominator <= 0
    then
      return False;
    elsif observation.logical_extent_available then
      if observation.logical_width < 0 or else
         observation.logical_height < 0
      then
        return False;
      end if;
    elsif observation.logical_width /= 0 or else
          observation.logical_height /= 0
    then
      return False;
    end if;

    if observation.physical_extent_available then
      if observation.physical_width < 0 or else
         observation.physical_height < 0
      then
        return False;
      end if;
    elsif observation.physical_width /= 0 or else
          observation.physical_height /= 0
    then
      return False;
    end if;

    if observation.presentation_available and then
       (not observation.logical_extent_available or else
        not observation.physical_extent_available or else
        observation.logical_width <= 0 or else
        observation.logical_height <= 0 or else
        observation.physical_width <= 0 or else
        observation.physical_height <= 0)
    then
      return False;
    end if;

    return True;
  end is_valid;

  procedure validate (observation : Surface_Observation) is
  begin
    if not is_valid (observation) then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: invalid Surface observation";
    end if;
  end validate;

  function within_axis
    (value  : Guiyom.Extent;
     limits : Client_Axis_Limits) return Boolean is
  begin
    if value < limits.minimum then
      return False;
    end if;

    case limits.maximum.kind is
      when Unbounded_Client_Maximum =>
        return True;
      when Finite_Client_Maximum =>
        return value <= limits.maximum.value;
    end case;
  end within_axis;

  function is_within_limits
    (size   : Guiyom.Size;
     limits : Client_Size_Limits) return Boolean is
  begin
    return within_axis (size.width, limits.horizontal) and then
      within_axis (size.height, limits.vertical);
  end is_within_limits;

  procedure validate (snapshot : Size_Control_Snapshot) is
  begin
    require_valid_handle_locked (snapshot.handle);
    validate (snapshot.limits);

    if snapshot.requested_size.present then
      if not is_valid_native_client_size
               (snapshot.requested_size.value)
        or else not is_within_limits
                      (snapshot.requested_size.value, snapshot.limits)
        or else snapshot.requested_size.revision =
                  INITIAL_SIZE_CONTROL_REVISION
        or else snapshot.requested_size.revision > snapshot.revision
      then
        raise Constraint_Error with
          "Guiyom.Protocol.Window_Control: invalid pending size request";
      end if;
    end if;

    if snapshot.resizable then
      if snapshot.fixed_anchor.present then
        raise Constraint_Error with
          "Guiyom.Protocol.Window_Control: resizable snapshot has anchor";
      end if;
    elsif not snapshot.fixed_anchor.present or else
          not is_valid_native_client_size (snapshot.fixed_anchor.value)
    then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: fixed snapshot needs an anchor";
    end if;
  end validate;

  procedure validate (snapshot : Position_Control_Snapshot) is
  begin
    if snapshot.target.present then
      require_valid_handle_locked (snapshot.handle);
      if snapshot.revision = INITIAL_POSITION_CONTROL_REVISION then
        raise Constraint_Error with
          "Guiyom.Protocol.Window_Control: position target requires a revision";
      end if;
      if snapshot.target.value.kind = Guiyom.Window_Control.Anchored_Position and then
         snapshot.target.value.anchor = Guiyom.NO_DESKTOP_ANCHOR
      then
        raise Constraint_Error with "Guiyom.Protocol.Window_Control: empty anchor";
      end if;
    elsif snapshot.revision /= INITIAL_POSITION_CONTROL_REVISION then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: position revision requires a target";
    end if;
  end validate;

  procedure capture_size_control_locked
    (lifecycle    : Guiyom.Protocol.Widget_Lifecycle.State;
     handle       : Guiyom.Window_Handle;
     revision     : Size_Control_Revision;
     pending      : Pending_Client_Size_Request;
     limits       : Client_Size_Limits;
     resizable    : Boolean;
     fixed_anchor : Optional_Client_Size;
     snapshot     : out Size_Control_Snapshot) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);

    snapshot :=
      (handle         => handle,
       revision       => revision,
       requested_size => pending,
       limits         => limits,
       resizable      => resizable,
       fixed_anchor   => fixed_anchor);
    validate (snapshot);
  end capture_size_control_locked;

  procedure commit_position_request_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : in out Position_Control_Revision;
     target    : in out Optional_Position_Target;
     x         : Guiyom.Coord;
     y         : Guiyom.Coord;
     snapshot  : out Position_Control_Snapshot) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    advance_position_revision_locked (revision);
    target := (present => True, value =>
      (kind => Guiyom.Window_Control.Logical_Position, x => x, y => y));
    snapshot := (handle => handle, revision => revision, target => target);
    validate (snapshot);
  end commit_position_request_locked;

  procedure commit_anchor_request_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle : Guiyom.Window_Handle;
     revision : in out Position_Control_Revision;
     target : in out Optional_Position_Target;
     anchor : Guiyom.Desktop_Anchor;
     invalidate : Boolean;
     snapshot : out Position_Control_Snapshot) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    if not invalidate and then anchor = Guiyom.NO_DESKTOP_ANCHOR then
      raise Constraint_Error with "Guiyom.Protocol.Window_Control: empty anchor";
    end if;
    advance_position_revision_locked (revision);
    if invalidate then
      target := (present => True,
                 value => (kind => Guiyom.Window_Control.Invalidated_Anchor));
    else
      target := (present => True,
                 value => (kind => Guiyom.Window_Control.Anchored_Position,
                           anchor => anchor));
    end if;
    snapshot := (handle => handle, revision => revision, target => target);
    validate (snapshot);
  end commit_anchor_request_locked;

  procedure capture_position_control_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : Position_Control_Revision;
     target    : Optional_Position_Target;
     snapshot  : out Position_Control_Snapshot) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    snapshot := (handle => handle, revision => revision, target => target);
    validate (snapshot);
  end capture_position_control_locked;

  procedure commit_surface_configuration_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     current                 : in out Surface_Configuration;
     scales                  : Guiyom.Scale_Set;
     logical_client_size     : Optional_Logical_Size;
     physical_render_size    : Optional_Physical_Size;
     presentation_available : Boolean;
     changed                 : out Boolean)
  is
    candidate : Surface_Configuration :=
      (revision                => current.revision,
       scales                  => scales,
       logical_client_size     => logical_client_size,
       physical_render_size    => physical_render_size,
       presentation_available => presentation_available);
  begin
    require_alive_locked (lifecycle);
    validate (candidate);

    changed :=
      current.scales /= candidate.scales or else
      current.logical_client_size /= candidate.logical_client_size or else
      current.physical_render_size /= candidate.physical_render_size or else
      current.presentation_available /= candidate.presentation_available;

    if not changed then
      return;
    end if;

    advance_configuration_revision_locked (candidate.revision);
    current := candidate;
  end commit_surface_configuration_locked;

  procedure commit_surface_observation_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     current                 : in out Surface_Configuration;
     last_sequence           : in out Surface_Observation_Sequence;
     current_size_control_revision : Size_Control_Revision;
     pending                 : in out Pending_Client_Size_Request;
     observation             : Surface_Observation;
     accepted                : out Boolean;
     configuration_changed   : out Boolean;
     layout_changed          : out Boolean)
  is
    next_configuration : Surface_Configuration := current;
    next_pending       : Pending_Client_Size_Request := pending;
    scales             : Guiyom.Scale_Set := (others => Guiyom.UNIT_SCALE);
    logical_size       : Optional_Logical_Size := (present => False);
    physical_size      : Optional_Physical_Size := (present => False);
  begin
    require_alive_locked (lifecycle);
    accepted              := False;
    configuration_changed := False;
    layout_changed        := False;

    if observation.sequence = INITIAL_SURFACE_OBSERVATION_SEQUENCE then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: zero Surface observation sequence";
    elsif observation.sequence <= last_sequence then
      return;
    end if;

    validate (observation);
    if observation.applied_size_control_revision >
         current_size_control_revision
    then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: future size-control revision observed";
    end if;

    scales := compose_scales
      (display_scale =>
         (numerator => Interfaces.Integer_64
            (observation.display_scale_numerator),
          denominator => Guiyom.Positive_64
            (observation.display_scale_denominator)),
       text_scale_factor =>
         (numerator => Interfaces.Integer_64
            (observation.text_scale_factor_numerator),
          denominator => Guiyom.Positive_64
            (observation.text_scale_factor_denominator)));

    if observation.logical_extent_available then
      logical_size :=
        (present => True,
         value   =>
           (width  => Guiyom.Extent(observation.logical_width),
            height => Guiyom.Extent(observation.logical_height)));
    end if;

    if observation.physical_extent_available then
      physical_size :=
        (present => True,
         value   =>
           (width  => Guiyom.Physical_Extent(observation.physical_width),
            height => Guiyom.Physical_Extent(observation.physical_height)));
    end if;

    layout_changed :=
      current.logical_client_size /= logical_size or else
      current.scales.text_scale_factor /= scales.text_scale_factor;

    if next_pending.present and then
       observation.applied_size_control_revision >= next_pending.revision
    then
      next_pending := (present => False);
    end if;

    commit_surface_configuration_locked
      (lifecycle               => lifecycle,
       current                 => next_configuration,
       scales                  => scales,
       logical_client_size     => logical_size,
       physical_render_size    => physical_size,
       presentation_available => observation.presentation_available,
       changed                 => configuration_changed);

    current       := next_configuration;
    pending       := next_pending;
    last_sequence := observation.sequence;
    accepted      := True;
  end commit_surface_observation_locked;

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
     changed           : out Boolean) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);

    changed := visible /= requested_visible;
    advance_revision_locked (revision);

    visible := requested_visible;

    snapshot :=
      (identity        =>
         (handle   => handle,
          revision => revision),
       visible         => visible,
       modal           => modal,
       parent_handle   => parent_handle,
       activation_mode => activation_mode);
  end commit_visibility_locked;

  procedure commit_modal_locked
    (lifecycle               : Guiyom.Protocol.Widget_Lifecycle.State;
     visible                 : Boolean;
     modal                   : in out Boolean;
     requested_modal         : Boolean;
     changed                 : out Boolean) is
  begin
    require_alive_locked (lifecycle);

    changed := modal /= requested_modal;

    if not changed then
      return;
    end if;

    if visible then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: modal policy change requires hidden window";
    end if;

    modal := requested_modal;
  end commit_modal_locked;

  procedure commit_activation_locked
    (lifecycle       : Guiyom.Protocol.Widget_Lifecycle.State;
     activation_mode : in out Guiyom.Activation_Mode;
     requested_mode  : Guiyom.Activation_Mode;
     changed         : out Boolean) is
  begin
    require_alive_locked (lifecycle);

    changed := activation_mode /= requested_mode;

    if not changed then
      return;
    end if;

    activation_mode := requested_mode;
  end commit_activation_locked;

  procedure commit_client_size_request_locked
    (lifecycle     : Guiyom.Protocol.Widget_Lifecycle.State;
     handle        : Guiyom.Window_Handle;
     revision      : in out Size_Control_Revision;
     pending       : in out Pending_Client_Size_Request;
     limits        : Client_Size_Limits;
     resizable     : Boolean;
     fixed_anchor  : in out Optional_Client_Size;
     requested     : Guiyom.Size;
     snapshot      : out Size_Control_Snapshot) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    validate (limits);

    if not is_valid_native_client_size (requested) or else
       not is_within_limits (requested, limits)
    then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: invalid requested client size";
    end if;

    advance_size_revision_locked (revision);
    pending :=
      (present  => True,
       value    => requested,
       revision => revision);

    if resizable then
      fixed_anchor := (present => False);
    else
      fixed_anchor := (present => True, value => requested);
    end if;

    capture_size_control_locked
      (lifecycle, handle, revision, pending, limits, resizable,
       fixed_anchor, snapshot);
  end commit_client_size_request_locked;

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
     changed      : out Boolean) is
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    validate (requested);

    if pending.present and then
       not is_within_limits (pending.value, requested)
    then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: limits exclude pending request";
    end if;

    changed := limits /= requested;
    if not changed then
      return;
    end if;

    advance_size_revision_locked (revision);
    limits := requested;
    capture_size_control_locked
      (lifecycle, handle, revision, pending, limits, resizable,
       fixed_anchor, snapshot);
  end commit_size_limits_locked;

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
     changed      : out Boolean)
  is
    anchor : Guiyom.Size;
  begin
    require_alive_locked (lifecycle);
    require_valid_handle_locked (handle);
    validate (limits);

    changed := resizable /= requested;
    if not changed then
      return;
    end if;

    if not requested then
      if pending.present then
        anchor := pending.value;
      elsif observed.present and then
            is_valid_native_client_size (observed.value)
      then
        anchor := observed.value;
      else
        anchor := initial;
      end if;

      if not is_valid_native_client_size (anchor) then
        raise Program_Error with
          "Guiyom.Protocol.Window_Control: no valid fixed-size anchor";
      end if;
    end if;

    advance_size_revision_locked (revision);
    resizable := requested;

    if resizable then
      fixed_anchor := (present => False);
    else
      fixed_anchor := (present => True, value => anchor);
    end if;

    capture_size_control_locked
      (lifecycle, handle, revision, pending, limits, resizable,
       fixed_anchor, snapshot);
  end commit_resizable_locked;

  procedure observe_client_size_locked
    (lifecycle        : Guiyom.Protocol.Widget_Lifecycle.State;
     revision         : Size_Control_Revision;
     pending          : in out Pending_Client_Size_Request;
     observed         : in out Optional_Logical_Size;
     size             : Guiyom.Size;
     applied_revision : Size_Control_Revision;
     layout_changed   : out Boolean) is
  begin
    require_alive_locked (lifecycle);

    if not is_valid_native_client_size (size) then
      raise Constraint_Error with
        "Guiyom.Protocol.Window_Control: invalid observed client size";
    end if;

    if applied_revision > revision then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: future size revision observed";
    end if;

    layout_changed := not observed.present or else observed.value /= size;
    observed       := (present => True, value => size);

    if pending.present and then
       applied_revision >= pending.revision
    then
      pending := (present => False);
    end if;
  end observe_client_size_locked;

  procedure capture_destroy_locked
    (lifecycle : Guiyom.Protocol.Widget_Lifecycle.State;
     handle    : Guiyom.Window_Handle;
     revision  : in out Control_Revision;
     identity  : out Command_Identity) is
  begin
    if lifecycle /= Guiyom.Protocol.Widget_Lifecycle.Destroying then
      raise Program_Error with
        "Guiyom.Protocol.Window_Control: " &
        "destroy capture requires a Destroying window";
    end if;

    require_valid_handle_locked (handle);
    advance_revision_locked (revision);

    identity :=
      (handle   => handle,
       revision => revision);
  end capture_destroy_locked;

end Guiyom.Protocol.Window_Control;
