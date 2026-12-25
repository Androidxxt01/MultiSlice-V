use crate::{detail, image};
use ctt_astcenc::bindings::{astcenc_image, astcenc_type_ASTCENC_TYPE_U8};
use ctt_astcenc::{config_init, Context, Flags, Preset, Profile, Swizzle};
use rayon::prelude::*;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::ffi::c_void;
use std::fs;
use std::path::Path;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;
use std::time::Instant;

const TILE: usize = 32;
const TILE_MARGIN: f64 = 8.0;
const PERFECT: f64 = 999.0;
const PREMULTIPLIED: &[u8; 16] = b"premultiplied\0\0\0";
const SAMPLE_HARD: usize = 16;
const SAMPLE_SPREAD: usize = 48;
const STRIP_PIXELS: usize = 1 << 17;
const LADDER: [(u32, u32); 12] = [(4, 4), (5, 4), (5, 5), (6, 5), (6, 6), (8, 5), (8, 6), (8, 8), (10, 8), (10, 10), (12, 10), (12, 12)];

#[derive(Deserialize)]
pub struct Request {
    #[serde(default = "default_min_psnr")]
    pub min_psnr: f64,
    #[serde(default = "default_max_loss")]
    pub max_loss: f64,
    pub tasks: Vec<Task>,
}

#[derive(Deserialize, Clone)]
pub struct Task {
    pub path: String,
    pub output: String,
    pub blocksize: String,
    #[serde(default = "default_quality")]
    pub quality: String,
    #[serde(default = "default_profile")]
    pub profile: String,
    #[serde(default)]
    pub premultiply: bool,
    #[serde(default)]
    pub adaptive: bool,
    #[serde(default)]
    pub hash: String,
}

fn default_min_psnr() -> f64 {
    38.0
}

fn default_max_loss() -> f64 {
    0.5
}

fn default_quality() -> String {
    "medium".into()
}

fn default_profile() -> String {
    "cl".into()
}

#[derive(Serialize, Default)]
pub struct Outcome {
    pub path: String,
    pub blocksize: String,
    pub psnr: Option<f64>,
    pub reason: String,
    pub before: u64,
    pub after: u64,
    pub error: Option<String>,
}

#[derive(Clone, Copy, PartialEq, Eq, Hash)]
struct Codec {
    srgb: bool,
    quality: u32,
    block: (u32, u32),
}

struct Contexts {
    idle: Mutex<HashMap<Codec, Vec<Context>>>,
}

impl Contexts {
    fn with<T>(&self, codec: Codec, action: impl FnOnce(&mut Context) -> Result<T, String>) -> Result<T, String> {
        let found = self.idle.lock().unwrap().get_mut(&codec).and_then(|list| list.pop());
        let mut context = match found {
            Some(context) => context,
            None => {
                let profile = if codec.srgb { Profile::LdrSrgb } else { Profile::Ldr };
                let quality = Preset::Custom(f32::from_bits(codec.quality));
                let config = config_init(profile, codec.block.0, codec.block.1, 1, quality, Flags::SELF_DECOMPRESS_ONLY).map_err(|e| e.to_string())?;
                Context::new(&config).map_err(|e| e.to_string())?
            }
        };
        let result = action(&mut context)?;
        self.idle.lock().unwrap().entry(codec).or_default().push(context);
        Ok(result)
    }

    fn trim(&self, keep: usize) {
        for list in self.idle.lock().unwrap().values_mut() {
            list.truncate(keep);
        }
    }
}

struct Source {
    width: usize,
    height: usize,
    pixels: Vec<u8>,
    premultiplied: bool,
}

fn quality_of(name: &str) -> Option<f32> {
    match name.trim_start_matches('-') {
        "fastest" => Some(0.0),
        "fast" => Some(10.0),
        "medium" => Some(60.0),
        "thorough" => Some(98.0),
        "verythorough" => Some(99.0),
        "exhaustive" => Some(100.0),
        other => other.parse().ok(),
    }
}

