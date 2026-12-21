use oxipng::{BitDepth, ColorType, Deflaters, Options, RawImage, StripChunks};
use std::num::NonZeroU8;
use std::time::Duration;

#[derive(Clone)]
pub struct EncodeSettings {
    pub level: u8,
    pub compression: u8,
    pub zopfli_limit: usize,
    pub zopfli_iterations: u8,
    pub timeout: Option<Duration>,
}

impl EncodeSettings {
    pub fn options(&self, pixel_bytes: usize) -> Options {
        let mut options = Options::from_preset(self.level.min(6));
        options.optimize_alpha = true;
        options.strip = StripChunks::Safe;
        options.fast_evaluation = self.level <= 2;
        options.timeout = self.timeout;
        options.deflate = if self.zopfli_limit > 0 && pixel_bytes <= self.zopfli_limit {
            Deflaters::Zopfli { iterations: NonZeroU8::new(self.zopfli_iterations.max(1)).unwrap() }
        } else {
            Deflaters::Libdeflater { compression: self.compression.clamp(1, 12) }
        };
        options
    }
}

pub struct Decoded {
    pub width: u32,
    pub height: u32,
    pub rgba: Vec<u16>,
}

pub fn decode(data: &[u8]) -> Option<Decoded> {
    let mut decoder = png::Decoder::new(data);
    decoder.set_transformations(png::Transformations::EXPAND);
    let mut reader = decoder.read_info().ok()?;
    let mut buffer = vec![0u8; reader.output_buffer_size()];
    let info = reader.next_frame(&mut buffer).ok()?;
    let width = info.width;
    let height = info.height;
    let channels = match info.color_type {
        png::ColorType::Grayscale => 1,
        png::ColorType::GrayscaleAlpha => 2,
        png::ColorType::Rgb => 3,
        png::ColorType::Rgba => 4,
        png::ColorType::Indexed => return None,
    };
    let sixteen = info.bit_depth == png::BitDepth::Sixteen;
    let stride = info.line_size;
    let mut rgba = Vec::with_capacity(width as usize * height as usize * 4);
    for row in 0..height as usize {
        let line = &buffer[row * stride..row * stride + stride];
        for column in 0..width as usize {
            let mut sample = [0u16; 4];
            for channel in 0..channels {
                let index = column * channels + channel;
                sample[channel] = if sixteen {
                    u16::from_be_bytes([line[index * 2], line[index * 2 + 1]])
                } else {
                    let value = line[index] as u16;
                    value << 8 | value
                };
            }
            let pixel = match channels {
                1 => [sample[0], sample[0], sample[0], 0xFFFF],
                2 => [sample[0], sample[0], sample[0], sample[1]],
                3 => [sample[0], sample[1], sample[2], 0xFFFF],
                _ => sample,
            };
            rgba.extend_from_slice(&pixel);
        }
    }
    Some(Decoded { width, height, rgba })
}

/// RGBA pixels with 8 bits per channel. Most game textures are 8-bit, and keeping them as bytes
/// takes a quarter of the memory of `Decoded` and decodes faster.
pub struct Decoded8 {
    pub width: u32,
    pub height: u32,
    pub rgba: Vec<u8>,
}

/// Reads the bit depth from the PNG header without decoding the image.
pub fn is_sixteen_bit(data: &[u8]) -> bool {
    data.len() > 24 && &data[12..16] == b"IHDR" && data[24] == 16
}

