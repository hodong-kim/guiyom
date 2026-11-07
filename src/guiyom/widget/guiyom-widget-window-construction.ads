with Guiyom.Display.Resource_Pool;
with Guiyom.Window_Construction_Support;
-- Repository-internal measured construction; excluded from the Ada SDK.
package Guiyom.Widget.Window.Construction is
  -- Internal initialization only. The fixed native invoker and captured Turn
  -- witness cannot be replaced; target consumption stays with its existing owner.
  procedure initialize_qualification
    (qualification : in out Creation_Qualification'Class;
     constructor : not null Guiyom.Window_Construction_Support.Invoker;
     witness : Guiyom.Window_Construction_Support.Witness_Value);
  function create_qualified
    (qualification : in out Creation_Qualification'Class;
     context : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
    return Handle;
  -- create_measured below is deliberately raw: the native prepared constructor
  -- calls it inside its existing operation, without routing through this bridge.

  function create_about
    (context : Guiyom.Session.Context_Access;
     initial_width : Guiyom.Extent;
     title : String;
     transient_for : Handle;
     dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
  return Handle;
  -- Shared initial composition transaction. No native Window is published until
  -- compose returns a complete finite size under the captured initial typography.
  -- Logical measurement alone may omit native fixed-size admission; this does
  -- not grant mutable size-control capability or alter the captured typography.
  function create_measured
    (context : Guiyom.Session.Context_Access;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size);
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Handle;
end Guiyom.Widget.Window.Construction;
