//! Minimal offline QR Code encoder (ISO/IEC 18004, byte mode, error correction L, v2..=v5).

const MAX_BYTES: usize = 106;

#[derive(Clone, Copy)]
struct VersionSpec {
    version: usize,
    size: usize,
    data_bytes: usize,
    ec_bytes: usize,
    capacity: usize,
    align: usize,
}

const VERSIONS: [VersionSpec; 4] = [
    VersionSpec {
        version: 2,
        size: 25,
        data_bytes: 34,
        ec_bytes: 10,
        capacity: 32,
        align: 18,
    },
    VersionSpec {
        version: 3,
        size: 29,
        data_bytes: 55,
        ec_bytes: 15,
        capacity: 53,
        align: 22,
    },
    VersionSpec {
        version: 4,
        size: 33,
        data_bytes: 80,
        ec_bytes: 20,
        capacity: 78,
        align: 26,
    },
    VersionSpec {
        version: 5,
        size: 37,
        data_bytes: 108,
        ec_bytes: 26,
        capacity: 106,
        align: 30,
    },
];

pub struct QrMatrix {
    pub size: usize,
    pub modules: Vec<u8>,
}

/// Encodes UTF-8 text (up to 106 bytes) into an ISO/IEC 18004 QR matrix.
pub fn encode(text: &str) -> Option<QrMatrix> {
    let bytes = text.as_bytes();
    if bytes.is_empty() || bytes.len() > MAX_BYTES {
        return None;
    }
    let spec = *VERSIONS.iter().find(|v| bytes.len() <= v.capacity)?;
    let data = build_data_codewords(bytes, spec.data_bytes);
    let ec = rs_encode(&data, spec.ec_bytes);
    let mut codewords = Vec::with_capacity(data.len() + ec.len());
    codewords.extend_from_slice(&data);
    codewords.extend_from_slice(&ec);

    let (base, reserved) = init_grid(spec);
    let filled = place_data(base, &reserved, spec.size, &codewords);

    let mut best_penalty = u32::MAX;
    let mut best_grid = Vec::new();
    for mask in 0u8..8 {
        let mut candidate = filled.clone();
        apply_mask(&mut candidate, &reserved, spec.size, mask);
        write_format_info(&mut candidate, spec.size, mask);
        let penalty = penalty_score(&candidate, spec.size);
        if penalty < best_penalty {
            best_penalty = penalty;
            best_grid = candidate;
        }
    }

    Some(QrMatrix {
        size: spec.size,
        modules: best_grid,
    })
}

fn build_data_codewords(bytes: &[u8], target_len: usize) -> Vec<u8> {
    let mut bits = Vec::with_capacity(target_len * 8);
    // Byte mode indicator (0100) + 8-bit character count (v1..=v9).
    push_bits(&mut bits, 0b0100, 4);
    push_bits(&mut bits, bytes.len() as u32, 8);
    for &b in bytes {
        push_bits(&mut bits, u32::from(b), 8);
    }
    let max_bits = target_len * 8;
    let terminator = max_bits.saturating_sub(bits.len()).min(4);
    push_bits(&mut bits, 0, terminator);
    while bits.len() % 8 != 0 {
        bits.push(0);
    }
    let mut out = Vec::with_capacity(target_len);
    for chunk in bits.as_chunks::<8>().0 {
        let mut byte = 0u8;
        for &bit in chunk {
            byte = (byte << 1) | bit;
        }
        out.push(byte);
    }
    let pads = [0xECu8, 0x11u8];
    let mut pad_idx = 0;
    while out.len() < target_len {
        out.push(pads[pad_idx & 1]);
        pad_idx += 1;
    }
    out
}

fn push_bits(out: &mut Vec<u8>, value: u32, count: usize) {
    for shift in (0..count).rev() {
        out.push(((value >> shift) & 1) as u8);
    }
}

fn gf_mul(mut a: u8, mut b: u8) -> u8 {
    let mut out = 0u8;
    for _ in 0..8 {
        if (b & 1) != 0 {
            out ^= a;
        }
        let carry = (a & 0x80) != 0;
        a <<= 1;
        if carry {
            a ^= 0x1D;
        }
        b >>= 1;
    }
    out
}

fn rs_generator(degree: usize) -> Vec<u8> {
    let mut poly = vec![1u8];
    let mut root = 1u8;
    for _ in 0..degree {
        let mut next = vec![0u8; poly.len() + 1];
        for (i, &coeff) in poly.iter().enumerate() {
            next[i] ^= coeff;
            next[i + 1] ^= gf_mul(coeff, root);
        }
        poly = next;
        root = gf_mul(root, 2);
    }
    poly
}

