//! Star Desk additions: desktop thumbnails for the recent / favorite peer cards.

use hbb_common::{
    config::{Config, LocalConfig},
    log,
};

/// Session id marker for the screenshot taken automatically as a peer's thumbnail.
pub const THUMB_SID: &str = "stardesk-thumb";
/// Local option holding the folder of the thumbnails, read by the Flutter UI.
pub const THUMB_DIR_KEY: &str = "stardesk-thumb-dir";
const THUMB_WIDTH: u32 = 480;

pub fn save_thumbnail(peer_id: &str, png: &[u8]) {
    if let Err(e) = save_thumbnail_(peer_id, png) {
        log::warn!("Failed to save thumbnail of {peer_id}: {e}");
    }
}

fn save_thumbnail_(peer_id: &str, png: &[u8]) -> hbb_common::ResultType<()> {
    if peer_id.is_empty() || !peer_id.chars().all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_') {
        hbb_common::bail!("unexpected peer id");
    }
    let dir = Config::path("thumbs");
    std::fs::create_dir_all(&dir)?;
    let img = image::load_from_memory(png)?;
    let img = if img.width() > THUMB_WIDTH {
        img.thumbnail(THUMB_WIDTH, THUMB_WIDTH * img.height() / img.width().max(1))
    } else {
        img
    };
    let path = dir.join(format!("{peer_id}.jpg"));
    img.to_rgb8()
        .save_with_format(&path, image::ImageFormat::Jpeg)?;
    let dir = dir.to_string_lossy().to_string();
    if LocalConfig::get_option(THUMB_DIR_KEY) != dir {
        LocalConfig::set_option(THUMB_DIR_KEY.to_owned(), dir);
    }
    Ok(())
}
