-- ============================================================================
-- guiyom-widget-layout-grid-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Grid.Tester is

  function cell_count_for_test (self : in out Object'class) return Natural
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := Natural(self.cells.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end cell_count_for_test;

  procedure cell_placement_for_test
    (self     : in out Object'class;
     child    : Guiyom.Widget.Widget_Access;
     found    : out Boolean;
     row      : out Natural;
     col      : out Natural;
     row_span : out Natural;
     col_span : out Natural)
  is
    token : Guiyom.Widget.Lock_Token;
  begin
    found    := False;
    row      := 0;
    col      := 0;
    row_span := 0;
    col_span := 0;

    self.acquire (token);
    begin
      for cell of self.cells loop
        if cell.widget = child then
          if found then
            raise Program_Error with
              "Guiyom.Grid.Tester: duplicate cell placement";
          end if;
          found    := True;
          row      := Natural(cell.row);
          col      := Natural(cell.col);
          row_span := Natural(cell.row_span);
          col_span := Natural(cell.col_span);
        end if;
      end loop;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
  end cell_placement_for_test;

  function row_definition_count_for_test
    (self : in out Object'class) return Natural
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := Natural(self.row_defs.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end row_definition_count_for_test;

  function col_definition_count_for_test
    (self : in out Object'class) return Natural
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Natural;
  begin
    self.acquire (token);
    begin
      result := Natural(self.col_defs.length);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end col_definition_count_for_test;

  function spacing_for_test (self : in out Object'class) return Guiyom.Extent
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Guiyom.Extent;
  begin
    self.acquire (token);
    begin
      result := self.spacing;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end spacing_for_test;

end Guiyom.Widget.Layout.Grid.Tester;
