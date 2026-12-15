# Windows video playback on software adapters

The package comes from [video_player_win at 017d394c](https://github.com/jakky1/video_player_win/tree/017d394c1a6a4c721e7e67ad24eedf91e666d00f). The BSD-3-Clause licence and application sources are included. Upstream examples and development files are omitted.

If creating the D3D11 device fails with `DXGI_ERROR_UNSUPPORTED`, retry on the same Flutter adapter with zero creation flags. This allows Media Foundation to decode in software and keeps the video textures on Flutter's adapter.

The Dart wrappers import Flutter widgets directly and use explicit method-channel types to pass OciDeck's strict analysis.

The [Windows MP4 probe](https://github.com/brennodewinter/Ocideck/actions/runs/49528462144/job/152486126720) verified initialization, playback, seeking and pausing. The probe was run for OciDeck issue #3659.
