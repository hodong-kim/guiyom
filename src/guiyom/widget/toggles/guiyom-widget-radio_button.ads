-- ============================================================================
-- guiyom-widget-radio_button.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Guiyom.Widget.Check_Radio_Layout;
with Guiyom.Widget.Label;
with Ada.Containers.Vectors;
with Ada.Task_Identification;
with Guiyom.Widget.Toggle_Base;

package Guiyom.Widget.Radio_Button is

  type Object is new Guiyom.Widget.Toggle_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Radio_Button_Access is access all Object'class;

  type Group is limited private;
  type Group_Access is access all Group;

  function create
    (text  : String := "";
     group : Group_Access := null) return Radio_Button_Access;

  -- Selecting a grouped Radio_Button is one semantic operation: direct state
  -- mutation and activation both clear peer selection before publishing this
  -- button as checked. Clearing a button does not select a peer.
  overriding procedure set_checked
    (self  : in out Object;
     state : Boolean);

  procedure set_text
    (self : in out Object;
     text  : String);

  -- Group owns selection/membership invariants and is deliberately
  -- non-polymorphic. A checked Radio_Button must be cleared before moving to a
  -- different group; reassignment never carries selected state across groups.
  procedure set_group
    (self  : in out Object;
     group : Group_Access);

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

  overriding procedure on_clicked (self : in out Object);
  overriding procedure on_destroying (self : in out Object);

private

  package Radio_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Radio_Button_Access);

  type Group is limited record
    buttons          : Radio_Vectors.Vector;
    mutex            : Guiyom.Mutex;
    selection_mutex  : Guiyom.Mutex;
    selection_owner  : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
    pragma atomic (selection_owner);
    managed_lifetime : Boolean := False;
    reference_count  : Natural := 0;
  end record;

  function create_managed_group return Group_Access;
  function retain_group_reference (group_ref : Group_Access)
  return Group_Access;
  procedure release_group_reference (group_ref : in out Group_Access);

  procedure add_member
    (self : in out Group;
     btn  : Radio_Button_Access);

  procedure remove_member
    (self : in out Group;
     btn  : Radio_Button_Access);

  type Object is new Guiyom.Widget.Toggle_Base.Object with record
    prepared_cache : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
    inner_label        : Guiyom.Widget.Label.Label_Access := null;
    group_ref          : Group_Access := null;
    group_change_mutex : Guiyom.Mutex;
    group_change_owner : Ada.Task_Identification.Task_Id :=
      Ada.Task_Identification.Null_Task_Id;
    pragma atomic (group_change_owner);
  end record;

  function prepared_owned_label (self : not null Radio_Button_Access)
  return Guiyom.Widget.Label.Label_Access;
  function read_prepared_cache (self : not null Radio_Button_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
  procedure write_prepared_cache
    (self : not null Radio_Button_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp);

end Guiyom.Widget.Radio_Button;
