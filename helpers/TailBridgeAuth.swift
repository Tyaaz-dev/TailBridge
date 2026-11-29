// TailBridge – Touch ID confirmation with the TailBridge name and icon.
// Usage: TailBridgeAuth "switch to the network location \"Home\""
// Exit code: 0 = confirmed, 1 = cancelled/failed, 2 = Touch ID/password not available
import Foundation
import LocalAuthentication

let args = CommandLine.arguments.dropFirst()
let reason = args.isEmpty ? "confirm this action" : args.joined(separator: " ")

let context = LAContext()
let german = (Locale.preferredLanguages.first ?? "").hasPrefix("de")
context.localizedCancelTitle = german ? "Abbrechen" : "Cancel"
context.localizedFallbackTitle = german ? "Passwort verwenden …" : "Use Password …"

var error: NSError?
let policy = LAPolicy.deviceOwnerAuthentication   // Touch ID, otherwise the Mac password
guard context.canEvaluatePolicy(policy, error: &error) else { exit(2) }

final class Result: @unchecked Sendable { var ok = false }
let result = Result()
let done = DispatchSemaphore(value: 0)
context.evaluatePolicy(policy, localizedReason: reason) { ok, _ in
    result.ok = ok
    done.signal()
}
done.wait()
exit(result.ok ? 0 : 1)
