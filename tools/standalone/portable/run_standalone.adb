-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
procedure run_standalone (main : not null access procedure) is
begin
  main.all;
end run_standalone;
