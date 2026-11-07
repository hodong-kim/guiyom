-- Test-only foreign host integration; no Clair.Event_Loop dependency.
package Guiyom.Session.Foreign_Host_Test_Driver is
  procedure dispatch (self : in out Guiyom.Session.Context);
end Guiyom.Session.Foreign_Host_Test_Driver;
