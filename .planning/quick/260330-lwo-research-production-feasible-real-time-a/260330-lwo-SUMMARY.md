# 260330-lwo Summary

## Task

Research production-feasible real-time Android screen mirroring without a third-party runtime dependency, comparing `adb screenrecord`, shell video streams, and screenshot polling for OpenMob.

## Findings

- `adb shell screenrecord` is officially documented as a recording utility that writes an MPEG-4 file, not as a stable mirroring transport.
- AOSP `screenrecord` does support unofficial raw H.264 output to stdout via `--output-format=h264` and `-`, but this is exposed in source as an internal/undocumented option path.
- Official Android docs still list important recording limitations for `screenrecord`, including no audio, no rotation support during recording, and recorder-style behavior.
- Community usage (`adb exec-out screenrecord --output-format=h264 - | ffplay -`) works, but it depends on an external decoder/player and tends to need tuning for latency, buffering, and corruption handling.
- `scrcpy` is the more production-grade reference design:
  - device-side MediaCodec encoding
  - adb tunnel transport
  - raw packet streaming over sockets
  - client-side decode with minimal buffering
  - explicit handling of rotation/reset
- OpenMob already contains a partial `scrcpy`-style direction in `scrcpy_stream_service.dart`, but `live_mirror.dart` currently falls back to screenshot polling because the decode/playback layer is not reliable in the current packaging.

## Recommendation

For production:

1. Do not build real-time mirroring on top of `adb screenrecord`.
2. Do not continue with screenshot polling as the long-term mirror path.
3. Treat `scrcpy`'s architecture as the correct baseline:
   - adb-forwarded socket stream
   - device-side MediaCodec encoder
   - explicit frame metadata/protocol
   - host-side low-latency decode and render
4. For OpenMob specifically, the blocker is not Android capture anymore; it is the host decode/render stack in Flutter desktop.

## Practical Architecture Call

- Best path: finish and harden the existing `scrcpy_stream_service.dart` path with a reliable decode/render layer.
- Avoid the `screenrecord -> stdout -> ffplay/mpv` design for production because it would still introduce an external playback dependency and give weaker control over latency, rotation, and stream lifecycle.
- If "no third-party dependency" means "no separate user-installed app like scrcpy/mpv/ffplay", then bundling a small internal native decoder path is acceptable and much more robust than depending on `screenrecord`.

## Repo Impact

- Existing mirror fallback:
  - `openmob_hub/lib/ui/widgets/live_mirror.dart`
- Existing stream service:
  - `openmob_hub/lib/services/scrcpy_stream_service.dart`
- Existing preview polling:
  - `openmob_hub/lib/services/screenshot_service.dart`

## Conclusion

`adb screenrecord` is useful as a debugging hack and research tool, but not the right production foundation for OpenMob mirroring.

The production direction should be:

device encoder + adb socket transport + host decoder

which is effectively the `scrcpy` model, whether implemented by bundling scrcpy pieces or by implementing a compatible internal path.