fn rs_encode(data: &[u8], ec_len: usize) -> Vec<u8> {
    let poly = rs_generator(ec_len);
    let mut rem = vec![0u8; ec_len];
    for &byte in data {
        let factor = byte ^ rem[0];
        rem.rotate_left(1);
        rem[ec_len - 1] = 0;
        if factor != 0 {
            for (slot, &coeff) in rem.iter_mut().zip(poly.iter().skip(1)) {
                *slot ^= gf_mul(coeff, factor);
            }
        }
    }
    rem
}

fn init_grid(spec: VersionSpec) -> (Vec<u8>, Vec<bool>) {
    let size = spec.size;
    let mut grid = vec![0u8; size * size];
    let mut reserved = vec![false; size * size];

    for (ox, oy) in [(0usize, 0usize), (size - 7, 0), (0, size - 7)] {
        draw_finder(&mut grid, &mut reserved, size, ox, oy);
    }
    draw_alignment(&mut grid, &mut reserved, size, spec.align, spec.align);

    // Timing patterns.
    for i in 8..(size - 8) {
        let dark = u8::from(i.is_multiple_of(2));
        set_reserved(&mut grid, &mut reserved, size, i, 6, dark);
        set_reserved(&mut grid, &mut reserved, size, 6, i, dark);
    }

    // Dark module.
    set_reserved(&mut grid, &mut reserved, size, 8, 4 * spec.version + 9, 1);

    // Reserve format information areas (filled later per mask).
    for i in 0..9 {
        if i != 6 {
            mark_reserved(&mut reserved, size, 8, i);
            mark_reserved(&mut reserved, size, i, 8);
        }
    }
    for i in 0..8 {
        mark_reserved(&mut reserved, size, size - 1 - i, 8);
        if i < 7 {
            mark_reserved(&mut reserved, size, 8, size - 1 - i);
        }
    }

    (grid, reserved)
}

fn draw_finder(grid: &mut [u8], reserved: &mut [bool], size: usize, ox: usize, oy: usize) {
    for dy in -1isize..=7 {
        for dx in -1isize..=7 {
            let x = ox as isize + dx;
            let y = oy as isize + dy;
            if x < 0 || y < 0 || x >= size as isize || y >= size as isize {
                continue;
            }
            let dark = if (0..=6).contains(&dx) && (0..=6).contains(&dy) {
                let outer = dx == 0 || dx == 6 || dy == 0 || dy == 6;
                let inner = (2..=4).contains(&dx) && (2..=4).contains(&dy);
                u8::from(outer || inner)
            } else {
                0
            };
            set_reserved(grid, reserved, size, x as usize, y as usize, dark);
        }
    }
}

fn draw_alignment(grid: &mut [u8], reserved: &mut [bool], size: usize, cx: usize, cy: usize) {
    for dy in -2isize..=2 {
        for dx in -2isize..=2 {
            let x = (cx as isize + dx) as usize;
            let y = (cy as isize + dy) as usize;
            let dist = dx.abs().max(dy.abs());
            let dark = u8::from(dist == 2 || dist == 0);
            set_reserved(grid, reserved, size, x, y, dark);
        }
    }
}

fn set_reserved(grid: &mut [u8], reserved: &mut [bool], size: usize, x: usize, y: usize, val: u8) {
    let idx = y * size + x;
    grid[idx] = val;
    reserved[idx] = true;
}

fn mark_reserved(reserved: &mut [bool], size: usize, x: usize, y: usize) {
    reserved[y * size + x] = true;
}

fn place_data(mut grid: Vec<u8>, reserved: &[bool], size: usize, codewords: &[u8]) -> Vec<u8> {
    let total_bits = codewords.len() * 8;
    let mut bit_idx = 0usize;
    let mut upward = true;
    let mut col = size as isize - 1;
    while col > 0 {
        if col == 6 {
            col -= 1;
        }
        for step in 0..size {
            let row = if upward { size - 1 - step } else { step };
            for offset in 0..2 {
                let x = (col - offset as isize) as usize;
                let idx = row * size + x;
                if reserved[idx] {
                    continue;
                }
                let bit = if bit_idx < total_bits {
                    let byte = codewords[bit_idx / 8];
                    (byte >> (7 - (bit_idx % 8))) & 1
                } else {
                    0
                };
                grid[idx] = bit;
                bit_idx += 1;
            }
        }
        upward = !upward;
        col -= 2;
    }
    grid
}

