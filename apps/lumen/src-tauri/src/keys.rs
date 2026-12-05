use std::fmt;

/// The services Lumen holds keys for.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Provider {
    Exa,
    Gemini,
    Perplexity,
}

impl Provider {
    pub fn name(self) -> &'static str {
        match self {
            Provider::Exa => "Exa",
            Provider::Gemini => "Gemini",
            Provider::Perplexity => "Perplexity",
        }
    }

    pub fn env_var(self) -> &'static str {
        match self {
            Provider::Exa => "EXA_API_KEY",
            Provider::Gemini => "GEMINI_API_KEY",
            Provider::Perplexity => "PERPLEXITY_API_KEY",
        }
    }
}

/// An API key. Its `Debug` output never shows the key.
#[derive(Clone, PartialEq, Eq)]
pub struct ApiKey(String);

impl ApiKey {
    pub fn new(key: impl Into<String>) -> Option<Self> {
        let key = key.into().trim().to_string();
        (!key.is_empty()).then_some(Self(key))
    }

    pub fn expose(&self) -> &str {
        &self.0
    }
}

impl fmt::Debug for ApiKey {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("ApiKey(…)")
    }
}

/// The key from the provider's environment variable, if set.
/// The keyring is checked first once the keys module grows keyring support.
pub fn env_key(provider: Provider) -> Option<ApiKey> {
    std::env::var(provider.env_var()).ok().and_then(ApiKey::new)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn debug_hides_the_key() {
        let key = ApiKey::new("pplx-secret").unwrap();
        assert_eq!(format!("{key:?}"), "ApiKey(…)");
        assert_eq!(key.expose(), "pplx-secret");
    }

    #[test]
    fn blank_keys_are_none() {
        assert!(ApiKey::new("   ").is_none());
        assert_eq!(ApiKey::new(" k \n").unwrap().expose(), "k");
    }
}
