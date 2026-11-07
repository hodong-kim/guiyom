-- ============================================================================
-- guiyom-widget-label-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Reference_Provider;
with Guiyom.Widget.Tester;
with Guiyom.Widget.Label.Presentation;

package body Guiyom.Widget.Label.Tester is

  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  procedure capture_theme_cache_for_test
    (self     : in out Object;
     valid    : out Boolean;
     revision : out Guiyom.Theme.Revision)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      valid    := self.theme_cache_valid;
      revision := self.seen_theme_revision;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_theme_cache_for_test;

  procedure capture_layout_state_for_test
    (self         : in out Object;
     text_color   : out Guiyom.Color_RGBA;
     font         : out Guiyom.Fonts.Description;
     layout_ready : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.layout_cleanup_failed then
        raise Program_Error with
          "Label fixture cannot inspect ambiguous layout";
      end if;
      layout_ready := self.layout /= null;
      if layout_ready then
        text_color := self.layout.get_text_color;
        font       := self.layout.get_font_description;
      else
        text_color := Guiyom.COLOR_TRANSPARENT;
        font       := Guiyom.Theme.default_definition.typography.default_font;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_state_for_test;

  procedure capture_presentation_state_for_test
    (self           : in out Object;
     request        : out Guiyom.Fonts.Size_Request;
     weight_present : out Boolean;
     weight          : out Guiyom.Fonts.Weight;
     alignment       : out Horizontal_Alignment)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      request        := self.font_size_request;
      weight_present := self.font_weight_override_present;
      weight          := self.font_weight_override;
      alignment       := self.alignment;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_presentation_state_for_test;

  procedure capture_text_presentation_state_for_test
    (self          : in out Object;
     color_present : out Boolean;
     color         : out Guiyom.Color_RGBA;
     underline     : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      color_present := self.text_color_override_present;
      color         := self.text_color_override;
      underline     := self.underline;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_text_presentation_state_for_test;

  procedure capture_layout_underline_for_test
    (self         : in out Object;
     underline    : out Boolean;
     layout_ready : out Boolean)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.layout_cleanup_failed then
        raise Program_Error with
          "Label fixture cannot inspect ambiguous layout";
      end if;
      layout_ready := self.layout /= null;
      if layout_ready then
        underline := self.layout.get_underline;
      else
        underline := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end capture_layout_underline_for_test;

  function layout_width_for_test (self : in out Object) return Guiyom.Coord
  is
    token : Guiyom.Widget.Lock_Token;
    width : Guiyom.Coord;
  begin
    self.acquire (token);
    begin
      if self.layout_cleanup_failed or else self.layout = null then
        raise Program_Error with "Label fixture has no inspectable layout";
      end if;
      width := self.layout.get_max_width;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return width;
  end layout_width_for_test;

  function layout_factory_for_test (self : in out Object)
  return Guiyom.Text_Layout_Factory.Factory_Access
  is
    token : Guiyom.Widget.Lock_Token;
    factory : Guiyom.Text_Layout_Factory.Factory_Access;
  begin
    self.acquire (token);
    factory := self.layout_factory;
    Guiyom.Widget.release (token);
    return factory;
  end layout_factory_for_test;

  procedure set_correlated_size_theme_for_test
    (self    : in out Object;
     root    : Guiyom.Widget.Widget_Access;
     theme   : Guiyom.Theme.Definition;
     request : Guiyom.Fonts.Size_Request)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Theme.validate (theme);
    Guiyom.Fonts.validate (request);
    self.acquire (token);
    begin
      if token.target /= root then
        raise Program_Error with "Correlated fixture requires exact root";
      end if;
      self.font_size_request := request;
      -- Readers must wait even while the pair is temporarily incomplete.
      delay 0.0;
      Guiyom.Widget.Tester.set_root_theme_for_test (root, theme);
      self.invalidate_theme_cache_locked;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end set_correlated_size_theme_for_test;

  procedure settle_reference_cleanup_failure_for_test
    (self : in out Object)
  is
    token : Guiyom.Widget.Lock_Token;
    factory : constant Guiyom.Text_Layout_Factory.Factory_Access :=
      Guiyom.Text_Layout.Reference_Provider.get_factory;
  begin
    self.acquire (token);
    begin
      if (self.layout_cleanup_failed and then self.layout_factory /= factory)
        or else (self.pending_layout_cleanup_failed and then
                 self.pending_layout_factory /= factory)
      then
        raise Program_Error with
          "Only predestructive fixture faults may settle";
      end if;
      if self.layout_cleanup_failed or else
         self.pending_layout_cleanup_failed
      then
        if self.layout_cleanup_failed = self.pending_layout_cleanup_failed
          or else Guiyom.Text_Layout.Reference_Provider.diagnostics.
            predestructive_destroy_failures /= 1
        then
          raise Program_Error with
            "Fixture settlement requires one proven predestructive fault";
        end if;
        self.layout_cleanup_failed := False;
        self.pending_layout_cleanup_failed := False;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end settle_reference_cleanup_failure_for_test;

  procedure settle_known_pending_cleanup_for_test
    (self              : in out Object;
     factory           : Guiyom.Text_Layout_Factory.Factory_Access;
     known_live_layout : Guiyom.Text_Layout.Layout_Access)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if factory = null or else known_live_layout = null or else
         self.layout /= null or else self.layout_cleanup_failed or else
         not self.pending_layout_cleanup_failed or else
         self.pending_layout_factory /= factory or else
         self.pending_layout /= known_live_layout
      then
        raise Program_Error with "Pending fixture ownership proof mismatch";
      end if;
      self.pending_layout_cleanup_failed := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end settle_known_pending_cleanup_for_test;

  procedure capture_measurement_revision_for_test
    (self : in out Object; raw, measurement : out Interfaces.Unsigned_64)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      require_live_locked(self);
      require_layout_ownership_locked(self);
      raw := self.layout_input_revision;
      measurement := Guiyom.Widget.Label.Presentation.measurement_revision_locked(self);
    exception when others =>
      Guiyom.Widget.release(token);
      raise;
    end;
    Guiyom.Widget.release(token);
  end capture_measurement_revision_for_test;

end Guiyom.Widget.Label.Tester;
