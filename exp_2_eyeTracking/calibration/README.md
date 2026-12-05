# calibration/

Screen calibrations live here, one file per machine and resolution:

    screenCal_<host>_<width>x<height>.mat

Created the first time you run either phase with `useDegreeSizing = true`. You
are asked to match an on-screen rectangle to a real bank/ID card and to enter
the viewing distance; from that the code derives pixels per degree and sizes the
stimuli in degrees of visual angle.

The file is reused on later runs, so the calibration is a one-off per machine.
To redo it, set `recalibrateScreen = true` in the entry point, or delete the
file.

**Do not copy these between machines** - they encode one display's pixel pitch
and one seating distance.
