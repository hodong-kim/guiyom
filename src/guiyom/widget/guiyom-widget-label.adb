-- ============================================================================
-- guiyom-widget-label.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Text_Layout.Numeric_Evidence;

package body Guiyom.Widget.Label is

  use type Ada.Strings.Unbounded.Unbounded_String;
  use type Clair.Status.Code;
  use type Interfaces.Unsigned_64;
  use type Guiyom.Boundary_Lifetime.Generation;
  use type Guiyom.Text_Layout.Layout_Access;
  use type Guiyom.Text_Layout.Wrap_Mode;
  use type Guiyom.Fonts.Description;
  use type Guiyom.Fonts.Size_Request;
  use type Guiyom.Fonts.Weight;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Theme.Revision;
  use type Guiyom.Text_Layout_Factory.Factory_Access;

  function configured_font_locked
    (self   : Object;
     theme  : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Guiyom.Fonts.Description
  is
    font : Guiyom.Fonts.Description := theme.typography.default_font;
  begin
    font.size := Guiyom.Theme.resolve_font_size
      (theme.typography, self.font_size_request);
    if self.font_weight_override_present then
      font.weight := self.font_weight_override;
    end if;

    return Guiyom.Fonts.scale_description
      (font, scales.text_scale_factor);
  end configured_font_locked;

  function configured_text_color_locked
    (self  : Object;
     theme : Guiyom.Theme.Definition) return Guiyom.Color_RGBA is
  begin
    if self.text_color_override_present then
      return self.text_color_override;
    end if;
    return theme.palette.Text;
  end configured_text_color_locked;

  procedure destroy_layout
    (factory : Guiyom.Text_Layout_Factory.Factory_Access;
     layout  : in out Guiyom.Text_Layout.Layout_Access)
  is
    status : Clair.Status.Code;
  begin
    if layout = null then
      return;
    end if;

    if factory = null then
      raise Program_Error with
        "Guiyom.Widget.Label: layout has no owning factory";
    end if;

    status := factory.destroy_layout (layout);
    if status /= Clair.Status.OK or else layout /= null then
      raise Program_Error with
        "Guiyom.Widget.Label: layout destruction failed";
    end if;
  end destroy_layout;

  procedure destroy_pending_layout (self : in out Object) is
  begin
    if self.pending_layout_cleanup_failed then
      raise Program_Error with
        "Guiyom.Widget.Label: pending cleanup cannot be retried";
    end if;

    self.pending_layout_cleanup_failed := True;
    destroy_layout
      (self.pending_layout_factory, self.pending_layout);
    self.pending_layout_cleanup_failed := False;
    self.pending_layout_factory := null;
  end destroy_pending_layout;

  procedure destroy_active_layout (self : in out Object) is
  begin
    if self.layout_cleanup_failed then
      raise Program_Error with
        "Guiyom.Widget.Label: active cleanup cannot be retried";
    end if;

    self.layout_cleanup_failed := True;
    destroy_layout (self.layout_factory, self.layout);
    self.layout_cleanup_failed := False;
  end destroy_active_layout;

  procedure require_layout_ownership_locked (self : Object'class) is
  begin
    if self.layout_cleanup_failed or else
       self.pending_layout_cleanup_failed or else self.paragraph_cleanup_failed
    then
      raise Program_Error with
        "Guiyom.Widget.Label: layout cleanup ownership is quarantined";
    end if;
  end require_layout_ownership_locked;

  procedure require_live_locked (self : Object'class) is
  begin
    if self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested
    then
      raise Program_Error with
        "Guiyom.Widget.Label: access requires a live Label";
    end if;
  end require_live_locked;

  procedure stage_configured_layout
    (self    : in out Object;
     factory : Guiyom.Text_Layout_Factory.Factory_Access;
     theme   : Guiyom.Theme.Definition;
     font    : Guiyom.Fonts.Description;
     width   : Guiyom.Coord;
     wrap    : Guiyom.Text_Layout.Wrap_Mode;
     shape   : Boolean := True)
  is
    status : Clair.Status.Code;
  begin
    require_layout_ownership_locked (self);
    if factory = null then
      raise Program_Error with
        "Guiyom.Widget.Label: null text layout factory";
    elsif self.pending_layout /= null or else
          self.pending_layout_factory /= null
    then
      raise Program_Error with
        "Guiyom.Widget.Label: pending layout ownership is not empty";
    end if;

    self.pending_layout_factory := factory;
    status                      := factory.create_layout (self.pending_layout);
    if status /= Clair.Status.OK or else self.pending_layout = null then
      if self.pending_layout = null then
        self.pending_layout_factory := null;
        if status = Clair.Status.OUT_OF_MEMORY then
          raise Storage_Error with
            "Guiyom.Widget.Label: text layout allocation failed";
        end if;
      end if;
      raise Program_Error with
        "Guiyom.Widget.Label: text layout creation failed";
    end if;

    Guiyom.Text_Layout.Numeric_Evidence.set_required
      (self.pending_layout.all, self.numeric_evidence_required);
    self.pending_layout.set_text (Ada.Strings.Unbounded.to_string (self.text));
    self.pending_layout.set_font_description (font);
    self.pending_layout.set_text_color
      (configured_text_color_locked (self, theme));
    self.pending_layout.set_underline (self.underline);
    self.pending_layout.set_max_width (width);
    self.pending_layout.set_wrap_mode (wrap);
    if shape then
      declare
        extents : constant Guiyom.Text_Layout.Extents :=
          self.pending_layout.get_extents;
      begin
        if extents.width < 0 or else extents.height < 0 then
          raise Program_Error with
            "Guiyom.Widget.Label: text layout returned negative extents";
        end if;
      end;
    end if;
  end stage_configured_layout;

  procedure commit_pending_layout
    (self     : in out Object;
     expected : Guiyom.Text_Layout_Factory.Factory_Access) is
  begin
    require_layout_ownership_locked (self);
    if self.layout /= null or else
       self.pending_layout = null or else
       self.pending_layout_factory = null or else
       self.pending_layout_factory /= expected
    then
      raise Program_Error with
        "Guiyom.Widget.Label: invalid pending layout commit";
    end if;

    self.layout                 := self.pending_layout;
    self.layout_factory         := self.pending_layout_factory;
    self.pending_layout         := null;
    self.pending_layout_factory := null;
  end commit_pending_layout;

  procedure synchronize_theme_cache
    (self          : in out Object;
     measure_width : Guiyom.Coord := -1;
     measuring     : Boolean := False)
  is
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
    font     : Guiyom.Fonts.Description;
    color    : Guiyom.Color_RGBA;
    boundary : Guiyom.Widget.Widget_Access;
    token    : Guiyom.Widget.Lock_Token;
    rebuild  : Boolean := False;
    previous_cache_valid : Boolean := False;
    width    : Guiyom.Coord := -1;
    wrap     : Guiyom.Text_Layout.Wrap_Mode;
  begin
    self.acquire (token);
    begin
      require_layout_ownership_locked (self);
      -- Only opted-in numeric consumers require failed synchronization to
      -- close old geometry evidence. Ordinary Labels retain the previous
      -- cache/revision until successful paragraph materialization, as before.
      previous_cache_valid := self.theme_cache_valid;
      if self.numeric_evidence_required then
        self.theme_cache_valid := False;
      end if;
      destroy_pending_layout (self);

      boundary := token.target;
      if boundary = null then
        raise Program_Error with
          "Guiyom.Widget.Label: Theme observation has no LCBS boundary";
      end if;

      boundary.all.capture_theme_locked (theme, revision);
      boundary.all.capture_scales_locked (scales);
      font  := configured_font_locked (self, theme, scales);
      color := configured_text_color_locked (self, theme);
      wrap := self.wrap_mode;

      if self.layout /= null then
        width := self.layout.get_max_width;
      end if;
      if measuring then
        width := measure_width;
      end if;

      if not self.legacy_text_dirty and then previous_cache_valid and then
         self.theme_cache_boundary = boundary and then
         self.seen_theme_revision = revision and then
         ((self.layout_factory = null and then self.layout = null) or else
          (self.layout_factory /= null and then self.layout /= null and then
           self.layout.get_font_description = font and then
           self.layout.get_max_width = width and then
           self.layout.get_wrap_mode = wrap and then
           self.layout.get_text_color = color and then
           self.layout.get_underline = self.underline))
      then
        self.theme_cache_valid := True;
        Guiyom.Widget.release (token);
        return;
      end if;

      if self.layout /= null and then self.layout_factory = null then
        raise Program_Error with
          "Guiyom.Widget.Label: cached layout has no owning factory";
      end if;

      rebuild :=
        self.layout_factory /= null and then
        (self.layout = null or else self.legacy_text_dirty or else
         self.layout.get_font_description /= font or else
         self.layout.get_wrap_mode /= wrap);

      if rebuild then
        begin
          stage_configured_layout
            (self, self.layout_factory, theme, font, width, wrap);

          -- Publish only a fully shaped candidate. An ambiguous old-layout
          -- release closes admission without retrying that ownership token.
          destroy_active_layout (self);
          commit_pending_layout (self, self.layout_factory);
        exception
          when failure : others =>
            begin
              destroy_pending_layout (self);
            exception
              when others =>
                null;
            end;
            Ada.Exceptions.reraise_occurrence (failure);
        end;
      elsif self.layout /= null then
        Guiyom.Text_Layout.Numeric_Evidence.set_required
          (self.layout.all, self.numeric_evidence_required);
        self.layout.set_max_width (width);
        if self.layout.get_text_color /= color then
          self.layout.set_text_color (color);
        end if;
        if self.layout.get_underline /= self.underline then
          self.layout.set_underline (self.underline);
        end if;
        declare
          extents : constant Guiyom.Text_Layout.Extents :=
            self.layout.get_extents;
        begin
          if extents.width < 0 or else extents.height < 0 then
            raise Program_Error with
              "Guiyom.Widget.Label: text layout returned negative extents";
          end if;
        end;
      end if;

      self.theme_cache_boundary := boundary;
      self.seen_theme_revision  := revision;
      self.theme_cache_valid    := True;
      self.legacy_text_dirty    := False;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end synchronize_theme_cache;

  overriding procedure invalidate_theme_cache_locked (self : in out Object) is
  begin
    self.theme_cache_valid    := False;
    self.theme_cache_boundary := null;
    self.prepared_cache_valid := False;
  end invalidate_theme_cache_locked;

  function create
    (text    : String;
     factory : Guiyom.Text_Layout_Factory.Factory_Access := null;
     wrap    : Guiyom.Text_Layout.Wrap_Mode := Guiyom.Text_Layout.Word)
  return Label_Access
  is
    new_label : constant Label_Access := new Object;
    widget    : Guiyom.Widget.Widget_Access;
  begin
    new_label.text := Ada.Strings.Unbounded.to_unbounded_string (text);
    new_label.wrap_mode := wrap;

    if factory /= null then
      Guiyom.Widget.bind_text_layout_factory
        (Guiyom.Widget.Object'class(new_label.all), factory);
    end if;

    return new_label;
  exception
    when failure : others =>
      widget := Guiyom.Widget.Widget_Access(new_label);
      begin
        Guiyom.Widget.destroy (widget);
      exception
        when others =>
          null;
      end;
      Ada.Exceptions.reraise_occurrence (failure);
  end create;

  procedure set_wrap_mode
    (self : in out Object;
     wrap : Guiyom.Text_Layout.Wrap_Mode)
  is
    self_ref : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
    token    : Guiyom.Widget.Lock_Token;
    changed  : Boolean := False;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Label: wrap mutation requires a live Label";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if self.wrap_mode /= wrap then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.wrap_mode := wrap;
        self.legacy_text_dirty := True;
        self.invalidate_theme_cache_locked;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        retained := False;
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_wrap_mode;

  procedure set_text
    (self : in out Object;
     text  : String)
  is
    new_text : constant Ada.Strings.Unbounded.Unbounded_String :=
      Ada.Strings.Unbounded.to_unbounded_string (text);
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if self.text /= new_text then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.text := new_text;
        if self.prepared_mode then
          self.legacy_text_dirty := True;
        elsif self.layout /= null then
          self.layout.set_text (text);
        end if;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_text;

  procedure set_font_size_request
    (self    : in out Object'class;
     request : Guiyom.Fonts.Size_Request)
  is
    self_ref : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
    token    : Guiyom.Widget.Lock_Token;
    changed  : Boolean := False;
    retained : Boolean := False;
  begin
    Guiyom.Fonts.validate (request);

    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Label: font size mutation requires a live Label";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if self.font_size_request /= request then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.font_size_request := request;
        self.invalidate_theme_cache_locked;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;

    retained := False;
    Guiyom.Widget.release_live (self_ref);
  exception
    when others =>
      if retained then
        retained := False;
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end set_font_size_request;

  procedure set_font_size
    (self : in out Object'class;
     size : Guiyom.Coord) is
  begin
    set_font_size_request (self, (mode => Guiyom.Fonts.Numeric, size => size));
  end set_font_size;

  procedure set_font_size
    (self : in out Object'class;
     size : Guiyom.Fonts.Semantic_Size) is
  begin
    set_font_size_request (self, (mode => Guiyom.Fonts.Named, name => size));
  end set_font_size;

  procedure reset_font_size (self : in out Object'class) is
  begin
    set_font_size_request (self, (mode => Guiyom.Fonts.Theme_Default));
  end reset_font_size;

  function get_font_size_request (self : in out Object'class)
  return Guiyom.Fonts.Size_Request
  is
    self_ref : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
    token    : Guiyom.Widget.Lock_Token;
    request  : Guiyom.Fonts.Size_Request;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Label: font size query requires a live Label";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      request := self.font_size_request;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return request;
  exception
    when others =>
      if retained then
        retained := False;
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_font_size_request;

  function get_resolved_font_size (self : in out Object'class)
  return Guiyom.Coord
  is
    self_ref : constant Guiyom.Widget.Widget_Access := self'unchecked_access;
    token    : Guiyom.Widget.Lock_Token;
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    size     : Guiyom.Coord;
    retained : Boolean := False;
  begin
    retained := Guiyom.Widget.retain_live (self_ref);
    if not retained then
      raise Program_Error with
        "Guiyom.Widget.Label: font size query requires a live Label";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      if token.target = null then
        raise Program_Error with
          "Guiyom.Widget.Label: Theme observation has no LCBS boundary";
      end if;
      token.target.all.capture_theme_locked (theme, revision);
      size := Guiyom.Theme.resolve_font_size
        (theme.typography, self.font_size_request);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    retained := False;
    Guiyom.Widget.release_live (self_ref);
    return size;
  exception
    when others =>
      if retained then
        retained := False;
        Guiyom.Widget.release_live (self_ref);
      end if;
      raise;
  end get_resolved_font_size;

  procedure set_font_weight
    (self   : in out Object;
     weight : Guiyom.Fonts.Weight)
  is
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
  begin
    if not weight'valid then
      raise Constraint_Error with
        "Guiyom.Widget.Label: invalid font weight";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if not self.font_weight_override_present or else
         self.font_weight_override /= weight
      then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.font_weight_override_present := True;
        self.font_weight_override         := weight;
        self.invalidate_theme_cache_locked;
        changed := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      Guiyom.Widget.Object'class(self).invalidate_layout;
    end if;
  end set_font_weight;

  procedure project_text_color
    (self : in out Object; color : Guiyom.Color_RGBA)
  is
    token : Guiyom.Widget.Lock_Token;
    previous_revision : Interfaces.Unsigned_64;
  begin
    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if not self.text_color_override_present or else
         self.text_color_override /= color
      then
        previous_revision := Guiyom.Widget.Object(self).layout_input_revision;
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.text_color_override_present := True;
        self.text_color_override := color;
        self.theme_cache_valid := False;
        -- All fallible ownership/admission checks precede these scalar writes.
        -- Publish continuity last; raw resource freshness remains unchanged.
        if self.owned_color_last_revision /= previous_revision then
          self.owned_color_base_revision := previous_revision;
        end if;
        self.owned_color_last_revision := Guiyom.Widget.Object(self).layout_input_revision;
      end if;
    exception
      when others => Guiyom.Widget.release (token); raise;
    end;
    Guiyom.Widget.release (token);
  end project_text_color;

  procedure set_text_color
    (self  : in out Object;
     color : Guiyom.Color_RGBA)
  is
    token    : Guiyom.Widget.Lock_Token;
    changed  : Boolean := False;
    deferred : Boolean := False;
  begin
    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if not self.text_color_override_present or else
         self.text_color_override /= color
      then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.text_color_override_present := True;
        self.text_color_override         := color;
        if not self.prepared_mode and then self.layout /= null then
          self.layout.set_text_color (color);
        end if;
        changed := True;
        deferred := self.prepared_mode;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      if deferred then
        Guiyom.Widget.Object'class(self).invalidate_layout;
      else
        self.repaint;
      end if;
    end if;
  end set_text_color;

  procedure set_underline
    (self  : in out Object;
     state : Boolean)
  is
    token    : Guiyom.Widget.Lock_Token;
    changed  : Boolean := False;
    deferred : Boolean := False;
  begin
    self.acquire (token);
    begin
      require_live_locked (self);
      require_layout_ownership_locked (self);
      if self.underline /= state then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.underline := state;
        if not self.prepared_mode and then self.layout /= null then
          self.layout.set_underline (state);
        end if;
        changed := True;
        deferred := self.prepared_mode;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      if deferred then
        Guiyom.Widget.Object'class(self).invalidate_layout;
      else
        self.repaint;
      end if;
    end if;
  end set_underline;

  procedure set_horizontal_alignment
    (self      : in out Object;
     alignment : Horizontal_Alignment)
  is
    token    : Guiyom.Widget.Lock_Token;
    changed  : Boolean := False;
    deferred : Boolean := False;
  begin
    if not alignment'valid then
      raise Constraint_Error with
        "Guiyom.Widget.Label: invalid horizontal alignment";
    end if;

    self.acquire (token);
    begin
      require_live_locked (self);
      if self.alignment /= alignment then
        Guiyom.Widget.advance_layout_revision_locked (self);
        self.prepared_cache_valid := False;
        self.alignment := alignment;
        changed := True;
        deferred := self.prepared_mode;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      if deferred then
        Guiyom.Widget.Object'class(self).invalidate_layout;
      else
        self.repaint;
      end if;
    end if;
  end set_horizontal_alignment;

  overriding procedure on_text_layout_factory_changed
    (self     : in out Object;
     previous : Guiyom.Text_Layout_Factory.Factory_Access;
     current  : Guiyom.Text_Layout_Factory.Factory_Access)
  is
    width : Guiyom.Coord := -1;
    wrap  : constant Guiyom.Text_Layout.Wrap_Mode := self.wrap_mode;
  begin
    require_layout_ownership_locked (self);
    self.prepared_cache_valid := False;
    if self.layout /= null and then previous /= self.layout_factory then
      raise Program_Error with
        "Guiyom.Widget.Label: text layout factory ownership mismatch";
    end if;

    -- Factory rebinding is still an explicit legacy provider path under LCBS.
    -- Retire the cached token before losing the old factory/provider owner;
    -- an invalid cache must not keep an unrelated Runtime alive indefinitely.
    -- Claim before clear: an ambiguous release is never destructively retried.
    self.paragraph_cleanup_failed := True;
    Guiyom.Render_Resources.clear (self.prepared_paragraph);
    self.paragraph_cleanup_failed := False;

    destroy_pending_layout (self);

    if self.layout /= null then
      width := self.layout.get_max_width;
    end if;

    if current /= null then
      begin
        declare
          theme  : constant Guiyom.Theme.Definition := self.get_theme;
          scales : constant Guiyom.Scale_Set := self.get_scales;
          font   : constant Guiyom.Fonts.Description :=
            configured_font_locked (self, theme, scales);
        begin
          stage_configured_layout
            (self, current, theme, font, width, wrap,
             shape => self.layout /= null);
        end;
      exception
        when failure : others =>
          begin
            destroy_pending_layout (self);
          exception
            when others =>
              null;
          end;
          Ada.Exceptions.reraise_occurrence (failure);
      end;
    end if;

    begin
      destroy_active_layout (self);
    exception
      when failure : others =>
        begin
          destroy_pending_layout (self);
        exception
          when others =>
            null;
        end;
        Ada.Exceptions.reraise_occurrence (failure);
    end;

    if current = null then
      self.layout_factory := null;
    else
      commit_pending_layout (self, current);
    end if;
    self.theme_cache_valid := False;
    self.legacy_text_dirty := False;
  end on_text_layout_factory_changed;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    layout : Guiyom.Text_Layout.Layout_Access;
    width  : Guiyom.Coord;
  begin
    -- Unsupported trees explicitly return to the legacy measuring contract.
    self.prepared_mode := False;
    self.prepared_cache_valid := False;
    self.prepared_measurement_only_valid := False;
    case constraints.horizontal.maximum.kind is
      when Guiyom.Finite =>
        width := Guiyom.Coord(constraints.horizontal.maximum.value);
      when Guiyom.Unbounded =>
        width := -1;
    end case;
    synchronize_theme_cache (self, width, measuring => True);
    layout := self.layout;

    if layout = null then
      return (minimum   => (width => 0, height => 0),
              preferred => (width => 0, height => 0));
    end if;

    declare
      extents : constant Guiyom.Text_Layout.Extents := layout.get_extents;
      size    : constant Guiyom.Size :=
        (width  => Guiyom.Widget.to_extent (extents.width),
         height => Guiyom.Widget.to_extent (extents.height));
    begin
      return (minimum => size, preferred => size);
    end;
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (self, allocated_rect);
  begin
    null;
  end on_arrange;

  function prepared_cache_current_locked (self : Object) return Boolean is
    theme    : Guiyom.Theme.Definition;
    revision : Guiyom.Theme.Revision;
    scales   : Guiyom.Scale_Set;
  begin
    if not self.prepared_mode or else not self.prepared_cache_valid or else
       self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       self.reclaim_requested or else self.theme_cache_boundary = null or else
       self.cached_lock_target /= self.theme_cache_boundary or else
       self.cached_lock_generation /= self.prepared_generation or else
       self.layout_input_revision = Interfaces.Unsigned_64'last or else
       self.layout_input_revision /= self.prepared_input_revision or else
       self.text_layout_factory /= self.layout_factory
    then
      return False;
    end if;
    self.theme_cache_boundary.all.capture_theme_locked (theme, revision);
    self.theme_cache_boundary.all.capture_scales_locked (scales);
    return revision = self.seen_theme_revision and then
      scales = self.prepared_scales;
  end prepared_cache_current_locked;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch)
  is
    extents  : Guiyom.Text_Layout.Extents;
    surplus  : Guiyom.Coord := 0;
    target_x : Guiyom.Coord := 0;
    target_y : Guiyom.Coord;
    resource : Guiyom.Render_Resources.Paragraph_Reference;
  begin
    -- Widget.draw already holds the exact effective boundary. Prepared draws
    -- only copy a cached ownership token, never call the shaping provider.
    if self.prepared_mode then
      if not prepared_cache_current_locked (self) then
        raise Program_Error with
          "Guiyom.Widget.Label: stale prepared paragraph cannot be drawn";
      end if;
      if Guiyom.Render_Resources.is_null (self.prepared_paragraph) then
        return;
      end if;
      extents := self.prepared_extents;
    else
      synchronize_theme_cache (self);
      if self.layout = null then
        return;
      end if;
      extents := self.layout.get_extents;
    end if;

    if extents.width < 0 or else extents.height < 0 then
      raise Program_Error with
        "Guiyom.Widget.Label: text layout returned negative extents";
    end if;
    target_y := (self.height - extents.height) / 2;
    if extents.width < self.width then
      surplus := self.width - extents.width;
    end if;
    case self.alignment is
      when Leading  => target_x := 0;
      when Center   => target_x := surplus / 2;
      when Trailing => target_x := surplus;
    end case;
    if self.prepared_mode then
      Guiyom.Render_Resources.acquire (self.prepared_paragraph, resource);
    else
      self.layout.retain_paragraph_resource (resource);
    end if;
    Guiyom.Render_Commands.append_draw_paragraph
      (batch, resource, target_x, target_y);
    Guiyom.Render_Resources.clear (resource);
  exception
    when others =>
      Guiyom.Render_Resources.clear (resource);
      raise;
  end on_draw;

  overriding procedure on_finalize_owned_resources (self : in out Object)
  is
    token                    : Guiyom.Widget.Lock_Token;
    layout_snapshot          : Guiyom.Text_Layout.Layout_Access := null;
    factory_snapshot         :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    pending_snapshot         : Guiyom.Text_Layout.Layout_Access := null;
    pending_factory_snapshot :
      Guiyom.Text_Layout_Factory.Factory_Access := null;
    first_failure            : Ada.Exceptions.Exception_Occurrence;
    cleanup_failed           : Boolean := False;
    layout_failed            : Boolean := False;
    pending_failed           : Boolean := False;
    quarantined              : Boolean := False;
    paragraph_attempt        : Boolean := False;

    procedure remember_failure (failure : Ada.Exceptions.Exception_Occurrence)
    is
    begin
      if not cleanup_failed then
        Ada.Exceptions.save_occurrence (first_failure, failure);
        cleanup_failed := True;
      end if;
    end remember_failure;
  begin
    self.acquire (token);
    begin
      quarantined :=
        self.layout_cleanup_failed or else
        self.pending_layout_cleanup_failed or else self.paragraph_cleanup_failed;
      paragraph_attempt := not self.paragraph_cleanup_failed;
      if paragraph_attempt then
        self.paragraph_cleanup_failed := True;
      end if;
      if not self.layout_cleanup_failed then
        layout_snapshot     := self.layout;
        factory_snapshot    := self.layout_factory;
        self.layout         := null;
        self.layout_factory := null;
      end if;
      if not self.pending_layout_cleanup_failed then
        pending_snapshot            := self.pending_layout;
        pending_factory_snapshot    := self.pending_layout_factory;
        self.pending_layout         := null;
        self.pending_layout_factory := null;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if paragraph_attempt then
      begin
        Guiyom.Render_Resources.clear (self.prepared_paragraph);
        self.acquire (token);
        self.paragraph_cleanup_failed := False;
        Guiyom.Widget.release (token);
      exception
        when failure : others =>
          remember_failure (failure);
      end;
    end if;

    begin
      destroy_layout (pending_factory_snapshot, pending_snapshot);
    exception
      when failure : others =>
        pending_failed := True;
        remember_failure (failure);
    end;

    begin
      destroy_layout (factory_snapshot, layout_snapshot);
    exception
      when failure : others =>
        layout_failed := True;
        remember_failure (failure);
    end;

    if pending_snapshot /= null or else layout_snapshot /= null or else
       pending_failed or else layout_failed
    then
      self.acquire (token);
      begin
        if pending_snapshot /= null or else pending_failed then
          self.pending_layout         := pending_snapshot;
          self.pending_layout_factory := pending_factory_snapshot;
          self.pending_layout_cleanup_failed := pending_failed;
        end if;
        if layout_snapshot /= null or else layout_failed then
          self.layout         := layout_snapshot;
          self.layout_factory := factory_snapshot;
          self.layout_cleanup_failed := layout_failed;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);
    end if;

    if cleanup_failed then
      Ada.Exceptions.reraise_occurrence (first_failure);
    elsif quarantined then
      raise Program_Error with
        "Guiyom.Widget.Label: quarantined layout cleanup remains incomplete";
    end if;
  end on_finalize_owned_resources;

end Guiyom.Widget.Label;
