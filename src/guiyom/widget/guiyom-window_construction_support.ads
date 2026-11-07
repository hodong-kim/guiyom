with Interfaces;
with Guiyom.Session;
with Guiyom.Widget;
limited with Guiyom.Widget.Window;
-- Private representation support, never an application callback registration API.
-- The limited Window view avoids a full-spec cycle with its private completion.
package Guiyom.Window_Construction_Support is
  subtype Witness_Value is Interfaces.Unsigned_64;
  type Invoker is access function
    (qualification : in out Guiyom.Widget.Window.Creation_Qualification'Class;
     witness : Witness_Value;
     context : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
    return Guiyom.Widget.Window.Handle;
end Guiyom.Window_Construction_Support;
