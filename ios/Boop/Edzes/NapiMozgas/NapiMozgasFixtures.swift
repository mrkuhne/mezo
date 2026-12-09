#if DEBUG
import Foundation

/// Invented movement days for the simulator (mezo-r36n9.326): a Huawei gym day plus an Apple Watch run (`gymAndRun`),
/// a run-only day, and an empty day. No real values.
enum NapiMozgasFixtures {

    static func gymAndRun(date: String) -> String {
        #"""
        {"date":"\#(date)","workoutCount":2,"movementMinutes":138,
         "burned":{"kcal":1010,"source":"day"},
         "muscular":{"volumeKg":8400,"loadKg":9650,"ratio":1.32,"level":0.66,"basisDays":7,"bodyweightKnown":true},
         "cardio":{"trimp":146,"level":0.58,"fromSamples":false},
         "muscles":[{"muscle":"lats","sets":9,"level":0.9,"sportOnly":false},
                    {"muscle":"biceps","sets":6,"level":0.8,"sportOnly":false},
                    {"muscle":"traps","sets":3,"level":0.5,"sportOnly":false},
                    {"muscle":"quads","sets":0,"level":0.45,"sportOnly":true},
                    {"muscle":"calves","sets":0,"level":0.4,"sportOnly":true}],
         "crossEffects":[{"kind":"eaten_burned","eatenKcal":2420,"burnedKcal":1010},
                         {"kind":"protein","proteinG":96,"proteinTargetG":150}],
         "blocks":[
           {"id":"health:e1e2e3e4-0001-4a2b-9c3d-111122223333","kind":"health","activity":"running",
            "startAt":"\#(date)T06:10:00Z","endAt":"\#(date)T07:02:00Z","minutes":52,
            "energy":{"kcal":650,"source":"watch"},"device":"apple_watch","records":[],"exercises":[],
            "distanceM":7200,"avgHr":142,"maxHr":171,
            "heart":{"maxHr":196,"points":[{"at":"\#(date)T06:10:00Z","bpm":104},{"at":"\#(date)T06:15:00Z","bpm":126},{"at":"\#(date)T06:20:00Z","bpm":138},{"at":"\#(date)T06:25:00Z","bpm":145},{"at":"\#(date)T06:30:00Z","bpm":141},{"at":"\#(date)T06:35:00Z","bpm":150},{"at":"\#(date)T06:40:00Z","bpm":156},{"at":"\#(date)T06:45:00Z","bpm":168},{"at":"\#(date)T06:50:00Z","bpm":171},{"at":"\#(date)T06:55:00Z","bpm":152},{"at":"\#(date)T07:00:00Z","bpm":128}],
             "zones":[{"zone":1,"seconds":300},{"zone":2,"seconds":900},{"zone":3,"seconds":1260},{"zone":4,"seconds":540},{"zone":5,"seconds":120}],"recovery1min":34}},
           {"id":"gym:e1e2e3e4-0002-4a2b-9c3d-111122223333","kind":"gym","title":"Hát–bicepsz",
            "startAt":"\#(date)T19:31:00Z","endAt":"\#(date)T20:57:20Z","activeSeconds":5179,"minutes":86,
            "energy":{"kcal":360,"source":"watch"},"device":"huawei","stars":4.0,"verdict":"Jó edzés.","volumeKg":8400,
            "records":[{"type":"WEIGHT","tier":"RECORD","exerciseName":"Húzódzkodás","date":"\#(date)","value":10,"unit":"KG"},
                       {"type":"REPS_AT_WEIGHT","tier":"RECORD","exerciseName":"Evezés","date":"\#(date)","value":12,"unit":"REPS"}],
            "comparison":{"date":"2026-12-01","volumePct":6,"repsDelta":4,"minutesDelta":-8},
            "effort":{"score":8,"meanRir":2.0,"nudge":0},
            "exercises":[
              {"name":"Húzódzkodás","muscle":"lats","record":true,"sets":[{"weightKg":10,"reps":8},{"weightKg":10,"reps":7},{"weightKg":7.5,"reps":8}]},
              {"name":"Döntött törzsű evezés","muscle":"lats","record":true,"sets":[{"weightKg":70,"reps":12},{"weightKg":70,"reps":10},{"weightKg":65,"reps":10}]},
              {"name":"Lehúzás","muscle":"lats","record":false,"sets":[{"weightKg":60,"reps":12},{"weightKg":60,"reps":11},{"weightKg":55,"reps":12}]},
              {"name":"Bicepsz rúddal","muscle":"biceps","record":false,"sets":[{"weightKg":35,"reps":10},{"weightKg":35,"reps":9},{"weightKg":30,"reps":12}]}]}]}
        """#
    }

    static func runOnly(date: String) -> String {
        #"""
        {"date":"\#(date)","workoutCount":1,"movementMinutes":41,"burned":{"kcal":480,"source":"estimate"},
         "muscular":{"volumeKg":0,"loadKg":0,"basisDays":7,"bodyweightKnown":true},
         "muscles":[{"muscle":"quads","sets":0,"level":0.4,"sportOnly":true}],"crossEffects":[],
         "blocks":[{"id":"health:e1e2e3e4-0003-4a2b-9c3d-111122223333","kind":"health","activity":"running",
            "startAt":"\#(date)T16:00:00Z","endAt":"\#(date)T16:41:00Z","minutes":41,
            "energy":{"kcal":480,"source":"watch"},"device":"huawei","records":[],"exercises":[],"distanceM":6100}]}
        """#
    }

    static func empty(date: String) -> String {
        #"{"date":"\#(date)","workoutCount":0,"movementMinutes":0,"muscular":{"volumeKg":0,"loadKg":0,"basisDays":0,"bodyweightKnown":true},"muscles":[],"crossEffects":[],"blocks":[]}"#
    }
}
#endif

#if DEBUG
import SwiftUI
import BoopCore

/// `-previewNapiMozgas <date>`: the page straight from launch, on the preview transport, no sign-in.
struct NapiMozgasPreviewRoot: View {
    @State var date: String
    private let train = TrainClient(client: makeClient(tokens: MemoryTokenStore("preview"), transport: PreviewTransport()))

    var body: some View {
        NapiMozgasPage(date: date, marks: ["2026-12-08", "2026-12-10"], train: train, cache: nil,
                       onBack: {}, onPick: { date = $0 })
            .id(date)
    }
}
#endif
