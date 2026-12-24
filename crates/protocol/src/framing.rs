use std::fmt;

use serde::Serialize;

const HEADER: usize = 4;

#[derive(Debug)]
pub enum FrameError {
    /// Empty, or larger than the limit agreed for this direction.
    InvalidLength(usize),
    Encoding(serde_json::Error),
}

impl fmt::Display for FrameError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::InvalidLength(length) => write!(f, "invalid frame length: {length}"),
            Self::Encoding(error) => write!(f, "could not encode message: {error}"),
        }
    }
}

impl std::error::Error for FrameError {}

/// Serializes a message as a big-endian `u32` length followed by JSON.
pub fn encode_frame<T: Serialize>(message: &T) -> Result<Vec<u8>, FrameError> {
    let mut frame = vec![0; HEADER];
    serde_json::to_writer(&mut frame, message).map_err(FrameError::Encoding)?;
    let length = frame.len() - HEADER;
    let header = u32::try_from(length).map_err(|_| FrameError::InvalidLength(length))?;
    frame[..HEADER].copy_from_slice(&header.to_be_bytes());
    Ok(frame)
}

/// Rebuilds frames from arbitrary chunks of a TCP stream. Does no I/O, so the async server
/// and the blocking client share it.
#[derive(Debug)]
pub struct FrameDecoder {
    buffer: Vec<u8>,
    max_payload: usize,
}

impl FrameDecoder {
    #[must_use]
    pub const fn new(max_payload: usize) -> Self {
        Self {
            buffer: Vec::new(),
            max_payload,
        }
    }

    pub fn push(&mut self, chunk: &[u8]) {
        self.buffer.extend_from_slice(chunk);
    }

    /// Next complete payload. An error is final: the stream can no longer be trusted.
    pub fn next_frame(&mut self) -> Result<Option<Vec<u8>>, FrameError> {
        let Some(header) = self.buffer.first_chunk::<HEADER>() else {
            return Ok(None);
        };
        let length = u32::from_be_bytes(*header) as usize;
        // Checked before waiting for the body, so a lying header cannot make us buffer it.
        if length == 0 || length > self.max_payload {
            return Err(FrameError::InvalidLength(length));
        }
        if self.buffer.len() < HEADER + length {
            return Ok(None);
        }
        let payload = self.buffer[HEADER..HEADER + length].to_vec();
        self.buffer.drain(..HEADER + length);
        Ok(Some(payload))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn survives_any_chunking() {
        let mut stream = encode_frame(&"primeira").unwrap();
        stream.extend(encode_frame(&"segunda").unwrap());
        for size in 1..=stream.len() {
            let mut decoder = FrameDecoder::new(64);
            let mut frames = Vec::new();
            for chunk in stream.chunks(size) {
                decoder.push(chunk);
                while let Some(frame) = decoder.next_frame().unwrap() {
                    frames.push(String::from_utf8(frame).unwrap());
                }
            }
            assert_eq!(frames, ["\"primeira\"", "\"segunda\""], "chunks of {size}");
        }
    }

    #[test]
    fn rejects_bad_lengths_from_the_header_alone() {
        for length in [0u32, 65, u32::MAX] {
            let mut decoder = FrameDecoder::new(64);
            decoder.push(&length.to_be_bytes());
            assert!(matches!(
                decoder.next_frame(),
                Err(FrameError::InvalidLength(_))
            ));
        }
    }
}
