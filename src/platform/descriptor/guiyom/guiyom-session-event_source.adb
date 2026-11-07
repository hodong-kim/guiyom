-- ============================================================================
-- guiyom-session-event_source.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;
with Clair.IO;
with System.Address_To_Access_Conversions;

package body Guiyom.Session.Event_Source is

  use type Clair.Event_Loop.Context_Access;
  use type Clair.Event_Loop.Source_Handle;
  use type Clair.IO.Descriptor;
  use type Clair.Status.Code;
  use type System.Address;

  type Adapter is record
    event_loop : Clair.Event_Loop.Context_Access := null;
    session    : Guiyom.Session.Context_Access := null;
    source     : Clair.Event_Loop.Source_Handle := Clair.Event_Loop.NULL_SOURCE;
  end record;

  package Adapter_Conversions is new
    System.Address_To_Access_Conversions (Adapter);
  subtype Adapter_Access is Adapter_Conversions.Object_Pointer;
  use type Adapter_Access;

  procedure free_adapter is new Ada.Unchecked_Deallocation
    (object => Adapter,
     name   => Adapter_Access);

  function on_io
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address)
  return Clair.Status.Code
  with Convention => C;

  function on_io
    (source  : access constant Clair.Event_Loop.Source_Handle;
     fd      : Clair.IO.Descriptor;
     events  : Clair.Event_Loop.Event_Mask;
     context : System.Address)
  return Clair.Status.Code
  is
    pragma unreferenced (events);
    adapter_ptr : constant Adapter_Access :=
      Adapter_Conversions.To_Pointer (context);
  begin
    if source = null
      or else adapter_ptr = null
      or else adapter_ptr.event_loop = null
      or else adapter_ptr.session = null
      or else adapter_ptr.source /= source.all
      or else
        fd /= Guiyom.Session.get_event_queue_fd (adapter_ptr.session.all)
    then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    Guiyom.Session.process_event_queue_opportunity (adapter_ptr.session.all);
    return Clair.Status.OK;
  exception
    when others =>
      return Clair.Status.CALLBACK_FAILED;
  end on_io;

  function register
    (self       : in out Context;
     event_loop : not null Clair.Event_Loop.Context_Access;
     session    : not null Guiyom.Session.Context_Access)
  return Clair.Status.Code
  is
    adapter_ptr : Adapter_Access := null;
    source  : Clair.Event_Loop.Source_Handle := Clair.Event_Loop.NULL_SOURCE;
    status  : Clair.Status.Code;
  begin
    if self.implementation /= System.NULL_ADDRESS then
      return Clair.Status.INVALID_STATE;
    end if;

    begin
      adapter_ptr := new Adapter'
        (event_loop => event_loop,
         session    => session,
         source     => Clair.Event_Loop.NULL_SOURCE);
    exception
      when Storage_Error =>
        return Clair.Status.OUT_OF_MEMORY;
    end;

    status := Clair.Event_Loop.add_watch
      (self             => event_loop.all,
       fd               => Guiyom.Session.get_event_queue_fd (session.all),
       events           => Clair.Event_Loop.EVENT_INPUT,
       callback         => on_io'access,
       callback_context => Adapter_Conversions.To_Address (adapter_ptr),
       source           => source);

    if status /= Clair.Status.OK
      and then source = Clair.Event_Loop.NULL_SOURCE
    then
      free_adapter (adapter_ptr);
      return status;
    end if;

    -- A failed add may retain a cleanup-only native source. Keep its exact
    -- receipt and borrowed Session descriptor until unregister succeeds.
    adapter_ptr.source  := source;
    self.implementation := Adapter_Conversions.To_Address (adapter_ptr);
    return status;
  end register;

  function unregister (self : in out Context) return Clair.Status.Code
  is
    adapter_ptr : Adapter_Access;
    status  : Clair.Status.Code;
  begin
    if self.implementation = System.NULL_ADDRESS then
      return Clair.Status.OK;
    end if;

    adapter_ptr := Adapter_Conversions.To_Pointer (self.implementation);
    if adapter_ptr = null
      or else adapter_ptr.event_loop = null
      or else adapter_ptr.session = null
      or else adapter_ptr.source = Clair.Event_Loop.NULL_SOURCE
    then
      return Clair.Status.CONTRACT_VIOLATION;
    end if;

    status := Clair.Event_Loop.remove
      (adapter_ptr.event_loop.all, adapter_ptr.source);
    if status /= Clair.Status.OK then
      return status;
    end if;

    adapter_ptr.source := Clair.Event_Loop.NULL_SOURCE;
    free_adapter (adapter_ptr);
    self.implementation := System.NULL_ADDRESS;
    return Clair.Status.OK;
  end unregister;

end Guiyom.Session.Event_Source;
