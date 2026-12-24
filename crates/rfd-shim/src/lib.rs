//! Drop-in iOS replacement for the subset of `rfd` used by `tooncraft-desktop`.
//! Bridges into `ios/ToonCraftBridge.m` (UIDocumentPickerViewController + UIAlertController).

use std::ffi::{CStr, CString, c_char};
use std::path::{Path, PathBuf};

#[derive(Clone, Debug, Default)]
pub struct FileDialog {
    title: Option<String>,
    file_name: Option<String>,
    directory: Option<PathBuf>,
    extensions: Vec<String>,
}

impl FileDialog {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn set_title(mut self, title: impl Into<String>) -> Self {
        self.title = Some(title.into());
        self
    }

    pub fn set_file_name(mut self, file_name: impl Into<String>) -> Self {
        self.file_name = Some(file_name.into());
        self
    }

    pub fn set_directory<P: AsRef<Path>>(mut self, path: P) -> Self {
        self.directory = Some(path.as_ref().to_path_buf());
        self
    }

    pub fn add_filter(mut self, _name: impl Into<String>, extensions: &[impl AsRef<str>]) -> Self {
        for ext in extensions {
            let clean = ext.as_ref().trim_start_matches('.').to_owned();
            if !clean.is_empty() {
                self.extensions.push(clean);
            }
        }
        self
    }

    pub fn pick_file(self) -> Option<PathBuf> {
        self.pick_files_inner(false).and_then(|mut v| v.drain(..).next())
    }

    pub fn pick_files(self) -> Option<Vec<PathBuf>> {
        self.pick_files_inner(true)
    }

    pub fn pick_folder(self) -> Option<PathBuf> {
        #[cfg(target_os = "ios")]
        {
            ios_bridge::pick_folder()
        }
        #[cfg(not(target_os = "ios"))]
        {
            None
        }
    }

    pub fn save_file(self) -> Option<PathBuf> {
        let name = self.file_name.filter(|s| !s.is_empty()).unwrap_or_else(|| "export".to_owned());
        let dir = self.directory.unwrap_or_else(default_exports_dir);
        let _ = std::fs::create_dir_all(&dir);
        Some(unique_path(&dir, &name))
    }

    fn pick_files_inner(self, allow_multiple: bool) -> Option<Vec<PathBuf>> {
        #[cfg(target_os = "ios")]
        {
            let joined = self.extensions.join(",");
            ios_bridge::pick_files(&joined, allow_multiple)
        }
        #[cfg(not(target_os = "ios"))]
        {
            let _ = allow_multiple;
            None
        }
    }
}

fn default_exports_dir() -> PathBuf {
    std::env::var_os("HOME")
        .map(|h| PathBuf::from(h).join("Documents").join("ToonCraft").join("Exports"))
        .unwrap_or_else(|| PathBuf::from("Exports"))
}

fn unique_path(dir: &Path, name: &str) -> PathBuf {
    let candidate = dir.join(name);
    if !candidate.exists() {
        return candidate;
    }
    let path = Path::new(name);
    let stem = path.file_stem().and_then(|s| s.to_str()).unwrap_or("export");
    let ext = path.extension().and_then(|s| s.to_str());
    for idx in 1u32..10_000 {
        let numbered = match ext {
            Some(e) if !e.is_empty() => format!("{stem}-{idx}.{e}"),
            _ => format!("{stem}-{idx}"),
        };
        let next = dir.join(numbered);
        if !next.exists() {
            return next;
        }
    }
    candidate
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MessageLevel {
    Info,
    Warning,
    Error,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MessageButtons {
    Ok,
    OkCancel,
    YesNo,
    YesNoCancel,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MessageDialogResult {
    Yes,
    No,
    Ok,
    Cancel,
}

#[derive(Clone, Debug)]
pub struct MessageDialog {
    title: String,
    description: String,
    level: MessageLevel,
    buttons: MessageButtons,
}

impl Default for MessageDialog {
    fn default() -> Self {
        Self::new()
    }
}

impl MessageDialog {
    pub fn new() -> Self {
        Self {
            title: String::new(),
            description: String::new(),
            level: MessageLevel::Info,
            buttons: MessageButtons::Ok,
        }
    }

    pub fn set_level(mut self, level: MessageLevel) -> Self {
        self.level = level;
        self
    }

    pub fn set_title(mut self, title: impl Into<String>) -> Self {
        self.title = title.into();
        self
    }

    pub fn set_description(mut self, description: impl Into<String>) -> Self {
        self.description = description.into();
        self
    }

    pub fn set_buttons(mut self, buttons: MessageButtons) -> Self {
        self.buttons = buttons;
        self
    }

    pub fn show(self) -> MessageDialogResult {
        #[cfg(target_os = "ios")]
        {
            if ios_bridge::alert_yes_no(&self.title, &self.description) {
                MessageDialogResult::Yes
            } else {
                MessageDialogResult::No
            }
        }
        #[cfg(not(target_os = "ios"))]
        {
            let _ = (&self.title, &self.description, self.level, self.buttons);
            MessageDialogResult::No
        }
    }
}

#[cfg(target_os = "ios")]
#[allow(unsafe_code)]
mod ios_bridge {
    use super::*;

    unsafe extern "C" {
        fn tooncraft_ios_pick_files(extensions_csv: *const c_char, allow_multiple: bool) -> *mut c_char;
        fn tooncraft_ios_pick_folder() -> *mut c_char;
        fn tooncraft_ios_alert_yes_no(title: *const c_char, message: *const c_char) -> bool;
        fn tooncraft_ios_free_str(ptr: *mut c_char);
    }

    pub fn pick_files(extensions_csv: &str, allow_multiple: bool) -> Option<Vec<PathBuf>> {
        let c_ext = CString::new(extensions_csv).ok()?;
        // SAFETY: Objective-C bridge returns a NUL-terminated newline-separated UTF-8 string or null.
        let raw = unsafe { tooncraft_ios_pick_files(c_ext.as_ptr(), allow_multiple) };
        if raw.is_null() {
            return None;
        }
        // SAFETY: `raw` is a valid C string allocated by the bridge.
        let text = unsafe { CStr::from_ptr(raw) }.to_string_lossy().into_owned();
        unsafe { tooncraft_ios_free_str(raw) };
        let paths: Vec<PathBuf> = text.lines().filter(|l| !l.is_empty()).map(PathBuf::from).collect();
        (!paths.is_empty()).then_some(paths)
    }

    pub fn pick_folder() -> Option<PathBuf> {
        // SAFETY: Objective-C bridge returns a NUL-terminated UTF-8 path or null.
        let raw = unsafe { tooncraft_ios_pick_folder() };
        if raw.is_null() {
            return None;
        }
        // SAFETY: `raw` is a valid C string allocated by the bridge.
        let text = unsafe { CStr::from_ptr(raw) }.to_string_lossy().into_owned();
        unsafe { tooncraft_ios_free_str(raw) };
        (!text.is_empty()).then(|| PathBuf::from(text))
    }

    pub fn alert_yes_no(title: &str, message: &str) -> bool {
        let Some(c_title) = CString::new(title).ok() else { return false };
        let Some(c_msg) = CString::new(message).ok() else { return false };
        // SAFETY: Both pointers are valid NUL-terminated UTF-8 strings.
        unsafe { tooncraft_ios_alert_yes_no(c_title.as_ptr(), c_msg.as_ptr()) }
    }
}
