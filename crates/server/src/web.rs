//! HTTP/1.1 edge for static PWA files, `/api/health`, and WebSocket upgrades at `/ws`.

use std::collections::HashMap;
use std::net::IpAddr;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::Duration;

use sa_protocol::{ClientMessage, IDLE_TIMEOUT_MS, MAX_CLIENT_FRAME, PROTOCOL_VERSION, RoomError};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::TcpStream;
use tokio::net::tcp::OwnedWriteHalf;
use tokio::sync::{mpsc, watch};
use tokio::task::JoinSet;
use tokio::time::{sleep, timeout};

use crate::door::{Guest, Queue, Source, Ticket};
use crate::net::{
    Allowance, HELLO_TIMEOUT, Inbound, MESSAGE_BURST, MESSAGES_PER_SECOND, OUTBOX_MESSAGES, Outbox,
    WRITE_TIMEOUT, WebEndpoint, farewell,
};
use crate::room::LinkId;
use crate::ws::{self, WsError, WsEvent, WsReader};

const MAX_HTTP_CONNECTIONS: usize = 64;
/// A browser opens six. The tunnel is not limited by this: it brings everybody.
const MAX_HTTP_EACH: usize = 12;
/// How the tunnel tells who is on the other side.
const FORWARDED_ADDRESS: &str = "cf-connecting-ip";
const MAX_HOST: usize = 255;
const MAX_HTTP_HEAD: usize = 8 * 1024;
const MAX_STATIC_BYTES: u64 = 4 * 1024 * 1024;
const MAX_PACK_BYTES: u64 = 16 * 1024 * 1024;
const PACK_MAGIC: &[u8; 8] = b"SAWEB001";
const HTTP_HEADER_TIMEOUT: Duration = Duration::from_secs(5);
const PONG_QUEUE: usize = 8;
const WS_CLOSE_NORMAL: u16 = 1000;
const WS_CLOSE_POLICY: u16 = 1008;
const PONG_JSON: &str = r#"{"type":"pong"}"#;

enum StaticSource {
    Dir(PathBuf),
    Pack(HashMap<String, Vec<u8>>),
}

/// Accepts HTTP/1.1 and WebSocket connections until `shutdown` becomes `true`.
pub(crate) async fn accept_loop(
    endpoint: WebEndpoint,
    next_link: Arc<AtomicU64>,
    guests: Arc<Queue>,
    inbox: mpsc::Sender<Inbound>,
    mut shutdown: watch::Receiver<bool>,
) {
    let http_slots = Queue::new(MAX_HTTP_CONNECTIONS, MAX_HTTP_EACH);
    let source = endpoint.dir.and_then(load_static_source).map(Arc::new);
    let mut connections = JoinSet::new();

    loop {
        tokio::select! {
            _ = shutdown.changed() => {
                if *shutdown.borrow() {
                    break;
                }
            }
            accepted = endpoint.listener.accept() => match accepted {
                Ok((stream, peer)) => {
                    let local = stream.local_addr().map_or(peer.ip(), |it| it.ip());
                    let place = Source::of(peer.ip(), local, None);
                    let Some(waiting) = http_slots.enter(place) else {
                        tracing::warn!("too many http connections");
                        continue;
                    };
                    let source = source.clone();
                    let next_link = next_link.clone();
                    let guests = guests.clone();
                    let inbox = inbox.clone();
                    connections.spawn(handle_client(
                        stream,
                        peer.ip(),
                        waiting,
                        source,
                        next_link,
                        guests,
                        inbox,
                    ));
                }
                Err(error) => {
                    tracing::warn!(%error, "web accept failed");
                    sleep(Duration::from_millis(50)).await;
                }
            },
            Some(_) = connections.join_next() => {}
        }
    }

    while connections.join_next().await.is_some() {}
}

struct HttpHead {
    method: String,
    path: String,
    headers: HashMap<String, String>,
    leftover: Vec<u8>,
}

/// Answers one request and closes the connection.
struct Reply {
    stream: TcpStream,
    /// Where the page may connect to, besides itself.
    host: String,
    is_head: bool,
}