fn block_of(name: &str) -> Option<(u32, u32)> {
    let (x, y) = name.split_once('x')?;
    let block = (x.parse().ok()?, y.parse().ok()?);
    let known = LADDER.contains(&block) || block == (10, 5) || block == (10, 6);
    known.then_some(block)
}

fn premultiply(data: &mut [u8]) {
    data.par_chunks_exact_mut(4).for_each(|p| {
        let alpha = p[3] as u32;
        for c in 0..3 {
            p[c] = ((p[c] as u32 * alpha + 127) / 255) as u8;
        }
    });
}

fn unpremultiply(data: &mut [u8]) {
    data.par_chunks_exact_mut(4).filter(|p| p[3] > 0).for_each(|p| {
        let alpha = p[3] as u32;
        for c in 0..3 {
            p[c] = ((p[c] as u32 * 255 + alpha / 2) / alpha).min(255) as u8;
        }
    });
}

struct Tiles {
    error: Vec<f64>,
    count: Vec<u32>,
}

impl Tiles {
    fn new(width: usize, height: usize) -> Self {
        let size = width.div_ceil(TILE) * height.div_ceil(TILE);
        Tiles { error: vec![0.0; size], count: vec![0; size] }
    }

    fn score(&self) -> f64 {
        let count: u64 = self.count.iter().map(|&c| c as u64).sum();
        if count == 0 {
            return PERFECT;
        }
        let overall = psnr(self.error.iter().sum::<f64>() / count as f64);
        let worst = self.error.iter().zip(&self.count).filter(|(_, &c)| c as usize >= TILE * TILE / 8).map(|(e, &c)| e / c as f64).fold(-1.0, f64::max);
        if worst < 0.0 {
            return overall;
        }
        overall.min(psnr(worst) + TILE_MARGIN).min(PERFECT)
    }
}

fn psnr(error: f64) -> f64 {
    if error <= 0.0 {
        PERFECT
    } else {
        10.0 * (255.0 * 255.0 / error).log10()
    }
}

fn pixel_error(a: &[u8], b: &[u8], premultiplied: bool) -> f32 {
    if premultiplied {
        return a.iter().zip(b).map(|(&x, &y)| (x as f32 - y as f32).powi(2)).sum::<f32>() * 0.25;
    }
    let fa = a[3] as f32 * (1.0 / 255.0);
    let fb = b[3] as f32 * (1.0 / 255.0);
    let mut total = (a[3] as f32 - b[3] as f32).powi(2);
    for c in 0..3 {
        total += (a[c] as f32 * fa - b[c] as f32 * fb).powi(2);
    }
    total * 0.25
}

struct Region {
    x: usize,
    y: usize,
    width: usize,
    height: usize,
}

struct Encoder<'a> {
    source: &'a Source,
    contexts: &'a Contexts,
    srgb: bool,
    quality: f32,
}

