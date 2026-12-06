// Prints the Italian respelling the app sends to Apple's voice, one line per input line.
// Usage: respell classical|ecclesiastical < lines.txt
import Foundation
let style = LatinPronunciation(rawValue: CommandLine.arguments.dropFirst().first ?? "classical") ?? .classical
while let line = readLine() {
    print(LatinPhonetics.spokenForm(line, style: style, markStress: true))
}