async fn handle_client(
    mut stream: TcpStream,
    peer: IpAddr,
    waiting: Ticket,
    source: Option<Arc<StaticSource>>,
    next_link: Arc<AtomicU64>,
    guests: Arc<Queue>,
    inbox: mpsc::Sender<Inbound>,
) {
    // The whole head has this time, or a byte now and then would hold the place forever.
    let head = timeout(HTTP_HEADER_TIMEOUT, read_http_head(&mut stream)).await;
    let head = match head.unwrap_or(Err("408 Request Timeout")) {
        Ok(Some(head)) => head,
        Ok(None) => return,
        Err(status) => {
            let reply = Reply {
                stream,
                host: String::new(),
                is_head: false,
            };
            reply.text(status, "").await;
            return;
        }
    };
    let host = head
        .headers
        .get("host")
        .filter(|host| is_plain_host(host))
        .cloned()
        .unwrap_or_default();
    let mut reply = Reply {
        stream,
        host,
        is_head: head.method == "HEAD",
    };

    if head.method == "GET" && head.path == "/ws" {
        let Some(accept) = websocket_accept(&head.headers) else {
            reply
                .text("400 Bad Request", "Requisicao WebSocket invalida.")
                .await;
            return;
        };
        if !is_same_origin(&head.headers) {
            tracing::warn!("websocket asked by another site");
            reply.text("403 Forbidden", "Origem nao permitida.").await;
            return;
        }
        let local = reply.stream.local_addr().map_or(peer, |it| it.ip());
        let forwarded = head.headers.get(FORWARDED_ADDRESS).map(String::as_str);
        let origin = Source::of(peer, local, forwarded);
        let Some(guest) = Guest::arrive(&guests, origin) else {
            tracing::warn!("too many game connections");
            reply
                .text("503 Service Unavailable", "Sala cheia de conexoes.")
                .await;
            return;
        };
        drop(waiting);
        let handshake = format!(
            "HTTP/1.1 101 Switching Protocols\r\n\
             Upgrade: websocket\r\n\
             Connection: Upgrade\r\n\
             Sec-WebSocket-Accept: {accept}\r\n\r\n"
        );
        if !matches!(
            timeout(WRITE_TIMEOUT, async {
                reply.stream.write_all(handshake.as_bytes()).await?;
                reply.stream.flush().await
            })
            .await,
            Ok(Ok(()))
        ) {
            return;
        }
        let link = LinkId(next_link.fetch_add(1, Ordering::Relaxed));
        tracing::info!(link = link.0, "websocket connection accepted");
        ws_connection(reply.stream, head.leftover, link, inbox, guest).await;
        return;
    }

    if head.method != "GET" && !reply.is_head {
        reply
            .text("405 Method Not Allowed", "Metodo nao permitido.")
            .await;
        return;
    }

    if head.path == "/api/health" {
        let body = serde_json::json!({
            "ok": true,
            "protocol": PROTOCOL_VERSION,
            "version": env!("CARGO_PKG_VERSION"),
        })
        .to_string();
        let kind = "application/json; charset=utf-8";
        reply
            .send("200 OK", kind, "no-store", body.as_bytes())
            .await;
        return;
    }

    serve_static(reply, source.as_deref(), &head.path).await;
}

/// The address goes back inside a header, so only what an address can have is accepted.
fn is_plain_host(host: &str) -> bool {
    let plain = |byte: u8| byte.is_ascii_alphanumeric() || b".-:[]".contains(&byte);
    !host.is_empty() && host.len() <= MAX_HOST && host.bytes().all(plain)
}

/// Another site open in the browser of a player may not use the room. Programs that are not
/// browsers do not say where they come from.
fn is_same_origin(headers: &HashMap<String, String>) -> bool {
    let Some(origin) = headers.get("origin") else {
        return true;
    };
    let site = origin.split_once("://").map(|(_, site)| site);
    let host = headers.get("host");
    site.zip(host)
        .is_some_and(|(site, host)| site.eq_ignore_ascii_case(host))
}

