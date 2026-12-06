import AVFoundation
import SwiftUI

struct SettingsView: View {
    @AppStorage(SettingsKey.pronunciation) private var pronunciation = LatinPronunciation.classical.rawValue
    @AppStorage(SettingsKey.speechRate) private var rate = 0.9
    @AppStorage(SettingsKey.voiceID) private var voiceID = ""
    @AppStorage(SettingsKey.markStress) private var markStress = true
    @AppStorage(SettingsKey.showMacrons) private var showMacrons = true
    @AppStorage(SettingsKey.autoplay) private var autoplay = true
    @AppStorage(SettingsKey.dailyGoal) private var dailyGoal = 30
    @Environment(Speaker.self) private var speaker
    @Environment(ProgressStore.self) private var progress
    @State private var confirmReset = false

    private let sample = "Gallia est omnis dīvīsa in partēs trēs."

    var body: some View {
        Form {
            Section {
                Picker("Pronunciation", selection: $pronunciation) {
                    ForEach(LatinPronunciation.allCases) { Text($0.title).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)
                Text(LatinPronunciation(rawValue: pronunciation)?.detail ?? "")
                    .font(.footnote).foregroundStyle(.secondary)
                Button {
                    speaker.speak(sample)
                } label: {
                    HStack {
                        Label("Test voice", systemImage: "speaker.wave.2.fill")
                        Spacer()
                        LatinText(sample, font: .caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            } header: {
                Text("Pronunciation")
            }

            Section {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Speaking speed")
                        Spacer()
                        Text(rate < 0.75 ? "Slow" : rate > 1.05 ? "Fast" : "Natural").foregroundStyle(.secondary)
                    }
                    Slider(value: $rate, in: 0.55...1.25, step: 0.05) {
                        Text("Speaking speed")
                    } minimumValueLabel: {
                        Image(systemName: "tortoise")
                    } maximumValueLabel: {
                        Image(systemName: "hare")
                    }
                }
                Picker("Voice", selection: $voiceID) {
                    Text("Automatic (best available)").tag("")
                    ForEach(Speaker.italianVoices, id: \.identifier) { v in
                        Text("\(v.name)\(qualityLabel(v))").tag(v.identifier)
                    }
                }
                Toggle("Mark stress for the voice", isOn: $markStress)
                Toggle("Play audio automatically", isOn: $autoplay)
            } header: {
                Text("Voice")
            } footer: {
                Text("Loqui speaks Latin with an Italian voice, respelling each word so it sounds Latin. For the most natural sound, download an Enhanced or Premium Italian voice in Settings › Accessibility › Spoken Content › Voices › Italian.")
            }

            Section("Display") {
                Toggle(isOn: $showMacrons) {
                    VStack(alignment: .leading) {
                        Text("Show macrons")
                        Text(showMacrons ? "Rōma, amāre" : "Roma, amare").font(.caption).foregroundStyle(.secondary).fontDesign(.serif)
                    }
                }
                Stepper("Daily goal: \(dailyGoal) XP", value: $dailyGoal, in: 10...200, step: 10)
            }

            Section {
                LabeledContent("Total XP", value: "\(progress.data.xp)")
                LabeledContent("Lessons completed", value: "\(progress.data.lessonScores.count)")
                LabeledContent("Words in review", value: "\(progress.data.cards.count)")
                LabeledContent("Phrases spoken", value: "\(progress.data.spokenCount)")
                Button("Reset all progress", role: .destructive) { confirmReset = true }
            } header: {
                Text("Progress")
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    LatinText("Loqui", font: .title2.bold())
                    Text("“To speak.” A course in spoken and written Latin.").foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Settings")
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { progress.resetAll() }
        } message: {
            Text("This erases lesson scores, your review deck and XP. It can’t be undone.")
        }
    }

    private func qualityLabel(_ v: AVSpeechSynthesisVoice) -> String {
        switch v.quality {
        case .premium: " · Premium"
        case .enhanced: " · Enhanced"
        default: ""
        }
    }
}
