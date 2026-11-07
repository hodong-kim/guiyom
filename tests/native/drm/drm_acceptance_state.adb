-- ============================================================================
-- drm_acceptance_state.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with System.Address_To_Access_Conversions;

package body DRM_Acceptance_State is

  use type Clair.Event_Loop.Source_Handle;
  use type Clair.Event_Loop.Context_Access;
  use type Guiyom.Widget.Label.Label_Access;

  package Context_Conversions is new
    System.Address_To_Access_Conversions (Context);
  subtype Context_Pointer is Context_Conversions.Object_Pointer;
  use type Context_Pointer;

  procedure initialize
    (self       : in out Context;
     event_loop : not null Clair.Event_Loop.Context_Access;
     label      : not null Guiyom.Widget.Label.Label_Access) is
  begin
    if self.event_loop /= null or else self.label /= null then
      raise Program_Error with "DRM acceptance state is already initialized";
    end if;

    self.event_loop := event_loop;
    self.label := label;
  end initialize;

  function redraw_callback
    (source  : access constant Clair.Event_Loop.Source_Handle;
     context : System.Address) return Clair.Status.Code
  is
    self : constant Context_Pointer :=
      Context_Conversions.To_Pointer (context);
  begin
    if source = null or else source.all = Clair.Event_Loop.NULL_SOURCE or else
       self = null or else self.event_loop = null or else self.label = null
    then
      return Clair.Status.INVALID_STATE;
    end if;

    -- Quit on the timer opportunity after the last requested update. This
    -- leaves one full dispatch interval for the final Session/render wakeup.
    if self.updates >= FRAME_TARGET then
      return Clair.Event_Loop.quit (self.event_loop.all);
    end if;

    if self.updates = Natural'Last then
      self.failed := True;
      return Clair.Status.RANGE_ERROR;
    end if;

    self.updates := self.updates + 1;
    self.label.set_text
      ("DRM page-flip acceptance frame" & Natural'image (self.updates));

    return Clair.Status.OK;
  exception
    when others =>
      -- The entry guard returns before any dereference when self is null, so
      -- every exception reaching this handler has a live state pointer.
      self.failed := True;
      if self.event_loop /= null then
        declare
          ignored : constant Clair.Status.Code :=
            Clair.Event_Loop.quit (self.event_loop.all);
          pragma Unreferenced (ignored);
        begin
          null;
        end;
      end if;
      return Clair.Status.CALLBACK_FAILED;
  end redraw_callback;

  function update_count (self : Context) return Natural is
  begin
    return self.updates;
  end update_count;

  function callback_failed (self : Context) return Boolean is
  begin
    return self.failed;
  end callback_failed;

end DRM_Acceptance_State;
