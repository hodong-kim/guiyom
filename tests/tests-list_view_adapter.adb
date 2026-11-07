-- ============================================================================
-- tests-list_view_adapter.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Label.Tester;
with Interfaces;
with Clair.Status;
with Guiyom.Provider_Identity;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout_Factory;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout.Reference_Provider;
with Ada.Exceptions;
with Guiyom.Theme;
with Guiyom.Theme.Guiyom;
with Guiyom.Render_Commands;
with Guiyom.Adapters;
with Guiyom.Events;
with Guiyom.Session;
with Guiyom.Session.Tester;
with Guiyom.Session.Runtime_Fixture;
with Guiyom.Session.Reference_Runtime_Fixture;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.List_View;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Scroll;
with Guiyom.Widget.Window;
with Guiyom.Widget.Window.Tester;
with Clair.Test.Assertions;

package body Tests.List_View_Adapter is

  use type Guiyom.Widget.List_View.List_View_Access;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Color_RGBA;
  use type Guiyom.Coord;
  use type Clair.Status.Code;

  type Metric_Callback is access procedure;
  type Metric_Factory is limited new Guiyom.Text_Layout_Factory.Factory with record
    before_create : Metric_Callback := null;
  end record;
  overriding function get_provider_identity (self : Metric_Factory)
    return Guiyom.Provider_Identity.Provider_Id;
  overriding function create_layout
    (self : in out Metric_Factory; layout : out Guiyom.Text_Layout.Layout_Access)
    return Clair.Status.Code;
  overriding function destroy_layout
    (self : in out Metric_Factory; layout : in out Guiyom.Text_Layout.Layout_Access)
    return Clair.Status.Code;

  overriding function get_provider_identity (self : Metric_Factory)
    return Guiyom.Provider_Identity.Provider_Id
  is
    pragma Unreferenced (self);
  begin
    return Guiyom.Text_Layout.Reference_Provider.get_factory.get_provider_identity;
  end get_provider_identity;

  overriding function create_layout
    (self : in out Metric_Factory; layout : out Guiyom.Text_Layout.Layout_Access)
    return Clair.Status.Code
  is
    callback : constant Metric_Callback := self.before_create;
  begin
    layout := null;
    self.before_create := null;
    if callback /= null then callback.all; end if;
    return Guiyom.Text_Layout.Reference_Provider.get_factory.create_layout (layout);
  end create_layout;

  overriding function destroy_layout
    (self : in out Metric_Factory; layout : in out Guiyom.Text_Layout.Layout_Access)
    return Clair.Status.Code
  is
    pragma Unreferenced (self);
  begin
    return Guiyom.Text_Layout.Reference_Provider.get_factory.destroy_layout (layout);
  end destroy_layout;

  procedure destroy_list
    (list : in out Guiyom.Widget.List_View.List_View_Access) is
  begin
    if list /= null then
      Guiyom.Widget.List_View.destroy (list);
    end if;
  end destroy_list;

  protected type Counter is
    procedure retain;
    procedure release;
    function retained return Natural;
    function released return Natural;
  private
    retain_count  : Natural := 0;
    release_count : Natural := 0;
  end Counter;

  protected body Counter is
    procedure retain is
    begin
      retain_count := retain_count + 1;
    end retain;

    procedure release is
    begin
      release_count := release_count + 1;
    end release;

    function retained return Natural is
    begin
      return retain_count;
    end retained;

    function released return Natural is
    begin
      return release_count;
    end released;
  end Counter;

  type Counter_Access is access all Counter;

  protected type Adapter_Lifetime_Control is
    procedure retain_reference;
    procedure release_reference;
    procedure arm_operation_block;
    procedure enter_operation (must_wait : out Boolean);
    entry wait_until_operation_entered;
    entry wait_until_operation_may_return;
    procedure allow_operation_return;
    procedure leave_operation;
    procedure note_worker_done;
    entry wait_until_worker_done;

    function final_release_during_operation return Boolean;
    function active_reference_count return Natural;
    function retained return Natural;
    function released return Natural;
  private
    references            : Natural := 0;
    retain_count          : Natural := 0;
    release_count         : Natural := 0;
    operation_block_armed : Boolean := False;
    operation_entered     : Boolean := False;
    operation_active      : Boolean := False;
    operation_may_return  : Boolean := False;
    final_release_active  : Boolean := False;
    worker_done           : Boolean := False;
  end Adapter_Lifetime_Control;

  protected body Adapter_Lifetime_Control is
    procedure retain_reference is
    begin
      references   := references + 1;
      retain_count := retain_count + 1;
    end retain_reference;

    procedure release_reference is
    begin
      if references = 0 then
        raise Program_Error with
          "Adapter lifetime test observed an unmatched release.";
      end if;

      references    := references - 1;
      release_count := release_count + 1;

      if operation_active and then references = 0 then
        final_release_active := True;
      end if;
    end release_reference;

    procedure arm_operation_block is
    begin
      operation_block_armed := True;
    end arm_operation_block;

    procedure enter_operation (must_wait : out Boolean) is
    begin
      must_wait := operation_block_armed;
      if must_wait then
        operation_entered := True;
        operation_active  := True;
      end if;
    end enter_operation;

    entry wait_until_operation_entered when operation_entered is
    begin
      null;
    end wait_until_operation_entered;

    entry wait_until_operation_may_return when operation_may_return is
    begin
      null;
    end wait_until_operation_may_return;

    procedure allow_operation_return is
    begin
      operation_may_return := True;
    end allow_operation_return;

    procedure leave_operation is
    begin
      operation_active := False;
    end leave_operation;

    procedure note_worker_done is
    begin
      worker_done := True;
    end note_worker_done;

    entry wait_until_worker_done when worker_done is
    begin
      null;
    end wait_until_worker_done;

    function final_release_during_operation return Boolean is
    begin
      return final_release_active;
    end final_release_during_operation;

    function active_reference_count return Natural is
    begin
      return references;
    end active_reference_count;

    function retained return Natural is
    begin
      return retain_count;
    end retained;

    function released return Natural is
    begin
      return release_count;
    end released;
  end Adapter_Lifetime_Control;

  type Adapter_Lifetime_Control_Access is
    access all Adapter_Lifetime_Control;

  type Blocking_Adapter is new Guiyom.Adapters.List_Adapter with record
    control    : Adapter_Lifetime_Control_Access;
    item_count : Natural := 10;
  end record;

  overriding procedure retain (self : in out Blocking_Adapter);
  overriding procedure release (self : in out Blocking_Adapter);

  overriding function get_item_count (self : Blocking_Adapter) return Natural;

  overriding function create_widget (self : Blocking_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Blocking_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure retain (self : in out Blocking_Adapter) is
  begin
    self.control.retain_reference;
  end retain;

  overriding procedure release (self : in out Blocking_Adapter) is
  begin
    self.control.release_reference;
  end release;

  overriding function get_item_count (self : Blocking_Adapter) return Natural
  is
    must_wait : Boolean := False;
  begin
    self.control.enter_operation (must_wait);
    if must_wait then
      begin
        self.control.wait_until_operation_may_return;
      exception
        when others =>
          self.control.leave_operation;
          raise;
      end;
      self.control.leave_operation;
    end if;

    return self.item_count;
  end get_item_count;

  overriding function create_widget (self : Blocking_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (""));
  end create_widget;

  overriding procedure bind_widget
    (self   : Blocking_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma unreferenced (self, widget, index);
  begin
    null;
  end bind_widget;

  task type Adapter_Use_Worker is
    pragma storage_size (128 * 1024);

    entry start
      (target  : not null Guiyom.Widget.List_View.List_View_Access;
       control : not null Adapter_Lifetime_Control_Access);
  end Adapter_Use_Worker;

  task body Adapter_Use_Worker is
    target_list : Guiyom.Widget.List_View.List_View_Access := null;
    control     : Adapter_Lifetime_Control_Access := null;
    press       : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x     => 1,
                  y     => 1,
                  which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    accept start
      (target  : not null Guiyom.Widget.List_View.List_View_Access;
       control : not null Adapter_Lifetime_Control_Access)
    do
      target_list                := target;
      Adapter_Use_Worker.control := control;
    end start;

    begin
      -- dispatch_event owns the Widget physical-lifetime barrier.  The blocked
      -- operation is therefore the Adapter callback reached after List_View's
      -- LCBS boundary is released, not an unprotected raw Widget call.
      Guiyom.Widget.Object'class(target_list.all).dispatch_event
        (Guiyom.Events.Mouse_Button_Press, press'access);
    exception
      when others =>
        -- Concurrent logical destruction may reject later Widget work after
        -- the Adapter callback returns.  That is outside this regression.
        null;
    end;

    control.note_worker_done;
  exception
    when others =>
      if control /= null then
        control.note_worker_done;
      end if;
  end Adapter_Use_Worker;

  type Counting_Adapter is new Guiyom.Adapters.List_Adapter with record
    counts     : Counter_Access;
    item_count : Natural := 10;
  end record;

  overriding procedure retain (self : in out Counting_Adapter);
  overriding procedure release (self : in out Counting_Adapter);

  overriding function get_item_count (self : Counting_Adapter) return Natural;

  overriding function create_widget (self : Counting_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Counting_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure retain (self : in out Counting_Adapter) is
  begin
    self.counts.retain;
  end retain;

  overriding procedure release (self : in out Counting_Adapter) is
  begin
    self.counts.release;
  end release;

  overriding function get_item_count (self : Counting_Adapter) return Natural is
  begin
    return self.item_count;
  end get_item_count;

  overriding function create_widget (self : Counting_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (""));
  end create_widget;

  overriding procedure bind_widget
    (self   : Counting_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma unreferenced (self, widget, index);
  begin
    null;
  end bind_widget;

  type Failing_Retain_Adapter is new Guiyom.Adapters.List_Adapter with record
    counts : Counter_Access;
  end record;

  overriding procedure retain (self : in out Failing_Retain_Adapter);
  overriding procedure release (self : in out Failing_Retain_Adapter);

  overriding function get_item_count (self : Failing_Retain_Adapter)
  return Natural;

  overriding function create_widget (self : Failing_Retain_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Failing_Retain_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure retain (self : in out Failing_Retain_Adapter)
  is
    pragma unreferenced (self);
  begin
    raise Program_Error with "Injected adapter retain failure.";
  end retain;

  overriding procedure release (self : in out Failing_Retain_Adapter) is
  begin
    self.counts.release;
  end release;

  overriding function get_item_count (self : Failing_Retain_Adapter)
  return Natural
  is
    pragma unreferenced (self);
  begin
    return 0;
  end get_item_count;

  overriding function create_widget (self : Failing_Retain_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    pragma unreferenced (self);
  begin
    return null;
  end create_widget;

  overriding procedure bind_widget
    (self   : Failing_Retain_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma unreferenced (self, widget, index);
  begin
    null;
  end bind_widget;

  type Adoption_Control is record
    fail_after_next_create : Boolean := False;
    invalidation_root : Guiyom.Widget.Widget_Access := null;
    return_null            : Boolean := False;
    adapter_released       : Boolean := False;
    row_finalized_after_adapter_release : Boolean := False;
  end record;

  type Adoption_Control_Access is access all Adoption_Control;

  type Row_Probe is new Guiyom.Widget.Object with record
    counts  : Counter_Access := null;
    control : Adoption_Control_Access := null;
  end record;

  type Row_Probe_Access is access all Row_Probe'class;

  overriding procedure on_finalize_owned_resources (self : in out Row_Probe);

  overriding procedure on_finalize_owned_resources (self : in out Row_Probe) is
  begin
    if self.counts = null then
      raise Program_Error with "Row probe counter is not set.";
    end if;

    if self.control /= null and then self.control.adapter_released then
      self.control.row_finalized_after_adapter_release := True;
    end if;

    self.counts.release;
  end on_finalize_owned_resources;

  type Adoption_Adapter is new Guiyom.Adapters.List_Adapter with record
    counts     : Counter_Access;
    row_counts : Counter_Access;
    control    : Adoption_Control_Access;
  end record;

  overriding procedure retain (self : in out Adoption_Adapter);
  overriding procedure release (self : in out Adoption_Adapter);

  overriding function get_item_count (self : Adoption_Adapter) return Natural;

  overriding function create_widget (self : Adoption_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Adoption_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure retain (self : in out Adoption_Adapter) is
  begin
    self.counts.retain;
  end retain;

  overriding procedure release (self : in out Adoption_Adapter) is
  begin
    if self.control /= null then
      self.control.adapter_released := True;
    end if;

    self.counts.release;
  end release;

  overriding function get_item_count (self : Adoption_Adapter) return Natural
  is
    pragma unreferenced (self);
  begin
    return 1;
  end get_item_count;

  overriding function create_widget (self : Adoption_Adapter)
  return Guiyom.Widget.Widget_Access
  is
    row : Row_Probe_Access;
  begin
    if self.control = null or else self.row_counts = null then
      raise Program_Error with
        "Adoption adapter test control is not set.";
    end if;

    if self.control.return_null then
      return null;
    end if;

    row         := new Row_Probe;
    row.counts  := self.row_counts;
    row.control := self.control;
    self.row_counts.retain;

    if self.control.fail_after_next_create then
      self.control.fail_after_next_create := False;
      if self.control.invalidation_root = null then
        raise Program_Error with
          "Adoption adapter test invalidation root is not set.";
      end if;
      Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
        (self.control.invalidation_root);
    end if;

    return Guiyom.Widget.Widget_Access(row);
  end create_widget;

  overriding procedure bind_widget
    (self   : Adoption_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma unreferenced (self, widget, index);
  begin
    null;
  end bind_widget;

  function create_adoption_list
    (adapter : not null access Guiyom.Adapters.List_Adapter'class;
     control : not null Adoption_Control_Access)
  return Guiyom.Widget.List_View.List_View_Access
  is
    list : constant Guiyom.Widget.List_View.List_View_Access :=
      new Guiyom.Widget.List_View.Object;
  begin
    pragma unreferenced (control);
    list.initialize (adapter, item_height => 40);
    return list;
  end create_adoption_list;

  type Virtualization_Adapter is
    new Guiyom.Adapters.List_Adapter with record
      counts     : Counter_Access;
      creations  : Counter_Access;
      item_count : Natural;
    end record;

  overriding procedure retain (self : in out Virtualization_Adapter);
  overriding procedure release (self : in out Virtualization_Adapter);

  overriding function get_item_count (self : Virtualization_Adapter)
  return Natural;

  overriding function create_widget (self : Virtualization_Adapter)
  return Guiyom.Widget.Widget_Access;

  overriding procedure bind_widget
    (self   : Virtualization_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive);

  overriding procedure retain (self : in out Virtualization_Adapter) is
  begin
    self.counts.retain;
  end retain;

  overriding procedure release (self : in out Virtualization_Adapter) is
  begin
    self.counts.release;
  end release;

  overriding function get_item_count (self : Virtualization_Adapter)
  return Natural is
  begin
    return self.item_count;
  end get_item_count;

  overriding function create_widget (self : Virtualization_Adapter)
  return Guiyom.Widget.Widget_Access is
  begin
    self.creations.retain;
    return Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (""));
  end create_widget;

  overriding procedure bind_widget
    (self   : Virtualization_Adapter;
     widget : Guiyom.Widget.Widget_Access;
     index  : Positive)
  is
    pragma unreferenced (self, widget, index);
  begin
    null;
  end bind_widget;

  type Selection_Probe is new Guiyom.Widget.List_View.Object with record
    notification_count : Natural := 0;
    activation_count : Natural := 0;
  end record;

  overriding procedure on_selection_changed (self : in out Selection_Probe);
  overriding procedure on_item_activated
    (self : in out Selection_Probe; index : Natural);

  overriding procedure on_item_activated
    (self : in out Selection_Probe; index : Natural) is
    pragma Unreferenced (index);
  begin
    self.activation_count := self.activation_count + 1;
  end on_item_activated;


  overriding procedure on_selection_changed (self : in out Selection_Probe) is
  begin
    self.notification_count := self.notification_count + 1;
  end on_selection_changed;

  function create_selection_probe
    (adapter : not null access Guiyom.Adapters.List_Adapter'class)
  return Guiyom.Widget.List_View.List_View_Access
  is
    list : constant Guiyom.Widget.List_View.List_View_Access :=
      new Selection_Probe;
  begin
    Guiyom.Widget.List_View.initialize (list.all, adapter, item_height => 40);
    return list;
  end create_selection_probe;

  function selection_notification_count
    (list : Guiyom.Widget.List_View.List_View_Access) return Natural is
  begin
    return Selection_Probe(list.all).notification_count;
  end selection_notification_count;

  -- Insert after Counting_Adapter implementations.
  type Count_Focus_Control is record
    root : Guiyom.Widget.Widget_Access := null;
    target : Guiyom.Widget.Widget_Access := null;
    other : Guiyom.Widget.Widget_Access := null;
    remaining : Natural := 0;
    calls : Natural := 0;
    turned_over : Boolean := False;
  end record;
  type Count_Focus_Control_Access is access all Count_Focus_Control;

  type Refocusing_Count_Adapter is new Counting_Adapter with record
    focus_control : Count_Focus_Control_Access := null;
  end record;

  overriding function get_item_count
    (self : Refocusing_Count_Adapter) return Natural;

  overriding function get_item_count
    (self : Refocusing_Count_Adapter) return Natural
  is
    control : constant Count_Focus_Control_Access := self.focus_control;
  begin
    if control /= null and then control.remaining /= 0 then
      control.calls := control.calls + 1;
      control.remaining := control.remaining - 1;
      if control.remaining = 0 then
        -- Disarm before reentry. Final owner and visible state are identical;
        -- only the existing focus receipt proves this is a new activation.
        control.turned_over := True;
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (control.root, control.other);
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (control.root, control.target, show_indicator => False);
      end if;
    end if;
    return self.item_count;
  end get_item_count;


  type Destruction_Control is record
    list             : Guiyom.Widget.List_View.List_View_Access := null;
    selection_count  : Natural := 0;
    activation_count : Natural := 0;
    indicator_seen : Boolean := False;
  end record;

  type Destruction_Control_Access is access all Destruction_Control;

  type Destroying_Selection_Probe is
    new Guiyom.Widget.List_View.Object with record
      control : Destruction_Control_Access := null;
    end record;

  overriding procedure on_selection_changed
    (self : in out Destroying_Selection_Probe);

  overriding procedure on_item_activated
    (self  : in out Destroying_Selection_Probe;
     index : Natural);

  overriding procedure on_selection_changed
    (self : in out Destroying_Selection_Probe) is
  begin
    if self.control = null then
      raise Program_Error with
        "Destroying selection probe control is not set.";
    end if;

    self.control.selection_count := self.control.selection_count + 1;
    self.control.indicator_seen := self.is_focus_visible;
    Guiyom.Widget.List_View.destroy (self.control.list);
  end on_selection_changed;

  overriding procedure on_item_activated
    (self  : in out Destroying_Selection_Probe;
     index : Natural)
  is
    pragma unreferenced (index);
  begin
    if self.control = null then
      raise Program_Error with
        "Destroying activation probe control is not set.";
    end if;

    self.control.activation_count := self.control.activation_count + 1;
  end on_item_activated;

  type Height_Count_Control is record
    list : Guiyom.Widget.List_View.List_View_Access := null;
    destroy_on_count : Boolean := False;
    destroy_on_release : Boolean := False;
    fail_count : Boolean := False;
    fail_release : Boolean := False;
  end record;
  type Height_Count_Control_Access is access all Height_Count_Control;
  type Height_Count_Adapter is new Counting_Adapter with record
    control : Height_Count_Control_Access;
  end record;
  overriding function get_item_count
    (self : Height_Count_Adapter) return Natural;
  overriding procedure release (self : in out Height_Count_Adapter);

  overriding function get_item_count
    (self : Height_Count_Adapter) return Natural is
  begin
    if self.control.destroy_on_count then
      self.control.destroy_on_count := False;
      destroy_list (self.control.list);
    end if;
    if self.control.fail_count then
      raise Constraint_Error with "primary height count failure";
    end if;
    return self.item_count;
  end get_item_count;

  overriding procedure release (self : in out Height_Count_Adapter) is
  begin
    self.counts.release;
    if self.control.destroy_on_release then
      self.control.destroy_on_release := False;
      destroy_list (self.control.list);
    end if;
    if self.control.fail_release then
      self.control.fail_release := False;
      raise Program_Error with "secondary height release failure";
    end if;
  end release;

  type Height_Reentry_Control is record
    list : Guiyom.Widget.List_View.List_View_Access := null;
    first_row : Guiyom.Widget.Widget_Access := null;
    armed : Boolean := False;
    bind_count : Natural := 0;
    fail_on_bind : Natural := 0;
    independent_rows : Boolean := False;
    invalidate_on_bind : Boolean := False;
    retirement_count : Natural := 0;
    check_retirement_boundary : Boolean := False;
  end record;
  type Height_Reentry_Control_Access is access all Height_Reentry_Control;
  type Visibility_Row_Probe is new Guiyom.Widget.Object with record
    control : Height_Reentry_Control_Access;
  end record;
  type Visibility_Row_Probe_Access is access all Visibility_Row_Probe;
  overriding procedure on_input_retired_locked
    (self : in out Visibility_Row_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_input_retired_locked
    (self : in out Visibility_Row_Probe;
     scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
    pragma Unreferenced (scope, repaint_needed);
  begin
    if self.control.check_retirement_boundary and then
       Guiyom.Widget.Tester.boundary_lease_pin_count_for_test (self) = 0
    then
      raise Program_Error with
        "Pooled row visibility requires its own exact boundary lease.";
    end if;
    self.control.retirement_count := self.control.retirement_count + 1;
  end on_input_retired_locked;

  type Height_Reentry_Adapter is new Counting_Adapter with record
    control : Height_Reentry_Control_Access;
  end record;
  overriding procedure bind_widget
    (self : Height_Reentry_Adapter;
     widget : Guiyom.Widget.Widget_Access; index : Positive);
  overriding function create_widget
    (self : Height_Reentry_Adapter) return Guiyom.Widget.Widget_Access;

  overriding function create_widget
    (self : Height_Reentry_Adapter) return Guiyom.Widget.Widget_Access
  is
    row : Visibility_Row_Probe_Access;
  begin
    if self.control.independent_rows then
      row := new Visibility_Row_Probe;
      row.control := self.control;
      Guiyom.Widget.Tester.initialize_lock_boundary_for_test (row.all);
      row.set_visible (True);
      return Guiyom.Widget.Widget_Access(row);
    end if;
    return Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (""));
  end create_widget;

  overriding procedure bind_widget
    (self : Height_Reentry_Adapter;
     widget : Guiyom.Widget.Widget_Access; index : Positive)
  is
    pragma Unreferenced (index);
  begin
    if self.control.first_row = null then
      self.control.first_row := widget;
    end if;
    self.control.bind_count := self.control.bind_count + 1;
    if self.control.invalidate_on_bind then
      self.control.invalidate_on_bind := False;
      widget.invalidate_layout;
    end if;
    if self.control.bind_count = self.control.fail_on_bind then
      self.control.fail_on_bind := 0;
      raise Constraint_Error with "primary row binding failure";
    end if;
    if self.control.armed then
      self.control.armed := False;
      self.control.list.set_item_height (90);
    end if;
  end bind_widget;

  procedure test_single_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter := (counts     => counts'unchecked_access,
                                          item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.retained,
       1,
       "List_View.create must retain adapter once.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       1,
       "List_View.destroy must release adapter once.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_single_lifecycle;

  procedure test_repeated_lifecycle
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter := (counts     => counts'unchecked_access,
                                          item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    for i in 1 .. 100 loop
      list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
      destroy_list (list);
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.retained,
       100,
       "Repeated List_View.create must retain adapter once per instance.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       100,
       "Repeated List_View.destroy must release adapter once per instance.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_repeated_lifecycle;

  procedure test_invalid_item_height_does_not_retain_adapter
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
  begin
    begin
      list := Guiyom.Widget.List_View.create
        (model'unchecked_access, item_height => -1);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "Invalid List_View item height must fail construction.");
    Clair.Test.Assertions.assert_true
      (reporter,
       list = null,
       "Failed List_View construction must not publish an object.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.retained,
       0,
       "Invalid item height must fail before adapter retention.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       0,
       "Invalid item height must not release an unretained adapter.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_invalid_item_height_does_not_retain_adapter;

  procedure test_failed_adapter_retain_does_not_publish_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Failing_Retain_Adapter :=
      (counts => counts'unchecked_access);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
  begin
    begin
      list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "Adapter retain failure must fail List_View construction.");
    Clair.Test.Assertions.assert_true
      (reporter,
       list = null,
       "Retain failure must not publish a List_View object.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       0,
       "Failed retain must not be balanced by a release that was never owned.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_failed_adapter_retain_does_not_publish_ownership;

  procedure test_failed_initialize_cannot_be_retried
    (reporter : in out Clair.Test.Reporter.Context)
  is
    failed_counts : aliased Counter;
    good_counts   : aliased Counter;
    failed_model  : aliased Failing_Retain_Adapter :=
      (counts => failed_counts'unchecked_access);
    good_model    : aliased Counting_Adapter :=
      (counts     => good_counts'unchecked_access,
       item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := new Selection_Probe;
    first_failed : Boolean := False;
    retry_failed : Boolean := False;
  begin
    begin
      list.initialize (failed_model'unchecked_access);
    exception
      when Program_Error =>
        first_failed := True;
    end;

    begin
      list.initialize (good_model'unchecked_access);
    exception
      when Program_Error =>
        retry_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       first_failed,
       "Injected adapter retain failure must fail initialization.");
    Clair.Test.Assertions.assert_true
      (reporter,
       retry_failed,
       "A failed List_View initialization must not be retried.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       good_counts.retained,
       0,
       "Retry rejection must occur before retaining a replacement adapter.");

    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       failed_counts.released,
       0,
       "Failed retain must not publish adapter ownership during cleanup.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       good_counts.released,
       0,
       "Rejected retry must not publish replacement adapter ownership.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_failed_initialize_cannot_be_retried;

  procedure test_reinitialize_is_rejected_without_extra_retain
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    begin
      list.initialize (model'unchecked_access);
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "List_View reinitialization must be rejected.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.retained,
       1,
       "Rejected reinitialization must not retain the adapter again.");

    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       1,
       "Destroy after rejected reinitialization must release exactly once.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_reinitialize_is_rejected_without_extra_retain;

  procedure test_null_row_widget_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    row_counts     : aliased Counter;
    control        : aliased Adoption_Control;
    model          : aliased Adoption_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       row_counts => row_counts'unchecked_access,
       control    => control'unchecked_access);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
  begin
    control.return_null := True;
    list                := create_adoption_list
      (model'unchecked_access, control'unchecked_access);

    begin
      list.arrange ((x => 0, y => 0, width => 120, height => 40));
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "A null adapter row must fail List_View arrangement.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.retained,
       0,
       "A null row result must not publish row ownership.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.released,
       0,
       "A null row result must not trigger row destruction.");

    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       adapter_counts.released,
       1,
       "Destroy after null row rejection must release the adapter once.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_null_row_widget_is_rejected;

  procedure test_row_adoption_failure_rolls_back
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    row_counts     : aliased Counter;
    control        : aliased Adoption_Control;
    model          : aliased Adoption_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       row_counts => row_counts'unchecked_access,
       control    => control'unchecked_access);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
    root   : Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Tester.create_root_endpoint_probe;
    failed : Boolean := False;
  begin
    control.invalidation_root := root;
    control.fail_after_next_create := True;
    list                           := create_adoption_list
      (model'unchecked_access, control'unchecked_access);
    root.add_child (Guiyom.Widget.Widget_Access(list));

    begin
      list.arrange ((x => 0, y => 0, width => 120, height => 40));
    exception
      when Program_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "Injected post-attach invalidation failure must escape arrange.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.retained,
       1,
       "The failing adoption attempt must create exactly one row.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.released,
       1,
       "The failed adoption row must be finalized during rollback.");

    list.arrange ((x => 0, y => 0, width => 120, height => 40));

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.retained,
       2,
       "Retry after rollback must create a replacement row.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.released,
       1,
       "The replacement row must stay live after successful adoption.");

    destroy_list (list);
    Guiyom.Widget.destroy (root);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.released,
       2,
       "Destroy must finalize the successfully adopted replacement row.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       adapter_counts.released,
       1,
       "Row adoption rollback must not disturb adapter lifetime.");
  exception
    when others =>
      destroy_list (list);
      Guiyom.Widget.destroy (root);
      raise;
  end test_row_adoption_failure_rolls_back;

  procedure test_rows_finalize_before_adapter_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    row_counts     : aliased Counter;
    control        : aliased Adoption_Control;
    model          : aliased Adoption_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       row_counts => row_counts'unchecked_access,
       control    => control'unchecked_access);
    list : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := create_adoption_list
      (model'unchecked_access, control'unchecked_access);
    list.arrange ((x => 0, y => 0, width => 120, height => 40));

    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       row_counts.released,
       1,
       "Destroy must finalize the adopted row exactly once.");
    Clair.Test.Assertions.assert_true
      (reporter,
       not control.row_finalized_after_adapter_release,
       "Adopted rows must finalize while the adapter is still alive.");
    Clair.Test.Assertions.assert_true
      (reporter,
       control.adapter_released,
       "List_View destruction must release the adapter after row cleanup.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       adapter_counts.released,
       1,
       "List_View destruction must release the adapter exactly once.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_rows_finalize_before_adapter_release;

  procedure test_huge_item_count_keeps_pool_bounded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    creations      : aliased Counter;
    model           : aliased Virtualization_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       creations  => creations'unchecked_access,
       item_count => 1_000_000_000);
    list : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.arrange ((x => 0, y => 0, width => 120, height => 80));

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       creations.retained,
       4,
       "Huge item counts must allocate only viewport rows plus slack.");

    for i in 1 .. 100 loop
      list.reload;
      list.arrange ((x => 0, y => 0, width => 120, height => 80));
    end loop;

    Guiyom.Widget.Scroll.set_offset
      (list.get_vertical_scroll_context.all, Guiyom.Coord'last);
    list.arrange ((x => 0, y => 0, width => 120, height => 80));

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       creations.retained,
       4,
       "Repeated refresh and far scrolling must reuse the bounded pool.");

    destroy_list (list);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       adapter_counts.released,
       adapter_counts.retained,
       "Bounded virtualization must balance all Adapter lifetime holds.");
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_huge_item_count_keeps_pool_bounded;

  procedure test_extreme_viewport_does_not_narrow_before_item_cap
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    creations      : aliased Counter;
    model           : aliased Virtualization_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       creations  => creations'unchecked_access,
       item_count => 3);
    list : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.arrange ((x => 0, y => 0, width => 120, height => Guiyom.Coord'last));

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       creations.retained,
       3,
       "Extreme viewport height must cap to item count before narrowing.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_extreme_viewport_does_not_narrow_before_item_cap;

  procedure test_unrepresentable_content_height_is_rejected
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    creations      : aliased Counter;
    model           : aliased Virtualization_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       creations  => creations'unchecked_access,
       item_count => 2);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
  begin
    list := Guiyom.Widget.List_View.create
      (model'unchecked_access, item_height => Guiyom.Coord'last);

    begin
      list.arrange ((x => 0, y => 0, width => 120, height => 40));
    exception
      when Constraint_Error =>
        failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       failed,
       "Unrepresentable List_View content height must be rejected.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       creations.retained,
       0,
       "Content-height rejection must happen before row allocation.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_unrepresentable_content_height_is_rejected;

  procedure test_live_item_height_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts    : aliased Counter;
    creations : aliased Counter;
    model     : aliased Virtualization_Adapter :=
      (counts => counts'unchecked_access,
       creations => creations'unchecked_access,
       item_count => Natural'Last);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    state : Guiyom.Widget.Scroll.Snapshot;
  begin
    list := Guiyom.Widget.List_View.create
      (model'unchecked_access, item_height => 40);
    list.arrange ((0, 0, 120, 80));
    list.set_selected_index (Natural'Last);
    list.set_item_height (60);
    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       list.get_item_height = 60 and then state.line_step = 40 and then
       state.content_extent = Guiyom.Extent(Natural'Last) * 40 and then
       list.get_selected_index = Natural'Last,
       "A height request preserves selection and the active Scroll line step until arrange.");
    list.arrange ((0, 0, 120, 120));
    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.viewport_extent = 120 and then
       state.content_extent = Guiyom.Extent(Natural'Last) * 60 and then
       state.offset = state.content_extent - 120,
       "Selection visibility must use the newly committed viewport and content extents.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, creations.retained, 4,
       "Changing uniform height must retain the bounded existing row pool.");
    -- Pending visibility follows the current selection, including a later change.
    list.set_item_height (20);
    list.set_selected_index (2);
    list.arrange ((0, 0, 120, 60));
    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, state.offset <= 20 and then state.offset + 60 >= 40,
       "Deferred height visibility must use the current logical selection.");
    destroy_list (list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Live uniform height changes balance every Adapter lifetime hold.");
  exception
    when others => destroy_list (list); raise;
  end test_live_item_height_geometry;

  procedure test_live_item_height_noop_and_rejection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 10);
    layouts : aliased Natural := 0;
    paints  : aliased Natural := 0;
    root : Guiyom.Widget.Widget_Access := null;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    before_retain : Natural;
    failed : Boolean;
    state : Guiyom.Widget.Scroll.Snapshot;
    procedure cleanup is
    begin
      if root /= null then
        list := null;
        Guiyom.Widget.destroy (root);
      end if;
      destroy_list (list);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_invalidation_counter => layouts'unchecked_access,
       paint_invalidation_counter => paints'unchecked_access);
    list := create_selection_probe (model'unchecked_access);
    root.add_child (Guiyom.Widget.Widget_Access(list));
    list.arrange ((0, 0, 120, 80));
    list.set_selected_index (3);
    layouts := 0;
    paints := 0;
    before_retain := counts.retained;
    list.set_item_height (40);
    Clair.Test.Assertions.assert_true
      (reporter,
       layouts = 0 and then paints = 0 and then
       counts.retained = before_retain and then
       selection_notification_count (list) = 1,
       "An equal height is a strict no-op before Adapter work or invalidation.");
    for invalid in -2 .. -1 loop
      failed := False;
      begin
        list.set_item_height (Guiyom.Coord(invalid));
      exception
        when Program_Error => failed := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, failed, "A negative live row height must be rejected.");
    end loop;
    failed := False;
    begin
      list.set_item_height (Guiyom.Coord'Last);
    exception
      when Constraint_Error => failed := True;
    end;
    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       failed and then list.get_item_height = 40 and then
       state.line_step = 40 and then state.content_extent = 400 and then
       state.offset = 40 and then list.get_selected_index = 3 and then
       layouts = 0 and then paints = 0,
       "Overflow rejection must preserve height, Scroll, selection and invalidation state.");
    list.set_item_height (60);
    Clair.Test.Assertions.assert_true
      (reporter, layouts = 1 and then paints = 1 and then
       selection_notification_count (list) = 1,
       "A changed height schedules layout and paint without a selection callback.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "No-op, validation failure and changed paths balance Adapter lifetime holds.");
  exception
    when others => cleanup; raise;
  end test_live_item_height_noop_and_rejection;

  procedure test_live_item_height_retires_pointer
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 10);
    control : aliased Destruction_Control;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    control.list := new Destroying_Selection_Probe;
    Destroying_Selection_Probe(control.list.all).control :=
      control'unchecked_access;
    Guiyom.Widget.List_View.initialize
      (control.list.all, model'unchecked_access, item_height => 40);
    control.list.arrange ((0, 0, 120, 80));
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    control.list.set_item_height (60);
    control.list.arrange ((0, 0, 120, 120));
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, control.list /= null and then
       control.selection_count = 0 and then control.activation_count = 0,
       "A pre-height-change release must not select or activate even the same row.");
    control.list.set_item_height (80);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    control.list.arrange ((0, 0, 120, 120));
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, control.list /= null and then control.selection_count = 0,
       "Committing changed row geometry also retires a press admitted after the request.");
    -- A new press remains usable, and assigning the same height must not cancel it.
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    control.list.set_item_height (80);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_true
      (reporter, control.list = null and then control.selection_count = 1,
       "An equal-height assignment preserves the new pointer claim.");
    destroy_list (control.list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Height retirement and reentrant selection destruction release all holds.");
  exception
    when others => destroy_list (control.list); raise;
  end test_live_item_height_retires_pointer;

  procedure test_live_item_height_invalidation_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 10);
    root : Guiyom.Widget.Widget_Access := null;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    failed : Boolean := False;
    procedure cleanup is
    begin
      if root /= null then
        list := null;
        Guiyom.Widget.destroy (root);
      end if;
      destroy_list (list);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    root.add_child (Guiyom.Widget.Widget_Access(list));
    Guiyom.Widget.Tester.fail_next_root_layout_invalidation_for_test
      (root, constraint_failure => True);
    begin
      list.set_item_height (60);
    exception
      when Constraint_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then list.get_item_height = 60 and then
       list.get_vertical_scroll_context.get_snapshot.line_step = 40,
       "Scheduling failure preserves its error and intent without changing active row height.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "An invalidation exception must release the setter's Adapter and self holds.");
  exception
    when others => cleanup; raise;
  end test_live_item_height_invalidation_failure;

  procedure test_live_item_height_callback_destruction
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Count_Control;
    model : aliased Height_Count_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
    failed : Boolean := False;
  begin
    control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    control.destroy_on_count := True;
    begin
      control.list.set_item_height (60);
    exception
      when Program_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then control.list = null,
       "An Adapter callback may destroy the list; resumed height publication must fail admission.");
    destroy_list (control.list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Callback destruction must keep both operands alive until the setter settles.");
  exception
    when others => destroy_list (control.list); raise;
  end test_live_item_height_callback_destruction;

  procedure test_live_item_height_preserves_first_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Count_Control;
    model : aliased Height_Count_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
    failed : Boolean := False;
  begin
    control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    control.fail_count := True;
    control.fail_release := True;
    begin
      control.list.set_item_height (60);
    exception
      when error : Constraint_Error =>
        failed := Ada.Exceptions.Exception_Message (error)'Length > 0;
    end;
    control.fail_count := False;
    control.fail_release := False;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then control.list.get_item_height = 40 and then
       control.list.get_vertical_scroll_context.get_snapshot.line_step = 40,
       "A cleanup failure must not replace the count failure or publish partial height state.");
    destroy_list (control.list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "An ambiguously completed Adapter release is not attempted twice.");
  exception
    when others =>
      control.fail_count := False;
      control.fail_release := False;
      destroy_list (control.list);
      raise;
  end test_live_item_height_preserves_first_failure;

  procedure test_live_item_height_arrange_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Reentry_Control;
    model : aliased Height_Reentry_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
    state : Guiyom.Widget.Scroll.Snapshot;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 65, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 65, which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    control.list.arrange ((0, 0, 120, 80));
    control.list.set_selected_index (3);
    control.list.set_item_height (60);
    control.armed := True;
    control.list.arrange ((0, 0, 120, 120));
    state := control.list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, control.list.get_item_height = 90 and then
       control.first_row.get_height = 60 and then state.line_step = 60 and then
       state.content_extent = 600 and then state.offset = 60,
       "Reentrant height intent must not mix new line step with the captured arranged rows.");
    -- Before the next layout, pointer mapping must use the completed frame.
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, control.list.get_selected_index, 3,
       "Hit testing must use arranged height while a newer height is pending.");
    control.list.arrange ((0, 0, 120, 120));
    state := control.list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, control.first_row.get_height = 90 and then
       state.line_step = 90 and then state.content_extent = 900 and then
       state.offset = 150,
       "The next arrange must preserve and apply the newer height and selection visibility.");
    destroy_list (control.list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Reentrant height staging and completed passes balance all Adapter holds.");
  exception
    when others => destroy_list (control.list); raise;
  end test_live_item_height_arrange_reentry;

  procedure test_live_item_height_scroll_notification_reentry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Reentry_Control;
    model : aliased Height_Reentry_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
    root : Guiyom.Widget.Widget_Access := null;
    armed : Boolean := False;
    inject_failure : Boolean := False;
    callback_count : Natural := 0;
    failed : Boolean := False;
    state : Guiyom.Widget.Scroll.Snapshot;
    procedure on_layout is
    begin
      if armed then
        armed := False;
        callback_count := callback_count + 1;
        control.list.set_item_height (90);
        if inject_failure then
          raise Constraint_Error with "height notification callback failure";
        end if;
      end if;
    end on_layout;
    procedure cleanup is
    begin
      armed := False;
      if root /= null then
        control.list := null;
        Guiyom.Widget.destroy (root);
      end if;
      destroy_list (control.list);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (layout_callback => on_layout'Unrestricted_Access);
    control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    root.add_child (Guiyom.Widget.Widget_Access(control.list));
    control.list.arrange ((0, 0, 120, 80));
    control.list.set_selected_index (3);
    control.list.set_item_height (60);
    armed := True;
    control.list.arrange ((0, 0, 120, 120));
    state := control.list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, callback_count = 1 and then
       control.list.get_item_height = 90 and then
       control.first_row.get_height = 60 and then state.line_step = 60 and then
       state.content_extent = 600 and then state.offset = 60,
       "Ensure-visible notification reentry must leave one coherent captured-height frame.");
    control.list.arrange ((0, 0, 120, 120));
    state := control.list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, control.first_row.get_height = 90 and then
       state.line_step = 90 and then state.offset = 150,
       "Notification reentry must retain the newer requested height and visibility work.");

    control.list.set_item_height (40);
    control.list.arrange ((0, 0, 120, 80));
    control.list.get_vertical_scroll_context.set_offset (40);
    control.list.set_item_height (60);
    inject_failure := True;
    armed := True;
    begin
      control.list.arrange ((0, 0, 120, 120));
    exception
      when Constraint_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then callback_count = 2 and then
       control.list.get_height = 80 and then
       control.list.get_item_height = 90 and then
       control.list.get_vertical_scroll_context.get_snapshot.line_step = 40,
       "Notification failure preserves its exception, old geometry and newer requested work.");
    inject_failure := False;
    control.list.arrange ((0, 0, 120, 120));
    state := control.list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, control.first_row.get_height = 90 and then
       state.line_step = 90 and then state.offset = 150,
       "The next pass after notification failure must commit the retained latest intent.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Notification reentry and failure release all lifetime holds.");
  exception
    when others => cleanup; raise;
  end test_live_item_height_scroll_notification_reentry;

  procedure test_live_item_height_tall_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 3);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    wheel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Logical_Distance,
                 x => 0, y => 0, delta_x => 0, delta_y => 150),
       others => <>);
    state : Guiyom.Widget.Scroll.Snapshot;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.arrange ((0, 0, 120, 80));
    list.set_selected_index (3);
    list.set_item_height (300);
    list.arrange ((0, 0, 120, 0));
    list.arrange ((0, 0, 120, 100));
    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter, state.offset = 600 and then state.line_step = 300 and then
       state.content_extent = 900,
       "Zero viewport keeps pending visibility; a tall selected row starts at its leading edge.");
    for i in 1 .. 3 loop
      list.set_selected_index (0);
      list.set_selected_index (3);
      Clair.Test.Assertions.assert_true
        (reporter, list.get_vertical_scroll_context.get_offset = 600,
         "Repeated tall-row visibility requests must not alternate its top and bottom.");
    end loop;
    list.on_mouse_wheel (wheel'access);
    list.arrange ((0, 0, 120, 100));
    Clair.Test.Assertions.assert_true
      (reporter, list.get_vertical_scroll_context.get_offset = 750,
       "Ordinary scrolling can reach the tall selected row's tail without visibility snapping back.");
    destroy_list (list);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Tall-row and zero-viewport transitions release every Adapter hold.");
  exception
    when others => destroy_list (list); raise;
  end test_live_item_height_tall_selection;

  procedure test_selection_adapter_release_can_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Count_Control;
    model : aliased Height_Count_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
  begin
    control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    control.list.arrange ((0, 0, 120, 80));
    control.destroy_on_release := True;
    control.list.set_selected_index (3);
    Clair.Test.Assertions.assert_true
      (reporter, control.list = null,
       "Selection must not resume logical work after Adapter.release destroys the list.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Selection release-callback destruction settles its retained operands exactly once.");
  exception
    when others => destroy_list (control.list); raise;
  end test_selection_adapter_release_can_destroy;

  procedure test_failed_arrange_closes_row_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    control : aliased Height_Reentry_Control;
    model : aliased Height_Reentry_Adapter :=
      (counts => counts'unchecked_access, item_count => 10,
       control => control'unchecked_access);
    root : Guiyom.Widget.Widget_Access := null;
    failed : Boolean := False;
    old_offset : Guiyom.Coord;
    batch : Guiyom.Render_Commands.Batch;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release,
       button => (x => 1, y => 1, which => Guiyom.Events.Left, others => <>),
       others => <>);
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 1, y => 1), others => <>);
    wheel : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Logical_Distance,
                 x => 0, y => 0, delta_x => 0, delta_y => 10), others => <>);
    key : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Down, others => <>),
               others => <>), others => <>);
    procedure cleanup is
    begin
      if root /= null then
        control.list := null;
        Guiyom.Widget.destroy (root);
      end if;
      destroy_list (control.list);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    control.list := create_selection_probe (model'unchecked_access);
    root.add_child (Guiyom.Widget.Widget_Access(control.list));
    control.list.arrange ((0, 0, 120, 80));
    control.list.set_selected_index (3);
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, Guiyom.Widget.Widget_Access(control.list));
    control.list.set_item_height (60);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    control.fail_on_bind := control.bind_count + 2;
    begin
      control.list.arrange ((0, 0, 120, 120));
    exception
      when Constraint_Error => failed := True;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then control.list.get_height = 80 and then
       control.first_row.get_height = 60,
       "Failure can leave partial children while retaining the old receiving Geometry.");
    control.list.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, batch.commands.is_empty,
       "Failed arrange must suppress background and owned row drawing until recovery.");
    old_offset := control.list.get_vertical_scroll_context.get_offset;
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Motion, motion'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    control.list.on_mouse_wheel (wheel'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, control.list.get_selected_index = 3 and then
       Selection_Probe(control.list.all).activation_count = 0 and then
       control.list.get_vertical_scroll_context.get_offset = old_offset,
       "Partial rows admit no stale/fresh pointer activation, wheel or navigation.");
    control.list.set_selected_index (5);
    Clair.Test.Assertions.assert_true
      (reporter, control.list.get_selected_index = 5 and then
       control.list.get_vertical_scroll_context.get_offset = old_offset,
       "Programmatic selection remains available while its visibility waits for recovery.");
    control.list.arrange ((0, 0, 120, 120));
    Clair.Test.Assertions.assert_true
      (reporter, control.list.get_vertical_scroll_context.get_snapshot.line_step = 60 and then
       control.list.get_vertical_scroll_context.get_offset = 180,
       "Successful recovery commits active height and the current pending selection visibility.");
    Guiyom.Render_Commands.clear (batch);
    control.list.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, not batch.commands.is_empty,
       "A complete successful pass reopens row drawing.");
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Key_Press, key'access);
    control.list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter, Selection_Probe(control.list.all).activation_count = 1 and then
       control.list.get_selected_index = 5 and then
       control.list.get_vertical_scroll_context.get_offset = 190,
       "Successful recovery reopens pointer, keyboard and wheel admission.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Failed arrangement, suppressed input and recovery balance all lifetime holds.");
  exception
    when others => cleanup; raise;
  end test_failed_arrange_closes_row_admission;

  procedure test_arrangement_visibility_settles_layout
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (independent_rows : Boolean) is
      counts : aliased Counter;
      control : aliased Height_Reentry_Control;
      model : aliased Height_Reentry_Adapter :=
        (counts => counts'unchecked_access, item_count => 10,
         control => control'unchecked_access);
      layouts : aliased Natural := 0;
      root : Guiyom.Widget.Widget_Access := null;
      before_retirement : Natural;
      procedure cleanup is
      begin
        control.check_retirement_boundary := False;
        if root /= null then
          control.list := null;
          Guiyom.Widget.destroy (root);
        end if;
        destroy_list (control.list);
      end cleanup;
    begin
      control.independent_rows := independent_rows;
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (layout_invalidation_counter => layouts'unchecked_access);
      control.list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
      root.add_child (Guiyom.Widget.Widget_Access(control.list));
      control.list.arrange ((0, 0, 120, 80));
      control.check_retirement_boundary := True;
      layouts := 0;
      control.list.arrange ((0, 0, 120, 80));
      Clair.Test.Assertions.assert_equal_natural
        (reporter, layouts, 0,
         "Stable pooled-row arrangement must not reschedule root layout demand.");

      control.invalidate_on_bind := True;
      control.list.arrange ((0, 0, 120, 80));
      Clair.Test.Assertions.assert_equal_natural
        (reporter, layouts, 1,
         "Adapter binding retains its independently scheduled layout demand.");
      layouts := 0;
      control.list.arrange ((0, 0, 120, 80));
      Clair.Test.Assertions.assert_equal_natural
        (reporter, layouts, 0,
         "The next unchanged pass must settle without clearing newer demand globally.");

      before_retirement := control.retirement_count;
      control.list.arrange ((0, 0, 120, 0));
      Clair.Test.Assertions.assert_true
        (reporter, layouts = 0 and then not control.first_row.is_visible,
         "An empty viewport hides owner-managed rows without recursively invalidating layout.");
      if independent_rows then
        Clair.Test.Assertions.assert_true
          (reporter, control.retirement_count > before_retirement,
           "Hiding rows retains pointer retirement under each distinct row boundary.");
      end if;
      control.list.arrange ((0, 0, 120, 80));
      Clair.Test.Assertions.assert_true
        (reporter, layouts = 0 and then control.first_row.is_visible,
         "Restoring pooled rows is arrangement state, not another layout request.");
      cleanup;
      Clair.Test.Assertions.assert_equal_natural
        (reporter, counts.retained, counts.released,
         "Both ordinary and distinct-boundary row pools retain balanced ownership.");
    exception
      when others => cleanup; raise;
    end check;
  begin
    check (False);
    check (True);
  end test_arrangement_visibility_settles_layout;

  procedure test_wheel_preserves_three_row_policy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    creations      : aliased Counter;
    model           : aliased Virtualization_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       creations  => creations'unchecked_access,
       item_count => 100);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    wheel : aliased Guiyom.Events.Event :=
      (kind  => Guiyom.Events.Mouse_Wheel,
       wheel => (unit => Guiyom.Events.Scroll_Lines,
                 x => 0, y => 0, delta_x => 0, delta_y => 1),
       others => <>);
    state : Guiyom.Widget.Scroll.Snapshot;
  begin
    list := Guiyom.Widget.List_View.create
      (model'unchecked_access, item_height => 24);
    list.arrange ((x => 0, y => 0, width => 120, height => 80));

    state := list.get_vertical_scroll_context.get_snapshot;
    Clair.Test.Assertions.assert_true
      (reporter,
       state.line_step = 24 and then state.offset = 0,
       "List_View must publish one row as the shared Scroll line step.");

    list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll.get_offset (list.get_vertical_scroll_context.all) = 72,
       "One List_View wheel unit must preserve the existing three-row movement policy through Scroll line movement.");

    wheel.wheel.delta_y := -1;
    list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll.get_offset (list.get_vertical_scroll_context.all) = 0,
       "Reverse List_View wheel movement must use the same row line step and clamp coherently.");

    wheel.wheel.unit := Guiyom.Events.Logical_Distance;
    wheel.wheel.delta_y := 5;
    list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter, list.get_vertical_scroll_context.get_offset = 5,
       "Precise wheel distance must not be multiplied by the List_View row policy.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_wheel_preserves_three_row_policy;

  procedure test_extreme_wheel_delta_clamps_without_overflow
    (reporter : in out Clair.Test.Reporter.Context)
  is
    adapter_counts : aliased Counter;
    creations      : aliased Counter;
    model           : aliased Virtualization_Adapter :=
      (counts     => adapter_counts'unchecked_access,
       creations  => creations'unchecked_access,
       item_count => 1_000_000_000);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    wheel : aliased Guiyom.Events.Event :=
      (kind  => Guiyom.Events.Mouse_Wheel,
       wheel =>
         (unit => Guiyom.Events.Scroll_Lines,
          x       => 0,
          y       => 0,
          delta_x => 0,
          delta_y => Guiyom.Coord'last),
       others => <>);
    maximum_scroll : Guiyom.Coord;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.arrange ((x => 0, y => 0, width => 120, height => 80));

    maximum_scroll :=
      Guiyom.Widget.Scroll.get_max_offset
        (list.get_vertical_scroll_context.all);

    list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll.get_offset (list.get_vertical_scroll_context.all) =
         maximum_scroll,
       "Positive extreme wheel delta must clamp at the scroll maximum.");

    wheel.wheel.delta_y := Guiyom.Coord'first;
    list.on_mouse_wheel (wheel'access);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Widget.Scroll.get_offset
         (list.get_vertical_scroll_context.all) = 0,
       "Negative extreme wheel delta must clamp at zero.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_extreme_wheel_delta_clamps_without_overflow;

  procedure test_invalid_splice_is_rejected_before_state_change
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    added_failed   : Boolean := False;
    removed_failed : Boolean := False;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.set_selected_index (7);

    begin
      list.items_changed (position => 1, removed => 0, added => Natural'last);
    exception
      when Program_Error =>
        added_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       added_failed,
       "A splice whose added count exceeds the model must be rejected.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       7,
       "Rejected added-count splice must not change selection state.");

    begin
      list.items_changed (position => 1, removed => Natural'last, added => 0);
    exception
      when Program_Error =>
        removed_failed := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       removed_failed,
       "A splice with an unrepresentable old count must be rejected.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       7,
       "Rejected removed-count splice must not change selection state.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_invalid_splice_is_rejected_before_state_change;

  procedure test_selection_shifts_after_removed_items
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter := (counts     => counts'unchecked_access,
                                          item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    list.set_selected_index (7);
    list.items_changed (position => 3, removed => 2, added => 0);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       5,
       "Selection after removed range must shift backward.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_selection_shifts_after_removed_items;

  procedure test_selection_shifts_after_inserted_items
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter := (counts     => counts'unchecked_access,
                                          item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    list.set_selected_index (7);
    list.items_changed (position => 3, removed => 0, added => 2);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       9,
       "Selection after inserted range must shift forward.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_selection_shifts_after_inserted_items;

  procedure test_selection_clears_when_selected_item_removed
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter := (counts     => counts'unchecked_access,
                                          item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    list.set_selected_index (5);
    list.items_changed (position => 4, removed => 3, added => 0);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Selection inside removed range must be cleared.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_selection_clears_when_selected_item_removed;

  procedure test_invalid_direct_selection_is_transactional
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list         : Guiyom.Widget.List_View.List_View_Access := null;
    raised_error : Boolean := False;
  begin
    list := create_selection_probe (model'unchecked_access);
    list.set_selected_index (3);

    begin
      list.set_selected_index (11);
    exception
      when Program_Error =>
        raised_error := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised_error,
       "Out-of-range direct selection must be rejected explicitly.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       3,
       "Rejected direct selection must preserve committed selection.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       selection_notification_count (list),
       1,
       "Rejected direct selection must not emit a semantic notification.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_invalid_direct_selection_is_transactional;

  procedure test_reload_clears_stale_selection
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts => counts'unchecked_access,
       item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    list.set_selected_index (8);
    model.item_count := 3;
    list.reload;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Reload must clear stale selection instead of guessing identity.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_reload_clears_stale_selection;

  procedure test_reload_clears_selection_when_model_becomes_empty
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
      item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    list.set_selected_index (8);
    model.item_count := 0;
    list.reload;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Reload must clear selection when model becomes empty.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_reload_clears_selection_when_model_becomes_empty;

  procedure test_removed_selection_notifies_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := create_selection_probe (model'unchecked_access);

    list.set_selected_index (5);
    model.item_count := 7;
    list.items_changed (position => 4, removed => 3, added => 0);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Removing the selected item must clear selection.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       selection_notification_count (list),
       2,
       "Removing the selected item must add exactly one notification.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_removed_selection_notifies_once;

  procedure test_surviving_selection_shift_does_not_notify
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := create_selection_probe (model'unchecked_access);

    list.set_selected_index (7);
    model.item_count := 8;
    list.items_changed (position => 3, removed => 2, added => 0);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       5,
       "A surviving selected item must follow its shifted ordinal.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       selection_notification_count (list),
       1,
       "Ordinal shift of the same selected item must not notify again.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_surviving_selection_shift_does_not_notify;

  procedure test_reload_clear_notifies_once
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := create_selection_probe (model'unchecked_access);

    list.set_selected_index (8);
    model.item_count := 3;
    list.reload;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Reload must clear stale selection instead of guessing identity.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       selection_notification_count (list),
       2,
       "Reload selection clear must add exactly one notification.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_reload_clear_notifies_once;

  procedure test_reload_unchanged_selection_does_not_notify
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model  : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list   : Guiyom.Widget.List_View.List_View_Access := null;
  begin
    list := create_selection_probe (model'unchecked_access);

    list.set_selected_index (3);
    list.reload;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       selection_notification_count (list),
       1,
       "Reload with unchanged selection must not notify again.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_reload_unchanged_selection_does_not_notify;

  procedure test_adapter_operation_holds_last_reference
    (reporter : in out Clair.Test.Reporter.Context)
  is
    lifetime : aliased Adapter_Lifetime_Control;
    model    : aliased Blocking_Adapter :=
      (control    => lifetime'unchecked_access,
       item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    worker : Adapter_Use_Worker;
    worker_started : Boolean := False;
    released_while_active : Boolean := False;
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);
    list.arrange ((x => 0, y => 0, width => 120, height => 40));

    lifetime.arm_operation_block;
    worker.start (list, lifetime'unchecked_access);
    worker_started := True;
    lifetime.wait_until_operation_entered;

    destroy_list (list);
    released_while_active :=
      lifetime.final_release_during_operation;

    lifetime.allow_operation_return;
    lifetime.wait_until_worker_done;
    worker_started := False;

    Clair.Test.Assertions.assert_true
      (reporter,
       list = null,
       "Concurrent destroy must consume the List_View owner.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not released_while_active,
       "Adapter final release must not race an active Adapter operation.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       lifetime.active_reference_count,
       0,
       "Adapter references must drain after the blocked operation returns.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       lifetime.retained,
       lifetime.released,
       "Adapter temporary lifetime holds must balance exactly.");
  exception
    when others =>
      if worker_started then
        lifetime.allow_operation_return;
        lifetime.wait_until_worker_done;
      end if;
      destroy_list (list);
      raise;
  end test_adapter_operation_holds_last_reference;

  procedure test_selection_callback_can_destroy_list
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts  : aliased Counter;
    model   : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    control : aliased Destruction_Control;
  begin
    control.list := new Destroying_Selection_Probe;
    Destroying_Selection_Probe(control.list.all).control :=
      control'unchecked_access;
    Guiyom.Widget.List_View.initialize
      (control.list.all, model'unchecked_access, item_height => 40);

    control.list.set_selected_index (1);

    Clair.Test.Assertions.assert_true
      (reporter,
       control.list = null,
       "Selection callback must be allowed to destroy the List_View.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       counts.retained,
       "Callback destruction must balance all Adapter lifetime holds.");

    destroy_list (control.list);
  exception
    when others =>
      destroy_list (control.list);
      raise;
  end test_selection_callback_can_destroy_list;

  procedure test_selection_self_destroy_suppresses_activation
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts  : aliased Counter;
    model   : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 1);
    control : aliased Destruction_Control;
    press   : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x     => 1,
                  y     => 1,
                  which => Guiyom.Events.Left, others => <>),
       others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x     => 1,
                  y     => 1,
                  which => Guiyom.Events.Left, others => <>),
       others => <>);
  begin
    control.list := new Destroying_Selection_Probe;
    Destroying_Selection_Probe(control.list.all).control :=
      control'unchecked_access;
    Guiyom.Widget.List_View.initialize
      (control.list.all, model'unchecked_access, item_height => 40);
    control.list.arrange ((x => 0, y => 0, width => 120, height => 40));

    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       control.list = null,
       "Selection callback must destroy the owning List_View.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       control.selection_count,
       1,
       "Pointer release must commit exactly one selection callback.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       control.activation_count,
       0,
       "Self-destruction during selection must suppress activation.");

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       counts.released,
       counts.retained,
       "Self-destruction must balance all Adapter lifetime holds.");

    destroy_list (control.list);
  exception
    when others =>
      destroy_list (control.list);
      raise;
  end test_selection_self_destroy_suppresses_activation;

  procedure test_negative_pointer_y_does_not_select_item
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts  : aliased Counter;
    model   : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list    : Guiyom.Widget.List_View.List_View_Access := null;
    press   : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x     => 0,
                  y     => -1,
                  which => Guiyom.Events.Left, others => <>),
      others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x     => 0,
                  y     => -1,
                  which => Guiyom.Events.Left, others => <>),
      others => <>);
  begin
    list := Guiyom.Widget.List_View.create (model'unchecked_access, item_height => 40);

    Guiyom.Widget.Object'class(list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Press, press'access);
    Guiyom.Widget.Object'class(list.all).dispatch_event
      (Guiyom.Events.Mouse_Button_Release, release'access);

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       0,
       "Pointer events above the List_View viewport must not select an item.");

    destroy_list (list);
  exception
    when others =>
      destroy_list (list);
      raise;
  end test_negative_pointer_y_does_not_select_item;

  procedure test_pointer_selection_establishes_keyboard_focus
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    counts              : aliased Counter;
    adapter             : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list                : Guiyom.Widget.List_View.List_View_Access := null;
    list_attached       : Boolean := False;
    press               : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Press,
       button => (x => 10, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    release             : aliased Guiyom.Events.Event :=
      (kind   => Guiyom.Events.Mouse_Button_Release,
       button => (x => 10, y => 10, which => Guiyom.Events.Left, others => <>),
       others => <>);
    procedure dispatch_standard_key
      (key : Guiyom.Events.Standard_Key; consumed : Boolean := False) is
      key_event : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         text_service_consumed => consumed,
         key  =>
           (logical_key => (standard => key, others => <>),
            others => <>),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Key_Press, key_event'access);
    end dispatch_standard_key;

    procedure assert_focus_ring
      (expected : Boolean;
       message  : String)
    is
      batch      : Guiyom.Render_Commands.Batch;
      ring_found : Boolean := False;
      clipped    : Boolean := False;
    begin
      list.draw (batch);
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Clip_Rect then
          clipped := True;
        elsif command.action = Guiyom.Render_Commands.Round_Rect and then
           command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
           command.rr_border_width > 0 and then
           command.rrx < 0 and then command.rry < 0 and then
           command.rrw > 120 and then command.rrh > 80
        then
          ring_found := True;
          Clair.Test.Assertions.assert_true
            (reporter, not clipped,
             "List focus overflow must precede its row viewport clip.");
        end if;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, ring_found = expected, message);
      Guiyom.Render_Commands.clear (batch);
    exception
      when others =>
        Guiyom.Render_Commands.clear (batch);
        raise;
    end assert_focus_ring;

    procedure cleanup is
    begin
      if not window.is_null then
        if list_attached then
          list := null;
        end if;

        Guiyom.Widget.Window.destroy (window);
        list_attached := False;
      end if;

      destroy_list (list);

      if session_initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "List View Focus");
    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, item_height => 40);
    window.add_child (Guiyom.Widget.Widget_Access(list));
    list_attached := True;
    list.arrange ((x => 0, y => 0, width => 120, height => 80));

    list.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    list.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       1,
       "Pointer selection must select the clicked List_View row.");

    Clair.Test.Assertions.assert_true
      (reporter,
       list.is_focused,
       "Pointer selection must publish List_View focus state.");

    Clair.Test.Assertions.assert_true
      (reporter, not list.is_focus_visible,
       "Pointer focus must retain keyboard ownership without its ring.");
    assert_focus_ring
      (False, "Pointer-focused List_View must not paint a focus ring.");

    window.request_widget_focus (Guiyom.Widget.Widget_Access(list));
    Clair.Test.Assertions.assert_true
      (reporter, list.is_focused and then list.is_focus_visible,
       "Programmatic focus must show the same List_View target.");
    assert_focus_ring
      (True, "Keyboard-visible List_View must paint its outer focus ring.");

    list.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    list.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    assert_focus_ring
      (False, "Same-target pointer focus must retire the visible ring.");

    dispatch_standard_key (Guiyom.Events.Standard_Space);
    dispatch_standard_key (Guiyom.Events.Standard_Down, consumed => True);
    Clair.Test.Assertions.assert_true
      (reporter, not list.is_focus_visible and then
       list.get_selected_index = 1,
       "Unhandled and IME-consumed keys must not promote List focus.");
    dispatch_standard_key (Guiyom.Events.Standard_Down);
    assert_focus_ring
      (True, "Accepted List navigation must reveal the same owner's ring.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       2,
       "Focused List_View must handle Down after pointer selection.");

    dispatch_standard_key (Guiyom.Events.Standard_Up);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       1,
       "Focused List_View must handle Up after pointer selection.");

    dispatch_standard_key (Guiyom.Events.Standard_End);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       10,
       "Focused List_View must handle End after pointer selection.");

    dispatch_standard_key (Guiyom.Events.Standard_Home);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       list.get_selected_index,
       1,
       "Focused List_View must handle Home after pointer selection.");

    window.request_widget_focus
      (Guiyom.Widget.Widget_Access(list), show_indicator => False);
    dispatch_standard_key (Guiyom.Events.Standard_Up);
    assert_focus_ring
      (True, "Accepted List endpoint navigation must reveal its ring.");
    window.request_widget_focus (Guiyom.Widget.Widget_Access(list));
    list.set_enabled (False);
    assert_focus_ring
      (False, "Disabling List_View must retire the focus ring.");
    list.set_enabled (True);
    window.request_widget_focus (Guiyom.Widget.Widget_Access(list));
    list.set_visible (False);
    assert_focus_ring
      (False, "Hidden List_View must not publish focus drawing.");
    list.set_visible (True);
    adapter.item_count := 0;
    list.reload;
    list.arrange ((x => 0, y => 0, width => 120, height => 80));
    window.request_widget_focus
      (Guiyom.Widget.Widget_Access(list), show_indicator => False);
    dispatch_standard_key (Guiyom.Events.Standard_Down);
    assert_focus_ring (False, "Empty List navigation is not admitted.");
    window.request_widget_focus (Guiyom.Widget.Widget_Access(list));
    assert_focus_ring
      (True, "Empty List_View must still indicate keyboard-visible focus.");
    window.request_widget_focus (null);
    assert_focus_ring
      (False, "Clearing List_View focus must remove its ring.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_pointer_selection_establishes_keyboard_focus;

  procedure test_selection_scroll_uses_logical_item_height
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session             : aliased Guiyom.Session.Context;
    session_initialized : Boolean := False;
    window              : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    counts              : aliased Counter;
    adapter             : aliased Counting_Adapter :=
      (counts     => counts'unchecked_access,
       item_count => 10);
    list                : Guiyom.Widget.List_View.List_View_Access := null;
    list_attached       : Boolean := False;
    scroll_value        : Guiyom.Coord;

    procedure cleanup is
    begin
      if not window.is_null then
        if list_attached then
          list := null;
        end if;

        Guiyom.Widget.Window.destroy (window);
        list_attached := False;
      end if;

      destroy_list (list);

      if session_initialized then
        Guiyom.Session.Runtime_Fixture.finalize (session);
        session_initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Session.Runtime_Fixture.initialize (session);
    session_initialized := True;

    window := Guiyom.Widget.Window.create
                (context             => session'unchecked_access,
                 initial_client_size =>
                   (width  => Guiyom.Extent(320),
                    height => Guiyom.Extent(240)),
                 title               => "List View Scale");

    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, item_height => 40);
    window.add_child (Guiyom.Widget.Widget_Access(list));
    list_attached := True;

    declare
      resize_event : aliased Guiyom.Events.Event :=
        (kind   => Guiyom.Events.Window_Resize,
         resize =>
           (observation =>
              (source_generation => 0, rejected_show_revision => 0,
            sequence => 1,
               display_scale_numerator => 2,
               display_scale_denominator => 1,
               text_scale_factor_numerator => 1,
               text_scale_factor_denominator => 1,
               logical_extent_available => True,
               logical_width => 320,
               logical_height => 240,
               physical_extent_available => True,
               physical_width => 640,
               physical_height => 480,
               presentation_available => True,
               applied_size_control_revision => 0)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, resize_event'access);
    end;

    list.arrange ((x => 0, y => 0, width => 120, height => 80));
    list.set_selected_index (3);
    scroll_value := Guiyom.Widget.Scroll.get_offset
      (list.get_vertical_scroll_context.all);

    Clair.Test.Assertions.assert_true
      (reporter,
       scroll_value = 40,
       "List_View selection scrolling must stay in logical coordinates.");

    cleanup;
  exception
    when others =>
      cleanup;
      raise;
  end test_selection_scroll_uses_logical_item_height;

  procedure test_keyboard_count_focus_aba
    (reporter : in out Clair.Test.Reporter.Context)
  is
    procedure check (count_callback : Positive) is
      counts : aliased Counter;
      control : aliased Count_Focus_Control;
      model : aliased Refocusing_Count_Adapter :=
        (Counting_Adapter'
           (counts => counts'unchecked_access, item_count => 10)
         with focus_control => control'unchecked_access);
      root : Guiyom.Widget.Widget_Access := null;
      list : Guiyom.Widget.List_View.List_View_Access := null;
      other : Guiyom.Widget.Widget_Access := null;
      list_attached : Boolean := False;
      other_attached : Boolean := False;
      before : Natural;
      key : aliased constant Guiyom.Events.Event :=
        (kind => Guiyom.Events.Key_Press,
         key => (logical_key =>
                   (standard => Guiyom.Events.Standard_Down, others => <>),
                 others => <>), others => <>);
      procedure cleanup is
      begin
        control.remaining := 0;
        if list_attached then list := null; end if;
        if other_attached then other := null; end if;
        if root /= null then Guiyom.Widget.destroy (root); end if;
        if list /= null then destroy_list (list); end if;
        if other /= null then Guiyom.Widget.destroy (other); end if;
      end cleanup;
    begin
      root := Guiyom.Widget.Tester.create_root_endpoint_probe;
      list := create_selection_probe (model'unchecked_access);
      other := Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Other focus owner"));
      other.set_focusable (True);
      root.add_child (Guiyom.Widget.Widget_Access(list));
      list_attached := True;
      root.add_child (other);
      other_attached := True;
      list.arrange ((x => 0, y => 0, width => 120, height => 80));
      list.set_selected_index (1);
      Guiyom.Widget.Tester.request_root_probe_focus_for_test
        (root, Guiyom.Widget.Widget_Access(list), show_indicator => False);
      before := selection_notification_count (list);
      control.root := root;
      control.target := Guiyom.Widget.Widget_Access(list);
      control.other := other;
      control.remaining := count_callback;
      Guiyom.Widget.Object'class(list.all).dispatch_event
        (Guiyom.Events.Key_Press, key'access);
      Clair.Test.Assertions.assert_true
        (reporter, control.turned_over and then
         control.calls = count_callback and then
         list.is_focused and then not list.is_focus_visible and then
         list.get_selected_index = 1 and then
         selection_notification_count (list) = before,
         "Count callback focus-away/back must reject stale keyboard " &
         "selection and indication at either count boundary.");
      Guiyom.Widget.Object'class(list.all).dispatch_event
        (Guiyom.Events.Key_Press, key'access);
      Clair.Test.Assertions.assert_true
        (reporter, list.is_focus_visible and then
         list.get_selected_index = 2 and then
         selection_notification_count (list) = before + 1,
         "Fresh keyboard input must recover after rejected focus ABA.");
      cleanup;
      Clair.Test.Assertions.assert_equal_natural
        (reporter, counts.retained, counts.released,
         "Count callback reentry must balance adapter ownership.");
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          begin
            cleanup;
          exception
            when others => null;
          end;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end check;
  begin
    check (1);
    check (2);
  end test_keyboard_count_focus_aba;

  -- Extend existing Destruction_Control with indicator_seen := False, and
  -- assign it before the existing on_selection_changed destroys control.list.
  procedure test_keyboard_selection_callback_destroy
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    model : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 10);
    control : aliased Destruction_Control;
    root : Guiyom.Widget.Widget_Access := null;
    attached : Boolean := False;
    key : aliased constant Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key => (logical_key =>
                 (standard => Guiyom.Events.Standard_Down, others => <>),
               others => <>), others => <>);
    procedure cleanup is
    begin
      if attached then control.list := null; end if;
      if root /= null then Guiyom.Widget.destroy (root); end if;
      destroy_list (control.list);
    end cleanup;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    control.list := new Destroying_Selection_Probe;
    Destroying_Selection_Probe(control.list.all).control :=
      control'unchecked_access;
    Guiyom.Widget.List_View.initialize
      (control.list.all, model'unchecked_access, item_height => 40);
    root.add_child (Guiyom.Widget.Widget_Access(control.list));
    attached := True;
    control.list.arrange ((x => 0, y => 0, width => 120, height => 80));
    Guiyom.Widget.Tester.request_root_probe_focus_for_test
      (root, Guiyom.Widget.Widget_Access(control.list),
       show_indicator => False);
    Guiyom.Widget.Object'class(control.list.all).dispatch_event
      (Guiyom.Events.Key_Press, key'access);
    Clair.Test.Assertions.assert_true
      (reporter, control.list = null and then
       control.selection_count = 1 and then control.indicator_seen,
       "Keyboard selection commits indication before a callback may " &
       "destroy the exact List_View.");
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Keyboard callback destruction settles all adapter ownership.");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin
          cleanup;
        exception
          when others => null;
        end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_keyboard_selection_callback_destroy;

  procedure test_list_external_focus_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root, widget : Guiyom.Widget.Widget_Access := null;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    attached : Boolean := False;
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 0);
    definition : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    scales : constant array (1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];

    function find_focus return Guiyom.Render_Commands.Command is
      result : Guiyom.Render_Commands.Command :=
        (action => Guiyom.Render_Commands.None);
    begin
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Round_Rect and then
           command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
           command.rr_border_color = definition.palette.focus_ring
        then
          if result.action /= Guiyom.Render_Commands.None then
            raise Program_Error with "Duplicate List focus command";
          end if;
          result := command;
        end if;
      end loop;
      return result;
    end find_focus;

    procedure check (expected : Boolean) is
      ring : Guiyom.Render_Commands.Command;
      focus_seen, clipped : Boolean := False;
    begin
      Guiyom.Render_Commands.clear (batch);
      list.draw (batch);
      ring := find_focus;
      Clair.Test.Assertions.assert_true
        (reporter,
         (ring.action = Guiyom.Render_Commands.Round_Rect) = expected,
         "List focus command admission follows visibility and geometry.");
      if expected then
        Clair.Test.Assertions.assert_true
          (reporter, ring.rrx = -2 and then ring.rry = -2 and then
           ring.rrw = 124 and then ring.rrh = 84 and then
           ring.rr_radius = 0 and then ring.rr_border_width = 2,
           "Empty-data List retains its square whole-viewport outline " &
           "at coherent logical display scales.");
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Clip_Rect then
            Clair.Test.Assertions.assert_true
              (reporter, focus_seen,
               "List focus remains before the row viewport clip.");
            clipped := True;
          elsif command.action = Guiyom.Render_Commands.Round_Rect and then
                command.rr_fill_color = Guiyom.COLOR_TRANSPARENT and then
                command.rr_border_color = definition.palette.focus_ring
          then
            Clair.Test.Assertions.assert_true
              (reporter, not clipped,
               "The List outline must not be inserted inside row clipping.");
            focus_seen := True;
          end if;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, clipped, "List still publishes its content viewport.");
      end if;
      Guiyom.Render_Commands.clear (batch);
    end check;

    procedure cleanup is
      owned_root : Guiyom.Widget.Widget_Access := root;
      owned_list : Guiyom.Widget.List_View.List_View_Access :=
        (if attached then null else list);
      failed : Boolean := False;
      primary : Ada.Exceptions.Exception_Occurrence;

      procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
      begin
        if not failed then
          Ada.Exceptions.Save_Occurrence (primary, failure);
          failed := True;
        end if;
      end remember;
    begin
      root := null;
      widget := null;
      list := null;
      attached := False;
      begin Guiyom.Render_Commands.clear (batch);
      exception when failure : others => remember (failure); end;
      if owned_list /= null then
        begin destroy_list (owned_list);
        exception when failure : others => remember (failure); end;
      end if;
      if owned_root /= null then
        begin Guiyom.Widget.destroy (owned_root);
        exception when failure : others => remember (failure); end;
      end if;
      if failed then Ada.Exceptions.Reraise_Occurrence (primary); end if;
    end cleanup;
  begin
    for dark in Boolean loop
      for scale of scales loop
        definition := (if dark then Guiyom.Theme.Guiyom.dark
                       else Guiyom.Theme.Guiyom.light);
        definition.metrics.focus_ring_width := 2;
        definition.metrics.focus_ring_offset := 2;
        root := Guiyom.Widget.Tester.create_root_endpoint_probe
          (theme => definition,
           scales => (display_scale => scale,
                      text_scale_factor => Guiyom.UNIT_SCALE,
                      font_scale => scale));
        list := Guiyom.Widget.List_View.create
          (adapter'unchecked_access, item_height => 40);
        widget := Guiyom.Widget.Widget_Access(list);
        root.add_child (widget);
        attached := True;
        list.arrange ((0, 0, 120, 80));
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, widget);
        check (True);

        definition.metrics.focus_ring_offset := Guiyom.Extent'Last / 2;
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        declare
          rejected : Boolean := False;
          ring : Guiyom.Render_Commands.Command;
        begin
          begin list.draw (batch);
          exception when Constraint_Error => rejected := True; end;
          ring := find_focus;
          Clair.Test.Assertions.assert_true
            (reporter, rejected and then
             ring.action = Guiyom.Render_Commands.None,
             "List rejects unrepresentable external focus before emitting " &
             "a distorted outline.");
        end;
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, widget, show_indicator => False);
        check (False);
        list.set_enabled (False);
        Guiyom.Widget.Tester.set_focus_visible_for_test (list.all, True);
        check (False);
        list.set_enabled (True);
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, widget);
        list.set_visible (False);
        check (False);
        list.set_visible (True);
        Guiyom.Widget.Tester.request_root_probe_focus_for_test
          (root, widget);
        definition.metrics.focus_ring_width := 0;
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        check (False);

        definition.metrics.focus_ring_width := 2;
        definition.metrics.focus_ring_offset := 2;
        Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
        list.arrange ((0, 0, 0, 0));
        check (False);
        list.arrange ((0, 0, 120, 80));
        check (True);
        cleanup;
        Clair.Test.Assertions.assert_true
          (reporter, counts.retained = counts.released,
           "List focus geometry fixture returns exact Adapter ownership.");
      end loop;
    end loop;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_list_external_focus_geometry;

  procedure test_common_item_surface
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root : Guiyom.Widget.Widget_Access := null;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 3);
    definition : Guiyom.Theme.Definition;
    batch : Guiyom.Render_Commands.Batch;
    motion : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Motion,
       motion => (x => 1, y => 41), others => <>);
    selected_seen, hover_seen : Boolean;
    scales : constant array (1 .. 3) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (2, 1)];
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press,
       button => (x => 1, y => 41, which => Guiyom.Events.Left, others => <>),
       others => <>);
    leave : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Leave, others => <>);
  begin
    for dark in Boolean loop
      for scale of scales loop
      definition := (if dark then Guiyom.Theme.Guiyom.dark
                     else Guiyom.Theme.Guiyom.light);
      definition.palette.background := (99, 98, 97, 255);
      root := Guiyom.Widget.Tester.create_root_endpoint_probe
        (theme => definition,
         scales => (display_scale => scale, text_scale_factor => Guiyom.UNIT_SCALE,
                    font_scale => scale));
      list := Guiyom.Widget.List_View.create
        (adapter'unchecked_access, item_height => 40);
      root.add_child (Guiyom.Widget.Widget_Access(list));
      list.arrange ((0, 0, 120, 120));
      list.set_selected_index (1);
      list.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
      list.draw (batch);
      Clair.Test.Assertions.assert_true
        (reporter,
         not batch.commands.is_empty and then
         batch.commands(1).action = Guiyom.Render_Commands.Rect and then
         batch.commands(1).rx = 0 and then batch.commands(1).ry = 0 and then
         batch.commands(1).rw = 120 and then batch.commands(1).rh = 120 and then
         batch.commands(1).r_border_width = 0 and then
         batch.commands(1).r_fill_color =
           definition.palette.view_background and then
         batch.commands(1).r_fill_color /= definition.palette.background,
         "List viewport uses its independent Theme view background.");
      selected_seen := False;
      hover_seen := False;
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Round_Rect then
          if command.rr_fill_color = definition.palette.selection_bg then
            selected_seen := command.rrx = 4 and then command.rry = 2 and then
              command.rrw = 112 and then command.rrh = 36 and then
              command.rr_radius = 8;
          elsif command.rry = 42 then
            hover_seen := command.rrx = 4 and then command.rrw = 112 and then
              command.rrh = 36 and then command.rr_radius = 8 and then
              command.rr_fill_color =
                (if dark then Guiyom.Color_RGBA'(44, 44, 44, 255)
                 else Guiyom.Color_RGBA'(232, 232, 232, 255));
          end if;
        end if;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, selected_seen and then hover_seen,
         "Selected and hovered rows share inset rounded geometry and neutral hover.");
      Clair.Test.Assertions.assert_true
        (reporter, list.get_width = 120 and then list.get_height = 120 and then
         list.get_item_height = 40 and then list.get_selected_index = 1,
         "Item state paint preserves allocation and persistent selection.");
      Guiyom.Render_Commands.clear (batch);
      list.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
      list.draw (batch);
      hover_seen := False;
      for command of batch.commands loop
        if command.action = Guiyom.Render_Commands.Round_Rect and then
           command.rry = 42
        then
          hover_seen := command.rr_fill_color =
            definition.palette.item_bg(Guiyom.Theme.Pressed);
        end if;
      end loop;
      Clair.Test.Assertions.assert_true
        (reporter, hover_seen and then list.get_selected_index = 1,
         "Unselected press uses neutral item feedback without committing selection.");
      Guiyom.Render_Commands.clear (batch);
      list.set_enabled (False);
      list.draw (batch);
      declare
        fills : Natural := 0;
      begin
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Round_Rect then
            fills := fills + 1;
          end if;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, fills = 1,
           "Disabled items suppress transient surfaces and retain selection.");
      end;
      Guiyom.Render_Commands.clear (batch);
      list.set_enabled (True);
      list.dispatch_event (Guiyom.Events.Mouse_Leave, leave'access);
      motion.motion.y := 1;
      press.button.y := 1;
      list.dispatch_event (Guiyom.Events.Mouse_Motion, motion'access);
      list.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
      list.draw (batch);
      declare
        fills : Natural := 0;
      begin
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Round_Rect then
            fills := fills + 1;
            Clair.Test.Assertions.assert_true
              (reporter, command.rr_fill_color = definition.palette.selection_bg,
               "Selected hover/press retains one coherent selection role.");
          end if;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, fills = 1, "Selected hover/press never stacks row fills.");
      end;
      Guiyom.Render_Commands.clear (batch);
      list.dispatch_event (Guiyom.Events.Mouse_Leave, leave'access);
      motion.motion.y := 41;
      press.button.y := 41;

      declare
        child : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.retain_child_for_test (list.all, 1);
        present, underlined : Boolean;
        color : Guiyom.Color_RGBA;
      begin
        Guiyom.Widget.Label.Tester.capture_text_presentation_state_for_test
          (Guiyom.Widget.Label.Object(child.all), present, color, underlined);
        declare
          held : constant Guiyom.Widget.Widget_Access := child;
        begin
          child := null;
          Guiyom.Widget.release_live (held);
        end;
        Clair.Test.Assertions.assert_true
          (reporter, not present,
           "List surfaces do not override arbitrary adapter-owned Label content.");
      exception
        when others =>
          if child /= null then Guiyom.Widget.release_live (child); end if;
          raise;
      end;
      for extent in 0 .. 9 loop
        list.set_item_height (Guiyom.Coord(extent + 1));
        list.arrange ((0, 0, Guiyom.Coord(extent), Guiyom.Coord(3 * (extent + 1))));
        list.draw (batch);
        for command of batch.commands loop
          if command.action = Guiyom.Render_Commands.Round_Rect then
            Clair.Test.Assertions.assert_true
              (reporter, command.rrx >= 0 and then command.rry >= 0 and then
               command.rrw > 0 and then command.rrh > 0 and then
               command.rrx + command.rrw <= Guiyom.Coord(extent) and then
               command.rry + command.rrh <= Guiyom.Coord(extent + 1) and then
               command.rr_radius <= Guiyom.Coord'min(command.rrw, command.rrh) / 2,
               "Tiny item surfaces stay bounded or emit no surface.");
          end if;
        end loop;
        Guiyom.Render_Commands.clear (batch);
      end loop;
      adapter.item_count := 0;
      list.reload;
      list.arrange ((0, 0, 120, 120));
      list.draw (batch);
      Clair.Test.Assertions.assert_true
        (reporter, not batch.commands.is_empty and then
         batch.commands(1).action = Guiyom.Render_Commands.Rect and then
         batch.commands(1).r_fill_color =
           definition.palette.view_background and then
         list.get_selected_index = 0,
         "Empty List_View still fills one viewport, without row surfaces.");
      Guiyom.Render_Commands.clear (batch);
      list := null;
      Guiyom.Widget.destroy (root);
      adapter.item_count := 3;
      end loop;
    end loop;
    declare
      bounds : Guiyom.Rect;
      radius : Guiyom.Extent;
      metrics : Guiyom.Theme.Metrics := Guiyom.Theme.default_definition.metrics;
    begin
      Guiyom.Widget.Tester.item_surface_for_test
        (Guiyom.Extent'Last, Guiyom.Extent'Last, metrics, bounds, radius);
      Clair.Test.Assertions.assert_true
        (reporter, bounds.x = 4 and then bounds.y = 2 and then
         bounds.width = Guiyom.Coord'Last - 8 and then
         bounds.height = Guiyom.Coord'Last - 4 and then radius = 8,
         "Maximum representable row geometry is inset without overflow.");
      metrics.item_inset_horizontal := Guiyom.Extent'Last;
      metrics.item_inset_vertical := Guiyom.Extent'Last;
      metrics.control_corner_radius := Guiyom.Extent'Last;
      Guiyom.Widget.Tester.item_surface_for_test
        (Guiyom.Extent'Last, Guiyom.Extent'Last, metrics, bounds, radius);
      Clair.Test.Assertions.assert_true
        (reporter, bounds.width = 1 and then bounds.height = 1 and then radius = 0,
         "Extreme Theme insets clamp before multiplication/subtraction.");
    end;
    Clair.Test.Assertions.assert_true
      (reporter, counts.retained = counts.released,
       "Item surface fixture returns Adapter ownership.");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin Guiyom.Render_Commands.clear (batch);
        exception when others => null; end;
        begin
          if root /= null then Guiyom.Widget.destroy (root);
          elsif list /= null then destroy_list (list); end if;
        exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_common_item_surface;

  procedure test_metric_stale_and_failure
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized, acquired : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    root, pending : Guiyom.Widget.Widget_Access := null;
    factory : aliased Metric_Factory;
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 0);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    status : Clair.Status.Code;
    height : Guiyom.Coord := 0;
    cleanup_attempted, failed, changed : Boolean := False;
    before, after : Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot;
    unconstrained : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (320)),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
    procedure change_theme is
    begin
      theme.typography.default_font.size := theme.typography.default_font.size + 3;
      window.set_theme (theme);
      changed := True;
    end change_theme;
    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      if pending /= null then Guiyom.Widget.destroy (pending); end if;
      if root /= null then Guiyom.Widget.release_live (root); root := null; end if;
      list := null;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if acquired then
        status := Guiyom.Text_Layout.Reference_Provider.get_provider.release;
        if status /= Clair.Status.OK then raise Program_Error; end if;
        acquired := False;
      end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    status := Guiyom.Text_Layout.Reference_Provider.get_provider.acquire;
    if status /= Clair.Status.OK then raise Program_Error; end if;
    acquired := True;
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Metric staging");
    root := Guiyom.Widget.Window.Tester.retain_widget_for_test (window);
    root.bind_text_layout_factory (factory'unchecked_access);
    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, preferred_visible_rows => 3);
    pending := Guiyom.Widget.Widget_Access(list);
    window.add_child (pending); pending := null;
    factory.before_create := change_theme'unrestricted_access;

    Guiyom.Widget.Window.Tester.set_realized_for_test (window, True);
    declare
      ev : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize,
         resize => (observation =>
           (source_generation => 0, rejected_show_revision => 0,
            sequence => 1, display_scale_numerator => 1,
            display_scale_denominator => 1,
            text_scale_factor_numerator => 1, text_scale_factor_denominator => 1,
            logical_extent_available => True, logical_width => 320,
            logical_height => 240, physical_extent_available => True,
            physical_width => 320, physical_height => 240,
            presentation_available => True, applied_size_control_revision => 0)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, ev'access);
    end;
    -- No direct List.measure/arrange or forced paint completion: ordinary
    -- Session opportunities must discover, discard stale, rearm and publish.
    for attempt in 1 .. 32 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    end loop;
    height := list.get_item_height;
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, changed and then height > 0 and then
       after.compute_successes = 2 and then
       list.get_measure_result.preferred.height = Guiyom.Extent(3 * height),
       "Stale metric is discarded and ordinary Window opportunities publish the new key");
    Clair.Test.Assertions.assert_true
      (reporter, not Guiyom.Widget.Window.Tester.is_layout_pending (window),
       "Automatic metric rearm settles Window layout without application polling");

    change_theme;
    list.measure (unconstrained);
    before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Guiyom.Text_Layout.Reference_Provider.fail_compute_on (before.compute_attempts + 1);
    begin
      Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    exception
      when failure : Program_Error =>
        if Ada.Exceptions.Exception_Message (failure) /=
          "reference text layout injected compute failure"
        then
          raise;
        end if;
        failed := True;
    end;
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, failed and then after.live_layouts = 0 and then
        after.compute_attempts = before.compute_attempts + 1,
       "Metric failure settles scratch layout and reports the failure");
    for attempt in 1 .. 8 loop
      Guiyom.Session.Tester.process_event_queue_opportunity_for_test (session);
    end loop;
    before := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, before.compute_attempts = after.compute_attempts and then
        not Guiyom.Widget.Window.Tester.is_paint_pending (window),
       "The same failed metric key does not self-spin or silently retry");
    cleanup;
    after := Guiyom.Text_Layout.Reference_Provider.diagnostics;
    Clair.Test.Assertions.assert_true
      (reporter, after.live_layouts = 0 and then after.provider_references = 0,
       "Metric fixture retires its exact font resources");
  exception
    when failure : others =>
      begin cleanup; exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end test_metric_stale_and_failure;

  procedure test_automatic_height_and_viewport
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    initialized : Boolean := False;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 10);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    label : Guiyom.Widget.Label.Label_Access := null;
    pending : Guiyom.Widget.Widget_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    cleanup_attempted : Boolean := False;
    theme : Guiyom.Theme.Definition := Guiyom.Theme.default_definition;
    old_height, height, offset : Guiyom.Coord;
    result : Guiyom.Measure_Result;
    unconstrained : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (320)),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));

    procedure observe_scale (numerator, denominator, text_numerator : Positive;
                             sequence : Positive) is
      ev : aliased Guiyom.Events.Event :=
        (kind => Guiyom.Events.Window_Resize,
         resize => (observation =>
           (source_generation => 0, rejected_show_revision => 0,
            sequence => Guiyom.Window_Surface_Observation_Sequence(sequence),
            display_scale_numerator => Interfaces.Integer_32(numerator),
            display_scale_denominator => Interfaces.Integer_32(denominator),
            text_scale_factor_numerator => Interfaces.Integer_32(text_numerator),
            text_scale_factor_denominator => 1,
            logical_extent_available => True, logical_width => 320,
            logical_height => 240, physical_extent_available => True,
            physical_width => Interfaces.Integer_64(320 * numerator / denominator),
            physical_height => Interfaces.Integer_64(240 * numerator / denominator),
            presentation_available => True, applied_size_control_revision => 0)),
         others => <>);
    begin
      Guiyom.Widget.Window.Tester.dispatch_event_for_test
        (window, Guiyom.Events.Window_Resize, ev'access);
    end observe_scale;

    procedure adopt_pending is
    begin
      window.add_child (pending);
      pending := null;
    end adopt_pending;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      if row /= null then Guiyom.Widget.release_live (row); row := null; end if;
      if pending /= null then Guiyom.Widget.destroy (pending); end if;
      list := null;
      label := null;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if initialized then
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
        initialized := False;
      end if;
    end cleanup;

    procedure assert_rows is
    begin
      list.measure (unconstrained);
      height := list.get_item_height;
      label.measure (unconstrained);
      result := label.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter, height = Guiyom.Coord(result.preferred.height) +
           2 * Guiyom.Coord(theme.metrics.list_row_padding_vertical),
         "Automatic uniform height follows actual line box and list padding");
      result := list.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter, result.preferred.height = Guiyom.Extent(3 * height),
         "Three-row preference uses current metrics");
      list.arrange ((0, 0, 320, 3 * height));
      row := Guiyom.Widget.Tester.retain_child_for_test (list.all, 1);
      Clair.Test.Assertions.assert_true
        (reporter, row /= null and then row.get_height = height and then
          list.get_vertical_scroll_context.get_snapshot.line_step = height,
         "Pooled row and Scroll adopt one resolved height");
      Guiyom.Widget.release_live (row); row := null;
    end assert_rows;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Automatic list rows");
    label := Guiyom.Widget.Label.create ("Mg");
    pending := Guiyom.Widget.Widget_Access(label);
    adopt_pending;
    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, preferred_visible_rows => 3);
    pending := Guiyom.Widget.Widget_Access(list);
    adopt_pending;

    list.measure (unconstrained);
    result := list.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter, result.preferred.height = 0,
       "Pending metric does not publish a guessed viewport");
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    assert_rows;
    old_height := height;
    observe_scale (5, 4, 1, 1);
    assert_rows;
    Clair.Test.Assertions.assert_true
      (reporter, height = old_height,
       "Fractional display scale does not double-scale logical row metrics");
    observe_scale (2, 1, 1, 2);
    assert_rows;
    Clair.Test.Assertions.assert_true
      (reporter, height = old_height,
       "Two-times display scale preserves logical row height");
    observe_scale (2, 1, 2, 3);
    list.measure (unconstrained);
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    assert_rows;
    Clair.Test.Assertions.assert_true
      (reporter, height > old_height,
       "Text scale changes the actual automatic line metric");
    old_height := height;
    list.get_vertical_scroll_context.set_offset (4 * height);
    offset := list.get_vertical_scroll_context.get_offset;

    theme.typography.default_font.size := theme.typography.default_font.size * 2;
    window.set_theme (theme);
    list.measure (unconstrained);
    list.arrange ((0, 0, 320, 3 * old_height));
    Clair.Test.Assertions.assert_true
      (reporter, list.get_vertical_scroll_context.get_offset = offset,
       "Waiting for new typography preserves previous scroll position");
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    assert_rows;
    Clair.Test.Assertions.assert_true
      (reporter, height > old_height,
       "A larger font actually increases automatic uniform height");

    list.set_item_height (height);
    theme.typography.default_font.size := theme.typography.default_font.size * 2;
    window.set_theme (theme);
    Clair.Test.Assertions.assert_true
      (reporter, list.get_item_height = height,
       "Explicit height remains independent of typography");
    list.set_item_height (Guiyom.Widget.List_View.AUTO_ITEM_HEIGHT);
    list.measure (unconstrained);
    Guiyom.Widget.Window.Tester.dispatch_visual_for_test (window);
    assert_rows;

    adapter.item_count := 0;
    list.reload;
    list.measure (unconstrained);
    result := list.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter, result.preferred.height = Guiyom.Extent(3 * height),
       "Empty lists retain the requested visible-row capacity");
    theme.metrics.list_row_padding_vertical := 0;
    window.set_theme (theme);
    label.measure (unconstrained);
    Clair.Test.Assertions.assert_true
      (reporter, list.get_item_height = label.get_measure_result.preferred.height,
       "Zero list padding resolves exactly the positive line box");
    theme.metrics.list_row_padding_vertical := Guiyom.Extent'Last;
    window.set_theme (theme);
    declare
      rejected : Boolean := False;
    begin
      begin
        height := list.get_item_height;
      exception
        when failure : Constraint_Error =>
          if Ada.Exceptions.Exception_Message (failure) /=
            "List_View automatic row height overflow" then raise; end if;
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected, "Extreme list padding is rejected without wrapping");
    end;
    theme.metrics.list_row_padding_vertical := 2;
    window.set_theme (theme);
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, counts.retained = counts.released,
       "Automatic metric use preserves exact adapter ownership");
  exception
    when failure : others =>
      begin cleanup; exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end test_automatic_height_and_viewport;

  procedure test_default_height_requires_metrics
    (reporter : in out Clair.Test.Reporter.Context)
  is
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 3);
    list : Guiyom.Widget.List_View.List_View_Access := null;
    unavailable : Boolean := False;
    cleanup_attempted : Boolean := False;
    height : Guiyom.Coord := 0;
  begin
    list := Guiyom.Widget.List_View.create (adapter'unchecked_access);
    begin
      height := list.get_item_height;
    exception
      when Program_Error => unavailable := True;
    end;
    cleanup_attempted := True;
    destroy_list (list);
    Clair.Test.Assertions.assert_true
      (reporter, unavailable and then height = 0,
       "Automatic height must not invent metrics before Provider binding");
    cleanup_attempted := False;
    adapter.item_count := 0;
    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, item_height => Guiyom.Coord'Last,
       preferred_visible_rows => 2);
    declare
      rejected : Boolean := False;
      constraints : constant Guiyom.Measure_Constraints :=
        (horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
         vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
    begin
      begin
        list.measure (constraints);
      exception
        when failure : Constraint_Error =>
          if Ada.Exceptions.Exception_Message (failure) /=
            "List_View content height exceeds logical coordinate range."
          then raise; end if;
          rejected := True;
      end;
      Clair.Test.Assertions.assert_true
        (reporter, rejected and then list.get_item_height = Guiyom.Coord'Last,
         "Preferred-row product overflow preserves the valid explicit height");
    end;
    cleanup_attempted := True;
    destroy_list (list);
  exception
    when failure : others =>
      if list /= null and then not cleanup_attempted then
        begin destroy_list (list); exception when others => null; end;
      end if;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end test_default_height_requires_metrics;

  procedure test_uniform_row_content_clip
    (reporter : in out Clair.Test.Reporter.Context)
  is
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    list : Guiyom.Widget.List_View.List_View_Access := null;
    row : Guiyom.Widget.Widget_Access := null;
    counts : aliased Counter;
    adapter : aliased Counting_Adapter :=
      (counts => counts'unchecked_access, item_count => 3);
    batch : Guiyom.Render_Commands.Batch;
    initialized, cleanup_attempted : Boolean := False;

    procedure release_row is
      held : constant Guiyom.Widget.Widget_Access := row;
    begin
      row := null;
      if held /= null then Guiyom.Widget.release_live (held); end if;
    end release_row;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      Guiyom.Render_Commands.clear (batch);
      release_row;
      if list /= null and then list.get_parent /= null then list := null; end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      destroy_list (list);
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;

    procedure check_batch is
      type Paint_State is record
        x, y : Guiyom.Coord := 0;
        clipped : Boolean := False;
        left, top, right, bottom : Guiyom.Coord := 0;
      end record;
      current : Paint_State;
      paragraphs : Natural := 0;
      rows : array (1 .. 3) of Guiyom.Rect;
    begin
      for index in rows'Range loop
        row := Guiyom.Widget.Tester.retain_child_for_test (list.all, index);
        rows(index) := row.get_geometry;
        release_row;
      end loop;
      list.draw (batch);
      declare
        -- One slot per emitted command suffices without an arbitrary stack cap.
        stack : array (1 .. Natural(batch.commands.length)) of Paint_State;
        depth : Natural := 0;
      begin
        for command of batch.commands loop
          case command.action is
            when Guiyom.Render_Commands.Save =>
              depth := depth + 1;
              stack(depth) := current;
            when Guiyom.Render_Commands.Restore =>
              Clair.Test.Assertions.assert_true
                (reporter, depth > 0, "List paint Restore has a matching Save.");
              current := stack(depth);
              depth := depth - 1;
            when Guiyom.Render_Commands.Translate =>
              current.x := current.x + command.tx;
              current.y := current.y + command.ty;
            when Guiyom.Render_Commands.Clip_Rect =>
              declare
                left : constant Guiyom.Coord := current.x + command.cx;
                top : constant Guiyom.Coord := current.y + command.cy;
                right : constant Guiyom.Coord := left + command.cw;
                bottom : constant Guiyom.Coord := top + command.ch;
              begin
                if current.clipped then
                  current.left := Guiyom.Coord'Max(current.left, left);
                  current.top := Guiyom.Coord'Max(current.top, top);
                  current.right := Guiyom.Coord'Min(current.right, right);
                  current.bottom := Guiyom.Coord'Min(current.bottom, bottom);
                else
                  current.clipped := True;
                  current.left := left; current.top := top;
                  current.right := right; current.bottom := bottom;
                end if;
              end;
            when Guiyom.Render_Commands.Draw_Paragraph =>
              paragraphs := paragraphs + 1;
              Clair.Test.Assertions.assert_true
                (reporter, paragraphs <= rows'Length and then command.para_y < 0,
                 "Real multiline paragraph exceeds its uniform row allocation.");
              Clair.Test.Assertions.assert_true
                (reporter,
                 current.clipped and then
                 current.left = 0 and then current.right = 120 and then
                 current.top = Guiyom.Coord'Max(0, rows(paragraphs).y) and then
                 current.bottom = Guiyom.Coord'Min
                   (50, rows(paragraphs).y + rows(paragraphs).height),
                 "Actual paragraph clip is its row intersected with the viewport.");
            when Guiyom.Render_Commands.Scale =>
              Clair.Test.Assertions.assert_true
                (reporter, False, "This List-local fixture has no scale command.");
            when others => null;
          end case;
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, depth = 0, "List row clipping preserves the paint stack.");
      end;
      Clair.Test.Assertions.assert_true
        (reporter, paragraphs = 3,
         "The clip assertion inspects all three actual row paragraphs.");
      Guiyom.Render_Commands.clear (batch);
    end check_batch;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Uniform row clipping");
    list := Guiyom.Widget.List_View.create
      (adapter'unchecked_access, item_height => 20);
    window.add_child (Guiyom.Widget.Widget_Access(list));
    list.arrange ((0, 0, 120, 50));
    for index in 1 .. 3 loop
      row := Guiyom.Widget.Tester.retain_child_for_test (list.all, index);
      Guiyom.Widget.Label.Object(row.all).set_text
        ("First line" & Character'Val(10) & "Second line");
      release_row;
    end loop;
    -- Counting_Adapter.bind_widget is a no-op: these actual Label contents
    -- survive the second ordinary arrange without any synthetic renderer.
    list.arrange ((0, 0, 120, 50));
    check_batch;
    list.get_vertical_scroll_context.set_offset (5);
    list.arrange ((0, 0, 120, 50));
    row := Guiyom.Widget.Tester.retain_child_for_test (list.all, 1);
    Clair.Test.Assertions.assert_true
      (reporter, row.get_geometry.y = -5,
       "A partial first row retains its real negative viewport origin.");
    release_row;
    check_batch;
    list.arrange ((0, 0, 120, 0));
    list.draw (batch);
    for command of batch.commands loop
      Clair.Test.Assertions.assert_true
        (reporter, command.action /= Guiyom.Render_Commands.Draw_Paragraph,
         "Zero-height List viewport publishes no row content.");
    end loop;
    cleanup;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, counts.retained, counts.released,
       "Row isolation releases the retained adapter after ordinary cleanup.");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_uniform_row_content_clip;


  procedure test_native_label_wrap_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    -- Reference_Runtime_Fixture supplies a Reference Display but a genuine
    -- Skia rendering/text profile. These are actual shaped paragraph extents.
    session : aliased Guiyom.Session.Context;
    window : Guiyom.Widget.Window.Handle := Guiyom.Widget.Window.NULL_HANDLE;
    word_node, none_node : Guiyom.Widget.Widget_Access := null;
    initialized, cleanup_attempted : Boolean := False;
    text : constant String := "Virtual Item #1 Virtual Item #2";
    constraints : constant Guiyom.Measure_Constraints :=
      (horizontal => (minimum => 0, maximum => Guiyom.finite_limit (64)),
       vertical => (minimum => 0, maximum => Guiyom.unbounded_limit));
    word_height, none_height, explicit_break_height : Guiyom.Extent;

    function measured_height (node : Guiyom.Widget.Widget_Access)
      return Guiyom.Extent
    is
      result : Guiyom.Measure_Result;
    begin
      node.measure (constraints);
      result := node.get_measure_result;
      return result.preferred.height;
    end measured_height;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      -- Attachment may transfer ownership before a later invalidation raises.
      if word_node /= null and then word_node.get_parent /= null then
        word_node := null;
      end if;
      if none_node /= null and then none_node.get_parent /= null then
        none_node := null;
      end if;
      if not window.is_null then Guiyom.Widget.Window.destroy (window); end if;
      if word_node /= null then Guiyom.Widget.destroy (word_node); end if;
      if none_node /= null then Guiyom.Widget.destroy (none_node); end if;
      if initialized then
        initialized := False;
        Guiyom.Session.Reference_Runtime_Fixture.finalize (session);
      end if;
    end cleanup;
  begin
    Guiyom.Session.Reference_Runtime_Fixture.initialize (session);
    initialized := True;
    window := Guiyom.Widget.Window.create
      (context => session'unchecked_access,
       initial_client_size => (320, 240), title => "Native Label wrapping");
    word_node := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create (text));
    window.add_child (word_node);
    none_node := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Label.create (text, wrap => Guiyom.Text_Layout.None));
    window.add_child (none_node);

    word_height := measured_height (word_node);
    none_height := measured_height (none_node);
    Clair.Test.Assertions.assert_true
      (reporter, none_height > 0 and then word_height > none_height,
       "Native default Word wraps finite width; constructor None remains one line.");
    Guiyom.Widget.Label.Object(word_node.all).set_wrap_mode
      (Guiyom.Text_Layout.None);
    Clair.Test.Assertions.assert_true
      (reporter, measured_height(word_node) = none_height,
       "Changing Word to None reshapes actual native text at the same width.");
    Guiyom.Widget.Label.Object(word_node.all).set_wrap_mode
      (Guiyom.Text_Layout.Word);
    Clair.Test.Assertions.assert_true
      (reporter, measured_height(word_node) = word_height,
       "Changing None back to Word restores actual native wrapped height.");
    Guiyom.Widget.Label.Object(none_node.all).set_text
      ("First line" & Character'Val(10) & "Second line");
    explicit_break_height := measured_height (none_node);
    Clair.Test.Assertions.assert_true
      (reporter, explicit_break_height > none_height,
       "Native None preserves explicit line breaks instead of flattening content.");
    Clair.Test.Assertions.assert_true
      (reporter, measured_height(none_node) = explicit_break_height,
       "Unchanged native None input retains its explicit-break geometry.");
    cleanup;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        begin cleanup; exception when others => null; end;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end test_native_label_wrap_geometry;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Metric stale publication and failure settlement",
       test_metric_stale_and_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Automatic line height and row-count viewport",
       test_automatic_height_and_viewport'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Default height awaits actual font metrics",
       test_default_height_requires_metrics'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Common item state surfaces", test_common_item_surface'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Pooled arrangement visibility settles root layout demand",
       test_arrangement_visibility_settles_layout'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Selection permits Adapter release callback destruction",
       test_selection_adapter_release_can_destroy'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Failed List arrangement closes row admission until recovery",
       test_failed_arrange_closes_row_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height keeps tall selection stable",
       test_live_item_height_tall_selection'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height survives Scroll notification reentry",
       test_live_item_height_scroll_notification_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height remains coherent across arrange reentry",
       test_live_item_height_arrange_reentry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height permits Adapter callback destruction",
       test_live_item_height_callback_destruction'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height preserves first failure",
       test_live_item_height_preserves_first_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height geometry and extreme count",
       test_live_item_height_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height strict no-op and rejection",
       test_live_item_height_noop_and_rejection'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height retires pointer claims",
       test_live_item_height_retires_pointer'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Live uniform height invalidation failure cleanup",
       test_live_item_height_invalidation_failure'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "List external focus geometry and clipping",
       test_list_external_focus_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Keyboard count callbacks reject focus ABA",
       test_keyboard_count_focus_aba'access);
    Clair.Test.Reporter.run_scenario
      (reporter, "Keyboard selection callback may destroy focused list",
       test_keyboard_selection_callback_destroy'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Single lifecycle",
       test_single_lifecycle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Repeated lifecycle",
       test_repeated_lifecycle'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid item height does not retain adapter",
       test_invalid_item_height_does_not_retain_adapter'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed adapter retain does not publish ownership",
       test_failed_adapter_retain_does_not_publish_ownership'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Failed initialization cannot be retried",
       test_failed_initialize_cannot_be_retried'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reinitialization is rejected without extra retain",
       test_reinitialize_is_rejected_without_extra_retain'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Null row widget is rejected",
       test_null_row_widget_is_rejected'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Row adoption failure rolls back",
       test_row_adoption_failure_rolls_back'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Rows finalize before adapter release",
       test_rows_finalize_before_adapter_release'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Huge item count keeps pool bounded",
       test_huge_item_count_keeps_pool_bounded'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Extreme viewport caps before narrowing",
       test_extreme_viewport_does_not_narrow_before_item_cap'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Unrepresentable content height is rejected",
       test_unrepresentable_content_height_is_rejected'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Wheel preserves three-row policy through shared line step",
       test_wheel_preserves_three_row_policy'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Extreme wheel delta clamps without overflow",
       test_extreme_wheel_delta_clamps_without_overflow'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid splice is rejected before state change",
       test_invalid_splice_is_rejected_before_state_change'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection shifts after removed items",
       test_selection_shifts_after_removed_items'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection shifts after inserted items",
       test_selection_shifts_after_inserted_items'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection clears when selected item removed",
       test_selection_clears_when_selected_item_removed'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid direct selection is transactional",
       test_invalid_direct_selection_is_transactional'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reload clears stale selection",
       test_reload_clears_stale_selection'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reload clears selection when model becomes empty",
       test_reload_clears_selection_when_model_becomes_empty'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Removed selection notifies once",
       test_removed_selection_notifies_once'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Surviving selection shift does not notify",
       test_surviving_selection_shift_does_not_notify'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reload selection clear notifies once",
       test_reload_clear_notifies_once'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Reload unchanged selection does not notify",
       test_reload_unchanged_selection_does_not_notify'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection self-destruction suppresses activation",
       test_selection_self_destroy_suppresses_activation'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Adapter operation keeps final lifetime reference",
       test_adapter_operation_holds_last_reference'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection callback can destroy List_View",
       test_selection_callback_can_destroy_list'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Negative pointer Y does not select item",
       test_negative_pointer_y_does_not_select_item'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Pointer selection establishes keyboard focus",
       test_pointer_selection_establishes_keyboard_focus'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Selection scrolling uses logical item height",
       test_selection_scroll_uses_logical_item_height'access);


    Clair.Test.Reporter.run_scenario
      (reporter, "Uniform List rows isolate multiline paragraph paint",
       test_uniform_row_content_clip'access);

    Clair.Test.Reporter.run_scenario
      (reporter, "Native Label Word and None preserve content semantics",
       test_native_label_wrap_geometry'access);

  end run;

end Tests.List_View_Adapter;
