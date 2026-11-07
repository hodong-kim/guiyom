-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Guiyom.Widget.Scroll_Viewport.Prepared;
with Guiyom.Widget.Scroll_Bar.Prepared;

package body Guiyom.Widget.Scroll_Area.Prepared is
  use type Ada.Containers.Count_Type;
  use type Guiyom.Widget.Scroll_Viewport.Scroll_Viewport_Access;
  use type Guiyom.Widget.Scroll_Bar.Scroll_Bar_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  procedure configure_content_projection
    (self : in out Object'Class; content : not null Guiyom.Widget.Widget_Access)
  is
    token, viewport_token : Guiyom.Widget.Lock_Token;
    viewport_locked : Boolean := False;
  begin
    self.acquire(token);
    begin
      if token.target = null or else
         token.target.all in Guiyom.Widget.Root_Endpoint'Class or else
         token.target.parent /= null or else
         self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.constructing or else self.children.length /= 3 or else
         self.viewport = null or else self.horizontal_bar = null or else
         self.vertical_bar = null or else
         self.children(1) /= Guiyom.Widget.Widget_Access(self.viewport) or else
         self.children(2) /= Guiyom.Widget.Widget_Access(self.horizontal_bar) or else
         self.children(3) /= Guiyom.Widget.Widget_Access(self.vertical_bar)
      then
        raise Program_Error with "Content projection requires unpublished complete Area";
      end if;
      Guiyom.Widget.try_acquire_on_boundary
        (self.viewport.all, token.target, viewport_token, viewport_locked);
      if not viewport_locked then
        raise Program_Error with "Content projection viewport boundary mismatch";
      end if;
      Guiyom.Widget.Scroll_Viewport.Prepared.configure_content_projection
        (self.viewport.all, content);
      viewport_locked := False;
      Guiyom.Widget.release(viewport_token);
    exception
      when others =>
        if viewport_locked then Guiyom.Widget.release(viewport_token); end if;
        Guiyom.Widget.release(token);
        raise;
    end;
    Guiyom.Widget.release(token);
  end configure_content_projection;

  procedure configure_manual_commit
    (self : in out Object'Class;
     callback : not null Guiyom.Widget.Scroll.Prepared.Manual_Commit_Callback)
  is
    token : Guiyom.Widget.Lock_Token;
    owner : constant Guiyom.Widget.Widget_Access :=
      Guiyom.Widget.Widget_Access'(self'unchecked_access);
  begin
    self.acquire(token);
    begin
      if token.target /= owner or else self.parent /= null or else
         self.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         self.constructing or else self.children.length /= 3 or else
         self.viewport = null or else self.horizontal_bar = null or else
         self.vertical_bar = null or else
         self.children(1) /= Guiyom.Widget.Widget_Access(self.viewport) or else
         self.children(2) /= Guiyom.Widget.Widget_Access(self.horizontal_bar) or else
         self.children(3) /= Guiyom.Widget.Widget_Access(self.vertical_bar)
      then
        raise Program_Error with "Manual scroll binding requires detached complete Area";
      end if;
      Guiyom.Widget.Scroll_Viewport.Prepared.configure_manual_commit_locked
        (self.viewport.all, owner, callback);
      Guiyom.Widget.Scroll_Bar.Prepared.configure_manual_commit_locked
        (self.horizontal_bar.all, owner, callback);
      Guiyom.Widget.Scroll_Bar.Prepared.configure_manual_commit_locked
        (self.vertical_bar.all, owner, callback);
    exception
      when others => Guiyom.Widget.release(token); raise;
    end;
    Guiyom.Widget.release(token);
  end configure_manual_commit;

  function ensure_visible
    (self : in out Object'Class;
     target : not null Guiyom.Widget.Widget_Access;
     only_if_focused : Boolean;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     current : not null access function return Boolean) return Boolean is
  begin
    return update_offsets_internal(self, target, only_if_focused, current, expected_boundary);
  end ensure_visible;
  function move_pages
    (self : in out Object'Class;
     horizontal, vertical : Guiyom.Coord;
     expected_boundary : not null Guiyom.Widget.Widget_Access;
     current : not null access function return Boolean;
     committed : access procedure := null) return Boolean is
  begin
    return update_offsets_internal(self, null, False, current, expected_boundary,
      Page_Offsets, horizontal, vertical, committed);
  end move_pages;
end Guiyom.Widget.Scroll_Area.Prepared;
