package body Guiyom.Widget.Window.Construction is
  use type Guiyom.Window_Construction_Support.Invoker;
  use type Guiyom.Window_Construction_Support.Witness_Value;

  procedure initialize_qualification
    (qualification : in out Creation_Qualification'Class;
     constructor : not null Guiyom.Window_Construction_Support.Invoker;
     witness : Guiyom.Window_Construction_Support.Witness_Value) is
  begin
    if qualification.constructor /= null or else witness = 0 then
      raise Program_Error with "Window: invalid construction qualification initialization";
    end if;
    qualification.constructor := constructor;
    qualification.witness := witness;
  end initialize_qualification;

  function create_qualified
    (qualification : in out Creation_Qualification'Class;
     context : not null Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
    return Handle is
  begin
    if qualification.constructor = null or else qualification.witness = 0 then
      raise Program_Error with "Window: uninitialized construction qualification";
    end if;
    return qualification.constructor.all
      (qualification, qualification.witness, context, initial_client_size,
       title, policy, compose);
  end create_qualified;

  function create_about
    (context : Guiyom.Session.Context_Access;
     initial_width : Guiyom.Extent;
     title : String;
     transient_for : Handle;
     dismissal_policy : Guiyom.Widget.Window.Dismissal_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size))
  return Handle is
  begin
    return Handle(create_internal
      (context, (initial_width, 1), title,
       Guiyom.DEFAULT_WINDOW_CREATION_POLICY, transient_for, dismissal_policy,
       compose));
  end create_about;
  function create_measured
    (context : Guiyom.Session.Context_Access;
     title : String;
     policy : Guiyom.Window_Creation_Policy;
     compose : not null access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size);
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Handle is
  begin
    return Handle(create_internal
      (context, (1, 1), title, policy, NULL_HANDLE, Hide_On_Close, compose,
       preparation, require_fixed_size));
  end create_measured;
end Guiyom.Widget.Window.Construction;
