-- ============================================================================
-- guiyom-icon_theme_resolver.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Characters.Handling;
with Ada.Containers;
with Ada.Containers.Indefinite_Vectors;
with Ada.Containers.Vectors;
with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Ada.Text_IO;
with Interfaces;

package body Guiyom.Icon_Theme_Resolver is

  use Ada.Strings.Unbounded;
  use type Ada.Containers.Count_Type;
  use type Ada.Directories.File_Kind;
  use type Ada.Directories.File_Size;
  use type Interfaces.Unsigned_64;

  MAX_INDEX_BYTES       : constant Ada.Directories.File_Size := 256 * 1024;
  MAX_CONFIG_BYTES      : constant Ada.Directories.File_Size := 64 * 1024;
  MAX_BASE_DIRECTORIES  : constant := 16;
  MAX_THEME_DIRECTORIES : constant := 512;
  MAX_INHERITED_THEMES  : constant := 32;
  MAX_THEME_DEPTH       : constant := 16;
  MAX_DECLARED_ICON_EXTENT : constant := 1_048_576;

  package String_Vectors is new Ada.Containers.Indefinite_Vectors
    (Index_Type => Positive, Element_Type => String);

  type Directory_Kind is
    (Threshold_Directory, Fixed_Directory, Scalable_Directory);

  type Directory_Entry is record
    name      : Unbounded_String;
    size      : Natural := 0;
    scale     : Positive := 1;
    kind      : Directory_Kind := Threshold_Directory;
    min_size  : Natural := 0;
    max_size  : Natural := 0;
    threshold : Natural := 2;
  end record;

  package Directory_Vectors is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Directory_Entry);

  type Theme_Metadata is record
    directories : Directory_Vectors.Vector;
    inherits    : String_Vectors.Vector;
    valid       : Boolean := False;
  end record;

  function trimmed (value : String) return String is
  begin
    return Ada.Strings.Fixed.Trim (value, Ada.Strings.Both);
  end trimmed;

  function lower (value : String) return String is
  begin
    return Ada.Characters.Handling.To_Lower (value);
  end lower;

  function exists_file (path : String) return Boolean is
  begin
    return Ada.Directories.Exists (path) and then
      Ada.Directories.Kind (path) = Ada.Directories.Ordinary_File;
  exception
    when others =>
      return False;
  end exists_file;

  function bounded_file
    (path    : String;
     maximum : Ada.Directories.File_Size) return Boolean is
  begin
    return exists_file (path) and then Ada.Directories.Size (path) <= maximum;
  exception
    when others =>
      return False;
  end bounded_file;

  procedure append_unique
    (values  : in out String_Vectors.Vector;
     value   : String;
     maximum : Positive)
  is
    item : constant String := trimmed (value);
  begin
    if item'length = 0 or else
       item'length > MAX_RESOLVED_PATH_BYTES
    then
      return;
    end if;

    for current of values loop
      if current = item then
        return;
      end if;
    end loop;

    if values.length < Ada.Containers.Count_Type(maximum) then
      values.append (item);
    end if;
  end append_unique;

  procedure append_csv
    (values  : in out String_Vectors.Vector;
     text    : String;
     maximum : Positive)
  is
    first : Integer := text'first;
  begin
    if text'length = 0 then
      return;
    end if;

    for cursor in text'range loop
      if text(cursor) = ',' then
        if cursor > first then
          append_unique (values, text(first .. cursor - 1), maximum);
        end if;
        first := cursor + 1;
      end if;
    end loop;

    if first <= text'last then
      append_unique (values, text(first .. text'last), maximum);
    end if;
  end append_csv;

  procedure append_path_list
    (values : in out String_Vectors.Vector;
     text   : String)
  is
    first : Integer := text'first;
  begin
    if text'length = 0 then
      return;
    end if;

    for cursor in text'range loop
      if text(cursor) = ':' then
        if cursor > first then
          append_unique
            (values, text(first .. cursor - 1) & "/icons",
             MAX_BASE_DIRECTORIES);
        end if;
        first := cursor + 1;
      end if;
    end loop;

    if first <= text'last then
      append_unique
        (values, text(first .. text'last) & "/icons", MAX_BASE_DIRECTORIES);
    end if;
  end append_path_list;

  function base_directories return String_Vectors.Vector
  is
    values    : String_Vectors.Vector;
    home      : constant String :=
      Ada.Environment_Variables.Value ("HOME", "");
    data_home : constant String :=
      Ada.Environment_Variables.Value ("XDG_DATA_HOME", "");
    xdg       : constant String :=
      Ada.Environment_Variables.Value
        ("XDG_DATA_DIRS", "/usr/local/share:/usr/share");
  begin
    if home'length > 0 then
      append_unique (values, home & "/.icons", MAX_BASE_DIRECTORIES);
      if data_home'length = 0 then
        append_unique
          (values, home & "/.local/share/icons", MAX_BASE_DIRECTORIES);
      end if;
    end if;
    if data_home'length > 0 then
      append_unique (values, data_home & "/icons", MAX_BASE_DIRECTORIES);
    end if;

    append_path_list (values, xdg);
    append_unique (values, "/usr/local/share/pixmaps", MAX_BASE_DIRECTORIES);
    append_unique (values, "/usr/share/pixmaps", MAX_BASE_DIRECTORIES);
    return values;
  end base_directories;

  function config_home return String
  is
    explicit : constant String :=
      Ada.Environment_Variables.Value ("XDG_CONFIG_HOME", "");
    home : constant String := Ada.Environment_Variables.Value ("HOME", "");
  begin
    if explicit'length > 0 then
      return explicit;
    elsif home'length > 0 then
      return home & "/.config";
    end if;
    return "";
  end config_home;

  function read_ini_value
    (path           : String;
     wanted_section : String;
     wanted_key     : String) return String
  is
    file            : Ada.Text_IO.File_Type;
    current_section : Unbounded_String;
  begin
    if not bounded_file (path, MAX_CONFIG_BYTES) then
      return "";
    end if;

    Ada.Text_IO.Open (file, Ada.Text_IO.In_File, path);
    while not Ada.Text_IO.End_Of_File (file) loop
      declare
        raw : constant String := trimmed (Ada.Text_IO.Get_Line (file));
      begin
        if raw'length >= 2 and then
           raw(raw'first) = '[' and then raw(raw'last) = ']'
        then
          current_section :=
            To_Unbounded_String
              (trimmed (raw(raw'first + 1 .. raw'last - 1)));
        elsif raw'length > 0 and then raw(raw'first) /= '#' and then
              raw(raw'first) /= ';' and then
              To_String (current_section) = wanted_section
        then
          declare
            equal_at : Natural := 0;
          begin
            for cursor in raw'range loop
              if raw(cursor) = '=' then
                equal_at := cursor;
                exit;
              end if;
            end loop;

            if equal_at /= 0 and then
               trimmed (raw(raw'first .. equal_at - 1)) = wanted_key
            then
              declare
                value : constant String :=
                  trimmed (raw(equal_at + 1 .. raw'last));
              begin
                Ada.Text_IO.Close (file);
                if value'length >= 2 and then
                   value(value'first) = '"' and then value(value'last) = '"'
                then
                  return value(value'first + 1 .. value'last - 1);
                end if;
                return value;
              end;
            end if;
          end;
        end if;
      end;
    end loop;
    Ada.Text_IO.Close (file);
    return "";
  exception
    when Storage_Error =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      raise;
    when others =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      return "";
  end read_ini_value;

  function read_xfce_theme (path : String) return String
  is
    file : Ada.Text_IO.File_Type;
  begin
    if not bounded_file (path, MAX_CONFIG_BYTES) then
      return "";
    end if;

    Ada.Text_IO.Open (file, Ada.Text_IO.In_File, path);
    while not Ada.Text_IO.End_Of_File (file) loop
      declare
        raw : constant String := Ada.Text_IO.Get_Line (file);
        name_pos : constant Natural :=
          Ada.Strings.Fixed.Index (raw, "name=""IconThemeName""");
        value_pos : constant Natural :=
          Ada.Strings.Fixed.Index (raw, "value=""");
      begin
        if name_pos /= 0 and then value_pos /= 0 then
          declare
            first : constant Natural := value_pos + 7;
            last  : Natural := 0;
          begin
            if first <= raw'last then
              for cursor in first .. raw'last loop
                if raw(cursor) = '"' then
                  last := cursor - 1;
                  exit;
                end if;
              end loop;
            end if;
            if last >= first then
              Ada.Text_IO.Close (file);
              return raw(first .. last);
            end if;
          end;
        end if;
      end;
    end loop;
    Ada.Text_IO.Close (file);
    return "";
  exception
    when Storage_Error =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      raise;
    when others =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      return "";
  end read_xfce_theme;

  function current_theme return String
  is
    cfg     : constant String := config_home;
    desktop : constant String :=
      lower (Ada.Environment_Variables.Value ("XDG_CURRENT_DESKTOP", ""));
  begin
    if cfg'length > 0 and then
       Ada.Strings.Fixed.Index (desktop, "xfce") /= 0
    then
      declare
        value : constant String := read_xfce_theme
          (cfg & "/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml");
      begin
        if value'length > 0 then
          return value;
        end if;
      end;
    end if;

    if cfg'length > 0 and then
       (Ada.Strings.Fixed.Index (desktop, "kde") /= 0 or else
        Ada.Strings.Fixed.Index (desktop, "plasma") /= 0)
    then
      declare
        value : constant String :=
          read_ini_value (cfg & "/kdeglobals", "Icons", "Theme");
      begin
        if value'length > 0 then
          return value;
        end if;
      end;
    end if;

    if cfg'length > 0 then
      declare
        value : constant String :=
          read_ini_value
            (cfg & "/gtk-4.0/settings.ini",
             "Settings",
             "gtk-icon-theme-name");
      begin
        if value'length > 0 then
          return value;
        end if;
      end;

      declare
        value : constant String :=
          read_ini_value
            (cfg & "/gtk-3.0/settings.ini",
             "Settings",
             "gtk-icon-theme-name");
      begin
        if value'length > 0 then
          return value;
        end if;
      end;
    end if;

    return "default";
  end current_theme;

  function valid_theme_name (name : String) return Boolean is
  begin
    if name'length = 0 or else name'length > 255 then
      return False;
    end if;

    for ch of name loop
      if Character'Pos(ch) > 16#7F# or else ch = ',' or else ch = ' ' or else
         ch = '/' or else Character'Pos(ch) = 16#5C# or else
         Character'Pos(ch) = 0
      then
        return False;
      end if;
    end loop;
    return True;
  end valid_theme_name;

  procedure add_directory_names
    (target : in out Directory_Vectors.Vector;
     text   : String)
  is
    names : String_Vectors.Vector;
  begin
    append_csv (names, text, MAX_THEME_DIRECTORIES);
    for name of names loop
      exit when
        target.length >= Ada.Containers.Count_Type(MAX_THEME_DIRECTORIES);

      declare
        duplicate : Boolean := False;
      begin
        for item of target loop
          if To_String (item.name) = name then
            duplicate := True;
            exit;
          end if;
        end loop;

        if not duplicate then
          target.append
            (Directory_Entry'(name => To_Unbounded_String(name), others => <>));
        end if;
      end;
    end loop;
  end add_directory_names;

  function find_directory
    (directories : Directory_Vectors.Vector;
     name        : String) return Natural
  is
  begin
    if directories.is_empty then
      return 0;
    end if;

    for index in directories.first_index .. directories.last_index loop
      if To_String (directories(index).name) = name then
        return Natural(index);
      end if;
    end loop;
    return 0;
  end find_directory;

  function parse_natural
    (value  : String;
     parsed : out Natural) return Boolean is
  begin
    parsed := Natural'Value (trimmed(value));
    return True;
  exception
    when others =>
      parsed := 0;
      return False;
  end parse_natural;

  function parse_theme_index
    (path : String;
     data : out Theme_Metadata) return Boolean
  is
    file    : Ada.Text_IO.File_Type;
    section : Unbounded_String;
  begin
    data := (others => <>);
    if not bounded_file (path, MAX_INDEX_BYTES) then
      return False;
    end if;

    Ada.Text_IO.Open (file, Ada.Text_IO.In_File, path);
    while not Ada.Text_IO.End_Of_File (file) loop
      declare
        raw : constant String := trimmed (Ada.Text_IO.Get_Line (file));
      begin
        if raw'length = 0 or else raw(raw'first) = '#' or else
           raw(raw'first) = ';'
        then
          null;
        elsif raw'length >= 2 and then
              raw(raw'first) = '[' and then raw(raw'last) = ']'
        then
          section :=
            To_Unbounded_String
              (trimmed (raw(raw'first + 1 .. raw'last - 1)));
        else
          declare
            equal_at : Natural := 0;
          begin
            for cursor in raw'range loop
              if raw(cursor) = '=' then
                equal_at := cursor;
                exit;
              end if;
            end loop;

            if equal_at /= 0 then
              declare
                key : constant String :=
                  trimmed (raw(raw'first .. equal_at - 1));
                value : constant String :=
                  trimmed (raw(equal_at + 1 .. raw'last));
                sec : constant String := To_String(section);
              begin
                if sec = "Icon Theme" then
                  if key = "Directories" or else
                     key = "ScaledDirectories"
                  then
                    add_directory_names (data.directories, value);
                  elsif key = "Inherits" then
                    append_csv
                      (data.inherits, value, MAX_INHERITED_THEMES);
                  end if;
                else
                  declare
                    position : constant Natural :=
                      find_directory (data.directories, sec);
                    number : Natural := 0;
                  begin
                    if position /= 0 then
                      if key = "Size" then
                        if not parse_natural (value, number) or else
                           number = 0 or else
                           number > MAX_DECLARED_ICON_EXTENT
                        then
                          return False;
                        end if;
                        data.directories(Positive(position)).size := number;
                      elsif key = "Scale" then
                        if not parse_natural (value, number) or else
                           number = 0 or else number > 16
                        then
                          return False;
                        end if;
                        data.directories(Positive(position)).scale :=
                          Positive(number);
                      elsif key = "MinSize" then
                        if not parse_natural (value, number) or else
                           number = 0 or else
                           number > MAX_DECLARED_ICON_EXTENT
                        then
                          return False;
                        end if;
                        data.directories(Positive(position)).min_size := number;
                      elsif key = "MaxSize" then
                        if not parse_natural (value, number) or else
                           number = 0 or else
                           number > MAX_DECLARED_ICON_EXTENT
                        then
                          return False;
                        end if;
                        data.directories(Positive(position)).max_size := number;
                      elsif key = "Threshold" then
                        if not parse_natural (value, number) or else
                           number > MAX_DECLARED_ICON_EXTENT
                        then
                          return False;
                        end if;
                        data.directories(Positive(position)).threshold := number;
                      elsif key = "Type" then
                        if value = "Fixed" then
                          data.directories(Positive(position)).kind :=
                            Fixed_Directory;
                        elsif value = "Scalable" then
                          data.directories(Positive(position)).kind :=
                            Scalable_Directory;
                        elsif value = "Threshold" then
                          data.directories(Positive(position)).kind :=
                            Threshold_Directory;
                        end if;
                      end if;
                    end if;
                  end;
                end if;
              end;
            end if;
          end;
        end if;
      end;
    end loop;
    Ada.Text_IO.Close (file);

    if data.directories.is_empty and then data.inherits.is_empty then
      return False;
    end if;

    if not data.directories.is_empty then
      for item of data.directories loop
        if item.size = 0 then
          return False;
        end if;
      end loop;

      for index in
        data.directories.first_index .. data.directories.last_index
      loop
        if data.directories(index).min_size = 0 then
          data.directories(index).min_size := data.directories(index).size;
        end if;
        if data.directories(index).max_size = 0 then
          data.directories(index).max_size := data.directories(index).size;
        end if;
        if data.directories(index).min_size >
           data.directories(index).max_size
        then
          return False;
        end if;
      end loop;
    end if;

    data.valid := True;
    return True;
  exception
    when Storage_Error =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      raise;
    when others =>
      if Ada.Text_IO.Is_Open (file) then
        Ada.Text_IO.Close (file);
      end if;
      return False;
  end parse_theme_index;

  function load_theme_metadata
    (bases : String_Vectors.Vector;
     theme : String;
     data  : out Theme_Metadata) return Boolean
  is
  begin
    data := (others => <>);
    if not valid_theme_name (theme) then
      return False;
    end if;

    for base of bases loop
      declare
        index_path : constant String :=
          base & "/" & theme & "/index.theme";
      begin
        if exists_file (index_path) then
          return parse_theme_index (index_path, data);
        end if;
      end;
    end loop;
    return False;
  end load_theme_metadata;

  function directory_distance
    (directory        : Directory_Entry;
     requested_extent : Guiyom.Extent) return Interfaces.Unsigned_64
  is
    requested : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(requested_extent);
    scale     : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(directory.scale);
    low       : Interfaces.Unsigned_64;
    high      : Interfaces.Unsigned_64;
    nominal   : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(directory.size) * scale;
  begin
    case directory.kind is
      when Fixed_Directory =>
        if nominal >= requested then
          return nominal - requested;
        end if;
        return requested - nominal;

      when Scalable_Directory =>
        low  := Interfaces.Unsigned_64(directory.min_size) * scale;
        high := Interfaces.Unsigned_64(directory.max_size) * scale;

      when Threshold_Directory =>
        declare
          min_unscaled : constant Natural :=
            (if directory.size > directory.threshold
             then directory.size - directory.threshold
             else 0);
        begin
          low  := Interfaces.Unsigned_64(min_unscaled) * scale;
          high :=
            Interfaces.Unsigned_64(directory.size + directory.threshold) * scale;
        end;
    end case;

    if requested < low then
      return low - requested;
    elsif requested > high then
      return requested - high;
    end if;
    return 0;
  end directory_distance;

  function directory_matches
    (directory        : Directory_Entry;
     requested_extent : Guiyom.Extent) return Boolean
  is
    requested : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(requested_extent);
    size      : constant Interfaces.Unsigned_64 :=
      Interfaces.Unsigned_64(directory.size);
  begin
    if directory.scale /= 1 then
      return False;
    end if;

    case directory.kind is
      when Fixed_Directory =>
        return size = requested;

      when Scalable_Directory =>
        return
          Interfaces.Unsigned_64(directory.min_size) <= requested and then
          requested <= Interfaces.Unsigned_64(directory.max_size);

      when Threshold_Directory =>
        declare
          low : constant Interfaces.Unsigned_64 :=
            Interfaces.Unsigned_64
              ((if directory.size > directory.threshold
                then directory.size - directory.threshold
                else 0));
          high : constant Interfaces.Unsigned_64 :=
            Interfaces.Unsigned_64(directory.size + directory.threshold);
        begin
          return low <= requested and then requested <= high;
        end;
    end case;
  end directory_matches;

  function candidate_path
    (base      : String;
     theme     : String;
     directory : String;
     name      : String;
     extension : String) return String is
  begin
    return base & "/" & theme & "/" & directory & "/" & name & extension;
  end candidate_path;

  function ends_with (value : String; suffix : String) return Boolean is
  begin
    return value'length >= suffix'length and then
      value(value'last - suffix'length + 1 .. value'last) = suffix;
  end ends_with;

  function symbolic_asset (name : String; path : String) return Boolean
  is
    icon_name : constant String := lower(name);
    icon_path : constant String := lower(path);
  begin
    return ends_with (icon_name, "-symbolic") or else
      ends_with (icon_name, "-symbolic-ltr") or else
      ends_with (icon_name, "-symbolic-rtl") or else
      ends_with (icon_path, ".symbolic.png");
  end symbolic_asset;

  function make_resolution
    (path : String;
     name : String) return Resolution
  is
    result : Resolution;
  begin
    if path'length = 0 or else path'length > MAX_RESOLVED_PATH_BYTES then
      result.status := Failed;
      return result;
    end if;

    result.status      := Resolved;
    result.path_length := path'length;
    result.path(1 .. path'length) := path;
    if symbolic_asset (name, path) then
      result.color_mode := Guiyom.Render_Resources.Theme_Foreground;
    end if;
    return result;
  end make_resolution;

  function first_existing
    (base      : String;
     theme     : String;
     directory : String;
     name      : String) return Resolution
  is
    png_path : constant String :=
      candidate_path (base, theme, directory, name, ".png");
    svg_path : constant String :=
      candidate_path (base, theme, directory, name, ".svg");
  begin
    if exists_file (png_path) then
      return make_resolution (png_path, name);
    elsif exists_file (svg_path) then
      return make_resolution (svg_path, name);
    end if;
    return (others => <>);
  end first_existing;

  function lookup_in_theme
    (bases            : String_Vectors.Vector;
     theme            : String;
     name             : String;
     requested_extent : Guiyom.Extent;
     metadata         : Theme_Metadata) return Resolution
  is
    result        : Resolution;
    best          : Resolution;
    best_distance : Interfaces.Unsigned_64 := Interfaces.Unsigned_64'Last;
  begin
    -- Freedesktop phase 1: first exact-size match in directory/base order.
    for directory of metadata.directories loop
      if directory_matches (directory, requested_extent) then
        for base of bases loop
          result :=
            first_existing
              (base, theme, To_String(directory.name), name);
          if result.status = Resolved then
            return result;
          elsif result.status = Failed then
            return result;
          end if;
        end loop;
      end if;
    end loop;

    -- Phase 2: closest size, retaining the first result for equal distance.
    for directory of metadata.directories loop
      declare
        current_distance : constant Interfaces.Unsigned_64 :=
          directory_distance (directory, requested_extent);
      begin
        if current_distance < best_distance then
          for base of bases loop
            result :=
              first_existing
                (base, theme, To_String(directory.name), name);
            if result.status = Failed then
              return result;
            elsif result.status = Resolved then
              best := result;
              best_distance := current_distance;
              exit;
            end if;
          end loop;
        end if;
      end;
    end loop;

    return best;
  end lookup_in_theme;

  function theme_seen
    (visited : String_Vectors.Vector;
     theme   : String) return Boolean is
  begin
    for item of visited loop
      if item = theme then
        return True;
      end if;
    end loop;
    return False;
  end theme_seen;

  function lookup_recursive
    (bases            : String_Vectors.Vector;
     theme            : String;
     name             : String;
     requested_extent : Guiyom.Extent;
     visited          : in out String_Vectors.Vector;
     depth            : Natural) return Resolution
  is
    metadata : Theme_Metadata;
    result   : Resolution;
  begin
    if depth >= MAX_THEME_DEPTH or else
       not valid_theme_name (theme) or else
       theme_seen (visited, theme)
    then
      return (others => <>);
    end if;

    append_unique (visited, theme, MAX_INHERITED_THEMES);
    if not load_theme_metadata (bases, theme, metadata) then
      return (others => <>);
    end if;

    result :=
      lookup_in_theme
        (bases, theme, name, requested_extent, metadata);
    if result.status /= Unavailable then
      return result;
    end if;

    for parent of metadata.inherits loop
      result :=
        lookup_recursive
          (bases, parent, name, requested_extent, visited, depth + 1);
      if result.status /= Unavailable then
        return result;
      end if;
    end loop;

    return (others => <>);
  end lookup_recursive;

  function fallback_icon
    (bases : String_Vectors.Vector;
     name  : String) return Resolution
  is
    result : Resolution;
  begin
    for base of bases loop
      declare
        png_path : constant String := base & "/" & name & ".png";
        svg_path : constant String := base & "/" & name & ".svg";
      begin
        if exists_file (png_path) then
          return make_resolution (png_path, name);
        elsif exists_file (svg_path) then
          return make_resolution (svg_path, name);
        end if;
      end;
    end loop;
    return result;
  end fallback_icon;

  function resolve
    (name             : String;
     requested_extent : Guiyom.Extent)
  return Resolution
  is
    bases   : constant String_Vectors.Vector := base_directories;
    theme   : constant String := current_theme;
    visited : String_Vectors.Vector;
    result  : Resolution;
  begin
    if name'length = 0 or else requested_extent = 0 then
      raise Program_Error with
        "Guiyom.Icon_Theme_Resolver: invalid internal request";
    end if;

    if valid_theme_name (theme) then
      result :=
        lookup_recursive
          (bases, theme, name, requested_extent, visited, 0);
      if result.status /= Unavailable then
        return result;
      end if;
    end if;

    if theme /= "hicolor" then
      visited.clear;
      result :=
        lookup_recursive
          (bases, "hicolor", name, requested_extent, visited, 0);
      if result.status /= Unavailable then
        return result;
      end if;
    end if;

    return fallback_icon (bases, name);
  exception
    when Storage_Error =>
      raise;
    when Program_Error =>
      raise;
    when others =>
      return (status => Failed, others => <>);
  end resolve;

  function path_value (value : Resolution) return String is
  begin
    if value.path_length = 0 then
      return "";
    end if;
    return value.path (1 .. value.path_length);
  end path_value;

end Guiyom.Icon_Theme_Resolver;
