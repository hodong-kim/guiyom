-- ============================================================================
-- guiyom-runtime.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Runtime is

  use type Lifecycle_Access;

  procedure prepare_runtime_storage (self : in out Context) is
    lifecycle_new : Boolean := False;
    budget_new : Boolean := False;
  begin
    if self.lifecycle_control.value = null then
      Lifecycle_Storage_Owner.acquire (self.lifecycle_control);
      lifecycle_new := True;
    end if;
    Guiyom.Raster_Allocation.prepare_storage (self.raster_budget, budget_new);
  exception
    when others =>
      if budget_new then
        Guiyom.Raster_Allocation.release_unactivated_storage (self.raster_budget);
      end if;
      if lifecycle_new then
        Lifecycle_Storage_Owner.release (self.lifecycle_control);
      end if;
      raise;
  end prepare_runtime_storage;

  use type Clair.Status.Code;
  use type Guiyom.Display_Provider.Provider_Access;
  use type Guiyom.Font_Provider.Provider_Access;
  use type Guiyom.Graphics_Provider.Provider_Access;
  use type Guiyom.Rendering_Profile.Profile_Access;
  use type Guiyom.Text_Layout_Provider.Provider_Access;
  use type Guiyom.Raster_Allocation_Byte_Count;

  protected body Lifecycle is

    procedure begin_initialize (status : out Clair.Status.Code) is
    begin
      if current_transition /= Stable then
        status := Clair.Status.INVALID_STATE;
      elsif terminal_fault then
        status := Clair.Status.INTERNAL_ERROR;
      elsif current_state /= Uninitialized then
        status := Clair.Status.INVALID_STATE;
      elsif current_generation = Generation'last then
        status := Clair.Status.RANGE_ERROR;
      else
        current_transition := Initializing;
        status             := Clair.Status.OK;
      end if;
    end begin_initialize;

    procedure complete_initialize
      (display       : Guiyom.Display_Provider.Provider_Access;
       profile       : Guiyom.Rendering_Profile.Profile_Access;
       graphics      : Guiyom.Graphics_Provider.Provider_Access;
       font          : Guiyom.Font_Provider.Provider_Access;
       text_layout   : Guiyom.Text_Layout_Provider.Provider_Access;
       config        : Configuration;
       status        : out Clair.Status.Code) is
    begin
      if current_transition /= Initializing or else
         current_state /= Uninitialized or else
         terminal_fault or else
         display = null or else
         profile = null or else
         graphics = null or else
         font = null or else
         text_layout = null
      then
        status := Clair.Status.CONTRACT_VIOLATION;
        return;
      end if;

      current_generation    := current_generation + 1;
      runtime_configuration := config;
      display_provider      := display;
      rendering_profile    := profile;
      graphics_provider    := graphics;
      font_provider        := font;
      text_layout_provider := text_layout;
      cleanup_diagnostics  := (others => <>);
      current_state        := Ready;
      current_transition   := Stable;
      status               := Clair.Status.OK;
    end complete_initialize;

    procedure cancel_initialize
      (faulted     : Boolean;
       diagnostics : Cleanup_Diagnostic_Snapshot) is
    begin
      if current_transition = Initializing then
        terminal_fault := faulted;
        if faulted then
          cleanup_diagnostics := diagnostics;
        else
          cleanup_diagnostics := (others => <>);
        end if;
        current_transition := Stable;
      end if;
    end cancel_initialize;

    procedure begin_shutdown (status : out Clair.Status.Code) is
    begin
      if current_transition /= Stable or else current_state /= Ready then
        status := Clair.Status.INVALID_STATE;
      else
        current_state := Closing;
        status        := Clair.Status.OK;
      end if;
    end begin_shutdown;

    procedure begin_finalize
      (display : out Guiyom.Display_Provider.Provider_Access;
       profile : out Guiyom.Rendering_Profile.Profile_Access;
       status  : out Clair.Status.Code) is
    begin
      display := null;
      profile := null;

      if current_transition /= Stable then
        status := Clair.Status.INVALID_STATE;
        return;
      end if;

      if terminal_fault then
        status := Clair.Status.INTERNAL_ERROR;
        return;
      end if;

      if current_state /= Closing or else active_sessions /= 0 then
        status := Clair.Status.INVALID_STATE;
        return;
      end if;

      if display_provider = null or else rendering_profile = null then
        status := Clair.Status.CONTRACT_VIOLATION;
        return;
      end if;

      current_transition := Finalizing;
      display            := display_provider;
      profile            := rendering_profile;
      status             := Clair.Status.OK;
    end begin_finalize;

    procedure complete_finalize
      (success     : Boolean;
       diagnostics : Cleanup_Diagnostic_Snapshot) is
    begin
      if current_transition /= Finalizing then
        raise Program_Error with "runtime finalization was not started";
      end if;

      if success then
        runtime_configuration := DEFAULT_CONFIGURATION;
        display_provider       := null;
        rendering_profile      := null;
        graphics_provider    := null;
        font_provider        := null;
        text_layout_provider := null;
        cleanup_diagnostics  := (others => <>);
        current_state        := Uninitialized;
      else
        terminal_fault      := True;
        cleanup_diagnostics := diagnostics;
      end if;
      current_transition := Stable;
    end complete_finalize;

    procedure acquire_lease
      (owner  : Context_Access;
       lease  : in out Session_Lease;
       status : out Clair.Status.Code) is
    begin
      if owner = null then
        status := Clair.Status.INVALID_ARGUMENT;
      elsif lease.active or else
            lease.owner /= null or else
            lease.generation_id /= NULL_GENERATION
      then
        status := Clair.Status.CONTRACT_VIOLATION;
      elsif current_transition /= Stable or else current_state /= Ready then
        status := Clair.Status.INVALID_STATE;
      elsif active_sessions = Guiyom.MAX_RUNTIME_SESSIONS then
        status := Clair.Status.RANGE_ERROR;
      else
        active_sessions     := active_sessions + 1;
        lease.owner         := owner;
        lease.generation_id := current_generation;
        lease.active        := True;
        status              := Clair.Status.OK;
      end if;
    end acquire_lease;

    procedure release_lease
      (owner  : Context_Access;
       lease  : in out Session_Lease;
       status : out Clair.Status.Code) is
    begin
      if owner = null or else
         not lease.active or else
         lease.owner /= owner or else
         lease.generation_id /= current_generation or else
         active_sessions = 0
      then
        status := Clair.Status.CONTRACT_VIOLATION;
        return;
      end if;

      active_sessions     := active_sessions - 1;
      lease.owner         := null;
      lease.generation_id := NULL_GENERATION;
      lease.active        := False;
      status              := Clair.Status.OK;
    end release_lease;

    function state_value return State is
    begin
      return current_state;
    end state_value;

    function generation_value return Generation is
    begin
      return current_generation;
    end generation_value;

    function active_session_count return Natural is
    begin
      return active_sessions;
    end active_session_count;

    function configuration_value return Configuration is
    begin
      return runtime_configuration;
    end configuration_value;

    function display_value return Guiyom.Display_Provider.Provider_Access is
    begin
      return display_provider;
    end display_value;

    function profile_value return Guiyom.Rendering_Profile.Profile_Access is
    begin
      return rendering_profile;
    end profile_value;

    function graphics_value return Guiyom.Graphics_Provider.Provider_Access is
    begin
      return graphics_provider;
    end graphics_value;

    function font_value return Guiyom.Font_Provider.Provider_Access is
    begin
      return font_provider;
    end font_value;

    function text_layout_value
      return Guiyom.Text_Layout_Provider.Provider_Access is
    begin
      return text_layout_provider;
    end text_layout_value;

    function fault_value return Boolean is
    begin
      return terminal_fault;
    end fault_value;

    function cleanup_diagnostics_value return Cleanup_Diagnostic_Snapshot is
    begin
      return cleanup_diagnostics;
    end cleanup_diagnostics_value;

  end Lifecycle;

  function initialize
    (self          : in out Context;
     display       : Guiyom.Display_Provider.Provider_Access;
     profile       : Guiyom.Rendering_Profile.Profile_Access;
     config        : Configuration := DEFAULT_CONFIGURATION)
  return Clair.Status.Code
  is
    status                 : Clair.Status.Code;
    cleanup_status         : Clair.Status.Code;
    diagnostics            : Cleanup_Diagnostic_Snapshot := (others => <>);
    initialization_started : Boolean := False;
    raster_budget_active   : Boolean := False;

    procedure release_display_if_owned is
    begin
      if not self.display_reference_owned then
        return;
      end if;

      if self.display_reference = null then
        diagnostics.display_release_failure :=
          Clair.Status.CONTRACT_VIOLATION;
        return;
      end if;

      begin
        cleanup_status :=
          Guiyom.Display_Provider.release (self.display_reference.all);
      exception
        when others =>
          cleanup_status := Clair.Status.INTERNAL_ERROR;
      end;

      if cleanup_status = Clair.Status.OK then
        self.display_reference_owned := False;
        self.display_reference       := null;
      else
        diagnostics.display_release_failure := cleanup_status;
      end if;
    end release_display_if_owned;

    procedure record_profile_diagnostics is
    begin
      diagnostics.profile_cleanup :=
        Guiyom.Rendering_Profile.get_cleanup_diagnostics (self.profile_lease);
    end record_profile_diagnostics;

    function cleanup_faulted return Boolean is
    begin
      return diagnostics.raster_budget_failure /= Clair.Status.OK or else
             Guiyom.Rendering_Profile.has_fault (self.profile_lease) or else
             diagnostics.profile_release_failure /= Clair.Status.OK or else
             diagnostics.profile_cleanup.failure_count /= 0 or else
             diagnostics.display_release_failure /= Clair.Status.OK;
    end cleanup_faulted;

    procedure deactivate_raster_budget_if_active is
    begin
      if not raster_budget_active then
        return;
      end if;

      begin
        Guiyom.Raster_Allocation.deactivate (self.raster_budget);
        raster_budget_active := False;
      exception
        when others =>
          diagnostics.raster_budget_failure :=
            Clair.Status.CONTRACT_VIOLATION;
      end;
    end deactivate_raster_budget_if_active;

    procedure cancel_prepared_profile is
    begin
      cleanup_status :=
        Guiyom.Rendering_Profile.cancel_prepare (self.profile_lease);
      if cleanup_status /= Clair.Status.OK then
        diagnostics.profile_release_failure := cleanup_status;
      end if;
    end cancel_prepared_profile;

    procedure release_profile_if_owned is
    begin
      if Guiyom.Rendering_Profile.is_active (self.profile_lease) then
        begin
          cleanup_status :=
            Guiyom.Rendering_Profile.release (self.profile_lease);
        exception
          when others =>
            cleanup_status := Clair.Status.INTERNAL_ERROR;
        end;
        if cleanup_status /= Clair.Status.OK then
          diagnostics.profile_release_failure := cleanup_status;
        end if;
        record_profile_diagnostics;
      end if;
    end release_profile_if_owned;
  begin
    if display = null or else profile = null or else
       config.raster_allocation_byte_budget = 0
    then
      return Clair.Status.INVALID_ARGUMENT;
    end if;

    begin
      prepare_runtime_storage (self);
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
    end;

    self.lifecycle_control.value.begin_initialize (status);
    if status /= Clair.Status.OK then
      return status;
    end if;
    initialization_started := True;

    if self.display_reference_owned or else
       self.display_reference /= null or else
       Guiyom.Rendering_Profile.is_active (self.profile_lease) or else
       Guiyom.Rendering_Profile.has_fault (self.profile_lease)
    then
      self.lifecycle_control.value.cancel_initialize
        (True,
         (profile_release_failure => Clair.Status.CONTRACT_VIOLATION,
          others => <>));
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    status := Guiyom.Rendering_Profile.prepare_acquire
      (profile.all, display, self.profile_lease);
    if status /= Clair.Status.OK then
      self.lifecycle_control.value.cancel_initialize (False, diagnostics);
      return status;
    end if;

    status := Guiyom.Display_Provider.acquire (display.all);
    if status /= Clair.Status.OK then
      cancel_prepared_profile;
      self.lifecycle_control.value.cancel_initialize (cleanup_faulted, diagnostics);
      return status;
    end if;
    self.display_reference       := display;
    self.display_reference_owned := True;

    status := Guiyom.Rendering_Profile.acquire (self.profile_lease);
    if status /= Clair.Status.OK then
      record_profile_diagnostics;
      release_display_if_owned;
      self.lifecycle_control.value.cancel_initialize (cleanup_faulted, diagnostics);
      return status;
    end if;

    begin
      if Guiyom.Raster_Allocation.snapshot (self.raster_budget).active then
        diagnostics.raster_budget_failure :=
          Clair.Status.CONTRACT_VIOLATION;
        release_profile_if_owned;
        release_display_if_owned;
        self.lifecycle_control.value.cancel_initialize (True, diagnostics);
        return Clair.Status.CONTRACT_VIOLATION;
      end if;

      Guiyom.Raster_Allocation.activate
        (self.raster_budget, config.raster_allocation_byte_budget);
      raster_budget_active := True;
    exception
      when others =>
        diagnostics.raster_budget_failure :=
          Clair.Status.CONTRACT_VIOLATION;
        release_profile_if_owned;
        release_display_if_owned;
        self.lifecycle_control.value.cancel_initialize (True, diagnostics);
        return Clair.Status.CONTRACT_VIOLATION;
    end;

    self.lifecycle_control.value.complete_initialize
      (display,
       profile,
       Guiyom.Rendering_Profile.get_graphics_provider (self.profile_lease),
       Guiyom.Rendering_Profile.get_font_provider (self.profile_lease),
       Guiyom.Rendering_Profile.get_text_layout_provider (self.profile_lease),
       config,
       status);
    if status /= Clair.Status.OK then
      deactivate_raster_budget_if_active;
      release_profile_if_owned;
      release_display_if_owned;
      self.lifecycle_control.value.cancel_initialize (cleanup_faulted, diagnostics);
    end if;

    return status;
  exception
    when others =>
      if initialization_started then
        deactivate_raster_budget_if_active;
        if Guiyom.Rendering_Profile.is_active (self.profile_lease) then
          release_profile_if_owned;
        else
          cancel_prepared_profile;
        end if;
        release_display_if_owned;
        self.lifecycle_control.value.cancel_initialize (True, diagnostics);
      end if;
      raise;
  end initialize;

  function shutdown (self : in out Context) return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if self.lifecycle_control.value = null then
      return Clair.Status.INVALID_STATE;
    end if;
    self.lifecycle_control.value.begin_shutdown (status);
    return status;
  end shutdown;

  function finalize (self : in out Context) return Clair.Status.Code
  is
    display : Guiyom.Display_Provider.Provider_Access;
    profile : Guiyom.Rendering_Profile.Profile_Access;
    result  : Clair.Status.Code := Clair.Status.OK;
    status  : Clair.Status.Code;
    diagnostics : Cleanup_Diagnostic_Snapshot := (others => <>);
    finalization_started : Boolean := False;

    procedure release_profile is
    begin
      if Guiyom.Rendering_Profile.has_fault (self.profile_lease) then
        status := Clair.Status.INTERNAL_ERROR;
      elsif not Guiyom.Rendering_Profile.is_active (self.profile_lease) then
        status := Clair.Status.CONTRACT_VIOLATION;
      else
        begin
          status := Guiyom.Rendering_Profile.release (self.profile_lease);
        exception
          when others =>
            status := Clair.Status.INTERNAL_ERROR;
        end;
      end if;

      if status /= Clair.Status.OK then
        diagnostics.profile_release_failure := status;
        if result = Clair.Status.OK then
          result := status;
        end if;
      end if;
      diagnostics.profile_cleanup :=
        Guiyom.Rendering_Profile.get_cleanup_diagnostics (self.profile_lease);
    end release_profile;

    procedure release_display is
    begin
      if not self.display_reference_owned or else
         self.display_reference = null
      then
        status := Clair.Status.CONTRACT_VIOLATION;
      else
        begin
          status :=
            Guiyom.Display_Provider.release (self.display_reference.all);
        exception
          when others =>
            status := Clair.Status.INTERNAL_ERROR;
        end;
      end if;

      if status = Clair.Status.OK then
        self.display_reference_owned := False;
        self.display_reference       := null;
      else
        diagnostics.display_release_failure := status;
        if result = Clair.Status.OK then
          result := status;
        end if;
      end if;
    end release_display;
  begin
    if self.lifecycle_control.value = null then
      return Clair.Status.INVALID_STATE;
    end if;
    self.lifecycle_control.value.begin_finalize (display, profile, status);
    if status /= Clair.Status.OK then
      return status;
    end if;
    finalization_started := True;

    if self.display_reference /= display then
      diagnostics.display_release_failure :=
        Clair.Status.CONTRACT_VIOLATION;
      result := Clair.Status.CONTRACT_VIOLATION;
    end if;

    begin
      Guiyom.Raster_Allocation.deactivate (self.raster_budget);
    exception
      when others =>
        diagnostics.raster_budget_failure :=
          Clair.Status.CONTRACT_VIOLATION;
        self.lifecycle_control.value.complete_finalize (False, diagnostics);
        return Clair.Status.CONTRACT_VIOLATION;
    end;

    release_profile;
    release_display;

    self.lifecycle_control.value.complete_finalize
      (result = Clair.Status.OK and then
       not Guiyom.Rendering_Profile.is_active (self.profile_lease) and then
       not Guiyom.Rendering_Profile.has_fault (self.profile_lease) and then
       not self.display_reference_owned,
       diagnostics);
    return result;
  exception
    when others =>
      if finalization_started then
        diagnostics.profile_cleanup :=
          Guiyom.Rendering_Profile.get_cleanup_diagnostics (self.profile_lease);
        self.lifecycle_control.value.complete_finalize (False, diagnostics);
      end if;
      raise;
  end finalize;

  function acquire_session_lease
    (self  : aliased in out Context;
     lease : in out Session_Lease)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if self.lifecycle_control.value = null then
      if lease.active or else lease.owner /= null or else
         lease.generation_id /= NULL_GENERATION
      then
        return Clair.Status.CONTRACT_VIOLATION;
      end if;
      return Clair.Status.INVALID_STATE;
    end if;
    self.lifecycle_control.value.acquire_lease (self'unchecked_access, lease, status);
    return status;
  end acquire_session_lease;

  function release_session_lease
    (self  : aliased in out Context;
     lease : in out Session_Lease)
  return Clair.Status.Code
  is
    status : Clair.Status.Code;
  begin
    if self.lifecycle_control.value = null then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;
    self.lifecycle_control.value.release_lease (self'unchecked_access, lease, status);
    return status;
  end release_session_lease;

  function get_state (self : Context) return State is
  begin
    if self.lifecycle_control.value = null then
      return Uninitialized;
    end if;
    return self.lifecycle_control.value.state_value;
  end get_state;

  function get_generation (self : Context) return Generation is
  begin
    if self.lifecycle_control.value = null then
      return NULL_GENERATION;
    end if;
    return self.lifecycle_control.value.generation_value;
  end get_generation;

  function get_active_session_count (self : Context) return Natural is
  begin
    if self.lifecycle_control.value = null then
      return 0;
    end if;
    return self.lifecycle_control.value.active_session_count;
  end get_active_session_count;

  function get_configuration (self : Context) return Configuration is
  begin
    if self.lifecycle_control.value = null then
      return DEFAULT_CONFIGURATION;
    end if;
    return self.lifecycle_control.value.configuration_value;
  end get_configuration;

  function get_display_provider (self : Context)
  return Guiyom.Display_Provider.Provider_Access is
  begin
    if self.lifecycle_control.value = null then
      return null;
    end if;
    return self.lifecycle_control.value.display_value;
  end get_display_provider;

  function get_rendering_profile (self : Context)
  return Guiyom.Rendering_Profile.Profile_Access is
  begin
    if self.lifecycle_control.value = null then
      return null;
    end if;
    return self.lifecycle_control.value.profile_value;
  end get_rendering_profile;

  function get_graphics_provider (self : Context)
  return Guiyom.Graphics_Provider.Provider_Access is
  begin
    if self.lifecycle_control.value = null then
      return null;
    end if;
    return self.lifecycle_control.value.graphics_value;
  end get_graphics_provider;

  function get_font_provider (self : Context)
  return Guiyom.Font_Provider.Provider_Access is
  begin
    if self.lifecycle_control.value = null then
      return null;
    end if;
    return self.lifecycle_control.value.font_value;
  end get_font_provider;

  function get_text_layout_provider (self : Context)
  return Guiyom.Text_Layout_Provider.Provider_Access is
  begin
    if self.lifecycle_control.value = null then
      return null;
    end if;
    return self.lifecycle_control.value.text_layout_value;
  end get_text_layout_provider;

  function has_fault (self : Context) return Boolean is
  begin
    if self.lifecycle_control.value = null then
      return False;
    end if;
    return self.lifecycle_control.value.fault_value;
  end has_fault;

  function get_cleanup_diagnostics (self : Context)
  return Cleanup_Diagnostic_Snapshot is
  begin
    if self.lifecycle_control.value = null then
      return (others => <>);
    end if;
    return self.lifecycle_control.value.cleanup_diagnostics_value;
  end get_cleanup_diagnostics;

  function is_active (lease : Session_Lease) return Boolean is
  begin
    return lease.active;
  end is_active;

  function get_generation (lease : Session_Lease) return Generation is
  begin
    return lease.generation_id;
  end get_generation;

end Guiyom.Runtime;
