# programs.spectra.recording: recording and game clips without a password prompt.
{
    config,
    lib,
    ...
}: {
    options.programs.spectra.recording.enable = lib.mkEnableOption ''
        gpu-screen-recorder's capability wrapper, so recording and game
        clips start without a password prompt'';

    config = lib.mkIf config.programs.spectra.recording.enable {
        programs.gpu-screen-recorder.enable = true;
    };
}
