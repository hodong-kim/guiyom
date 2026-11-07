-- ============================================================================
-- shared_link_smoke.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom;
with Guiyom.Fonts;
with Guiyom.DnD;
with Guiyom.Session;
with Guiyom.Widget;
with Guiyom.Widget.Label;
with Guiyom.Widget.Frame;
with Guiyom.Widget.Drag_Surface;
with Guiyom.Widget.Layout.Form;

procedure Shared_Link_Smoke is
  use type Guiyom.Coord;
  use type Guiyom.Physical_Coord;
  use type Guiyom.Session.Session_Lifecycle_State;
  use type Guiyom.Fonts.Size_Request;
  use type Guiyom.Widget.Widget_Access;
  use type Guiyom.Widget.Border_Policy;
  use type Guiyom.Widget.Border_Surface_Kind;

  procedure Initialize;
  pragma Import (C, Initialize, "guiyom_init");

  procedure Finalize;
  pragma Import (C, Finalize, "guiyom_finalize");

  procedure check_semantic_label_sizes is
    label : Guiyom.Widget.Label.Label_Access;
    owner : Guiyom.Widget.Widget_Access := null;
    baseline : Guiyom.Coord;
    cleanup_attempted : Boolean := False;
    RATIOS : constant array (Guiyom.Fonts.Semantic_Size) of
      Guiyom.Rational_Scale :=
        [(3, 5), (3, 4), (7, 8), (1, 1), (5, 4), (3, 2), (2, 1)];
  begin
    label := Guiyom.Widget.Label.create ("Shared semantic font smoke");
    owner := Guiyom.Widget.Widget_Access(label);
    baseline := label.get_resolved_font_size;
    if baseline <= 0 or else label.get_font_size_request /=
      (mode => Guiyom.Fonts.Theme_Default)
    then
      raise Program_Error with "unexpected detached Label default request";
    end if;

    for name in Guiyom.Fonts.Semantic_Size loop
      label.set_font_size (name);
      if label.get_font_size_request /=
        (mode => Guiyom.Fonts.Named, name => name) or else
        label.get_resolved_font_size /=
          Guiyom.Fonts.scale_size (baseline, RATIOS(name))
      then
        raise Program_Error with "unexpected shared semantic size resolution";
      end if;
    end loop;

    label.set_font_size (29);
    if label.get_font_size_request /=
      (mode => Guiyom.Fonts.Numeric, size => 29) or else
      label.get_resolved_font_size /= 29
    then
      raise Program_Error with "unexpected shared numeric size replacement";
    end if;
    label.set_font_size (Guiyom.Fonts.Medium);
    if label.get_font_size_request /=
      (mode => Guiyom.Fonts.Named, name => Guiyom.Fonts.Medium) or else
      label.get_resolved_font_size /= baseline
    then
      raise Program_Error with "unexpected shared named size replacement";
    end if;
    label.reset_font_size;
    if label.get_font_size_request /=
      (mode => Guiyom.Fonts.Theme_Default) or else
      label.get_resolved_font_size /= baseline
    then
      raise Program_Error with "unexpected shared size reset";
    end if;
    cleanup_attempted := True;
    Guiyom.Widget.destroy (owner);
  exception
    when failure : others =>
      if owner /= null and then not cleanup_attempted then
        begin
          Guiyom.Widget.destroy (owner);
        exception
          when others => null;
        end;
      end if;
      Ada.Exceptions.reraise_occurrence (failure);
  end check_semantic_label_sizes;

  procedure check_drag_surface is
    surface : Guiyom.Widget.Drag_Surface.Drag_Surface_Access;
    owner : Guiyom.Widget.Widget_Access := null;
    changed : Boolean;
    cleanup_attempted : Boolean := False;
    offer : constant Guiyom.DnD.Offer := Guiyom.DnD.make_text_offer("Shared DnD");
  begin
    surface := Guiyom.Widget.Drag_Surface.create("Shared drag surface");
    owner := Guiyom.Widget.Widget_Access(surface);
    surface.set_text("Shared drag surface updated");
    if surface.border_surface /= Guiyom.Widget.Painted_Border_Surface then
      raise Program_Error with "unexpected shared Drag_Surface border capability";
    end if;
    declare
      policy : constant Guiyom.Widget.Border_Policy :=
        (display => Guiyom.Widget.Border_Hidden,
         width => (Guiyom.Widget.Explicit_Border, 2),
         color => (Guiyom.Widget.Explicit_Border, (10, 20, 30, 128)));
    begin
      surface.set_border_policy(policy);
      if surface.get_border_policy /= policy then
        raise Program_Error with "unexpected shared Drag_Surface border policy";
      end if;
      surface.reset_border_policy;
      if surface.get_border_policy /= Guiyom.Widget.default_border_policy then
        raise Program_Error with "unexpected shared Drag_Surface border reset";
      end if;
    end;
    surface.set_handlers((others => <>));
    surface.set_drag_over(True, changed);
    if not changed then
      raise Program_Error with "unexpected shared Drag_Surface transition";
    end if;
    surface.set_drag_over(True, changed);
    if changed then
      raise Program_Error with "unexpected shared Drag_Surface repeated transition";
    end if;
    if Guiyom.DnD.is_present(surface.on_drag_start) or else
      surface.on_drag_accept(offer) or else surface.on_drag_drop(offer)
    then
      raise Program_Error with "unexpected shared Drag_Surface default hook result";
    end if;
    surface.on_drag_enter;
    surface.on_drag_leave;
    surface.on_drag_finished(Guiyom.DnD.Cancelled);
    cleanup_attempted := True;
    Guiyom.Widget.destroy(owner);
  exception
    when failure : others =>
      if owner /= null and then not cleanup_attempted then
        begin
          Guiyom.Widget.destroy(owner);
        exception
          when others => null;
        end;
      end if;
      Ada.Exceptions.reraise_occurrence(failure);
  end check_drag_surface;

  Scale : constant Guiyom.Rational_Scale := (1, 1);
