# Development

To build deploy and test the app please use the according make targets.

## Build workflow

- `make build` to build the app
- `make test.unit` to run the unit tests
- `make test.integration` to run the integration (instrumented UI) tests
- `make deploy` to deploy the app to a connected device

## Tests

| Kind                                | Location               | Runs on                                 | Command                 |
| ----------------------------------- | ---------------------- | --------------------------------------- | ----------------------- |
| Unit tests                          | `app/src/test/`        | The JVM on the local pc, no device      | `make test.unit`        |
| Integration (instrumented UI) tests | `app/src/androidTest/` | The emulator or on the connected device | `make test.integration` |

`make test.integration` starts the `herdwerk-api35` emulator headless (no window) if it is not already running, then runs the tests on it. The emulator keeps running afterwards so the next run is faster; stop it with `make emulator.stop`.

Test reports are written to `app/build/reports/tests/` (unit) and `app/build/reports/androidTests/connected/` (integration).

The emulator uses the laptop GPU (`-gpu host`). If it fails to start or shows graphics errors, use software rendering:

```bash
make test.integration EMULATOR_GPU=swiftshader_indirect
```

To run the integration tests on your phone instead, pass its serial from `adb devices`:

```bash
make test.integration EMULATOR_SERIAL=<serial>
```
