-- ============================================================================
-- guiyom-text_layout-skia.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Exceptions;
with Ada.Unchecked_Deallocation;
with Guiyom.Fonts.Skia;
with Guiyom.Text_Layout.Numeric_Evidence;
with Guiyom.Provider_Identity.Skia;
with Skia.Paragraph;
with Skia.Paragraph_Builder;
with Skia.Paragraph_Style;
with Skia.Strut_Style;
with Skia.Text_Style;
with Skia.Unicode;
with System;

package body Guiyom.Text_Layout.Skia is
  function c_numeric_envelope
    (paragraph : Standard.Skia.Paragraph.Handle;
     known_empty : Interfaces.C.int;
     declared_font_size : Interfaces.C.C_float;
     bound : access Interfaces.Integer_64) return Interfaces.C.int
  with Import, Convention => C,
    External_Name => "guiyom_text_layout_skia_numeric_envelope";

  function inspect_numeric_envelope
    (paragraph : Standard.Skia.Paragraph.Handle;
     known_empty : Boolean; declared_font_size : Float) return Guiyom.Coord
  is
    use type Interfaces.Integer_64;
    result : aliased Interfaces.Integer_64 := -1;
    status : constant Interfaces.C.int := c_numeric_envelope
      (paragraph, (if known_empty then 1 else 0),
       Interfaces.C.C_float(declared_font_size), result'access);
  begin
    case status is
      when 0 =>
        if result < 0 then
          raise Program_Error with "Skia numeric inspection returned invalid complete bound";
        end if;
        return Guiyom.Coord(result);
      when 3 =>
        if result /= -1 then
          raise Program_Error with "Skia unavailable numeric inspection published a bound";
        end if;
        return -1;
      when 1 => raise Storage_Error with "Skia numeric inspection allocation failed";
      when others => raise Program_Error with "Skia numeric inspection native failure";
    end case;
  end inspect_numeric_envelope;



  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type System.Address;

  procedure release_paragraph (handle : System.Address) is
  begin
    if handle = System.NULL_ADDRESS then
      return;
    end if;

    Standard.Skia.Paragraph.destroy (Standard.Skia.Paragraph.Handle(handle));
  end release_paragraph;

  function to_skia_height_mode (mode : Guiyom.Text_Layout.Rect_Height_Mode)
  return Standard.Skia.Paragraph.Rect_Height_Style is
  begin
    case mode is
      when Guiyom.Text_Layout.Tight =>
        return Standard.Skia.Paragraph.Height_Tight;
      when Guiyom.Text_Layout.Max =>
        return Standard.Skia.Paragraph.Height_Max;
      when Guiyom.Text_Layout.Include_Line_Spacing =>
        return
          Standard.Skia.Paragraph.Height_Include_Line_Spacing_Middle;
    end case;
  end to_skia_height_mode;

  function to_skia_width_mode (mode : Guiyom.Text_Layout.Rect_Width_Mode)
  return Standard.Skia.Paragraph.Rect_Width_Style is
  begin
    case mode is
      when Guiyom.Text_Layout.Tight =>
        return Standard.Skia.Paragraph.Width_Tight;
      when Guiyom.Text_Layout.Max =>
        return Standard.Skia.Paragraph.Width_Max;
    end case;
  end to_skia_width_mode;

  function to_text_direction
    (direction : Standard.Skia.Paragraph.Text_Direction)
  return Guiyom.Text_Layout.Text_Direction is
  begin
    case direction is
      when Standard.Skia.Paragraph.Left_To_Right =>
        return Guiyom.Text_Layout.Left_To_Right;
      when Standard.Skia.Paragraph.Right_To_Left =>
        return Guiyom.Text_Layout.Right_To_Left;
    end case;
  end to_text_direction;

  function to_text_affinity
    (affinity : Standard.Skia.Paragraph.Affinity)
  return Guiyom.Text_Layout.Text_Affinity is
  begin
    case affinity is
      when Standard.Skia.Paragraph.Upstream =>
        return Guiyom.Text_Layout.Upstream;
      when Standard.Skia.Paragraph.Downstream =>
        return Guiyom.Text_Layout.Downstream;
    end case;
  end to_text_affinity;

  function to_coord (value : Float) return Guiyom.Coord is
  begin
    if value /= value or else
       value < Float(Guiyom.Coord'first) or else
       value > Float(Guiyom.Coord'last)
    then
      raise Program_Error with
        "Guiyom.Text_Layout.Skia: invalid text-box coordinate";
    end if;

    return Guiyom.Coord(Float'rounding (value));
  end to_coord;

  function to_layout_extent
    (value : Float; numeric_required : Boolean) return Guiyom.Coord is
  begin
    -- Float(Coord'Last) rounds upward to exactly 2**63. The binary32
    -- predecessor is representable in Coord, but that endpoint is not.
    -- Only finite nonnegative overflow is an expected demanded rejection.
    -- Invalid native NaN/infinity and ordinary calls retain to_coord semantics.
    if numeric_required and then value >= 2.0 ** 63 and then
       value <= Float'Last
    then
      raise Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result with
        "Skia finite paragraph extent exceeds Coord";
    end if;
    return to_coord (value);
  end to_layout_extent;


  function to_text_boxes (native_boxes : Standard.Skia.Paragraph.Text_Box_Array)
  return Guiyom.Text_Layout.Text_Box_Array is
  begin
    if native_boxes'length = 0 then
      return [1 .. 0 => <>];
    end if;

    declare
      result : Guiyom.Text_Layout.Text_Box_Array (1 .. native_boxes'length);
      result_index : Positive := result'first;
    begin
      for native_box of native_boxes loop
        if native_box.right < native_box.left or else
           native_box.bottom < native_box.top
        then
          raise Program_Error with
            "Guiyom.Text_Layout.Skia: invalid text-box bounds";
        end if;

        declare
          left   : constant Guiyom.Coord := to_coord (native_box.left);
          top    : constant Guiyom.Coord := to_coord (native_box.top);
          right  : constant Guiyom.Coord := to_coord (native_box.right);
          bottom : constant Guiyom.Coord := to_coord (native_box.bottom);
        begin
          result(result_index) :=
            (bounds =>
               (x      => left,
                y      => top,
                width  => right - left,
                height => bottom - top),
             direction => to_text_direction (native_box.direction));
        end;

        exit when result_index = result'last;
        result_index := Positive'succ (result_index);
      end loop;

      return result;
    end;
  end to_text_boxes;

  function lower_font_style
    (description : Guiyom.Fonts.Description) return Native_Font_Style
  is
    weight : Interfaces.C.int;
    slant  : Interfaces.C.int;
  begin
    case description.weight is
      when Guiyom.Fonts.Thin =>
        weight := 100;
      when Guiyom.Fonts.Extra_Light =>
        weight := 200;
      when Guiyom.Fonts.Light =>
        weight := 300;
      when Guiyom.Fonts.Normal =>
        weight := 400;
      when Guiyom.Fonts.Medium =>
        weight := 500;
      when Guiyom.Fonts.Semi_Bold =>
        weight := 600;
      when Guiyom.Fonts.Bold =>
        weight := 700;
      when Guiyom.Fonts.Extra_Bold =>
        weight := 800;
      when Guiyom.Fonts.Black =>
        weight := 900;
    end case;

    case description.style is
      when Guiyom.Fonts.Normal =>
        slant := 0;
      when Guiyom.Fonts.Italic =>
        slant := 1;
      when Guiyom.Fonts.Oblique =>
        slant := 2;
    end case;

    return
      (weight => weight,
       width  => Interfaces.C.int
         (Guiyom.Fonts.Stretch'pos (description.stretch) + 1),
       slant  => slant);
  end lower_font_style;

  overriding procedure compute_layout (self : in out Layout_Object)
  is
    text      : constant String := self.get_text;
    desc      : constant Guiyom.Fonts.Description
              := self.get_font_description;
    logical_size : constant Float := Float(desc.size);
    max_width : constant Guiyom.Coord := self.get_max_width;
    wrap      : constant Guiyom.Text_Layout.Wrap_Mode := self.get_wrap_mode;
    color     : constant Guiyom.Color_RGBA := self.get_text_color;
    underline : constant Boolean := self.get_underline;
    native_style : constant Native_Font_Style := lower_font_style (desc);
    family : constant String := Ada.Strings.Unbounded.to_string (desc.family);
    families : constant Standard.Skia.String_View_Array :=
      [1 => (data => family'address,
             size => Interfaces.C.size_t(family'length))];

    p_style : Standard.Skia.Paragraph_Style.Handle :=
      Standard.Skia.Paragraph_Style.NULL_HANDLE;
    t_style : Standard.Skia.Text_Style.Handle :=
      Standard.Skia.Text_Style.NULL_HANDLE;
    s_style : Standard.Skia.Strut_Style.Handle :=
      Standard.Skia.Strut_Style.NULL_HANDLE;
    builder : Standard.Skia.Paragraph_Builder.Handle :=
      Standard.Skia.Paragraph_Builder.NULL_HANDLE;
    native_paragraph : Standard.Skia.Paragraph.Handle :=
      Standard.Skia.Paragraph.NULL_HANDLE;
    font_col : Standard.Skia.Font_Collection.Handle :=
      Standard.Skia.Font_Collection.NULL_HANDLE;
    unicode : Standard.Skia.Unicode.Handle := Standard.Skia.Unicode.NULL_HANDLE;
    use type Standard.Skia.Unicode.Handle;
    use type Standard.Skia.Paragraph_Builder.Handle;
    use type Standard.Skia.Paragraph.Handle;

    provider : Provider_Implementation_Access := null;
    construction_locked : Boolean := False;
    private_collection : Boolean := False;
    cache_attempt_limit : constant Positive := 1_024;
    cache_input_limit : constant Positive := 1_048_576;
    extents      : Guiyom.Text_Layout.Extents;
    lines        : Natural := 0;
    numeric_bound : Guiyom.Coord := -1;
    new_resource : Guiyom.Render_Resources.Paragraph_Reference;

    procedure fail_at (stage : Positive) is
    begin
      if self.failure_stage = stage then
        self.failure_stage := 0;
        raise Storage_Error with "Skia layout construction failure injection";
      end if;
    end fail_at;

    procedure clear_candidate is
    begin
      Guiyom.Render_Resources.clear (new_resource);
    exception
      when others =>
        self.cleanup_failed := True;
        raise;
    end clear_candidate;

    procedure clear_temporaries is
    begin
      -- Native deletes are nonthrowing and accept an empty handle.
      Standard.Skia.Paragraph.destroy (native_paragraph);
      native_paragraph := Standard.Skia.Paragraph.NULL_HANDLE;
      Standard.Skia.Paragraph_Builder.destroy (builder);
      builder := Standard.Skia.Paragraph_Builder.NULL_HANDLE;
      if private_collection then
        Standard.Skia.Font_Collection.unref (font_col);
        private_collection := False;
      end if;
      font_col := Standard.Skia.Font_Collection.NULL_HANDLE;
      Standard.Skia.Unicode.unref (unicode);
      unicode := Standard.Skia.Unicode.NULL_HANDLE;
      Standard.Skia.Strut_Style.destroy (s_style);
      s_style := Standard.Skia.Strut_Style.NULL_HANDLE;
      Standard.Skia.Paragraph_Style.destroy (p_style);
      p_style := Standard.Skia.Paragraph_Style.NULL_HANDLE;
      Standard.Skia.Text_Style.destroy (t_style);
      t_style := Standard.Skia.Text_Style.NULL_HANDLE;
      if construction_locked then
        provider.construction_mutex.unlock;
        construction_locked := False;
      end if;
    end clear_temporaries;
  begin
    if self.cleanup_failed then
      raise Program_Error with
        "Guiyom.Text_Layout.Skia: paragraph cleanup previously failed";
    end if;
    if self.provider = null then
      raise Program_Error with
        "Guiyom.Text_Layout.Skia: layout has no provider";
    end if;

    t_style := Standard.Skia.Text_Style.create;
    fail_at (1);
    Standard.Skia.Text_Style.set_font_families
      (t_style, families);

    Standard.Skia.Text_Style.set_font_style
      (t_style, native_style.weight, native_style.width, native_style.slant);

    Standard.Skia.Text_Style.set_font_size (t_style, logical_size);
    Standard.Skia.Text_Style.set_color
      (t_style,
       Standard.Skia.make_color
         (color.alpha, color.red, color.green, color.blue));
    Standard.Skia.Text_Style.set_decoration
      (t_style, (if underline then Standard.Skia.Text_Style.UNDERLINE
                 else Standard.Skia.Text_Style.NO_DECORATION));

    p_style := Standard.Skia.Paragraph_Style.create;
    Standard.Skia.Paragraph_Style.set_text_style
      (p_style, t_style);

    -- A forced strut prevents empty text from collapsing to zero height.
    s_style := Standard.Skia.Strut_Style.create;
    fail_at (2);
    Standard.Skia.Strut_Style.set_font_families
      (s_style, families);
    Standard.Skia.Strut_Style.set_font_size (s_style, logical_size);
    Standard.Skia.Strut_Style.set_font_style
      (s_style, native_style.weight, native_style.width, native_style.slant);
    Standard.Skia.Strut_Style.set_strut_enabled (s_style, True);
    Standard.Skia.Strut_Style.set_force_strut_height (s_style, True);
    Standard.Skia.Paragraph_Style.set_strut_style
      (p_style, s_style);

    provider := Provider_Implementation_Access (self.provider);
    declare
      oversized : constant Boolean :=
        text'length > cache_input_limit or else
        family'length > cache_input_limit - text'length;
      replacement : Standard.Skia.Font_Collection.Handle :=
        Standard.Skia.Font_Collection.NULL_HANDLE;
      use type Standard.Skia.Font_Collection.Handle;
    begin
      if oversized then
        font_col := Standard.Skia.Font_Collection.create;
        private_collection := True;
        Standard.Skia.Font_Collection.set_default_font_manager
          (font_col, provider.font_manager);
      else
        provider.construction_mutex.lock;
        construction_locked := True;
        declare
          charge : constant Natural := text'length + family'length;
        begin
          if provider.font_collection = Standard.Skia.Font_Collection.NULL_HANDLE or else
             provider.cached_constructions = cache_attempt_limit or else
             charge > cache_input_limit - provider.cached_input_bytes
          then
            replacement := Standard.Skia.Font_Collection.create;
            Standard.Skia.Font_Collection.set_default_font_manager
              (replacement, provider.font_manager);
            Standard.Skia.Font_Collection.unref (provider.font_collection);
            provider.font_collection := replacement;
            replacement := Standard.Skia.Font_Collection.NULL_HANDLE;
            provider.cached_constructions := 0;
            provider.cached_input_bytes := 0;
          end if;
          -- Charge attempts before native mutation, including failed attempts.
          provider.cached_constructions := provider.cached_constructions + 1;
          provider.cached_input_bytes := provider.cached_input_bytes + charge;
          font_col := provider.font_collection;
        end;
      end if;
    exception
      when others =>
        Standard.Skia.Font_Collection.unref (replacement);
        raise;
    end;
    unicode := Standard.Skia.Unicode.make_icu;
    if unicode = Standard.Skia.Unicode.NULL_HANDLE then
      raise Program_Error with "ICU Unicode factory returned null";
    end if;
    builder := Standard.Skia.Paragraph_Builder.make
      (p_style, font_col, unicode);
    if builder = Standard.Skia.Paragraph_Builder.NULL_HANDLE then
      raise Program_Error with "Skia paragraph builder returned null";
    end if;
    fail_at (3);
    Standard.Skia.Paragraph_Builder.add_text (builder, text);

    native_paragraph := Standard.Skia.Paragraph_Builder.build (builder);
    if native_paragraph = Standard.Skia.Paragraph.NULL_HANDLE then
      raise Program_Error with "Skia paragraph builder returned null paragraph";
    end if;
    fail_at (4);

    -- A negative width is explicitly unconstrained. Wrap_Mode.None also
    -- disables soft wrapping; hard line breaks remain paragraph content.
    if max_width < 0 or else wrap = Guiyom.Text_Layout.None then
      Standard.Skia.Paragraph.layout
        (native_paragraph, Standard.Skia.scalar_infinity);
    else
      Standard.Skia.Paragraph.layout (native_paragraph, Float(max_width));
    end if;

    -- Geometry remains logical; the Renderer scales the complete batch once.
    extents.width := to_layout_extent
      (Standard.Skia.Paragraph.get_max_intrinsic_width (native_paragraph),
       Guiyom.Text_Layout.Numeric_Evidence.is_required (self));
    extents.height := to_layout_extent
      (Standard.Skia.Paragraph.get_height (native_paragraph),
       Guiyom.Text_Layout.Numeric_Evidence.is_required (self));
    lines := Standard.Skia.Paragraph.get_line_count (native_paragraph);
    if Guiyom.Text_Layout.Numeric_Evidence.is_required(self) then
      numeric_bound := inspect_numeric_envelope(native_paragraph, text'Length = 0, logical_size);
      if numeric_bound >= 0 then
        -- Empty paragraphs need not visit a font. Include the declared integer
        -- operands converted by this owner, not only already-rounded native data.
        numeric_bound := Guiyom.Coord'max(numeric_bound, desc.size);
        if max_width >= 0 and then wrap = Guiyom.Text_Layout.Word then
          numeric_bound := Guiyom.Coord'max(numeric_bound, max_width);
        end if;
      end if;
    end if;

    -- Builder disposal completes the mutable collection phase. Resource
    -- adoption can acquire Provider authority and must occur after unlocking.
    Standard.Skia.Paragraph_Builder.destroy (builder);
    builder := Standard.Skia.Paragraph_Builder.NULL_HANDLE;
    if construction_locked then
      provider.construction_mutex.unlock;
      construction_locked := False;
    end if;

    Guiyom.Render_Resources.create_paragraph
      (reference    => new_resource,
       handle       => System.Address(native_paragraph),
       provider     => self.provider,
       release_proc => release_paragraph'access);
    native_paragraph := Standard.Skia.Paragraph.NULL_HANDLE;
    fail_at (5);
    clear_temporaries;

    -- The base request and dirty flag are the sole cache authority. All
    -- allocating work precedes this nonallocating publication boundary.
    self.set_computed_result (extents, lines);
    if Guiyom.Text_Layout.Numeric_Evidence.is_required(self) then
      Guiyom.Text_Layout.Numeric_Evidence.set_computed_bound(self, numeric_bound);
    end if;
    Guiyom.Render_Resources.swap (self.paragraph_resource, new_resource);
    clear_candidate;
  exception
    when Guiyom.Text_Layout.Numeric_Evidence.Unrepresentable_Result =>
      begin
        clear_temporaries;
        clear_candidate;
      exception
        when secondary : others =>
          self.cleanup_failed := True;
          declare
            name : constant String := Ada.Exceptions.exception_name (secondary);
          begin
            raise Program_Error with
              "Skia numeric rejection cleanup failed: " &
              name (name'First .. name'First + Natural'min (name'Length, 160) - 1);
          end;
      end;
      raise;
    when others =>
      clear_temporaries;
      begin
        clear_candidate;
      exception
        when others =>
          null;
      end;
      raise;
  end compute_layout;

  overriding function get_rects_for_range_impl
    (self        : in out Layout_Object;
     start_idx   : Natural;
     end_idx     : Natural;
     height_mode : Guiyom.Text_Layout.Rect_Height_Mode;
     width_mode  : Guiyom.Text_Layout.Rect_Width_Mode)
  return Guiyom.Text_Layout.Text_Box_Array
  is
    view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
      Guiyom.Render_Resources.snapshot (self.paragraph_resource);
  begin
    if view.handle = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Text_Layout.Skia: paragraph resource is null.";
    end if;

    declare
      native_boxes : constant Standard.Skia.Paragraph.Text_Box_Array :=
        Standard.Skia.Paragraph.get_rects_for_range
          (Standard.Skia.Paragraph.Handle(view.handle),
           start_idx,
           end_idx,
           to_skia_height_mode (height_mode),
           to_skia_width_mode (width_mode));
    begin
      return to_text_boxes (native_boxes);
    end;
  end get_rects_for_range_impl;

  overriding function get_text_position_at_coordinate_impl
    (self : in out Layout_Object;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Text_Layout.Text_Hit
  is
    view : constant Guiyom.Render_Resources.Paragraph_Resource_View :=
      Guiyom.Render_Resources.snapshot (self.paragraph_resource);
  begin
    if view.handle = System.NULL_ADDRESS then
      raise Program_Error with
        "Guiyom.Text_Layout.Skia: paragraph resource is null.";
    end if;

    declare
      native_hit : constant Standard.Skia.Paragraph.Glyph_Position :=
        Standard.Skia.Paragraph.get_glyph_position_at_coordinate
          (Standard.Skia.Paragraph.Handle(view.handle),
           Float(x),
           Float(y));
    begin
      return
        (position => native_hit.position,
         affinity => to_text_affinity (native_hit.aff));
    end;
  end get_text_position_at_coordinate_impl;

  overriding procedure acquire_current_paragraph_reference
    (self      : in out Layout_Object;
     reference : in out Guiyom.Render_Resources.Paragraph_Reference) is
  begin
    Guiyom.Render_Resources.acquire (self.paragraph_resource, reference);
  end acquire_current_paragraph_reference;

  overriding procedure finalize (self : in out Layout_Object) is
  begin
    Guiyom.Render_Resources.clear (self.paragraph_resource);
  end finalize;



  use type Clair.Status.Code;
  use type Guiyom.Provider_Identity.Resource_Family_Id;
  use type Standard.Skia.FontMgr.Handle;

  procedure free_layout is new Ada.Unchecked_Deallocation
    (Object => Layout_Object'class,
     Name   => Layout_Access);

  procedure free_provider is new Ada.Unchecked_Deallocation
    (object => Provider_Implementation,
     name   => Provider_Implementation_Access);

  function create_provider (owner : in out Provider_Owner)
  return Clair.Status.Code is
  begin
    if owner.provider /= null then
      return Clair.Status.INVALID_STATE;
    end if;
    begin
      owner.provider := new Provider_Implementation;
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end create_provider;

  function get_provider (owner : Provider_Owner)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    return Guiyom.Text_Layout_Provider.Provider_Access(owner.provider);
  end get_provider;

  function destroy_provider (owner : in out Provider_Owner)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if owner.provider = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    owner.provider.lifecycle_state.begin_destroy (status);
    if status /= Clair.Status.OK then
      return status;
    end if;
    begin
      free_provider (owner.provider);
    exception
      when others =>
        return Clair.Status.INTERNAL_ERROR;
    end;
    return Clair.Status.OK;
  end destroy_provider;

  overriding function get_identity (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Provider_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.TEXT_LAYOUT_PROVIDER_ID;
  end get_identity;

  overriding function get_capabilities (self : Provider_Implementation)
  return Guiyom.Text_Layout_Provider.Capabilities
  is
    pragma unreferenced (self);
  begin
    return (supports_bidirectional_text => True,
            supports_range_geometry     => True,
            supports_hit_testing        => True);
  end get_capabilities;

  overriding function accepts_font_resource_family
    (self   : Provider_Implementation;
     family : Guiyom.Provider_Identity.Resource_Family_Id)
  return Boolean
  is
    pragma unreferenced (self);
  begin
    return family = Guiyom.Provider_Identity.Skia.FONT_RESOURCE_FAMILY_ID;
  end accepts_font_resource_family;

  overriding function get_text_resource_family (self : Provider_Implementation)
  return Guiyom.Provider_Identity.Resource_Family_Id
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Provider_Identity.Skia.TEXT_RESOURCE_FAMILY_ID;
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
    return get_identity (self);
  end get_provider_identity;

  overriding function create_layout
    (self   : in out Provider_Implementation;
     layout : out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code is
  begin
    layout := null;

    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    declare
      concrete : constant Layout_Access := new Layout_Object;
    begin
      concrete.provider := Guiyom.Text_Layout_Provider.Provider_Access'
        (self'unchecked_access);
      layout := Guiyom.Text_Layout.Layout_Access(concrete);
    end;
    return Clair.Status.OK;
  exception
    when Storage_Error =>
      layout := null;
      return Clair.Status.OUT_OF_MEMORY;
    when others =>
      layout := null;
      return Clair.Status.INTERNAL_ERROR;
  end create_layout;

  overriding function destroy_layout
    (self   : in out Provider_Implementation;
     layout : in out Guiyom.Text_Layout.Layout_Access)
  return Clair.Status.Code
  is
    concrete : Layout_Access;
  begin
    if not self.lifecycle_state.is_active then
      return Clair.Status.INVALID_STATE;
    end if;

    if layout = null or else
       not (layout.all in Layout_Object'class)
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    concrete :=
      Layout_Access(layout);
    free_layout (concrete);
    layout := null;
    return Clair.Status.OK;
  end destroy_layout;

  overriding function acquire (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_first : Boolean;
    status   : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_acquire (is_first, status);

    if status /= Clair.Status.OK or else not is_first then
      return status;
    end if;

    begin
      self.font_manager := Guiyom.Fonts.Skia.acquire_font_manager;
      if self.font_manager = Standard.Skia.FontMgr.NULL_HANDLE
      then
        self.lifecycle_state.complete_acquire (False);
        return Clair.Status.INVALID_STATE;
      end if;
    exception
      when Storage_Error =>
        self.lifecycle_state.complete_acquire (False);
        return Clair.Status.OUT_OF_MEMORY;
      when others =>
        self.lifecycle_state.complete_acquire (False);
        return Clair.Status.INTERNAL_ERROR;
    end;

    self.lifecycle_state.complete_acquire (True);
    return Clair.Status.OK;
  end acquire;

  overriding function release (self : in out Provider_Implementation)
  return Clair.Status.Code
  is
    is_last : Boolean;
    status  : Clair.Status.Code;
  begin
    self.lifecycle_state.begin_release (is_last, status);

    if status /= Clair.Status.OK or else not is_last then
      return status;
    end if;

    Standard.Skia.Font_Collection.unref (self.font_collection);
    self.font_collection := Standard.Skia.Font_Collection.NULL_HANDLE;
    self.cached_constructions := 0;
    self.cached_input_bytes := 0;
    Standard.Skia.FontMgr.unref (self.font_manager);
    self.font_manager := Standard.Skia.FontMgr.NULL_HANDLE;
    self.lifecycle_state.complete_release (True);
    return Clair.Status.OK;
  end release;

  function diagnostic_reference_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.reference_total);
  end diagnostic_reference_count;

  function diagnostic_initialization_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.initialization_total);
  end diagnostic_initialization_count;

  function diagnostic_finalization_count (owner : Provider_Owner) return Natural is
  begin
    return (if owner.provider = null then 0
            else owner.provider.lifecycle_state.finalization_total);
  end diagnostic_finalization_count;

  function diagnostic_has_fault (owner : Provider_Owner) return Boolean is
  begin
    return owner.provider /= null and then owner.provider.lifecycle_state.has_fault;
  end diagnostic_has_fault;

  procedure reset_diagnostics_for_test (owner : in out Provider_Owner) is
  begin
    if owner.provider = null then
      raise Program_Error with
        "Skia Text Layout Provider Owner is not initialized";
    end if;
    owner.provider.lifecycle_state.reset_diagnostics;
  end reset_diagnostics_for_test;


end Guiyom.Text_Layout.Skia;
