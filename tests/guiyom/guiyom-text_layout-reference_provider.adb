-- ============================================================================
-- guiyom-text_layout-reference_provider.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.Status;
with Clair.Unicode.UTF8;
with Guiyom.Provider_Lifecycle;
with Guiyom.Render_Resources;
with System;
with System.Storage_Elements;

package body Guiyom.Text_Layout.Reference_Provider is

  use type Clair.Status.Code;
  protected Observer_Control is
    procedure set (value : Operation_Observer);
    function get return Operation_Observer;
  private
    current : Operation_Observer := null;
  end Observer_Control;

  protected body Observer_Control is
    procedure set (value : Operation_Observer) is
    begin
      current := value;
    end set;
    function get return Operation_Observer is
    begin
      return current;
    end get;
  end Observer_Control;

  procedure set_operation_observer (observer : Operation_Observer) is
  begin
    Observer_Control.set (observer);
  end set_operation_observer;

  procedure observe (operation : Observed_Operation)
  is
    callback : constant Operation_Observer := Observer_Control.get;
  begin
    if callback /= null then
      callback.all (operation);
    end if;
  end observe;


  PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_8101#, 1);
  OTHER_PROVIDER_ID : constant Guiyom.Provider_Identity.Provider_Id :=
    Guiyom.Provider_Identity.make_provider_id (16#4755_4959_4F4D_8101#, 2);
  FONT_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4755_4959_4F4D_8201#, 1);
  TEXT_FAMILY_ID : constant Guiyom.Provider_Identity.Resource_Family_Id :=
    Guiyom.Provider_Identity.make_resource_family_id
      (16#4755_4959_4F4D_8201#, 2);

  protected type Diagnostic_Control is
    procedure reset;
    procedure set_failure (attempt : Natural; out_of_memory : Boolean);
    procedure begin_create (should_fail, out_of_memory : out Boolean);
    procedure complete_create;
    procedure complete_destroy;
    procedure set_release_failure (attempt : Natural; raise_storage : Boolean);
    procedure begin_release (should_fail : out Boolean; raise_storage : out Boolean);
    procedure set_destroy_failure
      (attempt : Natural; raise_storage : Boolean; consume_layout : Boolean);
    procedure begin_destroy
      (should_fail : out Boolean;
       raise_storage : out Boolean;
       consume_layout : out Boolean);
    procedure complete_consumed_failure;
    function snapshot (provider_references : Natural)
      return Diagnostic_Snapshot;
    function live_count return Natural;
  private
    create_attempt_count : Natural := 0;
    create_success_count : Natural := 0;
    destroy_success_count : Natural := 0;
    live_count_value : Natural := 0;
    peak_live_count : Natural := 0;
    fail_attempt : Natural := 0;
    fail_create_oom : Boolean := False;
    destroy_attempts : Natural := 0;
    predestructive_destroy_failures : Natural := 0;
    consumed_destroy_failures : Natural := 0;
    fail_destroy_attempt : Natural := 0;
    fail_destroy_storage : Boolean := False;
    fail_destroy_consumes : Boolean := False;
    release_attempt_count : Natural := 0;
    fail_release_attempt : Natural := 0;
    fail_release_storage : Boolean := False;
  end Diagnostic_Control;

  protected body Diagnostic_Control is
    procedure reset is
    begin
      create_attempt_count  := 0;
      create_success_count  := 0;
      destroy_success_count := 0;
      live_count_value      := 0;
      peak_live_count       := 0;
      fail_attempt          := 0;
      fail_create_oom        := False;
      destroy_attempts      := 0;
      predestructive_destroy_failures := 0;
      consumed_destroy_failures := 0;
      fail_destroy_attempt  := 0;
      fail_destroy_storage  := False;
      fail_destroy_consumes := False;
      release_attempt_count := 0;
      fail_release_attempt := 0;
      fail_release_storage := False;
    end reset;

    procedure set_failure (attempt : Natural; out_of_memory : Boolean) is
    begin
      fail_attempt := attempt;
      fail_create_oom := out_of_memory;
    end set_failure;

    procedure begin_create (should_fail, out_of_memory : out Boolean) is
    begin
      create_attempt_count := create_attempt_count + 1;
      should_fail          := fail_attempt /= 0 and then
        create_attempt_count = fail_attempt;
      out_of_memory := fail_create_oom;
    end begin_create;

    procedure complete_create is
    begin
      create_success_count := create_success_count + 1;
      live_count_value     := live_count_value + 1;
      peak_live_count := Natural'max (peak_live_count, live_count_value);
    end complete_create;

    procedure set_destroy_failure
      (attempt : Natural; raise_storage : Boolean; consume_layout : Boolean) is
    begin
      fail_destroy_attempt := attempt;
      fail_destroy_storage := raise_storage;
      fail_destroy_consumes := consume_layout;
    end set_destroy_failure;

    procedure begin_destroy
      (should_fail : out Boolean;
       raise_storage : out Boolean;
       consume_layout : out Boolean) is
    begin
      destroy_attempts := destroy_attempts + 1;
      should_fail := fail_destroy_attempt /= 0 and then destroy_attempts = fail_destroy_attempt;
      if should_fail and then not fail_destroy_consumes then
        predestructive_destroy_failures := predestructive_destroy_failures + 1;
      end if;
      raise_storage := fail_destroy_storage;
      consume_layout := fail_destroy_consumes;
    end begin_destroy;

    procedure complete_consumed_failure is
    begin
      consumed_destroy_failures := consumed_destroy_failures + 1;
    end complete_consumed_failure;

    procedure set_release_failure (attempt : Natural; raise_storage : Boolean) is
    begin
      fail_release_attempt := attempt;
      fail_release_storage := raise_storage;
    end set_release_failure;

    procedure begin_release (should_fail : out Boolean; raise_storage : out Boolean) is
    begin
      release_attempt_count := release_attempt_count + 1;
      should_fail := fail_release_attempt /= 0 and then release_attempt_count = fail_release_attempt;
      raise_storage := fail_release_storage;
    end begin_release;

    procedure complete_destroy is
    begin
      if live_count_value = 0 then
        raise Program_Error with
          "reference text layout destroy underflow";
      end if;
      destroy_success_count := destroy_success_count + 1;
      live_count_value      := live_count_value - 1;
    end complete_destroy;

    function snapshot (provider_references : Natural)
      return Diagnostic_Snapshot is
    begin
      return
        (create_attempts => create_attempt_count,
         create_successes => create_success_count,
         destroy_successes => destroy_success_count,
         destroy_attempts => destroy_attempts,
         predestructive_destroy_failures => predestructive_destroy_failures,
         consumed_destroy_failures => consumed_destroy_failures,
         release_attempts => release_attempt_count,
         compute_attempts => 0,
         compute_successes => 0,
         paragraph_resource_creates => 0,
         paragraph_resource_releases => 0,
         live_layouts => live_count_value,
         peak_live_layouts => peak_live_count,
         live_paragraph_resources => 0,
         peak_paragraph_resources => 0,
         provider_references => provider_references);
    end snapshot;

    function live_count return Natural is
    begin
      return live_count_value;
    end live_count;
  end Diagnostic_Control;

  protected type Compute_Diagnostic_Control is
    procedure reset;
    procedure set_failure (attempt : Natural);
    procedure set_emit_resources (enabled : Boolean);
    procedure set_content_heights (enabled : Boolean);
    function content_heights return Boolean;
    procedure set_width_sensitive (enabled : Boolean);
    function width_sensitive return Boolean;
    procedure set_geometry
      (mode      : Content_Geometry;
       direction : Text_Direction);
    function geometry return Content_Geometry;
    function direction return Text_Direction;
    procedure set_box_count (count : Positive);
    function box_count return Positive;
    procedure begin_compute
      (should_fail    : out Boolean;
       emit_resource  : out Boolean;
       attempt_number : out Natural);
    procedure complete_compute;
    procedure complete_resource_create;
    procedure complete_resource_release;
    function attempts return Natural;
    function successes return Natural;
    function resource_creates return Natural;
    function resource_releases return Natural;
    function peak_resources return Natural;
    function live_resources return Natural;
  private
    attempt_count : Natural := 0;
    success_count : Natural := 0;
    fail_attempt  : Natural := 0;
    emit_resources : Boolean := False;
    content_height_mode : Boolean := False;
    width_sensitive_mode : Boolean := False;
    geometry_mode : Content_Geometry := Ordinary;
    geometry_direction : Text_Direction := Left_To_Right;
    range_box_count : Positive := 1;
    resource_create_count : Natural := 0;
    resource_release_count : Natural := 0;
    peak_resource_count : Natural := 0;
  end Compute_Diagnostic_Control;

  protected body Compute_Diagnostic_Control is
    procedure reset is
    begin
      attempt_count          := 0;
      success_count          := 0;
      fail_attempt           := 0;
      emit_resources         := False;
      content_height_mode    := False;
      width_sensitive_mode   := False;
      geometry_mode          := Ordinary;
      geometry_direction     := Left_To_Right;
      range_box_count        := 1;
      resource_create_count  := 0;
      resource_release_count := 0;
      peak_resource_count    := 0;
    end reset;

    procedure set_failure (attempt : Natural) is
    begin
      fail_attempt := attempt;
    end set_failure;

    procedure set_emit_resources (enabled : Boolean) is
    begin
      emit_resources := enabled;
    end set_emit_resources;

    procedure set_content_heights (enabled : Boolean) is
    begin
      content_height_mode := enabled;
    end set_content_heights;

    function content_heights return Boolean is
    begin
      return content_height_mode;
    end content_heights;

    procedure set_width_sensitive (enabled : Boolean) is
    begin
      width_sensitive_mode := enabled;
    end set_width_sensitive;

    function width_sensitive return Boolean is
    begin
      return width_sensitive_mode;
    end width_sensitive;

    procedure set_geometry
      (mode      : Content_Geometry;
       direction : Text_Direction) is
    begin
      geometry_mode      := mode;
      geometry_direction := direction;
    end set_geometry;

    function geometry return Content_Geometry is
    begin
      return geometry_mode;
    end geometry;

    function direction return Text_Direction is
    begin
      return geometry_direction;
    end direction;

    procedure set_box_count (count : Positive) is
    begin
      if count > 4_097 then raise Constraint_Error with "reference range box cap"; end if;
      range_box_count := count;
    end set_box_count;
    function box_count return Positive is
    begin
      return range_box_count;
    end box_count;

    procedure begin_compute
      (should_fail    : out Boolean;
       emit_resource  : out Boolean;
       attempt_number : out Natural) is
    begin
      attempt_count  := attempt_count + 1;
      should_fail    := fail_attempt /= 0 and then attempt_count = fail_attempt;
      emit_resource  := emit_resources;
      attempt_number := attempt_count;
    end begin_compute;

    procedure complete_compute is
    begin
      success_count := success_count + 1;
    end complete_compute;

    procedure complete_resource_create is
    begin
      resource_create_count := resource_create_count + 1;
      peak_resource_count := Natural'max
        (peak_resource_count, resource_create_count - resource_release_count);
    end complete_resource_create;

    procedure complete_resource_release is
    begin
      resource_release_count := resource_release_count + 1;
    end complete_resource_release;

    function attempts return Natural is
    begin
      return attempt_count;
    end attempts;

    function successes return Natural is
    begin
      return success_count;
    end successes;

    function resource_creates return Natural is
    begin
      return resource_create_count;
    end resource_creates;

    function live_resources return Natural is
    begin
      return resource_create_count - resource_release_count;
    end live_resources;

    function peak_resources return Natural is
    begin
      return peak_resource_count;
    end peak_resources;

    function resource_releases return Natural is
    begin
      return resource_release_count;
    end resource_releases;
  end Compute_Diagnostic_Control;

  compute_diagnostic : Compute_Diagnostic_Control;

  function utf16_length (text : String) return Natural
  is
    mapping : Clair.Unicode.UTF8.Offset_Mapping;
    status  : Clair.Status.Code;
  begin
    status := Clair.Unicode.UTF8.byte_offset_to_utf16_offset
      (text, text'length, mapping);
    if status /= Clair.Status.OK or else mapping.lower /= mapping.upper then
      raise Program_Error with
        "reference text layout requires valid UTF-8 text";
    end if;
    return mapping.lower;
  end utf16_length;

  procedure release_reference_handle (handle : System.Address)
  is
    pragma unreferenced (handle);
  begin
    observe (Paragraph_Release_Operation);
    compute_diagnostic.complete_resource_release;
  end release_reference_handle;

  type Reference_Layout is new Guiyom.Text_Layout.Object with record
    current : Guiyom.Render_Resources.Paragraph_Reference;
    geometry : Content_Geometry := Ordinary;
    direction : Text_Direction := Left_To_Right;
  end record;
  type Reference_Layout_Access is access all Reference_Layout'class;

  overriding procedure compute_layout (self : in out Reference_Layout);

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Reference_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference);

  overriding function get_rects_for_range_impl
    (self        : in out Reference_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Reference_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit;

  overriding procedure compute_layout (self : in out Reference_Layout)
  is
    should_fail    : Boolean;
    emit_resource  : Boolean;
    attempt_number : Natural;
    replacement    : Guiyom.Render_Resources.Paragraph_Reference;
  begin
    observe (Compute_Operation);
    compute_diagnostic.begin_compute
      (should_fail, emit_resource, attempt_number);
    if should_fail then
      raise Program_Error with
        "reference text layout injected compute failure";
    end if;

    if emit_resource then
      Guiyom.Render_Resources.create_paragraph
        (reference    => replacement,
         handle       => System.Storage_Elements.to_address
           (System.Storage_Elements.Integer_Address
              (attempt_number)),
         provider     => get_provider,
         release_proc => release_reference_handle'access);
      compute_diagnostic.complete_resource_create;
    end if;

    begin
      declare
        text  : constant String := self.get_text;
        width : Guiyom.Coord := Guiyom.Coord(utf16_length (text));
        height : Guiyom.Coord := 1;
      begin
        self.geometry  := compute_diagnostic.geometry;
        self.direction := compute_diagnostic.direction;
        if text'Length /= 0 then
          if text(text'First) = 'a' and then self.geometry in
            Exact_Coord_Sum | Overflowing_Coord_Sum
          then
            width := Guiyom.Coord'Last - 1;
          elsif text(text'First) = 'b' then
            case self.geometry is
              when Zero_Width_Middle => width := 0;
              when Alternating_Cell_Width =>
                if attempt_number mod 2 = 0 then width := 0; end if;
              when Exact_Coord_Sum => width := 1;
              when Overflowing_Coord_Sum => width := 2;
              when Invalid_Cell_Width => width := -1;
              when others => null;
            end case;
          end if;
        end if;
        if compute_diagnostic.width_sensitive then
          if self.get_max_width >= 0 and then width > self.get_max_width then
            height := (if self.get_max_width = 0 then width else
              1 + (width - 1) / self.get_max_width);
            width := self.get_max_width;
          end if;
        elsif compute_diagnostic.content_heights then
          height := width + 1;
        end if;
        self.set_computed_result
          ((width => width, height => height), line_count => 1);
      end;

      Guiyom.Render_Resources.swap (self.current, replacement);
      Guiyom.Render_Resources.clear (replacement);
    exception
      when others =>
        Guiyom.Render_Resources.clear (replacement);
        raise;
    end;

    compute_diagnostic.complete_compute;
  end compute_layout;

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Reference_Layout;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    Guiyom.Render_Resources.acquire (self.current, reference);
  end acquire_current_paragraph_reference;

  overriding function get_rects_for_range_impl
    (self        : in out Reference_Layout;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array
  is
    pragma unreferenced (height_mode, width_mode);
    text : constant String := self.get_text;
    extent : constant Natural := utf16_length (text);
    box_x : Guiyom.Coord := Guiyom.Coord(start_idx);
    box_width : Guiyom.Coord;
  begin
    observe (Range_Operation);
    if start_idx > end_idx or else end_idx > extent then
      raise Program_Error with
        "reference typography range is outside layout text";
    elsif start_idx = end_idx then
      return [1 .. 0 => <>];
    end if;

    box_width := Guiyom.Coord(end_idx - start_idx);
    if text'Length /= 0 and then text(text'First) = 'b' then
      case self.geometry is
        when Zero_Width_Middle => box_x := 0; box_width := 0;
        when Negative_Caret => box_x := Guiyom.Coord'First + box_x;
        when Negative_Ink => box_x := box_x - 2;
        when Invalid_Range_Width => box_width := -1;
        when Invalid_Range_Edge => box_x := Guiyom.Coord'Last;
        when others => null;
      end case;
    end if;
    return
      [1 .. compute_diagnostic.box_count =>
         (bounds =>
            (x      => box_x,
             y      => 0,
             width  => box_width,
             height => (if compute_diagnostic.content_heights then
                          Guiyom.Coord(extent) + 1 else 1)),
          direction => self.direction)];
  end get_rects_for_range_impl;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Reference_Layout;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit
  is
    pragma unreferenced (y);
    text : constant String := self.get_text;
    last : constant Natural := utf16_length (text);
  begin
    if x <= 0 then
      return (position => 0, affinity => Guiyom.Text_Layout.Downstream);
    elsif x >= Guiyom.Coord(last) then
      return (position => last, affinity => Guiyom.Text_Layout.Upstream);
    else
      declare
        candidate : constant Natural := Natural(x);
        bytes     : Clair.Unicode.UTF8.Offset_Mapping;
        after     : Clair.Unicode.UTF8.Offset_Mapping;
        status    : Clair.Status.Code;
      begin
        status := Clair.Unicode.UTF8.utf16_offset_to_byte_offset
          (text, candidate, bytes);
        if status /= Clair.Status.OK then
          raise Program_Error with
            "reference typography hit-test mapping failed";
        end if;

        if bytes.lower = bytes.upper then
          return
            (position => candidate,
             affinity => Guiyom.Text_Layout.Downstream);
        end if;

        status := Clair.Unicode.UTF8.byte_offset_to_utf16_offset
          (text, bytes.upper, after);
        if status /= Clair.Status.OK or else after.lower /= after.upper then
          raise Program_Error with
            "reference typography hit-test boundary mapping failed";
        end if;
        return
          (position => after.upper,
           affinity => Guiyom.Text_Layout.Downstream);
      end;
    end if;
  end get_text_position_at_coordinate_impl;

  type Provider_Implementation is limited new
    Guiyom.Text_Layout_Provider.Provider and
    Guiyom.Text_Layout_Factory.Factory with record
      lifecycle : Guiyom.Provider_Lifecycle.Control;
      factory_identity : Guiyom.Provider_Identity.Provider_Id := PROVIDER_ID;
      diagnostic : Diagnostic_Control;
    end record;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Capabilities;
  overriding function accepts_font_resource_family
    (self : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean;
  overriding function get_text_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id;
  overriding function get_text_resource_kind (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind;
  overriding function get_provider_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id;
  overriding function create_layout
    (self : in out Provider_Implementation;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;
  overriding function destroy_layout
    (self : in out Provider_Implementation;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code;
  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code;
  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code;

  shared_provider : aliased Provider_Implementation;

  procedure free_layout is new Ada.Unchecked_Deallocation
    (Object => Reference_Layout'class,
     Name => Reference_Layout_Access);

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return
      (supports_bidirectional_text => True,
       supports_range_geometry => True,
       supports_hit_testing => True);
  end get_capabilities;

  overriding function accepts_font_resource_family
    (self : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
    use type Guiyom.Provider_Identity.Resource_Family_Id;
  begin
    return family = FONT_FAMILY_ID;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return TEXT_FAMILY_ID;
  end get_text_resource_family;

  overriding function get_text_resource_kind (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Text_Resource_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Text_Layout_Provider.Native_Text_Resource;
  end get_text_resource_kind;

  overriding function get_provider_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id is
  begin
    return self.factory_identity;
  end get_provider_identity;

  overriding function create_layout
    (self : in out Provider_Implementation;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    should_fail, out_of_memory : Boolean;
  begin
    layout := null;
    if not self.lifecycle.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    observe (Create_Operation);
    self.diagnostic.begin_create (should_fail, out_of_memory);
    if should_fail then
      return (if out_of_memory then Clair.Status.OUT_OF_MEMORY else Clair.Status.INTERNAL_ERROR);
    end if;

    layout := Guiyom.Text_Layout.Layout_Access
      '(new Reference_Layout);
    self.diagnostic.complete_create;
    return Clair.Status.OK;
  exception
    when Storage_Error =>
      layout := null;
      return Clair.Status.OUT_OF_MEMORY;
  end create_layout;

  overriding function destroy_layout
    (self : in out Provider_Implementation;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    concrete : Reference_Layout_Access;
    should_fail : Boolean;
    raise_storage : Boolean;
    consume_layout : Boolean;
  begin
    if not self.lifecycle.is_active then
      return Clair.Status.INVALID_STATE;
    end if;
    if layout = null or else not (layout.all in Reference_Layout'class) then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    observe (Destroy_Operation);
    self.diagnostic.begin_destroy
      (should_fail, raise_storage, consume_layout);
    if should_fail and then not consume_layout then
      if raise_storage then
        raise Storage_Error with "reference injected layout destruction failure";
      end if;
      return Clair.Status.INTERNAL_ERROR;
    end if;
    concrete := Reference_Layout_Access(layout);
    Guiyom.Render_Resources.clear (concrete.current);
    free_layout (concrete);
    layout := null;
    self.diagnostic.complete_destroy;
    if should_fail then
      self.diagnostic.complete_consumed_failure;
      if raise_storage then
        raise Storage_Error with
          "reference consumed layout destruction failure";
      end if;
      return Clair.Status.INTERNAL_ERROR;
    end if;
    return Clair.Status.OK;
  end destroy_layout;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status : Clair.Status.Code;
  begin
    self.lifecycle.begin_acquire (is_first, status);
    if status = Clair.Status.OK and then is_first then
      self.lifecycle.complete_acquire (True);
    end if;
    return status;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    should_fail, raise_storage : Boolean;
    status : Clair.Status.Code;
  begin
    self.diagnostic.begin_release (should_fail, raise_storage);
    if should_fail then
      if raise_storage then
        raise Storage_Error with "reference injected provider release failure";
      end if;
      return Clair.Status.INTERNAL_ERROR;
    end if;
    if self.lifecycle.reference_total = 1 and then
       self.diagnostic.live_count /= 0
    then
      return Clair.Status.INVALID_STATE;
    end if;

    self.lifecycle.begin_release (is_last, status);
    if status = Clair.Status.OK and then is_last then
      self.lifecycle.complete_release (True);
    end if;
    return status;
  end release;

  function get_provider return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return shared_provider'access;
  end get_provider;

  function font_resource_family
    return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return FONT_FAMILY_ID;
  end font_resource_family;

  function text_resource_family
    return Guiyom.Provider_Identity.Resource_Family_Id is
  begin
    return TEXT_FAMILY_ID;
  end text_resource_family;

  function get_factory return Guiyom.Text_Layout_Factory.Factory_Access is
  begin
    return Guiyom.Text_Layout_Factory.from_provider
      (shared_provider'access);
  end get_factory;

  procedure fail_release_on (attempt : Natural; raise_storage : Boolean := False) is
  begin
    shared_provider.diagnostic.set_release_failure (attempt, raise_storage);
  end fail_release_on;

  procedure reset_diagnostics is
  begin
    if shared_provider.lifecycle.reference_total /= 0 or else
       shared_provider.diagnostic.live_count /= 0
    then
      raise Program_Error with
        "reference text layout provider reset while active";
    end if;
    Observer_Control.set (null);
    shared_provider.factory_identity := PROVIDER_ID;
    shared_provider.lifecycle.reset_diagnostics;
    shared_provider.diagnostic.reset;
    compute_diagnostic.reset;
  end reset_diagnostics;

  procedure fail_create_on (attempt : Natural; out_of_memory : Boolean := False) is
  begin
    shared_provider.diagnostic.set_failure (attempt, out_of_memory);
  end fail_create_on;

  procedure fail_compute_on (attempt : Natural) is
  begin
    compute_diagnostic.set_failure (attempt);
  end fail_compute_on;

  procedure fail_destroy_on
    (attempt        : Natural;
     raise_storage  : Boolean := False;
     consume_layout : Boolean := False) is
  begin
    shared_provider.diagnostic.set_destroy_failure
      (attempt, raise_storage, consume_layout);
  end fail_destroy_on;

  procedure set_emit_paragraph_resources (enabled : Boolean) is
  begin
    compute_diagnostic.set_emit_resources (enabled);
  end set_emit_paragraph_resources;

  procedure set_range_box_count (count : Positive) is
  begin
    compute_diagnostic.set_box_count (count);
  end set_range_box_count;

  procedure set_content_line_heights (enabled : Boolean) is
  begin
    if shared_provider.lifecycle.reference_total /= 0 or else
       shared_provider.diagnostic.live_count /= 0
    then
      raise Program_Error with "reference height policy changed while active";
    end if;
    compute_diagnostic.set_content_heights (enabled);
  end set_content_line_heights;

  procedure set_content_geometry
    (mode      : Content_Geometry;
     direction : Text_Direction := Left_To_Right) is
  begin
    if shared_provider.lifecycle.reference_total /= 0 or else
       shared_provider.diagnostic.live_count /= 0
    then
      raise Program_Error with "reference geometry changed while active";
    end if;
    compute_diagnostic.set_geometry (mode, direction);
  end set_content_geometry;

  procedure set_factory_identity_compatible (compatible : Boolean) is
  begin
    shared_provider.factory_identity :=
      (if compatible then PROVIDER_ID else OTHER_PROVIDER_ID);
  end set_factory_identity_compatible;

  function diagnostics return Diagnostic_Snapshot
  is
    result : Diagnostic_Snapshot := shared_provider.diagnostic.snapshot
      (shared_provider.lifecycle.reference_total);
  begin
    result.compute_attempts            := compute_diagnostic.attempts;
    result.compute_successes           := compute_diagnostic.successes;
    result.paragraph_resource_creates  := compute_diagnostic.resource_creates;
    result.paragraph_resource_releases := compute_diagnostic.resource_releases;
    result.live_paragraph_resources := compute_diagnostic.live_resources;
    result.peak_paragraph_resources := compute_diagnostic.peak_resources;
    return result;
  end diagnostics;

  procedure set_width_sensitive_layout (enabled : Boolean) is
  begin
    compute_diagnostic.set_width_sensitive (enabled);
  end set_width_sensitive_layout;

end Guiyom.Text_Layout.Reference_Provider;