impl Encoder<'_> {
    fn encode_region(&self, block: (u32, u32), region: &Region, decoded: Option<&mut Vec<u8>>) -> Result<Vec<u8>, String> {
        let (bx, by) = (block.0 as usize, block.1 as usize);
        let source = self.source;
        let mut pixels = vec![0u8; region.width * region.height * 4];
        for row in 0..region.height {
            let from = ((region.y + row) * source.width + region.x) * 4;
            pixels[row * region.width * 4..(row + 1) * region.width * 4].copy_from_slice(&source.pixels[from..from + region.width * 4]);
        }
        let codec = Codec { srgb: self.srgb, quality: self.quality.to_bits(), block };
        let mut output = vec![0u8; region.width.div_ceil(bx) * region.height.div_ceil(by) * 16];
        self.contexts.with(codec, |context| {
            let mut plane = pixels.as_mut_ptr() as *mut c_void;
            let mut input = describe(region, &mut plane);
            context.compress(&mut input, Swizzle::IDENTITY, &mut output).map_err(|e| e.to_string())?;
            context.compress_reset().map_err(|e| e.to_string())?;
            if let Some(decoded) = decoded {
                decoded.resize(region.width * region.height * 4, 0);
                let mut plane = decoded.as_mut_ptr() as *mut c_void;
                let mut target = describe(region, &mut plane);
                context.decompress(&output, &mut target, Swizzle::IDENTITY).map_err(|e| e.to_string())?;
                context.decompress_reset().map_err(|e| e.to_string())?;
            }
            Ok(())
        })?;
        Ok(output)
    }

    fn encode(&self, block: (u32, u32), measure: bool) -> Result<(Vec<u8>, Option<f64>), String> {
        let (width, height) = (self.source.width, self.source.height);
        let by = block.1 as usize;
        let rows = (STRIP_PIXELS / (width * by)).max(1) * by;
        let strips: Vec<Region> = (0..height).step_by(rows).map(|y| Region { x: 0, y, width, height: rows.min(height - y) }).collect();
        let parts: Vec<Result<(Vec<u8>, Vec<(usize, f64, u32)>), String>> = strips
            .par_iter()
            .map(|region| {
                if !measure {
                    return Ok((self.encode_region(block, region, None)?, Vec::new()));
                }
                let mut decoded = Vec::new();
                let data = self.encode_region(block, region, Some(&mut decoded))?;
                Ok((data, self.compare(region, &decoded)))
            })
            .collect();
        let mut output = Vec::with_capacity(width.div_ceil(block.0 as usize) * height.div_ceil(by) * 16);
        let mut tiles = Tiles::new(width, height);
        for part in parts {
            let (data, errors) = part?;
            output.extend_from_slice(&data);
            for (index, error, count) in errors {
                tiles.error[index] += error;
                tiles.count[index] += count;
            }
        }
        let score = measure.then(|| tiles.score());
        Ok((output, score))
    }

    fn decode(&self, block: (u32, u32), blocks: &[u8]) -> Result<Vec<u8>, String> {
        let source = self.source;
        let mut decoded = vec![0u8; source.pixels.len()];
        let region = Region { x: 0, y: 0, width: source.width, height: source.height };
        self.contexts.with(Codec { srgb: self.srgb, quality: self.quality.to_bits(), block }, |context| {
            let mut plane = decoded.as_mut_ptr() as *mut c_void;
            let mut target = describe(&region, &mut plane);
            context.decompress(blocks, &mut target, Swizzle::IDENTITY).map_err(|e| e.to_string())?;
            context.decompress_reset().map_err(|e| e.to_string())?;
            Ok(())
        })?;
        Ok(decoded)
    }

    fn compare(&self, region: &Region, decoded: &[u8]) -> Vec<(usize, f64, u32)> {
        let source = self.source;
        let columns = source.width.div_ceil(TILE);
        let first = region.y / TILE;
        let last = (region.y + region.height - 1) / TILE;
        let mut error = vec![0.0f64; columns * (last - first + 1)];
        let mut count = vec![0u32; error.len()];
        for row in 0..region.height {
            let line = (region.y + row) * source.width + region.x;
            let expected = &source.pixels[line * 4..(line + region.width) * 4];
            let actual = &decoded[row * region.width * 4..(row + 1) * region.width * 4];
            let base = ((region.y + row) / TILE - first) * columns;
            for (chunk, (a, b)) in expected.chunks(TILE * 4).zip(actual.chunks(TILE * 4)).enumerate() {
                let mut total = 0.0f32;
                let mut visible = 0u32;
                for (p, q) in a.chunks_exact(4).zip(b.chunks_exact(4)) {
                    if p[3] | q[3] != 0 {
                        total += pixel_error(p, q, source.premultiplied);
                        visible += 1;
                    }
                }
                error[base + chunk] += total as f64;
                count[base + chunk] += visible;
            }
        }
        (0..error.len()).filter(|&i| count[i] > 0).map(|i| (first * columns + i, error[i], count[i])).collect()
    }

    fn tile_region(&self, block: (u32, u32), tile: usize, columns: usize) -> Region {
        let (bx, by) = (block.0 as usize, block.1 as usize);
        let left = tile % columns * TILE;
        let top = tile / columns * TILE;
        let x = left / bx * bx;
        let y = top / by * by;
        let right = ((left + TILE).min(self.source.width).div_ceil(bx) * bx).min(self.source.width);
        let bottom = ((top + TILE).min(self.source.height).div_ceil(by) * by).min(self.source.height);
        Region { x, y, width: right - x, height: bottom - y }
    }

    fn test_tile(&self, block: (u32, u32), tile: usize, columns: usize) -> Result<(f64, u32), String> {
        let region = self.tile_region(block, tile, columns);
        let mut decoded = Vec::new();
        self.encode_region(block, &region, Some(&mut decoded))?;
        let left = tile % columns * TILE;
        let top = tile / columns * TILE;
        let right = (left + TILE).min(self.source.width);
        let bottom = (top + TILE).min(self.source.height);
        let mut total = 0.0f64;
        let mut visible = 0u32;
        for y in top..bottom {
            for x in left..right {
                let p = &self.source.pixels[(y * self.source.width + x) * 4..][..4];
                let q = &decoded[((y - region.y) * region.width + x - region.x) * 4..][..4];
                if p[3] | q[3] != 0 {
                    total += pixel_error(p, q, self.source.premultiplied) as f64;
                    visible += 1;
                }
            }
        }
        Ok((total, visible))
    }
}

