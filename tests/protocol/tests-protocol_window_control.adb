with Guiyom.Window_Control;
-- ============================================================================
-- tests-protocol_window_control.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Assertions;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Interfaces;

package body Tests.Protocol_Window_Control is

  use type Guiyom.Window_Control.Position_Target_Kind;

  use type Guiyom.Window_Surface_Observation_Sequence;
  use type Guiyom.Window_Size_Control_Revision;
  use type Guiyom.Extent;
  use type Guiyom.Activation_Mode;
  use type Guiyom.Physical_Coord;
  use type Guiyom.Rational_Scale;
  use type Guiyom.Window_Handle;
  use type Guiyom.Protocol.Window_Control.Client_Size_Limits;
  use type Guiyom.Protocol.Window_Control.Configuration_Revision;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Protocol.Window_Control.Position_Control_Revision;
  use type Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
  use type Guiyom.Protocol.Window_Control.Surface_Configuration;
  use type Interfaces.Integer_64;

  procedure test_visibility_captures_one_snapshot
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    visible  : Boolean := False;
    snapshot : Guiyom.Protocol.Window_Control.Visibility_Snapshot;
    changed  : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_visibility_locked
      (lifecycle         => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle            => 16#0000_0001_0000_0001#,
       revision          => revision,
       visible           => visible,
       modal             => True,
       parent_handle     => 16#0000_0001_0000_0002#,
       activation_mode   => Guiyom.No_Activate,
       requested_visible => True,
       snapshot          => snapshot,
       changed           => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       changed and then visible,
       "Visibility commit must update logical visibility.");
    Clair.Test.Assertions.assert_true
      (reporter,
       snapshot.identity.handle = 16#0000_0001_0000_0001# and then
       snapshot.identity.revision = 1 and then
       snapshot.visible and then
       snapshot.modal and then
       snapshot.parent_handle = 16#0000_0001_0000_0002# and then
       snapshot.activation_mode = Guiyom.No_Activate,
       "Visibility commit must capture one coherent command snapshot.");
  end test_visibility_captures_one_snapshot;

  procedure test_repeated_visibility_advances_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Control_Revision := 3;
    visible  : Boolean := True;
    snapshot : Guiyom.Protocol.Window_Control.Visibility_Snapshot;
    changed  : Boolean := True;
  begin
    Guiyom.Protocol.Window_Control.commit_visibility_locked
      (lifecycle         => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle            => 16#0000_0001_0000_0001#,
       revision          => revision,
       visible           => visible,
       modal             => False,
       parent_handle     => Guiyom.NULL_WINDOW_HANDLE,
       activation_mode   => Guiyom.Activate,
       requested_visible => True,
       snapshot          => snapshot,
       changed           => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not changed and then revision = 4 and then
       snapshot.identity.revision = 4,
       "Repeated visibility requests must retain command ordering.");
  end test_repeated_visibility_advances_revision;

  procedure test_visibility_revision_exhaustion_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision :
      Guiyom.Protocol.Window_Control.Control_Revision :=
        Guiyom.Protocol.Window_Control.Control_Revision'last;
    visible      : Boolean := False;
    snapshot     : Guiyom.Protocol.Window_Control.Visibility_Snapshot;
    changed      : Boolean := False;
    raised_error : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Window_Control.commit_visibility_locked
        (lifecycle         => Guiyom.Protocol.Widget_Lifecycle.Alive,
         handle            => 16#0000_0001_0000_0001#,
         revision          => revision,
         visible           => visible,
         modal             => False,
         parent_handle     => Guiyom.NULL_WINDOW_HANDLE,
         activation_mode   => Guiyom.Activate,
         requested_visible => True,
         snapshot          => snapshot,
         changed           => changed);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then
       revision =
         Guiyom.Protocol.Window_Control.Control_Revision'last and then
       not visible,
       "Visibility revision exhaustion must preserve logical state.");
  end test_visibility_revision_exhaustion_is_atomic;

  procedure test_modal_policy_requires_hidden_window
    (reporter : in out Clair.Test.Reporter.Context)
  is
    modal        : Boolean := False;
    changed      : Boolean := False;
    raised_error : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_modal_locked
      (lifecycle               => Guiyom.Protocol.Widget_Lifecycle.Alive,
       visible                 => False,
       modal                   => modal,
       requested_modal         => True,
       changed                 => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       changed and then modal,
       "A hidden Window may commit modal policy for a future Show.");

    Guiyom.Protocol.Window_Control.commit_modal_locked
      (lifecycle               => Guiyom.Protocol.Widget_Lifecycle.Alive,
       visible                 => True,
       modal                   => modal,
       requested_modal         => True,
       changed                 => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not changed and then modal,
       "Repeating identical modal policy is a no-op even after Show.");

    begin
      Guiyom.Protocol.Window_Control.commit_modal_locked
        (lifecycle               => Guiyom.Protocol.Widget_Lifecycle.Alive,
         visible                 => True,
         modal                   => modal,
         requested_modal         => False,
         changed                 => changed);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then modal,
       "A visible Window must reject a changed modal policy atomically.");
  end test_modal_policy_requires_hidden_window;

  procedure test_activation_policy_update
    (reporter : in out Clair.Test.Reporter.Context)
  is
    mode    : Guiyom.Activation_Mode := Guiyom.Activate;
    changed : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_activation_locked
      (lifecycle       => Guiyom.Protocol.Widget_Lifecycle.Alive,
       activation_mode => mode,
       requested_mode  => Guiyom.No_Activate,
       changed         => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       changed and then mode = Guiyom.No_Activate,
       "Activation policy must update for a subsequent explicit Show.");

    Guiyom.Protocol.Window_Control.commit_activation_locked
      (lifecycle       => Guiyom.Protocol.Widget_Lifecycle.Alive,
       activation_mode => mode,
       requested_mode  => Guiyom.No_Activate,
       changed         => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not changed and then mode = Guiyom.No_Activate,
       "Repeating activation policy must be an exact no-op.");
  end test_activation_policy_update;

  procedure test_modal_is_independent
    (reporter : in out Clair.Test.Reporter.Context)
  is
    modal : Boolean := False;
    changed : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_modal_locked
      (Guiyom.Protocol.Widget_Lifecycle.Alive, False, modal, True, changed);
    Clair.Test.Assertions.assert_true
      (reporter, changed and then modal, "Parentless modality is valid");
    Guiyom.Protocol.Window_Control.commit_modal_locked
      (Guiyom.Protocol.Widget_Lifecycle.Alive, False, modal, False, changed);
    Clair.Test.Assertions.assert_true
      (reporter, changed and then not modal, "Hidden modality can be removed");
  end test_modal_is_independent;

  procedure test_destroy_capture_requires_destroying
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision     : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    identity     : Guiyom.Protocol.Window_Control.Command_Identity;
    raised_error : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Window_Control.capture_destroy_locked
        (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
         handle    => 16#0000_0001_0000_0001#,
         revision  => revision,
         identity  => identity);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error and then revision = 0,
       "Destroy capture must require the Destroying lifecycle phase.");
  end test_destroy_capture_requires_destroying;

  procedure test_size_limits_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalid_zero : constant
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        (horizontal =>
           (minimum => 0,
            maximum =>
              (kind  =>
                 Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
               value => 0)),
         vertical =>
           (minimum => 0,
            maximum =>
              (kind =>
                 Guiyom.Protocol.Window_Control.Unbounded_Client_Maximum)));
    invalid_order : constant
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        (horizontal =>
           (minimum => 20,
            maximum =>
              (kind  =>
                 Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
               value => 10)),
         vertical =>
           (minimum => 0,
            maximum =>
              (kind =>
                 Guiyom.Protocol.Window_Control.Unbounded_Client_Maximum)));
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid
         (Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS),
       "Default client-size limits must be valid.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (invalid_zero),
       "Finite native maximum zero must be rejected.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (invalid_order),
       "Client minimum greater than maximum must be rejected.");
  end test_size_limits_validation;

  procedure test_repeated_size_request_advances_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Size_Control_Revision := 0;
    pending  :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    limits   : Guiyom.Protocol.Window_Control.Client_Size_Limits :=
      Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    requested_limits : constant
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    anchor   : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    snapshot : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    changed  : Boolean := True;
  begin
    Guiyom.Protocol.Window_Control.commit_client_size_request_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       limits       => limits,
       resizable    => True,
       fixed_anchor => anchor,
       requested    => (width => 640, height => 480),
       snapshot     => snapshot);
    Guiyom.Protocol.Window_Control.commit_client_size_request_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       limits       => limits,
       resizable    => True,
       fixed_anchor => anchor,
       requested    => (width => 640, height => 480),
       snapshot     => snapshot);

    Guiyom.Protocol.Window_Control.commit_size_limits_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       limits       => limits,
       resizable    => True,
       fixed_anchor => anchor,
       requested    => requested_limits,
       snapshot     => snapshot,
       changed      => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision = 2 and then pending.present and then
       pending.revision = 2 and then not changed,
       "Repeated requests must advance while equal limits remain a no-op.");
  end test_repeated_size_request_advances_revision;

  procedure test_repeated_position_request_advances_revision
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Position_Control_Revision := 0;
    target   : Guiyom.Protocol.Window_Control.Optional_Position_Target;
    snapshot : Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
  begin
    Guiyom.Protocol.Window_Control.commit_position_request_locked
      (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle    => 16#0000_0001_0000_0001#,
       revision  => revision,
       target    => target,
       x         => -640,
       y         => 480,
       snapshot  => snapshot);
    Guiyom.Protocol.Window_Control.commit_position_request_locked
      (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle    => 16#0000_0001_0000_0001#,
       revision  => revision,
       target    => target,
       x         => -640,
       y         => 480,
       snapshot  => snapshot);

    Clair.Test.Assertions.assert_true
      (reporter,
       revision = 2 and then target.present and then
       target.value.x = -640 and then target.value.y = 480 and then
       snapshot.revision = 2 and then snapshot.target.present,
       "Repeated position requests must advance an independent revision even for the same target.");
  end test_repeated_position_request_advances_revision;

  procedure test_anchor_tombstone_and_empty_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Position_Control_Revision := 0;
    target : Guiyom.Protocol.Window_Control.Optional_Position_Target;
    snapshot : Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Window_Control.commit_anchor_request_locked
        (Guiyom.Protocol.Widget_Lifecycle.Alive, 16#0000_0001_0000_0001#,
         revision, target, Guiyom.NO_DESKTOP_ANCHOR, False, snapshot);
    exception
      when Constraint_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then revision = 0 and then not target.present,
       "Empty anchor rejection must preserve the original target and revision.");
    Guiyom.Protocol.Window_Control.commit_anchor_request_locked
      (Guiyom.Protocol.Widget_Lifecycle.Alive, 16#0000_0001_0000_0001#,
       revision, target, Guiyom.NO_DESKTOP_ANCHOR, True, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, revision = 1 and then target.present and then
       target.value.kind = Guiyom.Window_Control.Invalidated_Anchor,
       "Invalidation must remain a revision-bearing tombstone, not missing state.");
    Guiyom.Protocol.Window_Control.capture_position_control_locked
      (Guiyom.Protocol.Widget_Lifecycle.Alive, 16#0000_0001_0000_0001#,
       revision, target, snapshot);
    Clair.Test.Assertions.assert_true
      (reporter, snapshot.revision = 1 and then snapshot.target.value.kind =
        Guiyom.Window_Control.Invalidated_Anchor,
       "Recovery must preserve anchor invalidation.");
    revision := Guiyom.Protocol.Window_Control.Position_Control_Revision'Last;
    rejected := False;
    begin
      Guiyom.Protocol.Window_Control.commit_anchor_request_locked
        (Guiyom.Protocol.Widget_Lifecycle.Alive, 16#0000_0001_0000_0001#,
         revision, target, Guiyom.NO_DESKTOP_ANCHOR, True, snapshot);
    exception
      when Program_Error => rejected := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, rejected and then
       revision = Guiyom.Protocol.Window_Control.Position_Control_Revision'Last
       and then target.value.kind = Guiyom.Window_Control.Invalidated_Anchor,
       "Exhausted anchor revision must not wrap or replace retained state.");
  end test_anchor_tombstone_and_empty_rejection;

  procedure test_position_revision_exhaustion_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Position_Control_Revision :=
      Guiyom.Protocol.Window_Control.Position_Control_Revision'last;
    target   : Guiyom.Protocol.Window_Control.Optional_Position_Target;
    snapshot : Guiyom.Protocol.Window_Control.Position_Control_Snapshot;
    rejected : Boolean := False;
  begin
    begin
      Guiyom.Protocol.Window_Control.commit_position_request_locked
        (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
         handle    => 16#0000_0001_0000_0001#,
         revision  => revision,
         target    => target,
         x         => -1,
         y         => 1,
         snapshot  => snapshot);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       revision = Guiyom.Protocol.Window_Control.Position_Control_Revision'last
       and then not target.present,
       "Position revision exhaustion must reject before mutating durable target state.");
  end test_position_revision_exhaustion_is_atomic;

  procedure test_limit_rejection_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Size_Control_Revision := 0;
    pending  :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    limits   : Guiyom.Protocol.Window_Control.Client_Size_Limits :=
      Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    rejected_limits : constant
      Guiyom.Protocol.Window_Control.Client_Size_Limits :=
        (horizontal =>
           (minimum => 0,
            maximum =>
              (kind  =>
                 Guiyom.Protocol.Window_Control.Finite_Client_Maximum,
               value => 50)),
         vertical => limits.vertical);
    anchor   : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    snapshot : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    changed  : Boolean := False;

    procedure require_rejected_limits is
    begin
      begin
        Guiyom.Protocol.Window_Control.commit_size_limits_locked
          (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
           handle       => 16#0000_0001_0000_0001#,
           revision     => revision,
           pending      => pending,
           limits       => limits,
           resizable    => True,
           fixed_anchor => anchor,
           requested    => rejected_limits,
           snapshot     => snapshot,
           changed      => changed);
      exception
        when Constraint_Error =>
          return;
      end;

      raise Program_Error with
        "Conflicting client-size limits were accepted";
    end require_rejected_limits;
  begin
    Guiyom.Protocol.Window_Control.commit_client_size_request_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       limits       => limits,
       resizable    => True,
       fixed_anchor => anchor,
       requested    => (width => 100, height => 80),
       snapshot     => snapshot);

    require_rejected_limits;

    Clair.Test.Assertions.assert_true
      (reporter,
       revision = 1 and then pending.present and then
       pending.value.width = 100 and then
       limits = Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS,
       "Rejected limits must preserve revision, request, and limits.");
  end test_limit_rejection_is_transactional;

  procedure test_resizable_anchor_and_observation_ordering
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Size_Control_Revision := 0;
    pending  :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    observed : Guiyom.Protocol.Window_Control.Optional_Logical_Size;
    limits   : constant Guiyom.Protocol.Window_Control.Client_Size_Limits :=
      Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS;
    anchor    : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    snapshot  : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;
    resizable : Boolean := True with volatile;
    changed   : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_client_size_request_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       limits       => limits,
       resizable    => resizable,
       fixed_anchor => anchor,
       requested    => (width => 800, height => 600),
       snapshot     => snapshot);

    Guiyom.Protocol.Window_Control.commit_resizable_locked
      (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
       handle       => 16#0000_0001_0000_0001#,
       revision     => revision,
       pending      => pending,
       observed     => observed,
       initial      => (width => 320, height => 240),
       limits       => limits,
       resizable    => resizable,
       fixed_anchor => anchor,
       requested    => False,
       snapshot     => snapshot,
       changed      => changed);

    Guiyom.Protocol.Window_Control.observe_client_size_locked
      (lifecycle        => Guiyom.Protocol.Widget_Lifecycle.Alive,
       revision         => revision,
       pending          => pending,
       observed         => observed,
       size             => (width => 700, height => 500),
       applied_revision => 0,
       layout_changed   => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       anchor.present and then anchor.value.width = 800 and then
       pending.present and then observed.present and then changed,
       "Non-resizable anchor must prefer pending size and old events keep it.");

    Guiyom.Protocol.Window_Control.observe_client_size_locked
      (lifecycle        => Guiyom.Protocol.Widget_Lifecycle.Alive,
       revision         => revision,
       pending          => pending,
       observed         => observed,
       size             => (width => 700, height => 500),
       applied_revision => 1,
       layout_changed   => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not pending.present and then not changed,
       "Current request revision must clear pending without duplicate layout.");
  end test_resizable_anchor_and_observation_ordering;

  procedure test_size_revision_exhaustion_is_atomic
    (reporter : in out Clair.Test.Reporter.Context)
  is
    revision : Guiyom.Protocol.Window_Control.Size_Control_Revision :=
      Guiyom.Protocol.Window_Control.Size_Control_Revision'last;
    pending  :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    anchor   : Guiyom.Protocol.Window_Control.Optional_Client_Size;
    snapshot : Guiyom.Protocol.Window_Control.Size_Control_Snapshot;

    procedure require_revision_exhaustion is
    begin
      begin
        Guiyom.Protocol.Window_Control.commit_client_size_request_locked
          (lifecycle    => Guiyom.Protocol.Widget_Lifecycle.Alive,
           handle       => 16#0000_0001_0000_0001#,
           revision     => revision,
           pending      => pending,
           limits       =>
             Guiyom.Protocol.Window_Control.DEFAULT_CLIENT_SIZE_LIMITS,
           resizable    => True,
           fixed_anchor => anchor,
           requested    => (width => 1, height => 1),
           snapshot     => snapshot);

      exception
        when Program_Error =>
          return;
      end;

      raise Constraint_Error with
        "Size revision exhaustion was accepted";
    end require_revision_exhaustion;
  begin
    require_revision_exhaustion;

    Clair.Test.Assertions.assert_true
      (reporter,
       not pending.present and then not anchor.present,
       "Size revision exhaustion must preserve pending and anchor state.");
  end test_size_revision_exhaustion_is_atomic;

  procedure test_surface_configuration_validation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    initial : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (others => <>);
    observed_zero : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision => 1,
         scales => (others => Guiyom.UNIT_SCALE),
         logical_client_size =>
           (present => True, value => (width => 640, height => 480)),
         physical_render_size =>
           (present => True, value => (width => 0, height => 0)),
         presentation_available => False);
    observed_logical_zero : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision => 2,
         scales => (others => Guiyom.UNIT_SCALE),
         logical_client_size =>
           (present => True, value => (width => 0, height => 0)),
         physical_render_size =>
           (present => True, value => (width => 0, height => 0)),
         presentation_available => False);
    missing_target : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision => 1,
         scales => (others => Guiyom.UNIT_SCALE),
         logical_client_size =>
           (present => True, value => (width => 640, height => 480)),
         physical_render_size => (present => False),
         presentation_available => True);
    invalid_scale : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision => 1,
         scales =>
           (display_scale => (numerator => 0, denominator => 1),
            text_scale_factor => Guiyom.UNIT_SCALE,
            font_scale => Guiyom.UNIT_SCALE),
         logical_client_size => (present => False),
         physical_render_size => (present => False),
         presentation_available => False);
    incoherent_scales : constant
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (revision => 1,
         scales =>
           (display_scale => (numerator => 2, denominator => 1),
            text_scale_factor => (numerator => 3, denominator => 2),
            font_scale => (numerator => 2, denominator => 1)),
         logical_client_size => (present => False),
         physical_render_size => (present => False),
         presentation_available => False);
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (initial) and then
       not Guiyom.Protocol.Window_Control.is_renderable (initial),
       "Initial Surface configuration must be valid but unavailable.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (observed_zero) and then
       observed_zero.physical_render_size.present and then
       observed_zero.physical_render_size.value.width = 0 and then
       not Guiyom.Protocol.Window_Control.is_renderable (observed_zero),
       "Observed zero extent must remain distinct from unavailable state.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (observed_logical_zero) and then
       observed_logical_zero.logical_client_size.present and then
       observed_logical_zero.logical_client_size.value.width = 0 and then
       not Guiyom.Protocol.Window_Control.is_renderable
         (observed_logical_zero),
       "Known zero logical extent must remain distinct from unavailable " &
       "state.");

    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (missing_target),
       "Presentation availability must require both positive extents.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (invalid_scale) or else
       Guiyom.Protocol.Window_Control.is_renderable (invalid_scale),
       "Surface configuration must reject a non-positive scale.");
    Clair.Test.Assertions.assert_false
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid (incoherent_scales) or else
       Guiyom.Protocol.Window_Control.is_renderable (incoherent_scales),
       "Surface configuration must reject an inconsistent font scale.");
  end test_surface_configuration_validation;

  procedure test_surface_configuration_revision_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    configuration :
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (others => <>);
    before_rejection :
      Guiyom.Protocol.Window_Control.Surface_Configuration;
    before_exhaustion :
      Guiyom.Protocol.Window_Control.Surface_Configuration;
    changed   : Boolean := False;
    rejected  : Boolean := False;
    exhausted : Boolean := False;
  begin
    Guiyom.Protocol.Window_Control.commit_surface_configuration_locked
      (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current => configuration,
       scales =>
         (display_scale => (numerator => 2, denominator => 1),
          text_scale_factor => Guiyom.UNIT_SCALE,
          font_scale => (numerator => 2, denominator => 1)),
       logical_client_size =>
         (present => True, value => (width => 400, height => 300)),
       physical_render_size =>
         (present => True, value => (width => 800, height => 600)),
       presentation_available => True,
       changed => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       changed and then configuration.revision = 1 and then
       Guiyom.Protocol.Window_Control.is_renderable (configuration),
       "First Surface commit must publish one renderable revision.");

    before_rejection := configuration;
    begin
      Guiyom.Protocol.Window_Control.commit_surface_configuration_locked
         (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
         current => configuration,
         scales => before_rejection.scales,
         logical_client_size => before_rejection.logical_client_size,
         physical_render_size => (present => False),
         presentation_available => True,
         changed => changed);
    exception
      when Constraint_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then configuration = before_rejection,
       "Rejected Surface candidates must preserve the complete value.");

    Guiyom.Protocol.Window_Control.commit_surface_configuration_locked
      (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current => configuration,
       scales => before_rejection.scales,
       logical_client_size => before_rejection.logical_client_size,
       physical_render_size => before_rejection.physical_render_size,
       presentation_available => before_rejection.presentation_available,
       changed => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not changed and then configuration.revision = 1,
       "Equal Surface observations must not invalidate compatible work.");

    Guiyom.Protocol.Window_Control.commit_surface_configuration_locked
      (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current => configuration,
       scales =>
         (display_scale => (numerator => 3, denominator => 2),
          text_scale_factor => Guiyom.UNIT_SCALE,
          font_scale => (numerator => 3, denominator => 2)),
       logical_client_size => before_rejection.logical_client_size,
       physical_render_size => before_rejection.physical_render_size,
       presentation_available => before_rejection.presentation_available,
       changed => changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       changed and then configuration.revision = 2 and then
       configuration.scales.display_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2),
       "Scale-only change must advance configuration revision even when " &
       "physical extent is unchanged.");

    configuration.revision :=
      Guiyom.Protocol.Window_Control.Configuration_Revision'last;
    before_exhaustion := configuration;
    begin
      Guiyom.Protocol.Window_Control.commit_surface_configuration_locked
        (lifecycle => Guiyom.Protocol.Widget_Lifecycle.Alive,
         current => configuration,
         scales => (others => Guiyom.UNIT_SCALE),
         logical_client_size => before_exhaustion.logical_client_size,
         physical_render_size => before_exhaustion.physical_render_size,
         presentation_available => before_exhaustion.presentation_available,
         changed => changed);
    exception
      when Program_Error =>
        exhausted := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       exhausted and then configuration = before_exhaustion,
       "Configuration revision exhaustion must preserve the complete value.");
  end test_surface_configuration_revision_is_transactional;

  procedure test_ordered_surface_observation_commit
    (reporter : in out Clair.Test.Reporter.Context)
  is
    configuration :
      Guiyom.Protocol.Window_Control.Surface_Configuration :=
        (others => <>);
    last_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence :=
        Guiyom.Protocol.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
    pending : Guiyom.Protocol.Window_Control.Pending_Client_Size_Request :=
      (present  => True,
       value    => (width => 400, height => 300),
       revision => 2);
    unavailable_observation : constant
      Guiyom.Protocol.Window_Control.Surface_Observation :=
        (sequence => 1, others => <>);
    known_zero_observation : constant
      Guiyom.Protocol.Window_Control.Surface_Observation :=
        (sequence => 1,
         logical_extent_available => True,
         physical_extent_available => True,
         others => <>);
    noncanonical_absence : constant
      Guiyom.Protocol.Window_Control.Surface_Observation :=
        (sequence => 1, logical_width => 1, others => <>);
    unavailable_presentation : constant
      Guiyom.Protocol.Window_Control.Surface_Observation :=
        (sequence => 1, presentation_available => True, others => <>);
    observation : Guiyom.Protocol.Window_Control.Surface_Observation :=
      (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
       display_scale_numerator => 2,
       display_scale_denominator => 1,
       text_scale_factor_numerator => 1,
       text_scale_factor_denominator => 1,
       logical_extent_available => True,
       logical_width => 400,
       logical_height => 300,
       physical_extent_available => True,
       physical_width => 800,
       physical_height => 600,
       presentation_available => True,
       applied_size_control_revision => 1);
    before_configuration :
      Guiyom.Protocol.Window_Control.Surface_Configuration;
    before_pending :
      Guiyom.Protocol.Window_Control.Pending_Client_Size_Request;
    before_sequence :
      Guiyom.Protocol.Window_Control.Surface_Observation_Sequence;
    accepted              : Boolean := False;
    configuration_changed : Boolean := False;
    layout_changed        : Boolean := False;
    malformed_rejected    : Boolean := False;
    future_rejected       : Boolean := False;
    exhausted             : Boolean := False;
  begin
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Protocol.Window_Control.is_valid
         (unavailable_observation) and then
       Guiyom.Protocol.Window_Control.is_valid (known_zero_observation) and then
       not Guiyom.Protocol.Window_Control.is_valid
         (noncanonical_absence) and then
       not Guiyom.Protocol.Window_Control.is_valid
         (unavailable_presentation),
       "Surface observations must preserve explicit canonical availability.");

    Guiyom.Protocol.Window_Control.commit_surface_observation_locked
      (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current               => configuration,
       last_sequence         => last_sequence,
       current_size_control_revision => 2,
       pending               => pending,
       observation           => observation,
       accepted              => accepted,
       configuration_changed => configuration_changed,
       layout_changed        => layout_changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then configuration_changed and then layout_changed and then
       last_sequence = 1 and then configuration.revision = 1 and then
       pending.present and then
       Guiyom.Protocol.Window_Control.is_renderable (configuration),
       "First ordered observation must publish one coherent configuration.");

    before_configuration                  := configuration;
    before_pending                        := pending;
    before_sequence                       := last_sequence;
    observation.display_scale_denominator := 0;
    observation.logical_width             := -1;
    Guiyom.Protocol.Window_Control.commit_surface_observation_locked
      (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current               => configuration,
       last_sequence         => last_sequence,
       current_size_control_revision => 2,
       pending               => pending,
       observation           => observation,
       accepted              => accepted,
       configuration_changed => configuration_changed,
       layout_changed        => layout_changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       not accepted and then not configuration_changed and then
       not layout_changed and then configuration = before_configuration and then
       pending = before_pending and then last_sequence = before_sequence,
       "Stale observation order must be rejected before payload arithmetic.");

    observation :=
      (source_generation => 0, rejected_show_revision => 0,
            sequence => 2,
       display_scale_numerator => 2,
       display_scale_denominator => 1,
       text_scale_factor_numerator => 1,
       text_scale_factor_denominator => 1,
       logical_extent_available => True,
       logical_width => 400,
       logical_height => 300,
       physical_extent_available => True,
       physical_width => 800,
       physical_height => 600,
       presentation_available => True,
       applied_size_control_revision => 2);
    Guiyom.Protocol.Window_Control.commit_surface_observation_locked
      (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current               => configuration,
       last_sequence         => last_sequence,
       current_size_control_revision => 2,
       pending               => pending,
       observation           => observation,
       accepted              => accepted,
       configuration_changed => configuration_changed,
       layout_changed        => layout_changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then not configuration_changed and then
       not layout_changed and then not pending.present and then
       last_sequence = 2 and then configuration.revision = 1,
       "New equal observation may advance order and clear matched intent.");

    observation.sequence                  := 3;
    observation.display_scale_numerator   := 3;
    observation.display_scale_denominator := 2;
    Guiyom.Protocol.Window_Control.commit_surface_observation_locked
      (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current               => configuration,
       last_sequence         => last_sequence,
       current_size_control_revision => 2,
       pending               => pending,
       observation           => observation,
       accepted              => accepted,
       configuration_changed => configuration_changed,
       layout_changed        => layout_changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then configuration_changed and then
       not layout_changed and then last_sequence = 3 and then
       configuration.revision = 2 and then
       configuration.scales.display_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2),
       "Display-scale-only observation must not invalidate logical layout.");

    observation.sequence := 4;
    observation.text_scale_factor_numerator := 3;
    observation.text_scale_factor_denominator := 2;
    Guiyom.Protocol.Window_Control.commit_surface_observation_locked
      (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
       current               => configuration,
       last_sequence         => last_sequence,
       current_size_control_revision => 2,
       pending               => pending,
       observation           => observation,
       accepted              => accepted,
       configuration_changed => configuration_changed,
       layout_changed        => layout_changed);

    Clair.Test.Assertions.assert_true
      (reporter,
       accepted and then configuration_changed and then layout_changed and then
       last_sequence = 4 and then configuration.revision = 3 and then
       configuration.scales.display_scale =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       configuration.scales.text_scale_factor =
         Guiyom.Rational_Scale'(numerator => 3, denominator => 2) and then
       configuration.scales.font_scale =
         Guiyom.Rational_Scale'(numerator => 9, denominator => 4),
       "Text-scale observation must preserve display scale and relayout.");

    before_configuration                  := configuration;
    before_pending                        := pending;
    before_sequence                       := last_sequence;
    observation.sequence                  := 5;
    observation.display_scale_denominator := 0;
    begin
      Guiyom.Protocol.Window_Control.commit_surface_observation_locked
        (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
         current               => configuration,
         last_sequence         => last_sequence,
         current_size_control_revision => 2,
         pending               => pending,
         observation           => observation,
         accepted              => accepted,
         configuration_changed => configuration_changed,
         layout_changed        => layout_changed);
    exception
      when Constraint_Error =>
        malformed_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       malformed_rejected and then configuration = before_configuration and then
       pending = before_pending and then last_sequence = before_sequence,
       "Malformed newer observation must preserve every committed value.");

    observation.display_scale_denominator     := 1;
    observation.applied_size_control_revision := 3;
    begin
      Guiyom.Protocol.Window_Control.commit_surface_observation_locked
        (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
         current               => configuration,
         last_sequence         => last_sequence,
         current_size_control_revision => 2,
         pending               => pending,
         observation           => observation,
         accepted              => accepted,
         configuration_changed => configuration_changed,
         layout_changed        => layout_changed);
    exception
      when Program_Error =>
        future_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       future_rejected and then configuration = before_configuration and then
       pending = before_pending and then last_sequence = before_sequence,
       "Future size-control observation must preserve every committed value.");

    configuration.revision :=
      Guiyom.Protocol.Window_Control.Configuration_Revision'last;
    observation.applied_size_control_revision := 2;
    observation.display_scale_numerator       := 1;
    observation.display_scale_denominator     := 1;
    before_configuration                      := configuration;
    begin
      Guiyom.Protocol.Window_Control.commit_surface_observation_locked
        (lifecycle             => Guiyom.Protocol.Widget_Lifecycle.Alive,
         current               => configuration,
         last_sequence         => last_sequence,
         current_size_control_revision => 2,
         pending               => pending,
         observation           => observation,
         accepted              => accepted,
         configuration_changed => configuration_changed,
         layout_changed        => layout_changed);
    exception
      when Program_Error =>
        exhausted := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       exhausted and then configuration = before_configuration and then
       pending = before_pending and then last_sequence = before_sequence,
       "Configuration exhaustion must not consume Surface observation order.");
  end test_ordered_surface_observation_commit;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window visibility captures one coherent snapshot",
       test_visibility_captures_one_snapshot'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated window visibility advances revision",
       test_repeated_visibility_advances_revision'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window visibility revision exhaustion preserves state",
       test_visibility_revision_exhaustion_is_atomic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window modal policy requires hidden mutation",
       test_modal_policy_requires_hidden_window'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window activation policy update is value-only",
       test_activation_policy_update'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window modal transition requires a parent handle",
       test_modal_is_independent'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Native client-size limits validate explicit bounds",
       test_size_limits_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated client-size request advances its revision",
       test_repeated_size_request_advances_revision'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated position request advances its revision",
       test_repeated_position_request_advances_revision'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Anchor tombstone and empty admission are transactional",
       test_anchor_tombstone_and_empty_rejection'Access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Position revision exhaustion preserves state",
       test_position_revision_exhaustion_is_atomic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Client-size limit rejection is transactional",
       test_limit_rejection_is_transactional'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Resizable anchor and observed revision remain ordered",
       test_resizable_anchor_and_observation_ordering'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Client-size revision exhaustion preserves state",
       test_size_revision_exhaustion_is_atomic'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface configuration validates explicit availability",
       test_surface_configuration_validation'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surface configuration revision is transactional",
       test_surface_configuration_revision_is_transactional'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Ordered Surface observation commit is transactional",
       test_ordered_surface_observation_commit'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Window destroy capture requires Destroying state",
       test_destroy_capture_requires_destroying'access);
  end run;

end Tests.Protocol_Window_Control;
