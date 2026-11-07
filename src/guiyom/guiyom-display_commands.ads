-- ============================================================================
-- guiyom-display_commands.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Ada.Unchecked_Deallocation;
with Guiyom.Snapshot;
with Guiyom.Window_Control;

-- Closed, inert values transferred from Session/Widget producers to the
-- Display execution boundary. This package owns no native execution authority
-- and intentionally exposes no derivation or callback hook.
package Guiyom.Display_Commands is

  type Kind is
    (Create_Window,
     Show_Window,
     Hide_Window,
     Apply_Window_Size_Control,
     Apply_Window_Position,
     Destroy_Window,
     Quit,
     Snapshot_Recovery,
     Request_Focus);

  type Create_Window_Payload is record
    handle              : Guiyom.Window_Handle;
    initial_client_size : Guiyom.Size;
    title               : Ada.Strings.Unbounded.Unbounded_String;
    policy              : Guiyom.Window_Creation_Policy :=
                            Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
  end record;

  type Show_Window_Payload is record
    handle          : Guiyom.Window_Handle;
    revision        : Guiyom.Window_Control.Control_Revision :=
      Guiyom.Window_Control.INITIAL_CONTROL_REVISION;
    is_modal        : Boolean := False;
    parent_handle   : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
    -- Placement dependency is captured in the same Window LCBS as Show. This
    -- also handles a concurrent producer publishing Show before its move.
    position_control : Guiyom.Window_Control.Position_Control_Snapshot;
    content_readiness : Guiyom.Window_Control.Content_Readiness;
  end record;

  type Revisioned_Window_Payload is record
    handle   : Guiyom.Window_Handle;
    revision : Guiyom.Window_Control.Control_Revision :=
      Guiyom.Window_Control.INITIAL_CONTROL_REVISION;
  end record;

  type Focus_Payload is record
    handle    : Guiyom.Window_Handle;
    timestamp : Long_Long_Integer := 0;
  end record;

  -- The discriminant has no default so each allocated command has an explicit
  -- immutable shape. Small incremental commands do not reserve the maximum
  -- Snapshot_Recovery payload size in every DCTR queue slot because the channel
  -- transfers only Command_Access values.
  type Command (kind : Guiyom.Display_Commands.Kind) is record
    case kind is
      when Create_Window =>
        create_window : Create_Window_Payload;
      when Show_Window =>
        show_window : Show_Window_Payload;
      when Hide_Window =>
        hide_window : Revisioned_Window_Payload;
      when Apply_Window_Size_Control =>
        size_control : Guiyom.Window_Control.Size_Control_Snapshot;
      when Apply_Window_Position =>
        position_control : Guiyom.Window_Control.Position_Control_Snapshot;
      when Destroy_Window =>
        destroy_window : Revisioned_Window_Payload;
      when Quit =>
        null;
      when Snapshot_Recovery =>
        system_snapshot : Guiyom.Snapshot.System_Snapshot;
      when Request_Focus =>
        focus : Focus_Payload;
    end case;
  end record;

  type Command_Access is access all Command;

  -- Releases exactly one caller-owned command reference and clears it.
  procedure release is new Ada.Unchecked_Deallocation
    (Object => Command,
     Name   => Command_Access);

end Guiyom.Display_Commands;