begin
  Initialize;
  begin
    if Guiyom.to_physical_nearest (7, Scale) /= 7 then
      raise Program_Error with "unexpected shared Guiyom conversion result";
    end if;
    declare
      frame : constant Guiyom.Widget.Frame.Frame_Access :=
        Guiyom.Widget.Frame.create;
      owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(frame);
    begin
      frame.add_child (Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Shared framed label")));
      declare
        policy : constant Guiyom.Widget.Border_Policy :=
          (display => Guiyom.Widget.Border_Hidden,
           width => (Guiyom.Widget.Explicit_Border, 3),
           color => (Guiyom.Widget.Explicit_Border, (10, 20, 30, 128)));
      begin
        frame.set_border_policy (policy);
        if frame.get_border_policy /= policy or else
           frame.border_surface /= Guiyom.Widget.Inset_Border_Surface
        then
          raise Program_Error with "unexpected shared border policy";
        end if;
        frame.reset_border_policy;
        if frame.get_border_policy /= Guiyom.Widget.default_border_policy then
          raise Program_Error with "unexpected shared border reset";
        end if;
      end;
      Guiyom.Widget.destroy (owner);
    end;
    declare
      form : constant Guiyom.Widget.Layout.Form.Form_Access
        := Guiyom.Widget.Layout.Form.create;
      owner : Guiyom.Widget.Widget_Access := Guiyom.Widget.Widget_Access(form);
    begin
      form.set_spacing (8);
      form.set_padding ((1, 2, 3, 4));
      form.add_cell (Guiyom.Widget.Widget_Access
        (Guiyom.Widget.Label.create ("Shared Form")), 1,
          Guiyom.Widget.Layout.Form.Label_Cell);
      Guiyom.Widget.destroy (owner);
    end;
    declare
      session : Guiyom.Session.Context;
    begin
      for observation in 1 .. 64 loop
        if Guiyom.Session.get_lifecycle_state (session) /=
             Guiyom.Session.Session_Closed or else
           not Guiyom.Session.is_closed (session)
        then
          raise Program_Error with "unexpected shared Session lifecycle state";
        end if;
      end loop;
    end;
    check_semantic_label_sizes;
    check_drag_surface;
  exception
    when others =>
      Finalize;
      raise;
  end;
  Finalize;
end Shared_Link_Smoke;
