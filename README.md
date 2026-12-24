<p align="center">
  <img src="assets/app-icon/tooncraft-512.png" alt="ToonCraft's app icon" width="112">
</p>

<h1 align="center">ToonCraft for iOS (Unofficial Port)</h1>

<p align="center">
  <b>An unofficial iOS / iPadOS port of bearcraft-studios/tooncraft, built for personal iOS use since an official iOS release is not available yet.</b>
</p>

## About This Fork

This repository is **not** affiliated with or maintained by the upstream ToonCraft / ArtCraft team. Upstream targets Android, Windows, Linux, and macOS; this fork keeps only the minimal changes needed to compile ToonCraft's Rust + `wgpu` (Metal) engine and `egui` interface as an unsigned arm64 `.ipa` for iPhone and iPad.

- Upstream project & feature documentation: `bearcraft-studios/tooncraft` on GitHub.
- Please do **not** report issues specific to this unofficial iOS build to the upstream project's tracker or community channels.
- All original copyrights, license texts (`LICENSE-MIT`, `LICENSE-APACHE`), `NOTICE`, and `ATTRIBUTION.md` remain intact.

## Installing the Unsigned IPA

1. Download `ToonCraft-ios-unsigned.ipa` from this repository's **Releases** page.
2. Sideload it onto your iPhone or iPad (iOS 16.0+) using **SideStore**, **AltStore**, or **LiveContainer**.
3. Projects and exports are accessible in **Files → On My iPhone/iPad → ToonCraft**.

## Building via GitHub Actions

Only the iOS release workflow (`.github/workflows/ios-release.yml`) is kept in this fork. To build a fresh unsigned `.ipa`:

1. Open the **Actions** tab and run **Build & Release iOS IPA** (`workflow_dispatch`).
2. Or push a tag matching `v*-ios*` (for example, `v0.0.1-ios`).

The `macos-latest` runner builds `libtooncraft_desktop.a` for `aarch64-apple-ios`, generates the Xcode project via XcodeGen (`ios/project.yml`), compiles `ToonCraft.app` unsigned, packages `ToonCraft-ios-unsigned.ipa`, and attaches it to a GitHub Release.

## What's Changed for iOS

- Disabled Wasmtime JIT (`craft-plugin-host/jit`) on `target_os = "ios"` to comply with iOS W^X restrictions.
- Enabled `wgpu` Metal backend under `target_vendor = "apple"`.
- Added iOS `staticlib` entry point and UIKit bridge (`ios/ToonCraftBridge.m`, `ios/main.m`, `ios/Info.plist`, `ios/project.yml`).
- Removed upstream non-iOS CI and multi-platform release workflows.

## License & Attribution

This fork is based on **ToonCraft** (`bearcraft-studios/tooncraft`).

- **Upstream copyright:** Copyright (c) 2026 ArtCraft Team and the ToonCraft contributors.
- **License:** Dual-licensed under the **MIT License** (`LICENSE-MIT`) or the **Apache License, Version 2.0** (`LICENSE-APACHE`), at your option.
- **Changes made in this fork (Apache-2.0 §4(b)):** This repository contains unofficial modifications solely to build and package ToonCraft for iOS/iPadOS (`ios/` bridge, `Cargo.toml` / `crates/` / `desktop/` iOS target gating, and `.github/workflows/ios-release.yml`), and removes upstream non-iOS workflows and links from this README.
- **No affiliation or endorsement:** This is an unofficial personal/community port and is not affiliated with, sponsored by, or endorsed by the ArtCraft Team or the upstream ToonCraft contributors.
- **Preserved notices:** All original copyright notices, `LICENSE-MIT`, `LICENSE-APACHE`, `NOTICE`, and `ATTRIBUTION.md` remain unchanged in this repository.
