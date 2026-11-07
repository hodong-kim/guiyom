-- ============================================================================
-- guiyom-text_document_piece_tree.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Deallocation;

package body Guiyom.Text_Document_Piece_Tree is

  use type Offset;

  procedure free_node is new Ada.Unchecked_Deallocation
    (Object => Node,
     Name   => Node_Access);

  procedure free_edit_bytes is new Ada.Unchecked_Deallocation
    (Object => String,
     Name   => Edit_Bytes_Access);

  procedure free_edit_control is new Ada.Unchecked_Deallocation
    (Object => Edit_Block_Control,
     Name   => Edit_Block_Access);

  protected body Edit_Reference_Count is

    procedure retain is
    begin
      if count = Natural'Last then
        raise Program_Error with
          "Guiyom.Text_Document edit backing reference overflow";
      end if;
      count := count + 1;
    end retain;

    procedure release (last : out Boolean) is
    begin
      if count = 0 then
        raise Program_Error with
          "Guiyom.Text_Document edit backing reference underflow";
      end if;
      count := count - 1;
      last := count = 0;
    end release;

  end Edit_Reference_Count;

  overriding procedure adjust (self : in out Edit_Block_Reference) is
  begin
    if self.control /= null then
      self.control.references.retain;
    end if;
  end adjust;

  overriding procedure finalize (self : in out Edit_Block_Reference)
  is
    value : Edit_Block_Access := self.control;
    bytes : Edit_Bytes_Access;
    last  : Boolean := False;
  begin
    if value = null then
      return;
    end if;

    self.control := null;
    value.references.release (last);
    if last then
      bytes := value.data;
      value.data := null;
      free_edit_bytes (bytes);
      free_edit_control (value);
    end if;
  end finalize;

  function checked_add
    (left  : Offset;
     right : Offset)
  return Offset is
  begin
    if right > Offset'Last - left then
      raise Constraint_Error with
        "Guiyom.Text_Document piece extent overflow";
    end if;
    return left + right;
  end checked_add;

  function checked_count_add
    (left  : Natural;
     right : Natural)
  return Natural is
  begin
    if right > Natural'Last - left then
      raise Constraint_Error with
        "Guiyom.Text_Document piece count overflow";
    end if;
    return left + right;
  end checked_count_add;

  function node_height (value : Node_Access) return Natural is
    (if value = null then 0 else value.height);

  function node_bytes (value : Node_Access) return Offset is
    (if value = null then 0 else value.subtree_bytes);

  function node_count (value : Node_Access) return Natural is
    (if value = null then 0 else value.subtree_count);

  function valid_piece (value : Piece) return Boolean is
  begin
    return value.backing /= NO_BACKING and then
      value.length /= 0 and then
      value.backing_offset <= Offset'Last - value.length;
  end valid_piece;

  procedure update (value : Node_Access)
  is
    bytes : Offset;
    count : Natural;
  begin
    if value = null or else not valid_piece (value.value) then
      raise Program_Error with
        "Guiyom.Text_Document invalid piece-tree node";
    end if;

    bytes := checked_add (node_bytes (value.left), value.value.length);
    bytes := checked_add (bytes, node_bytes (value.right));
    count := checked_count_add (node_count (value.left), 1);
    count := checked_count_add (count, node_count (value.right));

    value.subtree_bytes := bytes;
    value.subtree_count := count;
    value.height :=
      1 + Natural'max (node_height (value.left), node_height (value.right));
  end update;

  function make_node (item : Piece) return Node_Access is
    result : Node_Access;
  begin
    if not valid_piece (item) then
      raise Constraint_Error with
        "Guiyom.Text_Document cannot index an empty or invalid piece";
    end if;

    result := new Node;
    result.value := item;
    result.subtree_bytes := item.length;
    return result;
  end make_node;

  procedure prepare_spare
    (spare : Node_Access;
     item  : Piece)
  is
  begin
    if spare = null then
      raise Program_Error with
        "Guiyom.Text_Document missing preallocated split node";
    elsif not valid_piece (item) then
      raise Program_Error with
        "Guiyom.Text_Document invalid split piece";
    end if;

    spare.value := item;
    spare.left := null;
    spare.right := null;
    spare.height := 1;
    spare.subtree_bytes := item.length;
    spare.subtree_count := 1;
  end prepare_spare;

  function rotate_left (root : Node_Access) return Node_Access
  is
    next  : Node_Access;
    moved : Node_Access;
  begin
    if root = null or else root.right = null then
      raise Program_Error with
        "Guiyom.Text_Document invalid AVL left rotation";
    end if;

    next := root.right;
    moved := next.left;
    root.right := moved;
    next.left := root;
    update (root);
    update (next);
    return next;
  end rotate_left;

  function rotate_right (root : Node_Access) return Node_Access
  is
    next  : Node_Access;
    moved : Node_Access;
  begin
    if root = null or else root.left = null then
      raise Program_Error with
        "Guiyom.Text_Document invalid AVL right rotation";
    end if;

    next := root.left;
    moved := next.right;
    root.left := moved;
    next.right := root;
    update (root);
    update (next);
    return next;
  end rotate_right;

  function balance (root : Node_Access) return Node_Access is
  begin
    if root = null then
      return null;
    end if;

    update (root);
    if node_height (root.left) > node_height (root.right) + 1 then
      if node_height (root.left.right) > node_height (root.left.left) then
        root.left := rotate_left (root.left);
      end if;
      return rotate_right (root);
    elsif node_height (root.right) > node_height (root.left) + 1 then
      if node_height (root.right.left) > node_height (root.right.right) then
        root.right := rotate_right (root.right);
      end if;
      return rotate_left (root);
    end if;
    return root;
  end balance;

  function join_with_root
    (left   : Node_Access;
     middle : Node_Access;
     right  : Node_Access)
  return Node_Access
  is
    result : Node_Access;
  begin
    if middle = null then
      raise Program_Error with
        "Guiyom.Text_Document AVL join requires a middle node";
    end if;

    if node_height (left) > node_height (right) + 1 then
      result := left;
      result.right := join_with_root (result.right, middle, right);
      return balance (result);
    elsif node_height (right) > node_height (left) + 1 then
      result := right;
      result.left := join_with_root (left, middle, result.left);
      return balance (result);
    end if;

    middle.left := left;
    middle.right := right;
    update (middle);
    return middle;
  end join_with_root;

  procedure pop_min
    (root    : Node_Access;
     minimum : out Node_Access;
     rest    : out Node_Access)
  is
    next_left : Node_Access;
  begin
    if root = null then
      raise Program_Error with
        "Guiyom.Text_Document cannot pop from empty tree";
    elsif root.left = null then
      minimum := root;
      rest := root.right;
      minimum.right := null;
      update (minimum);
      return;
    end if;

    pop_min (root.left, minimum, next_left);
    root.left := next_left;
    rest := balance (root);
  end pop_min;

  procedure pop_max
    (root    : Node_Access;
     maximum : out Node_Access;
     rest    : out Node_Access)
  is
    next_right : Node_Access;
  begin
    if root = null then
      raise Program_Error with
        "Guiyom.Text_Document cannot pop from empty tree";
    elsif root.right = null then
      maximum := root;
      rest := root.left;
      maximum.left := null;
      update (maximum);
      return;
    end if;

    pop_max (root.right, maximum, next_right);
    root.right := next_right;
    rest := balance (root);
  end pop_max;

  function last_piece (root : Node_Access) return Piece
  is
    cursor : Node_Access := root;
  begin
    if cursor = null then
      return NO_PIECE;
    end if;

    while cursor.right /= null loop
      cursor := cursor.right;
    end loop;
    return cursor.value;
  end last_piece;

  function can_coalesce
    (left  : Piece;
     right : Piece)
  return Boolean is
  begin
    return valid_piece (left) and then valid_piece (right) and then
      left.kind = right.kind and then left.backing = right.backing and then
      left.backing_offset <= Offset'Last - left.length and then
      left.backing_offset + left.length = right.backing_offset and then
      right.length <= Offset'Last - left.length;
  end can_coalesce;

  function concatenate
    (left  : Node_Access;
     right : Node_Access)
  return Node_Access
  is
    first      : Node_Access;
    right_rest : Node_Access;
  begin
    if left = null then
      return right;
    elsif right = null then
      return left;
    end if;

    pop_min (right, first, right_rest);
    if can_coalesce (last_piece (left), first.value) then
      declare
        last      : Node_Access;
        left_rest : Node_Access;
      begin
        pop_max (left, last, left_rest);
        last.value.length := checked_add
          (last.value.length, first.value.length);
        update (last);
        free_node (first);
        return join_with_root (left_rest, last, right_rest);
      end;
    end if;

    return join_with_root (left, first, right_rest);
  end concatenate;

  function interior_boundary
    (root     : Node_Access;
     position : Offset)
  return Boolean
  is
    cursor : Node_Access := root;
    local  : Offset := position;
  begin
    if position = 0 or else position = node_bytes (root) then
      return False;
    elsif position > node_bytes (root) then
      raise Constraint_Error with
        "Guiyom.Text_Document split position exceeds extent";
    end if;

    while cursor /= null loop
      declare
        left_bytes : constant Offset := node_bytes (cursor.left);
        piece_end  : constant Offset := checked_add
          (left_bytes, cursor.value.length);
      begin
        if local < left_bytes then
          cursor := cursor.left;
        elsif local > piece_end then
          local := local - piece_end;
          cursor := cursor.right;
        elsif local = left_bytes or else local = piece_end then
          return False;
        else
          return True;
        end if;
      end;
    end loop;

    raise Program_Error with
      "Guiyom.Text_Document split boundary lookup failed";
  end interior_boundary;

  procedure split
    (root     : Node_Access;
     position : Offset;
     left     : out Node_Access;
     right    : out Node_Access;
     spare    : in out Node_Access)
  is
    left_bytes  : Offset;
    piece_end   : Offset;
    old_left    : Node_Access;
    old_right   : Node_Access;
    split_part  : Node_Access;
    local       : Offset;
    right_piece : Piece;
  begin
    if root = null then
      if position /= 0 then
        raise Constraint_Error with
          "Guiyom.Text_Document split position exceeds empty tree";
      end if;
      left := null;
      right := null;
      return;
    elsif position > node_bytes (root) then
      raise Constraint_Error with
        "Guiyom.Text_Document split position exceeds extent";
    end if;

    left_bytes := node_bytes (root.left);
    piece_end := checked_add (left_bytes, root.value.length);

    if position < left_bytes then
      old_left := root.left;
      old_right := root.right;
      root.left := null;
      root.right := null;
      split (old_left, position, left, split_part, spare);
      right := join_with_root (split_part, root, old_right);
    elsif position > piece_end then
      old_left := root.left;
      old_right := root.right;
      root.left := null;
      root.right := null;
      split
        (old_right, position - piece_end, split_part, right, spare);
      left := join_with_root (old_left, root, split_part);
    elsif position = left_bytes then
      old_left := root.left;
      old_right := root.right;
      root.left := null;
      root.right := null;
      left := old_left;
      right := join_with_root (null, root, old_right);
    elsif position = piece_end then
      old_left := root.left;
      old_right := root.right;
      root.left := null;
      root.right := null;
      left := join_with_root (old_left, root, null);
      right := old_right;
    else
      local := position - left_bytes;
      right_piece := root.value;
      right_piece.backing_offset := checked_add
        (right_piece.backing_offset, local);
      right_piece.length := root.value.length - local;

      prepare_spare (spare, right_piece);
      split_part := spare;
      spare := null;

      old_left := root.left;
      old_right := root.right;
      root.left := null;
      root.right := null;
      root.value.length := local;
      update (root);

      left := join_with_root (old_left, root, null);
      right := join_with_root (null, split_part, old_right);
    end if;
  end split;

  procedure free_tree (root : in out Node_Access) is
  begin
    if root = null then
      return;
    end if;
    free_tree (root.left);
    free_tree (root.right);
    free_node (root);
  end free_tree;

  function make_edit_reference (text : String) return Edit_Block_Reference
  is
    bytes   : Edit_Bytes_Access := null;
    control : Edit_Block_Access := null;
    result  : Edit_Block_Reference;
  begin
    if text'Length = 0 then
      raise Constraint_Error with
        "Guiyom.Text_Document edit backing cannot be empty";
    end if;

    begin
      bytes := new String'(text);
      control := new Edit_Block_Control;
    exception
      when others =>
        free_edit_bytes (bytes);
        free_edit_control (control);
        raise;
    end;

    control.data := bytes;
    bytes := null;
    result.control := control;
    return result;
  end make_edit_reference;

  function make_piece
    (kind           : Backing_Kind;
     backing        : Backing_Id;
     backing_offset : Offset;
     length         : Offset)
  return Piece
  is
    result : Piece := NO_PIECE;
  begin
    result.kind := kind;
    result.backing := backing;
    result.backing_offset := backing_offset;
    result.length := length;
    if not valid_piece (result) then
      raise Constraint_Error with
        "Guiyom.Text_Document piece range is empty or invalid";
    end if;
    return result;
  end make_piece;

  function make_edit_piece
    (backing : Backing_Id;
     text    : String)
  return Piece
  is
    result : Piece := NO_PIECE;
  begin
    if backing = NO_BACKING or else text'Length = 0 then
      raise Constraint_Error with
        "Guiyom.Text_Document edit piece is empty or has no backing";
    end if;

    result.kind := Edit_Backing;
    result.backing := backing;
    result.backing_offset := 0;
    result.length := Offset (text'Length);
    result.edit_data := make_edit_reference (text);
    return result;
  end make_edit_piece;

  procedure read_edit
    (value          : Piece;
     backing_offset : Offset;
     target         : out String)
  is
    data : Edit_Bytes_Access;
    first : Natural;
    last  : Natural;
  begin
    if target'Length = 0 then
      return;
    elsif value.kind /= Edit_Backing or else value.edit_data.control = null then
      raise Program_Error with
        "Guiyom.Text_Document edit piece has no immutable backing";
    end if;

    data := value.edit_data.control.data;
    if data = null or else backing_offset > Offset (data.all'Length) or else
       Offset (target'Length) > Offset (data.all'Length) - backing_offset
    then
      raise Program_Error with
        "Guiyom.Text_Document edit read exceeds immutable backing";
    end if;

    first := data.all'First + Natural (backing_offset);
    last := first + target'Length - 1;
    target := data.all (first .. last);
  end read_edit;

  function make_replacement
    (start          : Offset;
     removed_length : Offset;
     new_piece      : Piece := NO_PIECE)
  return Replacement is
    ((start, removed_length, new_piece));

  function get_kind (value : Piece) return Backing_Kind is (value.kind);

  function get_backing (value : Piece) return Backing_Id is (value.backing);

  function get_backing_offset (value : Piece) return Offset is
    (value.backing_offset);

  function get_length (value : Piece) return Offset is (value.length);

  function is_empty (value : Piece) return Boolean is (value.length = 0);

  procedure initialize
    (self    : in out Context;
     initial : Piece)
  is
    node : Node_Access;
  begin
    if self.root /= null then
      raise Program_Error with
        "Guiyom.Text_Document piece tree is already initialized";
    end if;
    node := make_node (initial);
    self.root := node;
  end initialize;

  procedure clear (self : in out Context) is
  begin
    free_tree (self.root);
  end clear;

  overriding procedure finalize (self : in out Context) is
  begin
    clear (self);
  end finalize;

  function is_empty (self : Context) return Boolean is (self.root = null);

  function extent (self : Context) return Offset is (node_bytes (self.root));

  function piece_count (self : Context) return Natural is
    (node_count (self.root));

  function tree_height (self : Context) return Natural is
    (node_height (self.root));

  procedure lookup
    (self        : Context;
     position    : Offset;
     found       : out Boolean;
     piece_start : out Offset;
     value       : out Piece)
  is
    cursor : Node_Access := self.root;
    base   : Offset := 0;
    local  : Offset := position;
  begin
    found := False;
    piece_start := 0;
    value := NO_PIECE;

    if position >= node_bytes (self.root) then
      return;
    end if;

    while cursor /= null loop
      declare
        left_bytes : constant Offset := node_bytes (cursor.left);
        piece_end  : constant Offset := checked_add
          (left_bytes, cursor.value.length);
      begin
        if local < left_bytes then
          cursor := cursor.left;
        elsif local >= piece_end then
          local := local - piece_end;
          base := checked_add (base, piece_end);
          cursor := cursor.right;
        else
          piece_start := checked_add (base, left_bytes);
          value := cursor.value;
          found := True;
          return;
        end if;
      end;
    end loop;

    raise Program_Error with
      "Guiyom.Text_Document piece lookup lost indexed position";
  end lookup;

  procedure replace_with_reserved_nodes
    (self               : in out Context;
     start              : Offset;
     removed_length     : Offset;
     replacement        : Piece;
     first_spare        : in out Node_Access;
     second_spare       : in out Node_Access;
     replacement_spare  : in out Node_Access;
     removed_tree       : out Node_Access)
  is
    current_extent     : constant Offset := node_bytes (self.root);
    replacement_length : constant Offset := replacement.length;
    final_extent       : Offset;
    left               : Node_Access;
    tail               : Node_Access;
    removed            : Node_Access;
    right              : Node_Access;
    replacement_node   : Node_Access := null;
    combined           : Node_Access;
  begin
    removed_tree := null;
    if start > current_extent or else
       removed_length > current_extent - start or else
       (replacement_length /= 0 and then not valid_piece (replacement))
    then
      raise Program_Error with
        "Guiyom.Text_Document prevalidated replacement became invalid";
    elsif removed_length = 0 and then replacement_length = 0 then
      return;
    end if;

    final_extent := current_extent - removed_length;
    final_extent := checked_add (final_extent, replacement_length);

    if replacement_length /= 0 then
      prepare_spare (replacement_spare, replacement);
      replacement_node := replacement_spare;
      replacement_spare := null;
    end if;

    split (self.root, start, left, tail, first_spare);
    split
      (tail, removed_length, removed, right, second_spare);

    if replacement_node = null then
      combined := concatenate (left, right);
    else
      combined := concatenate (left, replacement_node);
      replacement_node := null;
      combined := concatenate (combined, right);
    end if;

    self.root := combined;
    removed_tree := removed;

    if node_bytes (self.root) /= final_extent then
      raise Program_Error with
        "Guiyom.Text_Document replacement extent mismatch";
    end if;
  end replace_with_reserved_nodes;

  procedure replace
    (self           : in out Context;
     start          : Offset;
     removed_length : Offset;
     replacement    : Piece := NO_PIECE)
  is
    current_extent : constant Offset := node_bytes (self.root);
    replacement_length : constant Offset := replacement.length;
    final_extent : Offset;
    end_position : Offset;
    need_first_spare  : Boolean;
    need_second_spare : Boolean;
    first_spare       : Node_Access := null;
    second_spare      : Node_Access := null;
    replacement_node  : Node_Access := null;
    left              : Node_Access;
    tail              : Node_Access;
    removed           : Node_Access;
    right             : Node_Access;
    combined          : Node_Access;
  begin
    if start > current_extent or else
       removed_length > current_extent - start
    then
      raise Constraint_Error with
        "Guiyom.Text_Document replacement range exceeds extent";
    elsif replacement_length /= 0 and then not valid_piece (replacement) then
      raise Constraint_Error with
        "Guiyom.Text_Document replacement piece is invalid";
    elsif removed_length = 0 and then replacement_length = 0 then
      return;
    end if;

    end_position := start + removed_length;
    final_extent := current_extent - removed_length;
    final_extent := checked_add (final_extent, replacement_length);

    need_first_spare := interior_boundary (self.root, start);
    need_second_spare := removed_length /= 0 and then
      interior_boundary (self.root, end_position);

    if need_first_spare then
      first_spare := new Node;
    end if;
    begin
      if need_second_spare then
        second_spare := new Node;
      end if;
      if replacement_length /= 0 then
        replacement_node := make_node (replacement);
      end if;
    exception
      when others =>
        free_node (first_spare);
        free_node (second_spare);
        free_node (replacement_node);
        raise;
    end;

    split (self.root, start, left, tail, first_spare);
    split
      (tail, removed_length, removed, right, second_spare);

    if replacement_node = null then
      combined := concatenate (left, right);
    else
      combined := concatenate (left, replacement_node);
      replacement_node := null;
      combined := concatenate (combined, right);
    end if;

    self.root := combined;
    free_tree (removed);
    free_node (first_spare);
    free_node (second_spare);

    if node_bytes (self.root) /= final_extent then
      raise Program_Error with
        "Guiyom.Text_Document replacement extent mismatch";
    end if;
  end replace;

  procedure release_reservation (self : in out Reservation_State) is
  begin
    for index in self.nodes'Range loop
      free_node (self.nodes (index));
    end loop;
    for index in self.removed'Range loop
      free_tree (self.removed (index));
    end loop;
    self.active_count := 0;
    self.removed_count := 0;
    self.ready := False;
  end release_reservation;

  overriding procedure finalize (self : in out Reservation_State) is
  begin
    release_reservation (self);
  end finalize;

  procedure prepare_replace_many
    (values      : Replacement_Array;
     reservation : in out Batch_Reservation)
  is
    active_count : Natural := 0;
  begin
    release_reservation (reservation.state);

    if values'Length > MAX_BATCH_REPLACEMENTS then
      raise Constraint_Error with
        "Guiyom.Text_Document replacement batch exceeds bound";
    end if;

    for item of values loop
      if item.removed_length /= 0 or else item.replacement.length /= 0 then
        active_count := active_count + 1;
      end if;
    end loop;

    reservation.state.active_count := active_count;
    begin
      for index in 1 .. active_count * 3 loop
        reservation.state.nodes (index) := new Node;
      end loop;
    exception
      when Storage_Error =>
        release_reservation (reservation.state);
        raise Batch_Allocation_Failed;
      when others =>
        release_reservation (reservation.state);
        raise;
    end;

    reservation.state.ready := True;
  end prepare_replace_many;

  procedure commit_replace_many
    (self        : in out Context;
     values      : Replacement_Array;
     reservation : in out Batch_Reservation)
  is
    candidate_extent : Offset := node_bytes (self.root);
    active_count     : Natural := 0;
    used_groups      : Natural := 0;
  begin
    if not reservation.state.ready then
      raise Program_Error with
        "Guiyom.Text_Document replacement batch was not prepared";
    elsif values'Length > MAX_BATCH_REPLACEMENTS then
      raise Constraint_Error with
        "Guiyom.Text_Document replacement batch exceeds bound";
    end if;

    for item of values loop
      declare
        replacement_length : constant Offset := item.replacement.length;
      begin
        if item.start > candidate_extent or else
           item.removed_length > candidate_extent - item.start
        then
          raise Constraint_Error with
            "Guiyom.Text_Document replacement range exceeds extent";
        elsif replacement_length /= 0 and then
              not valid_piece (item.replacement)
        then
          raise Constraint_Error with
            "Guiyom.Text_Document replacement piece is invalid";
        end if;

        if item.removed_length /= 0 or else replacement_length /= 0 then
          active_count := active_count + 1;
        end if;
        candidate_extent := candidate_extent - item.removed_length;
        candidate_extent := checked_add
          (candidate_extent, replacement_length);
      end;
    end loop;

    if active_count /= reservation.state.active_count then
      raise Program_Error with
        "Guiyom.Text_Document replacement reservation no longer matches batch";
    end if;

    for item of values loop
      if item.removed_length /= 0 or else item.replacement.length /= 0 then
        declare
          base : constant Positive := 1 + used_groups * 3;
          first_spare       : Node_Access := reservation.state.nodes (base);
          second_spare      : Node_Access := reservation.state.nodes (base + 1);
          replacement_spare : Node_Access := reservation.state.nodes (base + 2);
          removed_tree      : Node_Access := null;
        begin
          reservation.state.nodes (base) := null;
          reservation.state.nodes (base + 1) := null;
          reservation.state.nodes (base + 2) := null;
          used_groups := used_groups + 1;

          replace_with_reserved_nodes
            (self,
             item.start,
             item.removed_length,
             item.replacement,
             first_spare,
             second_spare,
             replacement_spare,
             removed_tree);

          reservation.state.nodes (base) := first_spare;
          reservation.state.nodes (base + 1) := second_spare;
          reservation.state.nodes (base + 2) := replacement_spare;

          if removed_tree /= null then
            reservation.state.removed_count := reservation.state.removed_count + 1;
            reservation.state.removed (reservation.state.removed_count) := removed_tree;
          end if;
        end;
      end if;
    end loop;

    reservation.state.ready := False;
  end commit_replace_many;

  procedure replace_many
    (self   : in out Context;
     values : Replacement_Array)
  is
    reservation : Batch_Reservation;
  begin
    prepare_replace_many (values, reservation);
    commit_replace_many (self, values, reservation);
  end replace_many;

  procedure validate_node
    (root          : Node_Access;
     valid         : in out Boolean;
     previous      : in out Piece;
     have_previous : in out Boolean;
     bytes         : out Offset;
     count         : out Natural;
     height        : out Natural)
  is
    left_bytes   : Offset;
    right_bytes  : Offset;
    left_count   : Natural;
    right_count  : Natural;
    left_height  : Natural;
    right_height : Natural;
    expected     : Offset;
  begin
    if root = null then
      bytes := 0;
      count := 0;
      height := 0;
      return;
    end if;

    validate_node
      (root.left, valid, previous, have_previous,
       left_bytes, left_count, left_height);

    if not valid_piece (root.value) then
      valid := False;
    elsif have_previous and then can_coalesce (previous, root.value) then
      valid := False;
    end if;
    previous := root.value;
    have_previous := True;

    validate_node
      (root.right, valid, previous, have_previous,
       right_bytes, right_count, right_height);

    if left_height > right_height + 1 or else
       right_height > left_height + 1
    then
      valid := False;
    end if;

    begin
      expected := checked_add (left_bytes, root.value.length);
      expected := checked_add (expected, right_bytes);
      if root.subtree_bytes /= expected then
        valid := False;
      end if;
      count := checked_count_add (left_count, 1);
      count := checked_count_add (count, right_count);
      if root.subtree_count /= count then
        valid := False;
      end if;
    exception
      when Constraint_Error =>
        valid := False;
        expected := 0;
        count := 0;
    end;

    height := 1 + Natural'max (left_height, right_height);
    if root.height /= height then
      valid := False;
    end if;
    bytes := expected;
  end validate_node;

  function is_valid (self : Context) return Boolean
  is
    valid         : Boolean := True;
    previous      : Piece := NO_PIECE;
    have_previous : Boolean := False;
    bytes         : Offset;
    count         : Natural;
    height        : Natural;
  begin
    validate_node
      (self.root, valid, previous, have_previous, bytes, count, height);
    return valid;
  exception
    when others =>
      return False;
  end is_valid;

end Guiyom.Text_Document_Piece_Tree;
