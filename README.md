# Live Price Chart (Flutter, BLoC)

A one-screen Flutter demo: a product price that changes every 800 ms, a chart drawn with `CustomPainter`, and a hold-to-confirm button. All data is simulated on the device; there is no backend.

<img src="docs/screenshot.png" alt="Product page with the live price, stock count, price chart and hold button" width="280">

## What it shows

- **Stream to UI with BLoC:** a mock repository emits a new price every 800 ms and the bloc consumes it with `emit.forEach`
- **Parsing off the main isolate:** 50,000 generated JSON records are decoded with `Isolate.run`; the chart keeps at most 100 points
- **Custom chart:** a gradient line and fill drawn from a single path, inside a `RepaintBoundary`
- **Hold-to-confirm button:** hold for 2 seconds to fill the ring, release early to reset, then loading and success states

## Structure

| Path | Role |
| --- | --- |
| `lib/core/isolate/` | JSON parsing function |
| `lib/core/utils/` | Generates the sample JSON |
| `lib/data/` | Price model and mock price stream |
| `lib/presentation/bloc/` | Events, state and bloc |
| `lib/presentation/widgets/` | Chart, painter and hold button |

More detail: [ARCHITECTURE.md](ARCHITECTURE.md)

**Packages:** flutter_bloc, equatable

## Run

Needs a Flutter SDK that includes Dart 3.11.4 or newer.

```bash
flutter pub get
flutter run --profile
```

## Tests

```bash
flutter test
```

Covers the bloc, the product page and the hold button.

## Known limits

- Prices are random and the button does not place an order
- The sample JSON is generated on the main isolate; only the parsing is moved off it
