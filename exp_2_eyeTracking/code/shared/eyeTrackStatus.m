function eyeTrackStatus(eyeTrack, fmt, varargin)
%EYETRACKSTATUS  Put a line on the EyeLink Host operator display.
%
%   eyeTrackStatus(eyeTrack, 'BLOCK %d/%d  TRIAL %d/%d', b, nB, t, nT)
%
%   Writes the Host PC's `record_status_message`, the status line shown at the
%   bottom of the operator display while recording. Call it BEFORE
%   eyeTrackStart, so the line is already up when that trial starts recording.
%
%   A no-op when eye tracking is disabled or failed to initialize, like every
%   other eyeTrack* helper.
%
%   WHY THIS EXISTS. Until now the experiment sent trial and block numbers only
%   as EDF *messages*. Those land in the data file and are invisible on the Host
%   laptop, so the operator watching the session had no idea which trial was
%   running - which makes it hard to tell a tracking problem from a normal pause,
%   or to note down where something went wrong.
%
%   This is a COMMAND, not a message: it configures the Host display and does not
%   appear in the EDF. The per-trial EDF markers are unchanged and remain the
%   record the analysis reads.
%
%   The string is formatted here with sprintf and handed over complete, for the
%   same reason eyeTrackMessage does it: the Eyelink mex is unreliable about
%   doing its own formatting, and this removes any dependence on the toolbox
%   version. The Host truncates around 80 characters, so keep it short.

if ~eyeTrack.enabled || ~eyeTrack.initialized
    return
end

if isempty(varargin)
    msg = fmt;
else
    msg = sprintf(fmt, varargin{:});
end
if numel(msg) > 78
    msg = msg(1:78);
end

% Double quotes are required around the text by the Host's command parser.
Eyelink('command', sprintf('record_status_message "%s"', msg));
end