async fn read_http_head(stream: &mut TcpStream) -> Result<Option<HttpHead>, &'static str> {
    let mut buffer = Vec::with_capacity(1024);
    let mut chunk = [0u8; 1024];
    let end = loop {
        let count = match stream.read(&mut chunk).await {
            Ok(0) => return Ok(None),
            Ok(count) => count,
            Err(_) => return Ok(None),
        };
        if buffer.len() + count > MAX_HTTP_HEAD {
            return Err("431 Request Header Fields Too Large");
        }
        buffer.extend_from_slice(&chunk[..count]);
        if let Some(position) = find_header_end(&buffer) {
            break position;
        }
    };

    let head_text = std::str::from_utf8(&buffer[..end]).map_err(|_| "400 Bad Request")?;
    let leftover = buffer[end + 4..].to_vec();
    let mut lines = head_text.split("\r\n");
    let request_line = lines.next().ok_or("400 Bad Request")?;
    let mut parts = request_line.split_whitespace();
    let method = parts.next().ok_or("400 Bad Request")?.to_owned();
    let raw_target = parts.next().ok_or("400 Bad Request")?;
    let _version = parts.next().ok_or("400 Bad Request")?;
    let path = raw_target.split('?').next().unwrap_or_default().to_owned();

    let mut headers = HashMap::new();
    for line in lines {
        let Some((name, value)) = line.split_once(':') else {
            return Err("400 Bad Request");
        };
        headers.insert(name.trim().to_ascii_lowercase(), value.trim().to_owned());
    }

    Ok(Some(HttpHead {
        method,
        path,
        headers,
        leftover,
    }))
}

fn find_header_end(buffer: &[u8]) -> Option<usize> {
    buffer.windows(4).position(|window| window == b"\r\n\r\n")
}

fn websocket_accept(headers: &HashMap<String, String>) -> Option<String> {
    let upgrade = headers.get("upgrade")?;
    if !upgrade.eq_ignore_ascii_case("websocket") {
        return None;
    }
    let connection = headers.get("connection")?;
    if !connection
        .split(',')
        .any(|token| token.trim().eq_ignore_ascii_case("upgrade"))
    {
        return None;
    }
    if headers.get("sec-websocket-version")?.trim() != "13" {
        return None;
    }
    let key = headers.get("sec-websocket-key")?.trim();
    if key.is_empty() {
        return None;
    }
    Some(ws::accept_key(key))
}

async fn ws_connection(
    stream: TcpStream,
    leftover: Vec<u8>,
    link: LinkId,
    inbox: mpsc::Sender<Inbound>,
    guest: Arc<Guest>,
) {
    let _ = stream.set_nodelay(true);
    let (tcp_reader, mut writer) = stream.into_split();
    let reader = std::io::Cursor::new(leftover).chain(tcp_reader);
    let mut ws = WsReader::new(reader, MAX_CLIENT_FRAME);
    let (outbox, mut queued) = mpsc::channel::<Arc<str>>(OUTBOX_MESSAGES);
    let (pong_tx, mut pong_rx) = mpsc::channel::<Vec<u8>>(PONG_QUEUE);

    let violation = tokio::select! {
        result = ws_read_loop(&mut ws, link, &guest, outbox, pong_tx, &inbox) => result.err(),
        () = ws_write_loop(&mut writer, &mut queued, &mut pong_rx) => None,
    };

    let _ = inbox.send(Inbound::Gone { link }).await;
    if let Some(error) = violation {
        tracing::warn!(link = link.0, %error, "websocket connection refused");
        if let Ok(json) = serde_json::to_string(&farewell(error)) {
            let mut bytes = ws::encode_text(&json);
            bytes.extend_from_slice(&ws::encode_close(WS_CLOSE_POLICY));
            let _ = timeout(WRITE_TIMEOUT, writer.write_all(&bytes)).await;
        }
    }
    let _ = writer.shutdown().await;
}

