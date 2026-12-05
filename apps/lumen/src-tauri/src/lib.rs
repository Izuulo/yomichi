pub mod answer;
pub mod error;
pub mod keys;
pub mod pipeline;
pub mod search;
pub mod settings;
#[cfg(test)]
mod test_server;
mod theme;

use std::collections::{BTreeMap, HashMap};
use std::sync::Mutex;
use tauri::{AppHandle, Emitter, Manager};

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

/// Turns in flight, so the window can stop one.
#[derive(Default)]
struct Turns {
    running: Mutex<HashMap<u64, tauri::async_runtime::JoinHandle<()>>>,
}

#[derive(Clone, serde::Serialize)]
struct TurnMessage {
    turn_id: u64,
    #[serde(flatten)]
    event: pipeline::TurnEvent,
}

fn key_for(p: keys::Provider) -> Result<keys::ApiKey, error::ProviderError> {
    keys::resolve(&keys::SystemKeyring, p)
        .0
        .ok_or(error::ProviderError::MissingKey(p.name()))
}

/// Runs one turn with the providers chosen in settings, emitting `turn` events.
async fn run_turn(
    app: AppHandle,
    turn_id: u64,
    question: String,
    history: Vec<pipeline::PastTurn>,
) {
    let mut emit = |event: pipeline::TurnEvent| {
        let _ = app.emit("turn", TurnMessage { turn_id, event });
    };
    let s = settings::load(&settings::path());
    let unbuilt = |what: &str| pipeline::TurnEvent::Error {
        kind: "not_built".into(),
        message: format!("{what} isn't built yet — pick Perplexity in settings"),
        action: Some("settings".into()),
    };
    if s.search_provider != "perplexity" {
        return emit(unbuilt("Exa search"));
    }
    if s.answer_provider != "perplexity" {
        return emit(unbuilt("Gemini answers"));
    }
    let key = match key_for(keys::Provider::Perplexity) {
        Ok(key) => key,
        Err(err) => return emit(pipeline::TurnEvent::from_error(&err)),
    };
    let client = reqwest::Client::new();
    let search = search::perplexity::PerplexitySearch::new(client.clone(), key.clone());
    let answer = answer::orchestrator::Orchestrator::new(client, key);
    let config = pipeline::TurnConfig {
        model: &s.perplexity_model,
        results: s.results,
        depth: if s.depth == "deep" {
            search::Depth::Deep
        } else {
            search::Depth::Fast
        },
    };
    pipeline::run_turn(&search, &answer, &config, &history, &question, &mut emit).await;
}

/// Starts a turn under the window-chosen `turn_id`; progress arrives as `turn` events.
#[tauri::command]
fn ask(
    app: AppHandle,
    turns: tauri::State<'_, Turns>,
    turn_id: u64,
    question: String,
    history: Vec<pipeline::PastTurn>,
) {
    let mut running = turns.running.lock().unwrap();
    let task_app = app.clone();
    let handle = tauri::async_runtime::spawn(async move {
        run_turn(task_app.clone(), turn_id, question, history).await;
        task_app
            .state::<Turns>()
            .running
            .lock()
            .unwrap()
            .remove(&turn_id);
    });
    running.insert(turn_id, handle);
}

/// Stops a turn. Text already streamed stays in the window.
#[tauri::command]
fn cancel(turns: tauri::State<'_, Turns>, turn_id: u64) {
    if let Some(handle) = turns.running.lock().unwrap().remove(&turn_id) {
        handle.abort();
    }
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
            list_models,
            ask,
            cancel
        ])
        .plugin(tauri_plugin_opener::init())
        .manage(Turns::default())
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