fn apply_mask(grid: &mut [u8], reserved: &[bool], size: usize, mask: u8) {
    for y in 0..size {
        for x in 0..size {
            let idx = y * size + x;
            if reserved[idx] {
                continue;
            }
            let flip = match mask {
                0 => (x + y).is_multiple_of(2),
                1 => y.is_multiple_of(2),
                2 => x.is_multiple_of(3),
                3 => (x + y).is_multiple_of(3),
                4 => (y / 2 + x / 3).is_multiple_of(2),
                5 => ((x * y) % 2) + ((x * y) % 3) == 0,
                6 => (((x * y) % 2) + ((x * y) % 3)).is_multiple_of(2),
                _ => (((x + y) % 2) + ((x * y) % 3)).is_multiple_of(2),
            };
            if flip {
                grid[idx] ^= 1;
            }
        }
    }
}

fn format_info_bits(mask: u8) -> u16 {
    // Error correction level L = 0b01.
    let data = (0b01u16 << 3) | u16::from(mask & 0x07);
    let mut rem = data << 10;
    for shift in (10..=14).rev() {
        if ((rem >> shift) & 1) != 0 {
            rem ^= 0x537 << (shift - 10);
        }
    }
    ((data << 10) | rem) ^ 0x5412
}

fn write_format_info(grid: &mut [u8], size: usize, mask: u8) {
    let bits = format_info_bits(mask);
    let bit = |pos: usize| -> u8 { ((bits >> pos) & 1) as u8 };

    // Copy 1 around top-left finder (bit 0 at (8,0), bit 14 at (0,8)).
    for i in 0..=5 {
        grid[i * size + 8] = bit(i);
    }
    grid[7 * size + 8] = bit(6);
    grid[8 * size + 8] = bit(7);
    grid[8 * size + 7] = bit(8);
    for i in 0..=5 {
        grid[8 * size + (5 - i)] = bit(9 + i);
    }

    // Copy 2 split across top-right and bottom-left finders.
    for i in 0..8 {
        grid[8 * size + (size - 1 - i)] = bit(i);
    }
    for i in 0..7 {
        grid[(size - 7 + i) * size + 8] = bit(8 + i);
    }
}

fn penalty_score(grid: &[u8], size: usize) -> u32 {
    let mut score = 0u32;

    // N1: runs of 5+ identical modules in rows and columns.
    for row in 0..size {
        score += line_run_penalty((0..size).map(|col| grid[row * size + col]));
    }
    for col in 0..size {
        score += line_run_penalty((0..size).map(|row| grid[row * size + col]));
    }

    // N2: 2x2 blocks of identical color.
    for y in 0..(size - 1) {
        for x in 0..(size - 1) {
            let v = grid[y * size + x];
            if grid[y * size + x + 1] == v
                && grid[(y + 1) * size + x] == v
                && grid[(y + 1) * size + x + 1] == v
            {
                score += 3;
            }
        }
    }

    // N3: finder-like patterns in rows and columns.
    const P1: [u8; 11] = [1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0];
    const P2: [u8; 11] = [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1];
    let mut line = vec![0u8; size];
    for row in 0..size {
        line.copy_from_slice(&grid[row * size..(row + 1) * size]);
        for win in line.windows(11) {
            if win == P1 || win == P2 {
                score += 40;
            }
        }
    }
    for col in 0..size {
        for (row, slot) in line.iter_mut().enumerate() {
            *slot = grid[row * size + col];
        }
        for win in line.windows(11) {
            if win == P1 || win == P2 {
                score += 40;
            }
        }
    }

    // N4: dark module ratio deviation from 50%.
    let dark = grid.iter().filter(|&&v| v == 1).count() as i32;
    let total = (size * size) as i32;
    let percent = (dark * 100) / total;
    let prev = (percent / 5) * 5;
    let next = prev + 5;
    let dist = (prev - 50).abs().min((next - 50).abs()) / 5;
    score + (dist as u32) * 10
}

fn line_run_penalty(iter: impl Iterator<Item = u8>) -> u32 {
    let mut score = 0u32;
    let mut prev = u8::MAX;
    let mut run = 0u32;
    for v in iter {
        if v == prev {
            run += 1;
        } else {
            if run >= 5 {
                score += 3 + (run - 5);
            }
            prev = v;
            run = 1;
        }
    }
    if run >= 5 {
        score += 3 + (run - 5);
    }
    score
}
