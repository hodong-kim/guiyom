# Compile the exact descriptor adapter against scripted dependency contracts.
# This is not native Clair failure injection or compositor acceptance.
require 'fileutils'
require 'open3'
require 'tmpdir'
require 'digest'
root = File.expand_path('..', __dir__)
root = ENV.fetch('GUIYOM_SOURCE_ROOT', root)
tmp = File.join(root, 'build/tmp')
FileUtils.mkdir_p(tmp)
Dir.mktmpdir('event-source-registration-', tmp) do |dir|
  sources = {
    'guiyom.ads' => 'package Guiyom is end Guiyom;',
    'clair.ads' => 'package Clair is end Clair;',
    'clair-status.ads' => <<~ADA,
      package Clair.Status is
        type Code is (OK, INVALID_STATE, CONTRACT_VIOLATION, OUT_OF_MEMORY,
                      CALLBACK_FAILED, IO_ERROR);
      end Clair.Status;
    ADA
    'clair-io.ads' => 'package Clair.IO is type Descriptor is new Integer; end Clair.IO;',
    'guiyom-session.ads' => <<~ADA,
      with Clair.IO;
      package Guiyom.Session is
        type Context is limited record calls : Natural := 0; end record;
        type Context_Access is access all Context;
        function get_event_queue_fd (self : Context) return Clair.IO.Descriptor;
        procedure process_event_queue_opportunity (self : in out Context);
      end Guiyom.Session;
    ADA
    'guiyom-session.adb' => <<~ADA,
      package body Guiyom.Session is
        function get_event_queue_fd (self : Context) return Clair.IO.Descriptor is
          pragma Unreferenced (self);
        begin return 17; end;
        procedure process_event_queue_opportunity (self : in out Context) is
        begin self.calls := self.calls + 1; end;
      end Guiyom.Session;
    ADA
    'clair-event_loop.ads' => <<~ADA,
      with Clair.IO; with Clair.Status; with System;
      package Clair.Event_Loop is
        type Source_Handle is new Natural;
        NULL_SOURCE : constant Source_Handle := 0;
        type Event_Mask is new Natural;
        EVENT_INPUT : constant Event_Mask := 1;
        type IO_Callback is access function
          (source : access constant Source_Handle; fd : Clair.IO.Descriptor;
           events : Event_Mask; context : System.Address) return Clair.Status.Code
          with Convention => C;
        type Context is limited record
          next_status : Clair.Status.Code := Clair.Status.OK;
          retain : Boolean := False;
          remove_status : Clair.Status.Code := Clair.Status.OK;
          remove_raises : Boolean := False;
          held : aliased Source_Handle := NULL_SOURCE;
          serial : Source_Handle := 0;
          adds, removes : Natural := 0;
          callback : IO_Callback := null;
          userdata : System.Address := System.Null_Address;
        end record;
        type Context_Access is access all Context;
        function add_watch (self : in out Context; fd : Clair.IO.Descriptor;
          events : Event_Mask; callback : IO_Callback; callback_context : System.Address;
          source : out Source_Handle) return Clair.Status.Code;
        function remove (self : in out Context; source : Source_Handle) return Clair.Status.Code;
        function quit (self : in out Context) return Clair.Status.Code;
      end Clair.Event_Loop;
    ADA
    'clair-event_loop.adb' => <<~ADA,
      package body Clair.Event_Loop is
        use type Clair.Status.Code;
        function add_watch (self : in out Context; fd : Clair.IO.Descriptor;
          events : Event_Mask; callback : IO_Callback; callback_context : System.Address;
          source : out Source_Handle) return Clair.Status.Code is
          pragma Unreferenced (fd, events);
        begin
          if self.held /= NULL_SOURCE then raise Program_Error with "Overwritten native receipt"; end if;
          self.adds := self.adds + 1;
          source := NULL_SOURCE;
          if self.next_status = Clair.Status.OK or else self.retain then
            self.serial := self.serial + 1;
            self.held := self.serial; source := self.held;
            self.callback := callback; self.userdata := callback_context;
          end if;
          return self.next_status;
        end;
        function remove (self : in out Context; source : Source_Handle) return Clair.Status.Code is
        begin
          if source = NULL_SOURCE or else source /= self.held then
            raise Program_Error with "Wrong or duplicate native receipt";
          end if;
          self.removes := self.removes + 1;
          if self.remove_raises then raise Program_Error with "Scripted remove failure"; end if;
          if self.remove_status = Clair.Status.OK then
            self.held := NULL_SOURCE; self.callback := null;
            self.userdata := System.Null_Address;
          end if;
          return self.remove_status;
        end;
        function quit (self : in out Context) return Clair.Status.Code is
          pragma Unreferenced (self);
        begin return Clair.Status.OK; end;
      end Clair.Event_Loop;
    ADA
    'probe.adb' => <<~ADA,
      with Ada.Text_IO; with Ada.Command_Line; with Interfaces.C; with Clair.Event_Loop; with Clair.Status;
      with Guiyom.Event_Loop_Test_Support;
      with Guiyom.Session.Event_Source;
      procedure Probe is
        package E renames Clair.Event_Loop;
        package S renames Guiyom.Session.Event_Source;
        use type Clair.Status.Code; use type E.Source_Handle;
        host : aliased E.Context; session : aliased Guiyom.Session.Context;
        source : S.Context;
        receipt : E.Source_Handle;
        function close_fd (fd : Interfaces.C.int) return Interfaces.C.int
          with Import, Convention => C, External_Name => "close";
        ignored : Interfaces.C.int;
        procedure check (condition : Boolean; message : String) is
        begin if not condition then raise Program_Error with message; end if; end;
        function register return Clair.Status.Code is
          (S.register (source, host'Unchecked_Access, session'Unchecked_Access));
      begin
        if Ada.Command_Line.Argument_Count = 1 then
          host.next_status := Clair.Status.IO_ERROR; host.retain := True;
          check (register = Clair.Status.IO_ERROR, "Fail-stop fixture registration");
          host.remove_status := Clair.Status.IO_ERROR;
          host.remove_raises := Ada.Command_Line.Argument (1) /= "status";
          if Ada.Command_Line.Argument (1) = "diagnostic" then ignored := close_fd (2); end if;
          begin
            check (Guiyom.Event_Loop_Test_Support.unregister_or_fail_stop (source) = Clair.Status.OK,
                   "Fail-stop must not return");
          exception when others =>
            Ada.Text_IO.Put_Line ("FAIL helper unwound borrowed stack");
            raise;
          end;
          raise Program_Error with "Fail-stop returned";
        end if;
        for iteration in 1 .. 10_000 loop
          host.next_status := Clair.Status.IO_ERROR; host.retain := False;
          check (register = Clair.Status.IO_ERROR, "No-acquisition status");
          check (S.unregister (source) = Clair.Status.OK and then host.held = E.NULL_SOURCE,
                 "No-acquisition empty cleanup");
          host.retain := True;
          check (register = Clair.Status.IO_ERROR, "Retained original status");
          receipt := host.held;
          check (receipt /= E.NULL_SOURCE, "Fixture retained native receipt");
          check (register = Clair.Status.INVALID_STATE, "Retained registration must reject overwrite");
          host.remove_status := Clair.Status.OUT_OF_MEMORY;
          check (S.unregister (source) = Clair.Status.OUT_OF_MEMORY and then host.held = receipt,
                 "Failed removal must preserve exact receipt and status");
          check (register = Clair.Status.INVALID_STATE, "Failed removal remains owned");
          host.remove_status := Clair.Status.OK;
          check (S.unregister (source) = Clair.Status.OK and then host.held = E.NULL_SOURCE,
                 "Successful removal consumes exact receipt");
          check (S.unregister (source) = Clair.Status.OK, "Empty removal is idempotent");
          host.next_status := Clair.Status.OK; host.retain := False;
          check (register = Clair.Status.OK, "Fresh registration after cleanup");
          check (host.callback (host.held'Access, 17, E.EVENT_INPUT, host.userdata) = Clair.Status.OK,
                 "Retained adapter callback has exact source and Session");
          check (session.calls = iteration, "Exactly one live callback opportunity");
          check (S.unregister (source) = Clair.Status.OK, "Live cleanup");
          check (host.adds = iteration * 3 and then host.removes = iteration * 3,
                 "Exact acquisition and cleanup call inventory");
        end loop;
        Ada.Text_IO.Put_Line ("PASS exact descriptor adapter registration receipts 10000");
      end Probe;
    ADA
  }
  originals = {
    'guiyom-event_loop_test_support.ads' => 'tests/guiyom/guiyom-event_loop_test_support.ads',
    'guiyom-event_loop_test_support.adb' => 'tests/guiyom/guiyom-event_loop_test_support.adb',
    'guiyom-session-event_source.ads' => 'src/guiyom/session/guiyom-session-event_source.ads',
    'guiyom-session-event_source.adb' => 'src/platform/descriptor/guiyom/guiyom-session-event_source.adb'
  }
  originals.each do |name,path|
    content = File.binread(File.join(root,path))
    sources[name] = content
    puts "INPUT #{path} #{Digest::SHA256.hexdigest(content)}"
  end
  sources.each { |name,content| File.write(File.join(dir,name), content) }
  %w[debug release].each do |profile|
    flags = profile == 'debug' ? '"-O0", "-g", "-gnata"' : '"-O2"'
    File.write(File.join(dir,'probe.gpr'), <<~GPR)
      project Probe is
        for Source_Dirs use (".");
        for Object_Dir use "#{profile}";
        for Exec_Dir use "#{profile}";
        for Main use ("probe.adb");
        package Compiler is
          for Default_Switches ("Ada") use ("-gnat2022", "-gnatwe", #{flags});
        end Compiler;
      end Probe;
    GPR
    output,status = Open3.capture2e('gprbuild','-q','-p','-P',File.join(dir,'probe.gpr'))
    abort output unless status.success?
    output,status = Open3.capture2e(File.join(dir,profile,'probe'))
    puts "#{profile}: #{output}"
    abort "#{profile} failed #{status.exitstatus}" unless status.success? &&
      output == "PASS exact descriptor adapter registration receipts 10000\n"
    %w[status exception diagnostic].each do |mode|
      output,status = Open3.capture2e(File.join(dir,profile,'probe'), mode)
      puts "#{profile} #{mode}: #{output}"
      expected = mode == 'diagnostic' ? "" : mode == 'status' ? "SESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: IO_ERROR\n" :
        /\ASESSION_EVENT_SOURCE_CLEANUP_FAIL_STOP: raised PROGRAM_ERROR : Scripted remove failure\n\n\z/
      raise "Fail-stop receipt mismatch" unless status.exitstatus == 1 &&
        (expected.is_a?(Regexp) ? expected.match?(output) : output == expected)
    end
  end
end
