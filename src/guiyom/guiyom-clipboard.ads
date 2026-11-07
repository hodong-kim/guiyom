-- ============================================================================
-- guiyom-clipboard.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
limited with Guiyom.Session;
with Interfaces;
with System;

package Guiyom.Clipboard is

  -- Opaque Session-bound cancellation token. Equality is meaningful only as
  -- token identity; no numeric ordering or sequence value is exposed.
  -- Discard a token after its terminal completion callback. Using a token
  -- after the owning Session object's physical storage lifetime is a caller
  -- lifetime violation.
  type Request_Id is private;
  NO_REQUEST_ID : constant Request_Id;

  -- `Submission_Busy` reports bounded Session admission pressure. The first
  -- public slice queues neither multiple reads nor an operation behind an
  -- outstanding read.
  type Submission_Result is
    (Submission_Accepted,
     Submission_Busy,
     Submission_Unsupported,
     Submission_Closed,
     Submission_Invalid_Text,
     Submission_Resource_Limit);

  -- `Completion_Unavailable` means text reads are supported but the native
  -- environment cannot currently expose an authoritative Clipboard value.
  -- `text` carries Clipboard content only for `Completion_Text` and that
  -- content may itself be empty. Every other completion supplies the empty
  -- String as a status-only payload.
  type Completion_Result is
    (Completion_Text,
     Completion_No_Text,
     Completion_Unsupported,
     Completion_Unavailable,
     Completion_External_Failure,
     Completion_Resource_Limit,
     Completion_Cancelled);

  type Text_Completion_Callback is access procedure
    (result    : Completion_Result;
     text      : String;
     user_data : System.Address);

  type Changed_Callback is access procedure
    (user_data : System.Address);

  --! summary: Requests replacement of the Session's ordinary Clipboard text.
  --! contract: Clipboard text is a well-formed UTF-8 byte sequence. Invalid
  --! UTF-8 is rejected as `Submission_Invalid_Text`.
  --! contract: `Submission_Accepted` means Guiyom copied `text` into its own
  --! lifetime; native ownership may be realized later by the backend.
  --! contract: Empty text is content and is not equivalent to `clear`.
  --! contract: A later accepted `set_text` or `clear` may supersede an earlier
  --! write that has not reached native ownership; intermediate accepted values
  --! are not promised to become externally observable.
  --! returns: `Submission_Unsupported`, `Submission_Closed`,
  --! `Submission_Busy`, `Submission_Invalid_Text`, or
  --! `Submission_Resource_Limit` reject admission without
  --! retaining caller storage.
  procedure set_text
    (session : in out Guiyom.Session.Context;
     text    : String;
     result  : out Submission_Result);

  --! summary: Requests removal of Guiyom-owned ordinary Clipboard content.
  --! contract: An external Clipboard owner must not be cleared by this
  --! operation merely because ownership changed before native execution.
  procedure clear
    (session : in out Guiyom.Session.Context;
     result  : out Submission_Result);

  --! summary: Asynchronously requests the current ordinary Clipboard text.
  --! contract: `callback` must not be null.
  --! contract: On `Submission_Accepted`, `request` is not `NO_REQUEST_ID`, is
  --! bound to this Session, and exactly one terminal completion is delivered
  --! unless external callback code itself
  --! violates the callback contract.
  --! contract: On rejected admission, `request` is `NO_REQUEST_ID` and no
  --! completion callback is scheduled for that call. Request identities are
  --! never recycled within one physical Session storage lifetime; exhaustion
  --! is reported as `Submission_Resource_Limit`.
  --! contract: `Completion_Text` always carries well-formed UTF-8. A native
  --! peer that advertises text but supplies malformed UTF-8 terminates as
  --! `Completion_External_Failure`.
  --! ownership: Completion `text` is borrowed for the callback duration only;
  --! copy it before returning when longer retention is required.
  --! ownership: Callback code and `user_data` remain caller-owned and must stay
  --! valid until the terminal completion callback returns.
  --! notes: Native transfer never runs synchronously on the caller flow. A
  --! completion is delivered from a Session processing opportunity; Session
  --! teardown may deliver `Completion_Cancelled` while settling accepted work.
  procedure request_text
    (session   : in out Guiyom.Session.Context;
     callback  : Text_Completion_Callback;
     user_data : System.Address := System.NULL_ADDRESS;
     request   : out Request_Id;
     result    : out Submission_Result);

  --! summary: Requests cancellation of one accepted text request.
  --! returns: True only while `request` still names the active request owned by
  --! `session`. A token from another Session, a completed request, or
  --! `NO_REQUEST_ID` returns False without affecting current work.
  --! notes: Successful cancellation still terminates through the request's
  --! completion callback as `Completion_Cancelled`; it is not a callback-join
  --! operation.
  function cancel_request
    (session : in out Guiyom.Session.Context;
     request : Request_Id) return Boolean;

  --! summary: Registers the Session's one coalesced Clipboard-change callback.
  --! contract: `callback` must not be null.
  --! contract: A second registration is rejected as `Submission_Busy` until the
  --! existing registration is cleared. A change callback is an observation hint
  --! and does not contain or promise every intermediate Clipboard value.
  --! ownership: Callback code and `user_data` are borrowed and remain
  --! caller-owned for the registration lifetime and any already-admitted
  --! callback execution.
  procedure set_changed_callback
    (session   : in out Guiyom.Session.Context;
     callback  : Changed_Callback;
     user_data : System.Address := System.NULL_ADDRESS;
     result    : out Submission_Result);

  --! summary: Removes the Session's registered Clipboard-change callback.
  --! notes: This closes future callback admission but is not a callback-join
  --! operation. If Session processing can overlap this call, the caller must
  --! externally synchronize before reclaiming callback code or `user_data` that
  --! an already-admitted callback may still use.
  procedure clear_changed_callback
    (session : in out Guiyom.Session.Context);

private

  type Request_Id is record
    owner    : System.Address := System.NULL_ADDRESS;
    sequence : Interfaces.Unsigned_64 := 0;
  end record;

  NO_REQUEST_ID : constant Request_Id :=
    (owner => System.NULL_ADDRESS, sequence => 0);

end Guiyom.Clipboard;
