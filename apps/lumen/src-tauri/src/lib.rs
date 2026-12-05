pub mod answer;
pub mod error;
pub mod keys;
pub mod search;
pub mod settings;
#[cfg(test)]
mod test_server;
mod theme;

use std::collections::BTreeMap;
use tauri::{Emitter, Manager};

fn provider(id: &str) -> Result<keys::Provider, String> {
    keys::Provider::from_id(id).ok_or_else(|| format!("Unknown provider {id}"))
}

/// Where each provider's key comes from. Never returns the keys themselves.
#[tauri::command]
fn key_status() -> BTreeMap<&'static str, keys::KeySource> {
    keys::Provider::ALL
        .into_iter()
        .map(|p| (p.id(), keys::resolve(&keys::SystemKeyring, p).1))
        .collect()
}

#[tauri::command]
fn set_key(provider_id: String, key: String) -> Result<(), String> {
    let key = keys::ApiKey::new(key).ok_or("The key is empty")?;
    keys::KeyStore::set(&keys::SystemKeyring, provider(&provider_id)?, &key)
        .map_err(|e| format!("Couldn't save to the system keyring: {e}"))
}

#[tauri::command]
fn clear_key(provider_id: String) -> Result<(), String> {
    keys::KeyStore::delete(&keys::SystemKeyring, provider(&provider_id)?)
        .map_err(|e| format!("Couldn't remove from the system keyring: {e}"))
}

#[tauri::command]
fn get_settings() -> settings::Settings {
    settings::load(&settings::path())
}

#[tauri::command]
fn set_settings(new: settings::Settings) -> Result<settings::Settings, String> {
    let new = new.sanitized();
    settings::save(&settings::path(), &new).map_err(|e| format!("Couldn't save settings: {e}"))?;
    Ok(new)
}

/// Perplexity Orchestrator models this key can call, with prices.
#[tauri::command]
async fn list_models() -> Result<Vec<answer::orchestrator::ModelInfo>, String> {
    let key = keys::resolve(&keys::SystemKeyring, keys::Provider::Perplexity)
        .0
        .ok_or("Add a Perplexity key first")?;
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
        .invoke_handler(tauri::generate_handler![
            get_theme,
            key_status,
            set_key,
            clear_key,
            get_settings,
            set_settings,
            list_models
        ])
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
