import AppKit

guard let planURL = Bundle.main.url(forResource: "routines", withExtension: "json") else {
    fputs("MoveBreak: missing bundled routine definitions.\n", stderr)
    exit(1)
}

let plan: Plan
do {
    plan = try JSONDecoder().decode(Plan.self, from: Data(contentsOf: planURL))
} catch {
    fputs("MoveBreak: invalid routine definitions: \(error)\n", stderr)
    exit(1)
}

precondition(!plan.routines.isEmpty, "MoveBreak: routines must not be empty")
for routine in plan.routines {
    precondition(routine.duration > 0 && !routine.steps.isEmpty)
    precondition(routine.steps.allSatisfy { $0.seconds > 0 })
}

if CommandLine.arguments.contains("--self-test") {
    runSelfTests(plan: plan)
}

let isSmokeTest = CommandLine.arguments.contains("--smoke-test")
let app = NSApplication.shared
let delegate = Reminder(plan: plan, isSmokeTest: isSmokeTest)
app.delegate = delegate
app.run()