async fn ws_read_loop<R: tokio::io::AsyncRead + Unpin>(
    ws: &mut WsReader<R>,
    link: LinkId,
    guest: &Arc<Guest>,
    outbox: mpsc::Sender<Arc<str>>,
    pong_tx: mpsc::Sender<Vec<u8>>,
    inbox: &mpsc::Sender<Inbound>,
) -> Result<(), RoomError> {
    let mut allowance = Allowance::new(MESSAGES_PER_SECOND, MESSAGE_BURST);
    let hello = wait_for_hello(ws, &pong_tx, &mut allowance).await?;
    let Some(entry) = hello else {
        return Ok(());
    };
    let pongs = outbox.downgrade();
    if inbox
        .send(Inbound::Enter {
            link,
            guest: Arc::clone(guest),
            entry,
            outbox: Outbox::Ws(outbox),
        })
        .await
        .is_err()
    {
        return Ok(());
    }
    let pong_json: Arc<str> = Arc::from(PONG_JSON);
    loop {
        let Ok(next) = timeout(Duration::from_millis(IDLE_TIMEOUT_MS), ws.next()).await else {
            return Ok(());
        };
        let event = match next {
            Ok(Some(event)) => event,
            Ok(None) | Err(WsError::Io) => return Ok(()),
            Err(WsError::Protocol | WsError::TooLarge | WsError::InvalidUtf8) => {
                return Err(RoomError::MalformedMessage);
            }
        };
        // Control frames cost as much as messages.
        if !allowance.take() {
            return Err(RoomError::RateLimited);
        }
        match event {
            WsEvent::Ping(payload) => {
                let _ = pong_tx.try_send(payload);
            }
            WsEvent::Pong => {}
            WsEvent::Close => return Ok(()),
            WsEvent::Text(text) => {
                let message: ClientMessage =
                    serde_json::from_str(&text).map_err(|_| RoomError::MalformedMessage)?;
                match message {
                    ClientMessage::Command { seq, command } => {
                        if inbox
                            .send(Inbound::Command { link, seq, command })
                            .await
                            .is_err()
                        {
                            return Ok(());
                        }
                    }
                    ClientMessage::Ping => {
                        if let Some(outbox) = pongs.upgrade() {
                            let _ = outbox.try_send(Arc::clone(&pong_json));
                        }
                    }
                    ClientMessage::Hello { .. } => return Err(RoomError::MalformedMessage),
                }
            }
        }
    }
}

async fn wait_for_hello<R: tokio::io::AsyncRead + Unpin>(
    ws: &mut WsReader<R>,
    pong_tx: &mpsc::Sender<Vec<u8>>,
    allowance: &mut Allowance,
) -> Result<Option<sa_protocol::Entry>, RoomError> {
    let deadline = tokio::time::Instant::now() + HELLO_TIMEOUT;
    loop {
        let Ok(next) = tokio::time::timeout_at(deadline, ws.next()).await else {
            return Err(RoomError::MalformedMessage);
        };
        let event = match next {
            Ok(Some(event)) => event,
            Ok(None) | Err(WsError::Io) => return Ok(None),
            Err(WsError::Protocol | WsError::TooLarge | WsError::InvalidUtf8) => {
                return Err(RoomError::MalformedMessage);
            }
        };
        // Control frames cost as much as messages.
        if !allowance.take() {
            return Err(RoomError::RateLimited);
        }
        match event {
            WsEvent::Ping(payload) => {
                let _ = pong_tx.try_send(payload);
            }
            WsEvent::Pong => {}
            WsEvent::Close => return Ok(None),
            WsEvent::Text(text) => {
                let message: ClientMessage =
                    serde_json::from_str(&text).map_err(|_| RoomError::MalformedMessage)?;
                return match message {
                    ClientMessage::Hello {
                        protocol: PROTOCOL_VERSION,
                        entry,
                    } => Ok(Some(entry)),
                    ClientMessage::Hello { .. } => Err(RoomError::IncompatibleProtocol),
                    _ => Err(RoomError::MalformedMessage),
                };
            }
        }
    }
}

async fn ws_write_loop(
    writer: &mut OwnedWriteHalf,
    queued: &mut mpsc::Receiver<Arc<str>>,
    pong_rx: &mut mpsc::Receiver<Vec<u8>>,
) {
    let mut pong_open = true;
    loop {
        let frame = tokio::select! {
            message = queued.recv() => match message {
                Some(text) => ws::encode_text(&text),
                None => {
                    let close = ws::encode_close(WS_CLOSE_NORMAL);
                    let _ = timeout(WRITE_TIMEOUT, writer.write_all(&close)).await;
                    return;
                }
            },
            pong = pong_rx.recv(), if pong_open => match pong {
                Some(payload) => ws::encode_pong(&payload),
                None => {
                    pong_open = false;
                    continue;
                }
            },
        };
        if !matches!(
            timeout(WRITE_TIMEOUT, writer.write_all(&frame)).await,
            Ok(Ok(()))
        ) {
            return;
        }
    }
}

