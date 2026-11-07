-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- Executable support, outside the Guiyom library and SDK. The body owns and
-- finalizes its Sessions. On macOS the process main thread services AppKit
-- while a scoped Ada task runs main; other targets call main directly.
procedure run_standalone (main : not null access procedure);