/// Decodes any PNG into 8-bit RGBA, expanding palettes, gray and low bit depths and dropping 16-bit precision.
pub fn decode8(data: &[u8]) -> Option<Decoded8> {
    let mut decoder = png::Decoder::new(data);
    decoder.set_transformations(png::Transformations::normalize_to_color8());
    let mut reader = decoder.read_info().ok()?;
    let mut buffer = vec![0u8; reader.output_buffer_size()];
    let info = reader.next_frame(&mut buffer).ok()?;
    let width = info.width;
    let height = info.height;
    let pixels = width as usize * height as usize;
    let stride = info.line_size;
    let channels = match info.color_type {
        png::ColorType::Grayscale => 1,
        png::ColorType::GrayscaleAlpha => 2,
        png::ColorType::Rgb => 3,
        png::ColorType::Rgba => 4,
        png::ColorType::Indexed => return None,
    };
    if channels == 4 && stride == width as usize * 4 {
        buffer.truncate(pixels * 4);
        return Some(Decoded8 { width, height, rgba: buffer });
    }
    let mut rgba = Vec::with_capacity(pixels * 4);
    for row in 0..height as usize {
        let line = &buffer[row * stride..row * stride + width as usize * channels];
        match channels {
            1 => line.iter().for_each(|&g| rgba.extend_from_slice(&[g, g, g, 255])),
            2 => line.chunks_exact(2).for_each(|p| rgba.extend_from_slice(&[p[0], p[0], p[0], p[1]])),
            3 => line.chunks_exact(3).for_each(|p| rgba.extend_from_slice(&[p[0], p[1], p[2], 255])),
            _ => rgba.extend_from_slice(line),
        }
    }
    Some(Decoded8 { width, height, rgba })
}

/// True when both images show the same pixels, ignoring the color of fully transparent ones.
pub fn same_visible8(a: &Decoded8, b: &Decoded8) -> bool {
    if a.width != b.width || a.height != b.height || a.rgba.len() != b.rgba.len() {
        return false;
    }
    a.rgba.chunks_exact(4).zip(b.rgba.chunks_exact(4)).all(|(x, y)| x[3] == y[3] && (x[3] == 0 || x[..3] == y[..3]))
}

pub fn same_visible(a: &Decoded, b: &Decoded) -> bool {
    if a.width != b.width || a.height != b.height || a.rgba.len() != b.rgba.len() {
        return false;
    }
    a.rgba.chunks_exact(4).zip(b.rgba.chunks_exact(4)).all(|(x, y)| x[3] == y[3] && (x[3] == 0 || x[..3] == y[..3]))
}

pub fn optimize_png(original: &[u8], settings: &EncodeSettings) -> Result<Option<Vec<u8>>, String> {
    if !is_sixteen_bit(original) {
        let before = decode8(original).ok_or_else(|| "could not decode".to_string())?;
        let pixel_bytes = before.width as usize * before.height as usize * 4;
        let optimized = oxipng::optimize_from_memory(original, &settings.options(pixel_bytes)).map_err(|e| e.to_string())?;
        if optimized.len() >= original.len() {
            return Ok(None);
        }
        if is_sixteen_bit(&optimized) {
            return Err("optimized file changed the bit depth".into());
        }
        let after = decode8(&optimized).ok_or_else(|| "optimized file does not decode".to_string())?;
        if !same_visible8(&before, &after) {
            return Err("optimized file changed visible pixels".into());
        }
        return Ok(Some(optimized));
    }
    let before = decode(original).ok_or_else(|| "could not decode".to_string())?;
    let pixel_bytes = before.width as usize * before.height as usize * 4;
    let optimized = oxipng::optimize_from_memory(original, &settings.options(pixel_bytes)).map_err(|e| e.to_string())?;
    if optimized.len() >= original.len() {
        return Ok(None);
    }
    let after = decode(&optimized).ok_or_else(|| "optimized file does not decode".to_string())?;
    if !same_visible(&before, &after) {
        return Err("optimized file changed visible pixels".into());
    }
    Ok(Some(optimized))
}

pub fn encode_raw(width: u32, height: u32, channels: u8, data: Vec<u8>, settings: &EncodeSettings) -> Result<Vec<u8>, String> {
    let color = match channels {
        1 => ColorType::Grayscale { transparent_shade: None },
        2 => ColorType::GrayscaleAlpha,
        3 => ColorType::RGB { transparent_color: None },
        4 => ColorType::RGBA,
        _ => return Err(format!("unsupported channel count {channels}")),
    };
    let expected = width as usize * height as usize * channels as usize;
    if data.len() != expected {
        return Err(format!("expected {expected} bytes of pixels, got {}", data.len()));
    }
    let raw = RawImage::new(width, height, color, BitDepth::Eight, data).map_err(|e| e.to_string())?;
    raw.create_optimized_png(&settings.options(width as usize * height as usize * 4)).map_err(|e| e.to_string())
}
