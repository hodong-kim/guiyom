-- ============================================================================
-- guiyom-provider_lifecycle.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Provider_Lifecycle is

  protected body Control is

    entry begin_acquire
      (is_first : out Boolean;
       status   : out Clair.Status.Code)
      when transition = Stable is
    begin
      is_first := False;

      if faulted then
        status := Clair.Status.INTERNAL_ERROR;
      elsif references = Natural'last then
        status := Clair.Status.RANGE_ERROR;
      elsif references = 0 then
        transition := Initializing;
        is_first   := True;
        status     := Clair.Status.OK;
      else
        references := references + 1;
        status     := Clair.Status.OK;
      end if;
    end begin_acquire;

    procedure complete_acquire (success : Boolean) is
    begin
      if transition /= Initializing or else references /= 0 then
        raise Program_Error with
          "provider acquire completion without initialization";
      end if;

      if success then
        references := 1;
        if initialization_count < Natural'last then
          initialization_count := initialization_count + 1;
        end if;
      end if;

      transition := Stable;
    end complete_acquire;

    entry begin_release
      (is_last : out Boolean;
       status  : out Clair.Status.Code)
      when transition = Stable is
    begin
      is_last := False;

      if faulted then
        status := Clair.Status.INTERNAL_ERROR;
      elsif references = 0 then
        status := Clair.Status.CONTRACT_VIOLATION;
      elsif references = 1 and then live_instances /= 0 then
        status := Clair.Status.INVALID_STATE;
      elsif references = 1 then
        transition := Finalizing;
        is_last    := True;
        status     := Clair.Status.OK;
      else
        references := references - 1;
        status     := Clair.Status.OK;
      end if;
    end begin_release;

    procedure complete_release (success : Boolean) is
    begin
      if transition /= Finalizing or else references /= 1 then
        raise Program_Error with
          "provider release completion without finalization";
      end if;

      if success then
        references := 0;
        if finalization_count < Natural'last then
          finalization_count := finalization_count + 1;
        end if;
      else
        faulted := True;
      end if;

      transition := Stable;
    end complete_release;

    entry begin_instance_create (status : out Clair.Status.Code)
      when transition = Stable is
    begin
      if faulted then
        status := Clair.Status.INTERNAL_ERROR;
      elsif references = 0 then
        status := Clair.Status.INVALID_STATE;
      elsif live_instances = Natural'last then
        status := Clair.Status.RANGE_ERROR;
      else
        transition := Creating_Instance;
        status     := Clair.Status.OK;
      end if;
    end begin_instance_create;

    procedure complete_instance_create (success : Boolean) is
    begin
      if transition /= Creating_Instance then
        raise Program_Error with
          "provider instance-create completion without begin";
      end if;

      if success then
        live_instances := live_instances + 1;
      end if;

      transition := Stable;
    end complete_instance_create;

    entry begin_instance_release (status : out Clair.Status.Code)
      when transition = Stable is
    begin
      if faulted then
        status := Clair.Status.INTERNAL_ERROR;
      elsif references = 0 then
        status := Clair.Status.INVALID_STATE;
      elsif live_instances = 0 then
        status := Clair.Status.CONTRACT_VIOLATION;
      else
        transition := Releasing_Instance;
        status     := Clair.Status.OK;
      end if;
    end begin_instance_release;

    procedure complete_instance_release (success : Boolean) is
    begin
      if transition /= Releasing_Instance or else live_instances = 0 then
        raise Program_Error with
          "provider instance-release completion without begin";
      end if;

      if success then
        live_instances := live_instances - 1;
      else
        faulted := True;
      end if;

      transition := Stable;
    end complete_instance_release;

    function reference_total return Natural is
    begin
      return references;
    end reference_total;

    function live_instance_total return Natural is
    begin
      return live_instances;
    end live_instance_total;

    function initialization_total return Natural is
    begin
      return initialization_count;
    end initialization_total;

    function finalization_total return Natural is
    begin
      return finalization_count;
    end finalization_total;

    function is_active return Boolean is
    begin
      return transition = Stable and then
             references > 0 and then
             not faulted;
    end is_active;

    procedure begin_destroy (status : out Clair.Status.Code) is
    begin
      if transition /= Stable then
        status := Clair.Status.INVALID_STATE;
      elsif faulted then
        status := Clair.Status.INTERNAL_ERROR;
      elsif references /= 0 or else live_instances /= 0 then
        status := Clair.Status.INVALID_STATE;
      else
        transition := Destroying;
        status     := Clair.Status.OK;
      end if;
    end begin_destroy;

    function has_fault return Boolean is
    begin
      return faulted;
    end has_fault;

    procedure reset_diagnostics is
    begin
      if transition /= Stable or else
         references /= 0 or else
         live_instances /= 0 or else
         faulted
      then
        raise Program_Error with
          "provider diagnostics require an idle healthy provider";
      end if;

      initialization_count := 0;
      finalization_count   := 0;
    end reset_diagnostics;

  end Control;

end Guiyom.Provider_Lifecycle;
