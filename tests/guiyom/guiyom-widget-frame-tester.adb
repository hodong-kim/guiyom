-- ============================================================================
-- guiyom-widget-frame-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Frame.Tester is
  type Attachment_Probe is new Guiyom.Widget.Object with record
    target : Guiyom.Widget.Widget_Access;
    competitor : Guiyom.Widget.Widget_Access;
    armed : Boolean := True;
  end record;

  type Attachment_Probe_Access is access all Attachment_Probe;

  overriding procedure on_image_resource_factory_refresh
    (self : in out Attachment_Probe);

  overriding procedure on_image_resource_factory_refresh
    (self : in out Attachment_Probe) is
  begin
    if self.armed then
      self.armed := False;
      self.target.add_child (self.competitor);
    end if;
  end on_image_resource_factory_refresh;

  function create_attachment_probe
    (frame : not null Guiyom.Widget.Widget_Access;
     competitor : not null Guiyom.Widget.Widget_Access)
  return Guiyom.Widget.Widget_Access
  is
    probe : constant Attachment_Probe_Access := new Attachment_Probe;
  begin
    probe.target := frame;
    probe.competitor := competitor;
    return Guiyom.Widget.Widget_Access(probe);
  end create_attachment_probe;
end Guiyom.Widget.Frame.Tester;
