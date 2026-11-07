-- ============================================================================
-- tests-render_resources.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics.Skia.Tester;
with Guiyom.Graphics_Provider;
with Guiyom.Image_Resource_Factory;
with Guiyom.Provider_Identity;
with Guiyom.Render_Resources;
with Guiyom.Render_Resources.Tester;
with Guiyom.Text_Layout_Provider;
with Guiyom.Text_Layout;
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Widget;
with Guiyom.Widget.Image;
with Guiyom.Widget.Image.Tester;
with Interfaces;
with Guiyom.Widget.Tester;
with System;
with System.Storage_Elements;

package body Tests.Render_Resources is

  use type Clair.Status.Code;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Load_Result;
  use type Guiyom.Provider_Identity.Provider_Id;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Guiyom.Render_Resources.Paragraph_Resource_View;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Guiyom.Widget.Image.Image_Access;
  use type Guiyom.Widget.Widget_Access;
  use type System.Address;
  use type Interfaces.Unsigned_64;

  TEST_TIMEOUT : constant Duration := 2.0;

  HANDLE_A : constant System.Address :=
    System.Storage_Elements.to_address (16#1234#);
  HANDLE_B : constant System.Address :=
    System.Storage_Elements.to_address (16#5678#);

  IMAGE_HANDLE : constant System.Address :=
    System.Storage_Elements.to_address (16#9ABC#);
  IMAGE_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#5245_4649_4D47_0001#, 1);
  IMAGE_SURFACE_FAMILY : constant
    Guiyom.Provider_Identity.Resource_Family_Id :=
      Guiyom.Provider_Identity.make_resource_family_id
        (16#5245_4649_4D47_0002#, 1);
  IMAGE_RESOURCE_FAMILY : constant
    Guiyom.Provider_Identity.Resource_Family_Id :=
      Guiyom.Provider_Identity.make_resource_family_id
        (16#5245_4649_4D47_0003#, 1);

  image_fixture_release_count : Natural := 0;

  protected type Blocking_Gate is
    procedure arm;
    procedure enter (must_wait : out Boolean);
    entry wait_started;
    entry wait_release;
    procedure release;
    procedure reset;
  private
    armed    : Boolean := False;
    started  : Boolean := False;
    released : Boolean := False;
  end Blocking_Gate;

  protected body Blocking_Gate is
    procedure arm is
    begin
      armed    := True;
      started  := False;
      released := False;
    end arm;

    procedure enter (must_wait : out Boolean) is
    begin
      must_wait := armed;
      if armed then
        started := True;
      end if;
    end enter;

    entry wait_started when started is
    begin
      null;
    end wait_started;

    entry wait_release when released is
    begin
      null;
    end wait_release;

    procedure release is
    begin
      released := True;
      armed    := False;
    end release;

    procedure reset is
    begin
      armed    := False;
      started  := False;
      released := True;
    end reset;
  end Blocking_Gate;

  Image_Stage_Gate   : Blocking_Gate;
  Image_Release_Gate : Blocking_Gate;

  protected type Worker_Completion is
    procedure finish (success : Boolean);
    entry wait (success : out Boolean);
  private
    done    : Boolean := False;
    outcome : Boolean := False;
  end Worker_Completion;

  protected body Worker_Completion is
    procedure finish (success : Boolean) is
    begin
      outcome := success;
      done    := True;
    end finish;

    entry wait (success : out Boolean) when done is
    begin
      success := outcome;
    end wait;
  end Worker_Completion;

  type Reference_Image_Graphics is limited new
    Guiyom.Graphics_Provider.Provider and
    Guiyom.Image_Resource_Factory.Factory with record
    references  : Natural := 0;
    load_calls  : Natural := 0;
    next_result : Guiyom.Image_Resource_Factory.Load_Result :=
      Guiyom.Image_Resource_Factory.Load_Success;
  end record;

  overriding function get_identity (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Reference_Image_Graphics)
  return Guiyom.Graphics_Provider.Capabilities;

  overriding function get_surface_resource_family
    (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function accepts_target_resource_family
    (self   : Reference_Image_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function accepts_text_resource_family
    (self   : Reference_Image_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function acquire (self : in out Reference_Image_Graphics)
  return Clair.Status.Code;

  overriding function release (self : in out Reference_Image_Graphics)
  return Clair.Status.Code;

  overriding function get_provider_identity (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_resource_family (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function create_from_file
    (self     : in out Reference_Image_Graphics;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result;

  procedure release_reference_image (handle : System.Address)
  is
    must_wait : Boolean := False;
  begin
    if handle /= IMAGE_HANDLE then
      raise Program_Error with "unexpected reference image handle";
    end if;

    Image_Release_Gate.enter (must_wait);
    if must_wait then
      Image_Release_Gate.wait_release;
    end if;
    image_fixture_release_count := image_fixture_release_count + 1;
  end release_reference_image;

  overriding function get_identity (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return IMAGE_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Reference_Image_Graphics)
  return Guiyom.Graphics_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_shapes                => False,
       supports_images                => True,
       supports_native_text_resources => False,
       supports_portable_glyph_runs   => False);
  end get_capabilities;

  overriding function get_surface_resource_family
    (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return IMAGE_SURFACE_FAMILY;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self   : Reference_Image_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self   : Reference_Image_Graphics;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_text_resource_family;

  overriding function acquire (self : in out Reference_Image_Graphics)
  return Clair.Status.Code is
  begin
    if self.references = Natural'last then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    self.references := self.references + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Reference_Image_Graphics)
  return Clair.Status.Code is
  begin
    if self.references = 0 then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    self.references := self.references - 1;
    return Clair.Status.OK;
  end release;

  overriding function get_provider_identity (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.get_identity;
  end get_provider_identity;

  overriding function get_resource_family (self : Reference_Image_Graphics)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return IMAGE_RESOURCE_FAMILY;
  end get_resource_family;

  overriding function create_from_file
    (self     : in out Reference_Image_Graphics;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result
  is
    must_wait : Boolean := False;
  begin
    Image_Stage_Gate.enter (must_wait);
    if must_wait then
      Image_Stage_Gate.wait_release;
    end if;

    width  := 64.0;
    height := 32.0;
    kind   := Guiyom.Render_Resources.Raster_Image;

    self.load_calls := self.load_calls + 1;

    if path'length = 0 or else self.references = 0 or else
       not Guiyom.Render_Resources.is_null (resource)
    then
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    elsif self.next_result /= Guiyom.Image_Resource_Factory.Load_Success then
      return self.next_result;
    end if;

    begin
      Guiyom.Render_Resources.adopt_image_reference
        (reference       => resource,
         handle          => IMAGE_HANDLE,
         provider        =>
           Guiyom.Graphics_Provider.Provider_Access'(self'unchecked_access),
         resource_family => IMAGE_RESOURCE_FAMILY,
         kind            => kind,
         release_proc    => release_reference_image'access);
    exception
      when Storage_Error =>
        return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
      when Program_Error =>
        return Guiyom.Image_Resource_Factory.Contract_Violation;
      when others =>
        return Guiyom.Image_Resource_Factory.Provider_Failure;
    end;

    return Guiyom.Image_Resource_Factory.Load_Success;
  end create_from_file;

  type Release_Behavior is (Complete, Raise_Error);

  protected Release_Probe is
    procedure reset (behavior : Release_Behavior := Complete);
    procedure enter
      (handle     : System.Address;
       must_raise : out Boolean);
    function count return Natural;
    function last_handle return System.Address;
  private
    selected_behavior : Release_Behavior := Complete;
    release_count     : Natural := 0;
    released_handle   : System.Address := System.NULL_ADDRESS;
  end Release_Probe;

  protected body Release_Probe is
    procedure reset (behavior : Release_Behavior := Complete) is
    begin
      selected_behavior := behavior;
      release_count     := 0;
      released_handle   := System.NULL_ADDRESS;
    end reset;

    procedure enter
      (handle     : System.Address;
       must_raise : out Boolean) is
    begin
      release_count   := release_count + 1;
      released_handle := handle;
      must_raise      := selected_behavior = Raise_Error;
    end enter;

    function count return Natural is
    begin
      return release_count;
    end count;

    function last_handle return System.Address is
    begin
      return released_handle;
    end last_handle;
  end Release_Probe;

  procedure release_test_handle (handle : System.Address)
  is
    must_raise : Boolean;
  begin
    Release_Probe.enter (handle, must_raise);

    if must_raise then
      raise Constraint_Error with "injected paragraph release failure";
    end if;
  end release_test_handle;

  type Invalid_Kind_Provider is new Guiyom.Text_Layout_Provider.Provider
    with record
      acquire_count : Natural := 0;
      release_count : Natural := 0;
      references    : Natural := 0;
    end record;

  overriding function get_identity (self : Invalid_Kind_Provider)
  return Guiyom.Provider_Identity.Provider_Id;

  overriding function get_capabilities (self : Invalid_Kind_Provider)
  return Guiyom.Text_Layout_Provider.Capabilities;

  overriding function accepts_font_resource_family
    (self   : Invalid_Kind_Provider;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;

  overriding function get_text_resource_family (self : Invalid_Kind_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id;

  overriding function get_text_resource_kind (self : Invalid_Kind_Provider)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind;

  overriding function acquire (self : in out Invalid_Kind_Provider)
  return Clair.Status.Code;

  overriding function release (self : in out Invalid_Kind_Provider)
  return Clair.Status.Code;

  overriding function get_identity (self : Invalid_Kind_Provider)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.make_provider_id (16#AA#, 16#01#);
  end get_identity;

  overriding function get_capabilities (self : Invalid_Kind_Provider)
  return Guiyom.Text_Layout_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (others => False);
  end get_capabilities;

  overriding function accepts_font_resource_family
    (self   : Invalid_Kind_Provider;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Invalid_Kind_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.make_resource_family_id (16#AA#, 16#02#);
  end get_text_resource_family;

  overriding function get_text_resource_kind (self : Invalid_Kind_Provider)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout_Provider.Portable_Glyph_Run;
  end get_text_resource_kind;

  overriding function acquire (self : in out Invalid_Kind_Provider)
  return Clair.Status.Code is
  begin
    self.acquire_count := self.acquire_count + 1;
    self.references    := self.references + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Invalid_Kind_Provider)
  return Clair.Status.Code is
  begin
    self.release_count := self.release_count + 1;
    return Clair.Status.INTERNAL_ERROR;
  end release;

  function provider return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return Guiyom.Text_Layout.Reference_Provider.get_provider;
  end provider;


  function provider_reference_count return Natural
  is
    diagnostics : constant
      Guiyom.Text_Layout.Reference_Provider.Diagnostic_Snapshot :=
        Guiyom.Text_Layout.Reference_Provider.diagnostics;
  begin
    return diagnostics.provider_references;
  end provider_reference_count;

  procedure create_resource
    (handle    : System.Address;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    Guiyom.Render_Resources.create_paragraph
      (reference    => reference,
       handle       => handle,
       provider     => provider,
       release_proc => release_test_handle'access);
  end create_resource;

  type Test_Layout is new Guiyom.Text_Layout.Object with record
    current_mutex : Guiyom.Mutex;
    current       : Guiyom.Render_Resources.Paragraph_Reference;
  end record;

  overriding procedure compute_layout (self : in out Test_Layout);
  overriding procedure acquire_current_paragraph_reference
    (self      : in out Test_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);
  overriding function get_rects_for_range_impl
    (self        : in out Test_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Test_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit;

  type Test_Layout_Access is access all Test_Layout;

  procedure free_test_layout is new Ada.Unchecked_Deallocation
    (Object => Test_Layout,
     Name   => Test_Layout_Access);

  procedure clear_current (layout : in out Test_Layout);
  procedure destroy_test_layout (layout : in out Test_Layout_Access);

  type Test_Widget is new Guiyom.Widget.Object with record
    layout : Test_Layout_Access := null;
  end record;

  overriding procedure on_draw
    (self  : in out Test_Widget;
     batch : in out Guiyom.Render_Commands.Batch);
  overriding procedure on_finalize_owned_resources (self : in out Test_Widget);

  overriding procedure on_draw
    (self  : in out Test_Widget;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    if self.layout /= null then
      declare
        reference : Guiyom.Render_Resources.Paragraph_Reference;
      begin
        self.layout.retain_paragraph_resource (reference);
        Guiyom.Render_Commands.append_draw_paragraph (batch, reference, 0, 0);
        Guiyom.Render_Resources.clear (reference);
      exception
        when others =>
          Guiyom.Render_Resources.clear (reference);
          raise;
      end;
    end if;
  end on_draw;

  overriding procedure on_finalize_owned_resources (self : in out Test_Widget)
  is
  begin
    if self.layout /= null then
      destroy_test_layout (self.layout);
    end if;

  end on_finalize_owned_resources;

  type Acquisition_Order is (Acquire_First, Replace_First);

  protected Layout_Gate is
    procedure reset (order : Acquisition_Order);
    function order return Acquisition_Order;
    procedure mark_copied;
    entry wait_copied;
    procedure mark_replaced;
    entry wait_replaced;
    procedure allow_return;
    entry wait_return;
  private
    selected_order : Acquisition_Order := Acquire_First;
    copied          : Boolean := False;
    replaced        : Boolean := False;
    return_allowed  : Boolean := False;
  end Layout_Gate;

  protected body Layout_Gate is
    procedure reset (order : Acquisition_Order) is
    begin
      selected_order := order;
      copied         := False;
      replaced       := False;
      return_allowed := False;
    end reset;

    function order return Acquisition_Order is
    begin
      return selected_order;
    end order;

    procedure mark_copied is
    begin
      copied := True;
    end mark_copied;

    entry wait_copied when copied is
    begin
      null;
    end wait_copied;

    procedure mark_replaced is
    begin
      replaced := True;
    end mark_replaced;

    entry wait_replaced when replaced is
    begin
      null;
    end wait_replaced;

    procedure allow_return is
    begin
      return_allowed := True;
    end allow_return;

    entry wait_return when return_allowed is
    begin
      null;
    end wait_return;
  end Layout_Gate;

  protected Acquisition_Observation is
    procedure reset;
    procedure complete
      (view   : Guiyom.Render_Resources.Paragraph_Resource_View;
       failed : Boolean);
    entry wait_complete;
    procedure get
      (view   : out Guiyom.Render_Resources.Paragraph_Resource_View;
       failed : out Boolean);
  private
    completed      : Boolean := False;
    observed_view  : Guiyom.Render_Resources.Paragraph_Resource_View;
    acquire_failed : Boolean := False;
  end Acquisition_Observation;

  protected body Acquisition_Observation is
    procedure reset is
    begin
      completed      := False;
      observed_view  := (others => <>);
      acquire_failed := False;
    end reset;

    procedure complete
      (view   : Guiyom.Render_Resources.Paragraph_Resource_View;
       failed : Boolean) is
    begin
      observed_view  := view;
      acquire_failed := failed;
      completed      := True;
    end complete;

    entry wait_complete when completed is
    begin
      null;
    end wait_complete;

    procedure get
      (view   : out Guiyom.Render_Resources.Paragraph_Resource_View;
       failed : out Boolean) is
    begin
      view   := observed_view;
      failed := acquire_failed;
    end get;
  end Acquisition_Observation;

  procedure replace_current
    (layout      : in out Test_Layout;
     replacement : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    layout.current_mutex.lock;
    begin
      Guiyom.Render_Resources.swap (layout.current, replacement);
    exception
      when others =>
        layout.current_mutex.unlock;
        raise;
    end;
    layout.current_mutex.unlock;
  end replace_current;

  procedure clear_current (layout : in out Test_Layout)
  is
    replacement : Guiyom.Render_Resources.Paragraph_Reference;
  begin
    replace_current (layout, replacement);
    Guiyom.Render_Resources.clear (replacement);
  end clear_current;

  procedure destroy_test_layout (layout : in out Test_Layout_Access) is
  begin
    if layout = null then
      return;
    end if;

    clear_current (layout.all);
    free_test_layout (layout);
  end destroy_test_layout;

  overriding procedure compute_layout (self : in out Test_Layout) is
  begin
    self.set_computed_result ((width => 1, height => 1), 1);
  end compute_layout;

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Test_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    if Layout_Gate.order = Replace_First then
      Layout_Gate.wait_replaced;
    end if;

    self.current_mutex.lock;
    begin
      Guiyom.Render_Resources.acquire (self.current, reference);
    exception
      when others =>
        self.current_mutex.unlock;
        raise;
    end;
    self.current_mutex.unlock;

    if Layout_Gate.order = Acquire_First then
      Layout_Gate.mark_copied;
      Layout_Gate.wait_return;
    end if;
  end acquire_current_paragraph_reference;

  overriding function get_rects_for_range_impl
    (self        : in out Test_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array
  is
    pragma unreferenced
      (self, start_idx, end_idx, height_mode, width_mode);
  begin
    return [1 .. 0 => <>];
  end get_rects_for_range_impl;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Test_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit
  is
    pragma unreferenced (self, x, y);
  begin
    return (position => 0, affinity => Guiyom.Text_Layout.Downstream);
  end get_text_position_at_coordinate_impl;

  task type Acquire_Worker
    (layout : not null access Test_Layout)
  is
    entry start;
  end Acquire_Worker;

  task body Acquire_Worker is
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    view      : Guiyom.Render_Resources.Paragraph_Resource_View;
  begin
    accept start;

    begin
      layout.retain_paragraph_resource (reference);
      view := Guiyom.Render_Resources.snapshot (reference);
      Guiyom.Render_Resources.clear (reference);
      Acquisition_Observation.complete (view, False);
    exception
      when others =>
        Guiyom.Render_Resources.clear (reference);
        Acquisition_Observation.complete ((others => <>), True);
    end;
  end Acquire_Worker;

  function wait_acquisition_complete return Boolean is
  begin
    select
      Acquisition_Observation.wait_complete;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_acquisition_complete;

  function wait_layout_copied return Boolean is
  begin
    select
      Layout_Gate.wait_copied;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_layout_copied;

  protected Release_Start_Gate is
    procedure reset;
    procedure arrive;
    entry wait_ready;
    procedure open;
    entry wait_open;
  private
    ready_count : Natural := 0;
    opened      : Boolean := False;
  end Release_Start_Gate;

  protected body Release_Start_Gate is
    procedure reset is
    begin
      ready_count := 0;
      opened      := False;
    end reset;

    procedure arrive is
    begin
      ready_count := ready_count + 1;
    end arrive;

    entry wait_ready when ready_count = 2 is
    begin
      null;
    end wait_ready;

    procedure open is
    begin
      opened := True;
    end open;

    entry wait_open when opened is
    begin
      null;
    end wait_open;
  end Release_Start_Gate;

  task type Release_Worker
    (reference : not null access Guiyom.Render_Resources.Paragraph_Reference)
  is
    entry start;
  end Release_Worker;

  task body Release_Worker is
  begin
    accept start;
    Release_Start_Gate.arrive;
    Release_Start_Gate.wait_open;
    Guiyom.Render_Resources.clear (reference.all);
  end Release_Worker;

  protected Snapshot_Gate is
    procedure reset;
    procedure begin_snapshot
      (view : Guiyom.Render_Resources.Paragraph_Resource_View);
    entry wait_started;
    procedure allow_finish;
    entry wait_finish;
    procedure finish (view : Guiyom.Render_Resources.Paragraph_Resource_View);
    entry wait_finished;
    procedure get
      (before_view : out Guiyom.Render_Resources.Paragraph_Resource_View;
       after_view  : out Guiyom.Render_Resources.Paragraph_Resource_View);
  private
    started : Boolean := False;
    allowed : Boolean := False;
    finished : Boolean := False;
    before_snapshot : Guiyom.Render_Resources.Paragraph_Resource_View;
    after_snapshot  : Guiyom.Render_Resources.Paragraph_Resource_View;
  end Snapshot_Gate;

  protected body Snapshot_Gate is
    procedure reset is
    begin
      started         := False;
      allowed         := False;
      finished        := False;
      before_snapshot := (others => <>);
      after_snapshot  := (others => <>);
    end reset;

    procedure begin_snapshot
      (view : Guiyom.Render_Resources.Paragraph_Resource_View) is
    begin
      before_snapshot := view;
      started         := True;
    end begin_snapshot;

    entry wait_started when started is
    begin
      null;
    end wait_started;

    procedure allow_finish is
    begin
      allowed := True;
    end allow_finish;

    entry wait_finish when allowed is
    begin
      null;
    end wait_finish;

    procedure finish (view : Guiyom.Render_Resources.Paragraph_Resource_View) is
    begin
      after_snapshot := view;
      finished       := True;
    end finish;

    entry wait_finished when finished is
    begin
      null;
    end wait_finished;

    procedure get
      (before_view : out Guiyom.Render_Resources.Paragraph_Resource_View;
       after_view  : out Guiyom.Render_Resources.Paragraph_Resource_View) is
    begin
      before_view := before_snapshot;
      after_view  := after_snapshot;
    end get;
  end Snapshot_Gate;

  task type Snapshot_Worker
    (batch : not null access Guiyom.Render_Commands.Batch)
  is
    entry start;
  end Snapshot_Worker;

  task body Snapshot_Worker is
    before_view : Guiyom.Render_Resources.Paragraph_Resource_View;
    after_view  : Guiyom.Render_Resources.Paragraph_Resource_View;
  begin
    accept start;
    before_view := Guiyom.Render_Resources.snapshot
      (batch.paragraph_resources, 1);
    Snapshot_Gate.begin_snapshot (before_view);
    Snapshot_Gate.wait_finish;
    after_view := Guiyom.Render_Resources.snapshot
      (batch.paragraph_resources, 1);
    Snapshot_Gate.finish (after_view);
  end Snapshot_Worker;

  function wait_snapshot_started return Boolean is
  begin
    select
      Snapshot_Gate.wait_started;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_snapshot_started;

  function wait_snapshot_finished return Boolean is
  begin
    select
      Snapshot_Gate.wait_finished;
      return True;
    or
      delay TEST_TIMEOUT;
      return False;
    end select;
  end wait_snapshot_finished;

  procedure test_invalid_kind_does_not_acquire_provider
    (reporter : in out Clair.Test.Reporter.Context)
  is
    invalid_provider : aliased Invalid_Kind_Provider;
    reference        : Guiyom.Render_Resources.Paragraph_Reference;
    rejected         : Boolean := False;
  begin
    begin
      Guiyom.Render_Resources.create_paragraph
        (reference    => reference,
         handle       => HANDLE_A,
         provider     => invalid_provider'unchecked_access,
         release_proc => release_test_handle'access);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Render_Resources.is_null (reference) and then
       invalid_provider.acquire_count = 0 and then
       invalid_provider.release_count = 0 and then
       invalid_provider.references = 0,
       "Invalid paragraph metadata must be rejected before provider " &
         "ownership is acquired.");
  end test_invalid_kind_does_not_acquire_provider;

  procedure test_owned_reference_and_provider_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    retained  : Guiyom.Render_Resources.Paragraph_Reference;
    view      : Guiyom.Render_Resources.Paragraph_Resource_View;
    status    : Clair.Status.Code;
    provider_owned : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "reference provider acquire failed";
    end if;
    provider_owned := True;

    create_resource (HANDLE_A, reference);
    Guiyom.Render_Resources.acquire (reference, retained);
    view := Guiyom.Render_Resources.snapshot (reference);

    Clair.Test.Assertions.assert_true
      (reporter,
       view.handle = HANDLE_A and then
       view.provider = Guiyom.Text_Layout_Provider.get_identity
         (provider.all) and then
       view.resource_family =
         Guiyom.Text_Layout_Provider.get_text_resource_family (provider.all),
       "One immutable snapshot must contain coherent paragraph metadata.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       provider_reference_count,
       2,
       "A paragraph control block must own one provider reference.");

    Guiyom.Render_Resources.clear (reference);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       0,
       "A remaining ownership reference must keep the native handle alive.");

    status := provider.release;
    if status /= Clair.Status.OK then
      raise Program_Error with "reference provider release failed";
    end if;
    provider_owned := False;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       provider_reference_count,
       1,
       "A paragraph reference must extend provider lifetime beyond its owner.");

    Guiyom.Render_Resources.clear (retained);
    Clair.Test.Assertions.assert_true
      (reporter,
       Release_Probe.count = 1 and then
       Release_Probe.last_handle = HANDLE_A and then
       provider_reference_count = 0,
       "The final reference must release the handle and provider exactly " &
         "once.");
  exception
    when others =>
      Guiyom.Render_Resources.clear (reference);
      Guiyom.Render_Resources.clear (retained);
      if provider_owned then
        declare
          ignored : constant Clair.Status.Code := provider.release;
          pragma unreferenced (ignored);
        begin
          null;
        end;
      end if;
      raise;
  end test_owned_reference_and_provider_lifetime;

  procedure test_layout_acquisition_orders
    (reporter : in out Clair.Test.Reporter.Context)
  is
    layout      : aliased Test_Layout;
    initial     : Guiyom.Render_Resources.Paragraph_Reference;
    replacement : Guiyom.Render_Resources.Paragraph_Reference;
    observed    : Guiyom.Render_Resources.Paragraph_Resource_View;
    failed      : Boolean;
    completed   : Boolean;
    copied      : Boolean;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;

    Release_Probe.reset;
    create_resource (HANDLE_A, initial);
    create_resource (HANDLE_B, replacement);
    replace_current (layout, initial);
    Layout_Gate.reset (Acquire_First);
    Acquisition_Observation.reset;

    declare
      worker : Acquire_Worker (layout'access);
    begin
      worker.start;
      copied := wait_layout_copied;
      if copied then
        replace_current (layout, replacement);
        Guiyom.Render_Resources.clear (replacement);
      end if;
      Layout_Gate.allow_return;
      completed := wait_acquisition_complete;
    end;

    Acquisition_Observation.get (observed, failed);
    Clair.Test.Assertions.assert_true
      (reporter,
       copied and then completed and then not failed and then
       observed.handle = HANDLE_A and then Release_Probe.count = 1,
       "Acquire-before-replace must return and retain the old paragraph.");
    clear_current (layout);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       2,
       "Both acquire-first resources must be released exactly once.");

    Release_Probe.reset;
    create_resource (HANDLE_A, initial);
    create_resource (HANDLE_B, replacement);
    replace_current (layout, initial);
    Layout_Gate.reset (Replace_First);
    Acquisition_Observation.reset;

    declare
      worker : Acquire_Worker (layout'access);
    begin
      worker.start;
      replace_current (layout, replacement);
      Guiyom.Render_Resources.clear (replacement);
      Layout_Gate.mark_replaced;
      completed := wait_acquisition_complete;
    end;

    Acquisition_Observation.get (observed, failed);
    Clair.Test.Assertions.assert_true
      (reporter,
       completed and then not failed and then
       observed.handle = HANDLE_B and then Release_Probe.count = 1,
       "Replace-before-acquire must return and retain the new paragraph.");
    clear_current (layout);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       2,
       "Both replace-first resources must be released exactly once.");

  exception
    when others =>
      Layout_Gate.allow_return;
      clear_current (layout);
      Guiyom.Render_Resources.clear (initial);
      Guiyom.Render_Resources.clear (replacement);
      raise;
  end test_layout_acquisition_orders;

  procedure test_batch_outlives_layout
    (reporter : in out Clair.Test.Reporter.Context)
  is
    layout    : Test_Layout_Access := new Test_Layout;
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    batch     : Guiyom.Render_Commands.Batch;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    create_resource (HANDLE_A, reference);
    Guiyom.Render_Resources.swap (layout.current, reference);
    layout.retain_paragraph_resource (reference);
    Guiyom.Render_Commands.append_draw_paragraph (batch, reference, 0, 0);
    Guiyom.Render_Resources.clear (reference);

    destroy_test_layout (layout);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       0,
       "A committed batch must keep a paragraph alive after layout " &
         "destruction.");

    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       1,
       "Batch clearing must perform the final paragraph release.");
  exception
    when others =>
      if layout /= null then
        destroy_test_layout (layout);
      end if;
      Guiyom.Render_Resources.clear (reference);
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      raise;
  end test_batch_outlives_layout;


  procedure test_batch_outlives_widget
    (reporter : in out Clair.Test.Reporter.Context)
  is
    widget    : Guiyom.Widget.Widget_Access := new Test_Widget;
    layout    : Test_Layout_Access := new Test_Layout;
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    batch     : Guiyom.Render_Commands.Batch;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    create_resource (HANDLE_A, reference);
    Guiyom.Render_Resources.swap (layout.current, reference);
    Test_Widget(widget.all).layout := layout;
    layout := null;

    widget.draw (batch);
    Guiyom.Widget.destroy (widget);

    Clair.Test.Assertions.assert_true
      (reporter,
       Release_Probe.count = 0 and then
       Guiyom.Render_Resources.length (batch.paragraph_resources) = 1,
       "A committed batch must keep a paragraph alive after Widget " &
         "destruction.");

    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       Release_Probe.count = 1 and then provider_reference_count = 0,
       "Batch cleanup must release the Widget-owned paragraph exactly once.");
  exception
    when others =>
      if widget /= null then
        Guiyom.Widget.destroy (widget);
      end if;
      if layout /= null then
        destroy_test_layout (layout);
      end if;
      Guiyom.Render_Resources.clear (reference);
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      raise;
  end test_batch_outlives_widget;

  procedure test_snapshot_survives_non_batch_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    batch           : aliased Guiyom.Render_Commands.Batch;
    reference       : Guiyom.Render_Resources.Paragraph_Reference;
    batch_reference : Guiyom.Render_Resources.Paragraph_Reference;
    before_view     : Guiyom.Render_Resources.Paragraph_Resource_View;
    after_view  : Guiyom.Render_Resources.Paragraph_Resource_View;
    started     : Boolean;
    finished    : Boolean;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    create_resource (HANDLE_A, reference);
    Guiyom.Render_Resources.acquire (reference, batch_reference);
    Guiyom.Render_Commands.append_draw_paragraph (batch, batch_reference, 0, 0);
    Snapshot_Gate.reset;

    declare
      worker : Snapshot_Worker (batch'access);
    begin
      worker.start;
      started := wait_snapshot_started;
      if started then
        Guiyom.Render_Resources.clear (reference);
      end if;
      Snapshot_Gate.allow_finish;
      finished := wait_snapshot_finished;
    end;

    Snapshot_Gate.get (before_view, after_view);
    Clair.Test.Assertions.assert_true
      (reporter,
       started and then finished and then
       before_view = after_view and then
       before_view.handle = HANDLE_A and then Release_Probe.count = 0,
       "Renderer-side snapshots must stay coherent while another " &
         "owner releases.");

    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Release_Probe.count,
       1,
       "The batch owner must release the snapshotted handle exactly once.");
  exception
    when others =>
      Snapshot_Gate.allow_finish;
      Guiyom.Render_Resources.clear (reference);
      Guiyom.Render_Resources.clear (batch_reference);
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      raise;
  end test_snapshot_survives_non_batch_release;

  procedure test_paragraph_execution_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    source, other : Guiyom.Render_Resources.Paragraph_Reference;
    guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
    held : Boolean := False;
    progress, started, entered_early, reuse_rejected : Boolean := False;
    protected monitor is
      procedure mark_started;
      entry await_started;
      procedure mark_progress;
      entry await_progress;
      procedure mark_entered;
      function entered return Boolean;
    private
      worker_started, independent_progress, did_enter : Boolean := False;
    end monitor;
    protected body monitor is
      procedure mark_started is begin worker_started := True; end;
      entry await_started when worker_started is begin null; end;
      procedure mark_progress is begin independent_progress := True; end;
      entry await_progress when independent_progress is begin null; end;
      procedure mark_entered is begin did_enter := True; end;
      function entered return Boolean is (did_enter);
    end monitor;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;
    create_resource (HANDLE_A, source);
    create_resource (HANDLE_B, other);
    Guiyom.Render_Resources.begin_execution (source, guard);
    held := True;
    begin
      Guiyom.Render_Resources.begin_execution (other, guard);
    exception
      when Program_Error => reuse_rejected := True;
    end;
    declare
      task same_paragraph;
      task independent_ownership;
      task body same_paragraph is
        local_guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
      begin
        monitor.mark_started;
        Guiyom.Render_Resources.begin_execution (source, local_guard);
        monitor.mark_entered;
        Guiyom.Render_Resources.end_execution (local_guard);
      end same_paragraph;
      task body independent_ownership is
        retained : Guiyom.Render_Resources.Paragraph_Reference;
        local_guard : Guiyom.Render_Resources.Paragraph_Execution_Guard;
      begin
        Guiyom.Render_Resources.acquire (source, retained);
        Guiyom.Render_Resources.clear (retained);
        Guiyom.Render_Resources.begin_execution (other, local_guard);
        Guiyom.Render_Resources.end_execution (local_guard);
        monitor.mark_progress;
      end independent_ownership;
    begin
      select monitor.await_started; started := True;
      or delay TEST_TIMEOUT; end select;
      select monitor.await_progress; progress := True;
      or delay TEST_TIMEOUT; end select;
      entered_early := monitor.entered;
      Guiyom.Render_Resources.end_execution (guard);
      held := False;
    end;
    Clair.Test.Assertions.assert_true
      (reporter, started and then not entered_early and then monitor.entered,
       "One paragraph execution must serialize on its exact control.");
    Clair.Test.Assertions.assert_true
      (reporter, progress,
       "Paint must not block token retain/release or another paragraph.");
    Clair.Test.Assertions.assert_true
      (reporter, reuse_rejected,
       "A live execution guard cannot change its captured paragraph.");
    Guiyom.Render_Resources.clear (source);
    Guiyom.Render_Resources.clear (other);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, Release_Probe.count, 2,
       "Execution guards must neither create nor leak resource ownership.");
  exception
    when others =>
      if held then Guiyom.Render_Resources.end_execution (guard); end if;
      Guiyom.Render_Resources.clear (source);
      Guiyom.Render_Resources.clear (other);
      raise;
  end test_paragraph_execution_ownership;

  procedure test_independent_concurrent_release
    (reporter : in out Clair.Test.Reporter.Context)
  is
    root  : Guiyom.Render_Resources.Paragraph_Reference;
    left  : aliased Guiyom.Render_Resources.Paragraph_Reference;
    right : aliased Guiyom.Render_Resources.Paragraph_Reference;
    ready : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;
    Release_Start_Gate.reset;

    create_resource (HANDLE_A, root);
    Guiyom.Render_Resources.acquire (root, left);
    Guiyom.Render_Resources.acquire (root, right);
    Guiyom.Render_Resources.clear (root);

    declare
      left_worker  : Release_Worker (left'access);
      right_worker : Release_Worker (right'access);
    begin
      left_worker.start;
      right_worker.start;
      select
        Release_Start_Gate.wait_ready;
        ready := True;
      or
        delay TEST_TIMEOUT;
        ready := False;
      end select;
      Release_Start_Gate.open;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       ready and then
       Guiyom.Render_Resources.is_null (left) and then
       Guiyom.Render_Resources.is_null (right) and then
       Release_Probe.count = 1,
       "Two independent owners may release concurrently without double free.");
  exception
    when others =>
      Release_Start_Gate.open;
      Guiyom.Render_Resources.clear (root);
      Guiyom.Render_Resources.clear (left);
      Guiyom.Render_Resources.clear (right);
      raise;
  end test_independent_concurrent_release;

  procedure test_destructor_exception_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    raised    : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset (Raise_Error);
    create_resource (HANDLE_A, reference);

    begin
      Guiyom.Render_Resources.clear (reference);
    exception
      when Constraint_Error =>
        raised := True;
    end;

    Guiyom.Render_Resources.clear (reference);
    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then Guiyom.Render_Resources.is_null (reference) and then
       Release_Probe.count = 1 and then provider_reference_count = 0,
       "A throwing destructor must still detach ownership and release " &
         "the provider.");

    Release_Probe.reset (Raise_Error);
    create_resource (HANDLE_B, reference);
    begin
      Guiyom.Render_Resources.clear (reference);
    exception
      when Constraint_Error =>
        null;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Render_Resources.is_null (reference) and then
       Release_Probe.count = 1 and then provider_reference_count = 0,
       "Explicit cleanup must leave no hidden finalization owner.");
  exception
    when others =>
      Guiyom.Render_Resources.clear (reference);
      raise;
  end test_destructor_exception_cleanup;


  procedure test_batch_cleanup_after_destructor_exception
    (reporter : in out Clair.Test.Reporter.Context)
  is
    first  : Guiyom.Render_Resources.Paragraph_Reference;
    second : Guiyom.Render_Resources.Paragraph_Reference;
    batch  : Guiyom.Render_Commands.Batch;
    raised : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset (Raise_Error);

    create_resource (HANDLE_A, first);
    create_resource (HANDLE_B, second);
    Guiyom.Render_Commands.append_draw_paragraph (batch, first, 0, 0);
    Guiyom.Render_Commands.append_draw_paragraph (batch, second, 0, 0);
    Guiyom.Render_Resources.clear (first);
    Guiyom.Render_Resources.clear (second);

    begin
      Guiyom.Render_Commands.clear (batch);
    exception
      when Constraint_Error =>
        raised := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       raised and then Release_Probe.count = 2 and then
       provider_reference_count = 0 and then
       Guiyom.Render_Resources.length (batch.paragraph_resources) = 0,
       "Batch cleanup must resolve every owner before re-raising failure.");
  exception
    when others =>
      Guiyom.Render_Resources.clear (first);
      Guiyom.Render_Resources.clear (second);
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      raise;
  end test_batch_cleanup_after_destructor_exception;

  procedure test_reference_image_factory_is_backend_neutral
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    batch   : Guiyom.Render_Commands.Batch;
    view    : Guiyom.Render_Resources.Image_Resource_View;
  begin
    image_fixture_release_count := 0;
    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;

    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    Clair.Test.Assertions.assert_true
      (reporter,
       factory /= null,
       "Image-capable reference provider must expose its image factory.");
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    -- No caller-owned provider reference exists here. create_from_file rejects
    -- references=0, so successful creation proves Image staging acquired its own
    -- short-lived provider usage pin before invoking the factory.
    image := Guiyom.Widget.Image.create ("reference.img", factory);
    image.arrange ((x => 0, y => 0, width => 128, height => 64));
    image.draw (batch);
    view := Guiyom.Render_Resources.snapshot (batch.image_resources, 1);

    Clair.Test.Assertions.assert_true
      (reporter,
       view.handle = IMAGE_HANDLE and then
       view.provider = IMAGE_PROVIDER_ID and then
       view.resource_family = IMAGE_RESOURCE_FAMILY and then
       view.kind = Guiyom.Render_Resources.Raster_Image and then
       provider.references = 1,
       "Image staging must release its temporary provider pin while the published resource keeps one provider reference.");

    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       provider.references,
       1,
       "Batch token must keep the reference Graphics Provider active after Widget destruction.");

    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 0 and then image_fixture_release_count = 1,
       "Final reference batch release must clean native and provider owners.");
  exception
    when others =>
      Image_Stage_Gate.reset;
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        Guiyom.Widget.destroy (widget);
      end if;
      raise;
  end test_reference_image_factory_is_backend_neutral;

  procedure test_image_admission_bounds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    overlong : constant String
      (1 .. Guiyom.Image_Resource_Factory.MAX_PATH_BYTES + 1) :=
        [others => 'x'];
    empty_rejected    : Boolean := False;
    overlong_rejected : Boolean := False;
  begin
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    begin
      image := Guiyom.Widget.Image.create ("", factory);
      if image /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(image);
        begin
          Guiyom.Widget.destroy (widget);
          image := null;
        end;
      end if;
      raise Program_Error with "empty Image path was unexpectedly accepted";
    exception
      when Constraint_Error =>
        empty_rejected := True;
    end;

    begin
      image := Guiyom.Widget.Image.create (overlong, factory);
      if image /= null then
        declare
          widget : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(image);
        begin
          Guiyom.Widget.destroy (widget);
          image := null;
        end;
      end if;
      raise Program_Error with "overlong Image path was unexpectedly accepted";
    exception
      when Guiyom.Widget.Image.Image_Load_Error =>
        overlong_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       empty_rejected and then overlong_rejected and then
       provider.load_calls = 0 and then provider.references = 0,
       "Image path admission must reject empty/overlong requests before owned path allocation or factory entry.");

    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Image_Resource_Factory.encoded_size_within_budget
         (Guiyom.Render_Resources.Raster_Image, 0) and then
       Guiyom.Image_Resource_Factory.encoded_size_within_budget
         (Guiyom.Render_Resources.Raster_Image,
          Guiyom.Image_Resource_Factory.MAX_RASTER_ENCODED_BYTES) and then
       not Guiyom.Image_Resource_Factory.encoded_size_within_budget
         (Guiyom.Render_Resources.Raster_Image,
          Guiyom.Image_Resource_Factory.MAX_RASTER_ENCODED_BYTES + 1) and then
       Guiyom.Image_Resource_Factory.encoded_size_within_budget
         (Guiyom.Render_Resources.SVG_Image,
          Guiyom.Image_Resource_Factory.MAX_SVG_ENCODED_BYTES) and then
       not Guiyom.Image_Resource_Factory.encoded_size_within_budget
         (Guiyom.Render_Resources.SVG_Image,
          Guiyom.Image_Resource_Factory.MAX_SVG_ENCODED_BYTES + 1),
       "Image encoded-byte budgets must accept exact bounds and reject zero/one-past values.");

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Image_Resource_Factory.raster_dimensions_within_budget
         (8_192, 2_048) and then
       not Guiyom.Image_Resource_Factory.raster_dimensions_within_budget
         (8_192, 2_049) and then
       not Guiyom.Image_Resource_Factory.raster_dimensions_within_budget
         (8_193, 1) and then
       not Guiyom.Image_Resource_Factory.raster_dimensions_within_budget
         (Integer'last, Integer'last) and then
       Guiyom.Image_Resource_Factory.svg_container_within_budget
         (8_192.0, 8_192.0) and then
       not Guiyom.Image_Resource_Factory.svg_container_within_budget
         (8_192.5, 1.0) and then
       not Guiyom.Image_Resource_Factory.svg_container_within_budget
         (0.0, 1.0),
       "Image dimension budgets must use checked arithmetic and reject overflow/extreme geometry.");
  end test_image_admission_bounds;

  procedure test_image_external_failure_classification
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    external_count : Natural := 0;
    storage_rejected  : Boolean := False;
    contract_rejected : Boolean := False;

    procedure expect_external
      (result : Guiyom.Image_Resource_Factory.Load_Result) is
    begin
      provider.next_result := result;
      begin
        image := Guiyom.Widget.Image.create ("reference.img", factory);
      exception
        when Guiyom.Widget.Image.Image_Load_Error =>
          external_count := external_count + 1;
      end;
      if image /= null then
        raise Program_Error with "external Image failure published a Widget";
      end if;
    end expect_external;
  begin
    image_fixture_release_count := 0;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    expect_external (Guiyom.Image_Resource_Factory.Asset_Unavailable);
    expect_external (Guiyom.Image_Resource_Factory.Asset_Invalid);
    expect_external (Guiyom.Image_Resource_Factory.Budget_Exceeded);
    expect_external (Guiyom.Image_Resource_Factory.Provider_Failure);

    provider.next_result := Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
    begin
      image := Guiyom.Widget.Image.create ("reference.img", factory);
    exception
      when Storage_Error =>
        storage_rejected := True;
    end;

    provider.next_result := Guiyom.Image_Resource_Factory.Contract_Violation;
    begin
      image := Guiyom.Widget.Image.create ("reference.img", factory);
    exception
      when Program_Error =>
        contract_rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       external_count = 4 and then storage_rejected and then contract_rejected,
       "Image load results must preserve external, allocation, and internal-contract failure classes.");
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.load_calls = 6 and then provider.references = 0 and then
       image_fixture_release_count = 0,
       "Rejected Image candidates must return temporary Provider ownership to baseline without native publication.");
  end test_image_external_failure_classification;

  procedure test_image_staging_releases_widget_LCBS
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    bind_done   : Worker_Completion;
    mutate_done : Worker_Completion;
    mutate_completed_while_staging : Boolean := False;
    mutate_success : Boolean := False;
    bind_success   : Boolean := False;
  begin
    image_fixture_release_count := 0;
    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    image := Guiyom.Widget.Image.create ("reference.img");
    Image_Stage_Gate.arm;

    declare
      task Binder;
      task body Binder is
      begin
        begin
          Guiyom.Widget.bind_image_resource_factory (image.all, factory);
          bind_done.finish (True);
        exception
          when others => bind_done.finish (False);
        end;
      end Binder;
    begin
      select
        Image_Stage_Gate.wait_started;
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "Image staging factory did not enter";
      end select;

      declare
        task Mutator;
        task body Mutator is
        begin
          begin
            image.set_scaling_mode (Guiyom.Widget.Image.Stretch);
            mutate_done.finish (True);
          exception
            when others => mutate_done.finish (False);
          end;
        end Mutator;
      begin
        select
          mutate_done.wait (mutate_success);
          mutate_completed_while_staging := True;
        or
          delay TEST_TIMEOUT;
          mutate_completed_while_staging := False;
        end select;

        -- Always release the factory so a failing LCBS assertion cannot strand
        -- either worker task.
        Image_Stage_Gate.release;
      end;

      select
        bind_done.wait (bind_success);
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "Image staging bind did not complete";
      end select;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       mutate_completed_while_staging and then mutate_success and then bind_success,
       "Blocked create_from_file must not hold Widget LCBS; ordinary Image mutation must complete before staging is released.");
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       provider.references,
       1,
       "Completed staged publication must retain exactly the Image resource provider reference, not its temporary staging pin.");

    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 0 and then image_fixture_release_count = 1,
       "Image destruction after staged publication must return provider/native ownership to baseline.");
    Image_Stage_Gate.reset;
  exception
    when others =>
      Image_Stage_Gate.release;
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
      end if;
      Image_Stage_Gate.reset;
      raise;
  end test_image_staging_releases_widget_LCBS;

  procedure test_stale_image_staging_is_discarded
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
  begin
    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    -- Superseding binding: the first candidate is allowed to finish staging,
    -- but its captured revision is stale and therefore cannot publish.
    image_fixture_release_count := 0;
    image := Guiyom.Widget.Image.create ("reference.img");
    Image_Stage_Gate.arm;
    declare
      first_done  : Worker_Completion;
      second_done : Worker_Completion;
      first_ok    : Boolean := False;
      second_ok   : Boolean := False;
      null_seen   : Boolean := False;

      task First_Binder;
      task body First_Binder is
      begin
        begin
          Guiyom.Widget.bind_image_resource_factory (image.all, factory);
          first_done.finish (True);
        exception
          when others => first_done.finish (False);
        end;
      end First_Binder;
    begin
      select
        Image_Stage_Gate.wait_started;
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "stale Image staging factory did not enter";
      end select;

      declare
        task Superseding_Unbinder;
        task body Superseding_Unbinder is
        begin
          begin
            Guiyom.Widget.bind_image_resource_factory (image.all, null);
            second_done.finish (True);
          exception
            when others => second_done.finish (False);
          end;
        end Superseding_Unbinder;
      begin
        for attempt in 1 .. 2_000 loop
          if Guiyom.Widget.get_image_resource_factory (image.all) = null then
            null_seen := True;
            exit;
          end if;
          delay 0.001;
        end loop;

        Image_Stage_Gate.release;

        select
          first_done.wait (first_ok);
        or
          delay TEST_TIMEOUT;
          raise Program_Error with "stale first Image bind did not complete";
        end select;
        select
          second_done.wait (second_ok);
        or
          delay TEST_TIMEOUT;
          raise Program_Error with "superseding Image unbind did not complete";
        end select;
      end;

      Clair.Test.Assertions.assert_true
        (reporter,
         null_seen and then first_ok and then second_ok and then
         Guiyom.Widget.get_image_resource_factory (image.all) = null and then
         provider.references = 0 and then
         image_fixture_release_count = 1 and then
         Guiyom.Widget.Image.Tester.resource_reference_count_for_test (image.all) = 0,
         "A superseding bind during paused staging must reject the stale candidate, release it exactly once, and preserve only the latest binding.");
    end;

    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;

    -- Retirement race: once destroy closes new logical admission, a candidate
    -- staged under the older Alive revision may only be discarded.
    image_fixture_release_count := 0;
    image := Guiyom.Widget.Image.create ("reference.img");
    Image_Stage_Gate.arm;
    declare
      bind_done    : Worker_Completion;
      destroy_done : Worker_Completion;
      bind_ok      : Boolean := False;
      destroy_ok   : Boolean := False;
      retirement_seen : Boolean := False;

      task Binder;
      task body Binder is
      begin
        begin
          Guiyom.Widget.bind_image_resource_factory (image.all, factory);
          bind_done.finish (True);
        exception
          when others => bind_done.finish (False);
        end;
      end Binder;
    begin
      select
        Image_Stage_Gate.wait_started;
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "retiring Image staging factory did not enter";
      end select;

      declare
        task Destroyer;
        task body Destroyer is
          victim : Guiyom.Widget.Widget_Access :=
            Guiyom.Widget.Widget_Access(image);
        begin
          begin
            Guiyom.Widget.destroy (victim);
            destroy_done.finish (True);
          exception
            when others => destroy_done.finish (False);
          end;
        end Destroyer;
      begin
        for attempt in 1 .. 2_000 loop
          declare
            probe : constant Guiyom.Widget.Widget_Access :=
              Guiyom.Widget.Widget_Access(image);
          begin
            if Guiyom.Widget.retain_live (probe) then
              Guiyom.Widget.release_live (probe);
            else
              retirement_seen := True;
              exit;
            end if;
          end;
          delay 0.001;
        end loop;

        Image_Stage_Gate.release;

        select
          bind_done.wait (bind_ok);
        or
          delay TEST_TIMEOUT;
          raise Program_Error with "retiring Image bind did not complete";
        end select;
        select
          destroy_done.wait (destroy_ok);
        or
          delay TEST_TIMEOUT;
          raise Program_Error with "retiring Image destroy did not complete";
        end select;
      end;

      -- The bind may report stale retirement as either normal supersession or a
      -- lifecycle failure at the retained traversal boundary. What matters is
      -- bounded completion, no publication, and exact ownership cleanup.
      pragma unreferenced (bind_ok);
      image := null;
      Clair.Test.Assertions.assert_true
        (reporter,
         retirement_seen and then destroy_ok and then
         provider.references = 0 and then image_fixture_release_count = 1,
         "Widget retirement during paused staging must prevent stale Image publication and return candidate/provider ownership to baseline.");
    end;

    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;
  exception
    when others =>
      Image_Stage_Gate.release;
      Image_Release_Gate.release;
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
      end if;
      Image_Stage_Gate.reset;
      Image_Release_Gate.reset;
      raise;
  end test_stale_image_staging_is_discarded;

  procedure test_image_cleanup_releases_widget_LCBS
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
    unbind_done : Worker_Completion;
    mutate_done : Worker_Completion;
    mutate_completed_while_cleanup : Boolean := False;
    mutate_success : Boolean := False;
    unbind_success : Boolean := False;
  begin
    image_fixture_release_count := 0;
    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    image := Guiyom.Widget.Image.create ("reference.img", factory);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, provider.references, 1,
       "Loaded Image must own exactly one provider reference before cleanup blocking.");

    Image_Release_Gate.arm;
    declare
      task Unbinder;
      task body Unbinder is
      begin
        begin
          Guiyom.Widget.bind_image_resource_factory (image.all, null);
          unbind_done.finish (True);
        exception
          when others => unbind_done.finish (False);
        end;
      end Unbinder;
    begin
      select
        Image_Release_Gate.wait_started;
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "Image cleanup release callback did not enter";
      end select;

      declare
        task Mutator;
        task body Mutator is
        begin
          begin
            image.set_scaling_mode (Guiyom.Widget.Image.Aspect_Fill);
            mutate_done.finish (True);
          exception
            when others => mutate_done.finish (False);
          end;
        end Mutator;
      begin
        select
          mutate_done.wait (mutate_success);
          mutate_completed_while_cleanup := True;
        or
          delay TEST_TIMEOUT;
          mutate_completed_while_cleanup := False;
        end select;
        Image_Release_Gate.release;
      end;

      select
        unbind_done.wait (unbind_success);
      or
        delay TEST_TIMEOUT;
        raise Program_Error with "Image cleanup unbind did not complete";
      end select;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       mutate_completed_while_cleanup and then mutate_success and then unbind_success,
       "Blocked native Image release must not hold Widget LCBS; ordinary Image mutation must complete before cleanup is released.");
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 0 and then image_fixture_release_count = 1 and then
       Guiyom.Widget.get_image_resource_factory (image.all) = null and then
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test (image.all) = 0,
       "Completed unbind must publish the null factory and return native/provider Image ownership to baseline.");

    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;
    Image_Release_Gate.reset;
  exception
    when others =>
      Image_Release_Gate.release;
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
      end if;
      Image_Stage_Gate.reset;
      Image_Release_Gate.reset;
      raise;
  end test_image_cleanup_releases_widget_LCBS;

  procedure test_image_tree_binding_stages_and_detaches_outside_LCBS
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Reference_Image_Graphics;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    root    : Guiyom.Widget.Widget_Access := null;
    image   : Guiyom.Widget.Image.Image_Access := null;
    widget  : Guiyom.Widget.Widget_Access := null;
  begin
    image_fixture_release_count := 0;
    Image_Stage_Gate.reset;
    Image_Release_Gate.reset;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    if factory = null then
      raise Program_Error with "reference image factory unavailable";
    end if;

    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    Guiyom.Widget.bind_image_resource_factory (root.all, factory);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, provider.references, 0,
       "Binding an image-capable root without Image descendants must not retain the provider.");

    image := Guiyom.Widget.Image.create ("reference.img");
    root.add_child (Guiyom.Widget.Widget_Access(image));
    Clair.Test.Assertions.assert_true
      (reporter,
       image.get_parent = root and then
       Guiyom.Widget.get_image_resource_factory (image.all) = factory and then
       provider.references = 1 and then
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test (image.all) = 1,
       "Structural attach must pre-stage the Image with the parent factory before publication and retain only the resource provider owner.");

    root.remove_child (Guiyom.Widget.Widget_Access(image));
    Clair.Test.Assertions.assert_true
      (reporter,
       image.get_parent = null and then
       Guiyom.Widget.get_image_resource_factory (image.all) = null and then
       provider.references = 0 and then
       image_fixture_release_count = 1 and then
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test (image.all) = 0,
       "Structural detach must publish the null binding under LCBS and release Image/provider resources afterward outside LCBS.");

    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        begin
          if image.get_parent /= null then
            image.get_parent.remove_child (widget);
          end if;
        exception
          when others => null;
        end;
        begin
          Guiyom.Widget.destroy (widget);
        exception
          when others => null;
        end;
      end if;
      if root /= null then
        begin
          Guiyom.Widget.destroy (root);
        exception
          when others => null;
        end;
      end if;
      Image_Stage_Gate.reset;
      raise;
  end test_image_tree_binding_stages_and_detaches_outside_LCBS;

  procedure test_image_batch_retains_svg_lifetime
    (reporter : in out Clair.Test.Reporter.Context)
  is
    graphics_owner : Guiyom.Graphics.Skia.Provider_Owner;
    graphics : Guiyom.Graphics_Provider.Provider_Access := null;
    owner_created : Boolean := False;
    factory : Guiyom.Image_Resource_Factory.Factory_Access := null;
    image     : Guiyom.Widget.Image.Image_Access := null;
    widget    : Guiyom.Widget.Widget_Access := null;
    batch       : Guiyom.Render_Commands.Batch;
    transferred : Guiyom.Render_Commands.Batch;
    available   : Boolean := False;
    is_svg      : Boolean := False;
    unique      : Boolean := False;
    retained_view : Guiyom.Render_Resources.Image_Resource_View;
    status      : Clair.Status.Code;
    acquired    : Boolean := False;
  begin
    status := Guiyom.Graphics.Skia.create_provider (graphics_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics Provider Owner creation failed";
    end if;
    owner_created := True;
    graphics := Guiyom.Graphics.Skia.get_provider (graphics_owner);

    status := graphics.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia graphics provider acquire failed";
    end if;
    acquired := True;
    factory  := Guiyom.Image_Resource_Factory.from_provider (graphics);
    if factory = null then
      raise Program_Error with "Skia image resource factory unavailable";
    end if;

    image := Guiyom.Widget.Image.create ("assets/guiyom-logo.svg", factory);
    image.arrange ((x => 0, y => 0, width => 160, height => 120));

    Guiyom.Widget.Image.Tester.capture_native_reference_state_for_test
      (image.all, available, is_svg, unique);
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then is_svg and then unique and then
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test
         (image.all) = 1,
       "A newly loaded SVG must initially have one Widget token.");

    image.draw (batch);
    Guiyom.Widget.Image.Tester.capture_native_reference_state_for_test
      (image.all, available, is_svg, unique);
    Clair.Test.Assertions.assert_true
      (reporter,
       available and then is_svg and then unique and then
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test
         (image.all) = 2,
       "Render_Batch must retain an independent SVG ownership token.");

    Guiyom.Render_Commands.swap (transferred, batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Render_Resources.length (batch.image_resources) = 0 and then
       Guiyom.Render_Resources.length (transferred.image_resources) = 1,
       "Render_Batch swap must transfer SVG ownership with its commands.");

    retained_view :=
      Guiyom.Render_Resources.snapshot (transferred.image_resources, 1);
    widget := Guiyom.Widget.Widget_Access(image);
    Guiyom.Widget.destroy (widget);
    image := null;

    Clair.Test.Assertions.assert_true
      (reporter,
       retained_view.handle /= System.NULL_ADDRESS and then
       retained_view.provider = factory.get_provider_identity and then
       retained_view.resource_family = factory.get_resource_family and then
       Guiyom.Widget.Image.Tester.native_reference_is_unique_for_test
         (retained_view.handle, is_svg => True),
       "Transferred batch must retain exact SVG provider-family ownership.");

    status := graphics.release;
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia graphics provider release failed";
    end if;
    acquired := False;
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Graphics.Skia.Tester.get_reference_count (graphics_owner),
       1,
       "Transferred SVG ownership must keep its Graphics Provider active.");

    Guiyom.Render_Commands.clear (transferred);
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Graphics.Skia.Tester.get_reference_count (graphics_owner),
       0,
       "Final SVG batch release must release its Graphics Provider anchor.");

    status := Guiyom.Graphics.Skia.destroy_provider (graphics_owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "Skia Graphics Provider Owner destruction failed";
    end if;
    owner_created := False;
  exception
    when others =>
      begin
        Guiyom.Render_Commands.clear (transferred);
      exception
        when others =>
          null;
      end;
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others =>
          null;
      end;
      if image /= null then
        widget := Guiyom.Widget.Widget_Access(image);
        Guiyom.Widget.destroy (widget);
        image := null;
      end if;
      if acquired then
        status := graphics.release;
      end if;
      if owner_created and then
         Guiyom.Graphics.Skia.get_provider (graphics_owner) /= null and then
         Guiyom.Graphics.Skia.Tester.get_reference_count (graphics_owner) = 0
      then
        status := Guiyom.Graphics.Skia.destroy_provider (graphics_owner);
      end if;
      raise;
  end test_image_batch_retains_svg_lifetime;

  procedure test_paragraph_list_entry_acquire
    (reporter : in out Clair.Test.Reporter.Context)
  is
    list      : Guiyom.Render_Resources.Paragraph_Reference_List;
    original  : Guiyom.Render_Resources.Paragraph_Reference;
    retained  : Guiyom.Render_Resources.Paragraph_Reference;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    create_resource (HANDLE_A, original);
    Guiyom.Render_Resources.append_move (list, original);
    Guiyom.Render_Resources.acquire (list, 1, retained);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Render_Resources.is_null (original) and then
       not Guiyom.Render_Resources.is_null (retained) and then
       Guiyom.Render_Resources.length (list) = 1 and then
       provider_reference_count = 1 and then Release_Probe.count = 0,
       "Acquiring a paragraph-list entry must retain the existing control block without moving list ownership.");

    Guiyom.Render_Resources.clear (list);
    Clair.Test.Assertions.assert_true
      (reporter,
       not Guiyom.Render_Resources.is_null (retained) and then
       Release_Probe.count = 0 and then provider_reference_count = 1,
       "The independently acquired list token must outlive list cleanup.");

    Guiyom.Render_Resources.clear (retained);
    Clair.Test.Assertions.assert_true
      (reporter,
       Release_Probe.count = 1 and then provider_reference_count = 0,
       "The final acquired list token must perform exactly one native/provider release.");
  exception
    when others =>
      Guiyom.Render_Resources.clear (original);
      Guiyom.Render_Resources.clear (retained);
      begin
        Guiyom.Render_Resources.clear (list);
      exception
        when others =>
          null;
      end;
      raise;
  end test_paragraph_list_entry_acquire;

  procedure test_reference_count_overflow
    (reporter : in out Clair.Test.Reporter.Context)
  is
    reference : Guiyom.Render_Resources.Paragraph_Reference;
    rejected  : Boolean := False;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;
    create_resource (HANDLE_A, reference);

    Guiyom.Render_Resources.Tester.set_reference_count
      (reference, Natural'last);
    begin
      Guiyom.Render_Resources.Tester.retain_for_test (reference);
    exception
      when Program_Error =>
        rejected := True;
    end;

    Clair.Test.Assertions.assert_true
      (reporter,
       rejected and then
       Guiyom.Render_Resources.Tester.reference_count (reference) =
         Natural'last,
       "Paragraph reference overflow must fail before modular wraparound.");

    Guiyom.Render_Resources.Tester.set_reference_count (reference, 1);
    Guiyom.Render_Resources.clear (reference);
  exception
    when others =>
      if not Guiyom.Render_Resources.is_null (reference) then
        Guiyom.Render_Resources.Tester.set_reference_count (reference, 1);
        Guiyom.Render_Resources.clear (reference);
      end if;
      raise;
  end test_reference_count_overflow;

  procedure test_null_handle (reporter : in out Clair.Test.Reporter.Context)
  is
    reference : Guiyom.Render_Resources.Paragraph_Reference;
  begin
    Guiyom.Text_Layout.Reference_Provider.reset_diagnostics;
    Release_Probe.reset;

    Guiyom.Render_Resources.create_paragraph
      (reference    => reference,
       handle       => System.NULL_ADDRESS,
       provider     => provider,
       release_proc => release_test_handle'access);

    Clair.Test.Assertions.assert_true
      (reporter,
       Guiyom.Render_Resources.is_null (reference) and then
       Release_Probe.count = 0 and then provider_reference_count = 0,
       "A null native handle must transfer neither native nor provider " &
         "ownership.");
  end test_null_handle;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Paragraph execution excludes paint without blocking ownership",
       test_paragraph_execution_ownership'access);

    Clair.Test.Reporter.run_scenario
      (reporter,
       "Invalid paragraph metadata acquires no provider ownership",
       test_invalid_kind_does_not_acquire_provider'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Paragraph references own native and provider lifetime",
       test_owned_reference_and_provider_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Layout paragraph acquisition is safe on both replacement orders",
       test_layout_acquisition_orders'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Render batches outlive paragraph layout destruction",
       test_batch_outlives_layout'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Render batches outlive Widget destruction",
       test_batch_outlives_widget'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Renderer snapshots survive release of non-batch owners",
       test_snapshot_survives_non_batch_release'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Independent paragraph owners release concurrently",
       test_independent_concurrent_release'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Throwing paragraph destructors leave ownership resolved",
       test_destructor_exception_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Batch cleanup resolves all throwing paragraph destructors",
       test_batch_cleanup_after_destructor_exception'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image uses backend-neutral provider-bound resources",
       test_reference_image_factory_is_backend_neutral'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image admission bounds are deterministic",
       test_image_admission_bounds'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image classifies external asset failures",
       test_image_external_failure_classification'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image staging runs outside Widget LCBS",
       test_image_staging_releases_widget_LCBS'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image stale staging is discarded",
       test_stale_image_staging_is_discarded'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image cleanup runs outside Widget LCBS",
       test_image_cleanup_releases_widget_LCBS'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Widget Image tree binding stages and detaches outside LCBS",
       test_image_tree_binding_stages_and_detaches_outside_LCBS'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Render batches retain Widget Image SVG lifetime",
       test_image_batch_retains_svg_lifetime'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Paragraph list entries can be acquired independently",
       test_paragraph_list_entry_acquire'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Paragraph reference overflow is rejected",
       test_reference_count_overflow'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Null paragraph handles acquire no ownership",
       test_null_handle'access);
  end run;

end Tests.Render_Resources;
