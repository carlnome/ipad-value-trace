# Native simulator verification
From the repository root on macOS with Xcode, XcodeGen and an iPad simulator runtime:
```sh
./native-validation/run-ipad.sh
```
Set IPAD_SIMULATOR_UDID to select a specific installed iPad simulator. Keep the produced xcresult and xcodebuild.log with the commit. Set VALIDATION_OUTPUT to a new directory on each run if overriding the default.

This harness compiles the adapter from clients/ios (not a duplicate), boots the iPad simulator through XCTest, launches a UIKit test app and taps the three read-only query buttons. The synthetic transport asserts the route shape; a second launch injects a stale render and expects rejection. This does not test the internal app, the real AgentBridge or Whisper. It does not publish, push or sign a release build. Generated QYDiagnosticVerification.xcodeproj is not part of the source changes.

Do not commit this harness or report simulator verification passed until the native run completes successfully.
