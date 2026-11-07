-- ============================================================================
-- guiyom-provider_identity.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Interfaces;

package Guiyom.Provider_Identity is
  pragma preelaborate;

  subtype Identity_Word is Interfaces.Unsigned_64;

  type Provider_Id is private;
  type Profile_Id is private;
  type Resource_Family_Id is private;

  NULL_PROVIDER_ID        : constant Provider_Id;
  NULL_PROFILE_ID         : constant Profile_Id;
  NULL_RESOURCE_FAMILY_ID : constant Resource_Family_Id;

  -- The all-zero value is reserved for uninitialized or invalid identities.
  function make_provider_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Provider_Id;

  function make_profile_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Profile_Id;

  function make_resource_family_id
    (high_word : Identity_Word;
     low_word  : Identity_Word)
  return Resource_Family_Id;

  function is_null (identity : Provider_Id) return Boolean;
  function is_null (identity : Profile_Id) return Boolean;
  function is_null (identity : Resource_Family_Id) return Boolean;

  function high_word (identity : Provider_Id) return Identity_Word;
  function high_word (identity : Profile_Id) return Identity_Word;
  function high_word (identity : Resource_Family_Id) return Identity_Word;

  function low_word (identity : Provider_Id) return Identity_Word;
  function low_word (identity : Profile_Id) return Identity_Word;
  function low_word (identity : Resource_Family_Id) return Identity_Word;

private

  type Identity_Value is record
    high_word : Identity_Word := 0;
    low_word  : Identity_Word := 0;
  end record
  with size => 128;

  type Provider_Id is new Identity_Value
  with size => 128;

  type Profile_Id is new Identity_Value
  with size => 128;

  type Resource_Family_Id is new Identity_Value
  with size => 128;

  NULL_PROVIDER_ID        : constant Provider_Id := (0, 0);
  NULL_PROFILE_ID         : constant Profile_Id := (0, 0);
  NULL_RESOURCE_FAMILY_ID : constant Resource_Family_Id := (0, 0);

end Guiyom.Provider_Identity;
