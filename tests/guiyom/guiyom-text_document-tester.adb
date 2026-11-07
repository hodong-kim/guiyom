-- ============================================================================
-- guiyom-text_document-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Text_Document.Tester is

  use type Offset;

  procedure open_synthetic
    (self        : in out Context;
     source_size : Offset;
     pattern     : String;
     fail_reads  : Boolean;
     result      : out Status) is
  begin
    Guiyom.Text_Document.open_synthetic
      (self, source_size, pattern, fail_reads, result);
  end open_synthetic;

  procedure remap_source
    (self           : in out Context;
     start          : Offset;
     removed_length : Offset;
     source_offset  : Offset;
     source_length  : Offset)
  is
    value  : constant Control_Access := self.control;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester remap requires an open document";
    elsif source_length = 0 or else source_offset > value.source.size or else
          source_length > value.source.size - source_offset
    then
      raise Constraint_Error with
        "Guiyom.Text_Document.Tester remap source range is invalid";
    end if;

    value.lifetime.lock;
    locked := True;
    Piece_Tree.replace
      (value.pieces,
       start,
       removed_length,
       Piece_Tree.make_piece
         (kind           => Piece_Tree.Source_Backing,
          backing        => SOURCE_BACKING,
          backing_offset => source_offset,
          length         => source_length));
    value.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end remap_source;

  procedure read_plan_metrics
    (self            : Hold;
     start           : Offset;
     requested_bytes : Offset;
     output_bytes    : out Natural;
     span_count      : out Natural;
     next_offset     : out Offset;
     complete        : out Boolean;
     revision_value  : out Revision;
     result          : out Status)
  is
    plan : Read_Plan;
  begin
    capture_read_plan (self, start, requested_bytes, plan, result);
    output_bytes := plan.output_bytes;
    span_count := plan.span_count;
    next_offset := plan.next_offset;
    complete := plan.complete;
    revision_value := plan.revision_value;
  end read_plan_metrics;

  procedure set_revision
    (self  : in out Context;
     value : Revision)
  is
    control : constant Control_Access := self.control;
    locked  : Boolean := False;
  begin
    if control = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester revision requires an open document";
    elsif value = NO_REVISION then
      raise Constraint_Error with
        "Guiyom.Text_Document.Tester revision must be nonzero";
    end if;

    control.lifetime.lock;
    locked := True;
    control.revision_value := value;
    control.lifetime.unlock;
    locked := False;
  exception
    when others =>
      if locked then
        control.lifetime.unlock;
      end if;
      raise;
  end set_revision;

  procedure lock_data_gate_for_test (self : in out Context) is
  begin
    if self.control = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester lock requires an open document";
    end if;
    self.control.lifetime.lock;
  end lock_data_gate_for_test;

  procedure unlock_data_gate_for_test (self : in out Context) is
  begin
    if self.control = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester unlock requires an open document";
    end if;
    self.control.lifetime.unlock;
  end unlock_data_gate_for_test;

  procedure set_fail_reads_for_test
    (self  : in out Context;
     value : Boolean) is
  begin
    if self.control = null or else self.control.source.kind /= Synthetic_Source then
      raise Program_Error with
        "Guiyom.Text_Document.Tester fail_reads requires a synthetic document";
    end if;
    self.control.source.fail_reads := value;
  end set_fail_reads_for_test;

  function piece_count (self : Hold) return Natural
  is
    value  : constant Control_Access := self.state.control;
    answer : Natural;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester piece_count requires a Hold";
    end if;
    value.lifetime.lock;
    locked := True;
    answer := Piece_Tree.piece_count (value.pieces);
    value.lifetime.unlock;
    locked := False;
    return answer;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end piece_count;

  function tree_is_valid (self : Hold) return Boolean
  is
    value  : constant Control_Access := self.state.control;
    answer : Boolean;
    locked : Boolean := False;
  begin
    if value = null then
      raise Program_Error with
        "Guiyom.Text_Document.Tester tree validation requires a Hold";
    end if;
    value.lifetime.lock;
    locked := True;
    answer := Piece_Tree.is_valid (value.pieces);
    value.lifetime.unlock;
    locked := False;
    return answer;
  exception
    when others =>
      if locked then
        value.lifetime.unlock;
      end if;
      raise;
  end tree_is_valid;

end Guiyom.Text_Document.Tester;
