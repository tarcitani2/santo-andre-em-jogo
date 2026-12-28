//! Pure-Rust WebSocket (RFC 6455) server codec with SHA-1 (RFC 3174) and Base64.

use std::io;

use tokio::io::{AsyncRead, AsyncReadExt};

const WS_GUID: &[u8] = b"258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const MAX_CONTROL_PAYLOAD: usize = 125;
const BASE64_TABLE: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

const OPCODE_CONT: u8 = 0x0;
const OPCODE_TEXT: u8 = 0x1;
const OPCODE_CLOSE: u8 = 0x8;
const OPCODE_PING: u8 = 0x9;
const OPCODE_PONG: u8 = 0xA;

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum WsEvent {
    Text(String),
    Ping(Vec<u8>),
    Pong,
    Close,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum WsError {
    Protocol,
    TooLarge,
    InvalidUtf8,
    Io,
}

/// Computes `Sec-WebSocket-Accept` from the client's `Sec-WebSocket-Key` (RFC 6455 §1.3).
#[must_use]
pub fn accept_key(client_key: &str) -> String {
    let trimmed = client_key.trim().as_bytes();
    let mut input = Vec::with_capacity(trimmed.len() + WS_GUID.len());
    input.extend_from_slice(trimmed);
    input.extend_from_slice(WS_GUID);
    base64_encode(&sha1(&input))
}

/// Encodes an unmasked server-to-client UTF-8 text frame.
#[must_use]
pub fn encode_text(text: &str) -> Vec<u8> {
    encode_frame(OPCODE_TEXT, text.as_bytes())
}

/// Encodes an unmasked pong control frame (truncated to RFC 6455's 125-byte limit).
#[must_use]
pub fn encode_pong(payload: &[u8]) -> Vec<u8> {
    let limit = payload.len().min(MAX_CONTROL_PAYLOAD);
    encode_frame(OPCODE_PONG, &payload[..limit])
}

/// Encodes an unmasked close control frame with a status code.
#[must_use]
pub fn encode_close(code: u16) -> Vec<u8> {
    encode_frame(OPCODE_CLOSE, &code.to_be_bytes())
}

fn encode_frame(opcode: u8, payload: &[u8]) -> Vec<u8> {
    let len = payload.len();
    let header_len = if len <= 125 {
        2
    } else if len <= usize::from(u16::MAX) {
        4
    } else {
        10
    };
    let mut out = Vec::with_capacity(header_len + len);
    out.push(0x80 | opcode);
    if len <= 125 {
        out.push(len as u8);
    } else if let Ok(short) = u16::try_from(len) {
        out.push(126);
        out.extend_from_slice(&short.to_be_bytes());
    } else {
        out.push(127);
        out.extend_from_slice(&(len as u64).to_be_bytes());
    }
    out.extend_from_slice(payload);
    out
}

pub struct WsReader<R> {
    reader: R,
    max_message: usize,
    fragments: Option<Vec<u8>>,
}

impl<R: AsyncRead + Unpin> WsReader<R> {
    #[must_use]
    pub const fn new(reader: R, max_message: usize) -> Self {
        Self {
            reader,
            max_message,
            fragments: None,
        }
    }

    /// Reads the next complete WebSocket event, or `Ok(None)` on a clean EOF between messages.
    pub async fn next(&mut self) -> Result<Option<WsEvent>, WsError> {
        loop {
            let first = self.read_first_byte().await?;
            let Some(b0) = first else {
                return if self.fragments.is_none() {
                    Ok(None)
                } else {
                    Err(WsError::Protocol)
                };
            };
            let b1 = self.read_byte().await?;

            let fin = (b0 & 0x80) != 0;
            let rsv = b0 & 0x70;
            let opcode = b0 & 0x0F;
            let masked = (b1 & 0x80) != 0;
            let len7 = b1 & 0x7F;

            if rsv != 0 || !masked {
                return Err(WsError::Protocol);
            }

            let len64 = match len7 {
                0..=125 => u64::from(len7),
                126 => {
                    let mut buf = [0u8; 2];
                    self.read_exact(&mut buf).await?;
                    u64::from(u16::from_be_bytes(buf))
                }
                _ => {
                    let mut buf = [0u8; 8];
                    self.read_exact(&mut buf).await?;
                    let value = u64::from_be_bytes(buf);
                    if value >= (1u64 << 63) {
                        return Err(WsError::Protocol);
                    }
                    value
                }
            };

            let is_control = opcode >= 0x8;
            if is_control && (!fin || len64 > MAX_CONTROL_PAYLOAD as u64) {
                return Err(WsError::Protocol);
            }

            let len = usize::try_from(len64).map_err(|_| WsError::TooLarge)?;
            if !is_control {
                self.check_data_frame(opcode, len)?;
            }

            let mut mask = [0u8; 4];
            self.read_exact(&mut mask).await?;
            let mut payload = vec![0u8; len];
            self.read_exact(&mut payload).await?;
            for (index, byte) in payload.iter_mut().enumerate() {
                *byte ^= mask[index & 3];
            }

            if is_control {
                return match opcode {
                    OPCODE_CLOSE => Ok(Some(WsEvent::Close)),
                    OPCODE_PING => Ok(Some(WsEvent::Ping(payload))),
                    OPCODE_PONG => Ok(Some(WsEvent::Pong)),
                    _ => Err(WsError::Protocol),
                };
            }

            match opcode {
                OPCODE_TEXT => {
                    if fin {
                        let text = String::from_utf8(payload).map_err(|_| WsError::InvalidUtf8)?;
                        return Ok(Some(WsEvent::Text(text)));
                    }
                    self.fragments = Some(payload);
                }
                OPCODE_CONT => {
                    let Some(buffer) = self.fragments.as_mut() else {
                        return Err(WsError::Protocol);
                    };
                    buffer.extend_from_slice(&payload);
                    if fin {
                        let full = self.fragments.take().unwrap_or_default();
                        let text = String::from_utf8(full).map_err(|_| WsError::InvalidUtf8)?;
                        return Ok(Some(WsEvent::Text(text)));
                    }
                }
                _ => return Err(WsError::Protocol),
            }
        }
    }

    fn check_data_frame(&self, opcode: u8, len: usize) -> Result<(), WsError> {
        match opcode {
            OPCODE_TEXT => {
                if self.fragments.is_some() {
                    return Err(WsError::Protocol);
                }
                if len > self.max_message {
                    return Err(WsError::TooLarge);
                }
                Ok(())
            }
            OPCODE_CONT => {
                let Some(buffer) = self.fragments.as_ref() else {
                    return Err(WsError::Protocol);
                };
                if buffer
                    .len()
                    .checked_add(len)
                    .is_none_or(|total| total > self.max_message)
                {
                    return Err(WsError::TooLarge);
                }
                Ok(())
            }
            _ => Err(WsError::Protocol),
        }
    }

    async fn read_first_byte(&mut self) -> Result<Option<u8>, WsError> {
        let mut buf = [0u8; 1];
        loop {
            match self.reader.read(&mut buf).await {
                Ok(0) => return Ok(None),
                Ok(_) => return Ok(Some(buf[0])),
                Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
                Err(_) => return Err(WsError::Io),
            }
        }
    }

    async fn read_byte(&mut self) -> Result<u8, WsError> {
        let mut buf = [0u8; 1];
        self.read_exact(&mut buf).await?;
        Ok(buf[0])
    }

    async fn read_exact(&mut self, buf: &mut [u8]) -> Result<(), WsError> {
        if buf.is_empty() {
            return Ok(());
        }
        self.reader.read_exact(buf).await.map_err(|_| WsError::Io)?;
        Ok(())
    }
}

/// SHA-1 digest (RFC 3174). Used solely for the RFC 6455 opening handshake.
fn sha1(message: &[u8]) -> [u8; 20] {
    let mut h0: u32 = 0x6745_2301;
    let mut h1: u32 = 0xEFCD_AB89;
    let mut h2: u32 = 0x98BA_DCFE;
    let mut h3: u32 = 0x1032_5476;
    let mut h4: u32 = 0xC3D2_E1F0;

    let bit_len = (message.len() as u64).wrapping_mul(8);
    let mut padded = Vec::with_capacity(message.len() + 72);
    padded.extend_from_slice(message);
    padded.push(0x80);
    while padded.len() % 64 != 56 {
        padded.push(0);
    }
    padded.extend_from_slice(&bit_len.to_be_bytes());

    let mut w = [0u32; 80];
    for chunk in padded.as_chunks::<64>().0 {
        for (slot, &word) in w[..16].iter_mut().zip(chunk.as_chunks::<4>().0) {
            *slot = u32::from_be_bytes(word);
        }
        for i in 16..80 {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }

        let (mut a, mut b, mut c, mut d, mut e) = (h0, h1, h2, h3, h4);
        for (i, &wi) in w.iter().enumerate() {
            let (f, k) = match i {
                0..=19 => ((b & c) | ((!b) & d), 0x5A82_7999),
                20..=39 => (b ^ c ^ d, 0x6ED9_EBA1),
                40..=59 => ((b & c) | (b & d) | (c & d), 0x8F1B_BCDC),
                _ => (b ^ c ^ d, 0xCA62_C1D6),
            };
            let temp = a
                .rotate_left(5)
                .wrapping_add(f)
                .wrapping_add(e)
                .wrapping_add(k)
                .wrapping_add(wi);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = temp;
        }

        h0 = h0.wrapping_add(a);
        h1 = h1.wrapping_add(b);
        h2 = h2.wrapping_add(c);
        h3 = h3.wrapping_add(d);
        h4 = h4.wrapping_add(e);
    }

    let mut digest = [0u8; 20];
    for (out, word) in digest
        .as_chunks_mut::<4>()
        .0
        .iter_mut()
        .zip([h0, h1, h2, h3, h4])
    {
        *out = word.to_be_bytes();
    }
    digest
}

fn base64_encode(input: &[u8]) -> String {
    let mut out = String::with_capacity(input.len().div_ceil(3) * 4);
    for chunk in input.chunks(3) {
        let b0 = usize::from(chunk[0]);
        let b1 = usize::from(*chunk.get(1).unwrap_or(&0));
        let b2 = usize::from(*chunk.get(2).unwrap_or(&0));
        let triple = (b0 << 16) | (b1 << 8) | b2;
        out.push(char::from(BASE64_TABLE[(triple >> 18) & 0x3F]));
        out.push(char::from(BASE64_TABLE[(triple >> 12) & 0x3F]));
        if chunk.len() > 1 {
            out.push(char::from(BASE64_TABLE[(triple >> 6) & 0x3F]));
        } else {
            out.push('=');
        }
        if chunk.len() > 2 {
            out.push(char::from(BASE64_TABLE[triple & 0x3F]));
        } else {
            out.push('=');
        }
    }
    out
}

#[cfg(test)]
#[allow(clippy::expect_used, clippy::panic, clippy::unwrap_used)]
mod tests {
    use std::io::Cursor;

    use super::*;

    fn masked_frame(fin: bool, opcode: u8, payload: &[u8], mask: [u8; 4]) -> Vec<u8> {
        let mut out = Vec::new();
        out.push(if fin { 0x80 | opcode } else { opcode });
        let len = payload.len();
        if len <= 125 {
            out.push(0x80 | (len as u8));
        } else if len <= usize::from(u16::MAX) {
            out.push(0x80 | 126);
            out.extend_from_slice(&(len as u16).to_be_bytes());
        } else {
            out.push(0x80 | 127);
            out.extend_from_slice(&(len as u64).to_be_bytes());
        }
        out.extend_from_slice(&mask);
        for (i, byte) in payload.iter().enumerate() {
            out.push(byte ^ mask[i & 3]);
        }
        out
    }

    fn block_on<T>(future: impl std::future::Future<Output = T>) -> T {
        tokio::runtime::Builder::new_current_thread()
            .build()
            .unwrap()
            .block_on(future)
    }

    #[test]
    fn rfc6455_accept_key_vector() {
        assert_eq!(
            accept_key("dGhlIHNhbXBsZSBub25jZQ=="),
            "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
        );
        assert_eq!(
            accept_key("  dGhlIHNhbXBsZSBub25jZQ==  "),
            "s3pPLMBiTxaQ9kYGzzhZRbK+xOo="
        );
    }

    #[test]
    fn encodes_server_frames() {
        assert_eq!(encode_text("oi"), vec![0x81, 0x02, b'o', b'i']);
        let medium = "a".repeat(200);
        let encoded = encode_text(&medium);
        assert_eq!(&encoded[..4], &[0x81, 126, 0, 200]);
        assert_eq!(&encoded[4..], medium.as_bytes());
        assert_eq!(encode_pong(&[1u8; 200]).len(), 2 + MAX_CONTROL_PAYLOAD);
        assert_eq!(encode_close(1000), vec![0x88, 0x02, 0x03, 0xE8]);
    }

    #[test]
    fn decodes_simple_and_medium_text_frames() {
        let long = "x".repeat(300);
        let mut bytes = masked_frame(true, OPCODE_TEXT, b"hello", [1, 2, 3, 4]);
        bytes.extend_from_slice(&masked_frame(
            true,
            OPCODE_TEXT,
            long.as_bytes(),
            [9, 8, 7, 6],
        ));
        block_on(async move {
            let mut reader = WsReader::new(Cursor::new(bytes), 1024);
            assert_eq!(reader.next().await, Ok(Some(WsEvent::Text("hello".into()))));
            assert_eq!(reader.next().await, Ok(Some(WsEvent::Text(long))));
            assert_eq!(reader.next().await, Ok(None));
        });
    }

    #[test]
    fn decodes_fragmented_text_with_interleaved_ping() {
        let mut bytes = Vec::new();
        bytes.extend_from_slice(&masked_frame(false, OPCODE_TEXT, b"ol", [1, 1, 1, 1]));
        bytes.extend_from_slice(&masked_frame(true, OPCODE_PING, b"hi", [2, 2, 2, 2]));
        bytes.extend_from_slice(&masked_frame(true, OPCODE_CONT, b"a!", [3, 3, 3, 3]));
        block_on(async move {
            let mut reader = WsReader::new(Cursor::new(bytes), 64);
            assert_eq!(reader.next().await, Ok(Some(WsEvent::Ping(b"hi".to_vec()))));
            assert_eq!(reader.next().await, Ok(Some(WsEvent::Text("ola!".into()))));
            assert_eq!(reader.next().await, Ok(None));
        });
    }

    #[test]
    fn rejects_protocol_violations_and_oversized_frames() {
        block_on(async {
            // Unmasked frame.
            let unmasked = vec![0x81, 0x02, b'o', b'i'];
            assert_eq!(
                WsReader::new(Cursor::new(unmasked), 64).next().await,
                Err(WsError::Protocol)
            );
            // Binary frame.
            let binary = masked_frame(true, 0x2, b"ab", [1, 2, 3, 4]);
            assert_eq!(
                WsReader::new(Cursor::new(binary), 64).next().await,
                Err(WsError::Protocol)
            );
            // Oversized frame rejected before allocation.
            let big = masked_frame(true, OPCODE_TEXT, &[b'a'; 100], [1, 2, 3, 4]);
            assert_eq!(
                WsReader::new(Cursor::new(big), 64).next().await,
                Err(WsError::TooLarge)
            );
            // Oversized continuation.
            let mut frag = masked_frame(false, OPCODE_TEXT, &[b'a'; 40], [1, 2, 3, 4]);
            frag.extend_from_slice(&masked_frame(true, OPCODE_CONT, &[b'b'; 30], [1, 2, 3, 4]));
            assert_eq!(
                WsReader::new(Cursor::new(frag), 64).next().await,
                Err(WsError::TooLarge)
            );
            // Invalid UTF-8.
            let bad_utf8 = masked_frame(true, OPCODE_TEXT, &[0xFF, 0xFE], [1, 2, 3, 4]);
            assert_eq!(
                WsReader::new(Cursor::new(bad_utf8), 64).next().await,
                Err(WsError::InvalidUtf8)
            );
        });
    }
}
