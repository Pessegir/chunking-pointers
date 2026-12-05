function eyeTrackMessage(eyeTrack, fmt, varargin)
%EYETRACKMESSAGE  Write an event marker into the EDF, if tracking is live.
%
%   eyeTrackMessage(eyeTrack, 'ENCODING_ONSET')
%   eyeTrackMessage(eyeTrack, 'CHUNK_ID %d', ChunkID)
%
%   A no-op when eye tracking is disabled or failed to initialize, so call
%   sites never need their own `if` guard.
%
%   Messages are timestamped by the tracker on arrival. Send them immediately
%   after the Screen('Flip') they refer to, so the marker sits as close as
%   possible to the actual stimulus onset.
%
%   The string is formatted HERE with sprintf and handed to Eyelink as a single
%   ready-made message, rather than passing the format and its arguments
%   through. Two reasons: the Eyelink mex wants scalar numeric arguments and
%   errors on a vector (passing `ChunkCornerSet(c,:)` as one argument used to
%   break this), whereas sprintf expands a vector across the specifiers as you
%   would expect; and it removes any dependence on how a particular EyeLink
%   toolbox version does its own formatting.

%   THROTTLING. The tracker's message queue overflows if messages arrive faster
%   than it can timestamp them, and it then drops them and writes
%   "ERROR MESSAGES LOST <n>" into the EDF instead. Pilot sbj_88 lost 1829
%   messages on 151 of 152 trials: the ~13 calls that fire back-to-back before
%   the encoding flip saturated the link, and TRANSITION_TYPE (93% lost) and
%   ITEM_POS (94% lost) - the two markers carrying the per-trial display layout -
%   were exactly the ones destroyed.
%
%   A minimum gap between consecutive messages fixes it without touching the
%   marker vocabulary. The wait happens BEFORE a message, not after, so it only
%   ever delays a message that follows hard on another one's heels. Any marker
%   sent straight after a Screen('Flip') has a whole frame of separation already
%   and is never delayed, which is what keeps the timing markers exact.
%
%   Set eyeTrack.msgGapMs = 0 to disable.

persistent lastSend
if isempty(lastSend), lastSend = 0; end

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

if isempty(varargin)
    msg = fmt;
else
    msg = sprintf(fmt, varargin{:});
end

gap = 0.002;                                   % 2 ms default
if isfield(eyeTrack, 'msgGapMs') && ~isempty(eyeTrack.msgGapMs)
    gap = eyeTrack.msgGapMs / 1000;
end

if gap > 0
    due = lastSend + gap;
    if GetSecs < due
        WaitSecs('UntilTime', due);
    end
end

Eyelink('message', '%s', msg);
lastSend = GetSecs;
end
