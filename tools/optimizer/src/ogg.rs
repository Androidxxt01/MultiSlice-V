use optivorbis::{OggToOgg, Remuxer, VorbisCommentFieldsAction, VorbisOptimizerSettings, VorbisVendorStringAction};
use optivorbis::remuxer::ogg_to_ogg::Settings;
use std::io::Cursor;

pub fn is_vorbis(data: &[u8]) -> bool {
    data.len() > 64 && &data[..4] == b"OggS" && data[..64].windows(7).any(|w| w == b"\x01vorbis")
}

pub fn optimize(data: &[u8]) -> Result<Option<Vec<u8>>, String> {
    if !is_vorbis(data) {
        return Ok(None);
    }
    let mut container = Settings::default();
    container.randomize_stream_serials = false;
    let mut stream = VorbisOptimizerSettings::default();
    stream.comment_fields_action = VorbisCommentFieldsAction::Delete;
    stream.vendor_string_action = VorbisVendorStringAction::Copy;
    let mut output = Vec::with_capacity(data.len());
    OggToOgg::new(container, stream).remux(Cursor::new(data), &mut output).map_err(|e| e.to_string())?;
    Ok((output.len() < data.len() && keeps_length(data, &output)).then_some(output))
}

struct Page<'a> {
    granule: i64,
    segments: &'a [u8],
    body: &'a [u8],
}

fn pages(data: &[u8]) -> Option<Vec<Page<'_>>> {
    let mut result = Vec::new();
    let mut at = 0;
    while at + 27 <= data.len() {
        if &data[at..at + 4] != b"OggS" {
            return None;
        }
        let granule = i64::from_le_bytes(data[at + 6..at + 14].try_into().ok()?);
        let count = data[at + 26] as usize;
        let segments = data.get(at + 27..at + 27 + count)?;
        let size: usize = segments.iter().map(|&s| s as usize).sum();
        let start = at + 27 + count;
        result.push(Page { granule, segments, body: data.get(start..start + size)? });
        at = start + size;
    }
    Some(result)
}

fn bits(data: &[u8], end: usize, count: usize) -> Option<u32> {
    let start = end.checked_sub(count)?;
    let mut value = 0;
    for index in 0..count {
        let bit = start + index;
        value |= ((data[bit / 8] >> (bit % 8)) as u32 & 1) << index;
    }
    Some(value)
}

fn mode_flags(setup: &[u8]) -> Option<Vec<bool>> {
    let last = setup.iter().rposition(|&b| b != 0)?;
    let framing = last * 8 + 7 - setup[last].leading_zeros() as usize;
    let mut end = framing;
    let mut flags = Vec::new();
    let mut found = None;
    while flags.len() < 64 {
        let mapping = bits(setup, end, 8)?;
        let zeros = bits(setup, end - 8, 32)?;
        if mapping >= 64 || zeros != 0 {
            break;
        }
        flags.push(bits(setup, end - 40, 1)? == 1);
        end -= 41;
        if bits(setup, end, 6)? as usize + 1 == flags.len() {
            found = Some(flags.len());
        }
    }
    flags.truncate(found?);
    flags.reverse();
    Some(flags)
}

#[derive(PartialEq)]
struct Timeline {
    length: i64,
    lead: i64,
    steady: bool,
    packets: usize,
}

fn timeline(data: &[u8]) -> Option<Timeline> {
    let mut packet = Vec::new();
    let mut packets = 0usize;
    let mut sizes = (0i64, 0i64);
    let mut modes = Vec::new();
    let mut previous = 0i64;
    let mut total = 0i64;
    let mut lead = None;
    let mut length = 0;
    let mut steady = true;
    let mut drift = 0;
    for page in pages(data)? {
        let mut at = 0;
        for &segment in page.segments {
            packet.extend_from_slice(&page.body[at..at + segment as usize]);
            at += segment as usize;
            if segment == 255 {
                continue;
            }
            match packets {
                0 => {
                    let exponents = *packet.get(28)?;
                    sizes = (1 << (exponents & 15), 1 << (exponents >> 4));
                }
                1 => {}
                2 => modes = mode_flags(&packet)?,
                _ => {
                    let first = *packet.first()?;
                    let width = usize::BITS - (modes.len() - 1).leading_zeros();
                    let mode = (first >> 1) as usize & ((1 << width) - 1);
                    let size = if *modes.get(mode)? { sizes.1 } else { sizes.0 };
                    if previous > 0 {
                        total += (previous + size) / 4;
                    }
                    previous = size;
                }
            }
            packets += 1;
            packet.clear();
        }
        if packets > 3 && page.granule >= 0 {
            length = page.granule;
            steady = drift == 0;
            drift = page.granule - total;
            lead.get_or_insert(drift);
        }
    }
    Some(Timeline { length, lead: lead?, steady: steady && drift <= 0, packets })
}

fn keeps_length(before: &[u8], after: &[u8]) -> bool {
    match (timeline(before), timeline(after)) {
        (Some(a), Some(b)) => a.lead == 0 && a.steady && a == b,
        _ => false,
    }
}
