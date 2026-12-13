# MapLibre Native with right-to-left text on the font-face path

This repository builds [MapLibre Native](https://github.com/maplibre/maplibre-native) for Android and iOS with one change. Labels in Arabic script draw joined and in the right order when the map style uses `font-faces`.

It holds a patch and a build workflow. It is not a fork. The workflow checks out MapLibre Native at a fixed commit, applies the patch and builds the same Android AAR and iOS XCFramework that the upstream release workflows build.

## Why

MapLibre Native draws text in two ways.

- **Glyph files (the default).** The engine joins Arabic letters with ICU's presentation forms. Unicode has no presentation forms for several Kurdish (Sorani) letters, so ێ, ڵ, ە and ڕ break the join with their neighbours.
- **Font faces.** A style that declares `font-faces` hands the text to HarfBuzz with a real font file. HarfBuzz joins every letter the font knows. In the stock releases this path lays out every run left to right, so Arabic-script labels come out reversed. See https://github.com/maplibre/maplibre-native/issues/4513.

The patch makes the font-face path split a label into direction runs and shape each run in its own direction.

## What the patch changes

`patches/0001-rtl-text-on-the-font-face-path.patch` touches ten files under `src/mbgl` and `platform/default/src/mbgl/text`.

- `BiDi::visualRuns` splits a string into runs with a direction, in visual order.
- `GlyphManager::hbShaping` and `HBShaper::createComplexGlyphIDs` take the direction of a run. A right-to-left run goes to HarfBuzz as one buffer with `HB_DIRECTION_RTL`.
- `GeometryTile::onGlyphsAvailable` shapes each run on its own.
- `SymbolLayout` hands the font-face path the original code points. ICU shaping still runs for text on the glyph-file path.
- A space, a digit or a common punctuation mark between two runs of the same font face, or between such a run and the end of the label, goes to that font face too. The engine lays sections out left to right and never reorders them against each other, so a space or a hyphen left on the glyph-file path would put the parts of a name in reversed order ("خانەقا - ۱۰۹" would show the number on the right). The marks are `! " # % & ' ( ) * + , - . / : ; < = > ? @ [ \ ] _ { | }`, `« »`, the en dash, the em dash, the ellipsis and the no-break space. **The font must contain all of them**, and Arabic fonts often lack the ASCII ones. A mark the font lacks draws as an empty box.

A style without `font-faces` draws exactly as the stock engine does.

The patch is based on the one posted in the issue above by the GitHub user yusfrubar-sketch. This repository ports it to the pinned commit and adds the rule for spaces, digits and punctuation.

Add `U+200C-200D` to the `unicode-range` of the face. A zero-width non-joiner inside a word otherwise splits it into two sections.

## Known limits

- A font-face run never wraps. A long Arabic or Kurdish name stays on one line.
- A label that starts in Arabic script and ends in Latin script keeps the Arabic part on the left. The Unicode rule puts it on the right.
- A label that mixes scripts is still a row of sections in logical order. Only the text inside a font-face section is reordered. A Latin letter between two Arabic words splits them into sections.

## Versions

`versions.env` pins the upstream commit and names the build.

| | Upstream | Published as |
|---|---|---|
| Android | `android-v13.0.2` | `org.maplibre.gl:android-sdk-opengl:13.0.2-rtl2` |
| iOS | `ios-v6.25.0` | Swift package of this repository, product `MapLibre` |

Both upstream tags are the same commit, `6849681f`. They are the versions `@maplibre/maplibre-react-native` 11.0.1 uses.

## Using a build

Each [release](../../releases) lists the two pins you need: the commit of the `maven` branch and the commit of `main`.

**Android.** Add the Maven repository and ask for the version.

```groovy
repositories {
    maven { url "https://raw.githubusercontent.com/Getty-Tech/maplibre-native-rtl/<commit of the maven branch>" }
}
dependencies {
    implementation "org.maplibre.gl:android-sdk-opengl:13.0.2-rtl2"
}
```

The AAR holds `arm64-v8a`, `armeabi-v7a`, `x86` and `x86_64`. The POM is the upstream POM with the version changed, so the other dependencies still come from Maven Central.

**iOS.** Add this repository as a Swift package, pinned to a revision of `main`. `Package.swift` points at the XCFramework of the matching release and carries its checksum.

**Style.** Declare a font for each font stack the style uses. The key is a font name from `text-font`.

```json
"font-faces": {
  "Noto Sans Regular": [
    { "url": "https://example.com/NotoNaskhArabic-Regular.ttf",
      "unicode-range": ["U+0600-06FF", "U+0750-077F", "U+08A0-08FF", "U+FB50-FDFF", "U+FE70-FEFF", "U+200C-200D"] }
  ]
}
```

## Building

Run the `build` workflow from the Actions tab.

- `platforms` builds Android, iOS or both.
- `publish` commits `Package.swift` to `main`, the Maven files to the `maven` branch, and creates the release. It needs both platforms. It refuses a release that exists, so raise `BUILD` in `versions.env` first.

The Android job builds one AAR per ABI and `scripts/package-android.sh` merges them. The iOS job runs the same Bazel command as the upstream release workflow.

## Moving to a newer MapLibre Native

1. Set `UPSTREAM_SHA`, `ANDROID_VERSION` and `IOS_VERSION` in `versions.env`, and `BUILD=1`.
2. Apply the patch to that commit and fix what no longer applies. The core of the change is small: `harfbuzz_impl.cpp`, `geometry_tile.cpp` and `symbol_layout.cpp`.
3. Run the workflow without `publish`, test the two artifacts in an app, then run it with `publish`.

When upstream fixes the issue, this repository has no more reason to exist.

## Licence

MapLibre Native is under the BSD 2-Clause licence, see `LICENSE.md`. The patch and the scripts here are under the same licence.
