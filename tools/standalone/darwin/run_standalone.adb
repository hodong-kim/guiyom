-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
with Ada.Exceptions;
with Interfaces.C;
with System;

procedure run_standalone (main : not null access procedure)
is
  Execution_Error : exception;

  use type System.Address;

  function create (status : out Interfaces.C.int) return System.Address
    with Import, Convention => C,
         External_Name => "guiyom_standalone_create";
  procedure finish (context : System.Address)
    with Import, Convention => C,
         External_Name => "guiyom_standalone_finish";
  function execute (context : System.Address) return Interfaces.C.int
    with Import, Convention => C,
         External_Name => "guiyom_standalone_run";
  procedure destroy (context : System.Address)
    with Import, Convention => C,
         External_Name => "guiyom_standalone_destroy";

  context : System.Address := System.NULL_ADDRESS;
  failure : Ada.Exceptions.Exception_Occurrence;
  failed  : Boolean := False;
  status  : Interfaces.C.int;

  procedure require_success is
  begin
    case status is
      when 0 => null;
      when 1 =>
        raise Program_Error with "run_standalone: invalid native execution context";
      when 3 =>
        raise Storage_Error with "run_standalone: native allocation failed";
      when others =>
        raise Execution_Error with "run_standalone: native execution failed";
    end case;
  end require_success;
begin
  context := create (status);
  require_success;
  if context = System.NULL_ADDRESS then
    raise Program_Error with "run_standalone: missing native execution context";
  end if;

  declare
    task worker;
    task body worker is
    begin
      begin
        main.all;
      exception
        when error : others =>
          Ada.Exceptions.save_occurrence (failure, error);
          failed := True;
      end;
      finish (context);
    end worker;
  begin
    status := execute (context);
    -- Leaving this master joins worker before freeing its completion source
    -- or reading the saved Ada exception.
  end;
  destroy (context);
  context := System.NULL_ADDRESS;

  if failed then
    Ada.Exceptions.reraise_occurrence (failure);
  end if;
  require_success;
exception
  when others =>
    if context /= System.NULL_ADDRESS then
      destroy (context);
    end if;
    raise;
end run_standalone;
