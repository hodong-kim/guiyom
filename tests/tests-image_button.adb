-- ============================================================================
-- tests-image_button.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Directories;
with Ada.Exceptions;
with Ada.Text_IO;
with GNAT.OS_Lib;
with Interfaces;
with Guiyom.Widget.Image_Button.Prepared;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Clair.Status;
with Clair.Test.Assertions;
with Guiyom.Events;
with Guiyom.Graphics_Provider;
with Guiyom.Graphics.Skia;
with Guiyom.Graphics.Skia.Tester;
with Guiyom.Image_Resource_Factory;
with Guiyom.Provider_Identity;
with Guiyom.Render_Resources;
with Guiyom.Theme.Guiyom;
with Guiyom.Widget;
with Guiyom.Widget.Image;
with Guiyom.Widget.Image.Tester;
with Guiyom.Widget.Image_Button;
with Guiyom.Widget.Tester;
with System;
with System.Address_To_Access_Conversions;
with System.Storage_Elements;

package body Tests.Image_Button is

  use type Clair.Status.Code;
  use type Guiyom.Render_Commands.Action;
  use type Guiyom.Coord;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Load_Result;
  use type Guiyom.Render_Resources.Image_Kind;
  use type Guiyom.Render_Resources.Image_Color_Mode;
  use type Guiyom.Size;
  use type Guiyom.Measure_Result;
  use type Guiyom.Rect;
  use type Guiyom.Widget.Image_Button.Image_Button_Access;
  use type Guiyom.Widget.Widget_Access;
  use type System.Address;
  use type Guiyom.Color_RGBA;

  package Counter_Conversions is new
    System.Address_To_Access_Conversions (Natural);
  use type Counter_Conversions.Object_Pointer;

  FAKE_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4942_544E_5052_0001#, 1);
  FAKE_SURFACE_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4942_544E_5355_0001#, 1);
  FAKE_IMAGE_FAMILY : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4942_544E_494D_0001#, 1);
  FAKE_RASTER_HANDLE : constant System.Address :=
    System.Storage_Elements.to_address (16#1B01#);
  FAKE_SVG_HANDLE : constant System.Address :=
    System.Storage_Elements.to_address (16#1B02#);

  fake_native_release_count : Natural := 0;

  procedure release_fake_image (handle : System.Address) is
  begin
    if handle /= FAKE_RASTER_HANDLE and then handle /= FAKE_SVG_HANDLE then
      raise Program_Error with "unexpected Image_Button fake image handle";
    end if;
    fake_native_release_count := fake_native_release_count + 1;
  end release_fake_image;

  type Fake_Image_Provider is limited new
    Guiyom.Graphics_Provider.Provider and
    Guiyom.Image_Resource_Factory.Named_Icon_Factory with record
    references        : Natural := 0;
    create_calls      : Natural := 0;
    icon_create_calls : Natural := 0;
    next_result  : Guiyom.Image_Resource_Factory.Load_Result :=
      Guiyom.Image_Resource_Factory.Load_Success;
  end record;

  overriding function get_identity (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function get_capabilities (self : Fake_Image_Provider)
  return Guiyom.Graphics_Provider.Capabilities;
  overriding function get_surface_resource_family (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function accepts_target_resource_family
    (self : Fake_Image_Provider; family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;
  overriding function accepts_text_resource_family
    (self : Fake_Image_Provider; family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;
  overriding function acquire (self : in out Fake_Image_Provider)
  return Clair.Status.Code;
  overriding function release (self : in out Fake_Image_Provider)
  return Clair.Status.Code;
  overriding function get_provider_identity (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function get_resource_family (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function create_from_file
    (self     : in out Fake_Image_Provider;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result;

  overriding function create_from_icon_name
    (self             : in out Fake_Image_Provider;
     name             : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result;

  overriding function get_identity (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return FAKE_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Fake_Image_Provider)
  return Guiyom.Graphics_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_shapes => False, supports_images => True,
       supports_native_text_resources => False,
       supports_portable_glyph_runs => False);
  end get_capabilities;

  overriding function get_surface_resource_family (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return FAKE_SURFACE_FAMILY;
  end get_surface_resource_family;

  overriding function accepts_target_resource_family
    (self : Fake_Image_Provider; family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_target_resource_family;

  overriding function accepts_text_resource_family
    (self : Fake_Image_Provider; family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self, family);
  begin
    return False;
  end accepts_text_resource_family;

  overriding function acquire (self : in out Fake_Image_Provider)
  return Clair.Status.Code is
  begin
    if self.references = Natural'last then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    self.references := self.references + 1;
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Fake_Image_Provider)
  return Clair.Status.Code is
  begin
    if self.references = 0 then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    self.references := self.references - 1;
    return Clair.Status.OK;
  end release;

  overriding function get_provider_identity (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.get_identity;
  end get_provider_identity;

  overriding function get_resource_family (self : Fake_Image_Provider)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return FAKE_IMAGE_FAMILY;
  end get_resource_family;

  overriding function create_from_file
    (self     : in out Fake_Image_Provider;
     path     : String;
     resource : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result
  is
    is_svg : constant Boolean :=
      path'length >= 4 and then path(path'last - 3 .. path'last) = ".svg";
  begin
    self.create_calls := self.create_calls + 1;
    width  := (if is_svg then 96.0 else 640.0);
    height := (if is_svg then 192.0 else 320.0);
    kind   :=
      (if is_svg then Guiyom.Render_Resources.SVG_Image
       else Guiyom.Render_Resources.Raster_Image);

    if self.references = 0 or else path'length = 0 or else
       not Guiyom.Render_Resources.is_null (resource)
    then
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    elsif self.next_result /= Guiyom.Image_Resource_Factory.Load_Success then
      return self.next_result;
    end if;

    Guiyom.Render_Resources.adopt_image_reference
      (reference       => resource,
       handle          => (if is_svg then FAKE_SVG_HANDLE else FAKE_RASTER_HANDLE),
       provider        => Guiyom.Graphics_Provider.Provider_Access'(self'unchecked_access),
       resource_family => FAKE_IMAGE_FAMILY,
       kind            => kind,
       release_proc    => release_fake_image'access);
    return Guiyom.Image_Resource_Factory.Load_Success;
  exception
    when Storage_Error =>
      return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
    when Program_Error =>
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    when others =>
      return Guiyom.Image_Resource_Factory.Provider_Failure;
  end create_from_file;

  overriding function create_from_icon_name
    (self             : in out Fake_Image_Provider;
     name             : String;
     requested_extent : Guiyom.Extent;
     resource         : in out Guiyom.Render_Resources.Image_Reference;
     width    : out Float;
     height   : out Float;
     kind     : out Guiyom.Render_Resources.Image_Kind)
  return Guiyom.Image_Resource_Factory.Load_Result
  is
    color_mode : Guiyom.Render_Resources.Image_Color_Mode;
    handle     : System.Address;
  begin
    self.icon_create_calls := self.icon_create_calls + 1;
    width  := 32.0;
    height := 32.0;

    if self.references = 0 or else requested_extent = 0 or else
       not Guiyom.Image_Resource_Factory.is_valid_icon_name (name) or else
       not Guiyom.Render_Resources.is_null (resource)
    then
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    elsif self.next_result /= Guiyom.Image_Resource_Factory.Load_Success then
      return self.next_result;
    elsif name = "geany-build" then
      kind       := Guiyom.Render_Resources.Raster_Image;
      color_mode := Guiyom.Render_Resources.Original_Colors;
      handle     := FAKE_RASTER_HANDLE;
    elsif name = "list-add-symbolic" then
      kind       := Guiyom.Render_Resources.SVG_Image;
      color_mode := Guiyom.Render_Resources.Theme_Foreground;
      handle     := FAKE_SVG_HANDLE;
    else
      return Guiyom.Image_Resource_Factory.Asset_Unavailable;
    end if;

    Guiyom.Render_Resources.adopt_image_reference
      (reference       => resource,
       handle          => handle,
       provider        =>
         Guiyom.Graphics_Provider.Provider_Access'(self'unchecked_access),
       resource_family => FAKE_IMAGE_FAMILY,
       kind            => kind,
       color_mode      => color_mode,
       release_proc    => release_fake_image'access);
    return Guiyom.Image_Resource_Factory.Load_Success;
  exception
    when Storage_Error =>
      return Guiyom.Image_Resource_Factory.Load_Out_Of_Memory;
    when Program_Error =>
      return Guiyom.Image_Resource_Factory.Contract_Violation;
    when others =>
      return Guiyom.Image_Resource_Factory.Provider_Failure;
  end create_from_icon_name;

  procedure record_click
    (sender    : access Guiyom.Widget.Image_Button.Object'class;
     user_data : System.Address)
  is
    pragma unreferenced (sender);
    counter : constant Counter_Conversions.Object_Pointer :=
      Counter_Conversions.to_pointer (user_data);
  begin
    if counter = null then
      raise Program_Error with "Image_Button click test requires a counter";
    end if;
    counter.all := counter.all + 1;
  end record_click;

  function count_action
    (batch  : Guiyom.Render_Commands.Batch;
     action : Guiyom.Render_Commands.Action) return Natural
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action = action or else
         (action = Guiyom.Render_Commands.Round_Rect and then
          command.action = Guiyom.Render_Commands.Inset_Round_Rect)
      then
        count := count + 1;
      end if;
    end loop;
    return count;
  end count_action;

  function first_image_command
    (batch : Guiyom.Render_Commands.Batch) return Guiyom.Render_Commands.Command is
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Draw_Image or else
         command.action = Guiyom.Render_Commands.Draw_SVG
      then
        return command;
      end if;
    end loop;
    raise Program_Error with "missing expected Image_Button image command";
  end first_image_command;

  function nth_round_rect
    (batch   : Guiyom.Render_Commands.Batch;
     ordinal : Positive) return Guiyom.Render_Commands.Command
  is
    count : Natural := 0;
  begin
    for command of batch.commands loop
      if command.action in Guiyom.Render_Commands.Round_Rect |
                           Guiyom.Render_Commands.Inset_Round_Rect then
        count := count + 1;
        if count = ordinal then
          return command;
        end if;
      end if;
    end loop;
    raise Program_Error with "missing expected Image_Button Round_Rect";
  end nth_round_rect;

  function first_translate
    (batch : Guiyom.Render_Commands.Batch) return Guiyom.Render_Commands.Command is
  begin
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Translate then
        return command;
      end if;
    end loop;
    raise Program_Error with "missing expected Image_Button Translate";
  end first_translate;

  procedure test_measure_and_circle_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create ("unbound.svg", 24);
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(button);
    image  : Guiyom.Widget.Widget_Access := null;
    measured : Guiyom.Measure_Result;
    image_geometry : Guiyom.Rect;
    batch : Guiyom.Render_Commands.Batch;
    underlay : Guiyom.Render_Commands.Command;
    front    : Guiyom.Render_Commands.Command;
  begin
    widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    measured := widget.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.minimum = (width => 40, height => 42) and then
       measured.preferred = (width => 40, height => 42),
       "Image_Button measurement must derive only from bounded content, Theme padding and relief.");

    widget.arrange ((x => 0, y => 0, width => 40, height => 42));
    image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
    image_geometry := image.get_geometry;
    Clair.Test.Assertions.assert_true
      (reporter,
       image_geometry = (x => 8, y => 8, width => 24, height => 24) and then
       not image.is_hit_test_enabled and then not image.is_focusable,
       "Image_Button must center one passive 24x24 Image inside the circle-safe viewport.");
    Guiyom.Widget.release_live (image);
    image := null;

    widget.draw (batch);
    underlay := nth_round_rect (batch, 1);
    front    := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 2 and then
       underlay.rrx = 0 and then underlay.rry = 2 and then
       underlay.rrw = 40 and then underlay.rrh = 40 and then
       underlay.rr_radius = 20 and then
       front.rrx = 0 and then front.rry = 0 and then
       front.rrw = 40 and then front.rrh = 40 and then
       front.rr_radius = 20,
       "Image_Button normal chrome must be a true circular face plus bounded relief.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if image /= null then
        Guiyom.Widget.release_live (image);
      end if;
      if button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_measure_and_circle_geometry;

  procedure test_asymmetric_and_tiny_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create ("unbound.svg", 24);
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(button);
    image  : Guiyom.Widget.Widget_Access := null;
    image_geometry : Guiyom.Rect;
    batch : Guiyom.Render_Commands.Batch;
    front : Guiyom.Render_Commands.Command;
  begin
    widget.arrange ((x => 0, y => 0, width => 100, height => 71));
    image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
    image_geometry := image.get_geometry;
    Guiyom.Widget.release_live (image);
    image := null;
    widget.draw (batch);
    front := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       front.rrx = 15 and then front.rry = 0 and then
       front.rrw = 69 and then front.rrh = 69 and then
       front.rr_radius = 34 and then
       image_geometry = (x => 37, y => 22, width => 24, height => 24),
       "Asymmetric allocation must center a true circle and its bounded Image viewport.");
    Guiyom.Render_Commands.clear (batch);

    widget.arrange ((x => 0, y => 0, width => 8, height => 8));
    image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
    image_geometry := image.get_geometry;
    Guiyom.Widget.release_live (image);
    image := null;
    widget.draw (batch);
    front := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       front.rrw = 6 and then front.rrh = 6 and then front.rr_radius = 3 and then
       image_geometry.width = 0 and then image_geometry.height = 0,
       "Tiny Image_Button allocation must clamp content to zero without ellipse or underflow.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if image /= null then
        Guiyom.Widget.release_live (image);
      end if;
      if button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_asymmetric_and_tiny_geometry;

  procedure test_interaction_and_shared_chrome
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Image_Button.Image_Button_Access :=
      Guiyom.Widget.Image_Button.create ("unbound.svg", 24);
    widget : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(button);
    click_count : aliased Natural := 0;
    batch : Guiyom.Render_Commands.Batch;
    front : Guiyom.Render_Commands.Command;
    translation : Guiyom.Render_Commands.Command;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    focus_in : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_In, others => <>);
    focus_out : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Focus_Out, others => <>);
    key_press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Press,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
    key_release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Key_Release,
       key =>
         (logical_key =>
            (standard => Guiyom.Events.Standard_Space, others => <>),
          others => <>),
       others => <>);
  begin
    button.set_click_handler (record_click'access, click_count'address);
    widget.arrange ((x => 0, y => 0, width => 48, height => 50));

    button.on_button_press (press'access);
    widget.draw (batch);
    front := nth_round_rect (batch, 2);
    translation := first_translate (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       front.rry = 1 and then translation.ty = 1 and then
       button.is_pressed,
       "Pressed Image_Button must displace chrome and Image content together without layout mutation.");
    Guiyom.Render_Commands.clear (batch);
    button.on_button_release (release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 1,
       "Image_Button pointer activation must use Button_Base semantic click routing.");

    button.on_key_press (key_press'access);
    button.on_key_release (key_release'access);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 2,
       "Image_Button keyboard activation must use Button_Base semantic click routing.");

    button.on_focus_in (focus_in'access);
    Guiyom.Widget.Tester.set_focus_visible_for_test (widget.all, True);
    widget.draw (batch);
    for command of batch.commands loop
      if command.action = Guiyom.Render_Commands.Round_Rect_Corners then
        front := command;
      end if;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       front.action = Guiyom.Render_Commands.Round_Rect_Corners and then
       button.is_focused and then button.is_focus_visible and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect_Corners) = 1 and then
       front.rrcx = -4 and then front.rrcy = -4 and then
       front.rrcw = 56 and then front.rrch = 56 and then
       front.rrc_radii.top_left = 28.0,
       "Keyboard-visible Image_Button focus stays circular and centered " &
       "on the normal front while omitting its shadow.");
    Guiyom.Render_Commands.clear (batch);
    button.on_focus_out (focus_out'access);

    button.set_enabled (False);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Press, press'access);
    button.dispatch_event (Guiyom.Events.Mouse_Button_Release, release'access);
    widget.draw (batch);
    front := nth_round_rect (batch, 1);
    Clair.Test.Assertions.assert_true
      (reporter,
       click_count = 2 and then not button.is_pressed and then
       count_action (batch, Guiyom.Render_Commands.Round_Rect) = 1 and then
       count_action (batch, Guiyom.Render_Commands.Rect) = 1 and then
       front.rrw = 48 and then front.rrh = 48 and then front.rr_radius = 24,
       "Disabled Image_Button must suppress interaction/relief and soften bounded image content.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_interaction_and_shared_chrome;

  procedure test_named_icon_identity_and_color_mode
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Fake_Image_Provider;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    root   : Guiyom.Widget.Widget_Access := null;
    batch  : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
    regular_missing : Boolean := False;
    invalid_rejected : Boolean := False;
    attached : Boolean := False;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    light : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    dark  : constant Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.dark;
  begin
    if factory = null then
      raise Program_Error with "named-icon fake factory unavailable";
    end if;

    begin
      button := Guiyom.Widget.Image_Button.create_from_icon_name
        ("list-add", 24, factory);
    exception
      when Guiyom.Widget.Image.Image_Load_Error =>
        regular_missing := True;
    end;
    if button /= null then
      Guiyom.Widget.Image_Button.destroy (button);
    end if;

    begin
      button := Guiyom.Widget.Image_Button.create_from_icon_name
        ("bad/name", 24, factory);
    exception
      when Constraint_Error =>
        invalid_rejected := True;
    end;
    if button /= null then
      Guiyom.Widget.Image_Button.destroy (button);
    end if;

    Clair.Test.Assertions.assert_true
      (reporter,
       regular_missing and then invalid_rejected and then
       provider.icon_create_calls = 1,
       "Named-icon lookup must preserve exact opaque identity and reject path-like names before factory admission.");

    button := Guiyom.Widget.Image_Button.create_from_icon_name
      ("geany-build", 24, factory);
    widget := Guiyom.Widget.Widget_Access(button);
    widget.arrange ((x => 0, y => 0, width => 48, height => 50));
    widget.draw (batch);
    command := first_image_command (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.action = Guiyom.Render_Commands.Draw_Image and then
       provider.icon_create_calls = 2,
       "Arbitrary non-standard icon names must resolve exactly and preserve original asset colors.");
    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;

    root := Guiyom.Widget.Tester.create_root_endpoint_probe (theme => light);
    Guiyom.Widget.bind_image_resource_factory (root.all, factory);
    button := Guiyom.Widget.Image_Button.create_from_icon_name
      ("list-add-symbolic", 24);
    widget := Guiyom.Widget.Widget_Access(button);
    root.add_child (widget);
    attached := True;
    widget.arrange ((x => 0, y => 0, width => 48, height => 50));

    widget.draw (batch);
    command := first_image_command (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.action = Guiyom.Render_Commands.Draw_SVG and then
       command.svg_foreground = light.palette.control_fg(Guiyom.Theme.Normal) and then
       provider.icon_create_calls = 3,
       "Symbolic named-icon metadata must resolve the normal Theme foreground without resource reload.");
    Guiyom.Render_Commands.clear (batch);

    button.on_button_press (press'access);
    widget.draw (batch);
    command := first_image_command (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.svg_foreground = light.palette.control_fg(Guiyom.Theme.Pressed) and then
       provider.icon_create_calls = 3,
       "Pressed symbolic named icons must change only the resolved foreground snapshot.");
    Guiyom.Render_Commands.clear (batch);
    button.on_button_release (release'access);

    button.set_enabled (False);
    widget.draw (batch);
    command := first_image_command (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.svg_foreground = light.palette.control_fg(Guiyom.Theme.Disabled) and then
       count_action (batch, Guiyom.Render_Commands.Rect) = 0 and then
       provider.icon_create_calls = 3,
       "Disabled symbolic named icons must use the disabled foreground without the legacy full-color mask.");
    Guiyom.Render_Commands.clear (batch);

    button.set_enabled (True);
    Guiyom.Widget.Tester.set_root_theme_for_test (root, dark);
    widget.draw (batch);
    command := first_image_command (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       command.svg_foreground = dark.palette.control_fg(Guiyom.Theme.Normal) and then
       provider.icon_create_calls = 3,
       "Light-to-Dark Theme mutation must repaint symbolic icons without re-resolving the named resource.");
    Guiyom.Render_Commands.clear (batch);

    Guiyom.Widget.destroy (root);
    root := null;
    button := null;
    widget := null;
    attached := False;

    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 0,
       "Named-icon lifecycle must release all resource/provider ownership.");
  exception
    when others =>
      begin
        Guiyom.Render_Commands.clear (batch);
      exception
        when others => null;
      end;

      if root /= null then
        begin
          Guiyom.Widget.destroy (root);
        exception
          when others => null;
        end;
        root := null;
        button := null;
      elsif button /= null and then not attached then
        begin
          Guiyom.Widget.Image_Button.destroy (button);
        exception
          when others => null;
        end;
      end if;
      raise;
  end test_named_icon_identity_and_color_mode;

  procedure test_content_extent_admission
    (reporter : in out Clair.Test.Reporter.Context)
  is
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    zero_rejected : Boolean := False;
    over_rejected : Boolean := False;
  begin
    begin
      button := Guiyom.Widget.Image_Button.create ("unbound.svg", 0);
    exception
      when Constraint_Error => zero_rejected := True;
    end;
    if button /= null then
      Guiyom.Widget.Image_Button.destroy (button);
    end if;

    begin
      button := Guiyom.Widget.Image_Button.create
        ("unbound.svg", Guiyom.Widget.Image_Button.MAX_CONTENT_EXTENT + 1);
    exception
      when Constraint_Error => over_rejected := True;
    end;
    if button /= null then
      Guiyom.Widget.Image_Button.destroy (button);
    end if;

    Clair.Test.Assertions.assert_true
      (reporter, zero_rejected and then over_rejected,
       "Image_Button content extent must be admitted only in the frozen 1..512 range.");
  exception
    when others =>
      if button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_content_extent_admission;

  procedure test_resource_kinds_and_batch_ownership
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Fake_Image_Provider;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    raster : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    svg    : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    raster_widget : Guiyom.Widget.Widget_Access := null;
    svg_widget    : Guiyom.Widget.Widget_Access := null;
    image_child   : Guiyom.Widget.Widget_Access := null;
    raster_batch  : Guiyom.Render_Commands.Batch;
    svg_batch     : Guiyom.Render_Commands.Batch;
    raster_measure : Guiyom.Measure_Result;
    svg_measure    : Guiyom.Measure_Result;
  begin
    fake_native_release_count := 0;
    if factory = null then
      raise Program_Error with "Image_Button fake image factory unavailable";
    end if;

    raster := Guiyom.Widget.Image_Button.create ("opaque.png", 24, factory);
    svg    := Guiyom.Widget.Image_Button.create ("vector.svg", 24, factory);
    raster_widget := Guiyom.Widget.Widget_Access(raster);
    svg_widget    := Guiyom.Widget.Widget_Access(svg);

    raster_widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    svg_widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    raster_measure := raster_widget.get_measure_result;
    svg_measure    := svg_widget.get_measure_result;
    raster_widget.arrange ((x => 0, y => 0, width => 40, height => 42));
    svg_widget.arrange ((x => 0, y => 0, width => 40, height => 42));

    raster_widget.draw (raster_batch);
    svg_widget.draw (svg_batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       raster_measure = svg_measure and then
       raster_measure.preferred = (width => 40, height => 42),
       "Raster and SVG Image_Button resources must share identical logical geometry independent of intrinsic source dimensions.");
    Clair.Test.Assertions.assert_true
      (reporter,
       count_action (raster_batch, Guiyom.Render_Commands.Draw_Image) = 1 and then
       count_action (raster_batch, Guiyom.Render_Commands.Draw_SVG) = 0 and then
       count_action (svg_batch, Guiyom.Render_Commands.Draw_Image) = 0 and then
       count_action (svg_batch, Guiyom.Render_Commands.Draw_SVG) = 1 and then
       Guiyom.Render_Resources.length (raster_batch.image_resources) = 1 and then
       Guiyom.Render_Resources.length (svg_batch.image_resources) = 1,
       "Raster and SVG Image_Button draw must preserve exact resource kind and one batch side-list token.");
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.create_calls = 2 and then provider.references = 2,
       "Two live Image_Buttons must hold exactly two resource-level Provider references after staging pins retire.");

    image_child := Guiyom.Widget.Tester.retain_child_for_test (raster_widget.all, 1);
    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Widget.Image.Tester.resource_reference_count_for_test
         (Guiyom.Widget.Image.Object'class(image_child.all)),
       2,
       "Raster Image_Button draw must add exactly one independent batch token.");
    Guiyom.Widget.release_live (image_child);
    image_child := null;

    Guiyom.Widget.Image_Button.destroy (raster);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 2 and then fake_native_release_count = 0,
       "Raster batch ownership must keep its exact Provider/native resource alive after Widget destruction.");
    Guiyom.Render_Commands.clear (raster_batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 1 and then fake_native_release_count = 1,
       "Clearing the final raster batch token must release exactly one native/provider owner.");

    Guiyom.Widget.Image_Button.destroy (svg);
    Clair.Test.Assertions.assert_equal_natural
      (reporter, provider.references, 1,
       "SVG batch token must independently retain its Provider after Widget destruction.");
    Guiyom.Render_Commands.clear (svg_batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider.references = 0 and then fake_native_release_count = 2,
       "Final SVG batch cleanup must return all fake image ownership to baseline.");
  exception
    when others =>
      if image_child /= null then
        Guiyom.Widget.release_live (image_child);
      end if;
      begin Guiyom.Render_Commands.clear (raster_batch); exception when others => null; end;
      begin Guiyom.Render_Commands.clear (svg_batch); exception when others => null; end;
      if raster /= null then Guiyom.Widget.Image_Button.destroy (raster); end if;
      if svg /= null then Guiyom.Widget.Image_Button.destroy (svg); end if;
      raise;
  end test_resource_kinds_and_batch_ownership;

  procedure test_scale_theme_and_extreme_geometry
    (reporter : in out Clair.Test.Reporter.Context)
  is
    small_button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    large_button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget       : Guiyom.Widget.Widget_Access := null;
    small_measure : Guiyom.Measure_Result;
    large_measure : Guiyom.Measure_Result;
    batch : Guiyom.Render_Commands.Batch;
    front : Guiyom.Render_Commands.Command;
    previous_fill : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    light_fill    : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    dark_fill     : Guiyom.Color_RGBA := Guiyom.COLOR_TRANSPARENT;
    scales : constant array (Positive range 1 .. 5) of Guiyom.Rational_Scale :=
      [(1, 1), (5, 4), (3, 2), (7, 4), (2, 1)];
  begin
    small_button := Guiyom.Widget.Image_Button.create ("unbound.svg", 1);
    widget := Guiyom.Widget.Widget_Access(small_button);
    widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    small_measure := widget.get_measure_result;
    Guiyom.Widget.Image_Button.destroy (small_button);
    widget := null;

    large_button := Guiyom.Widget.Image_Button.create
      ("unbound.svg", Guiyom.Widget.Image_Button.MAX_CONTENT_EXTENT);
    widget := Guiyom.Widget.Widget_Access(large_button);
    widget.measure
      ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
        vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
    large_measure := widget.get_measure_result;
    Clair.Test.Assertions.assert_true
      (reporter,
       small_measure.preferred = (width => 32, height => 34) and then
       large_measure.preferred = (width => 732, height => 734),
       "Image_Button extent boundaries 1 and 512 must have deterministic checked preferred geometry.");

    widget.arrange
      ((x => 0, y => 0, width => Guiyom.Coord'last, height => Guiyom.Coord'last));
    widget.draw (batch);
    front := nth_round_rect (batch, 2);
    Clair.Test.Assertions.assert_true
      (reporter,
       front.rrw = front.rrh and then front.rrw > 0 and then
       front.rr_radius = front.rrw / 2,
       "Extreme Image_Button allocation must remain a checked true circle without coordinate overflow.");
    Guiyom.Render_Commands.clear (batch);
    Guiyom.Widget.Image_Button.destroy (large_button);
    widget := null;

    for scale of scales loop
      for small in Boolean loop
      declare
        scale_set : constant Guiyom.Scale_Set :=
          (display_scale => scale, text_scale_factor => Guiyom.UNIT_SCALE,
           font_scale => scale);
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe (scales => scale_set);
        button : constant Guiyom.Widget.Image_Button.Image_Button_Access :=
          Guiyom.Widget.Image_Button.create ("unbound.svg", (if small then 1 else 24));
        button_widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(button);
        result : Guiyom.Measure_Result;
      begin
        root.add_child (button_widget);
        button_widget.measure
          ((horizontal => (minimum => 0, maximum => Guiyom.unbounded_limit),
            vertical   => (minimum => 0, maximum => Guiyom.unbounded_limit)));
        result := button_widget.get_measure_result;
        if result.preferred /=
          (if small then (width => 32, height => 34)
           else (width => 40, height => 42))
        then
          raise Program_Error with "canonical Image_Button geometry changed with Surface scale";
        end if;
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          if root /= null then Guiyom.Widget.destroy (root); end if;
          raise;
      end;
      end loop;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, True,
       "Image_Button canonical logical geometry must remain stable at 100/125/150/175/200 percent Surface scales.");

    for dark in Boolean loop
      declare
        root : Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Tester.create_root_endpoint_probe
            (theme => (if dark then Guiyom.Theme.Guiyom.dark else Guiyom.Theme.Guiyom.light));
        button : constant Guiyom.Widget.Image_Button.Image_Button_Access :=
          Guiyom.Widget.Image_Button.create ("unbound.svg", 24);
        button_widget : constant Guiyom.Widget.Widget_Access :=
          Guiyom.Widget.Widget_Access(button);
      begin
        root.add_child (button_widget);
        button_widget.arrange ((x => 0, y => 0, width => 48, height => 50));
        button_widget.draw (batch);
        front := nth_round_rect (batch, 2);
        if dark then dark_fill := front.rr_fill_color; else light_fill := front.rr_fill_color; end if;
        if previous_fill /= Guiyom.COLOR_TRANSPARENT and then
           previous_fill = front.rr_fill_color
        then
          raise Program_Error with "Light/Dark Image_Button chrome unexpectedly identical";
        end if;
        previous_fill := front.rr_fill_color;
        Guiyom.Render_Commands.clear (batch);
        Guiyom.Widget.destroy (root);
      exception
        when others =>
          begin Guiyom.Render_Commands.clear (batch); exception when others => null; end;
          if root /= null then Guiyom.Widget.destroy (root); end if;
          raise;
      end;
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, light_fill /= dark_fill,
       "Image_Button must consume distinct Light/Dark Theme chrome without a private palette.");
  exception
    when others =>
      begin Guiyom.Render_Commands.clear (batch); exception when others => null; end;
      if small_button /= null then Guiyom.Widget.Image_Button.destroy (small_button); end if;
      if large_button /= null then Guiyom.Widget.Image_Button.destroy (large_button); end if;
      raise;
  end test_scale_theme_and_extreme_geometry;

  procedure test_hot_path_and_long_run
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Fake_Image_Provider;
    provider_ref : constant Guiyom.Graphics_Provider.Provider_Access :=
      provider'unchecked_access;
    factory : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider (provider_ref);
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch  : Guiyom.Render_Commands.Batch;
    expected_commands : Natural := 0;
    click_count : aliased Natural := 0;
    press : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Press, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    release : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Mouse_Button_Release, button => (x => 0, y => 0, which => Guiyom.Events.Left, others => <>), others => <>);
    type Button_Array is array (Positive range <>) of
      Guiyom.Widget.Image_Button.Image_Button_Access;
    dormant : Button_Array (1 .. 2_048) := [others => null];
  begin
    fake_native_release_count := 0;
    button := Guiyom.Widget.Image_Button.create ("hot.png", 24, factory);
    widget := Guiyom.Widget.Widget_Access(button);
    widget.arrange ((x => 0, y => 0, width => 40, height => 42));

    for i in 1 .. 10_000 loop
      widget.draw (batch);
      if i = 1 then
        expected_commands := Natural(batch.commands.length);
      elsif Natural(batch.commands.length) /= expected_commands then
        raise Program_Error with "Image_Button draw command count changed across hot-path iterations";
      end if;
      if Guiyom.Render_Resources.length (batch.image_resources) /= 1 or else
         provider.create_calls /= 1 or else provider.references /= 1
      then
        raise Program_Error with "Image_Button draw performed resource/provider churn";
      end if;
      Guiyom.Render_Commands.clear (batch);
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter,
       expected_commands = 10 and then
       provider.create_calls = 1 and then provider.references = 1 and then
       fake_native_release_count = 0,
       "10,000 Image_Button draws must keep constant bounded commands and perform no file/factory/Provider recreation.");

    button.set_click_handler (record_click'access, click_count'address);
    for i in 1 .. 100_000 loop
      button.on_button_press (press'access);
      button.on_button_release (release'access);
    end loop;
    Clair.Test.Assertions.assert_equal_natural
      (reporter, click_count, 100_000,
       "100,000 Image_Button activations must remain deterministic without retained transient state.");

    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;
    Clair.Test.Assertions.assert_true
      (reporter, provider.references = 0 and then fake_native_release_count = 1,
       "Long-run Image_Button destruction must return resource/provider ownership to baseline.");

    for i in dormant'range loop
      dormant(i) := Guiyom.Widget.Image_Button.create ("dormant.svg", 1);
    end loop;
    for i in reverse dormant'range loop
      Guiyom.Widget.Image_Button.destroy (dormant(i));
    end loop;
    Clair.Test.Assertions.assert_true
      (reporter, True,
       "2,048 dormant Image_Buttons must create/destroy without a registry, worker, Provider, or pending-resource accumulation.");
  exception
    when others =>
      begin Guiyom.Render_Commands.clear (batch); exception when others => null; end;
      if button /= null then Guiyom.Widget.Image_Button.destroy (button); end if;
      for i in dormant'range loop
        if dormant(i) /= null then
          begin Guiyom.Widget.Image_Button.destroy (dormant(i)); exception when others => null; end;
        end if;
      end loop;
      raise;
  end test_hot_path_and_long_run;

  procedure test_real_skia_repeated_transfer_cleanup
    (reporter : in out Clair.Test.Reporter.Context)
  is
    png_path : constant String := "build/tmp/image-button-real-skia.png";
    png_bytes : constant Ada.Streams.Stream_Element_Array (1 .. 70) :=
      [16#89#, 16#50#, 16#4E#, 16#47#, 16#0D#, 16#0A#, 16#1A#, 16#0A#,
       16#00#, 16#00#, 16#00#, 16#0D#, 16#49#, 16#48#, 16#44#, 16#52#,
       16#00#, 16#00#, 16#00#, 16#01#, 16#00#, 16#00#, 16#00#, 16#01#,
       16#08#, 16#06#, 16#00#, 16#00#, 16#00#, 16#1F#, 16#15#, 16#C4#,
       16#89#, 16#00#, 16#00#, 16#00#, 16#0D#, 16#49#, 16#44#, 16#41#,
       16#54#, 16#08#, 16#D7#, 16#63#, 16#F8#, 16#CF#, 16#C0#, 16#F0#,
       16#1F#, 16#00#, 16#05#, 16#00#, 16#01#, 16#FF#, 16#89#, 16#99#,
       16#3D#, 16#1D#, 16#00#, 16#00#, 16#00#, 16#00#, 16#49#, 16#45#,
       16#4E#, 16#44#, 16#AE#, 16#42#, 16#60#, 16#82#];
    owner    : Guiyom.Graphics.Skia.Provider_Owner;
    provider : Guiyom.Graphics_Provider.Provider_Access := null;
    factory  : Guiyom.Image_Resource_Factory.Factory_Access := null;
    status   : Clair.Status.Code := Clair.Status.OK;
    owner_created : Boolean := False;
    acquired      : Boolean := False;

    procedure remove_png is
    begin
      if Ada.Directories.Exists (png_path) then
        Ada.Directories.Delete_File (png_path);
      end if;
    exception
      when others => null;
    end remove_png;

    procedure write_png is
      file : Ada.Streams.Stream_IO.File_Type;
    begin
      remove_png;
      Ada.Streams.Stream_IO.Create
        (file, Ada.Streams.Stream_IO.Out_File, png_path);
      Ada.Streams.Stream_IO.Write (file, png_bytes);
      Ada.Streams.Stream_IO.Close (file);
    exception
      when others =>
        if Ada.Streams.Stream_IO.Is_Open (file) then
          Ada.Streams.Stream_IO.Close (file);
        end if;
        remove_png;
        raise;
    end write_png;

    procedure exercise_one
      (path : String;
       expected_action : Guiyom.Render_Commands.Action)
    is
      button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
      widget : Guiyom.Widget.Widget_Access := null;
      batch  : Guiyom.Render_Commands.Batch;
    begin
      button := Guiyom.Widget.Image_Button.create (path, 24, factory);
      widget := Guiyom.Widget.Widget_Access(button);
      widget.arrange ((x => 0, y => 0, width => 40, height => 42));
      widget.draw (batch);
      if count_action (batch, expected_action) /= 1 or else
         Guiyom.Render_Resources.length (batch.image_resources) /= 1 or else
         Guiyom.Graphics.Skia.Tester.get_reference_count (owner) /= 2
      then
        raise Program_Error with
          "real Skia Image_Button transfer did not retain exactly one resource Provider owner";
      end if;

      Guiyom.Widget.Image_Button.destroy (button);
      widget := null;
      if Guiyom.Graphics.Skia.Tester.get_reference_count (owner) /= 2 then
        raise Program_Error with
          "real Skia batch did not retain resource after Image_Button destruction";
      end if;

      Guiyom.Render_Commands.clear (batch);
      if Guiyom.Graphics.Skia.Tester.get_reference_count (owner) /= 1 then
        raise Program_Error with
          "real Skia final batch release did not return Provider ownership to baseline";
      end if;
    exception
      when others =>
        begin Guiyom.Render_Commands.clear (batch); exception when others => null; end;
        if button /= null then
          begin Guiyom.Widget.Image_Button.destroy (button); exception when others => null; end;
        end if;
        raise;
    end exercise_one;
  begin
    write_png;
    status := Guiyom.Graphics.Skia.create_provider (owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "real Skia Image_Button Provider creation failed";
    end if;
    owner_created := True;
    provider := Guiyom.Graphics.Skia.get_provider (owner);
    status := provider.acquire;
    if status /= Clair.Status.OK then
      raise Program_Error with "real Skia Image_Button Provider acquire failed";
    end if;
    acquired := True;
    factory := Guiyom.Image_Resource_Factory.from_provider (provider);
    if factory = null then
      raise Program_Error with "real Skia Image_Button image factory unavailable";
    end if;

    for cycle in 1 .. 256 loop
      exercise_one (png_path, Guiyom.Render_Commands.Draw_Image);
      exercise_one ("assets/guiyom-logo.svg", Guiyom.Render_Commands.Draw_SVG);
    end loop;

    Clair.Test.Assertions.assert_equal_natural
      (reporter,
       Guiyom.Graphics.Skia.Tester.get_reference_count (owner),
       1,
       "256 real Skia PNG/SVG Image_Button transfer cycles must retain no resource/provider growth.");

    status := provider.release;
    if status /= Clair.Status.OK then
      raise Program_Error with "real Skia Image_Button Provider release failed";
    end if;
    acquired := False;
    status := Guiyom.Graphics.Skia.destroy_provider (owner);
    if status /= Clair.Status.OK then
      raise Program_Error with "real Skia Image_Button Provider destruction failed";
    end if;
    owner_created := False;
    remove_png;
  exception
    when others =>
      remove_png;
      if acquired and then provider /= null then
        status := provider.release;
      end if;
      if owner_created then
        status := Guiyom.Graphics.Skia.destroy_provider (owner);
      end if;
      raise;
  end test_real_skia_repeated_transfer_cleanup;

  procedure test_provider_replacement_and_failure_atomicity
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider_a : aliased Fake_Image_Provider;
    provider_b : aliased Fake_Image_Provider;
    factory_a : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider
        (Guiyom.Graphics_Provider.Provider_Access'(provider_a'unchecked_access));
    factory_b : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider
        (Guiyom.Graphics_Provider.Provider_Access'(provider_b'unchecked_access));
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    batch  : Guiyom.Render_Commands.Batch;
    failure_seen : Boolean := False;
  begin
    fake_native_release_count := 0;
    button := Guiyom.Widget.Image_Button.create ("replace.png", 24, factory_a);
    widget := Guiyom.Widget.Widget_Access(button);

    provider_b.next_result := Guiyom.Image_Resource_Factory.Asset_Invalid;
    begin
      Guiyom.Widget.bind_image_resource_factory (widget.all, factory_b);
    exception
      when Guiyom.Widget.Image.Image_Load_Error => failure_seen := True;
    end;
    widget.arrange ((x => 0, y => 0, width => 48, height => 50));
    widget.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter,
       failure_seen and then
       count_action (batch, Guiyom.Render_Commands.Draw_Image) = 1 and then
       provider_a.references = 1 and then provider_b.references = 0 and then
       provider_a.create_calls = 1 and then provider_b.create_calls = 1 and then
       fake_native_release_count = 0,
       "Failed Image_Button rebind must preserve the exact active resource without reloading or releasing it.");
    Guiyom.Render_Commands.clear (batch);
    provider_b.next_result := Guiyom.Image_Resource_Factory.Load_Success;

    for i in 1 .. 2_000 loop
      Guiyom.Widget.bind_image_resource_factory
        (widget.all, (if i mod 2 = 1 then factory_b else factory_a));
      if provider_a.references + provider_b.references /= 1 then
        raise Program_Error with "Image_Button provider replacement leaked or lost active ownership";
      end if;
    end loop;
    Guiyom.Widget.bind_image_resource_factory (widget.all, null);
    Clair.Test.Assertions.assert_true
      (reporter,
       provider_a.references = 0 and then provider_b.references = 0 and then
       fake_native_release_count + 1 = provider_a.create_calls + provider_b.create_calls,
       "2,000 Image_Button provider replacements plus final unbind must release every successfully published native/provider candidate exactly once.");

    Guiyom.Widget.Image_Button.destroy (button);
    widget := null;
  exception
    when others =>
      begin Guiyom.Render_Commands.clear (batch); exception when others => null; end;
      if button /= null then Guiyom.Widget.Image_Button.destroy (button); end if;
      raise;
  end test_provider_replacement_and_failure_atomicity;

  procedure test_compact_sizes_and_constraints
    (reporter : in out Clair.Test.Reporter.Context)
  is
    extents : constant array (Positive range <>) of Guiyom.Extent :=
      [1, 8, 16, 24, 32, 64];
    diameters : constant array (Positive range <>) of Guiyom.Extent :=
      [32, 32, 32, 40, 48, 92];
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    image : Guiyom.Widget.Widget_Access := null;
    measured : Guiyom.Measure_Result;
  begin
    for i in extents'range loop
      button := Guiyom.Widget.Image_Button.create ("unbound.svg", extents(i));
      widget := Guiyom.Widget.Widget_Access(button);
      widget.measure
        ((horizontal => (0, Guiyom.unbounded_limit),
          vertical   => (0, Guiyom.unbounded_limit)));
      measured := widget.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter,
         measured.preferred =
           (width => diameters(i), height => diameters(i) + 2),
         "Semantic padding, desktop minimum and containment independently bound the front.");
      widget.arrange
        ((0, 0, Guiyom.Coord(diameters(i)),
          Guiyom.Coord(diameters(i) + 2)));
      image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
      Clair.Test.Assertions.assert_true
        (reporter, image.get_geometry.width = Guiyom.Coord(extents(i)),
         "Preferred allocation must preserve the requested image extent.");
      Guiyom.Widget.release_live (image);
      image := null;

      widget.measure
        ((horizontal => (0, Guiyom.finite_limit (20)),
          vertical   => (0, Guiyom.finite_limit (10))));
      measured := widget.get_measure_result;
      Clair.Test.Assertions.assert_true
        (reporter, measured.preferred = (20, 10),
         "Parent constraints remain final measurement authority.");
      widget.arrange ((0, 0, 20, 10));
      image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
      Clair.Test.Assertions.assert_true
        (reporter, image.get_geometry.width = 0,
         "A forced allocation may exhaust padding without underflow.");
      Guiyom.Widget.release_live (image);
      image := null;
      Guiyom.Widget.Image_Button.destroy (button);
      widget := null;
    end loop;
  exception
    when others =>
      if image /= null then
        Guiyom.Widget.release_live (image);
      end if;
      if button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_compact_sizes_and_constraints;

  procedure test_integer_centered_containment
    (reporter : in out Clair.Test.Reporter.Context)
  is
    definition : Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    root : Guiyom.Widget.Widget_Access := null;
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    image : Guiyom.Widget.Widget_Access := null;
    geometry : Guiyom.Rect;
    measured : Guiyom.Measure_Result;
    extents : constant array (Positive range <>) of Guiyom.Extent :=
      [1, 2, 3, 16, 24, 57, 58, 512];

    procedure check_corners
      (diameter : Guiyom.Coord; face_x : Guiyom.Coord)
    is
      d : constant Long_Long_Integer := Long_Long_Integer(diameter);
      left : constant Long_Long_Integer :=
        2 * Long_Long_Integer(geometry.x - face_x) - d;
      top : constant Long_Long_Integer :=
        2 * Long_Long_Integer(geometry.y) - d;
      right : constant Long_Long_Integer :=
        left + 2 * Long_Long_Integer(geometry.width);
      bottom : constant Long_Long_Integer :=
        top + 2 * Long_Long_Integer(geometry.height);
      x_distance : constant Long_Long_Integer :=
        Long_Long_Integer'max (abs left, abs right);
      y_distance : constant Long_Long_Integer :=
        Long_Long_Integer'max (abs top, abs bottom);
    begin
      Clair.Test.Assertions.assert_true
        (reporter,
         geometry.width = 0 or else
           x_distance * x_distance + y_distance * y_distance <= d * d,
         "Every opaque viewport corner must remain inside the circle.");
    end check_corners;
  begin
    definition.metrics.image_button_padding := 0;
    definition.metrics.image_button_minimum_diameter := 0;
    definition.metrics.control_relief_extent := 0;
    root := Guiyom.Widget.Tester.create_root_endpoint_probe
      (theme => definition);

    for policy in 1 .. 3 loop
      definition.metrics.image_button_padding :=
        (if policy = 2 then 8 else 0);
      definition.metrics.image_button_minimum_diameter :=
        (case policy is when 1 => 0, when 2 => 32, when others => 33);
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      for extent in Guiyom.Extent range
        1 .. Guiyom.Widget.Image_Button.MAX_CONTENT_EXTENT
      loop
        button := Guiyom.Widget.Image_Button.create ("unbound.svg", extent);
        widget := Guiyom.Widget.Widget_Access(button);
        root.add_child (widget);
        widget.measure
          ((horizontal => (0, Guiyom.unbounded_limit),
            vertical   => (0, Guiyom.unbounded_limit)));
        measured := widget.get_measure_result;
        widget.arrange
          ((0, 0, Guiyom.Coord(measured.preferred.width),
            Guiyom.Coord(measured.preferred.height)));
        image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
        geometry := image.get_geometry;
        Clair.Test.Assertions.assert_true
          (reporter,
           geometry.width = extent and then
           measured.preferred.width >=
             definition.metrics.image_button_minimum_diameter and then
           geometry.x >= definition.metrics.image_button_padding and then
           Guiyom.Coord(measured.preferred.width) -
             geometry.x - geometry.width >=
               definition.metrics.image_button_padding,
           "All admitted extents preserve content, minimum and axis padding.");
        check_corners (Guiyom.Coord(measured.preferred.width), 0);
        Guiyom.Widget.release_live (image);
        image := null;
        Guiyom.Widget.Image_Button.destroy (button);
        widget := null;
      end loop;
    end loop;
    definition.metrics.image_button_padding := 0;
    definition.metrics.image_button_minimum_diameter := 0;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);

    for extent of extents loop
      button := Guiyom.Widget.Image_Button.create ("unbound.svg", extent);
      widget := Guiyom.Widget.Widget_Access(button);
      root.add_child (widget);
      image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
      for diameter in Guiyom.Coord range 0 .. 800 loop
        -- Seven surplus units force floor-centered asymmetric allocation.
        widget.arrange ((0, 0, diameter + 7, diameter));
        geometry := image.get_geometry;
        Clair.Test.Assertions.assert_true
          (reporter,
           geometry.width <= extent and then
           geometry.width = geometry.height,
           "Constrained or surplus allocation never enlarges the viewport.");
        check_corners (diameter, 3);
      end loop;
      Guiyom.Widget.release_live (image);
      image := null;
      Guiyom.Widget.Image_Button.destroy (button);
      widget := null;
    end loop;
    Guiyom.Widget.destroy (root);
  exception
    when others =>
      if image /= null then
        Guiyom.Widget.release_live (image);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      elsif button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_integer_centered_containment;

  procedure test_padding_theme_and_extreme_bounds
    (reporter : in out Clair.Test.Reporter.Context)
  is
    provider : aliased Fake_Image_Provider;
    factory : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider
        (Guiyom.Graphics_Provider.Provider_Access'
           (provider'unchecked_access));
    definition : Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    root : Guiyom.Widget.Widget_Access := null;
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    widget : Guiyom.Widget.Widget_Access := null;
    image : Guiyom.Widget.Widget_Access := null;
    measured : Guiyom.Measure_Result;
    batch : Guiyom.Render_Commands.Batch;
    command : Guiyom.Render_Commands.Command;
  begin
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    Guiyom.Widget.bind_image_resource_factory (root.all, factory);
    button := Guiyom.Widget.Image_Button.create_from_icon_name
      ("geany-build", 24);
    widget := Guiyom.Widget.Widget_Access(button);
    root.add_child (widget);
    image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);

    definition.metrics.image_button_padding := 9;
    for swapped in Boolean loop
      definition.metrics.control_padding_horizontal :=
        (if swapped then 19 else 3);
      definition.metrics.control_padding_vertical :=
        (if swapped then 3 else 19);
      definition.metrics.control_relief_extent := 5;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      widget.measure
        ((horizontal => (0, Guiyom.unbounded_limit),
          vertical   => (0, Guiyom.unbounded_limit)));
      measured := widget.get_measure_result;
      widget.arrange ((0, 0, 42, 47));
      widget.draw (batch);
      command := first_image_command (batch);
      Clair.Test.Assertions.assert_true
        (reporter,
         measured.preferred = (42, 47) and then
         image.get_geometry = (9, 9, 24, 24) and then
         command.action = Guiyom.Render_Commands.Draw_Image and then
         provider.icon_create_calls = 1,
         "Generic padding cannot change semantic Image_Button geometry or reload content.");
      Guiyom.Render_Commands.clear (batch);
    end loop;

    definition.metrics.image_button_padding := 4;
    definition.metrics.image_button_minimum_diameter := 33;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    widget.measure
      ((horizontal => (0, Guiyom.unbounded_limit),
        vertical   => (0, Guiyom.unbounded_limit)));
    measured := widget.get_measure_result;
    widget.arrange ((0, 0, 36, 41));
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred = (36, 41) and then
       image.get_geometry = (6, 6, 24, 24),
       "Semantic padding mutation keeps containment and parity independent.");

    definition.metrics.image_button_minimum_diameter := 80;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    widget.measure
      ((horizontal => (0, Guiyom.unbounded_limit),
        vertical   => (0, Guiyom.unbounded_limit)));
    measured := widget.get_measure_result;
    widget.arrange ((0, 0, 80, 85));
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred = (80, 85) and then
       image.get_geometry = (28, 28, 24, 24) and then
       provider.icon_create_calls = 1,
       "Minimum-front mutation grows chrome without scaling or reloading content.");
    widget.measure
      ((horizontal => (0, Guiyom.finite_limit (20)),
        vertical   => (0, Guiyom.finite_limit (10))));
    measured := widget.get_measure_result;
    widget.arrange ((0, 0, 20, 10));
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred = (20, 10) and then image.get_geometry.width = 0,
       "A themed minimum never overrides forced parent constraints.");

    definition.metrics.image_button_minimum_diameter := Guiyom.Extent'last;
    definition.metrics.control_relief_extent := 0;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    widget.measure
      ((horizontal => (0, Guiyom.unbounded_limit),
        vertical   => (0, Guiyom.unbounded_limit)));
    measured := widget.get_measure_result;
    widget.arrange
      ((0, 0, Guiyom.Coord'last, Guiyom.Coord'last));
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred = (Guiyom.Extent'last, Guiyom.Extent'last) and then
       image.get_geometry.width = 24,
       "Maximum intrinsic minimum remains representable without content enlargement.");

    definition.metrics.image_button_padding := Guiyom.Extent'last;
    definition.metrics.control_relief_extent := Guiyom.Extent'last;
    Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
    widget.measure
      ((horizontal => (0, Guiyom.unbounded_limit),
        vertical   => (0, Guiyom.unbounded_limit)));
    measured := widget.get_measure_result;
    widget.arrange
      ((0, 0, Guiyom.Coord'last, Guiyom.Coord'last));
    Clair.Test.Assertions.assert_true
      (reporter,
       measured.preferred = (Guiyom.Extent'last, Guiyom.Extent'last)
         and then image.get_geometry.width = 0 and then
       provider.icon_create_calls = 1,
       "Extreme Theme aggregates saturate without wrap or resource churn.");
    Guiyom.Widget.release_live (image);
    image := null;
    Guiyom.Widget.destroy (root);
    button := null;
    Clair.Test.Assertions.assert_true
      (reporter, provider.references = 0,
       "Theme geometry changes retain no additional image ownership.");
  exception
    when others =>
      Guiyom.Render_Commands.clear (batch);
      if image /= null then
        Guiyom.Widget.release_live (image);
      end if;
      if root /= null then
        Guiyom.Widget.destroy (root);
      elsif button /= null then
        Guiyom.Widget.Image_Button.destroy (button);
      end if;
      raise;
  end test_padding_theme_and_extreme_bounds;

  procedure test_prepared_scalar_candidate
    (reporter : in out Clair.Test.Reporter.Context)
  is
    package Prepared renames Guiyom.Widget.Image_Button.Prepared;
    use type Prepared.Candidate_Access;
    provider_a, provider_b : aliased Fake_Image_Provider;
    factory_a : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider
        (Guiyom.Graphics_Provider.Provider_Access'(provider_a'unchecked_access));
    factory_b : constant Guiyom.Image_Resource_Factory.Factory_Access :=
      Guiyom.Image_Resource_Factory.from_provider
        (Guiyom.Graphics_Provider.Provider_Access'(provider_b'unchecked_access));
    root, image, widget, replacement : Guiyom.Widget.Widget_Access := null;
    button : Guiyom.Widget.Image_Button.Image_Button_Access := null;
    item : Prepared.Candidate_Access := null;
    token : Guiyom.Widget.Lock_Token;
    locked, settlement_attempted, cleanup_attempted : Boolean := False;
    boundary_uncertain : Boolean := False;
    cleanup_completed : Boolean := False;
    batch : Guiyom.Render_Commands.Batch;
    definition : Guiyom.Theme.Definition := Guiyom.Theme.Guiyom.light;
    constraints : Guiyom.Measure_Constraints :=
      (horizontal => (0, Guiyom.unbounded_limit),
       vertical => (0, Guiyom.unbounded_limit));
    allocation : Guiyom.Rect := (0, 0, 48, 50);
    expected, expected_image_measurement : Guiyom.Measure_Result;
    expected_image : Guiyom.Rect;
    refs_widget, refs_image, loads, releases : Natural;

    procedure unlock is
    begin
      if locked then
        locked := False;
        boundary_uncertain := True;
        Guiyom.Widget.release (token);
        boundary_uncertain := False;
      end if;
    end unlock;

    procedure settle is
    begin
      unlock;
      if not boundary_uncertain and then item /= null and then
        not settlement_attempted
      then
        settlement_attempted := True;
        Prepared.settle (item.all);
        Prepared.dispose (item);
      end if;
    end settle;

    procedure capture (intrinsic : Boolean := False) is
    begin
      item := Prepared.create;
      settlement_attempted := False;
      root.acquire (token);
      pragma Warnings (Off, "useless assignment*");
      locked := True;
      pragma Warnings (On, "useless assignment*");
      Prepared.capture_locked
        (item.all, button, root, root, allocation, constraints, True,
         measurement_only => intrinsic);
      unlock;
      Prepared.prepare (item.all);
    end capture;

    procedure cleanup is
    begin
      if cleanup_attempted then return; end if;
      cleanup_attempted := True;
      settle;
      if boundary_uncertain or else item /= null then return; end if;
      Guiyom.Render_Commands.clear (batch);
      if replacement /= null and then replacement.get_parent = null then
        Guiyom.Widget.destroy (replacement);
      end if;
      if image /= null then
        declare
          detached : constant Boolean := image.get_parent = null;
        begin
          Guiyom.Widget.release_live (image);
          if detached then Guiyom.Widget.destroy (image); end if;
          image := null;
        end;
      end if;
      if root /= null then Guiyom.Widget.destroy (root); end if;
      button := null;
      widget := null;
      cleanup_completed := True;
    end cleanup;
  begin
    fake_native_release_count := 0;
    root := Guiyom.Widget.Tester.create_root_endpoint_probe;
    Guiyom.Widget.bind_image_resource_factory (root.all, factory_a);
    button := Guiyom.Widget.Image_Button.create ("prepared.png", 24);
    widget := Guiyom.Widget.Widget_Access(button);
    root.add_child (widget);
    image := Guiyom.Widget.Tester.retain_child_for_test (widget.all, 1);
    refs_widget :=
      Guiyom.Widget.Tester.active_reference_count_for_test (widget.all);
    refs_image :=
      Guiyom.Widget.Tester.active_reference_count_for_test (image.all);
    loads := provider_a.create_calls;
    releases := fake_native_release_count;

    -- Dense odd/even, zero and rectangular allocations protect circular
    -- containment parity, relief clamping and independent Theme padding.
    for variant in 0 .. 2 loop
      definition.metrics.image_button_padding := Guiyom.Extent(variant * 3);
      definition.metrics.control_relief_extent := Guiyom.Extent(variant * 2);
      Guiyom.Widget.Tester.set_root_theme_for_test (root, definition);
      for size in 0 .. 51 loop
        allocation := (3, 5, Guiyom.Coord(size), Guiyom.Coord(size + variant));
        constraints.horizontal.minimum := Guiyom.Extent(variant * 7);
        constraints.vertical.minimum := Guiyom.Extent(variant * 5);
        widget.measure (constraints);
        widget.arrange (allocation);
        expected := widget.get_measure_result;
        expected_image := image.get_geometry;
        expected_image_measurement := image.get_measure_result;
        capture;
        -- Both Form dependency stages must preserve legacy nonzero minima.
        Prepared.prepare_measurement (item.all, constraints);
        Prepared.prepare_publication (item.all, constraints);
        Prepared.set_allocation (item.all, allocation);
        root.acquire (token);
        pragma Warnings (Off, "useless assignment*");
        locked := True;
        pragma Warnings (On, "useless assignment*");
        Clair.Test.Assertions.assert_true
          (reporter, Prepared.is_current_locked (item.all) and then
           Prepared.prepared_measurement (item.all) = expected,
           "Image_Button scalar stages must match legacy nonzero minima.");
        Prepared.publish_locked (item.all);
        unlock;
        settle;
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_geometry = allocation and then
           image.get_geometry = expected_image and then
           image.get_measure_result = expected_image_measurement and then
           widget.get_measure_result = expected and then
           provider_a.create_calls = loads and then
           fake_native_release_count = releases and then
           Guiyom.Widget.Tester.active_reference_count_for_test (widget.all) =
             refs_widget and then
           Guiyom.Widget.Tester.active_reference_count_for_test (image.all) =
             refs_image,
           "Scalar publication preserves exact odd/even Image geometry, " &
           "provider ownership and both candidate retain balances.");
      end loop;
    end loop;

    -- Owner-only intrinsic mode preserves a previously nonzero presentation;
    -- no child Image candidate or resource lifetime is introduced.
    image.measure
      ((horizontal => (13, Guiyom.finite_limit(13)),
        vertical => (17, Guiyom.finite_limit(17))));
    declare
      prior_definition : constant Guiyom.Theme.Definition := definition;
      prior_button : constant Guiyom.Rect := widget.get_geometry;
      prior_image : constant Guiyom.Rect := image.get_geometry;
      prior_image_measure : constant Guiyom.Measure_Result := image.get_measure_result;
      prior_measure : Guiyom.Measure_Result;
      rejected : Boolean;
      function cached (intrinsic : Boolean) return Boolean is
        result : Boolean;
      begin
        root.acquire (token); pragma Warnings (Off, "useless assignment*");
        locked := True;
        pragma Warnings (On, "useless assignment*");
        result := Prepared.cache_current_locked
          (button, root, root, measurement_only => intrinsic);
        unlock;
        return result;
      end cached;
      procedure stage is
        before_loads : constant Natural := provider_a.create_calls;
        before_releases : constant Natural := fake_native_release_count;
        before_refs : constant Natural := provider_a.references;
      begin
        capture (True);
        for attempt in 1 .. 2 loop
          rejected := False;
          begin
            Prepared.set_allocation (item.all, allocation);
          exception
            when error : Program_Error =>
              rejected := Ada.Exceptions.Exception_Message(error) =
                "Guiyom.Image_Button.Prepared: intrinsic-only allocation";
              if not rejected then raise; end if;
          end;
          Clair.Test.Assertions.assert_true
            (reporter, rejected,
             "Intrinsic Image_Button allocation refuses before consuming the stage.");
        end loop;
        Prepared.prepare_measurement (item.all, constraints);
        Prepared.prepare_publication (item.all, constraints);
        root.acquire (token); pragma Warnings (Off, "useless assignment*");
        locked := True;
        pragma Warnings (On, "useless assignment*");
        Clair.Test.Assertions.assert_true
          (reporter, Prepared.is_current_locked(item.all),
           "Intrinsic Image_Button remains current after both allocation refusals.");
        Prepared.publish_locked (item.all);
        unlock;
        settlement_attempted := True;
        Prepared.settle (item.all);
        Prepared.settle (item.all);
        Clair.Test.Assertions.assert_true
          (reporter, Prepared.is_settled(item.all),
           "Fully settled scalar Image_Button repeats are no-ops.");
        Prepared.dispose (item);
        for repeat in 1 .. 3 loop
          Clair.Test.Assertions.assert_true
            (reporter, cached(True) and then not cached(False),
             "Intrinsic Image_Button has an exact mode-specific warm cache.");
        end loop;
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_geometry = prior_button and then
           image.get_geometry = prior_image and then
           image.get_measure_result = prior_image_measure and then
           provider_a.create_calls = before_loads and then
           fake_native_release_count = before_releases and then
           provider_a.references = before_refs and then
           Guiyom.Widget.Tester.active_reference_count_for_test(widget.all) = refs_widget and then
           Guiyom.Widget.Tester.active_reference_count_for_test(image.all) = refs_image,
           "Intrinsic publication/cache/settlement preserve both Geometries, " &
           "child measurement, Widget holds and actual provider ownership.");
      end stage;
      procedure legacy_compare is
        prepared_measure : constant Guiyom.Measure_Result := widget.get_measure_result;
      begin
        widget.measure (constraints);
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_measure_result = prepared_measure and then
           not cached(True),
           "Intrinsic scalar measurement equals real Legacy, which invalidates its cache.");
        stage;
      end legacy_compare;
    begin
      Clair.Test.Assertions.assert_true
        (reporter, prior_button.width > 0 and then prior_image.width > 0 and then
         prior_image_measure.preferred = Guiyom.Size'(13, 17) and then
         provider_a.references = 1 and then loads > 0,
         "Intrinsic checks start with live real provider ownership and nonzero Geometry.");
      constraints := (horizontal => (0, Guiyom.unbounded_limit),
                      vertical => (0, Guiyom.unbounded_limit));
      stage; legacy_compare;
      image.set_visible(False); stage; legacy_compare;
      widget.set_visible(False); stage; legacy_compare;
      widget.set_visible(True); image.set_visible(True);
      prior_measure := widget.get_measure_result;
      definition.metrics.image_button_padding :=
        definition.metrics.image_button_padding + 40;
      Guiyom.Widget.Tester.set_root_theme_for_test(root, definition);
      Clair.Test.Assertions.assert_true
        (reporter, not cached(True), "Theme change invalidates intrinsic scalar cache.");
      stage;
      Clair.Test.Assertions.assert_true
        (reporter, widget.get_measure_result.preferred.height > prior_measure.preferred.height,
         "Changed-first intrinsic Image_Button measures actual logical Theme padding.");
      legacy_compare;
      declare
        use type Interfaces.Unsigned_64;
        root_revision : constant Interfaces.Unsigned_64 :=
          Guiyom.Widget.Tester.layout_revision_for_test(root.all);
        button_revision : constant Interfaces.Unsigned_64 :=
          Guiyom.Widget.Tester.layout_revision_for_test(widget.all);
        unbounded_measure : constant Guiyom.Measure_Result := widget.get_measure_result;
      begin
        widget.measure
          ((horizontal => (20, Guiyom.finite_limit(20)),
            vertical => (30, Guiyom.finite_limit(30))));
        Clair.Test.Assertions.assert_true
          (reporter, widget.get_measure_result /= unbounded_measure and then
           widget.get_measure_result = Guiyom.Measure_Result'
             (minimum => (20, 30), preferred => (20, 30)) and then
           Guiyom.Widget.Tester.layout_revision_for_test(root.all) = root_revision and then
           Guiyom.Widget.Tester.layout_revision_for_test(widget.all) = button_revision and then
           not cached(True),
           "Real different-constraint Legacy measurement invalidates intrinsic " &
           "cache with unchanged root/owner inputs.");
        stage; legacy_compare;
      end;
      constraints := (horizontal => (20, Guiyom.finite_limit(20)),
                      vertical => (30, Guiyom.finite_limit(30)));
      stage; legacy_compare;
      -- Restore ordinary publication explicitly; a previous intrinsic cache
      -- cannot stand in for the enclosing ordinary owner's allocation.
      capture;
      Prepared.set_allocation(item.all, allocation);
      root.acquire(token); pragma Warnings (Off, "useless assignment*");
        locked := True;
        pragma Warnings (On, "useless assignment*");
      Clair.Test.Assertions.assert_true
        (reporter, Prepared.is_current_locked(item.all),
         "Intrinsic-to-ordinary Image_Button transition remains current.");
      Prepared.publish_locked(item.all); unlock; settle;
      Clair.Test.Assertions.assert_true
        (reporter, cached(False) and then not cached(True),
         "Ordinary publication replaces the intrinsic cache mode.");
      definition := prior_definition;
      Guiyom.Widget.Tester.set_root_theme_for_test(root, definition);
      constraints := (horizontal => (0, Guiyom.unbounded_limit),
                      vertical => (0, Guiyom.unbounded_limit));
    end;

    -- Membership is an exact private-child identity, not a same-tag test.
    -- Hold the detached original alive while a replacement is inspected.
    capture;
    widget.remove_child (image);
    replacement := Guiyom.Widget.Widget_Access
      (Guiyom.Widget.Image.create ("replacement.png"));
    widget.add_child (replacement);
    root.acquire (token);
    pragma Warnings (Off, "useless assignment*");
    locked := True;
    pragma Warnings (On, "useless assignment*");
    Clair.Test.Assertions.assert_true
      (reporter, not Prepared.topology_supported_locked (button) and then
       not Prepared.is_current_locked (item.all),
       "A same-type replacement Image is not the exact owned Image.");
    unlock;
    settle;
    widget.remove_child (replacement);
    Guiyom.Widget.destroy (replacement);
    widget.add_child (image);
    -- Ordinary removal/rebinding may load resources; reset the observation
    -- baseline before measuring the provider-free prepared pass.
    loads := provider_a.create_calls;
    releases := fake_native_release_count;

    allocation := (0, 0, 48, 50);
    widget.measure (constraints);
    widget.arrange (allocation);
    widget.draw (batch);
    Clair.Test.Assertions.assert_true
      (reporter, count_action (batch, Guiyom.Render_Commands.Draw_Image) = 1,
       "The retained render batch must own one real fixture image resource.");
    for epoch in 1 .. 1_000 loop
      widget.invalidate_layout;
      capture;
      Prepared.set_allocation (item.all, allocation);
      root.acquire (token);
      pragma Warnings (Off, "useless assignment*");
      locked := True;
      pragma Warnings (On, "useless assignment*");
      Prepared.publish_locked (item.all);
      unlock;
      settle;
      Clair.Test.Assertions.assert_true
        (reporter, provider_a.create_calls = loads and then
         provider_a.references = 1 and then fake_native_release_count = releases,
         "A thousand prepared Image_Button passes must not reload images " &
         "or disturb the retained batch's resource.");
    end loop;

    capture;
    Guiyom.Widget.bind_image_resource_factory (root.all, factory_b);
    root.acquire (token);
    pragma Warnings (Off, "useless assignment*");
    locked := True;
    pragma Warnings (On, "useless assignment*");
    Clair.Test.Assertions.assert_true
      (reporter, not Prepared.is_current_locked (item.all),
       "Image factory rebinding must reject an older scalar candidate.");
    unlock;
    settle;
    Clair.Test.Assertions.assert_true
      (reporter, provider_a.references = 1 and then provider_b.references = 1
       and then provider_b.create_calls = 1 and then
       fake_native_release_count = releases and then
       count_action (batch, Guiyom.Render_Commands.Draw_Image) = 1,
       "Rebind preserves the old batch's image while installing the new " &
       "provider exactly once; preparation owns no extra native image.");
    Guiyom.Render_Commands.clear (batch);
    Clair.Test.Assertions.assert_true
      (reporter, provider_a.references = 0 and then provider_b.references = 1
       and then fake_native_release_count = releases + 1,
       "Clearing the retained batch releases only its old exact image owner.");
    -- The retained actual child becomes an independent boundary through legal
    -- detach/initialize/reattach. Structural resource work is outside capture.
    boundary_uncertain := True;
    widget.remove_child(image);
    Guiyom.Widget.Tester.initialize_lock_boundary_for_test(image.all);
    widget.add_child(image);
    boundary_uncertain := False;
    declare
      before_loads : constant Natural := provider_b.create_calls;
      before_releases : constant Natural := fake_native_release_count;
      before_refs : constant Natural := provider_b.references;
      refused : Boolean := False;
    begin
      item := Prepared.create; settlement_attempted := False;
      root.acquire(token); pragma Warnings (Off, "useless assignment*");
        locked := True;
        pragma Warnings (On, "useless assignment*");
      begin
        Prepared.capture_locked(item.all, button, root, root, allocation,
          constraints, True, measurement_only => True);
      exception
        when error : Program_Error =>
          refused := Ada.Exceptions.Exception_Message(error) =
            "Guiyom.Image_Button.Prepared: Image boundary changed";
          if not refused then raise; end if;
      end;
      unlock;
      settle;
      Clair.Test.Assertions.assert_true
        (reporter, refused and then provider_b.create_calls = before_loads and then
         fake_native_release_count = before_releases and then
         provider_b.references = before_refs and then
         Guiyom.Widget.Tester.active_reference_count_for_test(widget.all) = refs_widget and then
         Guiyom.Widget.Tester.active_reference_count_for_test(image.all) = refs_image,
         "Foreign owned Image refuses before private child reads/resource work " &
         "and the partial owner capture settles its exact hold.");
    end;
    releases := fake_native_release_count;
    cleanup;
    Clair.Test.Assertions.assert_true
      (reporter, provider_b.references = 0 and then
       fake_native_release_count = releases + 1,
       "Final tree cleanup releases the replacement resource exactly once.");
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.save_occurrence (primary, failure);
        begin
          cleanup;
        exception
          when secondary : others =>
            begin
              Ada.Text_IO.put_line(Ada.Text_IO.standard_error,
                Ada.Exceptions.exception_information(primary));
              Ada.Text_IO.put_line(Ada.Text_IO.standard_error,
                Ada.Exceptions.exception_information(secondary));
            exception when others => null; end;
            GNAT.OS_Lib.OS_Exit(87);
        end;
        if not cleanup_completed or else boundary_uncertain or else item /= null then
          begin
            Ada.Text_IO.put_line(Ada.Text_IO.standard_error,
              Ada.Exceptions.exception_information(primary));
          exception when others => null; end;
          GNAT.OS_Lib.OS_Exit(87);
        end if;
        Ada.Exceptions.reraise_occurrence (primary);
      end;
  end test_prepared_scalar_candidate;

  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario
      (reporter, "Image_Button prepared scalar ownership and geometry",
       test_prepared_scalar_candidate'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button compact size and parent constraint separation",
       test_compact_sizes_and_constraints'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button integer centered opaque corner containment",
       test_integer_centered_containment'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button live Theme padding and extreme bounds",
       test_padding_theme_and_extreme_bounds'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button bounded measurement and circular geometry",
       test_measure_and_circle_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button asymmetric and tiny geometry",
       test_asymmetric_and_tiny_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button shared Button interaction and chrome",
       test_interaction_and_shared_chrome'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button exact named-icon identity and Theme foreground",
       test_named_icon_identity_and_color_mode'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button content extent admission",
       test_content_extent_admission'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button raster SVG batch and Provider ownership",
       test_resource_kinds_and_batch_ownership'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button scale Theme and extreme geometry",
       test_scale_theme_and_extreme_geometry'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button bounded hot path and long-run interaction",
       test_hot_path_and_long_run'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button real Skia PNG SVG repeated transfer cleanup",
       test_real_skia_repeated_transfer_cleanup'access);
    Clair.Test.Reporter.run_scenario
      (reporter,
       "Image_Button Provider replacement and failure atomicity",
       test_provider_replacement_and_failure_atomicity'access);
  end run;

end Tests.Image_Button;