struct Sample {
    tile: usize,
    share: f64,
}

struct Sampler {
    columns: usize,
    samples: Vec<Sample>,
}

impl Sampler {
    fn new(source: &Source) -> Option<Self> {
        let columns = source.width.div_ceil(TILE);
        let rows = source.height.div_ceil(TILE);
        if columns * rows <= (SAMPLE_HARD + SAMPLE_SPREAD) * 2 {
            return None;
        }
        let mut ranked: Vec<(usize, f64, u32)> = (0..columns * rows)
            .into_par_iter()
            .map(|tile| {
                let (energy, visible) = tile_energy(source, tile % columns * TILE, tile / columns * TILE);
                (tile, energy, visible)
            })
            .filter(|t| t.2 > 0)
            .collect();
        if ranked.len() <= (SAMPLE_HARD + SAMPLE_SPREAD) * 2 {
            return None;
        }
        ranked.sort_unstable_by(|a, b| b.1.total_cmp(&a.1));
        let dense = ranked.iter().filter(|t| t.2 as usize >= TILE * TILE / 8).take(SAMPLE_HARD).map(|t| t.0).collect::<Vec<_>>();
        let rest: Vec<&(usize, f64, u32)> = ranked.iter().filter(|t| !dense.contains(&t.0)).collect();
        let mut samples: Vec<Sample> = dense.into_iter().map(|tile| Sample { tile, share: 1.0 }).collect();
        for step in 0..SAMPLE_SPREAD {
            let start = step * rest.len() / SAMPLE_SPREAD;
            let end = (step + 1) * rest.len() / SAMPLE_SPREAD;
            if end > start {
                samples.push(Sample { tile: rest[(start + end) / 2].0, share: (end - start) as f64 });
            }
        }
        Some(Sampler { columns, samples })
    }

    fn estimate(&self, encoder: &Encoder, block: (u32, u32)) -> Result<f64, String> {
        let measured: Result<Vec<(f64, u32)>, String> = self.samples.par_iter().map(|s| encoder.test_tile(block, s.tile, self.columns)).collect();
        let mut error = 0.0;
        let mut count = 0.0;
        let mut worst: f64 = 0.0;
        for (sample, (tile_error, tile_count)) in self.samples.iter().zip(measured?) {
            error += tile_error * sample.share;
            count += tile_count as f64 * sample.share;
            if tile_count as usize >= TILE * TILE / 8 {
                worst = worst.max(tile_error / tile_count as f64);
            }
        }
        if count == 0.0 {
            return Ok(PERFECT);
        }
        Ok(psnr(error / count).min(psnr(worst) + TILE_MARGIN))
    }
}

