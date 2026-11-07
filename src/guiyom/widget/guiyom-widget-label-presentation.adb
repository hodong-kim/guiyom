-- ============================================================================
-- guiyom-widget-label-presentation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Text_Layout.Numeric_Evidence;

package body Guiyom.Widget.Label.Presentation is
  use type Interfaces.Unsigned_64;
  use type Guiyom.Text_Layout.Layout_Access;
  procedure configure_numeric_evidence (self : in out Object'Class) is
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire(token);
    begin
      require_live_locked(self);
      require_layout_ownership_locked(self);
      if token.target = null or else
         token.target.all in Guiyom.Widget.Root_Endpoint'Class or else
         token.target.parent /= null or else self.numeric_evidence_required
      then
        raise Program_Error with "Label numeric evidence requires private one-time construction";
      end if;
      Guiyom.Widget.advance_layout_revision_locked(self);
      self.numeric_evidence_required := True;
      self.legacy_text_dirty := True;
      self.theme_cache_valid := False;
      self.prepared_cache_valid := False;
      self.prepared_measurement_only_valid := False;
      if self.layout /= null then
        Guiyom.Text_Layout.Numeric_Evidence.set_required(self.layout.all, True);
      end if;
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
    self.invalidate_layout;
  end configure_numeric_evidence;

  procedure query_numeric_bound_locked
    (self : Object; bound : out Guiyom.Coord;
     paragraph_extents : out Guiyom.Text_Layout.Extents;
     alignment : out Guiyom.Widget.Label.Horizontal_Alignment) is
    use type Guiyom.Text_Layout_Factory.Factory_Access;
  begin
    require_live_locked(self);
    require_layout_ownership_locked(self);
    bound := -1;
    paragraph_extents := (0, 0);
    alignment := self.alignment;
    if not self.numeric_evidence_required or else self.legacy_text_dirty or else
       not self.theme_cache_valid or else self.layout = null or else
       self.pending_layout /= null or else self.pending_layout_factory /= null or else
       self.layout_factory = null or else self.layout_factory /= self.text_layout_factory
    then
      return;
    end if;
    Guiyom.Text_Layout.Numeric_Evidence.query_bound(self.layout.all, bound, paragraph_extents);
  end query_numeric_bound_locked;

  function measurement_revision_locked (self : Object)
    return Interfaces.Unsigned_64
  is
    raw : Interfaces.Unsigned_64;
  begin
    require_live_locked(self);
    require_layout_ownership_locked(self);
    raw := Guiyom.Widget.Object(self).layout_input_revision;
    if raw = Interfaces.Unsigned_64'Last then
      return raw;
    elsif self.owned_color_last_revision = raw then
      return self.owned_color_base_revision;
    else
      return raw;
    end if;
  end measurement_revision_locked;

  procedure set_owned_text_color
    (self : in out Object; color : Guiyom.Color_RGBA) is
  begin
    project_text_color (self, color);
  end set_owned_text_color;
end Guiyom.Widget.Label.Presentation;
