//! Thin desktop binary wrapper over `tooncraft-desktop`.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    tooncraft_desktop::run();
}