fn tile_energy(source: &Source, left: usize, top: usize) -> (f64, u32) {
    let right = (left + TILE).min(source.width);
    let bottom = (top + TILE).min(source.height);
    let value = |x: usize, y: usize| {
        let p = &source.pixels[(y * source.width + x) * 4..][..4];
        let a = p[3] as i32;
        if source.premultiplied {
            return [p[0] as i32, p[1] as i32, p[2] as i32, a];
        }
        [p[0] as i32 * a / 255, p[1] as i32 * a / 255, p[2] as i32 * a / 255, a]
    };
    let mut energy = 0i64;
    let mut visible = 0;
    for y in top..bottom {
        for x in left..right {
            let here = value(x, y);
            if here[3] > 0 {
                visible += 1;
            }
            for (nx, ny) in [(x + 1, y), (x, y + 1)] {
                if nx < right && ny < bottom {
                    let next = value(nx, ny);
                    for c in 0..4 {
                        energy += ((here[c] - next[c]) as i64).pow(2);
                    }
                }
            }
        }
    }
    (energy as f64 / visible.max(1) as f64, visible)
}

const POLISH_BELOW: f64 = 42.0;

struct Search<'a> {
    encoder: &'a Encoder<'a>,
    sampler: Option<Sampler>,
    full: HashMap<(u32, u32), (Vec<u8>, f64)>,
}

impl Search<'_> {
    fn exact(&mut self, block: (u32, u32)) -> Result<f64, String> {
        if let Some((_, score)) = self.full.get(&block) {
            return Ok(*score);
        }
        let (data, score) = self.encoder.encode(block, true)?;
        let score = score.unwrap_or(PERFECT);
        self.full.insert(block, (data, score));
        Ok(score)
    }

    fn quick(&mut self, block: (u32, u32)) -> Result<f64, String> {
        match &self.sampler {
            Some(sampler) => sampler.estimate(self.encoder, block),
            None => self.exact(block),
        }
    }

    fn run(&mut self, start: usize, min_psnr: f64, max_loss: f64) -> Result<(usize, &'static str), String> {
        let base = self.quick(LADDER[start])?;
        if base >= min_psnr {
            let exact = self.exact(LADDER[start])?;
            if exact >= min_psnr {
                return self.grow(start, exact, min_psnr, max_loss);
            }
        }
        let mut low = 0;
        let mut high = start;
        while low < high {
            let middle = (low + high).div_ceil(2);
            if middle == start {
                high = middle - 1;
                continue;
            }
            if self.quick(LADDER[middle])? >= min_psnr {
                low = middle;
            } else {
                high = middle - 1;
            }
        }
        while low > 0 && self.exact(LADDER[low])? < min_psnr {
            low -= 1;
        }
        self.exact(LADDER[low])?;
        Ok((low, "sharper"))
    }

    fn grow(&mut self, start: usize, base: f64, min_psnr: f64, max_loss: f64) -> Result<(usize, &'static str), String> {
        let floor = (min_psnr + 4.0).max(base - max_loss);
        let mut chosen = start;
        for index in start + 1..LADDER.len() {
            if self.quick(LADDER[index])? < floor || self.exact(LADDER[index])? < floor || !self.looks_the_same(LADDER[index])? {
                break;
            }
            chosen = index;
        }
        Ok((chosen, if chosen == start { "kept" } else { "smaller" }))
    }
}

impl Search<'_> {
    fn looks_the_same(&self, block: (u32, u32)) -> Result<bool, String> {
        let Some((blocks, _)) = self.full.get(&block) else {
            return Ok(true);
        };
        let source = self.encoder.source;
        let decoded = self.encoder.decode(block, blocks)?;
        Ok(detail::compare(&source.pixels, &decoded, source.width, source.height, source.premultiplied).passes(&detail::Limits::TEXTURE))
    }
}

