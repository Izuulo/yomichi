mod theme;

use std::collections::BTreeMap;
use tauri::{Emitter, Manager};

#[tauri::command]
fn get_theme() -> BTreeMap<String, String> {
    theme::load(&theme::watch::kitty_conf_path()).css_vars()
}

pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![get_theme])
        .setup(|app| {
            let handle = app.handle().clone();
            match theme::watch::watch(theme::watch::kitty_conf_path(), move |vars| {
                let _ = handle.emit("theme", vars);
            }) {
                Ok(watcher) => {
                    app.manage(theme::watch::ThemeWatcher::new(watcher));
                }
                Err(err) => eprintln!("lumen: not watching kitty colours: {err}"),
            }
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running Lumen");
}
