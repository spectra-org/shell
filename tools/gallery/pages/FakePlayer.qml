import QtQuick

// A fake MPRIS player (the MprisPlayer properties the design reads).
QtObject {
    property string identity: "Spotify"
    property string dbusName: "org.mpris.MediaPlayer2.spotify"
    property string desktopEntry: ""
    property var metadata: ({})
    property string trackTitle: "Weightless"
    property string trackArtist: "Marconi Union"
    property string trackAlbum: "Weightless (Ambient Transmissions Vol. 2)"
    property string trackArtUrl: ""
    property bool isPlaying: true
    property bool canControl: true
    property bool canSeek: true
    property bool positionSupported: true
    property bool lengthSupported: true
    property real position: 194
    property real length: 488
    property bool canGoPrevious: true
    property bool canGoNext: true
    property bool canTogglePlaying: true
    property bool volumeSupported: true
    property real volume: 0.62

    function togglePlaying() {
        isPlaying = !isPlaying;
    }
}
