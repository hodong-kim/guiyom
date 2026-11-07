-- ============================================================================
-- guiyom-provider_identity.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Provider_Identity is

  use type Identity_Word;

  procedure validate_non_null
    (high_word : Identity_Word;
     low_word  : Identity_Word) is
  begin
    if high_word = 0 and then low_word = 0 then
      raise Program_Error with "identity value must not be null";
    end if;
  end validate_non_null;

  function make_provider_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Provider_Id is
  begin
    validate_non_null (high_word, low_word);

    return (high_word => high_word,
            low_word  => low_word);
  end make_provider_id;

  function make_profile_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Profile_Id is
  begin
    validate_non_null (high_word, low_word);

    return (high_word => high_word,
            low_word  => low_word);
  end make_profile_id;

  function make_resource_family_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Resource_Family_Id is
  begin
    validate_non_null (high_word, low_word);

    return (high_word => high_word,
            low_word  => low_word);
  end make_resource_family_id;

  function is_null (identity : Provider_Id) return Boolean is
  begin
    return identity.high_word = 0 and then identity.low_word = 0;
  end is_null;

  function is_null (identity : Profile_Id) return Boolean is
  begin
    return identity.high_word = 0 and then identity.low_word = 0;
  end is_null;

  function is_null (identity : Resource_Family_Id) return Boolean is
  begin
    return identity.high_word = 0 and then identity.low_word = 0;
  end is_null;

  function high_word (identity : Provider_Id) return Identity_Word is
  begin
    return identity.high_word;
  end high_word;

  function high_word (identity : Profile_Id) return Identity_Word is
  begin
    return identity.high_word;
  end high_word;

  function high_word (identity : Resource_Family_Id) return Identity_Word is
  begin
    return identity.high_word;
  end high_word;

  function low_word (identity : Provider_Id) return Identity_Word is
  begin
    return identity.low_word;
  end low_word;

  function low_word (identity : Profile_Id) return Identity_Word is
  begin
    return identity.low_word;
  end low_word;

  function low_word (identity : Resource_Family_Id) return Identity_Word is
  begin
    return identity.low_word;
  end low_word;

end Guiyom.Provider_Identity;
