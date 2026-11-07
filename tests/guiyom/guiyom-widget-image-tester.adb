-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Image.Prepared;
-- ============================================================================
-- guiyom-widget-image-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Resources;
with Guiyom.Render_Resources.Tester;
with Skia.Image;
with Skia.SVGDOM;

package body Guiyom.Widget.Image.Tester is

  use type Guiyom.Render_Resources.Image_Kind;
  use type System.Address;

  function native_reference_is_unique_for_test
    (handle : System.Address;
     is_svg : Boolean) return Boolean is
  begin
    if is_svg then
      return Standard.Skia.SVGDOM.unique (Standard.Skia.SVGDOM.Handle(handle));
    end if;
    return Standard.Skia.Image.unique (Standard.Skia.Image.Handle(handle));
  end native_reference_is_unique_for_test;

  function resource_reference_count_for_test (self : in out Object'class)
  return Natural
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := Guiyom.Render_Resources.Tester.reference_count (self.resource);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end resource_reference_count_for_test;

  procedure capture_native_reference_state_for_test
    (self      : in out Object'class;
     available : out Boolean;
     is_svg    : out Boolean;
     unique    : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
    view  : Guiyom.Render_Resources.Image_Resource_View;
  begin
    self.acquire (token);
    begin
      view      := Guiyom.Render_Resources.snapshot (self.resource);
      available := view.handle /= System.NULL_ADDRESS;
      is_svg    := available and then
        view.kind = Guiyom.Render_Resources.SVG_Image;
      if available then
        unique := native_reference_is_unique_for_test (view.handle, is_svg);
      else
        unique := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_native_reference_state_for_test;


  function capture_for_test (self : in out Object'class) return Scalar_State is
    token : Guiyom.Widget.Lock_Token;
    value : Scalar_State;
  begin
    self.acquire (token);
    value := (self.binding_revision, self.resource_revision,
              self.orig_w, self.orig_h);
    Guiyom.Widget.release (token);
    return value;
  end capture_for_test;

  procedure set_for_test
    (self : in out Object'class;
     value : Scalar_State;
     fail_after_publish : Boolean := False)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    self.binding_revision := value.binding_revision;
    self.resource_revision := value.resource_revision;
    self.orig_w := value.original_width;
    self.orig_h := value.original_height;
    Guiyom.Widget.release (token);
    if fail_after_publish then
      raise Program_Error with "Image test post-publication cleanup failure";
    end if;
  end set_for_test;
  function cache_current_for_test
    (self : not null Image_Access;
     boundary : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    token : Guiyom.Widget.Lock_Token;
    current : Boolean;
  begin
    boundary.acquire (token);
    begin
      current := Guiyom.Widget.Image.Prepared.cache_current_locked
        (self, Guiyom.Widget.Object(self.all).parent, boundary,
         ancestor_visible => True);
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
    return current;
  end cache_current_for_test;
end Guiyom.Widget.Image.Tester;
