import QtQuick
import QtMultimedia

// Lazy MediaPlayer loader so QtMultimedia does not probe GPU video decoders while idle in the panel.
Item {
    id: soundHelper

    function playSound(filePath) {
        if (!filePath) return;
        playerLoader.active = true;
        var player = playerLoader.item;
        if (!player) return;
        var src = filePath.indexOf("://") !== -1 ? filePath : ("file://" + filePath);
        player.stop();
        player.source = src;
        player.play();
    }

    Loader {
        id: playerLoader
        active: false
        sourceComponent: Component {
            MediaPlayer {
                id: mp
                property MediaDevices devices: MediaDevices {}
                audioOutput: AudioOutput {
                    device: mp.devices.defaultAudioOutput
                    volume: 0.85
                }
            }
        }
    }
}