fn describe(region: &Region, plane: &mut *mut c_void) -> astcenc_image {
    astcenc_image { dim_x: region.width as u32, dim_y: region.height as u32, dim_z: 1, data_type: astcenc_type_ASTCENC_TYPE_U8, data: plane }
}

fn load(data: &[u8], premultiplied: bool) -> Result<Source, String> {
    let decoded = image::decode8(data).ok_or("could not decode the PNG")?;
    let (width, height) = (decoded.width as usize, decoded.height as usize);
    if width == 0 || height == 0 {
        return Err("empty image".into());
    }
    let mut pixels = decoded.rgba;
    if premultiplied {
        premultiply(&mut pixels);
    }
    Ok(Source { width, height, pixels, premultiplied })
}

fn container(block: (u32, u32), source: &Source, blocks: &[u8]) -> Vec<u8> {
    let mut output = Vec::with_capacity(blocks.len() + 32);
    output.extend_from_slice(&[0x13, 0xAB, 0xA1, 0x5C, block.0 as u8, block.1 as u8, 1]);
    output.extend_from_slice(&(source.width as u32).to_le_bytes()[..3]);
    output.extend_from_slice(&(source.height as u32).to_le_bytes()[..3]);
    output.extend_from_slice(&[1, 0, 0]);
    output.extend_from_slice(blocks);
    if source.premultiplied {
        output.extend_from_slice(PREMULTIPLIED);
    }
    output
}

fn process(task: &Task, request: &Request, contexts: &Contexts) -> Result<Outcome, String> {
    let block = block_of(&task.blocksize).ok_or_else(|| format!("unknown block size {}", task.blocksize))?;
    let quality = quality_of(&task.quality).ok_or_else(|| format!("unknown quality {}", task.quality))?;
    let srgb = match task.profile.as_str() {
        "cl" => false,
        "cs" => true,
        other => return Err(format!("unsupported color profile {other}")),
    };
    let data = fs::read(&task.path).map_err(|e| e.to_string())?;
    let before = data.len() as u64;
    let source = load(&data, task.premultiply)?;
    drop(data);
    let encoder = Encoder { source: &source, contexts, srgb, quality };
    let start = LADDER.iter().position(|&b| b == block);
    let (chosen, blocks, score, reason) = match start {
        Some(start) if task.adaptive => {
            let mut search = Search { encoder: &encoder, sampler: Sampler::new(&source), full: HashMap::new() };
            let (index, reason) = search.run(start, request.min_psnr, request.max_loss)?;
            let (blocks, score) = search.full.remove(&LADDER[index]).ok_or("the chosen block was not encoded")?;
            (LADDER[index], blocks, Some(score), reason)
        }
        _ => {
            let (blocks, score) = encoder.encode(block, true)?;
            (block, blocks, score, "custom")
        }
    };
    let (blocks, score) = polish(&encoder, chosen, blocks, score)?;
    let output = container(chosen, &source, &blocks);
    let target = Path::new(&task.output);
    if let Some(folder) = target.parent() {
        fs::create_dir_all(folder).map_err(|e| e.to_string())?;
    }
    fs::write(target, &output).map_err(|e| e.to_string())?;
    if !task.hash.is_empty() {
        let mut stamp = (task.hash.len() as i32).to_le_bytes().to_vec();
        stamp.extend_from_slice(task.hash.as_bytes());
        fs::write(target.with_extension("hash"), stamp).map_err(|e| e.to_string())?;
    }
    Ok(Outcome { path: task.path.clone(), blocksize: format!("{}x{}", chosen.0, chosen.1), psnr: score, reason: reason.into(), before, after: output.len() as u64, error: None })
}

