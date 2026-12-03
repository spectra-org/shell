# programs.spectra.recording: recording and game clips without a password prompt.
{
    config,
    lib,
    ...
}: {
    options.programs.spectra.recording.enable = lib.mkEnableOption ''
        gpu-screen-recorder's capability wrapper, so recording and game
        clips start without asking for your password. Without it the
        recorder asks polkit (pkexec) for the right to capture the screen
        every time a recording or the clip buffer starts. Sets
        `programs.gpu-screen-recorder.enable`'';

    config = lib.mkIf config.programs.spectra.recording.enable {
        programs.gpu-screen-recorder.enable = true;
    };
}
