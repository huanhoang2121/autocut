/// Native engine library shipped by this plugin (see windows/CMakeLists.txt).
///
/// The Dart FFI bindings are in the app (`lib/core/engine/ffi/`); this
/// package only bundles the binary next to the executable.
library;

/// File name of the engine library on Windows (next to `autocut.exe`).
const String kAutocutEngineWindowsLibrary = 'autocut_engine.dll';