/// Encodes once more with a slower search when the texture is not already close to perfect. The size stays the same and
/// the picture gets closer to the original.
fn polish(encoder: &Encoder, block: (u32, u32), blocks: Vec<u8>, score: Option<f64>) -> Result<(Vec<u8>, Option<f64>), String> {
    let thorough = quality_of("thorough").unwrap_or(encoder.quality);
    if score.unwrap_or(0.0) >= POLISH_BELOW || encoder.quality >= thorough {
        return Ok((blocks, score));
    }
    let slower = Encoder { source: encoder.source, contexts: encoder.contexts, srgb: encoder.srgb, quality: thorough };
    let (better, better_score) = slower.encode(block, true)?;
    if better_score > score {
        return Ok((better, better_score));
    }
    Ok((blocks, score))
}

pub fn run(request: &Request) -> Vec<Outcome> {
    let mut order: Vec<(usize, u64)> = request.tasks.iter().enumerate().map(|(i, t)| (i, fs::metadata(&t.path).map(|m| m.len()).unwrap_or(0))).collect();
    order.sort_by(|a, b| b.1.cmp(&a.1));
    let contexts = Contexts { idle: Mutex::new(HashMap::new()) };
    let threads = rayon::current_num_threads();
    let drivers = threads.clamp(1, 3).min(order.len().max(1));
    let cursor = AtomicUsize::new(0);
    let done = AtomicUsize::new(0);
    let started = Instant::now();
    let results: Mutex<Vec<(usize, Outcome)>> = Mutex::new(Vec::with_capacity(order.len()));
    std::thread::scope(|scope| {
        for _ in 0..drivers {
            scope.spawn(|| loop {
                let next = cursor.fetch_add(1, Ordering::Relaxed);
                let Some(&(index, _)) = order.get(next) else {
                    break;
                };
                let task = &request.tasks[index];
                let outcome = process(task, request, &contexts).unwrap_or_else(|error| Outcome { path: task.path.clone(), blocksize: task.blocksize.clone(), reason: "failed".into(), error: Some(error), ..Default::default() });
                let finished = done.fetch_add(1, Ordering::Relaxed) + 1;
                if finished % 50 == 0 || finished == order.len() {
                    eprintln!("[ASTC {finished}/{}] {:.0}s", order.len(), started.elapsed().as_secs_f64());
                    contexts.trim(threads);
                }
                results.lock().unwrap().push((index, outcome));
            });
        }
    });
    let mut results = results.into_inner().unwrap();
    results.sort_by_key(|r| r.0);
    results.into_iter().map(|r| r.1).collect()
}

pub fn decode(data: &[u8]) -> Result<(u32, u32, Vec<u8>), String> {
    if data.len() < 16 || data[..4] != [0x13, 0xAB, 0xA1, 0x5C] {
        return Err("not an ASTC file".into());
    }
    let size = |at: usize| u32::from_le_bytes([data[at], data[at + 1], data[at + 2], 0]);
    let block = (data[4] as u32, data[5] as u32);
    let (width, height) = (size(7), size(10));
    let config = config_init(Profile::Ldr, block.0, block.1, 1, Preset::Fastest, Flags::DECOMPRESS_ONLY).map_err(|e| e.to_string())?;
    let mut context = Context::new(&config).map_err(|e| e.to_string())?;
    let region = Region { x: 0, y: 0, width: width as usize, height: height as usize };
    let mut pixels = vec![0u8; region.width * region.height * 4];
    let mut plane = pixels.as_mut_ptr() as *mut c_void;
    let mut target = describe(&region, &mut plane);
    let length = region.width.div_ceil(block.0 as usize) * region.height.div_ceil(block.1 as usize) * 16;
    let blocks = data.get(16..16 + length).ok_or("the ASTC file is cut short")?;
    context.decompress(blocks, &mut target, Swizzle::IDENTITY).map_err(|e| e.to_string())?;
    if &data[16 + length..] == PREMULTIPLIED {
        unpremultiply(&mut pixels);
    }
    Ok((width, height, pixels))
}
