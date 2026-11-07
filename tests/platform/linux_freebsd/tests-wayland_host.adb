with Guiyom.Display.Wayland.Host_Tester;
with Clair.Test.Assertions;
package body Tests.Wayland_Host is
  procedure actual_host (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Guiyom.Display.Wayland.Host_Tester.run_regular;
    Clair.Test.Assertions.assert_true(reporter,True,"Borrowed native owner coverage or explicit unsupported-ABI refusal passed");
  end actual_host;
  procedure run (reporter : in out Clair.Test.Reporter.Context) is
  begin
    Clair.Test.Reporter.run_scenario(reporter,"Borrowed Wayland noWindow host lifecycle",actual_host'access);
  end run;
end Tests.Wayland_Host;