async fn serve_static(reply: Reply, source: Option<&StaticSource>, request_path: &str) {
    const NOT_FOUND: (&str, &str) = ("404 Not Found", "Nao encontrado.");
    let (Some(source), Some((rel_path, content_type, cache_control))) =
        (source, sanitize_static_path(request_path))
    else {
        reply.text(NOT_FOUND.0, NOT_FOUND.1).await;
        return;
    };
    let loaded;
    let found = match source {
        StaticSource::Pack(files) => files.get(&rel_path),
        StaticSource::Dir(root) => {
            let root = root.clone();
            let reading = tokio::task::spawn_blocking(move || read_static_file(&root, &rel_path));
            let Ok(Ok(file)) = reading.await else {
                reply
                    .text(
                        "503 Service Unavailable",
                        "Interface web indisponivel no momento.",
                    )
                    .await;
                return;
            };
            loaded = file;
            loaded.as_ref()
        }
    };
    match found {
        Some(bytes) => {
            reply
                .send("200 OK", content_type, cache_control, bytes)
                .await;
        }
        None => reply.text(NOT_FOUND.0, NOT_FOUND.1).await,
    }
}

fn load_static_source(path: PathBuf) -> Option<StaticSource> {
    if path.is_dir() {
        return Some(StaticSource::Dir(path));
    }
    if !path.is_file() {
        tracing::warn!(path = %path.display(), "web static source missing");
        return None;
    }
    match load_pack(&path) {
        Ok(files) => {
            tracing::info!(entries = files.len(), "loaded packed web archive");
            Some(StaticSource::Pack(files))
        }
        Err(reason) => {
            tracing::warn!(path = %path.display(), reason, "invalid packed web archive");
            None
        }
    }
}

fn load_pack(path: &Path) -> Result<HashMap<String, Vec<u8>>, &'static str> {
    let meta = std::fs::metadata(path).map_err(|_| "cannot stat pack")?;
    if meta.len() > MAX_PACK_BYTES {
        return Err("pack exceeds maximum size");
    }
    let bytes = std::fs::read(path).map_err(|_| "cannot read pack")?;
    let mut cursor = 0usize;
    let magic = read_slice(&bytes, &mut cursor, PACK_MAGIC.len())?;
    if magic != PACK_MAGIC {
        return Err("bad magic");
    }
    let count_bytes = read_slice(&bytes, &mut cursor, 4)?;
    let count = u32::from_be_bytes([
        count_bytes[0],
        count_bytes[1],
        count_bytes[2],
        count_bytes[3],
    ]) as usize;
    let mut files = HashMap::with_capacity(count.min(4096));
    for _ in 0..count {
        let len_bytes = read_slice(&bytes, &mut cursor, 2)?;
        let path_len = usize::from(u16::from_be_bytes([len_bytes[0], len_bytes[1]]));
        let rel_bytes = read_slice(&bytes, &mut cursor, path_len)?;
        let rel = std::str::from_utf8(rel_bytes).map_err(|_| "invalid utf8 path")?;
        if sanitize_static_path(&format!("/{rel}")).is_none() {
            return Err("invalid entry path");
        }
        let data_len_bytes = read_slice(&bytes, &mut cursor, 4)?;
        let data_len = u32::from_be_bytes([
            data_len_bytes[0],
            data_len_bytes[1],
            data_len_bytes[2],
            data_len_bytes[3],
        ]);
        if u64::from(data_len) > MAX_STATIC_BYTES {
            return Err("entry too large");
        }
        let data = read_slice(&bytes, &mut cursor, data_len as usize)?;
        files.insert(rel.to_owned(), data.to_vec());
    }
    if cursor != bytes.len() {
        return Err("trailing bytes in pack");
    }
    Ok(files)
}

fn read_slice<'a>(
    bytes: &'a [u8],
    cursor: &mut usize,
    len: usize,
) -> Result<&'a [u8], &'static str> {
    let end = cursor.checked_add(len).ok_or("offset overflow")?;
    let slice = bytes.get(*cursor..end).ok_or("truncated pack")?;
    *cursor = end;
    Ok(slice)
}

