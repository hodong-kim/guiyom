package Sway_Host_Probe is
  type Probe_Mode is (Capture_Cancel, Pointer_Select, Live_Deactivate, Compositor_Loss, Late_Input, Buffer_Retirement, Scroll_Select, Scroll_Wheel, Scroll_Negative, Scroll_Clipping, Clipped_Hit, Press_Cancel, Press_Late);
  procedure run (socket_name, artifact_directory : String; mode : Probe_Mode := Capture_Cancel; expected_id : Natural := 0);
end Sway_Host_Probe;
