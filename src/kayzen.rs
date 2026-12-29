// Kayzen Remote, a program derived from RustDesk. Copyright (C) 2026 Kayzen Lyon.
// Distributed under the GNU Affero General Public License v3.0, like the rest of this repository.
//! Fixed settings of Kayzen Remote: its own server, access only after a click on "Accept",
//! and nothing but the screen, the clipboard and files.

use hbb_common::{
    config::{self, Config},
    log,
    rand::{self, Rng},
};

const APP_NAME: &str = "Kayzen Remote";
const SERVER: &str = "passerelle.kayzen-lyon.com";
const SERVER_KEY: &str = "M3TMaeRp/NAEk72WSey4MxvJwuB4MX0J3kMvJXq/jTo=";
const WEBSITE: &str = "https://remote.kayzen-lyon.com";

/// Settings of this computer, both when it is helped and when it helps.
const SETTINGS: &[(&str, &str)] = &[
    ("custom-rendezvous-server", SERVER),
    ("relay-server", ""),
    // Only its "https" matters: it makes the connection to the server use TLS.
    ("api-server", WEBSITE),
    ("key", SERVER_KEY),
    ("allow-websocket", "Y"),
    ("allow-insecure-tls-fallback", "N"),
    ("disable-udp", "Y"),
    ("direct-server", "N"),
    ("enable-lan-discovery", "N"),
    // Nobody gets in without a click on "Accept".
    ("approve-mode", "click"),
    ("verification-method", "use-permanent-password"),
    ("access-mode", "custom"),
    ("enable-keyboard", "Y"),
    ("enable-clipboard", "Y"),
    ("enable-file-transfer", "Y"),
    ("enable-audio", "N"),
    ("enable-camera", "N"),
    ("enable-terminal", "N"),
    ("enable-tunnel", "N"),
    ("enable-record-session", "N"),
    ("enable-remote-restart", "N"),
    ("enable-remote-printer", "N"),
    ("enable-block-input", "N"),
    ("enable-privacy-mode", "N"),
    ("allow-remote-config-modification", "N"),
    ("allow-auto-record-incoming", "N"),
    ("allow-auto-update", "N"),
    ("allow-hostname-as-id", "N"),
];

const LOCAL_SETTINGS: &[(&str, &str)] = &[
    ("theme", "light"),
    ("enable-check-update", "N"),
    ("allow-auto-record-outgoing", "N"),
    ("allow-remote-cm-modification", "N"),
    ("enable-tcp-punch", "N"),
    ("enable-udp-punch", "N"),
    ("enable-ipv6-punch", "N"),
    ("enable-webrtc", "N"),
    ("pre-elevate-service", "N"),
];

const BUILTIN_SETTINGS: &[(&str, &str)] = &[
    // No account and no inventory: the program sends nothing about the computer.
    ("register-device", "N"),
    ("disable-change-id", "Y"),
    ("disable-change-permanent-password", "Y"),
    ("allow-deep-link-password", "N"),
    ("allow-deep-link-server-settings", "N"),
    ("allow-logon-screen-password", "N"),
    ("hide-powered-by-me", "Y"),
    ("hide-elevate-button-in-accept-window", "Y"),
];

const HARD_SETTINGS: &[(&str, &str)] = &[
    ("disable-installation", "Y"),
    ("disable-settings", "Y"),
    ("disable-account", "Y"),
    ("disable-ab", "Y"),
];

/// Must run before the configuration is first read: the application name decides its folder.
pub fn apply() {
    *config::APP_NAME.write().unwrap() = APP_NAME.to_owned();
    for (map, values) in [
        (&*config::OVERWRITE_SETTINGS, SETTINGS),
        (&*config::OVERWRITE_LOCAL_SETTINGS, LOCAL_SETTINGS),
        (&*config::BUILTIN_SETTINGS, BUILTIN_SETTINGS),
        (&*config::HARD_SETTINGS, HARD_SETTINGS),
    ] {
        let mut map = map.write().unwrap();
        for (k, v) in values {
            map.insert(k.to_string(), v.to_string());
        }
    }
    if !is_number(&Config::get_id_or("".to_owned())) {
        renew_number();
    }
}

/// Makes the `kayzenremote://` links of the website open this program, for this Windows user only.
#[cfg(windows)]
pub fn register_link() {
    let register = || -> std::io::Result<()> {
        let command = format!("\"{}\" \"%1\"", std::env::current_exe()?.display());
        let scheme = crate::get_uri_prefix().replace("://", "");
        let (key, _) = winreg::RegKey::predef(winreg::enums::HKEY_CURRENT_USER)
            .create_subkey(format!("Software\\Classes\\{scheme}"))?;
        key.set_value("", &format!("URL:{APP_NAME}"))?;
        key.set_value("URL Protocol", &"")?;
        key.create_subkey("shell\\open\\command")?
            .0
            .set_value("", &command)
    };
    if let Err(e) = register() {
        log::error!("link not registered: {}", e);
    }
}

/// Numbers of Kayzen Remote have 9 digits and leave a remainder of 1 when divided by 97.
/// The server recognises them that way, and most typing mistakes are caught before connecting.
/// `flutter/lib/kayzen/views.dart` and the server hold the same rule.
pub fn is_number(id: &str) -> bool {
    id.len() == 9
        && id
            .parse::<u32>()
            .map_or(false, |n| n >= 600_000_000 && n % 97 == 1)
}

pub fn renew_number() {
    let id = number(rand::thread_rng().gen_range(FIRST..=LAST));
    log::info!("new number {}", id);
    Config::set_id(&id);
}

const FIRST: u32 = 6_185_567;
const LAST: u32 = 10_309_278;

fn number(n: u32) -> String {
    (n * 97 + 1).to_string()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn numbers_are_recognised() {
        for n in [FIRST, FIRST + 1, 8_000_000, LAST] {
            assert!(is_number(&number(n)), "{}", number(n));
        }
        // RustDesk numbers, wrong digit, wrong length.
        for id in ["", "387460502", "600000001", "1234567890", "60000000a"] {
            assert!(!is_number(id), "{}", id);
        }
    }
}
