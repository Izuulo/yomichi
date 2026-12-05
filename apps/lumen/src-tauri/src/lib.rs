pub mod answer;
pub mod error;
pub mod keys;
pub mod search;
#[cfg(test)]
mod test_server;
mod theme;

use std::collections::BTreeMap;
use tauri::{Emitter, Manager};

/// Perplexity Orchestrator models this key can call, with prices.
#[tauri::command]
async fn list_models() -> Result<Vec<answer::orchestrator::ModelInfo>, String> {
    let key = keys::env_key(keys::Provider::Perplexity).ok_or("No Perplexity key")?;
    answer::orchestrator::Orchestrator::new(reqwest::Client::new(), key)
        .list_models()
        .await
        .map_err(|e| e.to_string())
}

#[tauri::command]
fn get_theme() -> BTreeMap<String, String> {
    theme::load(&theme::watch::kitty_conf_path()).css_vars()
}

pub fn run() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![get_theme, list_models])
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
