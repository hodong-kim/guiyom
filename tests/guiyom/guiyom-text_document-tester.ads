-- ============================================================================
-- guiyom-text_document-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Text_Document.Tester is

  procedure open_synthetic
    (self        : in out Context;
     source_size : Offset;
     pattern     : String;
     fail_reads  : Boolean;
     result      : out Status);

  procedure remap_source
    (self           : in out Context;
     start          : Offset;
     removed_length : Offset;
     source_offset  : Offset;
     source_length  : Offset);

  procedure read_plan_metrics
    (self            : Hold;
     start           : Offset;
     requested_bytes : Offset;
     output_bytes    : out Natural;
     span_count      : out Natural;
     next_offset     : out Offset;
     complete        : out Boolean;
     revision_value  : out Revision;
     result          : out Status);

  procedure set_revision
    (self  : in out Context;
     value : Revision);

  procedure lock_data_gate_for_test (self : in out Context);
  procedure unlock_data_gate_for_test (self : in out Context);
  procedure set_fail_reads_for_test
    (self  : in out Context;
     value : Boolean);

  function piece_count (self : Hold) return Natural;
  function tree_is_valid (self : Hold) return Boolean;

end Guiyom.Text_Document.Tester;