/// Validates that a request path is a clean relative path with an allowed static extension.
fn sanitize_static_path(path: &str) -> Option<(String, &'static str, &'static str)> {
    let trimmed = if path == "/" {
        "index.html"
    } else {
        path.strip_prefix('/')?
    };
    if trimmed.is_empty() {
        return None;
    }
    for segment in trimmed.split('/') {
        if segment.is_empty() || segment == "." || segment == ".." {
            return None;
        }
        if !segment
            .bytes()
            .all(|byte| byte.is_ascii_alphanumeric() || matches!(byte, b'.' | b'_' | b'-'))
        {
            return None;
        }
    }
    let extension = trimmed.rsplit_once('.')?.1;
    let content_type = match extension {
        "html" => "text/html; charset=utf-8",
        "js" => "application/javascript; charset=utf-8",
        "css" => "text/css; charset=utf-8",
        "json" => "application/json; charset=utf-8",
        "webmanifest" => "application/manifest+json; charset=utf-8",
        "svg" => "image/svg+xml",
        "png" => "image/png",
        "webp" => "image/webp",
        "ico" => "image/x-icon",
        _ => return None,
    };
    let cache = if trimmed.starts_with("art/") || trimmed.starts_with("icons/") {
        "public, max-age=86400"
    } else {
        "no-cache"
    };
    Some((trimmed.to_owned(), content_type, cache))
}

fn read_static_file(root: &Path, relative: &str) -> Result<Option<Vec<u8>>, ()> {
    if !root.is_dir() {
        return Err(());
    }
    let canonical_root = std::fs::canonicalize(root).map_err(|_| ())?;
    let mut joined = canonical_root.clone();
    for segment in relative.split('/') {
        joined.push(segment);
    }
    let Ok(canonical_target) = std::fs::canonicalize(&joined) else {
        return Ok(None);
    };
    if !canonical_target.starts_with(&canonical_root) || !canonical_target.is_file() {
        return Ok(None);
    }
    let metadata = std::fs::metadata(&canonical_target).map_err(|_| ())?;
    if metadata.len() > MAX_STATIC_BYTES {
        return Ok(None);
    }
    std::fs::read(&canonical_target).map(Some).map_err(|_| ())
}

impl Reply {
    async fn text(self, status: &str, body: &str) {
        self.send(
            status,
            "text/plain; charset=utf-8",
            "no-store",
            body.as_bytes(),
        )
        .await;
    }

    async fn send(mut self, status: &str, content_type: &str, cache_control: &str, body: &[u8]) {
        let header = format!(
            "HTTP/1.1 {status}\r\n\
             Content-Type: {content_type}\r\n\
             Content-Length: {}\r\n\
             Cache-Control: {cache_control}\r\n\
             Content-Security-Policy: {}\r\n\
             X-Content-Type-Options: nosniff\r\n\
             X-Frame-Options: DENY\r\n\
             Referrer-Policy: no-referrer\r\n\
             Connection: close\r\n\r\n",
            body.len(),
            page_policy(&self.host),
        );
        let _ = timeout(WRITE_TIMEOUT, async {
            self.stream.write_all(header.as_bytes()).await?;
            if !self.is_head && !body.is_empty() {
                self.stream.write_all(body).await?;
            }
            self.stream.flush().await
        })
        .await;
        let _ = self.stream.shutdown().await;
    }
}

/// The page only uses what comes from this server. The WebSocket is named in full because not
/// every Safari understands that `'self'` includes it.
fn page_policy(host: &str) -> String {
    let sockets = if host.is_empty() {
        String::new()
    } else {
        format!(" ws://{host} wss://{host}")
    };
    format!(
        "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self' data:; \
         font-src 'self' data:; manifest-src 'self'; worker-src 'self'; \
         connect-src 'self'{sockets}; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
    )
}

#[cfg(test)]
#[allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]
mod tests {
    use super::*;

    #[test]
    fn sanitizes_static_paths() {
        assert_eq!(
            sanitize_static_path("/"),
            Some(("index.html".into(), "text/html; charset=utf-8", "no-cache"))
        );
        assert_eq!(
            sanitize_static_path("/art/face.png"),
            Some(("art/face.png".into(), "image/png", "public, max-age=86400"))
        );
        for bad in [
            "/../Cargo.toml",
            "/%2e%2e/Cargo.toml",
            "/art\\face.png",
            "/secret.txt",
            "//index.html",
            "/a/./b.js",
            "relative.html",
        ] {
            assert_eq!(sanitize_static_path(bad), None, "accepted {bad}");
        }
    }
}
