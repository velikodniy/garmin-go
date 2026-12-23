# Pocket Go

Play 9×9 Go offline on a Garmin fēnix 7S. You play Black against the watch on Easy, Medium or Hard. The app saves your game on the watch and resumes it when you return.

## Play

- **Touch:** Tap an intersection, then press **START** to play.
- **Buttons:** Use **UP/DOWN** to choose a row, press **START**, then use **UP/DOWN** to choose a column. Press **START** to play or **BACK** to cancel.
- **Menu:** Hold **UP** to pass, get a hint, change difficulty or start a new game.

Select a stone to see how many liberties its group has. A hint explains the suggested move. Press **START** to highlight a suggested stone without playing it.

After two consecutive passes, select stones to mark dead groups. Hold **UP** and choose **Finish & score**. If White disagrees, play resumes.

Pocket Go uses [area scoring](https://www.britgo.org/files/rules/rulesofplay.pdf): each stone on the board and each surrounded empty point counts for one point. White gets 7.5 extra points. Prisoners do not add to the score.

## Build

Install Java 11 or later, the [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and the `fenix7s` device profile. Make sure `java` and `monkeyc` are on your `PATH`. Set `CIQ_KEY` to the path of your private developer key.

```sh
mkdir -p bin
monkeyc -f monkey.jungle -d fenix7s -y "$CIQ_KEY" -r -o bin/PocketGo.prg
```

## License

Pocket Go is licensed under the [GNU General Public License, version 3](LICENSE) (`GPL-3.0-only`).
