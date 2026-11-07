-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers;
with Ada.Exceptions;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Label;
package body Guiyom.Widget.Menu_Item_View.Planning is
  use type Ada.Containers.Count_Type;
  use type Guiyom.Text_Layout_Factory.Factory_Access;
  use type Guiyom.Image_Resource_Factory.Factory_Access;
  use type Guiyom.Widget.Label.Label_Access;
  use type Guiyom.Protocol.Widget_Lifecycle.State;

  procedure initialize
    (self : in out Object'Class; label : String;
     activation_enabled : Boolean := True)
  is
    token : Guiyom.Widget.Lock_Token;
    pending : Guiyom.Widget.Widget_Access := null;
    label_hold : Guiyom.Widget.Live_Hold;
    self_ref : constant Guiyom.Widget.Widget_Access := self'Unchecked_Access;
  begin
    self.acquire(token);
    begin
      if token.target /= self_ref or else token.target.lock_count /= 1 or else
         Guiyom.Widget.Object(self).parent /= null or else
         not Guiyom.Widget.Object(self).children.is_empty or else
         self.inner_label /= null or else self.activation_callback /= null or else
         Guiyom.Widget.Object(self).text_layout_factory /= null or else
         Guiyom.Widget.Object(self).image_resource_factory /= null or else
         Guiyom.Widget.Object(self).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
         Guiyom.Widget.Object(self).reclaim_requested
      then
        raise Program_Error with "Menu_Item_View: initialization requires a fresh unpublished root";
      end if;
      self.activation_enabled := activation_enabled;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);

    pending := Guiyom.Widget.Widget_Access(Guiyom.Widget.Label.create(label));
    if not Guiyom.Widget.retain_live(pending) then
      raise Program_Error with "Menu_Item_View: lost fresh Label";
    end if;
    label_hold.widget := pending;
    self.inner_label := Guiyom.Widget.Label.Label_Access(pending);
    -- Adopt before any shell mutation. Before adoption the exact fresh Label
    -- has no provider, prepared paragraph, children, listeners or admitted work.
    self.add_child(pending);
    pending := null; -- normal attachment transferred lifecycle ownership
    self.inner_label.set_hit_test_enabled(False);
    self.set_focusable(activation_enabled);
    self.set_visible(True);
    Guiyom.Widget.release_live_hold(label_hold);
  exception
    when primary : others =>
      declare
        cleanup_failure : Ada.Exceptions.Exception_Occurrence;
        cleanup_failed : Boolean := False;
        procedure remember (failure : Ada.Exceptions.Exception_Occurrence) is
        begin
          if not cleanup_failed then
            Ada.Exceptions.Save_Occurrence(cleanup_failure, failure);
            cleanup_failed := True;
          end if;
        end remember;
      begin
        if pending /= null then
          begin
            -- The local hold pins Label storage across fallible attachment
            -- completion. Parent inspection is never through an unheld borrow.
            if pending.get_parent = null then
              -- Detached here means attachment did not commit. Both factories
              -- were null, so Label finalization clears only empty paragraph
              -- and null layout slots; no provider/observer can fail or defer
              -- retirement. The storage hold does not defer logical destroy.
              Guiyom.Widget.destroy(pending);
              if pending /= null then
                raise Program_Error with "Menu_Item_View: pending Label retirement did not complete";
              end if;
              self.inner_label := null;
            elsif pending.get_parent = self_ref then
              pending := null; -- attachment committed before completion failed
            else
              raise Program_Error with "Menu_Item_View: pending Label changed owner during initialization";
            end if;
          exception when secondary : others => remember(secondary); end;
        end if;
        begin Guiyom.Widget.release_live_hold(label_hold);
        exception when secondary : others => remember(secondary); end;
        if cleanup_failed then
          declare
            message : String(1 .. 1_024);
            last : Natural := 0;
            procedure append (value : String; maximum : Natural) is
              count : constant Natural := Natural'Min
                (maximum, Natural'Min(value'Length, message'Length - last));
            begin
              if count > 0 then
                message(last + 1 .. last + count) :=
                  value(value'First .. value'First + count - 1);
                last := last + count;
              end if;
            end append;
          begin
            begin
              append(Ada.Exceptions.Exception_Message(primary), 512);
              append("; Label cleanup: ", 32);
              append(Ada.Exceptions.Exception_Name(cleanup_failure), 128);
              append(": ", 2);
              append(Ada.Exceptions.Exception_Message(cleanup_failure), 256);
            exception
              when others => Ada.Exceptions.Reraise_Occurrence(primary);
            end;
            Ada.Exceptions.Raise_Exception
              (Ada.Exceptions.Exception_Identity(primary), message(1 .. last));
          end;
        end if;
        raise;
      end;
  end initialize;

  function owned_label_locked (self : Object) return Guiyom.Widget.Widget_Access is
  begin
    if Guiyom.Widget.Object(self).children.length /= 1 or else self.inner_label = null or else
       Guiyom.Widget.Object(self).children.first_element /= Guiyom.Widget.Widget_Access(self.inner_label)
    then
      raise Program_Error with "Menu_Item_View: owned Label topology changed";
    end if;
    return Guiyom.Widget.Object(self).children.first_element;
  end owned_label_locked;

  function resolve
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set) return Parameters
  is
  begin
    return
      (pad_x => Guiyom.Widget.to_physical_extent
         (definition.metrics.control_padding_horizontal, scales.display_scale),
       pad_y => Guiyom.Widget.to_physical_extent
         (definition.metrics.control_padding_vertical, scales.display_scale),
       minimum_height => Guiyom.Widget.to_physical_extent
         (32, scales.display_scale));
  end resolve;

  function child_constraints
    (parameters : Planning.Parameters;
     constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Constraints
  is
  begin
    return Guiyom.Widget.loose_constraints
      (constraints,
       Guiyom.Widget.saturating_multiply (parameters.pad_x, 2),
       Guiyom.Widget.saturating_multiply (parameters.pad_y, 2));
  end child_constraints;

  function measure
    (parameters : Planning.Parameters;
     child : Guiyom.Measure_Result) return Guiyom.Measure_Result
  is
    horizontal_inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (parameters.pad_x, 2);
    vertical_inset : constant Guiyom.Extent :=
      Guiyom.Widget.saturating_multiply (parameters.pad_y, 2);
  begin
    return
      (minimum =>
         (width => Guiyom.Widget.saturating_add
            (child.minimum.width, horizontal_inset),
          height => Guiyom.Extent'max
            (parameters.minimum_height,
             Guiyom.Widget.saturating_add
               (child.minimum.height, vertical_inset))),
       preferred =>
         (width => Guiyom.Widget.saturating_add
            (child.preferred.width, horizontal_inset),
          height => Guiyom.Extent'max
            (parameters.minimum_height,
             Guiyom.Widget.saturating_add
               (child.preferred.height, vertical_inset))));
  end measure;

  function label_rectangle
    (parameters : Planning.Parameters;
     allocation : Guiyom.Rect;
     child : Guiyom.Measure_Result) return Guiyom.Rect
  is
    allocated_height : constant Guiyom.Extent :=
      Guiyom.Widget.to_extent (allocation.height);
    label_size : constant Guiyom.Size := child.preferred;
    label_y : constant Guiyom.Extent :=
      (if allocated_height > label_size.height
       then (allocated_height - label_size.height) / 2
       else 0);
  begin
    return
      (x => Guiyom.Coord(parameters.pad_x),
       y => Guiyom.Coord(label_y),
       width => Guiyom.Coord(label_size.width),
       height => Guiyom.Coord(label_size.height));
  end label_rectangle;
end Guiyom.Widget.Menu_Item_View.Planning;
