-- ============================================================================
-- guiyom-provider_lifecycle.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;

package Guiyom.Provider_Lifecycle is

  type Transition_State is
    (Stable,
     Initializing,
     Finalizing,
     Creating_Instance,
     Releasing_Instance,
     Destroying);

  protected type Control is

    entry begin_acquire
      (is_first : out Boolean;
       status   : out Clair.Status.Code);

    procedure complete_acquire (success : Boolean);

    entry begin_release
      (is_last : out Boolean;
       status  : out Clair.Status.Code);

    procedure complete_release (success : Boolean);

    entry begin_instance_create (status : out Clair.Status.Code);
    procedure complete_instance_create (success : Boolean);

    entry begin_instance_release (status : out Clair.Status.Code);
    procedure complete_instance_release (success : Boolean);

    function reference_total return Natural;
    function live_instance_total return Natural;
    function initialization_total return Natural;
    function finalization_total return Natural;
    function is_active return Boolean;
    procedure begin_destroy (status : out Clair.Status.Code);
    function has_fault return Boolean;

    procedure reset_diagnostics;

  private
    transition           : Transition_State := Stable;
    references           : Natural := 0;
    live_instances       : Natural := 0;
    initialization_count : Natural := 0;
    finalization_count   : Natural := 0;
    faulted              : Boolean := False;
  end Control;

end Guiyom.Provider_Lifecycle;
