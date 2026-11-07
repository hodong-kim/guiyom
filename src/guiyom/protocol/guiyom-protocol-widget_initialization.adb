-- ============================================================================
-- guiyom-protocol-widget_initialization.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Protocol.Widget_Initialization is

  procedure begin_initialize_locked (initialization : in out State) is
  begin
    if initialization /= Uninitialized then
      raise Program_Error with
        "Guiyom.Protocol.Widget_Initialization: " &
        "initialization already attempted";
    end if;

    initialization := Initializing;
  end begin_initialize_locked;

  procedure commit_initialize_locked (initialization : in out State) is
  begin
    if initialization /= Initializing then
      raise Program_Error with
        "Guiyom.Protocol.Widget_Initialization: unmatched initialize commit";
    end if;

    initialization := Initialized;
  end commit_initialize_locked;

  procedure fail_initialize_locked (initialization : in out State) is
  begin
    if initialization /= Initializing then
      raise Program_Error with
        "Guiyom.Protocol.Widget_Initialization: unmatched initialize failure";
    end if;

    initialization := Failed;
  end fail_initialize_locked;

  procedure require_initialized_locked (initialization : State) is
  begin
    if initialization /= Initialized then
      raise Program_Error with
        "Guiyom.Protocol.Widget_Initialization: object is not initialized";
    end if;
  end require_initialized_locked;

end Guiyom.Protocol.Widget_Initialization;
